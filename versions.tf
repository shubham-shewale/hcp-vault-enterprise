terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    hcp = {
      source  = "hashicorp/hcp"
      version = "~> 0.61"
    }
    vault = {
      source  = "hashicorp/vault"
      version = "~> 3.18"
    }
  }
}