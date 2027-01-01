# Lab 4: CloudFront, the front door in hundreds of places around the world, and WAF, its guard.

# ---- WAF: looks inside every request, and can refuse it ----

resource "aws_wafv2_web_acl" "main" {
  name        = "shortener"
  description = "Guards CloudFront"
  scope       = "CLOUDFRONT"

  # A request that no rule refuses may come in.
  default_action {
    allow {}
  }

  # Your own rule: one address may not send too many visits.
  rule {
    name     = "too-many-visits"
    priority = 0

    action {
      block {}
    }

    statement {
      rate_based_statement {
        aggregate_key_type    = "IP"
        limit                 = var.visits_per_minute
        evaluation_window_sec = 60
      }
    }

    visibility_config {
      metric_name                = "too-many-visits"
      cloudwatch_metrics_enabled = true
      sampled_requests_enabled   = true
    }
  }

  # Three lists of rules that AWS writes and keeps up to date.
  dynamic "rule" {
    for_each = {
      AWSManagedRulesAmazonIpReputationList = 1 # addresses that are known for attacks
      AWSManagedRulesKnownBadInputsRuleSet  = 2 # requests that are known to be harmful
      AWSManagedRulesCommonRuleSet          = 3 # the most common kinds of attack
    }

    content {
      name     = rule.key
      priority = rule.value

      override_action {
        none {} # use the lists as they are. "count" would only watch, and refuse nothing
      }

      statement {
        managed_rule_group_statement {
          vendor_name = "AWS"
          name        = rule.key
        }
      }

      visibility_config {
        metric_name                = rule.key
        cloudwatch_metrics_enabled = true
        sampled_requests_enabled   = true
      }
    }
  }

  visibility_config {
    metric_name                = "shortener"
    cloudwatch_metrics_enabled = true
    sampled_requests_enabled   = true
  }
}

# ---- The two places where CloudFront gets its answers: S3, and the app ----

# Lets CloudFront sign its requests, so that S3 knows who is asking.
resource "aws_cloudfront_origin_access_control" "page" {
  name                              = "shortener-page"
  description                       = "CloudFront to the private bucket"
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"
  signing_protocol                  = "sigv4"
}

# A private connection to the load balancer. This can take 15 minutes. It goes with the servers.
resource "aws_cloudfront_vpc_origin" "main" {
  count = local.has_servers ? 1 : 0

  vpc_origin_endpoint_config {
    name                   = "shortener-alb"
    arn                    = aws_lb.main[0].arn
    http_port              = 80
    https_port             = 443
    origin_protocol_policy = "https-only"

    origin_ssl_protocols {
      items    = ["TLSv1.2"]
      quantity = 1
    }
  }

  timeouts {
    create = "30m"
    delete = "30m"
  }

  depends_on = [aws_lb_listener.https]
}

# Ready-made settings from AWS, so we only look them up.
data "aws_cloudfront_cache_policy" "keep" {
  name = "Managed-CachingOptimized" # keep a copy for up to one day
}

data "aws_cloudfront_cache_policy" "never" {
  name = "Managed-CachingDisabled" # ask every time
}

data "aws_cloudfront_origin_request_policy" "everything" {
  name = "Managed-AllViewer" # pass on all that the visitor sent
}

# API Gateway serves many customers, and finds yours by the address in the request. It must be API Gateway's
# own address, and not the one that the visitor typed.
data "aws_cloudfront_origin_request_policy" "all_but_the_address" {
  name = "Managed-AllViewerExceptHostHeader"
}

locals {
  # Where CloudFront sends visitors: to the servers, or to Lambda. This one word is the whole switch.
  app_origin = local.use_lambda ? "lambda" : "app"
  pass_on    = local.use_lambda ? data.aws_cloudfront_origin_request_policy.all_but_the_address.id : data.aws_cloudfront_origin_request_policy.everything.id
}

# ---- CloudFront itself ----

