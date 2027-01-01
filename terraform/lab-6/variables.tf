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
  description = "The key people needed to create links until lab 4b. Never commit it"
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
  default     = "cognito"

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
  description = "Who checks the tokens while the servers are still there: load-balancer, or app if the load balancer can't"
  type        = string
  default     = "load-balancer"

  validation {
    condition     = contains(["load-balancer", "app"], var.token_check)
    error_message = "Use load-balancer or app."
  }
}

variable "compute" {
  description = "Which step of the move to Lambda you are at: add, switch or lambda. Go one step at a time. New in lab 6, see lambda.tf"
  type        = string
  default     = "add"

  validation {
    condition     = contains(["add", "switch", "lambda"], var.compute)
    error_message = "Use add, switch or lambda."
  }
}

variable "memory" {
  description = "How much memory Lambda gives to each copy of the app, in MB. More memory also means more CPU. New in lab 6"
  type        = number
  default     = 512

  validation {
    condition     = var.memory >= 256 && var.memory <= 3008 && floor(var.memory) == var.memory
    error_message = "Use a whole number from 256 to 3008."
  }
}

variable "visits_per_second" {
  description = "API Gateway refuses visits above this number with the answer 429, and does not start the app. New in lab 6"
  type        = number
  default     = 200

  validation {
    condition     = var.visits_per_second >= 1 && floor(var.visits_per_second) == var.visits_per_second
    error_message = "Use a whole number, 1 or more."
  }
}

variable "second_door" {
  description = "API Gateway's own address, which WAF does not guard: open, key (CloudFront starts to send a secret) or locked (the app refuses everyone without it). Go one step at a time. New in lab 6b"
  type        = string
  default     = "open"

  validation {
    condition     = contains(["open", "key", "locked"], var.second_door)
    error_message = "Use open, key or locked."
  }
}

variable "trusted_version" {
  description = "For a careful release: the number of the function version that most visitors keep, such as 4. Empty means that everybody gets the newest one. New in lab 6b"
  type        = string
  default     = ""

  validation {
    condition     = can(regex("^[0-9]*$", var.trusted_version))
    error_message = "Use only the number, such as 4, or leave it empty."
  }
}

variable "new_version_percent" {
  description = "For a careful release: how many of 100 visitors get the newest version. It counts only when trusted_version has a number. New in lab 6b"
  type        = number
  default     = 10

  validation {
    condition     = var.new_version_percent >= 0 && var.new_version_percent <= 99
    error_message = "Use a number from 0 to 99. To give it to everybody, leave trusted_version empty."
  }
}
