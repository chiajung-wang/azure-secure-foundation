output "root_management_group_id" {
  description = "Resource ID of the root management group."
  value       = module.management_groups.root_id
}

output "archive_storage_account_name" {
  description = "Name of the log archive storage account."
  value       = module.central_logging.archive_storage_account_name
}

output "policy_effects" {
  description = "Effect of each policy assignment, by key."
  value       = module.policy_baseline.effects
}
