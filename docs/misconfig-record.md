# Misconfiguration records (Step 12)

One record for each planted misconfiguration. All times are UTC. The plant commits are on the local branch `lab/misconfig`. The fix commits are on `main`.

## MC-01 — Public blob container

| Field | Value |
|---|---|
| ATT&CK | T1530 Data from Cloud Storage |
| Planted | commit `1400631`, tag `mc-01-planted`. Applied 2026-12-03 01:36:39. |
| Why it is dangerous | Anyone on the internet can read the blobs in the container with no credentials. `curl` read `canary.txt` with HTTP 200. |
| L1 Checkov | 4 failed checks before deploy: `CKV_AZURE_59`, `CKV_AZURE_190`, `CKV_AZURE_34`, `CKV2_AZURE_47`. The pre-commit hook blocked the commit. The plant used `--no-verify`. |
| L2 Azure Policy | `st-no-public` non-compliant at 01:39:40, 3 min after the apply (Audit, manual scan). |
| L3 Prowler | 3 high findings at once: `storage_blob_public_access_level_is_disabled`, `storage_account_public_network_access_disabled`, `storage_default_network_access_rule_is_denied`. |
| L3 Defender for Cloud | Not recorded. Defender updates its assessments slowly, and the plant was open for 26 min only. |
| L4 Sentinel | The event reached `AzureActivity` at 01:42:44, about 6 min after the apply. Incident MC-01 at 01:47:38, 11 min after the apply. |
| Change in CLI | `az storage account update --allow-blob-public-access true` at 02:02:32. L1 missed it. `terraform plan` showed the drift. Prowler caught it at 02:03, 1 min after. Policy at 02:20:45, 18 min after. Sentinel alert at 02:17:32, 15 min after. |
| Fix | Applied from `main` at 02:02:26. `curl` then returned HTTP 403. The public container was open for 26 min. Tag `mc-01-fixed`. |
| Guardrail | `st-no-public` set to `Deny`. The CLI replant at 02:33:20 failed with `RequestDisallowedByPolicy`. |
| Evidence | `docs/results/mc-01/` |
| Lesson | Code scanning alone misses console and CLI changes. Sentinel added the CLI alert to the open MC-01 incident and made no new incident, because the 1-hour grouping matched the same resource and IP. An analyst must read the alert count, not only the incident list. |

Notes:

- The admin account has no data role on `stnotes*`. The canary upload needed a temporary `Storage Blob Data Contributor` role on the `public-canary` container. The role was removed after the test.
- The MC-03 rule made Low incidents during these Terraform and Prowler runs, as DEC-019 expects.

## MC-02 — Owner role for the app identity

| Field | Value |
|---|---|
| ATT&CK | T1098.003 Account Manipulation: Additional Cloud Roles |
| Planted | commit `8556982`, tag `mc-02-planted`. Applied 2026-12-03 02:36:43. |
| Why it is dangerous | `id-notes-api` became Owner of `sub-management`. Anyone who controls the app controls the subscription. From the VM, the identity listed the storage account keys at 02:38. Before the plant, the same call returned 403. |
| L1 Checkov | Missed. No built-in check looks at the role name. The pre-commit hook allowed the commit. |
| L2 Azure Policy | No built-in policy. Not tested. |
| L3 Prowler | Partly. No check finds a managed identity with Owner. `iam_subscription_owners_between_2_and_3` failed, because the owner count rose from 3 to 4. |
| L3 Defender for Cloud | Not recorded. The plant was open for 6 min only. |
| L4 Sentinel | The event reached `AzureActivity` at 02:45:00, about 9 min after the apply. Incident MC-02 at 02:47:41, 11 min after the apply. |
| Change in CLI | Not done. The guide asks for it on MC-01, MC-04, and MC-06 only. |
| Fix | The role was removed from `main` at 02:43:02. It was in place for 6 min. Tag `mc-02-fixed`. |
| Guardrail | Custom Checkov check `CKV2_ASF_1` in `.checkov/policies/`. It fails a privileged role (Owner, Contributor, User Access Administrator, Role Based Access Control Administrator) when `principal_type` is not `Group` or `User`. The pre-commit hook now blocks the MC-02 plant. |
| Evidence | `docs/results/mc-02/` |
| Lesson | The cloud-side layers do not find this misconfiguration quickly. Only Sentinel gave a direct alert. The code check must be custom. A custom Azure Policy that denies Owner for service principals is a possible next item. |

Notes:

