provider "azurerm" {
  features {}
  subscription_id     = var.management_subscription_id
  storage_use_azuread = true # Shared keys are off. Use Entra ID for storage.
}
