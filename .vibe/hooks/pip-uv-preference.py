#!/usr/bin/env python3
"""pre_tool hook: block pip/pip3 invocations and point at uv instead."""
import json
import re
import sys

INVOCATION = re.compile(
    r"(?:^|[|;&`$(]\s*|\b(?:sudo|env|time|nice|xargs|timeout)\s+)(?:pip3?)(?=\s|$)"
)

REASON = (
    "Use `uv` instead of `pip`/`pip3`. uv manages virtual environments automatically.\n\n"
    "  pip install <pkg>   → uv pip install <pkg>\n"
    "  pip uninstall <pkg> → uv pip uninstall <pkg>\n"
    "  pip list            → uv pip list\n"
    "  pip freeze          → uv pip freeze\n"
    "  pip run <cmd>       → uv run <cmd>\n\n"
    "To set up a virtual environment:\n"
    "  uv venv             # creates .venv in current directory\n"
    "  uv sync             # install dependencies from pyproject.toml\n\n"
    "uv also supports `uv add <pkg>` for managing dependencies in pyproject.toml."
)


def main() -> int:
    payload = json.load(sys.stdin)
    command = str(payload.get("tool_input", {}).get("command", ""))
    if not INVOCATION.search(command):
        return 0

    print(json.dumps({"decision": "deny", "reason": REASON}))
    return 0


if __name__ == "__main__":
    sys.exit(main())
