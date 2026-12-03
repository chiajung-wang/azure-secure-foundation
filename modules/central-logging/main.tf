resource "random_string" "suffix" {
  length  = 6
  upper   = false
  special = false
}

resource "azurerm_storage_account" "archive" {
  # checkov:skip=CKV_AZURE_59:Public network access stays on. Terraform runs from a laptop with no VPN. Entra ID auth only. See DEC-002.
  # checkov:skip=CKV2_AZURE_33:No private endpoint. It needs a VPN or Bastion, and the guide forbids paid network services. See DEC-002.
  # checkov:skip=CKV2_AZURE_1:Microsoft-managed keys. The archive must not depend on the workload Key Vault. See DEC-002.
  # checkov:skip=CKV_AZURE_33:The account has no queues.
  name                            = "stlogarch${random_string.suffix.result}"
  resource_group_name             = var.resource_group_name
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

# Azure Monitor always writes the activity log to this container name.
resource "azurerm_storage_container" "archive" {
  # checkov:skip=CKV2_AZURE_21:The blob-to-central diagnostic setting sends blob read logs. Checkov does not detect it.
  name                  = "insights-activity-logs"
  storage_account_id    = azurerm_storage_account.archive.id
  container_access_type = "private"

  lifecycle {
    prevent_destroy = true # Platform data. Never delete it with Terraform.
  }
}

resource "azurerm_storage_container_immutability_policy" "archive" {
  storage_container_resource_manager_id = azurerm_storage_container.archive.id
  immutability_period_in_days           = var.immutability_days
  protected_append_writes_enabled       = true
  locked                                = false # Lab only. Production locks it.
}

resource "azurerm_monitor_diagnostic_setting" "activity" {
  for_each = var.subscription_ids

  name                       = "activity-to-central"
  target_resource_id         = "/subscriptions/${each.value}"
  log_analytics_workspace_id = var.workspace_id
  storage_account_id         = azurerm_storage_account.archive.id

  enabled_log { category = "Administrative" }
  enabled_log { category = "Security" }
  enabled_log { category = "Policy" }
  enabled_log { category = "Alert" }

  depends_on = [azurerm_storage_container_immutability_policy.archive]
}

# Blob logs for the archive and for the other storage accounts (DEC-002).
resource "azurerm_monitor_diagnostic_setting" "blob" {
  for_each = merge({ archive = azurerm_storage_account.archive.id }, var.blob_log_storage_ids)

  name                       = "blob-to-central"
  target_resource_id         = "${each.value}/blobServices/default"
  log_analytics_workspace_id = var.workspace_id

  enabled_log { category = "StorageRead" }
  enabled_log { category = "StorageWrite" }
  enabled_log { category = "StorageDelete" }
}
