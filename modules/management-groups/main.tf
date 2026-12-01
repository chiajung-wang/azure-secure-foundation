resource "azurerm_management_group" "root" {
  name         = var.root_name
  display_name = var.root_display_name
}

resource "azurerm_management_group" "platform" {
  name                       = "mg-platform"
  display_name               = "Platform"
  parent_management_group_id = azurerm_management_group.root.id
  subscription_ids           = var.platform_subscription_ids
}

resource "azurerm_management_group" "workloads" {
  name                       = "mg-workloads"
  display_name               = "Workloads"
  parent_management_group_id = azurerm_management_group.root.id
  subscription_ids           = var.workload_subscription_ids
}
