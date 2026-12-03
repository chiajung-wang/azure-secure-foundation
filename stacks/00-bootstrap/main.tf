data "azurerm_client_config" "current" {}

resource "random_string" "suffix" {
  length  = 6
  upper   = false
  special = false
}

resource "azurerm_resource_group" "tfstate" {
  name     = "rg-tfstate"
  location = var.location
  tags     = var.tags
}

resource "azurerm_storage_account" "tfstate" {
  # checkov:skip=CKV_AZURE_59:Public network access stays on. Terraform runs from a laptop with no VPN. Entra ID auth only. See DEC-002.
  # checkov:skip=CKV2_AZURE_33:No private endpoint. It needs a VPN or Bastion, and the guide forbids paid network services. See DEC-002.
  # checkov:skip=CKV2_AZURE_1:Microsoft-managed keys. A CMK needs a Key Vault before the state exists. See DEC-002.
  # checkov:skip=CKV_AZURE_33:The account has no queues.
  name                            = "sttfstate${random_string.suffix.result}"
  resource_group_name             = azurerm_resource_group.tfstate.name
  location                        = var.location
  account_tier                    = "Standard"
  account_replication_type        = "GZRS"
  min_tls_version                 = "TLS1_2"
  https_traffic_only_enabled      = true
  allow_nested_items_to_be_public = false
  shared_access_key_enabled       = false # Entra ID auth only
  default_to_oauth_authentication = true
  tags                            = var.tags

  blob_properties {
    versioning_enabled = true

    delete_retention_policy {
      days = 14
    }

    container_delete_retention_policy {
      days = 14
    }
  }

  lifecycle {
    prevent_destroy = true # Platform data. Never delete it with Terraform.
  }
}

resource "azurerm_storage_container" "tfstate" {
  # checkov:skip=CKV2_AZURE_21:Step 5 adds blob read logs to the central workspace. See DEC-002.
  name                  = "tfstate"
  storage_account_id    = azurerm_storage_account.tfstate.id # Management plane, no keys
  container_access_type = "private"

  lifecycle {
    prevent_destroy = true # Platform data. Never delete it with Terraform.
  }
}

resource "azurerm_role_assignment" "me_state" {
  scope                = azurerm_storage_account.tfstate.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = data.azurerm_client_config.current.object_id
}

resource "azurerm_management_lock" "tfstate" {
  name       = "lock-tfstate-nodelete"
  scope      = azurerm_resource_group.tfstate.id
  lock_level = "CanNotDelete"
  notes      = "Protects the Terraform state. Remove this lock only to delete the bootstrap stack."
}
