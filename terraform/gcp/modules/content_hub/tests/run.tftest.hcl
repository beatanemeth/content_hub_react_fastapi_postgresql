# No real calls to GCP: the mock provider returns fake values, in a valid format where needed.
mock_provider "google" {
  source = "./tests/mocks"
}

variables {
  environment = "test"
  image_tag   = "test-tag"
  project_id  = "test-project"
  region      = "europe-west1"
}

run "names" {
  command = plan

  assert {
    condition     = google_cloud_run_v2_service.app.name == "content-hub-test-app"
    error_message = "The service name must start with content-hub-<env>-."
  }
}

# The service runs as the app's identity, reads the DATABASE_URL secret and mounts this instance's socket.
run "links" {
  command = apply

  assert {
    condition     = google_cloud_run_v2_service.app.template[0].service_account == google_service_account.app.email
    error_message = "The service must run as the app's service account."
  }

  assert {
    # env is a set, so the entry is found by its name, not by an index.
    condition = one([
      for env in google_cloud_run_v2_service.app.template[0].containers[0].env :
      env.value_source[0].secret_key_ref[0].secret if env.name == "DATABASE_URL"
    ]) == google_secret_manager_secret.database_url.secret_id
    error_message = "DATABASE_URL must come from the DATABASE_URL secret."
  }

  assert {
    condition     = contains(google_cloud_run_v2_service.app.template[0].volumes[0].cloud_sql_instance[0].instances, google_sql_database_instance.main.connection_name)
    error_message = "The /cloudsql volume must mount this module's instance."
  }
}
