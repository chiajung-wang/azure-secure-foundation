output "vnet_id" {
  description = "Resource ID of the virtual network."
  value       = azurerm_virtual_network.this.id
}

output "app_subnet_id" {
  description = "Resource ID of snet-app."
  value       = azurerm_subnet.app.id
}

output "pe_subnet_id" {
  description = "Resource ID of snet-pe."
  value       = azurerm_subnet.pe.id
}

output "private_dns_zone_ids" {
  description = "Resource ID of each private DNS zone, by short name."
  value       = { for k, z in azurerm_private_dns_zone.this : k => z.id }
}
