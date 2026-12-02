# Sentinel Detection Rules

These rules are Layer 4 of the detection model. Each rule finds one Step 12 misconfiguration in `AzureActivity` or `StorageBlobLogs`.

`stacks/10-platform/detections.tf` deploys each file as a Sentinel scheduled rule in `log-asf-sentinel`.

| File | Rule | Severity | ATT&CK |
|---|---|---|---|
| `mc-01-public-blob.kql` | Storage allows anonymous public blob access | High | T1530 |
| `mc-02-privileged-role-assignment.kql` | Privileged role assigned | High | T1098.003 |
| `mc-03-storage-listkeys.kql` | Storage account keys read | Low | T1552.001 |
| `mc-03b-storage-key-use.kql` | Blob request uses an account key or SAS | High | T1552.001 |
| `mc-04-ssh-open-to-internet.kql` | NSG allows SSH from the internet | High | T1133 |
| `mc-04b-public-ip-on-nic.kql` | Public IP attached to a network interface | Medium | T1133 |
| `mc-05-keyvault-purge.kql` | Deleted Key Vault purged | High | T1485 |
| `mc-05b-keyvault-open-network.kql` | Key Vault open to public networks or without purge protection | Medium | T1530, T1485 |
| `mc-06-diagnostic-setting-deleted.kql` | Diagnostic setting deleted | High | T1562.008 |
| `mc-06b-activity-log-heartbeat.kql.tftpl` | Subscription sent no activity log for 24 hours | Medium | T1562.008 |

## Schedule

- The event rules run every 10 minutes and look back 20 minutes. The overlap covers the ingestion delay of `AzureActivity`. Incident grouping puts a repeated alert into the same incident.
- The heartbeat rule runs every hour and looks back 1 day.

## Known noise

- **MC-02:** Terraform makes privileged role assignments for the platform groups. Each new platform role makes one alert.
- **MC-03:** The `azurerm` provider and Prowler read the storage account keys on each run, even when shared keys are off. So this rule has Low severity. MC-03b finds the real use of a key.
- **MC-06b:** A lab subscription with no changes for a full day makes an alert.

## Limits

- **MC-06:** If the deleted setting is the activity log export, the delete event may not reach the workspace. MC-06b finds the missing logs later.
- Most rules read `Properties_d.requestbody`. Azure writes the request body only for some events, usually the `Start` event.

## Test a query

Run a query against the workspace before you change it:

```bash
az monitor log-analytics query -w <workspace-customer-id> \
  --analytics-query "$(cat detections/sentinel/mc-01-public-blob.kql)" --timespan P7D
```
