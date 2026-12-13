# No real calls to GCP: the mock providers return fake values.
mock_provider "google" {}
mock_provider "random" {}

variables {
  environment = "test"
  project_id  = "test-project"
  region      = "europe-west1"
}

run "names" {
  command = plan

  assert {
    condition     = startswith(google_sql_database_instance.main.name, "content-hub-test-db-")
    error_message = "The instance name must start with content-hub-<env>-db-."
  }
}
