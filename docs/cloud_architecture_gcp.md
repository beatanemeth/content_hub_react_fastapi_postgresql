# The Content Hub app: the GCP architecture

This document applies [cloud_architecture.md](cloud_architecture.md) to GCP: it names a service for each box, a role for each arrow, and the commands, files and costs of one run. The design itself, true for every provider, lives in that file.

<br>

## Where everything lives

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

<br>

## Part A

**Where it comes from:** the maintainer creates it once, by hand, with the `gcloud` commands of the [platform set-up runbook](deploy_gcp/manual/runbook_part_a_platform_setup.md). It has no Terraform state.

| Part A provides         | Value                                                              |
| ----------------------- | ------------------------------------------------------------------ |
| **Project and billing** | One GCP project, with the Free Trial credit                        |
| **Budget alert**        | Alerts only; it never stops spending                               |
| **State bucket**        | `<project-id>-tfstate`; this app uses the prefix `content-hub-dev` |
| **Region**              | `europe-west1`                                                     |
| **APIs**                | The 7 that Part B uses, and the Billing Budget API                 |

- **APIs belong to Part A:** the maintainer enables them by hand with `gcloud services enable`. Never a `google_project_service` resource: `terraform destroy` would turn the API off for the whole project.
- **Never `gcloud projects delete` after a run:** it removes Part A, with the state of every app in its bucket. Delete the project only when it is finished.

<br>

## The services

