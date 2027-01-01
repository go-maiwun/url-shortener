# Lab 2c: the load balancer. API Gateway takes over its work in lab 6a, and then it goes. See lambda.tf.

resource "aws_lb" "main" {
  count = local.has_servers ? 1 : 0

  name                       = "shortener-alb"
  load_balancer_type         = "application"
  internal                   = true # false until lab 3. AWS can't change this, so Terraform builds a new one
  subnets                    = [for subnet in aws_subnet.lb : subnet.id]
  security_groups            = [aws_security_group.alb[0].id]
  drop_invalid_header_fields = true

  depends_on = [aws_internet_gateway.main]
}

resource "aws_lb_target_group" "app" {
  count = local.has_servers ? 1 : 0

  name                 = "shortener-app"
  vpc_id               = aws_vpc.main[0].id
  target_type          = "instance"
  protocol             = "HTTP"
  port                 = 8000
  deregistration_delay = 30 # seconds a server may finish its work before it is removed

  health_check {
    path                = "/healthz"
    interval            = 10
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 2
  }
}

resource "aws_lb_listener" "https" {
  count = local.has_servers ? 1 : 0

  load_balancer_arn = aws_lb.main[0].arn
  protocol          = "HTTPS"
  port              = 443
  ssl_policy        = "ELBSecurityPolicy-TLS13-1-2-2021-06"
  certificate_arn   = aws_acm_certificate_validation.main.certificate_arn

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.app[0].arn
  }
}

# There is no listener on port 80 any more. CloudFront sends visitors from HTTP to HTTPS.
