# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working in this repository. General working rules live in `.claude/rules/`.

<br>

## Project context

- **Purpose:** a learning project to rebuild a JSON REST API with **FastAPI** and **Python**, and its **React** client, commit by commit, from the reference repository `content_hub_react_fastapi_postgresql_aws` up to its tag v0.3.0. v0.1.0 built the mock session, the option routes and the post routes on in-memory data. v0.2.0 moved them to **PostgreSQL** with `asyncpg`, and added an exception handler for database errors and a CI workflow. v0.3.0 moves the backend into `backend/` and adds a React frontend with Vite and Tailwind CSS in `frontend/`. v0.4.0 deploys the app to **GCP** as one container, with **Docker** and **Terraform**, and documents one real run, from `apply` to `destroy`. v0.5.0 will deploy it to **AWS**.
- **Goals:** `brainstorming/INFO_BOOTSTRAP_<YYYY-MM-DD>.md` (local, git-ignored) are the starting files of the Claude set-up, one per run; the newest holds the current goals. They are the maintainer's own files: read them, never edit them.
- **Roadmap:** the backend ([evolution_roadmap_backend.md](docs/claude/evolution_roadmap_backend.md)) and the frontend ([evolution_roadmap_frontend.md](docs/claude/evolution_roadmap_frontend.md)) are done at v0.3.0; the contract is in [api_endpoints.md](docs/claude/api_endpoints.md). The GCP deployment ([evolution_roadmap_deployment_gcp.md](docs/claude/evolution_roadmap_deployment_gcp.md)) is done at v0.4.0; the design is in [cloud_architecture.md](docs/cloud_architecture.md), and the GCP plan in [cloud_architecture_gcp.md](docs/cloud_architecture_gcp.md). Its branches start from and merge into `feature/gcp-deployment`. One step of the roadmap is one step of the work.
- **A new tool or dependency:** propose its `.claude/settings.json` lines (allow its offline checks, ask before it changes anything, deny what acts outside the repository) and its `.gitignore` lines in the same change. Write them only after the maintainer agrees.
- **Branches, commits and pull requests:** through `/branch` and `/commit`; the conventions are in `.claude/skills/commit/conventions.md`.

<br>

## Repository layout

| Path                      | Holds                                                                                    |
| ------------------------- | ---------------------------------------------------------------------------------------- |
| `backend/app/`            | The FastAPI backend; `main.py` creates the app, `db.py` holds the pool                   |
| `backend/pyproject.toml`  | The dependencies, and the Ruff and Pyright settings; `uv.lock` next to it                |
| `frontend/`               | The React client (Vite, Tailwind CSS); Node.js is pinned with Volta in `package.json`    |
| `db/`                     | The SQL schema and seed script (`init/`) and the seed CSV files (`seed/`)                |
| `docker-compose.yaml`     | The PostgreSQL container (service `postgres`)                                            |
| `Dockerfile`              | The one image: the React build and the FastAPI app, on port 8080                         |
| `terraform/gcp/`          | The Terraform code: the module `modules/content_hub/` and the environment `envs/dev/`    |
| `.env.example`            | The variable names for Compose and the app (`DATABASE_URL`)                              |
| `blog.http`               | Manual requests for every endpoint (REST Client)                                         |
| `NOTES.md`                | The build log of the app                                                                 |
| `NOTES_DEPLOYMENT_GCP.md` | The build log of the GCP deployment                                                      |
| `README.md`               | The description of the repository for its readers                                        |
| `docs/notes/`             | The notes behind the design choices, linked from the API contract                        |
| `docs/runbook_gcp.md`     | The commands of one GCP run, from the logins to `destroy`; the reasons in `docs/notes/`  |
| `docs/real_run/`          | The cleaned records and screenshots of the real GCP run                                  |
| `docs/claude/`            | Reference docs for Claude, linked from the rules                                         |
| `.build/`                 | The raw records of a run, with the project ID; git-ignored                               |
| `LICENSE`                 | The MIT License for the code; the folders it does not cover are listed at its top        |
| `brainstorming/`          | The maintainer's local notes; git-ignored. Claude writes only in `brainstorming/claude/` |
| `.claude/`                | The rules, the skills and the permissions                                                |
| `.githooks/`              | The Git hooks (merge messages, no commits on `main`) and the local Git set-up            |

<br>

## Documentation

- [Python standard library](https://docs.python.org/3/library/index.html)
- [uv](https://docs.astral.sh/uv/)
- [Ruff](https://docs.astral.sh/ruff/)
- [Pyright](https://microsoft.github.io/pyright/)
- [NumPy Style](https://numpydoc.readthedocs.io/en/latest/format.html)
- [FastAPI](https://fastapi.tiangolo.com/)
- [Pydantic](https://docs.pydantic.dev/latest/)
- [Pydantic Settings](https://docs.pydantic.dev/latest/concepts/pydantic_settings/)
- [asyncpg](https://magicstack.github.io/asyncpg/current/)
- [PostgreSQL 18](https://www.postgresql.org/docs/18/index.html)
- [Docker Compose](https://docs.docker.com/compose/)
- [Dockerfile reference](https://docs.docker.com/reference/dockerfile/)
- [Terraform](https://developer.hashicorp.com/terraform/docs)
- [Terraform Google provider](https://registry.terraform.io/providers/hashicorp/google/latest/docs)
- [Terraform on Google Cloud](https://docs.cloud.google.com/docs/terraform/terraform-overview)
- [TFLint](https://github.com/terraform-linters/tflint)
- [Google Cloud documentation](https://cloud.google.com/docs)
- [MDN: HTTP status codes](https://developer.mozilla.org/en-US/docs/Web/HTTP/Status)
- [Conventional Commits](https://gist.github.com/qoomon/5dfcdf8eec66a051ecd85625518cfd13)
- [Conventional Branch](https://conventionalbranch.org/)

<br>

## Checks

Run in `backend/`. The settings are in `backend/pyproject.toml`.

```bash
uv run ruff check            # lint rules
uv run ruff format --check   # formatting, without changing files
uv run pyright               # type checks
```

Run in `frontend/`. The settings are in `eslint.config.js` and `.prettierrc.json`.

```bash
npm run lint                 # lint rules (ESLint)
npm run prettier             # formatting, without changing files
npm run build                # type checks (tsc -b), then the Vite build
```

Run in the repository root after changing the files they cover.

```bash
python3 -m json.tool .claude/settings.json > /dev/null   # settings: valid JSON
grep -rnP '(\x{2014}.*){3}|^(#|\|).*\x{2014}' --include='*.md' --exclude-dir=brainstorming --exclude-dir=node_modules .   # em dashes in excess or in headings and tables: prints nothing
```
