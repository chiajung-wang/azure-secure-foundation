locals {
  subscription_ids = {
    sub-logging    = var.logging_subscription_id
    sub-management = var.management_subscription_id
  }

  # In this lab the workload shares sub-management (DEC-001).
  # A subscription can have only one parent, so mg-workloads stays empty.
  workload_has_own_subscription = var.workload_subscription_id != var.management_subscription_id
}

module "management_groups" {
  source = "../../modules/management-groups"

  platform_subscription_ids = values(local.subscription_ids)
  workload_subscription_ids = local.workload_has_own_subscription ? [var.workload_subscription_id] : []
}

module "budget" {
  source   = "../../modules/budget"
  for_each = var.budgets

  subscription_id = local.subscription_ids[each.key]
  amount          = each.value
}
