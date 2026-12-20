resource "aws_default_security_group" "default" {
  vpc_id = aws_vpc.main.id
  tags   = { Name = "fleetops-default-locked" }
}

resource "aws_security_group" "app" {
  name        = "fleetops-app"
  description = "EC2 app host: SSH from admin only, egress restricted"
  vpc_id      = aws_vpc.main.id
  tags        = { Name = "fleetops-sg-app" }
}

resource "aws_security_group" "db" {
  name        = "fleetops-db"
  description = "RDS: PostgreSQL from the app SG only, no egress"
  vpc_id      = aws_vpc.main.id

  tags = { Name = "fleetops-sg-db" }
}

# --- Rules: SG app ----------------------------------------------------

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

# --- Rules: SG db -----------------------------------------------------

resource "aws_vpc_security_group_ingress_rule" "db_from_app" {
  security_group_id            = aws_security_group.db.id
  description                  = "PostgreSQL from app SG only"
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
  referenced_security_group_id = aws_security_group.app.id
}

  