# Which versions to use, where the state is kept, and which cloud to talk to.

terraform {
  required_version = "~> 1.17"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.75"
    }
  }

  # The state is Terraform's record of what it built. It lives in S3, not on your computer.
  # The bucket name is different for everyone, so it comes from terraform/backend.hcl.
  # Every lab uses the same key, because every lab is the same system at a different stage.
  backend "s3" {
    key          = "shortener/terraform.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true # stops two people changing the same thing at once
  }
}

provider "aws" {
  region = var.region

  # Every resource gets these tags, so you can see what Terraform manages.
  default_tags {
    tags = {
      Project   = "shortener"
      ManagedBy = "terraform"
    }
  }
}
