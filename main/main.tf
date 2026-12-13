module "vpc_a" {
  source = "../modules/vpc"

  name          = "${var.project}-a"
  vpc_cidr      = var.vpc_a_cidr
  subnet_cidr   = var.vpc_a_subnet_cidr
  internet_cidr = var.internet_cidr
}

module "vpc_b" {
  source = "../modules/vpc"

  name          = "${var.project}-b"
  vpc_cidr      = var.vpc_b_cidr
  subnet_cidr   = var.vpc_b_subnet_cidr
  internet_cidr = var.internet_cidr
}
