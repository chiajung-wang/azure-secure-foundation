output "identity_principal_ids" {
  description = "Principal ID of each workload identity, by name."
  value       = module.workload_identity.principal_ids
}

output "key_vault_name" {
  description = "Name of the Key Vault."
  value       = "kv-notes-${random_string.suffix.result}"
}

output "storage_account_name" {
  description = "Name of the app storage account."
  value       = module.secure_storage.name
}

output "vm_private_ip" {
  description = "Private IP address of vm-notes."
  value       = module.vm.private_ip_address
}
