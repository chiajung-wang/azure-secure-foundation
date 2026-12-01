locals {
  # key (24 characters or less) => built-in policy and the Step 12 misconfiguration that it maps to
  policies = {
    st-no-public       = { display_name = "Storage account public access should be disallowed", has_effect = true }    # MC-01
    st-no-shared-key   = { display_name = "Storage accounts should prevent shared key access", has_effect = true }     # MC-03
    nic-no-public-ip   = { display_name = "Network interfaces should not have public IPs", has_effect = false }        # MC-04
    st-secure-transfer = { display_name = "Secure transfer to storage accounts should be enabled", has_effect = true } # MC-05
    kv-purge-protect   = { display_name = "Key vaults should have deletion protection enabled", has_effect = true }    # MC-05
    kv-no-public-net   = { display_name = "Azure Key Vault should disable public network access", has_effect = true }  # MC-05
    allowed-locations  = { display_name = "Allowed locations", has_effect = true }                                     # All
  }

  effects = { for k, _ in local.policies : k => lookup(var.effect_overrides, k, var.policy_effect) }

  extra_parameters = {
    allowed-locations = { listOfAllowedLocations = { value = var.allowed_locations } }
  }
}

data "azurerm_policy_definition" "this" {
  for_each     = local.policies
  display_name = each.value.display_name
}

resource "azurerm_management_group_policy_assignment" "this" {
  for_each = local.policies

  name                 = each.key
  display_name         = each.value.display_name
  management_group_id  = var.root_management_group_id
  policy_definition_id = data.azurerm_policy_definition.this[each.key].id

  # A policy with no effect parameter always denies.
  # DoNotEnforce makes it report only, the same as Audit.
  enforce = each.value.has_effect ? local.effects[each.key] != "Disabled" : local.effects[each.key] == "Deny"

  parameters = jsonencode(merge(
    each.value.has_effect ? { effect = { value = local.effects[each.key] } } : {},
    lookup(local.extra_parameters, each.key, {}),
  ))
}
