data "azurerm_client_config" "current" {}

data "azurerm_log_analytics_workspace" "sentinel" {
  provider            = azurerm.logging
  name                = var.workspace_name
  resource_group_name = var.workspace_resource_group_name
}

data "azuread_group" "admins" {
  display_name     = var.admin_group_name
  security_enabled = true
}
