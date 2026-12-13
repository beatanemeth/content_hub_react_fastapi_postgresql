# The identity that Cloud Run runs the app as; its grants come with the database and the secret.
resource "google_service_account" "app" {
  account_id   = "${local.name_prefix}-app"
  display_name = "Content Hub app (${var.environment})"
  project      = var.project_id
}
