resource "google_secret_manager_secret" "database_url" {
  secret_id = "${local.name_prefix}-database-url"
  project   = var.project_id

  replication {
    auto {}
  }
}

resource "google_secret_manager_secret_version" "database_url" {
  secret = google_secret_manager_secret.database_url.id

  # Write-only, with the same ephemeral password as the user: the URL never reaches the state.
  # The host is the Unix socket that Cloud Run mounts under /cloudsql for the instance.
  secret_data_wo         = "postgres://${google_sql_user.app.name}:${ephemeral.random_password.db_user.result}@/${google_sql_database.main.name}?host=/cloudsql/${google_sql_database_instance.main.connection_name}"
  secret_data_wo_version = 1
}
