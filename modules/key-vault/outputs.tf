output "id" {
  description = "Resource ID of the Key Vault."
  value       = azurerm_key_vault.this.id
}

output "vault_uri" {
  description = "URI of the Key Vault."
  value       = azurerm_key_vault.this.vault_uri
}

output "cmk_versionless_id" {
  description = "Data-plane ID of the CMK with no version. Storage then uses the newest version."
  value       = azurerm_key_vault_key.cmk.versionless_id
}

output "cmk_resource_versionless_id" {
  description = "Resource ID of the CMK with no version. Use it as a role assignment scope."
  value       = azurerm_key_vault_key.cmk.resource_versionless_id
}

output "secret_resource_versionless_ids" {
  description = "Resource ID of each secret with no version, by name. Use it as a role assignment scope."
  value       = { for k, s in azurerm_key_vault_secret.this : k => s.resource_versionless_id }
}
