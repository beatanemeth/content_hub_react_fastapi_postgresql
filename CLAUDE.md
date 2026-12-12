# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working in this repository. General working rules live in `.claude/rules/`.

<br>

## Project context

- **Purpose:** a learning project to rebuild a JSON REST API with **FastAPI** and **Python**, commit by commit, from the reference repository `content_hub_react_fastapi_postgresql_aws` up to its tag v0.1.0: the mock session, the option routes and the post routes on in-memory data. **PostgreSQL** arrives after v0.1.0.
- **Goals:** `brainstorming/INFO_BOOTSTRAP_<YYYY-MM-DD>.md` (local, git-ignored) are the starting files of the Claude set-up, one per run; the newest holds the current goals. They are the maintainer's own files: read them, never edit them.
- **Roadmap:** Phase 1 of [evolution_roadmap_backend.md](docs/claude/evolution_roadmap_backend.md), with the contract in [api_endpoints.md](docs/claude/api_endpoints.md). The steps follow the reference's commits up to v0.1.0: `git -C ../content_hub_react_fastapi_postgresql_aws log --oneline --reverse v0.1.0` lists them, and `git -C ../content_hub_react_fastapi_postgresql_aws show <hash>` reads one. One step of the roadmap is one step of the work.
- **Rebuild plan:** the commit plan of the current version, which joins or splits the reference's commits (local, git-ignored): @brainstorming/claude/rebuild_plan_v1.md
- **A new tool or dependency:** propose its `.claude/settings.json` lines (allow its offline checks, ask before it changes anything, deny what acts outside the repository) and its `.gitignore` lines in the same change. Write them only after the maintainer agrees.
- **Branches, commits and pull requests:** through `/branch` and `/commit`; the conventions are in `.claude/skills/commit/conventions.md`.

<br>

## Repository layout

| Path             | Holds                                                                                    |
| ---------------- | ---------------------------------------------------------------------------------------- |
| `app/`           | Planned: the FastAPI backend; `main.py` creates the app                                  |
| `pyproject.toml` | Planned: the dependencies, and the Ruff and Pyright settings; `uv.lock` next to it       |
| `blog.http`      | Planned: manual requests for every endpoint (REST Client)                                |
| `NOTES.md`       | Planned: the build log                                                                   |
| `README.md`      | Planned: the description of the repository for its readers                               |
| `docs/notes/`    | The notes behind the design choices, linked from the API contract                        |
| `docs/claude/`   | Reference docs for Claude, linked from the rules                                         |
| `brainstorming/` | The maintainer's local notes; git-ignored. Claude writes only in `brainstorming/claude/` |
| `.claude/`       | The rules, the skills and the permissions                                                |
| `.githooks/`     | The Git hooks (merge messages, no commits on `main`) and the local Git set-up            |

<br>

## Documentation

- [Python standard library](https://docs.python.org/3/library/index.html)
- [uv](https://docs.astral.sh/uv/)
- [Ruff](https://docs.astral.sh/ruff/)
- [Pyright](https://microsoft.github.io/pyright/)
- [NumPy Style](https://numpydoc.readthedocs.io/en/latest/format.html)
- [FastAPI](https://fastapi.tiangolo.com/)
- [Pydantic](https://docs.pydantic.dev/latest/)
- [MDN: HTTP status codes](https://developer.mozilla.org/en-US/docs/Web/HTTP/Status)
- [Conventional Commits](https://gist.github.com/qoomon/5dfcdf8eec66a051ecd85625518cfd13)
- [Conventional Branch](https://conventionalbranch.org/)

<br>

## Checks

Run in the repository root. The settings are in `pyproject.toml`.

```bash
uv run ruff check            # lint rules
uv run ruff format --check   # formatting, without changing files
uv run pyright               # type checks
```

Run in the repository root after changing the files they cover.

```bash
python3 -m json.tool .claude/settings.json > /dev/null   # settings: valid JSON
grep -rnP '(\x{2014}.*){3}|^(#|\|).*\x{2014}' --include='*.md' --exclude-dir=brainstorming .   # em dashes in excess or in headings and tables: prints nothing
```
