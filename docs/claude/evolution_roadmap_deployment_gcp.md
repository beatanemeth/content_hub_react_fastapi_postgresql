# Deployment roadmap: GCP with Terraform

This roadmap takes the app at `v0.3.0` from the laptop to GCP and releases the result as `v0.4.0`. It applies the method in [cloud_architecture.md](cloud_architecture.md): Part 1 writes down the answers of each step for GCP, and Part 2 turns them into branches. GCP resources are created only once, in the last phase; every check before it creates nothing and is free.

<br>

## Part 1: the design

### Where everything lives

| What                     | On the laptop                                            | On GCP                                                                        |
| ------------------------ | -------------------------------------------------------- | ----------------------------------------------------------------------------- |
| **Frontend** (React)     | Vite dev server: `npm run dev`, port `5173`              | Inside the app container on Cloud Run; FastAPI serves the built files         |
| **Backend** (FastAPI)    | `uv run fastapi dev app/main.py`, port `8000`            | **Cloud Run** runs the container, at most one instance                        |
| **Database**             | `postgres:18` container: `docker compose up -d postgres` | **Cloud SQL** for PostgreSQL                                                  |
| **Tables and seed data** | Created from `db/init/` when the volume is empty         | Loaded once by hand: `psql` through the Cloud SQL Auth Proxy                  |
| **`DATABASE_URL`**       | The `.env` file                                          | **Secret Manager**; Cloud Run passes it to the app as an environment variable |
| **Docker image**         | Docker's image store on the laptop                       | **Artifact Registry**                                                         |
| **Address of the app**   | `http://localhost:5173`                                  | `http://localhost:8080`, through `gcloud run services proxy`                  |
| **Who the app is**       | Nobody: it runs as you                                   | A **service account** with two roles                                          |
| **Logs**                 | The terminals of `fastapi dev` and Compose               | **Cloud Logging**: the Cloud Run "Logs" tab                                   |
| **Terraform state**      | Not needed                                               | The Part A bucket, under the prefix `content-hub-dev`                         |

**Why one container:** one origin keeps the frontend's relative `/api` calls and the `samesite="lax"` cookie, with no CORS. The alternatives each add parts to create, pay for and destroy:

| Alternative                                          | What it would need                                                                          |
| ---------------------------------------------------- | ------------------------------------------------------------------------------------------- |
| **A second Cloud Run service** for the frontend      | Two origins: CORS, a cross-site cookie and an absolute API URL, or a load balancer in front |
| **A Cloud Storage bucket** for the files, with a CDN | A load balancer to share one domain with the API, which has a fixed monthly cost            |
| **Firebase Hosting** with a rewrite of `/api`        | Another product and another deploy tool                                                     |

### Part A

**Where it comes from:** the project of the pipeline repository (`../gcp-content-intelligence-platform_implementation/`), created by its `scripts/bootstrap.sh`: `gcloud` commands, run once, with no Terraform state. This repository never changes the pipeline repository.

| Part A provides         | Value                                                              |
| ----------------------- | ------------------------------------------------------------------ |
| **Project and billing** | The pipeline's project, with the Free Trial credit                 |
| **Budget alert**        | Alerts only; it never stops spending                               |
| **State bucket**        | `<project-id>-tfstate`; this app uses the prefix `content-hub-dev` |
| **Region**              | `europe-west1`                                                     |
| **APIs**                | Cloud Run and Artifact Registry, among others                      |

- **Missing APIs, a Part A request:** `sqladmin` and `secretmanager`. The maintainer enables them by hand with `gcloud services enable`, and the runbook records it. Never a `google_project_service` resource: `terraform destroy` would turn the API off for the whole project.
- **Never `gcloud projects delete`:** it removes Part A and the pipeline's state with it.

### The services

One row per box of the diagram in the method, with the answers to its questions.

| Box                | GCP service                 | Price for one run                           | Idle cost               | Lifetime |
| ------------------ | --------------------------- | ------------------------------------------- | ----------------------- | -------- |
| **App runner**     | Cloud Run                   | Free tier                                   | Scales to zero          | Part B   |
| **Database**       | Cloud SQL for PostgreSQL    | Charged per hour, from `apply` to `destroy` | Runs while it exists    | Part B   |
| **Secret store**   | Secret Manager              | Free tier                                   | None                    | Part B   |
| **Image store**    | Artifact Registry           | Free up to 0.5 GB of storage                | Storage only            | Part B   |
| **App identity**   | A service account           | Free                                        | None                    | Part B   |
| **Local proxy**    | `gcloud run services proxy` | Free                                        | Runs only on the laptop | None     |
| **Database proxy** | The Cloud SQL Auth Proxy    | Free                                        | Runs only on the laptop | None     |

