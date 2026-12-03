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
