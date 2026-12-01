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
