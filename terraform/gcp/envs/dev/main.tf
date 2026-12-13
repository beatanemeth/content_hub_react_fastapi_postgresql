provider "google" {
  project = var.project_id
  region  = var.region
}

module "content_hub" {
  source = "../../modules/content_hub"

  environment = "dev"
  image_tag   = var.image_tag
  project_id  = var.project_id
  region      = var.region
}