- The VM has no outbound path when the NAT gateway is off. The impact test turned the NAT gateway on from 02:37 to 02:39.
- The `restricted` blob still returned 403. Owner gives control-plane access, not data-plane access. But Owner can give itself a data role.
- The custom check needs Checkov on Python 3.11 or earlier. On Python 3.15, Checkov fails when it loads a YAML custom check.

## MC-03 — Storage key in code

| Field | Value |
|---|---|
| ATT&CK | T1552.001 Unsecured Credentials: Credentials In Files |
| Planted | Local commit, tag `mc-03-planted`. The commit, the tag, and the branch were purged after the test. Shared key on at 03:14:28. |
| Why it is dangerous | The key gives full data access and goes around RBAC. From the VM, the key listed the `restricted` container, where the app identity gets 403. |
| L1 Checkov | `CKV2_AZURE_40` failed before deploy. The hook blocked the commit. |
| L1 gitleaks | Missed. The default rules of gitleaks 8.30.1 did not find the key in `config.py`, in the hook and in `gitleaks git`. A new rule `azure-storage-account-key` in `.gitleaks.toml` finds it. |
| L2 Azure Policy | `st-no-shared-key` non-compliant at 03:27:01, 13 min after the change. It needed a manual scan. No result came in the first 11 min without it. |
| L3 Prowler | `storage_account_key_access_disabled` (high) at once. |
| L3 Defender for Cloud | Not recorded. The plant was open for 20 min only. |
| L4 Sentinel | MC-03 alert at 03:27:33 for `listKeys`, 13 min after. MC-03b High incident at 03:27:37 for the key use, 13 min after. `StorageBlobLogs` shows 2 `ListBlobs` calls with `AccountKey`. |
| Change in CLI | Not done. The guide asks for it on MC-01, MC-04, and MC-06 only. |
| Fix | Keys rotated at 03:30:33, 16 min after the read. Shared key off at 03:34:39. |
| Guardrail | `st-no-shared-key` set to `Deny`. The CLI replant at 03:37:42 failed with `RequestDisallowedByPolicy`. The gitleaks hook blocks a staged key. |
| Evidence | `docs/results/mc-03/evidence.txt` |
| Lesson | A secret scanner with default rules is not enough. Test it with a real secret of each type that the project uses. MC-03b on the data plane is a better signal than MC-03 on `listKeys`, because tools read keys on each run. |

Notes:

- The key went to the VM in a Run Command script. Azure keeps the script in the Run Command record. The rotation made that copy useless.
- The MC-03 rule also alerted on the MC-02 identity `listKeys` call at 02:38:10. The alert came at 02:57:29, 19 min after the call.

## MC-04 — Public IP and open SSH

| Field | Value |
|---|---|
| ATT&CK | T1133 External Remote Services |
| Planted | commit `00930ca`, tag `mc-04-planted`. Applied 2026-12-03 04:04:16. |
| Why it is dangerous | Port 22 of `vm-notes` was open to the whole internet. A login attempt as `root` came after 8 min. A weak or leaked credential would give a shell on the VM and its identity. |
| L1 Checkov | 2 failed checks before deploy: `CKV_AZURE_10` (SSH from the internet), `CKV_AZURE_119` (public IP on the NIC). The hook blocked the commit. |
| L2 Azure Policy | `nic-no-public-ip` non-compliant at 04:21:10, 17 min after, with a manual scan. No baseline policy covers the NSG rule. |
| L3 Prowler | `network_ssh_internet_access_restricted` failed at once. No Prowler check failed for the public IP itself. |
| L3 Defender for Cloud | Not recorded. The plant was open for 30 min only. |
| L4 Sentinel | Incident MC-04 at 04:17:33 and incident MC-04b at 04:17:43, 13 min after. |
| Change in CLI | NSG rule only, at 04:35:03, with no public IP. L1 missed it. `terraform plan` showed the drift. Prowler caught it at 04:35:45. Sentinel MC-04 alert at 04:47:30, 12 min after. |
| Fix | Port 22 closed at 04:33:51, after 30 min. The first apply failed (see notes). Tag `mc-04-fixed`. |
| Guardrail | `nic-no-public-ip` set to `Deny`. The CLI replant at 04:38:14 failed with `RequestDisallowedByPolicy`. Sentinel MC-04b also alerted on the denied attempt. |
| Evidence | `docs/results/mc-04/` |
| Lesson | Bots found the open port in 8 min. Key-only SSH stopped them. The NSG rule has no Policy guardrail in this baseline, so Checkov and Sentinel are the only controls for it. |

Notes:

