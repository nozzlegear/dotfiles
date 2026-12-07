---
name: describe
description: Analyze the changes in a jj changeset and write a clear, concise description with type and scope trailers. Use when the user asks to describe a jj changeset (default @). Loads @~/.vibe/skills/jj-describe/SKILL.md for the full workflow.
user-invocable: true
---

Read @~/.vibe/skills/jj-describe/SKILL.md and follow its instructions to analyze the target jj changeset (default `@`) and write a clear, concise description with type and scope trailers. Any additional instructions from the user (purpose of the changes, wording to use, etc.) apply on top.

Run first:

```bash
jj status --no-pager
jj diff --stat --no-pager -r @
```

Confirm the description was applied with:

```bash
jj log -G -r @ -T 'description'
```

IMPORTANT: always use the jj changeset id, not the commit id. Commit ids are ephemeral in jj and change after each operation; changeset ids are stable. Using commit ids can cause the stack to diverge.

There is no jj tool — run jj via the shell.
