# Lab 2a: security groups. A chain, where each layer accepts traffic only from the one in front.
# The console adds an "allow everything out" rule for you. Terraform does not, so you write it here.

# ---- Load balancer: only CloudFront may call it (changed in lab 4) ----

resource "aws_security_group" "alb" {
  name        = "shortener-alb"
  description = "Visitors to the load balancer"
  vpc_id      = aws_vpc.main.id
  tags        = { Name = "shortener-alb" }
}

# CloudFront makes this security group for you, when it makes its private connection (see edge.tf).
data "aws_security_group" "cloudfront" {
  vpc_id = aws_vpc.main.id
  name   = "CloudFront-VPCOrigins-Service-SG"

  depends_on = [aws_cloudfront_vpc_origin.main]
}

# Until lab 3, this rule said "from anywhere". Now the internet can't reach the load balancer at all.
resource "aws_vpc_security_group_ingress_rule" "alb_from_cloudfront" {
  security_group_id            = aws_security_group.alb.id
  description                  = "HTTPS from CloudFront"
  referenced_security_group_id = data.aws_security_group.cloudfront.id
  ip_protocol                  = "tcp"
  from_port                    = 443
  to_port                      = 443
}

# It only ever needs to call the app servers.
resource "aws_vpc_security_group_egress_rule" "alb_to_app" {
  security_group_id            = aws_security_group.alb.id
  description                  = "To the app servers"
  referenced_security_group_id = aws_security_group.app.id
  ip_protocol                  = "tcp"
  from_port                    = 8000
  to_port                      = 8000
}

# ---- App servers: only the load balancer may call them ----

resource "aws_security_group" "app" {
  name        = "shortener-app"
  description = "Load balancer to the app"
  vpc_id      = aws_vpc.main.id
  tags        = { Name = "shortener-app" }
}

resource "aws_vpc_security_group_ingress_rule" "app_from_alb" {
  security_group_id            = aws_security_group.app.id
  description                  = "From the load balancer"
  referenced_security_group_id = aws_security_group.alb.id
  ip_protocol                  = "tcp"
  from_port                    = 8000
  to_port                      = 8000
}

# They download the image, read the secret and send logs, so they may call out.
resource "aws_vpc_security_group_egress_rule" "app_out" {
  security_group_id = aws_security_group.app.id
  description       = "Anywhere"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1" # every protocol
}

# ---- Database: only the app servers may call it, until lab 5 deletes it. DynamoDB has no security group ----

resource "aws_security_group" "db" {
  count = local.has_postgres ? 1 : 0

  name        = "shortener-db"
  description = "App to the database"
  vpc_id      = aws_vpc.main.id
  tags        = { Name = "shortener-db" }
}

resource "aws_vpc_security_group_ingress_rule" "db_from_app" {
  count = local.has_postgres ? 1 : 0

  security_group_id            = aws_security_group.db[0].id
  description                  = "From the app servers"
  referenced_security_group_id = aws_security_group.app.id
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
}
