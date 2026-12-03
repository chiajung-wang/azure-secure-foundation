# Free activity log alerts in each subscription (DEC-020).
# An activity log alert must be in the subscription that it watches.
resource "azurerm_resource_group" "monitoring" {
  name     = "rg-monitoring"
  location = var.location
  tags     = var.tags
}

module "alerts_management" {
  source = "../../modules/activity-alerts"

  name_prefix         = "sub-management"
  resource_group_name = azurerm_resource_group.monitoring.name
  subscription_id     = var.management_subscription_id
  tags                = var.tags
}

module "alerts_logging" {
  source = "../../modules/activity-alerts"
  providers = {
    azurerm = azurerm.logging
  }

  name_prefix         = "sub-logging"
  resource_group_name = var.workspace_resource_group_name
  subscription_id     = var.logging_subscription_id
  tags                = var.tags
}
