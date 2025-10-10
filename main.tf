# Simple Terraform example without AWS for testing Overmind integration

terraform {
  required_version = ">= 1.0"
  
  required_providers {
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
    local = {
      source  = "hashicorp/local"
      version = "~> 2.0"
    }
  }
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "test"
}

# Random ID for uniqueness
resource "random_id" "suffix" {
  byte_length = 4
}

# Random password
resource "random_password" "example" {
  length  = 16
  special = true
}

# Local file
resource "local_file" "example" {
  filename = "${path.module}/test-output-${random_id.suffix.hex}.txt"
  content  = <<-EOT
    Environment: ${var.environment}
    Generated ID: ${random_id.suffix.hex}
    Timestamp: ${timestamp()}
  EOT
}

# Outputs
output "random_id" {
  description = "Generated random ID"
  value       = random_id.suffix.hex
}

output "file_path" {
  description = "Path to created file"
  value       = local_file.example.filename
}
