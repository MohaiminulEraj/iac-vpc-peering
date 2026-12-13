locals {
  # Two CIDRs overlap if they share a network address at the shorter prefix
  shorter_prefix = min(
    tonumber(split("/", var.vpc_a_cidr)[1]),
    tonumber(split("/", var.vpc_b_cidr)[1]),
  )
  cidrs_overlap = (
    cidrhost("${split("/", var.vpc_a_cidr)[0]}/${local.shorter_prefix}", 0) ==
    cidrhost("${split("/", var.vpc_b_cidr)[0]}/${local.shorter_prefix}", 0)
  )
}

resource "aws_vpc_peering_connection" "a_b" {
  vpc_id      = module.vpc_a.vpc_id
  peer_vpc_id = module.vpc_b.vpc_id
  auto_accept = true # same account and region

  tags = { Name = "${var.project}-pcx" }

  lifecycle {
    precondition {
      condition     = !local.cidrs_overlap
      error_message = "vpc_a_cidr and vpc_b_cidr must not overlap."
    }
  }
}

resource "aws_route" "a_to_b" {
  count = var.enable_a_to_b_route ? 1 : 0

  route_table_id            = module.vpc_a.route_table_id
  destination_cidr_block    = var.vpc_b_cidr
  vpc_peering_connection_id = aws_vpc_peering_connection.a_b.id
}

resource "aws_route" "b_to_a" {
  route_table_id            = module.vpc_b.route_table_id
  destination_cidr_block    = var.vpc_a_cidr
  vpc_peering_connection_id = aws_vpc_peering_connection.a_b.id
}
