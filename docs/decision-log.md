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
