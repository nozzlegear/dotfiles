#!/usr/bin/env python3
"""pre_tool hook: inside a jj repository, block `git` invocations and point at
jj equivalents. `jj diff --git` and other flag usage is allowed."""
import json
import re
import subprocess
import sys

INVOCATION = re.compile(
    r"(?:^|[|;&`$(]\s*|\b(?:sudo|env|time|nice|xargs|timeout)\s+)(?<!-)\bgit(?=\s|$)"
)

REASON = (
    "This is a jj repository. You must use jj commands instead of git.\n\n"
    "jj commands are allowed, including `jj diff --git` (git-format output).\n"
    "Did you mean one of these?\n"
    "  git status      → jj status\n"
    "  git diff        → jj diff\n"
    "  git log         → jj log\n"
    "  git add/commit  → jj new (jj auto-commits by default)\n"
    "  git push        → jj push\n"
    "  git pull        → jj pull\n"
    "  git branch      → jj branch"
)


def main() -> int:
    payload = json.load(sys.stdin)
    command = str(payload.get("tool_input", {}).get("command", ""))
    if not INVOCATION.search(command):
        return 0

    cwd = payload.get("cwd") or None
    result = subprocess.run(["jj", "root"], capture_output=True, cwd=cwd)
    if result.returncode != 0:
        return 0

    print(json.dumps({"decision": "deny", "reason": REASON}))
    return 0


if __name__ == "__main__":
    sys.exit(main())
