# Terraform prints only the environment's outputs, so each module output is repeated here.
output "registry_uri" {
  description = "The registry path to push the app image to, before the image name and tag."
  value       = module.content_hub.registry_uri
}

output "service_url" {
  description = "The URL of the Cloud Run service; private, so open it through gcloud run services proxy."
  value       = module.content_hub.service_url
}

output "sql_connection_name" {
  description = "The Cloud SQL connection name, for the Cloud SQL Auth Proxy."
  value       = module.content_hub.sql_connection_name
}