- **Terraform:** every box of Part B has a resource in the `google` provider.
- **Cloud SQL choices:** PostgreSQL 18, edition `ENTERPRISE`, tier `db-f1-micro`, a 10 GB disk, no backups, a public IP with no authorised networks (only the Cloud SQL connectors reach it, through an IAM-checked tunnel). Each choice turns off what a demo does not need.

### The arrows

| Arrow | Who calls?                | On what?                           | Which role?                                                             |
| ----- | ------------------------- | ---------------------------------- | ----------------------------------------------------------------------- |
| **2** | The maintainer            | The Cloud Run service              | The maintainer's own project role; Terraform grants nothing             |
| **4** | The app's service account | Cloud SQL                          | `roles/cloudsql.client`, on the project: Cloud SQL grants it only there |
| **5** | The app's service account | The one secret with `DATABASE_URL` | `roles/secretmanager.secretAccessor`, on that secret only               |
| **6** | The maintainer            | The Artifact Registry repository   | The maintainer's own project role; `gcloud auth configure-docker`       |
| **7** | Cloud Run                 | The image in the same project      | A default: no grant needed                                              |

- **The access check:** Cloud Run asks for authentication by default. No `run.invoker` grant for `allUsers`, so the app is not public.
- **If the proxy is refused:** the maintainer's role lacks `run.routes.invoke`. The runbook says which role to add by hand (Cloud Run Invoker); it is not part of Terraform.

### The order of one run

| #   | Who            | What                     | Command, in short                                                                    |
| --- | -------------- | ------------------------ | ------------------------------------------------------------------------------------ |
| 1   | Terraform      | The registry only        | `terraform apply -target=module.content_hub.google_artifact_registry_repository.app` |
| 2   | The maintainer | Build and push the image | `docker build --platform linux/amd64`, `docker push`                                 |
| 3   | Terraform      | The rest of Part B       | `terraform apply`                                                                    |
| 4   | The maintainer | The tables and the data  | `cloud-sql-proxy`, then `psql -f` for `01-schema.sql` and `02-seed.sql`              |
| 5   | The maintainer | Open and check the app   | `gcloud run services proxy`, then the browser and `curl`                             |
| 6   | Terraform      | Remove Part B            | `terraform destroy`                                                                  |

- **The image tag:** the short commit hash of `feature/gcp-deployment`, passed as `image_tag`.
- **Before the tables:** Cloud Run starts, but the routes that read the database answer `500`. The first check uses `/docs`.
- **A permission error at the first start:** a new role can take minutes to take effect. Wait and run `terraform apply` again.

### The module files

Module inputs: `environment`, `image_tag`, `project_id`, `region`; no defaults in the module. Every cloud name starts with `local.name_prefix`, `content-hub-dev`: the service account and the Cloud Run service `content-hub-dev-app`, the secret `content-hub-dev-database-url`, the instance `content-hub-dev-db-<suffix>`. The database and its user keep the name `content_hub`.

| File          | Resources                                                                                                | Notes                                                                                                                                                     |
| ------------- | -------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `iam.tf`      | `google_service_account`, `google_project_iam_member`, `google_secret_manager_secret_iam_member`         | The identity and arrows 4 and 5                                                                                                                           |
| `registry.tf` | `google_artifact_registry_repository`                                                                    | In the Cloud Run region                                                                                                                                   |
| `sql.tf`      | `random_id`, `google_sql_database_instance`, `google_sql_database`, `random_password`, `google_sql_user` | The `random_id` suffix on the instance name; `deletion_protection = false`; `deletion_policy = "ABANDON"` on the user, who owns the tables after the seed |
| `secrets.tf`  | `google_secret_manager_secret`, `google_secret_manager_secret_version`                                   | `DATABASE_URL` with the Cloud SQL socket (`/cloudsql/<connection-name>`) as its host                                                                      |
| `run.tf`      | `google_cloud_run_v2_service`                                                                            | At most one instance; the `/cloudsql` volume; the secret by its exact version; `deletion_protection = false`; `depends_on` the two grants                 |

