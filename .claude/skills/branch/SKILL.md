---
name: branch
description: Start a new branch for the work ahead, named following conventions.md in the commit skill's folder. Proposes one git switch -c command and runs it after the maintainer's approval; commits nothing.
argument-hint: '[what the work is, e.g. "move the commit rule into the skill"]'
disable-model-invocation: true
---

# Branch

Maintainer's hint: $ARGUMENTS

## Steps

0. **Repository check:** if `git rev-parse --is-inside-work-tree` fails, stop. Give the maintainer `git init -b main` to run, then wait.
1. **Read the state:** `git branch --show-current`, `git status --short` and `git diff --stat`.
2. **Branch check:**
   - **No commits yet** (`git rev-parse --verify HEAD` fails): stop. The first commit goes on `main` through `/commit`, because on an empty repository `git switch -c` only renames the empty `main`.
   - **Not on `main`:** name the current branch and ask whether the new branch should start from it or from `main`. Wait for the answer.
   - **From `main`, with uncommitted changes:** stop. They belong to the current branch, so ask the maintainer to commit them first with `/commit`.
3. **Choose the name** from the hint, or from the changed files when there is no hint, following **Branches** in [../commit/conventions.md](../commit/conventions.md). Uncommitted changes move to the new branch with it.
4. **Run:** show the command with one line on why this type and description, then run it: `git switch -c <name>`, or `git switch main && git switch -c <name>` to start from `main`. The maintainer approves or declines it in the confirmation dialog.
5. **Report:** the new branch name. Commits come later, through `/commit`.
