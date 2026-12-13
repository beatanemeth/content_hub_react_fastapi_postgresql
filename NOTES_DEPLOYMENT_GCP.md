# Notes: deployment to GCP

This file is the build log of the GCP deployment: the files, the key settings and the one-off commands, in the order they were built. The design and the phases are in [evolution_roadmap_deployment_gcp.md](docs/claude/evolution_roadmap_deployment_gcp.md).

<br>

## Contents

1. [Set-up for the cloud deployment](#1-set-up-for-the-cloud-deployment)

<br>

## 1. Set-up for the cloud deployment

- **For Claude:** the cloud engineer rules, the Terraform conventions and the permissions for the Terraform, TFLint and `gcloud` commands, in [.claude/](.claude/).
- **The method and the plan:** [cloud_architecture.md](docs/claude/cloud_architecture.md) takes the local app to a cloud architecture; [evolution_roadmap_deployment_gcp.md](docs/claude/evolution_roadmap_deployment_gcp.md) applies it to GCP.
- **CI:** the workflow also runs on pushes to `feature/gcp-deployment`.
