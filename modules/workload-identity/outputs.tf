output "ids" {
  description = "Resource ID of each identity, by name."
  value       = { for k, i in azurerm_user_assigned_identity.this : k => i.id }
}

output "principal_ids" {
  description = "Principal (object) ID of each identity, by name. Use it in role assignments."
  value       = { for k, i in azurerm_user_assigned_identity.this : k => i.principal_id }
}

output "client_ids" {
  description = "Client ID of each identity, by name. The app uses it to get a token."
  value       = { for k, i in azurerm_user_assigned_identity.this : k => i.client_id }
}
