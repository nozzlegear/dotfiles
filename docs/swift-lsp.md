# Swift LSP: diagnosis and repair

Sourcekit-lsp in Neovim, configured in `.config/nvim/lua/lspconfigs/init.lua`.
The server binary is `~/.swiftly/bin/sourcekit-lsp` — a **swiftly proxy that
always resolves to the global default toolchain** (`swiftly use --global-default`),
not whatever `swift` resolves to in the shell.

## The one signature that matters

**Stdlib hovers work (`UInt32`, `String`), package hovers don't (`IrohLib`,
`ArgumentParser`).** This always means the same thing: the editor has *no build
plan*. Sourcekit-lsp fell back to syntactic-only analysis, which knows the
toolchain's own modules but nothing from the package graph. It is never a
Neovim config problem first — check the toolchain before touching init.lua.

Fastest discriminator — from the package root, run `swift build`:

| `swift build` says | Cause | Go to |
|---|---|---|
| Manifest errors (`Invalid manifest`, `cannot find 'URL' in scope`, `unknown argument: '-target-arch-variant'`) | Toolchain can't evaluate Package.swift against the installed Xcode SDK | §Toolchain skew |
| Build succeeds / only errors in your own code | Editor build settings are missing module search paths | §Binary-target flags |
| `No such module 'X'` on one dependency only, others fine | That dependency is a binary (xcframework) target | §Binary-target flags |

## §Toolchain skew

SwiftPM compiles `Package.swift` manifests with the active toolchain's
`swiftc` against the active Xcode SDK. A swiftly toolchain released before the
installed Xcode doesn't know the new SDK's compiler flags and fails manifest
evaluation — silently, inside the LSP. Confirmed once already: Swift 6.2.1 +
Xcode 27 SDK died on `-target-arch-variant`.

Expect this after every major Xcode release (or if you switch to a swiftly
snapshot toolchain, which is even more exposed).

### Diagnose

```fish
swift --version                                   # shell toolchain
ps auxww | grep sourcekit-lsp                     # what the LSP actually runs
swiftly list --format json                        # inUse vs isDefault — must match
```

If `inUse` and `isDefault` differ, the LSP is running the *default*, which may
be an older toolchain than the one your shell builds with. The proxy ignores
`.swift-version` for this.

Also: server-side confirmation via unified log —

```fish
log show --last 10m --predicate 'process == "sourcekit-lsp"' --info --style compact \
  | grep -E 'Producing syntactic diagnostics|Using toolchain'
```

`Producing syntactic diagnostics from the built-in swift-syntax because we have
fallback build settings` = no build plan. `Using toolchain … (org.swift.X.Y)`
shows which toolchain sourcekitd loaded.

### Fix

```fish
swiftly install latest
swiftly use --global-default <version>   # the proxy follows THIS, not --use
pkill -f sourcekit-lsp                     # next nvim session respawns it
cd <package>; swift build                  # must succeed before the LSP can
```

`swiftly install --use` sets `.swift-version` only; the LSP proxy keeps running
the old toolchain until the global default changes. This exact trap cost hours.

## §Binary-target flags

