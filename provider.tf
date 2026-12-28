terraform {
  # Resource preconditions (lifecycle.precondition) need Terraform/OpenTofu 1.2.
  required_version = ">= 1.2"

  required_providers {
    local = {
      source  = "hashicorp/local"
      version = "~> 2.9"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.9"
    }
    ssh = {
      source  = "loafoe/ssh"
      version = "2.7.0"
    }
  }
}
