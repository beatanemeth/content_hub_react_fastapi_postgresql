# Rules: commits, branches and pull requests

Commit messages and pull request titles follow [Conventional Commits](https://gist.github.com/qoomon/5dfcdf8eec66a051ecd85625518cfd13); branch names follow [Conventional Branch](https://conventionalbranch.org/).

<br>

## Commit messages

```text
<type>(<optional scope>): <description>
```

- **Subject line only:** no body, no footer, no trailers (including `Co-Authored-By`).
- **Description:** imperative, present tense ("add", not "added"); lowercase first letter; no full stop at the end.
- **Breaking change:** add `!` before the colon (for example, `feat!: rename /api/blog to /api/posts`). Explain it in the pull request description.
- **Revert commits:** keep Git's default subject (`Revert "<reverted commit subject line>"`).

### Spelling

- **Case:** only the first letter of the description is lowercase. File names, proper nouns and abbreviations keep their exact case; a discipline is capitalised, as in `writer_docs.md` (for example, `build: add FastAPI with the standard extra`).
- **Identifiers:** exactly as in the code.
- **Start with a verb:** an imperative verb (`add`, `fix`, `rename`) as the first word avoids any clash with a proper noun or file name.
- **No backticks:** plain text with the exact case is enough.
- **British English:** as in `writer_english.md`.

### Types

| Type       | Use for                                                                                                                     |
| ---------- | --------------------------------------------------------------------------------------------------------------------------- |
| `feat`     | A new capability: routes, Pydantic models, dependencies                                                                     |
| `fix`      | A bug fix in a previously added feature                                                                                     |
| `refactor` | Restructuring without a behaviour change                                                                                    |
| `perf`     | A refactor that improves performance                                                                                        |
| `style`    | Formatting only (for example, Ruff format)                                                                                  |
| `test`     | Adding or correcting tests                                                                                                  |
| `docs`     | Documentation only                                                                                                          |
| `build`    | Dependencies and versions: `pyproject.toml`, `uv.lock`                                                                      |
| `ops`      | CI workflows, linter, formatter and type-checker settings; the Terraform code in `terraform/`, with its tests and lock file |
| `chore`    | Maintenance: `.gitignore`, housekeeping                                                                                     |

### Scopes

Optional. Use the scope of the top-level folder the commit changes.

| Scope       | Covers                  |
| ----------- | ----------------------- |
| `backend`   | `backend/`              |
| `frontend`  | `frontend/`             |
| `claude`    | `CLAUDE.md`, `.claude/` |
| `terraform` | `terraform/`            |

Never use an issue number as a scope.

### Preparing a commit

Use `/commit`. For a commit by hand:

- **Stage by path:** name each file or folder. Never `git add .`, `git add -A` or `git commit -a`.
- **One logical change per commit:** if the changes have different types or scopes, give one pair of commands per group.
- **Never stage:** `.env` files, `brainstorming/`, `.venv/`, `__pycache__/`, `.ruff_cache/`, `.pytest_cache/`, `.claude/settings.local.json`, `terraform.tfvars`, `backend.hcl`, `*.tfstate*`, `.terraform/`, `*.tfplan`.

<br>

## Branches

```text
<type>/<description>
```

- **Types:** `feature/` for new capabilities, `fix/` for bug fixes, `chore/` for everything else. Choose by the branch's main purpose; the commits inside keep their own types.
- **Description:** lowercase letters, digits and hyphens only.
- **One topic per branch:** one branch and one pull request per topic.
- **Never commit on `main`,** except the repository's first commit: `chore: add .gitignore`, on `main`, so that the branch exists before any other branch starts from it.

<br>

## Pull requests

- **Title:** a commit subject line.
- **Merge commit title:** `chore: merge PR#<number> from <branch>` (for example, `chore: merge PR#1 from chore/claude-setup`).
- **Local merges:** `.githooks/prepare-commit-msg` turns Git's default subject (`Merge branch '<branch>'`) into `chore: merge branch '<branch>'`.
- **Ready to copy:** give the title, the description and the merge commit title each in its own code block (`text` for the titles, `markdown` for the description), so the maintainer pastes them into GitHub's forms unchanged.

### Description

- **Keep it short:** at most four bullets, one line each. One bullet per group of related commits, not per commit; add a reason only when it is not obvious.
- **Leave the details out:** no headings, commands, settings or file lists; the commits and the files hold them.
- **Link related pull requests:** include their full URLs, if there are any.
- **Reference issues at the end:** `Closes #<number>` when the pull request resolves a GitHub issue (or `Refs #<number>` when it does not). Without an issue, leave this out.
- **Attribution:** keep the "🤖 Generated with Claude Code" line.

For example, for a branch of seven commits:

```markdown
- Add the cloud engineer rules, the Terraform conventions and the Terraform, TFLint and `gcloud` permissions for Claude.
- Add the cloud architecture method and the GCP deployment roadmap.
- Start `NOTES_DEPLOYMENT_GCP.md`, and describe the deployment in `CLAUDE.md`.
- Run CI on pushes to `feature/gcp-deployment`.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
```
