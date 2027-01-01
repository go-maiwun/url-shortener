# What you want to know when the build is finished. Read them again with "terraform output".

output "site" {
  description = "Open this in your browser"
  value       = "https://${var.domain}"
}

output "app" {
  description = "What runs the app for your visitors now"
  value       = local.use_lambda ? "Lambda, through API Gateway" : "The servers, through the load balancer"
}

output "api" {
  description = "API Gateway's own address. Use it to test Lambda before the switch"
  value       = aws_apigatewayv2_api.main.api_endpoint
}

output "function_version" {
  description = "The number of the newest version of the function. You need it for a careful release in lab 6b"
  value       = aws_lambda_function.app.version
}

output "cloudfront" {
  description = "CloudFront's own name for your site"
  value       = aws_cloudfront_distribution.main.domain_name
}

output "cloudfront_id" {
  description = "You need this to clear CloudFront's copies"
  value       = aws_cloudfront_distribution.main.id
}

output "sign_in_page" {
  description = "Cognito's sign-in page"
  value       = local.cognito ? "https://${aws_cognito_user_pool_domain.main[0].domain}.auth.${var.region}.amazoncognito.com" : "Not used. People type the class key"
}
