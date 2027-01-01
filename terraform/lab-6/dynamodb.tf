# Lab 5: one DynamoDB table holds the links. Lab 6 does not touch it, so no link has to move.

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
# the NAT Gateway, which charges for every gigabyte. Lambda is not in your network, so it needs none.
resource "aws_vpc_endpoint" "dynamodb" {
  count = local.has_servers ? 1 : 0

  vpc_id            = aws_vpc.main[0].id
  service_name      = "com.amazonaws.${var.region}.dynamodb"
  vpc_endpoint_type = "Gateway"
  route_table_ids   = [aws_route_table.app[0].id]

  tags = { Name = "shortener-dynamodb" }
}

# What the app may do: find, add and change one link, if it knows the code.
# It may not list them all ("Scan"), and it may not delete anything.
# The servers and Lambda each have their own role, and both get exactly this.
data "aws_iam_policy_document" "use_links_table" {
  statement {
    actions   = ["dynamodb:GetItem", "dynamodb:PutItem", "dynamodb:UpdateItem"]
    resources = [aws_dynamodb_table.links.arn]
  }
}

resource "aws_iam_role_policy" "use_links_table" {
  count = local.has_servers ? 1 : 0

  name   = "use-links-table"
  role   = aws_iam_role.server[0].name
  policy = data.aws_iam_policy_document.use_links_table.json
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
