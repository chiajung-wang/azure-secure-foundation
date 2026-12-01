provider "azurerm" {
  features {}
  subscription_id     = var.workload_subscription_id
  storage_use_azuread = true
}
