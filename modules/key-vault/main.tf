# tflint-ignore: azurerm_resources_missing_prevent_destroy # Workload data. The stack is destroyed after each session (DEC-014).
resource "azurerm_key_vault" "this" {
  # checkov:skip=CKV_AZURE_189:Public network access stays on with default deny. Terraform on the laptop needs the data plane. See DEC-017.
  name                          = var.name
  location                      = var.location
  resource_group_name           = var.resource_group_name
  tenant_id                     = var.tenant_id
  sku_name                      = "standard"
  rbac_authorization_enabled    = true
  purge_protection_enabled      = true
  soft_delete_retention_days    = 7
  public_network_access_enabled = true # Terraform needs the data plane. network_acls limits it.
  tags                          = var.tags

  network_acls {
    default_action = "Deny"
    bypass         = "AzureServices" # Azure Storage reads the CMK as a trusted service.
    ip_rules       = var.allowed_ip_addresses
  }
}

# The admin group manages keys and secrets. Crypto Officer and Secrets Officer
# are smaller than Key Vault Administrator, which can also change access.
resource "azurerm_role_assignment" "admin" {
  for_each = toset(["Key Vault Crypto Officer", "Key Vault Secrets Officer"])

  scope                = azurerm_key_vault.this.id
  role_definition_name = each.value
  principal_id         = var.admin_principal_id
  principal_type       = "Group"
}

# A new role can take a few minutes to reach the Key Vault data plane.
resource "time_sleep" "admin_rbac" {
  create_duration = "120s"
  depends_on      = [azurerm_role_assignment.admin]
}

resource "time_offset" "expiry" {
  offset_days = 90
}

# tflint-ignore: azurerm_resources_missing_prevent_destroy # Workload data. The stack is destroyed after each session (DEC-014).
resource "azurerm_key_vault_key" "cmk" {
  # checkov:skip=CKV_AZURE_112:Software key. An HSM key needs the Premium tier. See DEC-017.
  name            = var.cmk_name
  key_vault_id    = azurerm_key_vault.this.id
  key_type        = "RSA"
  key_size        = 3072
  key_opts        = ["wrapKey", "unwrapKey"]
  expiration_date = time_offset.expiry.rfc3339

  rotation_policy {
    expire_after         = "P90D"
    notify_before_expiry = "P29D"

    automatic {
      time_before_expiry = "P30D"
    }
  }

  depends_on = [time_sleep.admin_rbac]
}

resource "azurerm_key_vault_secret" "this" {
  for_each = nonsensitive(toset(keys(var.secrets)))

  name            = each.value
  value           = var.secrets[each.value]
  key_vault_id    = azurerm_key_vault.this.id
  content_type    = "application/json"
  expiration_date = time_offset.expiry.rfc3339

  depends_on = [time_sleep.admin_rbac]
}

resource "azurerm_private_endpoint" "this" {
  name                = "pe-keyvault"
  location            = var.location
  resource_group_name = var.resource_group_name
  subnet_id           = var.pe_subnet_id
  tags                = var.tags

  private_service_connection {
    name                           = "psc-keyvault"
    private_connection_resource_id = azurerm_key_vault.this.id
    subresource_names              = ["vault"]
    is_manual_connection           = false
  }

  private_dns_zone_group {
    name                 = "default"
    private_dns_zone_ids = [var.private_dns_zone_id]
  }
}

resource "azurerm_monitor_diagnostic_setting" "this" {
  name                       = "kv-to-central"
  target_resource_id         = azurerm_key_vault.this.id
  log_analytics_workspace_id = var.workspace_id

  enabled_log { category = "AuditEvent" }
}
