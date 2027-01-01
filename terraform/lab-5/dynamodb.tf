# New in lab 5: one DynamoDB table takes over from Postgres, the cache and the database password.
#
# The links move in small steps, as in lab 4c. The variable "storage" says which step you are at.
# Change it one word at a time, with a pull request and an apply:
#
#   copy       the table is built next to Postgres. The app still uses Postgres and the cache
#   switch     the app uses the table. Postgres is still there, so that you can copy again
#   dynamodb   only the table. Postgres, the cache and the password are deleted
#
# deploy/copy-links.sh copies the links. Terraform builds databases, but never touches what is in them.

locals {
  has_postgres = var.storage != "dynamodb"
  use_dynamodb = var.storage != "copy"

  # The data subnets are only for Postgres and the cache. DynamoDB is not in your network.
  data_zones = local.has_postgres ? local.zones : {}

  # The lines about storage that each server gets. See user-data.sh.tftpl.
  storage_settings = join("\n", local.use_dynamodb ? [
    "STORAGE=dynamodb",
    "TABLE_NAME=${aws_dynamodb_table.links.name}",
    ] : [
    "DB_HOST=${aws_db_instance.main[0].address}",
    "DB_SECRET_ID=${aws_db_instance.main[0].master_user_secret[0].secret_arn}",
    "CACHE_URL=rediss://${aws_elasticache_replication_group.main[0].primary_endpoint_address}:6379",
    "CACHE_TTL=${var.cache_ttl}",
  ])
}

# There is no server to choose, no version, no subnet and no password.
resource "aws_dynamodb_table" "links" {
  name         = "links"
  billing_mode = "PAY_PER_REQUEST" # pay for each read and write, and nothing while nobody visits

  # The key decides where an item is stored, and it is the only thing that you can search by.
  # Other fields, such as the address and the clicks, are not listed here. Each item brings its own.
  hash_key = "code"

  attribute {
    name = "code"
    type = "S" # text
  }

  # Go back to any second of the last 35 days. You use this in lab 5b.
  point_in_time_recovery {
    enabled = true
  }

  # For class only: "terraform destroy" deletes the table and every link in it.
  # In a real company, set this to true.
  deletion_protection_enabled = false

  tags = { Name = "shortener-links" }
}

# A free, direct route from the app servers to DynamoDB. Without it, this traffic would use
# the NAT Gateway, which charges for every gigabyte. It is a line in the route table, not a device.
resource "aws_vpc_endpoint" "dynamodb" {
  vpc_id            = aws_vpc.main.id
  service_name      = "com.amazonaws.${var.region}.dynamodb"
  vpc_endpoint_type = "Gateway"
  route_table_ids   = [aws_route_table.app.id]

  tags = { Name = "shortener-dynamodb" }
}

# What an app server may do: find, add and change one link, if it knows the code.
# It may not list them all ("Scan"), and it may not delete anything.
resource "aws_iam_role_policy" "use_links_table" {
  name = "use-links-table"
  role = aws_iam_role.server.name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["dynamodb:GetItem", "dynamodb:PutItem", "dynamodb:UpdateItem"]
      Resource = aws_dynamodb_table.links.arn
    }]
  })
}

# There is no CPU and no disk to watch any more. What can still go wrong: DynamoDB refuses requests,
# because they come faster than the table can take them.
resource "aws_cloudwatch_metric_alarm" "table_refused" {
  alarm_name          = "shortener-table-refused"
  alarm_description   = "DynamoDB refused reads or writes, because there were too many at once."
  comparison_operator = "GreaterThanThreshold"
  threshold           = 0
  evaluation_periods  = 1
  treat_missing_data  = "notBreaching" # nothing is reported when nothing is refused

  metric_query {
    id          = "refused"
    label       = "Refused requests"
    expression  = "FILL(reads, 0) + FILL(writes, 0)"
    return_data = true
  }

  dynamic "metric_query" {
    for_each = { reads = "ReadThrottleEvents", writes = "WriteThrottleEvents" }

    content {
      id = metric_query.key

      metric {
        namespace   = "AWS/DynamoDB"
        metric_name = metric_query.value
        stat        = "Sum"
        period      = 60
        dimensions  = { TableName = aws_dynamodb_table.links.name }
      }
    }
  }

  alarm_actions = [aws_sns_topic.alerts.arn]
}