resource "aws_cloudfront_distribution" "main" {
  comment      = "shortener"
  enabled      = true
  http_version = "http2and3"
  aliases      = [var.domain]
  web_acl_id   = aws_wafv2_web_acl.main.arn

  origin {
    origin_id                = "page"
    domain_name              = aws_s3_bucket.page.bucket_regional_domain_name
    origin_access_control_id = aws_cloudfront_origin_access_control.page.id
  }

  # Until the switch: the private load balancer.
  dynamic "origin" {
    for_each = local.use_lambda ? [] : ["app"]

    content {
      origin_id   = "app"
      domain_name = aws_lb.main[0].dns_name

      vpc_origin_config {
        vpc_origin_id = aws_cloudfront_vpc_origin.main[0].id
      }
    }
  }

  # After it: API Gateway, which passes visitors on to Lambda.
  dynamic "origin" {
    for_each = local.use_lambda ? ["lambda"] : []

    content {
      origin_id   = "lambda"
      domain_name = trimprefix(aws_apigatewayv2_api.main.api_endpoint, "https://")

      # Lab 6b: CloudFront adds the secret to every request. Visitors never see it, and can't replace it.
      dynamic "custom_header" {
        for_each = var.second_door == "open" ? [] : ["X-Origin-Secret"]

        content {
          name  = custom_header.value
          value = local.door_secret
        }
      }

      custom_origin_config {
        http_port              = 80
        https_port             = 443
        origin_protocol_policy = "https-only"
        origin_ssl_protocols   = ["TLSv1.2"]
      }
    }
  }

  # 1. The web page: from S3, and keep copies close to the visitors.
  ordered_cache_behavior {
    path_pattern           = "/app/*"
    target_origin_id       = "page"
    viewer_protocol_policy = "redirect-to-https"
    allowed_methods        = ["GET", "HEAD"]
    cached_methods         = ["GET", "HEAD"]
    cache_policy_id        = data.aws_cloudfront_cache_policy.keep.id
    compress               = true
  }

  # 2. Creating links and reading click counts: always from the app. This path must allow POST.
  ordered_cache_behavior {
    path_pattern             = "/api/*"
    target_origin_id         = local.app_origin
    viewer_protocol_policy   = "https-only"
    allowed_methods          = ["GET", "HEAD", "OPTIONS", "PUT", "POST", "PATCH", "DELETE"]
    cached_methods           = ["GET", "HEAD"]
    cache_policy_id          = data.aws_cloudfront_cache_policy.never.id
    origin_request_policy_id = local.pass_on
  }

  # 3. Everything else is a short link: always from the app, or clicks would not be counted.
  default_cache_behavior {
    target_origin_id         = local.app_origin
    viewer_protocol_policy   = "redirect-to-https"
    allowed_methods          = ["GET", "HEAD"]
    cached_methods           = ["GET", "HEAD"]
    cache_policy_id          = data.aws_cloudfront_cache_policy.never.id
    origin_request_policy_id = local.pass_on
  }

  viewer_certificate {
    acm_certificate_arn      = aws_acm_certificate_validation.main.certificate_arn
    ssl_support_method       = "sni-only"
    minimum_protocol_version = "TLSv1.2_2021"
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }
}

# ---- Alarms. CloudFront and WAF always report to CloudWatch in us-east-1 ----

resource "aws_cloudwatch_metric_alarm" "blocked" {
  alarm_name          = "shortener-blocked"
  alarm_description   = "WAF refused 1000 requests or more in one minute. An attack, or a rule that is too strict?"
  namespace           = "AWS/WAFV2"
  metric_name         = "BlockedRequests"
  statistic           = "Sum"
  period              = 60
  evaluation_periods  = 1
  comparison_operator = "GreaterThanOrEqualToThreshold"
  threshold           = 1000
  treat_missing_data  = "notBreaching" # nothing is reported when nothing is refused

  dimensions = {
    WebACL = aws_wafv2_web_acl.main.name
    Rule   = "ALL"
  }

  alarm_actions = [aws_sns_topic.alerts.arn]
}

resource "aws_cloudwatch_metric_alarm" "visitor_errors" {
  alarm_name          = "shortener-visitor-errors"
  alarm_description   = "More than 5% of visitors get an error from CloudFront. It also sees problems that the load balancer can't."
  namespace           = "AWS/CloudFront"
  metric_name         = "5xxErrorRate"
  statistic           = "Average"
  period              = 60
  evaluation_periods  = 2
  comparison_operator = "GreaterThanThreshold"
  threshold           = 5
  treat_missing_data  = "notBreaching"

  dimensions = {
    DistributionId = aws_cloudfront_distribution.main.id
    Region         = "Global"
  }

  alarm_actions = [aws_sns_topic.alerts.arn]
  ok_actions    = [aws_sns_topic.alerts.arn]
}
