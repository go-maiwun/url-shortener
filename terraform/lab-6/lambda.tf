# New in lab 6: the same app, without servers. Lambda runs it, and API Gateway is the door to it.
#
# The app moves in small steps, as the links did in lab 5. The variable "compute" says which step you
# are at. Change it one word at a time, with a pull request and an apply:
#
#   add      Lambda and API Gateway are built next to the servers. Visitors still go to the servers
#   switch   CloudFront sends visitors to Lambda. The servers are still there, so you can go back
#   lambda   only Lambda. The servers, the load balancer and the whole network are deleted

locals {
  has_servers = var.compute != "lambda"
  use_lambda  = var.compute != "add"

  # Lab 6b: the secret that only CloudFront and the app know. It is made from your class key, so
  # nobody can guess it, and nobody can work out the class key from it.
  door_secret = sha256("second door, ${var.class_key}")

  # Lab 6b: is a careful release going on?
  careful = var.trusted_version != ""
}

# ---- What the function may do ----

resource "aws_iam_role" "function" {
  name        = "shortener-function"
  description = "The URL shortener on Lambda"

  # Who may use this role: Lambda.
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRole"
      Principal = { Service = "lambda.amazonaws.com" }
    }]
  })
}

# Less than a server needs: no terminal sessions, and no image to download. Lambda fetches the image itself.
data "aws_iam_policy_document" "function" {
  source_policy_documents = [data.aws_iam_policy_document.use_links_table.json]

  statement {
    actions   = ["logs:CreateLogStream", "logs:PutLogEvents"]
    resources = ["${aws_cloudwatch_log_group.app.arn}:*"]
  }
}

resource "aws_iam_role_policy" "function" {
  name   = "links-and-logs"
  role   = aws_iam_role.function.name
  policy = data.aws_iam_policy_document.function.json
}

# ---- The function: the same image as on the servers, with other settings ----

resource "aws_lambda_function" "app" {
  function_name = "shortener"
  description   = "The URL shortener"
  role          = aws_iam_role.function.arn
  package_type  = "Image"
  image_uri     = "${data.aws_ecr_repository.app.repository_url}:${data.aws_ecr_image.app.image_tag}"
  architectures = ["x86_64"]
  memory_size   = var.memory
  timeout       = 15   # seconds. Then Lambda stops the request, and the visitor gets an error
  publish       = true # keep every version, so that you can go back to one

  # One copy of the app at a time answers one visitor at a time. So one worker is enough, and it starts faster.
  image_config {
    command = ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000"]
  }

  environment {
    variables = merge({
      BASE_URL            = "https://${var.domain}"
      STORAGE             = "dynamodb"
      TABLE_NAME          = aws_dynamodb_table.links.name
      CLICK_FLUSH_SECONDS = "0" # save every click at once. Lambda may stop the app after each answer

      # For the small helper that turns Lambda's messages into web requests. See the Dockerfile.
      AWS_LWA_PORT                 = "8000"
      AWS_LWA_READINESS_CHECK_PATH = "/healthz"
      },
      local.cognito ? { AUTH_MODE = "gateway" } : { AUTH_MODE = "key", CLASS_KEY = var.class_key },

      # Lab 6b: refuse everyone who did not come through CloudFront.
      var.second_door == "locked" ? { ORIGIN_SECRET = local.door_secret } : {},
    )
  }

  # The same place for logs as before.
  logging_config {
    log_format = "Text"
    log_group  = aws_cloudwatch_log_group.app.name
  }

  depends_on = [aws_iam_role_policy.function]
}

# A name for "the version that visitors get". API Gateway calls this name, and never a number.
# Lab 6b: with a trusted version, most visitors keep that one, and a few of 100 try the newest.
resource "aws_lambda_alias" "live" {
  name             = "live"
  description      = "The version that visitors get"
  function_name    = aws_lambda_function.app.function_name
  function_version = local.careful ? var.trusted_version : aws_lambda_function.app.version

  dynamic "routing_config" {
    for_each = local.careful && var.new_version_percent > 0 ? [1] : []

    content {
      additional_version_weights = { (aws_lambda_function.app.version) = var.new_version_percent / 100 }
    }
  }

  # A careful release needs two different versions. Without this check, AWS would refuse it only in the apply.
  lifecycle {
    precondition {
      condition     = !(local.careful && var.new_version_percent > 0 && var.trusted_version == aws_lambda_function.app.version)
      error_message = "There is no newer version to try. Put the new version of the app in terraform/app-version.txt too."
    }
  }
}

