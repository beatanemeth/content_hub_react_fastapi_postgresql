# No real calls to GCP: the mock provider returns fake values.
mock_provider "google" {}

variables {
  environment = "test"
  project_id  = "test-project"
  region      = "europe-west1"
}

run "names" {
  command = plan

  assert {
    condition     = google_service_account.app.account_id == "content-hub-test-app"
    error_message = "The service account ID must start with content-hub-<env>-."
  }
}
