# Lab 2c: the servers, and the group that keeps them running.

# Which version of the app to run. Every lab reads it from the same small file.
# To release or roll back, change that file. "latest" is the image that you built by hand in lab 2b.
locals {
  app_version = trimspace(file("${path.module}/../app-version.txt"))
}

# The repository and its images are kept between classes, so Terraform only looks them up.
data "aws_ecr_repository" "app" {
  name = "url-shortener"
}

# If this version does not exist, the plan stops here, before any server is replaced.
data "aws_ecr_image" "app" {
  repository_name = data.aws_ecr_repository.app.name
  image_tag       = local.app_version
}

# The app's logs. Without this, they would be kept forever.
resource "aws_cloudwatch_log_group" "app" {
  name              = "shortener"
  retention_in_days = 14
}

resource "aws_launch_template" "app" {
  name                   = "shortener-app"
  description            = "App servers of the URL shortener"
  update_default_version = true

  # AWS looks up the newest Amazon Linux 2023 each time a server starts.
  image_id               = "resolve:ssm:/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
  instance_type          = "t3.micro"
  vpc_security_group_ids = [aws_security_group.app.id]

  iam_instance_profile {
    arn = aws_iam_instance_profile.server.arn
  }

  metadata_options {
    http_tokens                 = "required"
    http_put_response_hop_limit = 2 # the app runs in a container, which is one step further away
  }

  block_device_mappings {
    device_name = "/dev/xvda"

    ebs {
      volume_type           = "gp3"
      volume_size           = 8
      encrypted             = true
      delete_on_termination = true # otherwise the disk could stay behind, and keep charging
    }
  }

  # Runs once, when a server starts for the first time.
  user_data = base64encode(templatefile("${path.module}/user-data.sh.tftpl", {
    region       = var.region
    image        = "${data.aws_ecr_repository.app.repository_url}:${data.aws_ecr_image.app.image_tag}"
    log_group    = aws_cloudwatch_log_group.app.name
    base_url     = "https://${var.domain}"
    db_host      = local.db_host # RDS or Aurora, see aurora.tf
    db_secret_id = local.db_secret

    # The class key, or the settings for Cognito. See signin.tf.
    auth_settings = local.auth_settings

    # New in lab 3: where the cache is, and how long a link stays in it.
    cache_url = "rediss://${aws_elasticache_replication_group.main.primary_endpoint_address}:6379"
    cache_ttl = var.cache_ttl
  }))

  dynamic "tag_specifications" {
    for_each = toset(["instance", "volume"])

    content {
      resource_type = tag_specifications.key
      tags = {
        Name      = "shortener-app"
        Project   = "shortener"
        ManagedBy = "terraform"
      }
    }
  }
}

resource "aws_autoscaling_group" "app" {
  name                = "shortener-app"
  vpc_zone_identifier = [for subnet in aws_subnet.app : subnet.id]
  target_group_arns   = [aws_lb_target_group.app.arn]

  desired_capacity = var.server_count
  min_size         = var.server_count
  max_size         = var.server_count

  health_check_type         = "ELB" # ask whether the app answers, not only whether the server is on
  health_check_grace_period = 240

  # The first time, wait until the load balancer says that every server is healthy.
  min_elb_capacity          = var.server_count
  wait_for_capacity_timeout = "15m"

  launch_template {
    id      = aws_launch_template.app.id
    version = aws_launch_template.app.latest_version
  }

  # When the launch template changes, replace the servers one at a time.
  instance_refresh {
    strategy = "Rolling"

    preferences {
      min_healthy_percentage = 50
      instance_warmup        = 240
    }
  }

  # A new server needs all of these when it starts. Terraform can't see that from the code above,
  # so you say it here. It also makes "destroy" remove the servers first.
  depends_on = [
    aws_route.app_to_nat,
    aws_route_table_association.app,
    aws_vpc_security_group_egress_rule.app_out,
    aws_vpc_security_group_ingress_rule.app_from_alb,
    aws_vpc_security_group_egress_rule.alb_to_app,
    aws_vpc_security_group_ingress_rule.db_from_app,
    aws_vpc_security_group_ingress_rule.cache_from_app,
    aws_iam_role_policy_attachment.server,
    aws_iam_role_policy.read_database_secret,
    aws_rds_cluster_instance.main,
    aws_lb_listener.https,
  ]
}
