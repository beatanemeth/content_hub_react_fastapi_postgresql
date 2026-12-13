# The identity that Cloud Run runs the app as; its grants come with the database and the secret.
resource "google_service_account" "app" {
  account_id   = "${local.name_prefix}-app"
  display_name = "Content Hub app (${var.environment})"
  project      = var.project_id
}

# Cloud SQL grants this role only on the whole project, not on one instance.
resource "google_project_iam_member" "app_sql_client" {
  project = var.project_id
  role    = "roles/cloudsql.client"
  member  = google_service_account.app.member
}

# Read access on the one secret only, not on every secret in the project.
resource "google_secret_manager_secret_iam_member" "app_database_url" {
  project   = var.project_id
  secret_id = google_secret_manager_secret.database_url.secret_id
  role      = "roles/secretmanager.secretAccessor"
  member    = google_service_account.app.member
}
