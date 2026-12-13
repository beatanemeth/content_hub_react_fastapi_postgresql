# No real calls to GCP: the mock provider returns fake values. The random provider stays real:
# it runs only on the laptop, and mocks do not support its ephemeral password.
mock_provider "google" {}

variables {
  environment = "test"
  image_tag   = "test-tag"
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
