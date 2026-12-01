provider "azurerm" {
  features {}
  subscription_id     = var.management_subscription_id
  storage_use_azuread = true
}

provider "azurerm" {
  alias = "logging"
  features {}
  subscription_id     = var.logging_subscription_id
  storage_use_azuread = true
}

provider "azuread" {}
