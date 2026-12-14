variable "image_tag" {
  type        = string
  description = "The tag of the app image to deploy, such as the short commit hash; set it in terraform.tfvars."
}

variable "project_id" {
  type        = string
  description = "The ID of the GCP project that Part A provides; set it in terraform.tfvars."
}

variable "region" {
  type        = string
  description = "The GCP region of every regional resource."
  default     = "europe-west1"
}
