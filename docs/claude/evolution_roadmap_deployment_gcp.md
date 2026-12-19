# Deployment roadmap: GCP with Terraform

This roadmap takes the app at `v0.3.0` from the laptop to GCP and releases the result as `v0.4.0`. The design, true for every provider, is in [cloud_architecture.md](../cloud_architecture.md); its GCP answers (the services, the roles, the commands, the module files and the cost) are in [cloud_architecture_gcp.md](../cloud_architecture_gcp.md). This roadmap turns them into branches. GCP resources are created only once, in the last phase; every check before it creates nothing and is free.

<br>

## The branches and phases

**Integration branch:** `feature/gcp-deployment`, from `main`. Each phase branch starts from it and merges back by pull request, with a merge commit. It merges into `main` when the deployment works end to end, as `v0.4.0`.

**Build log:** each branch adds its steps to `NOTES_DEPLOYMENT_GCP.md`, as a `docs` commit.

| Phase | Branch                     | Content                                                                                         |
| ----- | -------------------------- | ----------------------------------------------------------------------------------------------- |
| 1     | `chore/deployment-setup`   | The rules, the method, this roadmap, the settings, the commit scope, the CI filter, `CLAUDE.md` |
| 2     | `chore/app-preparation`    | The React build served by FastAPI, the cookie setting, the image, the `\copy` seed              |
| 3     | `chore/terraform`          | The `.gitignore` lines, `.tflint.hcl`, the writing rounds, the `terraform` CI job               |
| 4     | `chore/deployment-records` | The runbook, the real run, the records, the docs and the release                                |

### Phase 1: set-up

**Goal:** the method, the plan and the safety rules are in place before any deployment file exists.

- **Build:** `engineer_cloud.md` and `code_conventions_terraform.md` in `.claude/rules/`; `cloud_architecture.md` in `docs/`, this roadmap in `docs/claude/`; the Terraform, `gcloud` and TFLint rules in `settings.json`; the `terraform` scope in the commit conventions; CI on pushes to `feature/gcp-deployment`; `CLAUDE.md`.
- **Check:** CI runs on the first push to `feature/gcp-deployment`.

### Phase 2: the app as one image

**Goal:** the image that Cloud Run will run works on the laptop, and the seed works on a database without a server disk.

- **FastAPI serves the React build:** a `StaticFiles` mount for `dist/assets`, and a catch-all route, registered last, that answers `index.html` for client-side paths such as `/blog/3`. An unknown `/api/...` path keeps FastAPI's JSON `404`.
- **The cookie setting:** `Secure` comes from a setting, on by default. Only the local `.env` turns it off, because the REST Client extension does not treat `http://localhost` as secure.
- **`Dockerfile`** (multi-stage, in the root): Node builds `dist/`; Python installs the backend with `uv`, copies `dist/` in and runs FastAPI on port `8080`. Exact image tags; `linux/amd64`.
- **`.dockerignore`:** an allow list of what the `Dockerfile` copies.
- **`docker-compose.yaml`:** an `app` service on `127.0.0.1:8080` that waits for a `pg_isready` healthcheck on `postgres`; `postgres` gets the exact `postgres:18.7` tag.
- **The seed:** `02-seed.sql` uses `\copy`, so `psql` reads the CSV files from the laptop.
- **Check:** `docker compose up --build`: `http://localhost:8080` shows the home page; a reload on `/blog/1` shows the post; `curl -i http://localhost:8080/api/unknown` answers `404`; after `docker compose down -v` and `up -d postgres`, the init log shows the row count of every table.

### Phase 3: the infrastructure as Terraform code

**Goal:** Part B is written in Terraform and passes the offline checks. Nothing is created in GCP.

- **Before the first round (a command, not a commit):** the maintainer checks that `sqladmin` and `secretmanager` are enabled, and enables them if not.
- **Build:** the `.gitignore` lines for values, state and working files; `.tflint.hcl`; the writing rounds below, one commit per round, each with its mocked test; the `terraform` CI job (`fmt`, `validate`, `test`, `tflint`), Terraform `1.16.x`.
- **Check:** the offline checks pass on the laptop and in CI; the maintainer's `terraform plan` with the real backend shows `11 to add, 0 to change, 0 to destroy`. No `apply`.

**The writing rounds:** the files follow the order of their dependencies, and the module files are listed in [cloud_architecture_gcp.md](../cloud_architecture_gcp.md#the-module-files). After each round, `terraform plan` adds only the resources of that round, checked by name; `NOTES_DEPLOYMENT_GCP.md` records the real count.

1. **`envs/dev/`:** `versions.tf`, `backend.tf`, `variables.tf`, `main.tf` with the provider. `plan` shows no changes.
2. **The module skeleton:** `versions.tf`, `variables.tf`, `locals.tf`, and the module call. `validate` passes; `plan` shows no changes.
3. **`iam.tf`:** the service account.
4. **`registry.tf`:** the Artifact Registry repository.
5. **`sql.tf`:** the name suffix, the instance and the database.
6. **`sql.tf`:** the password and the user.
7. **`secrets.tf`:** the secret and its version.
8. **`iam.tf`:** the two grants.
9. **`run.tf`:** the Cloud Run service, and the outputs of the module and the environment.

### Phase 4: the runbook, the real run and the records

**Goal:** the deployed app works end to end with the seed data, is removed again, and the run is documented. This is the only phase that creates resources in GCP.

1. **`.gitignore` first:** the `.build/` line, before any command writes a record, because the raw records show the project ID.
2. **The runbook:** `docs/runbook_gcp.md`, with the reasons in `docs/notes/info_runbook_gcp.md`. It enters the codebase only after `terraform/` is merged, because it repeats the code's names, outputs and `plan` counts. It stays uncommitted until the run is over.
3. **The real run:** follow the runbook to `destroy`, from `feature/gcp-deployment`.
4. **After the run:** the runbook with its fixes; the cleaned records and the screenshots in `docs/real_run_gcp/manual/`; `NOTES_DEPLOYMENT_GCP.md`, `README.md` and `CLAUDE.md`; the version bump to `0.4.0`.

- **Check before the run:** the maintainer reads the whole runbook against the merged `terraform/` code: the names, the outputs, the `-target` address and the `plan` counts.
- **Check during the run:** `/api/blog` answers `200` with the seed posts through the proxy; the browser flow (login, create, edit, delete, logout) works; after `destroy`, `gcloud sql instances list` is empty.
- **Check after the run:** no committed file shows the project ID, the project number, an email address or billing details.
- **Stop the cost:** `terraform destroy` removes every resource of this app; Part A stays up.
