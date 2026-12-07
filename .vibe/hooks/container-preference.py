#!/usr/bin/env python3
"""pre_tool hook: on macOS with Apple's `container` CLI installed, block
podman/docker invocations and point at `container` instead."""
import json
import re
import subprocess
import sys

INVOCATION = re.compile(
    r"(?:^|[|;&`$(]\s*|\b(?:sudo|env|time|nice|xargs|timeout)\s+)(?:podman|docker)(?=\s|$)"
)

REASON = (
    "On macOS, use Apple's `container` CLI instead of podman/docker — the interface is identical.\n\n"
    "  docker build  → container build\n"
    "  docker run    → container run\n"
    "  docker pull   → container pull\n"
    "  docker push   → container push\n"
    "  docker images → container images\n"
    "  docker logs   → container logs"
)


def main() -> int:
    payload = json.load(sys.stdin)
    command = str(payload.get("tool_input", {}).get("command", ""))
    if not INVOCATION.search(command):
        return 0

    cwd = payload.get("cwd") or None
    platform = subprocess.run(["uname", "-s"], capture_output=True, text=True, cwd=cwd)
    if platform.stdout.strip() != "Darwin":
        return 0

    container = subprocess.run(["container", "--version"], capture_output=True, cwd=cwd)
    if container.returncode != 0:
        return 0

    print(json.dumps({"decision": "deny", "reason": REASON}))
    return 0


if __name__ == "__main__":
    sys.exit(main())