# ---- API Gateway: the door. It takes over the work of the load balancer ----

resource "aws_apigatewayv2_api" "main" {
  name          = "shortener"
  description   = "The door to the URL shortener on Lambda"
  protocol_type = "HTTP"
}

resource "aws_apigatewayv2_integration" "app" {
  api_id                 = aws_apigatewayv2_api.main.id
  integration_type       = "AWS_PROXY" # pass the whole request on, and the whole answer back
  integration_uri        = aws_lambda_alias.live.invoke_arn
  payload_format_version = "2.0"
}

# Allows this one door to start the function. Nobody else may.
resource "aws_lambda_permission" "api" {
  statement_id  = "only-our-api"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.app.function_name
  qualifier     = aws_lambda_alias.live.name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_apigatewayv2_api.main.execution_arn}/*"
}

# The check of the sign-in, before the app. In lab 4b, this was a rule on the load balancer.
resource "aws_apigatewayv2_authorizer" "cognito" {
  count = local.cognito ? 1 : 0

  name             = "cognito"
  api_id           = aws_apigatewayv2_api.main.id
  authorizer_type  = "JWT"
  identity_sources = ["$request.header.Authorization"]

  # Is the token from our user pool, and for our web page?
  jwt_configuration {
    issuer   = local.issuer
    audience = [local.client_id]
  }
}

# 1. Creating links and reading click counts: only with a sign-in.
resource "aws_apigatewayv2_route" "api" {
  api_id    = aws_apigatewayv2_api.main.id
  route_key = "ANY /api/{proxy+}"
  target    = "integrations/${aws_apigatewayv2_integration.app.id}"

  authorization_type = local.cognito ? "JWT" : "NONE"
  authorizer_id      = local.cognito ? aws_apigatewayv2_authorizer.cognito[0].id : null

  # Only an access token has this word in it. An "id" token says who you are, not what you may do, and is refused.
  authorization_scopes = local.cognito ? ["openid"] : null
}

# 2. Everything else is a short link, and open to everybody.
resource "aws_apigatewayv2_route" "everything_else" {
  api_id    = aws_apigatewayv2_api.main.id
  route_key = "$default"
  target    = "integrations/${aws_apigatewayv2_integration.app.id}"
}

resource "aws_apigatewayv2_stage" "main" {
  api_id      = aws_apigatewayv2_api.main.id
  name        = "$default"
  auto_deploy = true # a change works at once

  # More visits than this get the answer 429, and don't start the function. It also limits the bill.
  default_route_settings {
    throttling_rate_limit  = var.visits_per_second
    throttling_burst_limit = var.visits_per_second # at the same moment
  }
}

# ---- Alarms. There is no server to count any more. What can go wrong now: ----

resource "aws_cloudwatch_metric_alarm" "function_errors" {
  alarm_name          = "shortener-function-errors"
  alarm_description   = "API Gateway answered with an error 5 times or more in one minute. The app failed, or did not start."
  namespace           = "AWS/ApiGateway"
  metric_name         = "5xx"
  statistic           = "Sum"
  period              = 60
  evaluation_periods  = 1
  comparison_operator = "GreaterThanOrEqualToThreshold"
  threshold           = 5
  treat_missing_data  = "notBreaching" # nothing is reported when nobody visits

  dimensions = { ApiId = aws_apigatewayv2_api.main.id }

  alarm_actions = [aws_sns_topic.alerts.arn]
}

resource "aws_cloudwatch_metric_alarm" "function_refused" {
  alarm_name          = "shortener-function-refused"
  alarm_description   = "Lambda refused visitors, because too many copies of the app were already running."
  namespace           = "AWS/Lambda"
  metric_name         = "Throttles"
  statistic           = "Sum"
  period              = 60
  evaluation_periods  = 1
  comparison_operator = "GreaterThanThreshold"
  threshold           = 0
  treat_missing_data  = "notBreaching"

  dimensions = { FunctionName = aws_lambda_function.app.function_name }

  alarm_actions = [aws_sns_topic.alerts.arn]
}
