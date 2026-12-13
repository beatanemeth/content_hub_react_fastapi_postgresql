variable "environment" {
  type        = string
  description = "The environment, used in the cloud names, such as dev, staging or prod."
}

variable "image_tag" {
  type        = string
  description = "The tag of the app image in the registry, such as the short commit hash."
}

variable "project_id" {
  type        = string
  description = "The ID of the GCP project that Part A provides."
}

variable "region" {
  type        = string
  description = "The GCP region of every regional resource."
}
