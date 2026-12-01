output "root_id" {
  description = "Resource ID of the root management group."
  value       = azurerm_management_group.root.id
}

output "platform_id" {
  description = "Resource ID of mg-platform."
  value       = azurerm_management_group.platform.id
}

output "workloads_id" {
  description = "Resource ID of mg-workloads."
  value       = azurerm_management_group.workloads.id
}
