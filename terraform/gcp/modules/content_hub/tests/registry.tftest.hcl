# No real calls to GCP: the mock provider returns fake values.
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
    condition     = google_artifact_registry_repository.app.repository_id == "content-hub-test-app"
    error_message = "The repository ID must start with content-hub-<env>-."
  }
}
