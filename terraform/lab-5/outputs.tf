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

output "storage" {
  description = "Where the app keeps its links"
  value       = local.use_dynamodb ? "DynamoDB, in the table ${aws_dynamodb_table.links.name}" : "Postgres, at ${aws_db_instance.main[0].address}"
}

output "sign_in_page" {
  description = "Cognito's sign-in page"
  value       = local.cognito ? "https://${aws_cognito_user_pool_domain.main[0].domain}.auth.${var.region}.amazoncognito.com" : "Not used. People type the class key"
}
