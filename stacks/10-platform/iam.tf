# IAM model: see docs/iam-model.md and DEC-006 to DEC-014.

data "azurerm_client_config" "current" {}

locals {
  groups = {
    grp-platform-admins  = "Runs Terraform for the platform. Owner on mg-asf."
    grp-security-readers = "Reads Defender and Policy findings. Cannot change anything."
    grp-workload-devs    = "Deploys notes-api. Contributor on rg-notes-workload only."
    grp-soc-analysts     = "Handles Sentinel incidents. Cannot change rules."
  }

  # Each entry is one role assignment and one decision log entry.
  group_roles = {
    platform-owner = {
      group = "grp-platform-admins"
      role  = "Owner"
      scope = module.management_groups.root_id # DEC-006
    }
    platform-archive-reader = {
      group = "grp-platform-admins"
      role  = "Storage Blob Data Reader"
      scope = module.central_logging.archive_container_id # DEC-004
    }
    security-reader = {
      group = "grp-security-readers"
      role  = "Security Reader"
      scope = module.management_groups.root_id # DEC-007
    }
    security-reader-reader = {
      group = "grp-security-readers"
      role  = "Reader"
      scope = module.management_groups.root_id # DEC-007
    }
    workload-contributor = {
      group = "grp-workload-devs"
      role  = "Contributor"
      scope = azurerm_resource_group.workload.id # DEC-008
    }
    soc-responder = {
      group = "grp-soc-analysts"
      role  = "Microsoft Sentinel Responder"
      scope = data.azurerm_log_analytics_workspace.sentinel.id # DEC-009
    }
  }
}

resource "azuread_group" "this" {
  for_each = local.groups

  display_name     = each.key
  description      = each.value
  security_enabled = true
  mail_enabled     = false
  owners           = [data.azurerm_client_config.current.object_id]
}

# Only the platform admin is a member of a group (7.6).
resource "azuread_group_member" "platform_admin" {
  group_object_id  = azuread_group.this["grp-platform-admins"].object_id
  member_object_id = data.azurerm_client_config.current.object_id
}

# The platform stack keeps this resource group, so the workload-devs role
# stays when the workload stack is destroyed (DEC-014).
resource "azurerm_resource_group" "workload" {
  name     = "rg-notes-workload"
  location = var.location
  tags     = merge(var.tags, { workload = "notes-api" })
}

resource "azurerm_role_assignment" "group" {
  for_each = local.group_roles

  scope                = each.value.scope
  role_definition_name = each.value.role
  principal_id         = azuread_group.this[each.value.group].object_id
  principal_type       = "Group"
  description          = "${each.value.group}: ${each.key}. See docs/iam-model.md."
}