Pure-Swift dependencies (ArgumentParser) resolve with no configuration. SwiftPM
**binary targets** (xcframeworks, e.g. iroh-ffi's `Iroh`) do not get their module
search paths into sourcekit-lsp's editor build settings. Two paths are needed
together, and each alone is not enough:

1. `-Xswiftc -I<build>/debug` — where `IrohLib.swiftmodule` lives (the Swift
   wrapper module).
2. `-Xcc -I<xcframework>/macos-arm64/Headers` — where `module Iroh`'s modulemap
   lives (the underlying Clang module the Swift module re-exports).

The config in `lua/lspconfigs/init.lua` discovers these generically per project
root at spawn time: `cmd` is a **function** that walks `.build/` for
xcframework `Headers` dirs (host slice only) and adds `-I` for each build dir
plus its `include/`.

### Diagnose

Confirm the compiler resolves the module when given the paths manually:

```fish
cd <package root>
swiftc -typecheck -parse-as-library \
  -I .build/debug \
  -I .build/artifacts/<dep>/<X>.xcframework/macos-arm64/Headers \
  Sources/<target>/<file>.swift
```

If imports resolve (only real code errors remain), the modules are fine and the
LSP's flags are stale or wrong. If `missing required module` appears, the
Headers path is wrong or the wrong xcframework slice is being picked.

Then verify what the LSP actually spawned with:

```fish
ps auxww | grep sourcekit-lsp   # full argv, while a session is open
```

### Known traps

- **`before_init` cannot change `cmd`.** It runs after the process is spawned;
  the server gets the original argv no matter what the callback mutates. Use
  the `cmd = function(dispatchers, config)` form (config.root_dir is already
  resolved there) — that's what the config does. This trap also cost hours.
- **Only include the host platform slice** (`/macos-`). iOS/simulator slices
  ship their own `module Iroh` modulemaps which shadow the macOS one and break
  the Clang module import.
- **`.build/debug` (from `swift build`) and `.build/index-build/debug` (the
  LSP's own scratch build) both exist** and can hold different module
  versions. The config adds both; if hovers show types from an old package
  version, rebuild.
- **SwiftPM layout changed once already** (swiftbuild's `out/Products/Debug`).
  If package imports silently break after a toolchain update, check that
  `.build/debug` still contains `*.swiftmodule` and update the `build_dirs`
  list in init.lua if the layout moved again.

## §Verifying a repair

Headless, no editor session needed — from the package root:

```fish
nvim --headless -u ~/.config/lnk/.config/nvim/init.lua -l /dev/stdin <<'EOF'
local path = vim.fn.expand("<absolute path to a source file>")
local function find_pos(needle, line_needle)
  local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
  for i, l in ipairs(lines) do
    if l:find(line_needle, 1, true) then
      local s, e = l:find(needle)
      if s then return i - 1, math.floor((s + e) / 2) end
    end
  end
end
local buf = vim.fn.bufadd(path)
vim.fn.bufload(buf)
vim.api.nvim_set_current_buf(buf)
vim.cmd("edit")
vim.cmd("doautoall nvim.lsp.enable FileType")
local deadline = os.time() + 60
local client
while os.time() < deadline do
  for _, c in ipairs(vim.lsp.get_clients({ bufnr = 0 })) do client = c end
  if client then break end
  vim.wait(1000)
end
assert(client, "no client attached")
vim.wait(25000)  -- let the SwiftPM build server prepare
local function hover(name, needle, line_needle)
  local lnum, col = find_pos(needle, line_needle)
  local holder = {}
  client:request("textDocument/hover", {
    textDocument = { uri = "file://" .. path },
    position = { line = lnum, character = col },
  }, function(err, result)
    holder.err = err; holder.result = result; holder.done = true
  end, 0)
  vim.wait(30000, function() return holder.done end, 200)
  if holder.err then print(name, "ERR:", holder.err.message) return end
  if not holder.result or vim.tbl_isempty(holder.result) then
    print(name, "NULL (unresolved)")
    return
  end
  local c = holder.result.contents
  if type(c) == "table" and c.value then c = c.value end
  print(name, "OK:", tostring(c):gsub("\n", " "):sub(1, 120))
end
-- one package symbol, one stdlib symbol as control
hover("package-symbol", "SomeType", "let x = SomeType")
hover("stdlib-control", "UInt32", "someUint32Value")
EOF
```

Interpretation: `stdlib-control` OK + `package-symbol` NULL → build plan broken
(§Toolchain skew, or §Binary-target flags if `swift build` succeeds).
Both NULL → client never attached; check `:lua print(vim.inspect(vim.lsp.get_clients()))`
interactively and the LSP log at `~/.local/state/nvim/lsp.log`.

Headless quirks worth knowing: delete stale swap files
(`~/.local/state/nvim/swap/*.swp`) before `bufload` or it aborts with `E325`;
hovers issued before the build server finishes preparation return `null` —
the 25s wait above exists for that; a fast `null` answer is a resolution
failure, a hanging request is a different bug.
