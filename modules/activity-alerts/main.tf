# Free activity log alerts for changes to security controls (CIS Azure 5.2).
# The alerts have no action group. Sentinel reads the same events from
# AzureActivity, so the alerts are a second record, not a page.
locals {
  operations = {
    policy-assignment-write = "Microsoft.Authorization/policyAssignments/write"
    policy-assignment-del   = "Microsoft.Authorization/policyAssignments/delete"
    nsg-write               = "Microsoft.Network/networkSecurityGroups/write"
    nsg-delete              = "Microsoft.Network/networkSecurityGroups/delete"
    public-ip-write         = "Microsoft.Network/publicIPAddresses/write"
    public-ip-delete        = "Microsoft.Network/publicIPAddresses/delete"
    security-solution-write = "Microsoft.Security/securitySolutions/write"
    security-solution-del   = "Microsoft.Security/securitySolutions/delete"
    sql-firewall-write      = "Microsoft.Sql/servers/firewallRules/write"
    sql-firewall-delete     = "Microsoft.Sql/servers/firewallRules/delete"
  }

  scope = "/subscriptions/${var.subscription_id}"
}

resource "azurerm_monitor_activity_log_alert" "operation" {
  for_each = local.operations

  name                = "ala-${var.name_prefix}-${each.key}"
  resource_group_name = var.resource_group_name
  location            = "global"
  scopes              = [local.scope]
  description         = "Activity log alert for ${each.value}."
  tags                = var.tags

  criteria {
    category       = "Administrative"
    operation_name = each.value
  }
}

resource "azurerm_monitor_activity_log_alert" "service_health" {
  name                = "ala-${var.name_prefix}-service-health"
  resource_group_name = var.resource_group_name
  location            = "global"
  scopes              = [local.scope]
  description         = "Service Health incidents in this subscription."
  tags                = var.tags

  criteria {
    category = "ServiceHealth"

    service_health {
      events = ["Incident"]
    }
  }
}
