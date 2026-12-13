# Notes: deployment to GCP

This file is the build log of the GCP deployment: the files, the key settings and the one-off commands, in the order they were built. The design is in [cloud_architecture.md](docs/cloud_architecture.md) and [cloud_architecture_gcp.md](docs/cloud_architecture_gcp.md); the phases are in [evolution_roadmap_deployment_gcp.md](docs/claude/evolution_roadmap_deployment_gcp.md).

<br>

## Contents

1. [Set-up for the cloud deployment](#1-set-up-for-the-cloud-deployment)
2. [The app as one image](#2-the-app-as-one-image)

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