- **Outputs:** `registry_uri` (for the push), `service_url`, `sql_connection_name` (for the Auth Proxy); each repeated in the environment.
- **Secrets out of the state:** `google_sql_user` has `password_wo` and the secret version has `secret_data_wo`, each with a `_version` argument. Decide in round 4c whether to use them with an ephemeral `random_password`, or the normal `random_password` resource. With the ephemeral form, each count from round 4c on is one lower.

### The writing rounds

Each round ends with its check; the mocked tests grow with each round.

| Round  | Files                                                                                 | Check: `terraform plan`              |
| ------ | ------------------------------------------------------------------------------------- | ------------------------------------ |
| **1**  | `envs/dev/`: `versions.tf`, `backend.tf`, `variables.tf`, `main.tf` with the provider | No changes                           |
| **2**  | The module: `versions.tf`, `variables.tf`, `locals.tf`; the module call               | No changes; `validate` passes        |
| **3**  | `iam.tf`: the service account                                                         | 1 to add                             |
| **4a** | `registry.tf`                                                                         | 2 to add                             |
| **4b** | `sql.tf`: the suffix, the instance and the database                                   | 5 to add                             |
| **4c** | `sql.tf`: the password and the user                                                   | 7 to add                             |
| **4d** | `secrets.tf`                                                                          | 9 to add                             |
| **4e** | `iam.tf`: the two grants                                                              | 11 to add                            |
| **5**  | `run.tf`; the outputs of the module and the environment                               | 12 to add, 0 to change, 0 to destroy |

### The cost

| Service               | Expected cost                                                                           |
| --------------------- | --------------------------------------------------------------------------------------- |
| **Cloud SQL**         | The only real cost: `db-f1-micro` and a 10 GB disk, per hour, from `apply` to `destroy` |
| **Cloud Run**         | Free tier                                                                               |
| **Artifact Registry** | Free up to 0.5 GB                                                                       |
| **Secret Manager**    | Free tier                                                                               |

- **Confirm the Cloud SQL price** with Google's pricing calculator before the real run.
- **Paid by:** the Free Trial credit; check its end date in the Billing console before the real run.

<br>

## Part 2: the branches and phases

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

- **Build:** `engineer_cloud.md` and `code_conventions_terraform.md` in `.claude/rules/`; `cloud_architecture.md` and this roadmap in `docs/claude/`; the Terraform, `gcloud` and TFLint rules in `settings.json`; the `terraform` scope in the commit conventions; CI on pushes to `feature/gcp-deployment`; `CLAUDE.md`.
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
- **Build:** the `.gitignore` lines for values, state and working files; `.tflint.hcl`; the writing rounds above, one commit per round, each with its mocked test; the `terraform` CI job (`fmt`, `validate`, `test`, `tflint`), Terraform `1.16.x`.
- **Check:** the offline checks pass on the laptop and in CI; the maintainer's `terraform plan` with the real backend shows `12 to add, 0 to change, 0 to destroy`. No `apply`.

### Phase 4: the runbook, the real run and the records

**Goal:** the deployed app works end to end with the seed data, is removed again, and the run is documented. This is the only phase that creates resources in GCP.

1. **`.gitignore` first:** the `.build/` line, before any command writes a record, because the raw records show the project ID.
2. **The runbook:** `docs/runbook_gcp.md`, with the reasons in `docs/notes/info_runbook_gcp.md`. It enters the codebase only after `terraform/` is merged, because it repeats the code's names, outputs and `plan` counts. It stays uncommitted until the run is over.
3. **The real run:** follow the runbook to `destroy`, from `feature/gcp-deployment`.
4. **After the run:** the runbook with its fixes; the cleaned records and the screenshots in `docs/real-run/gcp/`; `NOTES_DEPLOYMENT_GCP.md`, `README.md` and `CLAUDE.md`; the version bump to `0.4.0`.

- **Check before the run:** the maintainer reads the whole runbook against the merged `terraform/` code: the names, the outputs, the `-target` address and the `plan` counts.
- **Check during the run:** `/api/blog` answers `200` with the seed posts through the proxy; the browser flow (login, create, edit, delete, logout) works; after `destroy`, `gcloud sql instances list` is empty.
- **Check after the run:** no committed file shows the project ID, the project number, an email address or billing details.
- **Stop the cost:** `terraform destroy` removes every resource of this app; Part A stays up.
