---
name: commit
description: Plan and run the commits for the current changes, following conventions.md in the skill's folder. Shows one plan (branch, file groups, subject lines), waits for the maintainer's approval, then runs it.
argument-hint: '[what to include, e.g. "only the settings file"; add "finish the branch" for the pull request texts]'
disable-model-invocation: true
---

# Commit

Maintainer's hint: $ARGUMENTS

## Steps

0. **Repository check:** if `git rev-parse --is-inside-work-tree` fails, stop. Give the maintainer `git init -b main` to run, then wait.
1. **Read the state:** `git status --short`, `git diff --staged`, `git diff` and `git branch --show-current`.
2. **Branch check:** the plan starts on the right branch.
   - **No commits yet** (`git rev-parse --verify HEAD` fails): the plan's first commit goes on `main`, so that `main` exists. It holds only `.gitignore`, with the subject `chore: add .gitignore`. Never switch branches before it: on an empty repository, `git switch -c` only renames the empty `main`. After it, the plan switches to a new branch for the remaining files, as below.
   - **Otherwise:** never commit on `main`. If the current branch is `main`, the plan starts with `git switch -c <name>`, with a name from **Branches** in [conventions.md](conventions.md).
3. **Choose what to commit**, in this order:
   - **Hint given:** only the files the hint describes. If something is already staged that the hint does not cover, list it and ask before unstaging it. A hint that only says the branch is finished selects no files: choose as below.
   - **No hint, something staged:** exactly the staged files.
   - **No hint, nothing staged:** group the changed and untracked files into logical changes (one type and scope each). Each group becomes one commit in the plan.
4. **Part of a file:** if one file holds changes for two different commits, stop. Ask the maintainer to stage the wanted part with `git add -p <file>`, then run `/commit` again.
5. **Safety check:** never stage a file from the **Never stage** list in [conventions.md](conventions.md). If one is in the selection, stop and say so.
6. **Write the subject lines** from the diff, following [conventions.md](conventions.md).
7. **Plan, then run:**
   - **Show the plan** in one code block: the `git switch -c` command, if any, then for each commit its `git add <path> ...` and `git commit -m "<subject>"` commands, in the order they will run.
   - **Wait for approval** of the whole plan in the chat. If the maintainer asks for changes, show the changed plan and wait again.
   - **Run it in one call:** once approved, run the whole plan as one Bash call, the commands joined by `&&`, so the maintainer confirms it in one dialog. The ask and deny rules of `settings.json` still apply to each command in it. If the dialog is declined, nothing runs.
   - **Stop on a difference:** `&&` stops at the first failed command. If a command fails or the files change, report what has run and show a new plan for what is left.
8. **Report:** each commit's hash and subject, and the files still uncommitted (from `git status --short`). Only when the hint says the branch is finished, add the pull request texts (title, description and merge commit title), as in **Pull requests** in [conventions.md](conventions.md).
