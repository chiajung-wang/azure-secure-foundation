output "assignment_ids" {
  description = "Resource ID of each policy assignment, by key."
  value       = { for k, a in azurerm_management_group_policy_assignment.this : k => a.id }
}

output "effects" {
  description = "Effect of each policy assignment, by key."
  value       = local.effects
}
