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
