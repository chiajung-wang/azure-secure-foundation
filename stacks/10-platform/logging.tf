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

data "azurerm_client_config" "current" {}

# The platform admin can read the archive, but cannot change it (DEC-004).
resource "azurerm_role_assignment" "admin_archive_reader" {
  provider             = azurerm.logging
  scope                = module.central_logging.archive_container_id
  role_definition_name = "Storage Blob Data Reader"
  principal_id         = data.azurerm_client_config.current.object_id
}
