# Local Git set-up

Run once after `git init -b main` or a clone, so local merges into `main` create a merge commit (like merging a pull request on GitHub) while `git pull` still fast-forwards:

```bash
git config merge.ff false   # merges always create a merge commit
git config pull.ff only     # pulls only fast-forward, with no extra merge commits
git config core.hooksPath .githooks   # the hooks below: merge messages and no commits on main
```

**Notes:**

- **The hooks:** `prepare-commit-msg` turns merge messages into `chore: merge branch '<name>'`. `pre-commit` refuses a commit on `main`, except the first one and the commit that ends a merge with conflicts. `git commit --no-verify` skips both.
- **File name:** Git runs a hook only if its file name matches the hook name exactly, with hyphens (`prepare-commit-msg`). Git ignores a file named `prepare_commit_msg` and shows no error.
- **Location:** Git looks for hooks in `.git/hooks/` by default. `core.hooksPath` points it to another folder, here `.githooks/`.
- **Permissions:** each hook file must be executable (`chmod +x`).