- The first fix apply failed. Terraform tried to delete the public IP while the NIC still used it. A `-target` apply of the NIC and the NSG ran first. Then a normal apply deleted the public IP. Plan this order for any fix that removes a resource that another resource uses.
- The SSH log shows 2 attempts from other sources in 30 min: `root` at 04:12:37 and `sshd` at 04:22:59. Both ended before authentication.

## MC-05 — Public Key Vault and storage, no purge protection

| Field | Value |
|---|---|
| ATT&CK | T1485 Data Destruction, T1530 Data from Cloud Storage |
| Planted | commit `b92048c`, tag `mc-05-planted`. Applied 2026-12-03 05:05:34. |
| Why it is dangerous | A vault with no purge protection can be deleted and purged in 40 s. The key `doomed-key` is gone for good. If a CMK had been in this vault, the data that it encrypts would be lost too. |
| L1 Checkov | 8 failed checks before deploy, for example `CKV_AZURE_110` (purge protection), `CKV_AZURE_189` (public network), `CKV_AZURE_59` (storage public access). |
| L2 Azure Policy | `kv-purge-protect` and `kv-no-public-net` non-compliant at 05:07:00, 1.5 min after, with a manual scan. No baseline policy covers storage public network access. |
| L3 Prowler | 7 new failures at once, for example `keyvault_recoverable` and `storage_account_public_network_access_disabled`. |
| L3 Defender for Cloud | Not recorded. The plant was open for 14 min only. |
| L4 Sentinel | MC-05 incident at 05:27:32, 9 min after the purge. MC-05b missed the weak vault (see notes). |
| Change in CLI | Not done. The guide asks for it on MC-01, MC-04, and MC-06 only. The delete and purge used the CLI. |
| Fix | Storage public network off at 05:19:56. `kv-weak` was already purged. Tag `mc-05-fixed`. |
| Guardrail | `kv-purge-protect` set to `Deny`. A CLI create without purge protection at 05:22:25 failed with `RequestDisallowedByPolicy`. `kv-no-public-net` stays in Audit, because the main vault needs public network access with a firewall (DEC-017). |
| Evidence | `docs/results/mc-05/` |
| Lesson | Sentinel sees the purge only after the data is gone. Prevention must come first: purge protection and the `Deny` policy. The activity log does not hold the Key Vault request body, so a rule cannot read vault settings from it. |

Notes:

- MC-05b reads `Properties_d.requestbody`. For `MICROSOFT.KEYVAULT/VAULTS/WRITE`, Azure does not write this field. The rule can never fire. A rule could alert on each new vault, or Policy can be the control for vault settings.
- `kv-weak` used access policies, not RBAC, so the test key could be made at once.

## MC-06 — Activity log export deleted

| Field | Value |
|---|---|
| ATT&CK | T1562.008 Impair Defenses: Disable or Modify Cloud Logs |
| Planted | CLI delete of `activity-to-central` on `sub-management` at 2026-12-03 05:31:38, by a member of `grp-platform-admins`. No plant commit. The change is outside Terraform. |
| Why it is dangerous | After the delete, the subscription sends no activity log to Sentinel or to the archive. An attacker can act with no record in the central logs. |
| L1 Checkov | Not applicable. The code did not change. `terraform plan` showed the drift. |
| L2 Azure Policy | No baseline policy checks the subscription diagnostic setting. |
| L3 Prowler | `monitor_diagnostic_settings_exists` failed at once. |
| L3 Defender for Cloud | Not recorded. The gap was 19 min only. |
| L4 Sentinel | The delete event was the last event that the export sent. It reached the workspace at 05:39:13. Incident MC-06 at 05:47:34, 16 min after. The heartbeat MC-06b did not fire, because it waits for 6 h of silence. |
| Change in CLI | The plant itself was a CLI change. |
| Fix | `terraform apply` on the platform stack made the setting again at 05:50:17. The log gap was 19 min. Tag `mc-06-fixed`. |
| Guardrail | A test user in `grp-workload-devs` only tried the same delete at 05:57:05. It failed with `AuthorizationFailed`. This proves the IAM decision from Step 7.3. The test user was deleted. |
| Evidence | `docs/results/mc-06/evidence.txt` |
| Lesson | Azure sends the delete event before the export stops, so Sentinel sees the attack. Events after the delete are lost until the fix. Only `terraform plan` and Prowler find the missing setting itself. A scheduled `terraform plan` in CI would find this drift. |

Notes:

- The tag `mc-06-planted` marks the `main` commit at the time of the plant, because the plant was not a code change.
