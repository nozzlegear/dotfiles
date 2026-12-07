---
name: split
description: Split the current jj changeset (@) into smaller, logical commits. Use when the user asks to break up a jj change. Loads @~/.vibe/skills/jj-split/SKILL.md for the non-interactive workflow.
user-invocable: true
---

Read @~/.vibe/skills/jj-split/SKILL.md and follow its instructions to split the current jj changeset (`@`) into smaller, more focused commits. Any additional instructions from the user (grouping hints, target revision, etc.) apply on top.

Run first:

```bash
jj diff --summary -r @ --no-pager
jj log -r 'stack(@,1)' --no-pager
```
