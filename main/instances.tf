locals {
  nodes = {
    a = {
      vpc_id    = module.vpc_a.vpc_id
      subnet_id = module.vpc_a.subnet_id
      peer_cidr = var.vpc_b_cidr
    }
    b = {
      vpc_id    = module.vpc_b.vpc_id
      subnet_id = module.vpc_b.subnet_id
      peer_cidr = var.vpc_a_cidr
    }
  }
}

data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

resource "aws_key_pair" "lab" {
  key_name   = "${var.project}-key"
  public_key = file(pathexpand(var.public_key_path))
}

resource "aws_security_group" "node" {
  for_each = local.nodes

  name        = "${var.project}-sg-${each.key}"
  description = "SSH from my IP, ICMP from the peer VPC"
  vpc_id      = each.value.vpc_id

  tags = { Name = "${var.project}-sg-${each.key}" }
}

resource "aws_vpc_security_group_ingress_rule" "ssh" {
  for_each = local.nodes

  security_group_id = aws_security_group.node[each.key].id
  cidr_ipv4         = "${var.my_ip}/32"
  ip_protocol       = "tcp"
  from_port         = 22
  to_port           = 22
}

resource "aws_vpc_security_group_ingress_rule" "icmp" {
  for_each = local.nodes

  security_group_id = aws_security_group.node[each.key].id
  cidr_ipv4         = each.value.peer_cidr
  ip_protocol       = "icmp"
  from_port         = -1
  to_port           = -1
}

# Terraform strips AWS's default egress rule, so declare it explicitly
resource "aws_vpc_security_group_egress_rule" "all" {
  for_each = local.nodes

  security_group_id = aws_security_group.node[each.key].id
  cidr_ipv4         = var.internet_cidr
  ip_protocol       = "-1"
}

resource "aws_instance" "node" {
  for_each = local.nodes

  ami                    = data.aws_ssm_parameter.al2023.insecure_value
  instance_type          = var.instance_type
  subnet_id              = each.value.subnet_id
  vpc_security_group_ids = [aws_security_group.node[each.key].id]
  key_name               = aws_key_pair.lab.key_name

  metadata_options {
    http_tokens = "required"
  }

  # Tags only: size and type stay at the AMI default (8 GiB gp3)
  root_block_device {
    tags = merge(local.tags, { Name = "${var.project}-ec2-${each.key}-root" })
  }

  tags = { Name = "${var.project}-ec2-${each.key}" }

  lifecycle {
    # A newly published AMI must not replace instances mid-lab
    ignore_changes = [ami]
  }
}
