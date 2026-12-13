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
    condition     = google_service_account.app.account_id == "content-hub-test-app"
    error_message = "The service account ID must start with content-hub-<env>-."
  }
}

# The grants go to the app's own identity, and the secret grant to the DATABASE_URL secret only.
run "grants" {
  command = apply

  assert {
    condition     = google_project_iam_member.app_sql_client.member == google_service_account.app.member
    error_message = "The Cloud SQL client role must go to the app's service account."
  }

  assert {
    condition     = google_secret_manager_secret_iam_member.app_database_url.member == google_service_account.app.member
    error_message = "The secret accessor role must go to the app's service account."
  }

  assert {
    condition     = google_secret_manager_secret_iam_member.app_database_url.secret_id == google_secret_manager_secret.database_url.secret_id
    error_message = "The secret accessor role must be on the DATABASE_URL secret only."
  }
}
