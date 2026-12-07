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

2. **Create a checklist file**
   Write a markdown file in the repo root (e.g., `review-checklist.md`) with a checklist of all files. Use the format:
   ```markdown
   # Branch Review Checklist

   Changed files in `stack(@,1)` (excluding deletions):

   - [ ] `path/to/file1.fs`
   - [ ] `path/to/file2.fs`
   - [ ] `path/to/file3.fs` (renamed from `path/to/file0.fs`)
   ```

3. **Open the first file in Neovim**
   Use the nvim server socket to open one file at a time:
   ```bash
   nvim --server /tmp/nvimsocket --remote "path/to/file.fs"
   ```

   **If this fails**, the user likely doesn't have Neovim running with the server socket. Stop and prompt:
   > "Neovim server not found. Please restart Neovim with `--server /tmp/nvimsocket` and then let me know when you're ready to continue."

4. **Review the file**
   Wait for the user to finish reviewing. When they indicate they're ready to move on (e.g., "Done", "Ready", "Good to go"), check off the file in the checklist.

5. **Move to the next file**
   Open the next unchecked file in Neovim and repeat.

## Important Notes

- **One file at a time**: Never try to open all files at once or in a loop. Open one, wait for the user, then move to the next.
- **Checklist persistence**: The markdown checklist file is the source of truth for review progress. Update it after each file is reviewed.
- **User notes**: If the user adds context or notes about a reviewed file, append them to the checklist file.
- **jj log for context**: When opening a file, you can show the user the jj log for that file to understand what changed:
  ```bash
  jj log <file-path> --no-pager
  ```

## Example Workflow

User: "Help me review all changes in this branch before merging."

Agent:
1. Runs the `jj sum` command to list files
2. Creates `review-checklist.md` with all files unchecked
3. Opens the first file: `nvim --server /tmp/nvimsocket --remote "src/Module.fs"`
4. Shows jj log for context
5. Waits for user's review completion signal
6. Checks off the file in the checklist
7. Opens the next file

## Error Handling

- **Neovim server not running**: Prompt user to restart Neovim with `--server /tmp/nvimsocket`. Do not try to fix it yourself.
- **File doesn't exist**: Skip it and note in the checklist.
- **Permission errors**: Note in checklist and skip.
