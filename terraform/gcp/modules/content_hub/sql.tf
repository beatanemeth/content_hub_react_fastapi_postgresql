# A deleted instance name can stay blocked for up to a week, so each new instance gets a new suffix.
resource "random_id" "instance_suffix" {
  byte_length = 4
}

resource "google_sql_database_instance" "main" {
  name                = "${local.name_prefix}-db-${random_id.instance_suffix.hex}"
  database_version    = "POSTGRES_18"
  region              = var.region
  project             = var.project_id
  deletion_protection = false

  settings {
    # The shared-core tier exists only in the Enterprise edition; PostgreSQL 16 and later default to Enterprise Plus.
    edition = "ENTERPRISE"
    tier    = "db-f1-micro"
  }
}

resource "google_sql_database" "main" {
  name     = "content_hub"
  instance = google_sql_database_instance.main.name
  project  = var.project_id
}

# Ephemeral: the password is never saved in the state or the plan. No special characters,
# because the password goes into the DATABASE_URL secret, where they would need URL encoding.
ephemeral "random_password" "db_user" {
  length  = 32
  special = false
}

resource "google_sql_user" "app" {
  name     = "content_hub"
  instance = google_sql_database_instance.main.name
  project  = var.project_id

  # Write-only: Terraform sends the password only when password_wo_version changes.
  password_wo         = ephemeral.random_password.db_user.result
  password_wo_version = 1

  # The user owns the tables after the seed, so PostgreSQL refuses to drop it;
  # terraform destroy leaves it, and deleting the instance removes it.
  deletion_policy = "ABANDON"
}
