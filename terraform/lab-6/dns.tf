# Lab 2c: the certificate, and the name of your site. Changed in lab 4: the name leads to CloudFront.

# "data" means: look this up, but do not manage it. Terraform will never delete your zone.
data "aws_route53_zone" "main" {
  name = var.zone_name
}

# CloudFront uses this certificate, and so does the load balancer, until it is deleted.
# CloudFront accepts it only because it is in us-east-1.
resource "aws_acm_certificate" "main" {
  domain_name       = var.domain
  validation_method = "DNS"

  # When the address changes, make the new certificate before removing the old one.
  lifecycle {
    create_before_destroy = true
  }
}

# ACM asks for a DNS record that proves you control the name.
resource "aws_route53_record" "certificate_proof" {
  for_each = {
    for option in aws_acm_certificate.main.domain_validation_options : option.domain_name => option
  }

  zone_id         = data.aws_route53_zone.main.zone_id
  name            = each.value.resource_record_name
  type            = each.value.resource_record_type
  records         = [each.value.resource_record_value]
  ttl             = 60
  allow_overwrite = true
}

# This makes nothing. It waits until the certificate is Issued.
resource "aws_acm_certificate_validation" "main" {
  certificate_arn         = aws_acm_certificate.main.arn
  validation_record_fqdns = [for record in aws_route53_record.certificate_proof : record.fqdn]
}

resource "aws_route53_record" "site" {
  zone_id = data.aws_route53_zone.main.zone_id
  name    = var.domain
  type    = "A"

  alias {
    name                   = aws_cloudfront_distribution.main.domain_name
    zone_id                = aws_cloudfront_distribution.main.hosted_zone_id
    evaluate_target_health = false
  }
}
