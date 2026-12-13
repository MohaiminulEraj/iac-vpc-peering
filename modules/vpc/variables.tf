variable "name" {
  description = "Prefix for Name tags"
  type        = string
}

variable "vpc_cidr" {
  type = string
}

variable "subnet_cidr" {
  type = string
}

variable "internet_cidr" {
  description = "Destination of the default route through the internet gateway"
  type        = string
}
