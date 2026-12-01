output "archive_storage_account_id" {
  description = "Resource ID of the archive storage account."
  value       = azurerm_storage_account.archive.id
}

output "archive_storage_account_name" {
  description = "Name of the archive storage account."
  value       = azurerm_storage_account.archive.name
}

output "archive_container_id" {
  description = "Resource ID of the activity log archive container."
  value       = azurerm_storage_container.archive.id
}
