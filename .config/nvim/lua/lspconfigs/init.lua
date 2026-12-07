require("lspconfigs.fish")

-- vim.lsp.enable's FileType handler invokes config.root_dir(bufnr, on_dir) and
-- only spawns the client from within on_dir. lspconfig.util.root_pattern returns
-- an old-style (filename) -> string function that never calls on_dir, so clients
-- with that root_dir silently never attach. Wrap it into the new signature.
local function root_dir_from(...)
    local find_root = require("lspconfig.util").root_pattern(...)
    return function(bufnr, on_dir)
        on_dir(find_root(vim.api.nvim_buf_get_name(bufnr)))
    end
end

-- Native .NET server binaries (SharpLsp sidecars, fsautocomplete's dotnet-tool
-- apphost) use hostfxr to locate the runtime, and SharpLsp's sidecar shells out
-- to `dotnet` for MSBuild restore. init.lua pins DOTNET_ROOT, DOTNET_HOST_PATH
-- and PATH to dotnetup before this module loads; the same values are handed to
-- the servers explicitly so their children do not resolve a different muxer
-- from the environment they inherit.
-- cmd_env is the documented ClientConfig field for spawn-time variables.
local dotnet_env = {
    DOTNET_ROOT = vim.env.DOTNET_ROOT,
    DOTNET_HOST_PATH = vim.env.DOTNET_HOST_PATH,
    PATH = vim.env.PATH,
}

-- Server names must match nvim-lspconfig's lsp/<name>.lua definitions exactly;
-- an unknown name resolves to a config with nil cmd and silently never attaches.
vim.lsp.enable({
    "sharplsp",
    "fsautocomplete",
    "cssls",
    "html",
    "taplo", -- Toml LSP server
    "jsonls",
    --"vim-lsp-server",
    "lua_ls",
    "svelte",
    "astro",
    "ts_ls",
    "yamlls",
    "sourcekit",
    "docker_language_server"
})

-- Some filetypes (e.g. lua) get their FileType event during init, before this
-- module loads and registers the enable autocmd - so the client never attaches.
-- vim.lsp.enable's own catch-up guard (vim_did_enter/did_filetype) is false at
-- init time, so re-dispatch its FileType handler once the session is live.
vim.api.nvim_create_autocmd("VimEnter", {
    once = true,
    callback = function()
        vim.schedule(function()
            vim.cmd("doautoall nvim.lsp.enable FileType")
        end)
    end,
})

-- json5 is not in nvim-lspconfig's default jsonls filetypes
vim.lsp.config["jsonls"] = {
    filetypes = { "json", "jsonc", "json5" }
}

vim.lsp.config['pkl-lsp'] = {
    filetypes = { "pkl", "pkl.properties" }
}

-- "svelte.ts" is not in nvim-lspconfig's default svelte filetypes
vim.lsp.config['svelte'] = {
    filetypes = { "svelte", "svelte.ts" }
}

-- docker_language_server: attached to the `dockerfile` filetype, which Neovim's
-- built-in detection assigns to both Dockerfile and Containerfile (including
-- suffixed variants like Containerfile.prod). OCI-style markers are checked
-- before Docker-style ones so plain-Containerfile projects aren't misdetected
-- as needing a Docker context.
vim.lsp.config['docker_language_server'] = {
    root_dir = root_dir_from("Containerfile", "Containerfile.*", "Dockerfile", "Dockerfile.*"),
    capabilities = require("cmp_nvim_lsp").default_capabilities(),
}

vim.lsp.config['sharplsp'] = {
    cmd = { "/Users/nozzlegear/opt/sharplsp/sharplsp" },
    cmd_env = dotnet_env,
    root_dir = root_dir_from("*.sln", "*.slnx", "*.csproj", "*.fsproj"),
    filetypes = { "csharp", "cs", "csproj", "razor" },
    capabilities = require("cmp_nvim_lsp").default_capabilities(),
}

-- fsautocomplete is a dotnetup-managed global tool (dotnet tool install -g
-- fsautocomplete), installed outside mason so it tracks the same SDK as the
-- dotnetup-managed `dotnet` rather than a Homebrew one.
vim.lsp.config['fsautocomplete'] = {
    cmd = { "/Users/nozzlegear/.dotnet/tools/fsautocomplete" },
    cmd_env = dotnet_env,
    root_dir = root_dir_from("*.sln", "*.slnx", "*.fsproj"),
    filetypes = { "fsharp", "fsx", "fsi", "fsproj" },
    capabilities = require("cmp_nvim_lsp").default_capabilities(),
}

vim.lsp.config['zls'] = {
}

vim.lsp.config['julials'] = {
}

vim.lsp.config['theme_check'] = {
}

-- sourcekit-lsp ships with nvim-lspconfig's new-style root_dir(bufnr, on_dir)
-- so vim.lsp.enable attaches correctly without wrapping. The binary is the
-- swiftly proxy, which resolves to the Swiftly-managed toolchain (currently
-- Swift 6.4.1) so LSP features match the swiftc invoked from the shell, not
-- whatever Apple ships in /usr/bin.
--
-- SwiftPM binary-target dependencies (e.g. iroh-ffi's Iroh.xcframework) don't
-- get their module search paths wired into the editor's build settings: the
-- Swift wrapper module (IrohLib.swiftmodule) resolves only with an explicit
-- -I at the .build products dirs, and its underlying Clang module (Iroh) needs
-- the xcframework slice's Headers dir. Both flags are required together, or
-- hovers/completions fall back to "No such module" for those packages while
-- pure-Swift dependencies keep working. `cmd` must be a function here: by the
-- time it runs, the enable flow has already resolved config.root_dir, and
-- plain-table cmd/before_init can't depend on the root (before_init runs after
-- the process has already spawned).
vim.lsp.config['sourcekit'] = {
    cmd = function(dispatchers, config)
        local root = config.root_dir
        local argv = { "/Users/nozzlegear/.swiftly/bin/sourcekit-lsp" }
        if root then
            local build_dirs = {
                vim.fs.joinpath(root, ".build", "debug"),
                vim.fs.joinpath(root, ".build", "index-build", "debug"),
            }
            local artifact_dirs = vim.fs.find("Headers", {
                path = vim.fs.joinpath(root, ".build"),
                limit = math.huge,
                type = "directory",
            })
            for _, dir in ipairs(artifact_dirs) do
                -- only the host platform slice; other slices' module maps
                -- shadow the macOS one and break the Clang module import
                if dir:find("xcframework", 1, true) and dir:find("/macos%-", 1) then
                    table.insert(argv, "-Xcc")
                    table.insert(argv, "-I" .. dir)
                end
            end
            for _, dir in ipairs(build_dirs) do
                local include = vim.fs.joinpath(dir, "include")
                if vim.fn.isdirectory(include) == 1 then
                    table.insert(argv, "-Xcc")
                    table.insert(argv, "-I" .. include)
                end
                if vim.fn.isdirectory(dir) == 1 then
                    table.insert(argv, "-Xswiftc")
                    table.insert(argv, "-I" .. dir)
                end
            end
        end
        return vim.lsp.rpc.start(argv, dispatchers, {
            cwd = config.cmd_cwd,
            env = config.cmd_env,
            detached = config.detached,
        })
    end,
    capabilities = require("cmp_nvim_lsp").default_capabilities(),
}
