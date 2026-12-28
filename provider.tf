terraform {
  # Resource preconditions (lifecycle.precondition) need Terraform/OpenTofu 1.2.
  required_version = ">= 1.2"

  required_providers {
    ssh = {
      source  = "loafoe/ssh"
      version = "2.7.0"
    }
  }
}
