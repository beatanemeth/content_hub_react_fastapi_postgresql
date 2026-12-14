# The image store lives and dies with Part B: terraform destroy deletes the repository and its images.
resource "google_artifact_registry_repository" "app" {
  repository_id = "${local.name_prefix}-app"
  format        = "DOCKER"
  location      = var.region
  project       = var.project_id
}
