terraform {
  required_version = ">= 1.6"
  required_providers {
    azurerm = {
      source = "hashicorp/azurerm"
      # Only role definitions and role assignments: stable across 3.x and 4.x.
      version = ">= 3.0"
    }
  }
}
