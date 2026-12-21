# --- network ----------------------------------------------------------
moved {
  from = aws_vpc.main
  to   = module.network.aws_vpc.main
}
moved {
  from = aws_internet_gateway.main
  to   = module.network.aws_internet_gateway.main
}
moved {
  from = aws_subnet.public
  to   = module.network.aws_subnet.public
}
moved {
  from = aws_subnet.private
  to   = module.network.aws_subnet.private
}
moved {
  from = aws_route_table.public
  to   = module.network.aws_route_table.public
}
moved {
  from = aws_route_table.private
  to   = module.network.aws_route_table.private
}
moved {
  from = aws_route_table_association.public
  to   = module.network.aws_route_table_association.public
}
moved {
  from = aws_route_table_association.private
  to   = module.network.aws_route_table_association.private
}

# --- security ---------------------------------------------------------
moved {
  from = aws_default_security_group.default
  to   = module.security.aws_default_security_group.default
}
moved {
  from = aws_security_group.app
  to   = module.security.aws_security_group.app
}
moved {
  from = aws_security_group.db
  to   = module.security.aws_security_group.db
}
moved {
  from = aws_vpc_security_group_ingress_rule.app_ssh_admin
  to   = module.security.aws_vpc_security_group_ingress_rule.app_ssh_admin
}
moved {
  from = aws_vpc_security_group_egress_rule.app_out
  to   = module.security.aws_vpc_security_group_egress_rule.app_out
}
moved {
  from = aws_vpc_security_group_egress_rule.app_to_db
  to   = module.security.aws_vpc_security_group_egress_rule.app_to_db
}
moved {
  from = aws_vpc_security_group_ingress_rule.db_from_app
  to   = module.security.aws_vpc_security_group_ingress_rule.db_from_app
}