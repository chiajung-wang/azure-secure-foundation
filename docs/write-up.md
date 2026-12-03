# Write-up: Break a Secure Azure Base and Measure the Detection

## 1. Problem

Many cloud breaches start with a misconfiguration, not with a new exploit. Examples are a public storage container, an open SSH port, or a deleted log export. Most teams use more than one security tool, but few teams know which tool catches which mistake, or how fast.

This project answers that question for one small Azure landing zone. I built a secure base in Terraform. Then I planted six common misconfigurations, one at a time, and measured four detection layers against each one.

## 2. Architecture

The base has these parts:

- **Management groups:** `mg-asf` at the root, with `mg-platform` and `mg-workloads` below it.
- **Two subscriptions:** `sub-management` holds the Terraform state and the workload resource group. `sub-logging` holds the Sentinel workspace and the log archive. A third subscription was not possible on a new personal billing account (DEC-001).
- **Policy baseline:** seven built-in Azure Policy assignments on `mg-asf`.
- **Central logging:** both subscriptions send the activity log to Microsoft Sentinel and to an immutable archive container.
- **IAM model:** four Entra groups and two managed identities. Each role has the smallest scope that works, and each role has a decision log entry.
- **Workload:** `vm-notes` runs a small Python API. It has no public IP. It reads one secret from Key Vault and writes to one storage container through private endpoints. The storage account uses a customer-managed key and no shared keys.

