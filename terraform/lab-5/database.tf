# Lab 2b: the Postgres database. It is deleted in the last step of lab 5, see dynamodb.tf.

resource "aws_db_subnet_group" "data" {
  count = local.has_postgres ? 1 : 0

  name        = "shortener-data"
  description = "Private data subnets"
  subnet_ids  = [for subnet in aws_subnet.data : subnet.id]
}

# The database's exact version. It is the same as in labs 2 to 4.
locals {
  postgres_version = "17.11"
}

resource "aws_db_instance" "main" {
  count = local.has_postgres ? 1 : 0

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

  db_subnet_group_name   = aws_db_subnet_group.data[0].name
  vpc_security_group_ids = [aws_security_group.db[0].id]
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
