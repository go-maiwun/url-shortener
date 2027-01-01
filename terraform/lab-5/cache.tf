# Lab 3: the cache. It is deleted in the last step of lab 5, because DynamoDB is fast enough without one.

resource "aws_elasticache_subnet_group" "cache" {
  count = local.has_postgres ? 1 : 0

  name        = "shortener-cache"
  description = "Private data subnets"
  subnet_ids  = [for subnet in aws_subnet.data : subnet.id]
}

resource "aws_elasticache_replication_group" "main" {
  count = local.has_postgres ? 1 : 0

  replication_group_id = "shortener-cache"
  description          = "Remembers popular links"
  engine               = "valkey"
  engine_version       = "8.1"
  node_type            = "cache.t4g.micro"

  # One node, and no standby. If it fails, the app uses the database, so links still work.
  num_cache_clusters         = 1
  automatic_failover_enabled = false

  subnet_group_name  = aws_elasticache_subnet_group.cache[0].name
  security_group_ids = [aws_security_group.cache[0].id]

  transit_encryption_enabled = true # the reason why the address below starts with "rediss", with two s's
  at_rest_encryption_enabled = true

  snapshot_retention_limit = 0 # no backups, because everything in it is also in the database
  apply_immediately        = true
}

# ---- Only the app servers may call it, and it never calls anyone ----

resource "aws_security_group" "cache" {
  count = local.has_postgres ? 1 : 0

  name        = "shortener-cache"
  description = "App to the cache"
  vpc_id      = aws_vpc.main.id
  tags        = { Name = "shortener-cache" }
}

resource "aws_vpc_security_group_ingress_rule" "cache_from_app" {
  count = local.has_postgres ? 1 : 0

  security_group_id            = aws_security_group.cache[0].id
  description                  = "From the app servers"
  referenced_security_group_id = aws_security_group.app.id
  ip_protocol                  = "tcp"
  from_port                    = 6379
  to_port                      = 6379
}

# ---- Alarms ----

resource "aws_cloudwatch_metric_alarm" "cache_cpu" {
  count = local.has_postgres ? 1 : 0

  alarm_name          = "shortener-cache-cpu"
  alarm_description   = "The cache is close to the most work it can do."
  namespace           = "AWS/ElastiCache"
  metric_name         = "CPUUtilization"
  statistic           = "Average"
  period              = 300
  evaluation_periods  = 2
  comparison_operator = "GreaterThanThreshold"
  threshold           = 45 # the node has two processors, and the cache mostly uses one, so 45 is nearly full

  dimensions = {
    CacheClusterId = "${aws_elasticache_replication_group.main[0].replication_group_id}-001"
  }

  alarm_actions = [aws_sns_topic.alerts.arn]
}

resource "aws_cloudwatch_metric_alarm" "cache_memory" {
  count = local.has_postgres ? 1 : 0

  alarm_name          = "shortener-cache-memory"
  alarm_description   = "The cache is almost full. It will start to forget links early."
  namespace           = "AWS/ElastiCache"
  metric_name         = "DatabaseMemoryUsagePercentage"
  statistic           = "Average"
  period              = 300
  evaluation_periods  = 1
  comparison_operator = "GreaterThanThreshold"
  threshold           = 80

  dimensions = {
    CacheClusterId = "${aws_elasticache_replication_group.main[0].replication_group_id}-001"
  }

  alarm_actions = [aws_sns_topic.alerts.arn]
}