The diagrams are in the [README](../README.md#architecture). The IAM model is in [iam-model.md](iam-model.md).

Before the tests, I took a clean baseline. Checkov had 0 failures, Prowler had 108, and the Defender secure score was 8.2 of 23. I then made the free fixes from DEC-020, and Prowler dropped to 78.

## 3. Attack

I planted each misconfiguration in a local branch, applied it, measured each layer, and fixed it before the next one. Each plant was open for 30 minutes or less.

| # | Misconfiguration | ATT&CK | Impact that I proved |
|---|---|---|---|
| MC-01 | Public blob container | T1530 Data from Cloud Storage | `curl` with no credentials read a canary file (HTTP 200). |
| MC-02 | Owner role for the app identity on the subscription | T1098.003 Additional Cloud Roles | From the VM, the app identity listed the storage account keys. Before the plant, the call returned 403. |
| MC-03 | Storage account key in code, shared key access on | T1552.001 Credentials In Files | The key read a container where the app identity gets 403. |
| MC-04 | Public IP and SSH open to the internet | T1133 External Remote Services | A bot tried to log in as `root` 8 minutes later. |
| MC-05 | Public Key Vault and storage, no purge protection | T1485 Data Destruction, T1530 | I deleted and purged a vault in 40 seconds. Its key is gone for good. |
| MC-06 | Activity log export deleted | T1562.008 Disable or Modify Cloud Logs | The subscription sent no logs to Sentinel for 19 minutes. |

For MC-01, MC-04, and MC-06, I also made the change with the Azure CLI, not with Terraform. This tests the layers against a change that does not go through code.

The MC-03 key was never pushed. I purged the commit from the local history and rotated both storage keys.

## 4. Detection

| Layer | Tools | When it checks |
|---|---|---|
| L1 | Checkov and gitleaks, in pre-commit hooks | Before the commit |
| L2 | Azure Policy | When Azure gets the change, or at the next policy scan |
| L3 | Prowler and Defender for Cloud (free tier) | When the scan runs |
| L4 | Microsoft Sentinel, 10 scheduled KQL rules | Every 10 minutes, on the logs |

Results:

| # | L1 | L2 | L3 Prowler | L4 Sentinel |
|---|---|---|---|---|
| MC-01 | Yes. Missed the CLI change. | Yes, 3 min | Yes | Yes, 11 min |
| MC-02 | **No** | No built-in policy | Partly | Yes, 11 min |
| MC-03 | Checkov yes. **gitleaks no.** | Yes, 13 min | Yes | Yes, 13 min |
| MC-04 | Yes. Missed the CLI change. | Partly | Partly | Yes, 13 min |
| MC-05 | Yes | Partly | Yes | Partly, after the purge |
| MC-06 | Not applicable | No policy | Yes | Yes, 16 min |

Defender for Cloud reported no plant. Its free tier updates more slowly than 30 minutes.

Three example rules from `detections/sentinel/`:

```kusto
// MC-01: a storage account or container allows anonymous access.
AzureActivity
| where OperationNameValue in~ (
    "MICROSOFT.STORAGE/STORAGEACCOUNTS/WRITE",
    "MICROSOFT.STORAGE/STORAGEACCOUNTS/BLOBSERVICES/CONTAINERS/WRITE")
| extend props = parse_json(tostring(Properties_d.requestbody)).properties
| where tobool(props.allowBlobPublicAccess) == true
    or tostring(props.publicAccess) in~ ("Blob", "Container")
```

```kusto
// MC-03b: a blob request uses an account key or a SAS token, not Entra ID.
StorageBlobLogs
| where AuthenticationType in~ ("AccountKey", "SAS")
```

```kusto
// MC-06: someone deletes a diagnostic setting.
AzureActivity
| where OperationNameValue =~ "MICROSOFT.INSIGHTS/DIAGNOSTICSETTINGS/DELETE"
| where ActivityStatusValue in~ ("Success", "Start")
```

MC-03b is a better signal than the `listKeys` rule MC-03. Terraform and Prowler read the keys on each run, so MC-03 is noisy. In this project, no normal client uses a key on the data plane, so each MC-03b alert is real.

## 5. Hardening

Each fix had two parts: remove the misconfiguration, then add a guardrail that blocks a repeat.

| # | Fix | Guardrail | Test of the guardrail |
|---|---|---|---|
| MC-01 | Public access off | `st-no-public` set to `Deny` | The CLI replant failed with `RequestDisallowedByPolicy`. |
| MC-02 | Role removed | Custom Checkov check `CKV2_ASF_1` | The pre-commit hook blocks the plant. |
| MC-03 | Keys rotated, shared key off | `st-no-shared-key` set to `Deny`. New gitleaks rule. | The CLI replant failed with `RequestDisallowedByPolicy`. |
| MC-04 | Public IP and SSH rule removed | `nic-no-public-ip` set to `Deny` | The CLI replant failed with `RequestDisallowedByPolicy`. |
| MC-05 | Storage network closed | `kv-purge-protect` set to `Deny` | A vault create without purge protection failed. |
| MC-06 | Export made again by Terraform | IAM: workload developers have no subscription rights | A test user got `AuthorizationFailed`. |

At the end, I set the whole policy baseline from `Audit` to `Deny`. One exception stays in `Audit`: `kv-no-public-net`. Terraform on my laptop must reach the Key Vault data plane, so the vault keeps public access with a firewall (DEC-017). In production, a CI runner inside the virtual network removes this need.

## 6. Results

| Measure | Baseline | Final |
|---|---|---|
| Checkov failed checks | 0 | 0 (117 passed, including the custom check) |
| Prowler failed checks | 108 (59 high) | 78 (50 high) |
| Defender secure score | 8.2 of 23 | 8.2 of 23 |
| Azure Policy non-compliant | 1 (`kv-notes`, accepted) | 1 (same) |
| gitleaks findings | 0 | 0 |

- All 6 misconfigurations were caught by at least one layer. All 6 now have a guardrail.
- The 30 fixed Prowler findings come from free settings: Entra ID authorization by default on storage, blob versions, activity log alerts, and tenant settings that stop users from making apps or giving consent.
- 38 of the 78 open Prowler findings need a paid feature or license. 30 are paid Defender plans. The others need Bastion, DDoS Protection, Conditional Access, JIT access, or VM backup. The project rules do not allow these services.
- 4 open findings are Prowler limits. Prowler checks Network Watcher in all regions, but policy allows only `eastasia`. Prowler also cannot read the nested condition of the Service Health alert (DEC-020).
- The Defender score did not change. The free tier scores a small set of controls, and most fixes are outside that set.

The evidence for each row is in [results/](results/README.md).

## 7. Lessons learned

**Which layer missed what:**

- **Code scans see only code.** Checkov missed each CLI change. A scheduled `terraform plan` in CI would find this drift.
- **Default rules have gaps.** Checkov has no check for a privileged role on a managed identity. gitleaks 8.30.1 did not find a real Azure storage key. I found both gaps only because I tested with a real plant. Test each scanner with a real example of each secret type and each risk.
- **Policy is slow to report without a manual scan.** In Audit mode, it took 3 to 17 minutes with a manual scan. In Deny mode, it blocks the change at once. Use `Deny` as the default.
- **Sentinel was the most complete layer, but it comes late.** It caught all 6 events in 9 to 16 minutes. For MC-05, the data was already gone when the alert came.
- **Logs do not hold everything.** The activity log has no request body for a Key Vault write, so the rule MC-05b can never fire. Policy must be the control for vault settings.
- **Incident grouping can hide a repeat.** Sentinel added the MC-01 CLI alert to the open incident. An analyst must read the alert count, not only the incident list.
- **IAM is a detection layer too.** The scope of `grp-workload-devs` stopped MC-06 before any tool had to see it.

**What I would change:**

1. Run `terraform plan` on a schedule in CI to find drift from the portal or the CLI.
2. Add a custom Azure Policy that denies Owner for service principals and managed identities.
3. Change MC-05b to alert on each new Key Vault, or remove it.
4. Add policies for the NSG SSH rule and for storage public network access. Neither had a built-in policy in the baseline.
5. Use a separate workload subscription, PIM for admin roles, and a CI runner inside the network. Remove the `kv-no-public-net` exception.
6. Add an action group so that the activity log alerts reach an on-call person.

## Summary

I built an Azure landing zone in Terraform with four security layers. Then I broke it in six ways and measured which layer caught each break, and how fast.

Checkov missed each change that I made with the CLI. It also had no check for an Owner role on an app identity, so I wrote one. Sentinel caught all six events in 9 to 16 minutes. My IAM design stopped a workload developer from deleting the audit logs.

No single layer caught everything. A secure base needs several layers, and each layer must be tested with a real plant. I recorded each permission and each trade-off in the decision log.
