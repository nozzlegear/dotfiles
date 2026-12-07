---
name: commit-multi
description: Break up pending git changes into small, logical commits with well-structured messages. Use when the user asks to split uncommitted work into multiple commits. Append type/scope git trailers to each; no conventional-commits prefix, no co-authorship footer.
user-invocable: true
---

Analyze pending git changes and break them up into small, logical commits, each with a clear, concise commit message. Commit them without asking for confirmation.

For every commit:
- Append the nature and scope in git trailers, e.g. `type: fix` or `type: refactor`.
- Do NOT prefix commit messages with the conventional commits standard.
- Do NOT list the files that were changed in commit messages or bodies.
- Do NOT add a co-authorship footer to commit messages or bodies.

## Steps

1. Run `git status` to see pending git changes.
2. Review staged changes with `git diff --cached` if needed — the user may intend staged changes to be committed first in their own commit.
3. Analyze the nature of changes: feature, fix, docs, style, refactor, test, chore.
4. Decide how best to group the pending changes: by feature, by individual bug fix, by chore, or by a file's purpose.
5. Stage the files needed for the commit. Partial file staging (e.g. only lines 5–12) is encouraged where it makes sense.
6. Write a commit message with imperative subject, "why"/"what" body, references footer, and type/scope trailers.
7. Go back to step 1 and repeat until no relevant files are left to commit. Depending on conversation history, the user may not intend for some files (e.g. `secrets.yaml`, `.env`) to be committed at all.

## Example commit messages

```
Add password reset functionality

Implemented the Forgot Password flow with a 24h expiry for the Password Reset tokens.
Added the Email Notification service.

type: feature
scope: auth
```

```
Resolve null pointer in user validation

Validation was failing when optional fields were undefined.
Added null checks before accessing nested properties.

Fixes #123

type: fix
scope: auth
```

## Notes

- Keep the subject line under 90 characters.
- Use present tense ("add" not "added").
- Reference issues/PRs when relevant.
- Always use American English.
