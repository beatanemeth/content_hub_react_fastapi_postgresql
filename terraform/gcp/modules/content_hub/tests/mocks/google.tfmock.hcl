# Fake values in the format the provider checks; a random string is not a valid IAM member.
mock_resource "google_service_account" {
  defaults = {
    email  = "content-hub-test-app@test-project.iam.gserviceaccount.com"
    member = "serviceAccount:content-hub-test-app@test-project.iam.gserviceaccount.com"
  }
}
