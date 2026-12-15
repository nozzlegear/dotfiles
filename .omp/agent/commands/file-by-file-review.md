---
name: file-by-file-review
description: Review all changed files in a jj branch, one at a time, using Neovim with a server socket. Creates and maintains a markdown checklist tracking review progress.
read_only: true
type: command
---

# File-by-File Review Skill

Use this skill when the user wants to manually review all code changes in a jj branch before merging. The agent opens files one at a time in Neovim and maintains a checklist.

## Steps

1. **List changed files**
   Run this command to get all modified files (excluding deletions):
   ```bash
   jj sum 'stack(@,1)' -G . | rg -v " ago " | rg -v "^[D] " | sed -e "s/^R \(.*\){\(.*\) => \(.*\)}\(.*\)/R \1\3\4 (renamed from \1\2\4)/" | tuc -d ' ' -f 2: | sort -u
   ```

2. **Deduplicate and filter to the final tree**
   The raw union from step 1 is noisy. Clean it before writing the checklist:

   - **Per-revision repeats**: `jj sum` lists each file once per revision that touched it; `sort -u` collapses these.
   - **Mid-stack churn**: files added mid-stack and later deleted or renamed away appear in the union but not in the final tree. Filter by existence — strip the ` (renamed from ...)` annotation before the check:

     ```bash
     ... | while IFS= read -r f; do
       path="${f%% (renamed from*}"
       [ -e "$path" ] && echo "KEEP|$f" || echo "DROP|$f"
     done
     ```

     KEEP entries become checklist items. DROP entries go into a `## Net deletions / superseded` section at the bottom of the checklist (nothing to open); note which revision removed or replaced them (`jj log -G <path>`).
   - **Rename dedup**: when both the bare new path (from an earlier `A`/`M` line) and the annotated `R` line survive, keep only the annotated version. Fix sed artifacts where an empty path component produces a double slash (`Controllers//Foo.cs`).
   - **Cross-check with the net diff**: `jj diff --summary --from 'trunk()' --to '@'` (A/M/R entries) should match the KEEP set. Caveat: if the stack base is older than the current trunk tip, the net diff also lists files trunk changed after the stack diverged — those are not in the stack's union and must NOT be added to the checklist.

3. **Create a checklist file**
   Write a markdown file in the repo root (e.g., `review-checklist.md`) with a checklist of all files. Use the format:
   ```markdown
   # Branch Review Checklist

   Changed files in `stack(@,1)` (excluding deletions):

   - [ ] `path/to/file1.fs`
   - [ ] `path/to/file2.fs`
   - [ ] `path/to/file3.fs` (renamed from `path/to/file0.fs`)
   ```

   Files dropped by the step-2 filter go in a trailing section:

   ```markdown
   ## Net deletions / superseded

   - `path/to/gone.fs` — removed mid-stack by "<revision description>"
   ```

4. **Open the first file in Neovim**
   Use the nvim server socket to open one file at a time:
   ```bash
   nvim --server /tmp/nvimsocket --remote "path/to/file.fs"
   ```

   **If this fails**, the user likely doesn't have Neovim running with the server socket. Stop and prompt:
   > "Neovim server not found. Please restart Neovim with `--server /tmp/nvimsocket` and then let me know when you're ready to continue."

5. **Review the file**
   Wait for the user to finish reviewing. When they indicate they're ready to move on (e.g., "Done", "Ready", "Good to go"), check off the file in the checklist.

6. **Move to the next file**
   Open the next unchecked file in Neovim and repeat.

## Important Notes

- **One file at a time**: Never try to open all files at once or in a loop. Open one, wait for the user, then move to the next.
- **Checklist persistence**: The markdown checklist file is the source of truth for review progress. Update it after each file is reviewed.
- **User notes**: If the user adds context or notes about a reviewed file, append them to the checklist file.
- **jj log for context**: When opening a file, you can show the user the jj log for that file to understand what changed:
  ```bash
  jj log <file-path> --no-pager
  ```
- **Report the net effect vs trunk**: For every file, also tell the user its net change against trunk — that is what actually merges. Per-revision diffs alone can hide mid-stack churn (add-then-remove, moves) that cancels out in the net diff. Compute per file:
  ```bash
  jj diff --no-pager --from 'trunk()' --to '@' --git -- '<file-path>'
  ```
  Present the net effect alongside the per-revision history so the user can focus on what will actually land.
- **jj revsets vs filesets**: `jj sum` takes a revset as a positional arg, but `jj log` positional args are filesets — pass revsets with `-r` (`jj log -r 'stack(@,1)'`, not `jj log 'stack(@,1)'`). `jj diff` has no `-G`; rename detection comes from `jj sum -G` / `jj log -G`.
- **Bulk approvals**: The user may check off whole categories without individual review (e.g., lockfiles, test suites). Flip them in one edit and record the bulk approval in the checklist header so the source of truth stays honest.

## Example Workflow

User: "Help me review all changes in this branch before merging."

Agent:
1. Runs the `jj sum` command to list files
2. Deduplicates and filters to the final tree (step 2)
3. Creates `review-checklist.md` with all files unchecked
4. Opens the first file: `nvim --server /tmp/nvimsocket --remote "src/Module.fs"`
5. Shows jj log for context and the file's net diff vs trunk
6. Waits for user's review completion signal
7. Checks off the file in the checklist
8. Opens the next file

## Error Handling

- **Neovim server not running**: Prompt user to restart Neovim with `--server /tmp/nvimsocket`. Do not try to fix it yourself.
- **File doesn't exist**: Skip it and note in the checklist.
- **Permission errors**: Note in checklist and skip.
