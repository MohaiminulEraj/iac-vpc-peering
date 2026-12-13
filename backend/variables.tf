variable "region" {
  description = "AWS region for the state bucket and lock table"
  type        = string
  default     = "ap-southeast-1"
}

variable "project" {
  description = "Project name, used in resource names and the Project tag (lowercase)"
  type        = string
  default     = "iac-vpc-peering"

  validation {
    condition     = can(regex("^[a-z0-9-]{3,20}$", var.project))
    error_message = "project must be 3-20 characters: lowercase letters, digits, hyphens."
  }
}

variable "env" {
  description = "Value of the Env tag"
  type        = string
  default     = "lab"
}

variable "force_destroy" {
  description = "Set true only at teardown, so a versioned bucket can be deleted"
  type        = bool
  default     = false
}
