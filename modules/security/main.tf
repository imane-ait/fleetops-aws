resource "aws_default_security_group" "default" {
  vpc_id = var.vpc_id

  tags = { Name = "${var.name_prefix}-default-locked" }
}

resource "aws_security_group" "app" {
  name        = "${var.name_prefix}-app"
  description = "EC2 app host: SSH from admin only, egress restricted"
  vpc_id      = var.vpc_id

  tags = { Name = "${var.name_prefix}-sg-app" }
}

resource "aws_security_group" "db" {
  name        = "${var.name_prefix}-db"
  description = "RDS: PostgreSQL from the app SG only, no egress"
  vpc_id      = var.vpc_id

  tags = { Name = "${var.name_prefix}-sg-db" }
}

resource "aws_vpc_security_group_ingress_rule" "app_ssh_admin" {
  security_group_id = aws_security_group.app.id
  description       = "SSH from admin IP only"
  ip_protocol       = "tcp"
  from_port         = 22
  to_port           = 22
  cidr_ipv4         = var.admin_cidr
}

resource "aws_vpc_security_group_egress_rule" "app_out" {
  for_each = { http = 80, https = 443 }

  security_group_id = aws_security_group.app.id
  description       = "Outbound ${each.key} for packages"
  ip_protocol       = "tcp"
  from_port         = each.value
  to_port           = each.value
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_egress_rule" "app_to_db" {
  security_group_id            = aws_security_group.app.id
  description                  = "PostgreSQL to the DB SG only"
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
  referenced_security_group_id = aws_security_group.db.id
}

resource "aws_vpc_security_group_ingress_rule" "db_from_app" {
  security_group_id            = aws_security_group.db.id
  description                  = "PostgreSQL from app SG only"
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
  referenced_security_group_id = aws_security_group.app.id
}