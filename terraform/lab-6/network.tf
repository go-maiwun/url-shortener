# Lab 2a: the network, for the servers. The last step of lab 6a deletes all of it, because Lambda needs none.

locals {
  # The number is the zone's place in the address plan, so zone b is 10.0.1.0, 10.0.11.0 and 10.0.31.0.
  zones = local.has_servers ? { a = 0, b = 1, c = 2 } : {}
}

resource "aws_vpc" "main" {
  count = local.has_servers ? 1 : 0

  cidr_block           = "10.0.0.0/16"
  enable_dns_hostnames = true

  tags = { Name = "shortener-vpc" }
}

resource "aws_internet_gateway" "main" {
  count = local.has_servers ? 1 : 0

  vpc_id = aws_vpc.main[0].id

  tags = { Name = "shortener-igw" }
}

# ---- Subnets. "for_each" makes one for every zone in the list above ----

resource "aws_subnet" "public" {
  for_each = local.zones

  vpc_id            = aws_vpc.main[0].id
  availability_zone = "${var.region}${each.key}"
  cidr_block        = "10.0.${each.value}.0/24"

  tags = { Name = "shortener-public-${each.key}" }
}

resource "aws_subnet" "app" {
  for_each = local.zones

  vpc_id            = aws_vpc.main[0].id
  availability_zone = "${var.region}${each.key}"
  cidr_block        = "10.0.${10 + each.value}.0/24"

  tags = { Name = "shortener-app-${each.key}" }
}

# New in lab 4: private subnets for the load balancer. The public subnets now hold only the NAT Gateway.
resource "aws_subnet" "lb" {
  for_each = local.zones

  vpc_id            = aws_vpc.main[0].id
  availability_zone = "${var.region}${each.key}"
  cidr_block        = "10.0.${30 + each.value}.0/24"

  tags = { Name = "shortener-lb-${each.key}" }
}

# ---- Route tables, one per layer ----

resource "aws_route_table" "public" {
  count = local.has_servers ? 1 : 0

  vpc_id = aws_vpc.main[0].id
  tags   = { Name = "shortener-public-rt" }
}

resource "aws_route_table" "app" {
  count = local.has_servers ? 1 : 0

  vpc_id = aws_vpc.main[0].id
  tags   = { Name = "shortener-app-rt" }
}

# New in lab 4.
resource "aws_route_table" "lb" {
  count = local.has_servers ? 1 : 0

  vpc_id = aws_vpc.main[0].id
  tags   = { Name = "shortener-lb-rt" }
}

resource "aws_route_table_association" "public" {
  for_each = aws_subnet.public

  subnet_id      = each.value.id
  route_table_id = aws_route_table.public[0].id
}

resource "aws_route_table_association" "app" {
  for_each = aws_subnet.app

  subnet_id      = each.value.id
  route_table_id = aws_route_table.app[0].id
}

resource "aws_route_table_association" "lb" {
  for_each = aws_subnet.lb

  subnet_id      = each.value.id
  route_table_id = aws_route_table.lb[0].id
}

# This one line is what makes the public subnets public.
resource "aws_route" "public_to_internet" {
  count = local.has_servers ? 1 : 0

  route_table_id         = aws_route_table.public[0].id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.main[0].id
}

# ---- NAT Gateway: a way out for the app servers, and no way in. It charges by the hour ----

resource "aws_eip" "nat" {
  count = local.has_servers ? 1 : 0

  domain = "vpc"
  tags   = { Name = "shortener-nat" }

  # An address can only be used once the VPC has an internet gateway.
  depends_on = [aws_internet_gateway.main]
}

resource "aws_nat_gateway" "main" {
  count = local.has_servers ? 1 : 0

  allocation_id = aws_eip.nat[0].id
  subnet_id     = aws_subnet.public["a"].id # one zone only, to save money

  tags = { Name = "shortener-nat" }

  depends_on = [aws_route.public_to_internet]
}

resource "aws_route" "app_to_nat" {
  count = local.has_servers ? 1 : 0

  route_table_id         = aws_route_table.app[0].id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.main[0].id
}

# New in lab 4: a way out for the load balancer. It needs one from lab 4b, to fetch Cognito's public keys.
resource "aws_route" "lb_to_nat" {
  count = local.has_servers ? 1 : 0

  route_table_id         = aws_route_table.lb[0].id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.main[0].id
}
