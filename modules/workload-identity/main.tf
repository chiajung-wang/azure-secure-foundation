# This module makes identities only. Step 9 assigns their roles,
# after the Key Vault, key, secret, and container exist.
resource "azurerm_user_assigned_identity" "this" {
  for_each = var.identities

  name                = each.key
  resource_group_name = var.resource_group_name
  location            = var.location
  tags                = merge(var.tags, { purpose = each.value })
}
