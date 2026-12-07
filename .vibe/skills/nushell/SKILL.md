---
name: nushell
description: >
  Reference for Nushell, the structured shell. Use when writing or debugging
  `.nu` scripts, or when the user mentions nushell.
---

Nushell
=======

Nushell is a structured shell: commands pass **values** through pipelines, not
text streams. This drives several non-obvious behaviors.

Key facts
---------

- **Use `print`, not `echo`, to write to stdout in script files.**
  `echo` *returns a value* (for pipelines); it does not print. In `nu -c "..."`
  the last expression is auto-displayed, which makes `echo` look like it works —
  but in `nu script.nu` intermediate values are never printed. Always use
  `print "msg"` for log/debug output in scripts.

- **External commands** (`ls`, `dnf`, `systemctl`, …) have their stdout wired
  to the terminal, so their output appears normally. Only internal nushell
  commands need `print`.

- **`if` conditions need booleans.** Shell builtins like `test -d /path` return
  exit codes, not booleans — `if not (test -d /path)` fails with
  `Can't convert to boolean`. Use nushell's `path exists` instead:
  `if not ("/path" | path exists) { ... }`.

- **A failing external command aborts the script with its exit code.**
  Wrap fallible commands in `try { ... } catch { ... }` when the failure is
  expected (e.g. `systemctl` in a container without systemd as PID 1).

- **Check if a command exists** with `which`:
  ```nu
  def command-exists [cmd: string] { (which $cmd | is-not-empty) }
  ```

- **`complete` captures exit codes** without aborting:
  `(some-cmd | complete).exit_code`

Nushell MCP
-----------

Two MCP tools are available for live nushell evaluation:

- `mcp__nushell_command_help` — get usage/flags for a single nushell command.
  Pass the full name (e.g. `str join`).
- `mcp__nushell_evaluate` — execute nushell code and get structured output.
  Every evaluation returns a NUON record with `cwd`, `history_index`,
  `timestamp`, and `output` (or `note` if truncated). The full result is saved
  in `$history` — re-slice it by index (`$history.7.stderr | lines | ...`)
  rather than re-running. Don't cap pipelines with `head`/`first N`; run uncapped
  and slice the saved history afterwards.

Sample script
-------------

```nu
#!/usr/bin/env nu
# Idempotent setup script — run with: nu myscript.nu

def command-exists [cmd: string] { (which $cmd | is-not-empty) }

print "starting..."                       # print, NOT echo

if not ("/srv/myapp" | path exists) {     # path exists, NOT test -d
  mkdir /srv/myapp
  print "created /srv/myapp"
}

if (command-exists "systemctl") {
  try {
    systemctl daemon-reload               # may fail in containers
    print "systemd reloaded"
  } catch {
    print "systemctl unavailable (no systemd) — continuing"
  }
}

print "done"
exit 0
```
