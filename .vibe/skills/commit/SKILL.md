---
name: commit
description: Generate a well-structured git commit message from staged changes and commit them without asking for confirmation. Use when the user asks to commit staged changes. Append type/scope git trailers; no conventional-commits prefix, no co-authorship footer.
user-invocable: true
---

Analyze staged git changes and create a clear, concise commit message, then commit without asking for confirmation.

- Append the nature and scope to the commit in git trailers, e.g. `type: fix` or `type: refactor`.
- Do NOT prefix commit messages with the conventional commits standard.
- Do NOT add a co-authorship footer to commits.

## Steps

1. Run `git status` to see staged files.
2. Review changes with `git diff --cached` if needed.
3. Analyze the nature of changes:
   - Feature additions (feature)
   - Bug fixes (fix)
   - Documentation (docs)
   - Style changes (style)
   - Refactoring (refactor)
   - Tests (test)
   - Chores (chore)
4. Write a commit message with:
   - Clear, imperative mood subject line
   - Body with "why" and "what" if needed
   - Footer with references if applicable
   - Nature and scope in the trailers (`type: fix`, `scope: auth`)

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
- Do NOT list the files that were changed in commit messages or bodies.
- Always use American English.
