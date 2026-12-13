output "registry_uri" {
  description = "The registry path to push the app image to, before the image name and tag."
  value       = google_artifact_registry_repository.app.registry_uri
}

output "service_url" {
  description = "The URL of the Cloud Run service; private, so open it through gcloud run services proxy."
  value       = google_cloud_run_v2_service.app.uri
}

output "sql_connection_name" {
  description = "The Cloud SQL connection name, for the Cloud SQL Auth Proxy."
  value       = google_sql_database_instance.main.connection_name
}
