# Decision Log

## DEC-001 — The workload uses a resource group in sub-management, not its own subscription

- **Date:** 2026-12-01
- **Decision:** `rg-notes-workload` is in `sub-management`. The project has two subscriptions: `sub-logging` and `sub-management`.
- **Need:** The guide uses a third subscription, `sub-workload`. Azure did not make it.
- **Cause:**
  - The CLI request returned `TooManyRequests` for 45 minutes. Azure limits how fast a new billing account can add subscriptions.
  - The portal form asks for a tax ID that a personal account does not have.
- **Rejected options:**
  - Wait for the limit to clear: the time is unknown, and the portal form still asks for a tax ID.
  - Put the workload in `sub-logging`: a workload owner then shares a subscription with the logs that record that owner's actions.
- **Production design:** A separate `sub-workload` under `mg-workloads`. A subscription is a hard boundary for billing, quotas, and access.
- **Risk accepted:**
  - The workload and the Terraform state share one subscription. A `CanNotDelete` lock on `rg-tfstate` protects the state.
  - `mg-workloads` has no subscription. The policy baseline is on `mg-asf`, so it still applies to the workload.
  - `grp-workload-devs` keeps `Contributor` on `rg-notes-workload` only. Members still cannot change subscription diagnostic settings.
  - Misconfiguration 6 deletes the `activity-to-central` setting on `sub-management`, not on `sub-workload`.
  - One budget covers state and workload costs. It is USD 25 a month (USD 5 for state plus USD 20 for the workload).
- **Check:** `az group show -n rg-notes-workload --subscription sub-management --query id -o tsv`

## DEC-002 — The state storage account skips five Checkov checks

- **Date:** 2026-12-01
- **Resource:** `sttfstate<suffix>` in `rg-tfstate`, `sub-management`
- **Decision:** Fix one Checkov check. Skip five checks with a reason in the code.
- **Fixed:**
  - `CKV_AZURE_206`: The account uses GZRS, not LRS. The guide uses LRS. GZRS keeps the state if one zone or the region fails. The extra cost is cents a month.
- **Skipped:**
  - `CKV_AZURE_59`, public network access: Terraform runs from a laptop with no VPN. Shared keys are off, so each request needs an Entra ID token and a data role.
  - `CKV2_AZURE_33`, private endpoint: A private endpoint needs a VPN or Bastion to reach it. The guide forbids paid network services.
  - `CKV2_AZURE_1`, customer-managed key: A CMK needs a Key Vault before the state exists. Microsoft-managed keys encrypt the data at rest.
  - `CKV_AZURE_33`, queue logging: The account has no queues.
  - `CKV2_AZURE_21`, blob read logging: Step 5 sends the storage logs to the central workspace.
- **Production design:** A private endpoint, public network access off, and a self-hosted CI runner in the virtual network.
- **Risk accepted:** The storage endpoint is on the internet. A stolen Entra ID token for an account with the data role can read the state.
- **Check:** `checkov -d stacks/00-bootstrap --compact`

## DEC-003 — The activity log archive uses the container insights-activity-logs

- **Date:** 2026-12-01
- **Resource:** `stlogarch<suffix>` in `rg-logging`, `sub-logging`
- **Decision:** Put the immutability policy on `insights-activity-logs`, not on `activity-archive`.
- **Need:** Azure Monitor writes the activity log to a container with a fixed name, `insights-activity-logs`. It cannot use another container. The guide puts the policy on `activity-archive`, so the policy protects no log data.
- **Other changes:**
  - The archive account uses GZRS, as the state account does (DEC-002).
  - The archive account has no blob versioning. The immutability policy protects the blobs.
  - The archive account and the state account send blob logs to `log-asf-sentinel`. This closes the `CKV2_AZURE_21` item in DEC-002.
  - Terraform makes the archive account in `rg-logging`. Terraform does not manage `rg-logging` or the workspace.
- **Risk accepted:** The policy is unlocked and keeps each blob for 1 day only. A user with Owner on `sub-logging` can remove the policy. Production locks a longer policy.
- **Check:** `az storage container immutability-policy show --account-name stlogarch<suffix> -c insights-activity-logs`

## DEC-004 — The platform admin gets Storage Blob Data Reader on the archive container

- **Date:** 2026-12-01
- **Principal:** The account that runs Terraform for `10-platform` (the platform admin)
- **Permission:** Storage Blob Data Reader
- **Scope:** The container `insights-activity-logs` in `stlogarch<suffix>`
- **Need:** The admin checks that the activity log reaches the archive. Owner on `sub-logging` cannot read blob data, because shared keys are off.
- **Rejected options:**
  - Turn on shared keys: a key gives full access and does not expire.
  - Role at account scope: the admin does not need the other containers.
  - Storage Blob Data Contributor: the admin must not change the archived logs.
- **Risk accepted:** The admin can read all archived activity logs. Step 7 moves this role to `grp-platform-admins` or `grp-security-readers`.
- **Check:** `az storage blob list --account-name stlogarch<suffix> -c insights-activity-logs --auth-mode login -o table`

## DEC-005 — The policy baseline uses DoNotEnforce for the NIC policy and allows per-policy effects

- **Date:** 2026-12-01
- **Scope:** Seven built-in policy assignments on `mg-asf`
- **Decision:**
  - `nic-no-public-ip` has no effect parameter. It always denies. In `Audit` mode, the assignment uses `DoNotEnforce`. Azure then reports violations but blocks nothing. In `Deny` mode, the assignment enforces the policy.
  - `effect_overrides` sets the effect of one policy. Step 12 switches each policy to `Deny` as part of each fix. The other policies stay in `Audit`.
  - `allowed-locations` allows only `eastasia`. The policy ignores resources with the location `global`.
- **Need:** Step 12 plants each misconfiguration while the policy only reports it. A policy that always denies would block the plant.
- **Rejected options:**
  - Leave out the NIC policy: then Layer 2 has no check for misconfiguration 4.
  - Write a custom NIC policy with an effect parameter: a built-in policy gets updates from Microsoft.
- **Risk accepted:** In `Audit` mode, no policy blocks a bad resource. Each policy moves to `Deny` in Step 12.
- **Check:** `az policy assignment list --scope /providers/Microsoft.Management/managementGroups/mg-asf -o table`
