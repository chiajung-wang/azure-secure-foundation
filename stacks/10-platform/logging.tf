# Terraform reads the Sentinel workspace but does not manage it.
# So `terraform destroy` cannot delete it.
data "azurerm_log_analytics_workspace" "sentinel" {
  provider            = azurerm.logging
  name                = var.workspace_name
  resource_group_name = var.workspace_resource_group_name
}

data "azurerm_storage_account" "tfstate" {
  name                = var.state_storage_account_name
  resource_group_name = "rg-tfstate"
}

module "central_logging" {
  source = "../../modules/central-logging"
  providers = {
    azurerm = azurerm.logging
  }

  resource_group_name = var.workspace_resource_group_name
  location            = var.location
  workspace_id        = data.azurerm_log_analytics_workspace.sentinel.id
  subscription_ids    = local.subscription_ids
  tags                = var.tags

  blob_log_storage_ids = {
    tfstate = data.azurerm_storage_account.tfstate.id
  }
}

# Turns on Microsoft Sentinel for the workspace. Terraform does not manage the
# workspace itself (Step 5), but it manages the Sentinel onboarding (DEC-019).
resource "azurerm_sentinel_log_analytics_workspace_onboarding" "this" {
  provider     = azurerm.logging
  workspace_id = data.azurerm_log_analytics_workspace.sentinel.id
}
