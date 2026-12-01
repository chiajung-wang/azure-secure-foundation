output "identity_principal_ids" {
  description = "Principal ID of each workload identity, by name."
  value       = module.workload_identity.principal_ids
}
