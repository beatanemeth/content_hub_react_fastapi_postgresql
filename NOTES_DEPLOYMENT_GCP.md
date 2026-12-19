# Notes: deployment to GCP

This file is the build log of the GCP deployment: the files, the key settings and the one-off commands, in the order they were built. The design is in [cloud_architecture.md](docs/cloud_architecture.md) and [cloud_architecture_gcp.md](docs/cloud_architecture_gcp.md); the phases are in [evolution_roadmap_deployment_gcp.md](docs/claude/evolution_roadmap_deployment_gcp.md).

<br>

## Contents

1. [Set-up for the cloud deployment](#1-set-up-for-the-cloud-deployment)
2. [The app as one image](#2-the-app-as-one-image)
3. [The infrastructure as Terraform code](#3-the-infrastructure-as-terraform-code)
4. [The real run](#4-the-real-run)

<br>

## 1. Set-up for the cloud deployment

- **For Claude:** the cloud engineer rules, the Terraform conventions and the permissions for the Terraform, TFLint and `gcloud` commands, in [.claude/](.claude/).
- **The design and the plan:** [cloud_architecture.md](docs/cloud_architecture.md) takes the local app to a cloud architecture for every provider; [cloud_architecture_gcp.md](docs/cloud_architecture_gcp.md) applies it to GCP; [evolution_roadmap_deployment_gcp.md](docs/claude/evolution_roadmap_deployment_gcp.md) splits the work into phases.
- **CI:** the workflow also runs on pushes to `feature/gcp-deployment`.

<br>

## 2. The app as one image

- **The cookie:** `Secure` comes from the setting `is_cookie_secure` in [db.py](backend/app/db.py), on by default; only the local `.env` turns it off.
- **The React build:** [main.py](backend/app/main.py) serves `dist/assets` and, for any path outside `/api`, a file from `dist/` or `index.html`.
- **The seed:** [02-seed.sql](db/init/02-seed.sql) uses `psql`'s `\copy`, so a managed database needs no access to the CSV files.
- **The image:** a multi-stage [Dockerfile](Dockerfile): Node builds `dist/`, Python runs `fastapi run` on port `8080` as a non-root user. [.dockerignore](.dockerignore) is an allow list.
- **Compose:** [docker-compose.yaml](docker-compose.yaml) adds the `app` service on `127.0.0.1:8080`, started after a `pg_isready` healthcheck on `postgres:18.7`. [blog.http](blog.http) starts only `postgres`.

<br>

## 3. The infrastructure as Terraform code

- **Set-up:** [.gitignore](.gitignore) keeps out the working files, the state and the real values; one [.tflint.hcl](.tflint.hcl) covers every Terraform folder.
- **The dev environment:** [envs/dev/](terraform/gcp/envs/dev/) pins Terraform `~> 1.16` and the providers, keeps the state in Part A's bucket under `content-hub-dev` and calls the module.
- **The module:** [modules/content_hub/](terraform/gcp/modules/content_hub/) builds every cloud name from `content-hub-<env>` and creates 11 resources: the app's service account, the image registry, Cloud SQL (`db-f1-micro`) with its database and user, the `DATABASE_URL` secret, the two grants and the Cloud Run service.
- **No password in the state:** an ephemeral `random_password` goes write-only into the user and the secret.
- **Tests and CI:** a mocked test per file; a `terraform` job runs `fmt`, `validate`, `test` and TFLint, without GCP credentials. `terraform plan`: 11 to add.

<br>

## 4. The real run

- **The runbook:** [runbook_gcp.md](docs/runbook_gcp.md) holds the commands of one run, from the logins to `destroy`; [info_runbook_gcp.md](docs/notes/info_runbook_gcp.md) gives the reasons, under the same step numbers.
- **The records:** the cleaned copies are in [docs/real_run_gcp/manual/](docs/real_run_gcp/manual/), with a [README](docs/real_run_gcp/manual/README.md) that lists each file, what it shows and its command.
