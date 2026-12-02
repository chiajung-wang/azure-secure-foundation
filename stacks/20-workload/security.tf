# Step 9: Key Vault, CMK, encrypted storage, and workload identity roles.

resource "random_string" "suffix" {
  length  = 6
  upper   = false
  special = false
}

module "key_vault" {
  source = "../../modules/key-vault"

  name                 = "kv-notes-${random_string.suffix.result}"
  resource_group_name  = data.azurerm_resource_group.workload.name
  location             = var.location
  tenant_id            = data.azurerm_client_config.current.tenant_id
  allowed_ip_addresses = [var.my_public_ip]
  admin_principal_id   = data.azuread_group.admins.object_id
  pe_subnet_id         = module.network.pe_subnet_id
  private_dns_zone_id  = module.network.private_dns_zone_ids["keyvault"]
  workspace_id         = data.azurerm_log_analytics_workspace.sentinel.id
  tags                 = var.tags

  secrets = {
    notes-api-config = jsonencode({
      storage_account = "stnotes${random_string.suffix.result}"
      container       = "notes"
    })
    # Negative test: id-notes-api must not read this secret (Step 10).
    notes-api-other = jsonencode({
      purpose = "negative test only"
    })
  }
}

# DEC-012: id-notes-cmk wraps and unwraps the storage key with cmk-notes only.
resource "azurerm_role_assignment" "cmk" {
  scope                = module.key_vault.cmk_resource_versionless_id
  role_definition_name = "Key Vault Crypto Service Encryption User"
  principal_id         = module.workload_identity.principal_ids["id-notes-cmk"]
  principal_type       = "ServicePrincipal"
}

# The storage account checks the CMK access when Azure makes it.
resource "time_sleep" "cmk_rbac" {
  create_duration = "90s"
  depends_on      = [azurerm_role_assignment.cmk]
}

module "secure_storage" {
  source = "../../modules/secure-storage"

  name                   = "stnotes${random_string.suffix.result}"
  resource_group_name    = data.azurerm_resource_group.workload.name
  location               = var.location
  cmk_identity_id        = module.workload_identity.ids["id-notes-cmk"]
  cmk_key_versionless_id = module.key_vault.cmk_versionless_id
  pe_subnet_id           = module.network.pe_subnet_id
  private_dns_zone_id    = module.network.private_dns_zone_ids["blob"]
  workspace_id           = data.azurerm_log_analytics_workspace.sentinel.id
  containers             = ["notes", "restricted"] # restricted: negative test only (Step 10)
  tags                   = var.tags

  depends_on = [time_sleep.cmk_rbac]
}

# DEC-010: id-notes-api reads and writes blobs in the notes container only.
resource "azurerm_role_assignment" "api_blob" {
  scope                = module.secure_storage.container_ids["notes"]
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = module.workload_identity.principal_ids["id-notes-api"]
  principal_type       = "ServicePrincipal"
}

# DEC-011: id-notes-api reads the notes-api-config secret only.
resource "azurerm_role_assignment" "api_secret" {
  scope                = module.key_vault.secret_resource_versionless_ids["notes-api-config"]
  role_definition_name = "Key Vault Secrets User"
  principal_id         = module.workload_identity.principal_ids["id-notes-api"]
  principal_type       = "ServicePrincipal"
}
