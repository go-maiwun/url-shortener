# A small project of its own, with its own state. You run it by hand, once, and then keep it.
# If the pipeline managed its own permissions, one mistake could lock it out, or let it give itself more.

terraform {
  required_version = "~> 1.17"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.75"
    }
  }

  backend "s3" {
    key          = "pipeline/terraform.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true
  }
}

provider "aws" {
  region = "us-east-1"

  default_tags {
    tags = {
      Project   = "shortener-pipeline"
      ManagedBy = "terraform"
    }
  }
}
