# New in lab 4c: Aurora takes over from RDS, and the links move with it.
#
# A database that people use is moved in small steps, never in one jump. The variable "database"
# says which step you are at. Change it one word at a time, with a pull request and an apply:
#
#   rds       RDS only, as before
#   copy      Aurora is built next to RDS, from a snapshot. The app still uses RDS
#   switch    the app uses Aurora. RDS is still there, in case you must go back
#   aurora    Aurora only. RDS is deleted

locals {
  has_rds    = var.database != "aurora"
  has_aurora = var.database != "rds"
  use_aurora = contains(["switch", "aurora"], var.database)

  # Where the app finds its database, and the password for it.
  db_host   = local.use_aurora ? aws_rds_cluster.main[0].endpoint : aws_db_instance.main[0].address
  db_secret = local.use_aurora ? local.aurora_secret : local.rds_secret

  rds_secret    = local.has_rds ? aws_db_instance.main[0].master_user_secret[0].secret_arn : ""
  aurora_secret = local.has_aurora ? aws_rds_cluster.main[0].master_user_secret[0].secret_arn : ""

  # You take this snapshot of RDS yourself, just before the step "copy".
  snapshot = "arn:aws:rds:${var.region}:${data.aws_caller_identity.me.account_id}:snapshot:shortener-move"
}

# The cluster is the storage and the names. The storage keeps copies in three zones, and grows by itself.
resource "aws_rds_cluster" "main" {
  count = local.has_aurora ? 1 : 0

  cluster_identifier = "shortener-aurora"
  engine             = "aurora-postgresql"
  engine_version     = local.postgres_version

  # Start with the links from the snapshot. The user name comes from there too.
  snapshot_identifier = local.snapshot

  # A new password, in its own secret. The old one belongs to RDS.
  manage_master_user_password = true

  db_subnet_group_name   = aws_db_subnet_group.data.name
  vpc_security_group_ids = [aws_security_group.db.id]
  storage_encrypted      = true

  # How much computer each instance gets: from 0.5 to 2 units, as the work needs it.
  # One unit (ACU) is about 2 GB of memory. You pay for at least 0.5, day and night.
  serverlessv2_scaling_configuration {
    min_capacity = 0.5
    max_capacity = 2
  }

  backup_retention_period = 1
  apply_immediately       = true

  # For class only, as with RDS.
  deletion_protection = false
  skip_final_snapshot = true

  tags = { Name = "shortener-aurora" }
}

# Two computers that share this storage, in two zones. The first one ready becomes the writer.
# The other is the reader, and takes over when the writer fails.
resource "aws_rds_cluster_instance" "main" {
  for_each = local.has_aurora ? toset(["a", "b"]) : toset([])

  identifier         = "shortener-aurora-${each.key}"
  cluster_identifier = aws_rds_cluster.main[0].id
  engine             = aws_rds_cluster.main[0].engine
  engine_version     = aws_rds_cluster.main[0].engine_version
  instance_class     = "db.serverless"
  availability_zone  = "${var.region}${each.key}"

  db_subnet_group_name       = aws_db_subnet_group.data.name
  publicly_accessible        = false
  auto_minor_version_upgrade = false # as with RDS: the version changes only when you change it
  apply_immediately          = true

  tags = { Name = "shortener-aurora-${each.key}" }
}

# Aurora's storage grows by itself, so there is no alarm for a full disk. Watch its size limit instead.
resource "aws_cloudwatch_metric_alarm" "aurora_capacity" {
  count = local.has_aurora ? 1 : 0

  alarm_name          = "shortener-aurora-capacity"
  alarm_description   = "Aurora has used almost all of its 2 units for 5 minutes. It can't grow any more."
  namespace           = "AWS/RDS"
  metric_name         = "ACUUtilization"
  statistic           = "Maximum"
  period              = 60
  evaluation_periods  = 5
  comparison_operator = "GreaterThanThreshold"
  threshold           = 90 # percent of max_capacity
  treat_missing_data  = "notBreaching"

  dimensions = {
    DBClusterIdentifier = aws_rds_cluster.main[0].cluster_identifier
  }

  alarm_actions = [aws_sns_topic.alerts.arn]
}
