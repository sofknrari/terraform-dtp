terraform {
  required_providers {
    vcd = {
      source  = "registry.terraform.io/vmware/vcd"
      version = "3.11.0"
    }
    null = {
      source  = "hashicorp/null"
      version = "3.2.2"
    }
  }
  required_version = ">= 0.13"
}

variable "connect" {
  type = map(any)
  default = {
    "organization" = "terraform_test"
    "url_connect"  = ""
    "data_center"  = ""
    "user"         = ""
    "password"     = ""
  }
}

provider "vcd" {
  auth_type         = "integrated"
  max_retry_timeout = 10
  user              = var.connect["user"]
  password          = var.connect["password"]
  org               = var.connect["organization"]
  vdc               = var.connect["data_center"]
  url               = var.connect["url_connect"]
}

provider "null" {}
