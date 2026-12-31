# Lab 2b: the database.

resource "aws_db_subnet_group" "data" {
  name        = "shortener-data"
  description = "Private data subnets"
  subnet_ids  = [for subnet in aws_subnet.data : subnet.id]
}

# The database's exact version. Lab 4c moves the links from RDS to Aurora, and that only works
# towards the same version or a newer one. Aurora gets each version later than RDS, so take one
# that both have. deploy/check-database-version.sh tells you which.
locals {
  postgres_version = "17.11"
}

resource "aws_db_instance" "main" {
  count = local.has_rds ? 1 : 0 # until the last step of lab 4c, see aurora.tf

  identifier     = "shortener-db"
  engine         = "postgres"
  engine_version = local.postgres_version
  instance_class = "db.t4g.micro"

  storage_type      = "gp3"
  allocated_storage = 20
  storage_encrypted = true

  # AWS makes the password and keeps it in Secrets Manager. It never appears in this code or in the state.
  db_name                     = "shortener"
  username                    = "shortener"
  manage_master_user_password = true

  db_subnet_group_name   = aws_db_subnet_group.data.name
  vpc_security_group_ids = [aws_security_group.db.id]
  publicly_accessible    = false
  multi_az               = var.database_standby

  backup_retention_period = 1
  apply_immediately       = true # make changes now, not in the weekly maintenance window

  # For class only: the version stays the same until you change it here. Then you must do that
  # yourself, because new versions repair security problems.
  auto_minor_version_upgrade = false

  # For class only: "terraform destroy" deletes the database and every link in it.
  # In a real company, set deletion_protection to true and skip_final_snapshot to false.
  deletion_protection = false
  skip_final_snapshot = true

  tags = { Name = "shortener-db" }
}
