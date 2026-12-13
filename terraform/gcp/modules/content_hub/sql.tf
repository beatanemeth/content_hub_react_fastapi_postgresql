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
