# Step 12: Sentinel scheduled rules for the six misconfigurations.
# Each query is a file in detections/sentinel/. See detections/sentinel/README.md.

locals {
  detection_dir = "${path.module}/../../detections/sentinel"

  detections = {
    mc-01-public-blob = {
      display_name   = "MC-01 Storage allows anonymous public blob access"
      severity       = "High"
      tactics        = ["Collection"]
      techniques     = ["T1530"]
      sub_techniques = []
    }
    mc-02-privileged-role-assignment = {
      display_name   = "MC-02 Privileged role assigned"
      severity       = "High"
      tactics        = ["Persistence", "PrivilegeEscalation"]
      techniques     = ["T1098"]
      sub_techniques = ["T1098.003"]
    }
    mc-03-storage-listkeys = {
      display_name   = "MC-03 Storage account keys read"
      severity       = "Low" # Terraform and Prowler read keys on each run (DEC-019).
      tactics        = ["CredentialAccess"]
      techniques     = ["T1552"]
      sub_techniques = ["T1552.001"]
    }
    mc-03b-storage-key-use = {
      display_name   = "MC-03b Blob request uses an account key or SAS"
      severity       = "High"
      tactics        = ["CredentialAccess"]
      techniques     = ["T1552"]
      sub_techniques = ["T1552.001"]
    }
    mc-04-ssh-open-to-internet = {
      display_name   = "MC-04 NSG allows SSH from the internet"
      severity       = "High"
      tactics        = ["InitialAccess", "Persistence"]
      techniques     = ["T1133"]
      sub_techniques = []
    }
    mc-04b-public-ip-on-nic = {
      display_name   = "MC-04b Public IP attached to a network interface"
      severity       = "Medium"
      tactics        = ["InitialAccess"]
      techniques     = ["T1133"]
      sub_techniques = []
    }
    mc-05-keyvault-purge = {
      display_name   = "MC-05 Deleted Key Vault purged"
      severity       = "High"
      tactics        = ["Impact"]
      techniques     = ["T1485"]
      sub_techniques = []
    }
    mc-05b-keyvault-open-network = {
      display_name   = "MC-05b Key Vault open to public networks or without purge protection"
      severity       = "Medium"
      tactics        = ["Collection", "Impact"]
      techniques     = ["T1530", "T1485"]
      sub_techniques = []
    }
    mc-06-diagnostic-setting-deleted = {
      display_name   = "MC-06 Diagnostic setting deleted"
      severity       = "High"
      tactics        = ["DefenseEvasion"]
      techniques     = ["T1562"]
      sub_techniques = ["T1562.008"]
    }
  }

  heartbeat_query = templatefile("${local.detection_dir}/mc-06b-activity-log-heartbeat.kql.tftpl", {
    subscription_ids = jsonencode(values(local.subscription_ids))
  })
}

resource "azurerm_sentinel_alert_rule_scheduled" "detection" {
  provider = azurerm.logging
  for_each = local.detections

  name                       = each.key
  log_analytics_workspace_id = data.azurerm_log_analytics_workspace.sentinel.id
  display_name               = each.value.display_name
  description                = join(" ", compact(["Azure Secure Foundation, Step 12.", length(each.value.sub_techniques) > 0 ? "ATT&CK ${join(", ", each.value.sub_techniques)}." : "", "Query: detections/sentinel/${each.key}.kql"]))
  severity                   = each.value.severity
  query                      = file("${local.detection_dir}/${each.key}.kql")
  query_frequency            = "PT10M"
  query_period               = "PT20M" # Overlap covers the AzureActivity ingestion delay.
  trigger_operator           = "GreaterThan"
  trigger_threshold          = 0
  tactics                    = each.value.tactics
  techniques                 = each.value.techniques

  event_grouping {
    aggregation_method = "AlertPerResult"
  }

  incident {
    create_incident_enabled = true

    grouping {
      enabled                 = true
      lookback_duration       = "PT1H" # The overlap can find one event twice. Group the alerts in one incident.
      entity_matching_method  = "AllEntities"
      reopen_closed_incidents = false
    }
  }

  depends_on = [azurerm_sentinel_log_analytics_workspace_onboarding.this]

  entity_mapping {
    entity_type = "AzureResource"
    field_mapping {
      identifier  = "ResourceId"
      column_name = "_ResourceId"
    }
  }

  entity_mapping {
    entity_type = "IP"
    field_mapping {
      identifier  = "Address"
      column_name = "CallerIpAddress"
    }
  }
}

resource "azurerm_sentinel_alert_rule_scheduled" "heartbeat" {
  provider = azurerm.logging

  name                       = "mc-06b-activity-log-heartbeat"
  log_analytics_workspace_id = data.azurerm_log_analytics_workspace.sentinel.id
  display_name               = "MC-06b Subscription sent no activity log for 24 hours"
  description                = "Azure Secure Foundation, Step 12. ATT&CK T1562.008. Query: detections/sentinel/mc-06b-activity-log-heartbeat.kql.tftpl"
  severity                   = "Medium"
  query                      = local.heartbeat_query
  query_frequency            = "PT1H"
  query_period               = "P1D"
  trigger_operator           = "GreaterThan"
  trigger_threshold          = 0
  tactics                    = ["DefenseEvasion"]
  techniques                 = ["T1562"]
  depends_on                 = [azurerm_sentinel_log_analytics_workspace_onboarding.this]

  event_grouping {
    aggregation_method = "AlertPerResult"
  }

  incident {
    create_incident_enabled = true

    grouping {
      enabled                 = true
      lookback_duration       = "P1D"
      entity_matching_method  = "AllEntities"
      reopen_closed_incidents = false
    }
  }
}