One row per box of the diagram in [3. Generic parts and a diagram](cloud_architecture.md#3-generic-parts-and-a-diagram), with the answers to the questions in [4. A service for each part](cloud_architecture.md#4-a-service-for-each-part).

| Box                | GCP service                 | Price for one run                           | Idle cost               | Lifetime |
| ------------------ | --------------------------- | ------------------------------------------- | ----------------------- | -------- |
| **App runner**     | Cloud Run                   | Free tier                                   | Scales to zero          | Part B   |
| **Database**       | Cloud SQL for PostgreSQL    | Charged per hour, from `apply` to `destroy` | Runs while it exists    | Part B   |
| **Secret store**   | Secret Manager              | Free tier                                   | None                    | Part B   |
| **Image store**    | Artifact Registry           | Free up to 0.5 GB of storage                | Storage only            | Part B   |
| **App identity**   | A service account           | Free                                        | None                    | Part B   |
| **Local proxy**    | `gcloud run services proxy` | Free                                        | Runs only on the laptop | None     |
| **Database proxy** | The Cloud SQL Auth Proxy    | Free                                        | Runs only on the laptop | None     |

**Terraform:** every box of Part B has a resource in the `google` provider.

### Decision 1: the app runner

**Cloud Run:** a container with a web address. Terraform gives it the container image and a few settings.

- **Fit:** it runs one container from an image, which is how the app is packaged.
- **One instance at most:** the mock login keeps its sessions in memory, so a second instance would not share them.
- **Cost:** it is in the free tier and scales to zero, so it costs nothing while nobody uses it.
- **Private by default:** it asks for authentication unless access is granted to `allUsers`, so the access check needs no extra resource.

**Why one container:** one origin keeps the frontend's relative `/api` calls and the `samesite="lax"` cookie, with no CORS. The alternatives each add parts to create, pay for and destroy:

| Alternative                                          | What it would need                                                                          |
| ---------------------------------------------------- | ------------------------------------------------------------------------------------------- |
| **A second Cloud Run service** for the frontend      | Two origins: CORS, a cross-site cookie and an absolute API URL, or a load balancer in front |
| **A Cloud Storage bucket** for the files, with a CDN | A load balancer to share one domain with the API, which has a fixed monthly cost            |
| **Firebase Hosting** with a rewrite of `/api`        | Another product and another deploy tool                                                     |

### Decision 2: the database

**Cloud SQL for PostgreSQL:** a managed PostgreSQL server. Terraform creates the instance, the database and the user; the maintainer loads the schema and the data.

- **Fit:** it runs PostgreSQL 18, the same version as the local container, so `db/init/` runs unchanged apart from the seed.
- **Cost:** it is the only real cost of the run. It is charged per hour from `apply` to `destroy`, so the run stays short.
- **Choices:** edition `ENTERPRISE`, tier `db-f1-micro`, a 10 GB disk, no backups, and a public IP with no authorised networks. Only the Cloud SQL connectors reach it, through an IAM-checked tunnel. Each choice turns off what a demo does not need.

### Decision 3: the secret store

**Secret Manager:** a store of secrets with versions and its own permissions. Terraform creates one secret and one permission.

- **Fit:** Cloud Run passes the secret to the app as the `DATABASE_URL` environment variable, so the app code does not change.
- **Smallest scope:** the app's service account may read this one secret, not every secret in the project.
- **Cost:** it is in the free tier.

### Decision 4: the image store

**Artifact Registry:** an image store inside the GCP project. Terraform creates one repository.

- **Fit:** Cloud Run pulls images from it in the same project with its default permissions, so arrow 7 needs no grant.
- **Cost:** it is free up to 0.5 GB of storage.
- **Lifetime:** it belongs to Part B and is destroyed with it, so no image is left behind.

### Decision 5: the access check

**The Cloud Run IAM check with the `gcloud` proxy:** the app opens on `localhost`, only for the signed-in `gcloud` account. One command runs while the app is in use.

```bash
gcloud run services proxy <service> --region=<region>   # then open http://localhost:8080
```

- **Fit:** the proxy adds the maintainer's identity to each request, which a browser does not do by itself ([Cloud Run: test a private service](https://docs.cloud.google.com/run/docs/authenticating/developers)).
- **The cookie:** the app is served on `localhost`, where browsers accept a `Secure` cookie over `http`.
- **Cost:** it is free, and nothing is created in the cloud.

<br>

## The result

Every box from [3. Generic parts and a diagram](cloud_architecture.md#3-generic-parts-and-a-diagram) now has a service. The arrows keep their numbers.

```text
USING THE APP

You (browser) ──1──> [ gcloud proxy ] ──2──> [ Cloud Run IAM check ] ──3──> [ Cloud Run, 1 instance  ] ──4──> [ Cloud SQL for PostgreSQL ]
                     [ (laptop)     ]                                        [ FastAPI + React files ]
                                                                                         │
                                                                                         5
                                                                                         v
                                                                                [ Secret Manager ]

DEPLOYING THE APP

You (laptop) ──6──> [ Artifact Registry ] ──7──> [ Cloud Run ]
```

![GCP architecture: the gcloud proxy, Cloud Run, Cloud SQL, Secret Manager and Artifact Registry](assets/architecture_gcp.png)

<br>

## The arrows

| Arrow | Who calls?                | On what?                           | Which role?                                                             |
| ----- | ------------------------- | ---------------------------------- | ----------------------------------------------------------------------- |
| **2** | The maintainer            | The Cloud Run service              | The maintainer's own project role; Terraform grants nothing             |
| **4** | The app's service account | Cloud SQL                          | `roles/cloudsql.client`, on the project: Cloud SQL grants it only there |
| **5** | The app's service account | The one secret with `DATABASE_URL` | `roles/secretmanager.secretAccessor`, on that secret only               |
| **6** | The maintainer            | The Artifact Registry repository   | The maintainer's own project role; `gcloud auth configure-docker`       |
| **7** | Cloud Run                 | The image in the same project      | A default: no grant needed                                              |

- **Arrows 1 and 3 need no role:** arrow 1 stays on the laptop, and arrow 3 stays inside Cloud Run.
- **The access check:** Cloud Run asks for authentication by default. No `run.invoker` grant for `allUsers`, so the app is not public.
- **If the proxy is refused:** the maintainer's role lacks `run.routes.invoke`. The runbook says which role to add by hand (Cloud Run Invoker); it is not part of Terraform.

<br>

## Deployment from GitHub Actions

The app and its arrows stay the same. Only the caller changes: a workflow run on GitHub does what the maintainer does on the laptop, with the [runbooks in github_actions/](deploy_gcp/github_actions/runbook_part_b_deployment.md).

```text
Workflow run ──8──> [ Deployer (service account) ] ──6──> [ Artifact Registry ] ──7──> [ Cloud Run ]
                                 │
                                 9
                                 v
                    [ Every resource of Part B, the state bucket ]
```

| Arrow | Who calls?        | On what?                                 | Which role?                                                                  |
| ----- | ----------------- | ---------------------------------------- | ---------------------------------------------------------------------------- |
| **2** | The deployer      | The Cloud Run service, in the checks     | `roles/run.admin`; the browser checks still use the maintainer's own role    |
| **6** | The deployer      | The Artifact Registry repository         | `roles/artifactregistry.admin`                                               |
| **8** | This repository's workflow runs | The deployer               | `roles/iam.workloadIdentityUser`, through Workload Identity Federation: no key |
| **9** | The deployer      | Part B's resources and the state bucket  | The table below, not `Owner`                                                 |

| Role of the deployer                      | Needed for                                                      |
| ----------------------------------------- | --------------------------------------------------------------- |
| `roles/artifactregistry.admin`            | The registry and the image push                                 |
| `roles/cloudsql.admin`                    | The instance, the database, the user and the Auth Proxy         |
| `roles/secretmanager.admin`               | The secret, its one grant and its value for the seed            |
| `roles/run.admin`                         | The service and the checks that call it                         |
| `roles/iam.serviceAccountAdmin`           | The app's service account                                       |
| `roles/iam.serviceAccountUser`            | Running Cloud Run as the app's service account                  |
| `roles/resourcemanager.projectIamAdmin`   | Arrow 4's grant; a condition allows only `roles/cloudsql.client` |
| `roles/logging.viewer`                    | The app's logs after a failed run                               |
| `roles/serviceusage.serviceUsageConsumer` | Calling the project's APIs                                      |
| `roles/storage.objectAdmin`               | The Terraform state, on the state bucket only                   |

- **The access belongs to Part A:** the deployer outlives every run, and Part B cannot create the identity that deploys it. A script creates it once, with two more APIs (`iamcredentials` and `sts`); see the [platform set-up](deploy_gcp/github_actions/runbook_part_a_platform_setup.md#2-create-the-access).
- **An accepted risk:** most of these roles cover the whole project. This is acceptable for one maintainer and a demo; a team would use a separate project.

<br>

## The order of one run

The stages are those in [5. The order](cloud_architecture.md#5-the-order); the app changes of stage 0 are done before the first run.

| Stage | Who            | What                     | Command, in short                                                                    |
| ----- | -------------- | ------------------------ | ------------------------------------------------------------------------------------ |
| 1     | Terraform      | The registry only        | `terraform apply -target=module.content_hub.google_artifact_registry_repository.app` |
| 1     | The maintainer | Build and push the image | `docker build --platform linux/amd64`, `docker push`                                 |
| 1     | Terraform      | The rest of Part B       | `terraform apply`                                                                    |
| 2     | The maintainer | The tables and the data  | `cloud-sql-proxy`, then `psql -f` for `01-schema.sql` and `02-seed.sql`              |
| 3     | The maintainer | Open and check the app   | `gcloud run services proxy`, then the browser and `curl`                             |
| 4     | Terraform      | Remove Part B            | `terraform destroy`                                                                  |

**From GitHub Actions:** the Deploy workflow runs stages 1 and 2 and the API checks of stage 3, the maintainer does the browser checks, and the Destroy workflow runs stage 4.

- **The push, two applies:** the first apply creates only the registry, and the second the rest of Part B. Cloud Run is then created once, with the real image, instead of starting with a placeholder and changing afterwards.
- **The image tag:** the short commit hash of `feature/gcp-deployment`, passed as `image_tag`.
- **Before the tables:** Cloud Run starts, but the routes that read the database answer `500`. The first check uses `/docs`.
- **A permission error at the first start:** a new role takes [typically 2 minutes, sometimes 7 or more](https://docs.cloud.google.com/iam/docs/access-change-propagation) to take effect. Wait and run `terraform apply` again.

<br>

## The module files

Module inputs: `environment`, `image_tag`, `project_id`, `region`; no defaults in the module. Every cloud name starts with `local.name_prefix`, `content-hub-dev`: the service account and the Cloud Run service `content-hub-dev-app`, the secret `content-hub-dev-database-url`, the instance `content-hub-dev-db-<suffix>`. The database and its user keep the name `content_hub`.

| File          | Resources                                                                                                | Notes                                                                                                                                                     |
| ------------- | -------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `iam.tf`      | `google_service_account`, `google_project_iam_member`, `google_secret_manager_secret_iam_member`         | The identity and arrows 4 and 5                                                                                                                           |
| `registry.tf` | `google_artifact_registry_repository`                                                                    | In the Cloud Run region                                                                                                                                   |
| `sql.tf`      | `random_id`, `google_sql_database_instance`, `google_sql_database`, `random_password`, `google_sql_user` | The `random_id` suffix on the instance name; `deletion_protection = false`; `deletion_policy = "ABANDON"` on the user, who owns the tables after the seed |
| `secrets.tf`  | `google_secret_manager_secret`, `google_secret_manager_secret_version`                                   | `DATABASE_URL` with the Cloud SQL socket (`/cloudsql/<connection-name>`) as its host                                                                      |
| `run.tf`      | `google_cloud_run_v2_service`                                                                            | At most one instance; the `/cloudsql` volume; the secret by its exact version; `deletion_protection = false`; `depends_on` the two grants                 |

- **Outputs:** `registry_uri` (for the push), `service_url`, `sql_connection_name` (for the Auth Proxy); each repeated in the environment.
- **Secrets out of the state:** `google_sql_user` has `password_wo` and the secret version has `secret_data_wo`, each with a `_version` argument. An ephemeral `random_password` goes write-only into the user and the secret.

<br>

## The cost

| Service               | Expected cost                                                                           |
| --------------------- | --------------------------------------------------------------------------------------- |
| **Cloud SQL**         | The only real cost: `db-f1-micro` and a 10 GB disk, per hour, from `apply` to `destroy` |
| **Cloud Run**         | Free tier                                                                               |
| **Artifact Registry** | Free up to 0.5 GB                                                                       |
| **Secret Manager**    | Free tier                                                                               |

- **Confirm the Cloud SQL price** with Google's pricing calculator before the real run.
- **Paid by:** the Free Trial credit; check its end date in the Billing console before the real run.
