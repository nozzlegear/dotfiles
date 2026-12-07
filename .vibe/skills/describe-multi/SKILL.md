---
name: describe-multi
description: Iterate through multiple jj changesets in a range and write well-structured descriptions for each. Use when the user asks to describe several jj changesets at once. Loads @~/.vibe/skills/jj-describe/SKILL.md and @~/.vibe/skills/jj-log/SKILL.md.
user-invocable: true
---

Iterate through multiple jj changesets in the user-specified range and generate a well-structured description with type and scope trailers for each. Read @~/.vibe/skills/jj-describe/SKILL.md for the per-changeset workflow and @~/.vibe/skills/jj-log/SKILL.md to read the log. Any additional instructions from the user (changeset range, purpose, wording) apply on top.

## Steps

1. Run `jj log --no-pager -G -r '<changeset_range>'` to list the changesets in the range.
2. For each changeset, starting from the oldest and walking forward:
   a. Run `jj diff --stat --no-pager -r <changeset_id>` to see files changed.
   b. Review the diff with `jj diff --no-pager -r <changeset_id>` if needed.
   c. Apply the workflow from @~/.vibe/skills/jj-describe/SKILL.md to analyze the type of changes and describe the changeset. Note: `jj describe` rebases commits further up the stack — expected and normal jj behavior.
   d. Confirm with `jj log -G -r <changeset_id> -T 'description'`.
3. Continue until all changesets in the range are described.

IMPORTANT: always use the jj changeset id, not the commit id — commit ids are ephemeral and using them can cause the stack to diverge.
