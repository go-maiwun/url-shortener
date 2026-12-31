# What you want to know when the build is finished. Read them again with "terraform output".

output "site" {
  description = "Open this in your browser"
  value       = "https://${var.domain}"
}

output "load_balancer" {
  description = "The load balancer's own name, which only CloudFront can reach"
  value       = aws_lb.main.dns_name
}

output "cloudfront" {
  description = "CloudFront's own name for your site"
  value       = aws_cloudfront_distribution.main.domain_name
}

output "cloudfront_id" {
  description = "You need this to clear CloudFront's copies"
  value       = aws_cloudfront_distribution.main.id
}

output "database" {
  description = "The database endpoint, which only the app servers can reach"
  value       = aws_db_instance.main.address
}

output "cache" {
  description = "The cache endpoint, which only the app servers can reach"
  value       = aws_elasticache_replication_group.main.primary_endpoint_address
}

output "sign_in_page" {
  description = "Cognito's sign-in page"
  value       = local.cognito ? "https://${aws_cognito_user_pool_domain.main[0].domain}.auth.${var.region}.amazoncognito.com" : "Not used. People type the class key"
}
