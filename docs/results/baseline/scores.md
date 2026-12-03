# Baseline Scores (Step 11)

- **Date:** 2026-12-02
- **Branch:** `main` with no planted misconfigurations
- **Scope:** `sub-logging` and `sub-management` (DEC-001). The workload stack was running.

## Summary

| Layer | Tool | Result |
|---|---|---|
| 1 | Checkov | 105 passed, 0 failed, 15 skipped with a reason |
| 1 | gitleaks | 13 commits, no leaks |
| 2 | Azure Policy (7 baseline assignments on `mg-asf`) | 1 non-compliant resource: the Key Vault in `kv-no-public-net` (expected, DEC-017) |
| 3 | Prowler | 82 passed, 108 failed (59 high, 44 medium, 5 low), 1 manual |
| 4 | Sentinel | Not active at baseline. Sentinel was not on for the workspace (DEC-019). Terraform turned it on and deployed the rules after the baseline. |
| 3 | Defender for Cloud secure score | `sub-management`: 8.2 of 23 (36%). `sub-logging`: no score. Recorded on 2026-12-03. |

## Defender for Cloud secure score

| Subscription | Score | Date |
|---|---|---|
| `sub-logging` | No score. Defender made 0 assessments. | 2026-12-03 |
| `sub-management` | 8.2 of 23 (36%) | 2026-12-03 |

Defender uses the free tier (Foundational CSPM). The `sub-logging` subscription has no score. Defender made no assessments there after more than 24 hours.

Controls in `sub-management`:

| Control | Score | Unhealthy resources |
|---|---|---|
| Encrypt data in transit | 4 of 4 | 0 |
| Enable auditing and logging | 1 of 1 | 0 |
| Manage access and permissions | 3.2 of 4 | 1 |
| Restrict unauthorized network access | 0 of 4 | 2 |
| Enable encryption at rest | 0 of 4 | 1 |
| Apply system updates | 0 of 6 | 1 |

Unhealthy recommendations:

| Recommendation | Resource | Note |
|---|---|---|
| Storage accounts should restrict network access using virtual network rules | `sttfstate4dk8lc`, `stnotes0vbg51` | `stnotes0vbg51` has no public network access. Check if this is a false finding. |
| Storage account should use a private link connection | `sttfstate4dk8lc` | State account. Terraform reads it from the machine over the internet (DEC-002). |
| Linux virtual machines should enable Azure Disk Encryption or EncryptionAtHost | `vm-notes` | The VM has encryption at host (DEC-018). The check needs the Guest Configuration extension. Possible false finding. |
| Machines should be configured to periodically check for missing system updates | `vm-notes` | Free fix: set `patch_assessment_mode = "AutomaticByPlatform"`. |
| Guest Configuration extension should be installed on machines | `vm-notes` | Free extension. |
| Guest Attestation extension should be installed on supported Linux virtual machines | `vm-notes` | Free extension for Trusted Launch. |
| Azure Backup should be enabled for virtual machines | `vm-notes` | Paid. Not in scope. |
| Virtual networks should be protected by Azure Firewall | `vnet-workload` | Paid. Not in scope. |
| Subscriptions should have a contact email address for security issues | subscription | Free fix. |
| Email notification for high severity alerts should be enabled (2 items) | subscription | Free fix. |
| Microsoft Defender plans should be enabled (5 items: CSPM, Servers, Storage, Key Vault, Resource Manager) | subscription | Paid. Not in scope. |

## Checkov skips

Each skip has a reason in the code. No skip only raises the score.

| Check | Resource | Reason |
|---|---|---|
| `CKV_AZURE_112` | `module.key_vault.azurerm_key_vault_key.cmk` | Software key. An HSM key needs the Premium tier. See DEC-017. |
| `CKV_AZURE_189` | `module.key_vault.azurerm_key_vault.this` | Public network access stays on with default deny. Terraform on the laptop needs the data plane. See DEC-017. |
| `CKV_AZURE_33` | `azurerm_storage_account.tfstate` | The account has no queues. |
| `CKV_AZURE_33` | `module.central_logging.azurerm_storage_account.archive` | The account has no queues. |
| `CKV_AZURE_33` | `module.secure_storage.azurerm_storage_account.this` | The account has no queues. |
| `CKV_AZURE_50` | `module.vm.azurerm_linux_virtual_machine.this` | Run Command uses the VM extension handler. The tests in Step 10 and 12 need it. See DEC-018. |
| `CKV_AZURE_59` | `azurerm_storage_account.tfstate` | Public network access stays on. Terraform runs from a laptop with no VPN. Entra ID auth only. See DEC-002. |
| `CKV_AZURE_59` | `module.central_logging.azurerm_storage_account.archive` | Public network access stays on. Terraform runs from a laptop with no VPN. Entra ID auth only. See DEC-002. |
| `CKV2_AZURE_1` | `azurerm_storage_account.tfstate` | Microsoft-managed keys. A CMK needs a Key Vault before the state exists. See DEC-002. |
| `CKV2_AZURE_1` | `module.central_logging.azurerm_storage_account.archive` | Microsoft-managed keys. The archive must not depend on the workload Key Vault. See DEC-002. |
| `CKV2_AZURE_21` | `azurerm_storage_container.tfstate` | Step 5 adds blob read logs to the central workspace. See DEC-002. |
| `CKV2_AZURE_21` | `module.central_logging.azurerm_storage_container.archive` | The blob-to-central diagnostic setting sends blob read logs. Checkov does not detect it. |
| `CKV2_AZURE_21` | `module.secure_storage.azurerm_storage_container.this` | The blob-to-central diagnostic setting sends blob read logs. Checkov does not detect it. |
| `CKV2_AZURE_33` | `azurerm_storage_account.tfstate` | No private endpoint. It needs a VPN or Bastion, and the guide forbids paid network services. See DEC-002. |
| `CKV2_AZURE_33` | `module.central_logging.azurerm_storage_account.archive` | No private endpoint. It needs a VPN or Bastion, and the guide forbids paid network services. See DEC-002. |

