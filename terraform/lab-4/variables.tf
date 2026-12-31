# The values that can differ between people. Put yours in terraform.tfvars.

variable "zone_name" {
  description = "Your Route 53 hosted zone, such as example.com"
  type        = string
}

variable "domain" {
  description = "The address of your site, such as maria.example.com. It must be in your hosted zone"
  type        = string

  validation {
    condition     = var.domain == var.zone_name || endswith(var.domain, ".${var.zone_name}")
    error_message = "The domain must be the hosted zone itself, or end with a dot and the hosted zone. Leave out https://."
  }
}

variable "class_key" {
  description = "The key people need to create links. Never commit it"
  type        = string
  sensitive   = true # Terraform hides it on screen, but anyone who can read the state can find it

  validation {
    condition     = can(regex("^[A-Za-z0-9_-]{8,}$", var.class_key)) && var.class_key != "CHANGE-ME"
    error_message = "Choose your own key: at least 8 letters, numbers, dashes or underscores."
  }
}

variable "alert_email" {
  description = "Where alarm emails go"
  type        = string
}

variable "region" {
  description = "The AWS Region to build in"
  type        = string
  default     = "us-east-1"
}

variable "server_count" {
  description = "How many app servers to keep running"
  type        = number
  default     = 2
}

variable "database_standby" {
  description = "Keep a standby database in another zone. It doubles the price, and some free accounts refuse it"
  type        = bool
  default     = false
}

variable "cache_ttl" {
  description = "How many seconds a link stays in the cache. New in lab 3"
  type        = number
  default     = 3600 # one hour

  validation {
    condition     = var.cache_ttl >= 1 && floor(var.cache_ttl) == var.cache_ttl
    error_message = "Use a whole number of seconds, 1 or more."
  }
}

variable "visits_per_minute" {
  description = "WAF blocks an address that sends more visits than this in one minute. New in lab 4"
  type        = number
  default     = 1000

  validation {
    condition     = var.visits_per_minute >= 10 && floor(var.visits_per_minute) == var.visits_per_minute
    error_message = "Use a whole number, 10 or more. WAF does not accept less."
  }
}

variable "sign_in" {
  description = "How people prove that they may create links: key (one shared class key) or cognito (a personal sign-in). New in lab 4b"
  type        = string
  default     = "key"

  validation {
    condition     = contains(["key", "cognito"], var.sign_in)
    error_message = "Use key or cognito."
  }
}

variable "token_minutes" {
  description = "How many minutes one sign-in works. We use 10, so that you can see it end. Cognito's own default is 60"
  type        = number
  default     = 10

  validation {
    condition     = var.token_minutes >= 5 && var.token_minutes <= 1440 && floor(var.token_minutes) == var.token_minutes
    error_message = "Use a whole number from 5 to 1440."
  }
}

variable "token_check" {
  description = "Who checks the tokens: load-balancer, or app if the load balancer can't"
  type        = string
  default     = "load-balancer"

  validation {
    condition     = contains(["load-balancer", "app"], var.token_check)
    error_message = "Use load-balancer or app."
  }
}

variable "database" {
  description = "Which step of the move from RDS to Aurora you are at: rds, copy, switch or aurora. Go one step at a time. New in lab 4c, see aurora.tf"
  type        = string
  default     = "rds"

  validation {
    condition     = contains(["rds", "copy", "switch", "aurora"], var.database)
    error_message = "Use rds, copy, switch or aurora."
  }
}
