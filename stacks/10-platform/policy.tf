module "policy_baseline" {
  source = "../../modules/policy-baseline"

  root_management_group_id = module.management_groups.root_id
  policy_effect            = var.policy_effect
  effect_overrides         = var.policy_effect_overrides
  allowed_locations        = [var.location]
}
