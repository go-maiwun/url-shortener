# What you want to know when the build is finished. Read them again with "terraform output".

output "site" {
  description = "Open this in your browser"
  value       = "https://${var.domain}"
}

output "load_balancer" {
  description = "The load balancer's own name"
  value       = aws_lb.main.dns_name
}

output "database" {
  description = "The database endpoint, which only the app servers can reach"
  value       = aws_db_instance.main.address
}

output "cache" {
  description = "The cache endpoint, which only the app servers can reach"
  value       = aws_elasticache_replication_group.main.primary_endpoint_address
}