## Prowler triage

Each failed check is in one of these groups. The group decides the action.

### A. Paid services that the guide forbids (accept)

These checks need a paid plan or a paid service. Section 2 of the guide forbids them. Production turns them on.

- 15 Defender plan checks (`defender_ensure_defender_for_*`, `defender_container_images_scan_enabled`), and `vm_jit_access_enabled`, which needs Defender for Servers Plan 2
- `network_bastion_host_exists`, `network_vnet_ddos_protection_enabled`
- `vm_backup_enabled`
- `entra_conditional_access_policy_require_mfa_for_admin_portals`, `entra_conditional_access_policy_require_mfa_for_management_api`. Conditional Access needs Entra ID P1.

### B. Accepted lab design (already in the decision log)

- `storage_account_public_network_access_disabled`, `storage_default_network_access_rule_is_denied`, `storage_ensure_private_endpoints_in_storage_accounts`, `storage_ensure_encryption_with_customer_managed_keys`, `monitor_storage_account_with_activity_logs_cmk_encrypted` on the state and archive accounts (DEC-002, DEC-003)
- `keyvault_access_only_through_private_endpoints` (DEC-017)
- `vm_ensure_attached_disks_encrypted_with_cmk`: the VM uses encryption at host with platform keys (DEC-018)

### C. Not applicable

- `storage_key_rotation_90_days`: shared keys are off on all accounts, so no key is in use.
- `storage_smb_channel_encryption_with_secure_algorithm`: no account has a file share.
- `defender_auto_provisioning_log_analytics_agent_vms_on`: Microsoft retired the Log Analytics agent.
- `vm_ensure_using_approved_images`, `vm_desired_sku_size`: these need a policy list of approved images and sizes. The lab has one VM.

### D. Free or cheap fixes (applied on 2026-12-03, see `docs/results/after-group-d/scores.md`)

| Check | Count | Fix |
|---|---|---|
| `storage_default_to_entra_authorization_enabled` | 3 | Set `default_to_oauth_authentication = true` on all 3 accounts |
| `storage_blob_versioning_is_enabled` | 2 | Turn on versioning on the app account. The archive keeps its immutability policy instead (DEC-003). |
| `network_watcher_enabled` | 2 | Add Network Watcher in `eastasia` for each subscription |
| `monitor_alert_*` | 22 | Add free activity log alerts for policy, NSG, public IP, and security solution changes |
| `monitor_alert_service_health_exists` | 2 | Add a free Service Health alert |
| Entra tenant settings (6 checks) | 6 | Block app registration, user consent, group and tenant creation by users, and guest invites by non-admins |

### E. MFA findings

`entra_privileged_user_has_mfa` and `entra_user_with_vm_access_has_mfa` report two accounts.

| Account | Prowler | Real state (checked 2026-12-02) |
|---|---|---|
| Admin account | No MFA | False finding. **Security info** shows Microsoft Authenticator (push) and two synced passkeys. Prowler reads the Entra registration report, which can be up to a day old. |
| Personal owner account (guest) | No MFA | False finding. Two-step verification is on in the Microsoft account settings. Microsoft, not the tenant, keeps the MFA settings for this account, so the tenant and Prowler cannot see them. |

Security defaults are enabled in the tenant (checked 2026-12-02). They make each user register MFA, and they ask admins for MFA at each sign-in. This free setting covers part of the intent of the two Conditional Access checks in group A.

### F. Optional, with a small cost

- `network_flow_log_captured_sent`, `network_flow_log_more_than_90_days`: VNet flow logs cost about USD 0.50 for each GB.

## Azure Policy

| Assignment | Result |
|---|---|
| `allowed-locations` | Compliant |
| `st-no-public` | Compliant |
| `st-no-shared-key` | Compliant |
| `st-secure-transfer` | Compliant |
| `nic-no-public-ip` | Compliant |
| `kv-purge-protect` | Compliant |
| `kv-no-public-net` | 1 non-compliant: `kv-notes-<suffix>` (DEC-017) |

The two `ASC Default` assignments are the Defender for Cloud policy sets. They are not part of the baseline.

## Files

- `checkov/`: Checkov CLI and JSON output
- `prowler/`: Prowler CSV and HTML output. The per-framework compliance files are not kept, because they repeat the same findings.
- `gitleaks.json`: gitleaks output

`scripts/sanitize_results.py` removed the subscription IDs, the tenant ID, user names, object IDs, and the public IP from each file.
