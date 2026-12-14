resource "google_cloud_run_v2_service" "app" {
  name                = "${local.name_prefix}-app"
  location            = var.region
  project             = var.project_id
  deletion_protection = false

  template {
    service_account = google_service_account.app.email

    # One instance at most: the mock sessions live in the memory of one process.
    scaling {
      max_instance_count = 1
    }

    # The Cloud SQL socket that the host in DATABASE_URL points to.
    volumes {
      name = "cloudsql"

      cloud_sql_instance {
        instances = [google_sql_database_instance.main.connection_name]
      }
    }

    # The app listens on 8080, Cloud Run's default port, so no ports block.
    containers {
      image = "${google_artifact_registry_repository.app.registry_uri}/content-hub:${var.image_tag}"

      env {
        name = "DATABASE_URL"

        value_source {
          secret_key_ref {
            secret = google_secret_manager_secret.database_url.secret_id
            # The exact version, not "latest": a new version changes the plan instead of the next start.
            version = google_secret_manager_secret_version.database_url.version
          }
        }
      }

      volume_mounts {
        name       = "cloudsql"
        mount_path = "/cloudsql"
      }
    }
  }

  # The service starts only after its identity can reach the database and read the secret.
  depends_on = [
    google_project_iam_member.app_sql_client,
    google_secret_manager_secret_iam_member.app_database_url,
  ]
}
