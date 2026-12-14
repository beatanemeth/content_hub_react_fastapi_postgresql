# The bucket comes from backend.hcl (terraform init -backend-config=backend.hcl);
# the prefix keeps this state apart from the other states in Part A's bucket.
terraform {
  backend "gcs" {
    prefix = "content-hub-dev"
  }
}
