output "storage_account_name" {
  description = "Name of the state storage account. Use it in each backend block."
  value       = azurerm_storage_account.tfstate.name
}

output "resource_group_name" {
  description = "Name of the state resource group."
  value       = azurerm_resource_group.tfstate.name
}
