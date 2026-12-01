output "archive_storage_account_id" {
  description = "Resource ID of the archive storage account."
  value       = azurerm_storage_account.archive.id
}

output "archive_storage_account_name" {
  description = "Name of the archive storage account."
  value       = azurerm_storage_account.archive.name
}
