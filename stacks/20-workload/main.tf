data "azurerm_resource_group" "workload" {
  name = var.resource_group_name
}

module "workload_identity" {
  source = "../../modules/workload-identity"

  resource_group_name = data.azurerm_resource_group.workload.name
  location            = var.location
  tags                = var.tags

  identities = {
    id-notes-api = "notes-api reads notes and one config secret"
    id-notes-cmk = "storage account uses the customer-managed key"
  }
}
