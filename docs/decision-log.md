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
- **Principal:** `grp-platform-admins`. Before Step 7, the role went to the admin user directly.
- **Permission:** Storage Blob Data Reader
- **Scope:** The container `insights-activity-logs` in `stlogarch<suffix>`
- **Need:** The admin checks that the activity log reaches the archive. Owner on `sub-logging` cannot read blob data, because shared keys are off.
- **Rejected options:**
  - Turn on shared keys: a key gives full access and does not expire.
  - Role at account scope: the admin does not need the other containers.
  - Storage Blob Data Contributor: the admin must not change the archived logs.
- **Risk accepted:** Each member of `grp-platform-admins` can read all archived activity logs.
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

## DEC-006 — grp-platform-admins gets Owner on mg-asf

- **Date:** 2026-12-01
- **Principal:** `grp-platform-admins` (Entra group). The admin account is the only member.
- **Permission:** Owner
- **Scope:** `/providers/Microsoft.Management/managementGroups/mg-asf`
- **Need:** The group runs Terraform for the platform. It makes management groups, policy assignments, role assignments, and diagnostic settings.
- **Rejected options:**
  - Owner on each subscription: a new subscription would need a new assignment.
  - Contributor plus User Access Administrator: the effect is the same as Owner, with two assignments to manage.
- **Risk accepted:** A stolen admin session controls all subscriptions. MFA and the standing-access choice in DEC-013 apply.
- **Check:** `az role assignment list --scope /providers/Microsoft.Management/managementGroups/mg-asf -o table`

## DEC-007 — grp-security-readers gets Security Reader and Reader on mg-asf

- **Date:** 2026-12-01
- **Principal:** `grp-security-readers` (Entra group). It has no members.
- **Permission:** Security Reader, Reader
- **Scope:** `mg-asf`
- **Need:** The group reads Defender for Cloud and Azure Policy findings, and the resource settings behind them.
- **Rejected options:**
  - Security Admin: the group must not change security policies or dismiss alerts.
  - Security Reader only: the group cannot see resource settings to confirm a finding.
- **Risk accepted:** The group can read all resource settings on `mg-asf`, but no data, secrets, or keys.
- **Check:** `az role assignment list --scope /providers/Microsoft.Management/managementGroups/mg-asf -o table`

## DEC-008 — grp-workload-devs gets Contributor on rg-notes-workload

- **Date:** 2026-12-01
- **Principal:** `grp-workload-devs` (Entra group). It has no members.
- **Permission:** Contributor
- **Scope:** `rg-notes-workload` in `sub-management` (DEC-001)
- **Need:** The group deploys and changes the `notes-api` resources.
- **Rejected options:**
  - Contributor on the subscription: the group could delete the subscription diagnostic setting and the state storage.
  - Owner on the resource group: the group could assign roles to itself.
- **Risk accepted:** The group can delete any resource in the resource group. It cannot read Key Vault secrets or blob data, because those need data-plane roles. It cannot change policy, logging, or RBAC.
- **Check:** `az role assignment list -g rg-notes-workload -o table`

## DEC-009 — grp-soc-analysts gets Microsoft Sentinel Responder on log-asf-sentinel

- **Date:** 2026-12-01
- **Principal:** `grp-soc-analysts` (Entra group). It has no members.
- **Permission:** Microsoft Sentinel Responder
- **Scope:** The workspace `log-asf-sentinel` in `sub-logging`
- **Need:** The group reads, assigns, and closes incidents.
- **Rejected options:**
  - Microsoft Sentinel Contributor: the group could change or delete analytics rules.
  - Microsoft Sentinel Reader: the group could not handle incidents.
- **Risk accepted:** The group can close an incident without action.
- **Check:** `az role assignment list --scope <workspace-id> -o table`

## DEC-010 — id-notes-api gets Storage Blob Data Contributor on one container (Step 9)

- **Date:** 2026-12-01 (designed). Step 9 assigns the role.
- **Principal:** `id-notes-api` (user-assigned managed identity)
- **Permission:** Storage Blob Data Contributor
- **Scope:** The container `notes` in `stnotes<suffix>`
- **Need:** The app creates, reads, and deletes note blobs.
- **Rejected options:**
  - Storage account key in app config: a key gives full access and does not expire.
  - Role at storage account scope: the app does not need the other containers.
  - Storage Blob Data Owner: the app does not need to change ACLs.
- **Risk accepted:** The app can delete any note in the container.
- **Check:** `az role assignment list --assignee <principal-id> --all -o table`

## DEC-011 — id-notes-api gets Key Vault Secrets User on one secret (Step 9)

- **Date:** 2026-12-01 (designed). Step 9 assigns the role.
- **Principal:** `id-notes-api` (user-assigned managed identity)
- **Permission:** Key Vault Secrets User
- **Scope:** The secret `notes-api-config` in `kv-notes-<suffix>`
- **Need:** The app reads one config secret at startup.
- **Rejected options:**
  - Role at Key Vault scope: the app could read every secret in the vault.
  - Key Vault access policy: the vault uses RBAC, so the role log and the policy baseline cover it.
- **Risk accepted:** The app can read the secret value. It cannot change it.
- **Check:** `az role assignment list --assignee <principal-id> --all -o table`

## DEC-012 — id-notes-cmk gets Key Vault Crypto Service Encryption User on one key (Step 9)

- **Date:** 2026-12-01 (designed). Step 9 assigns the role.
- **Principal:** `id-notes-cmk` (user-assigned managed identity)
- **Permission:** Key Vault Crypto Service Encryption User
- **Scope:** The key `cmk-notes` in `kv-notes-<suffix>`
- **Need:** The storage account wraps and unwraps its encryption key with `cmk-notes`.
- **Rejected options:**
  - Use `id-notes-api` for the CMK: one identity per job keeps each role small (rule 2).
  - Key Vault Crypto User: it also allows encrypt, decrypt, sign, and verify.
- **Risk accepted:** If someone removes this role, the storage account cannot read its data.
- **Check:** `az role assignment list --assignee <principal-id> --all -o table`

## DEC-013 — The lab uses standing admin access, not PIM

- **Date:** 2026-12-01
- **Decision:** `grp-platform-admins` has active Owner on `mg-asf`. The lab does not use Privileged Identity Management.
- **Need:** PIM needs Entra ID P2. The P2 trial ends after 30 days, and the project takes about 8 weeks.
- **Rejected options:**
  - Start a P2 trial: PIM would stop in the middle of the project.
  - Buy P2: the cost is too high for a lab with one admin.
- **Production design:** Make `grp-platform-admins` eligible for Owner. Each session activates the role with a reason, approval, and a time limit.
- **Risk accepted:** A stolen admin session has Owner at once. MFA protects the admin account.
- **Check:** `az role assignment list --scope /providers/Microsoft.Management/managementGroups/mg-asf -o table` shows an active assignment.

## DEC-014 — The platform stack keeps rg-notes-workload

- **Date:** 2026-12-01
- **Decision:** `10-platform` makes `rg-notes-workload`. `20-workload` reads it with a data source.
- **Need:** The daily `terraform destroy` of `20-workload` must not delete the `grp-workload-devs` role on the resource group.
- **Rejected options:**
  - Make the resource group in `20-workload`: each destroy deletes the role, and each apply needs a platform admin to add it again.
- **Risk accepted:** An empty resource group stays after each session. It costs nothing.
- **Check:** `terraform -chdir=stacks/20-workload destroy` leaves `rg-notes-workload` and its role assignment.

## DEC-015 — Outbound traffic uses NSG rules, not an FQDN allowlist

- **Date:** 2026-12-02
- **Scope:** `nsg-snet-app` on `snet-app` in `vnet-workload`
- **Decision:** The NSG allows outbound HTTPS to the virtual network and to the `AzureMonitor` service tag only. If `enable_nat_gateway` is true, it also allows HTTPS to `Internet`.
- **Need:** Limit data theft and command-and-control traffic from `vm-notes`.
- **Gap:** An NSG filters by IP address and service tag. It cannot filter by domain name. With the NAT gateway on, the VM can reach any HTTPS site.
- **Rejected options:**
  - Azure Firewall with an FQDN allowlist: it costs about USD 0.40 an hour or more. The guide forbids it.
- **Production design:** Azure Firewall with an FQDN allowlist, and a route table that sends all outbound traffic to the firewall.
- **Risk accepted:** While the NAT gateway is on, the VM has open HTTPS access to the internet. Turn on the NAT gateway only to install packages, then turn it off.
- **Check:** `az network nsg rule list -g rg-notes-workload --nsg-name nsg-snet-app -o table`

## DEC-016 — snet-pe has its own NSG, and the NAT gateway is off by default

- **Date:** 2026-12-02
- **Scope:** `snet-pe` and `snet-app` in `vnet-workload`
- **Decision:**
  - `nsg-snet-pe` allows inbound HTTPS from `snet-app` only. `private_endpoint_network_policies` is `Enabled`, so the NSG applies to the private endpoints.
  - `enable_nat_gateway` is `false` by default. Step 10 turns it on to install packages, then turns it off.
- **Need:**
  - The guide puts an NSG on `snet-app` only. Checkov requires an NSG on each subnet. The NSG also stops other subnets from reaching the endpoints.
  - The NAT gateway costs money each hour and opens HTTPS to the internet (DEC-015).
- **Rejected options:**
  - Leave `snet-pe` with no NSG: any address in the virtual network could reach the endpoints.
  - Keep the NAT gateway on all the time: it adds cost and risk with no need after the install.
- **Risk accepted:** Without the NAT gateway, the VM cannot install updates. Destroy the workload stack after each session, so each VM lives only a few hours.
- **Check:** `az network vnet subnet show -g rg-notes-workload --vnet-name vnet-workload -n snet-app --query defaultOutboundAccess` returns `false`.

## DEC-017 — Key Vault and app storage settings for the lab

- **Date:** 2026-12-02
- **Scope:** `kv-notes-<suffix>` and `stnotes<suffix>` in `rg-notes-workload`
- **Decisions:**
  - The Key Vault keeps public network access on, with `default_action = "Deny"`. Only the IP of the Terraform machine can reach it. Terraform on the laptop must reach the data plane to make the key and the secret. `terraform.tfvars` holds the IP, and git ignores it.
  - `grp-platform-admins` gets Key Vault Crypto Officer and Key Vault Secrets Officer on the vault. These roles manage keys and secrets. Key Vault Administrator also changes access, so we reject it.
  - `cmk-notes` is a software key. An HSM key needs the Premium tier.
  - The key and the secret expire after 90 days. The key rotates 30 days before it expires.
  - The storage account has no public network access. Terraform reads it through the management plane only (`data_plane_available = false`).
  - The storage account uses GZRS, not LRS, for the same reason as DEC-002.
- **Rejected options:**
  - Key Vault public network access off: Terraform on the laptop could not manage the key or the secret. It would need a VPN or a runner in the virtual network.
- **Production design:** Public network access off. A CI runner in the virtual network manages keys and secrets through the private endpoint.
- **Risk accepted:**
  - The policy `kv-no-public-net` reports the Key Vault as non-compliant in the baseline.
  - If your public IP changes, update `my_public_ip` before the next plan.
  - Purge protection keeps each deleted vault for 7 days. Each workload apply makes a new suffix, so names do not collide.
- **Check:** `az storage account show -n stnotes<suffix> --query "{cmk:encryption.keySource, sharedKey:allowSharedKeyAccess, public:publicNetworkAccess}"`

## DEC-018 — vm-notes settings and the install method for notes-api

- **Date:** 2026-12-02
- **Scope:** `vm-notes` and the `20-workload` stack
- **Decisions:**
  - The VM size is `Standard_D2als_v6` (2 vCPUs, 4 GB). `eastasia` does not offer `Standard_B1s`. The B-series v2 families have a quota of 0 in `sub-management`, and the Dalv6 family has a quota of 10. This size costs about 8 times more than `Standard_B2ats_v2`, about USD 0.08 to 0.10 an hour.
  - The VM uses the NVMe disk controller, because v6 sizes support NVMe only.
  - The VM uses Trusted Launch (secure boot and vTPM) and encryption at host. Step 10 registered the `EncryptionAtHost` feature on `sub-management`.
  - The VM has no public IP. Password authentication is off. The SSH key is in `~/.ssh/asf_vm_ed25519` on the laptop. Tests use Run Command, not SSH.
  - Extension operations stay on. Run Command uses the VM extension handler. Checkov `CKV_AZURE_50` is skipped for this reason.
  - cloud-init installs no apt packages. The NSG allows outbound HTTPS only, and the Ubuntu mirror uses HTTP. cloud-init downloads `uv` from GitHub over HTTPS, checks its SHA-256 hash, and installs the Python packages with it.
  - The NAT gateway is on only while cloud-init installs the app. Apply with `-var enable_nat_gateway=true`, wait for the app, then apply again without it.
  - The app runs as the system user `notesapi` with systemd hardening. It listens on `127.0.0.1:8080` only.
  - The stack adds the container `restricted` and the secret `notes-api-other` for the negative tests. `id-notes-api` has no role on them.
- **Rejected options:**
  - Allow outbound HTTP port 80 for apt: it opens one more port to the internet.
  - Bake a custom image: it adds an image pipeline that the lab does not need.
  - Wait for a Basv2 quota request: the time is unknown. A later change to `Standard_B2ats_v2` needs only the `size` and `disk_controller_type` variables.
- **Risk accepted:**
  - The `uv` download uses the latest release. A hash check proves the file is complete, but not who made it.
  - The SSH private key has no passphrase. The VM has no public IP, so the key works only from inside the virtual network.
- **Check:** `az vm show -g rg-notes-workload -n vm-notes --query "{encAtHost:securityProfile.encryptionAtHost, secureBoot:securityProfile.uefiSettings.secureBootEnabled}"`

## DEC-019 — Terraform turns on Sentinel and deploys the detection rules

- **Date:** 2026-12-02
- **Scope:** `log-asf-sentinel` in `sub-logging`
- **Decisions:**
  - Terraform manages the Sentinel onboarding with `azurerm_sentinel_log_analytics_workspace_onboarding`. It still does not manage the workspace.
  - Each detection rule is a `.kql` file in `detections/sentinel/`. Terraform deploys the files as scheduled rules.
  - MC-03 (`listKeys`) has Low severity. MC-03b (use of a key or SAS) has High severity.
  - The heartbeat rule MC-06b uses a 24-hour window, not 6 hours.
- **Need:**
  - In section 0, the onboarding API returned success, but Sentinel was not on in `eastasia`. The Step 5 check used plain Log Analytics, so it did not find the gap. Terraform now records the onboarding and finds drift.
  - The `azurerm` provider and Prowler call `listKeys` on each run, even when shared keys are off. In the first 7 days, all 18 `listKeys` calls came from these tools. Shared keys off blocks the use of a key, not the read.
  - A lab subscription can have no changes for more than 6 hours.
- **Rejected options:**
  - Remove the `listKeys` rule: a real attacker also reads keys first.
  - Turn Sentinel on again with the API: the gap could come back without a record.
- **Risk accepted:** MC-03 makes Low alerts during normal Terraform runs. Sentinel bills the ingested data except `AzureActivity`. The 0.5 GB daily cap limits the cost.
- **Check:** `az rest --method get --url "<workspace-id>/providers/Microsoft.SecurityInsights/alertRules?api-version=2024-03-01" --query "value[].name"`

## DEC-020 — Free fixes after the baseline (group D)

- **Date:** 2026-12-03
- **Scope:** all 3 stacks and the Entra ID tenant
- **Decisions:**
  - The 3 storage accounts use Entra ID authorization by default (`default_to_oauth_authentication = true`).
  - The app account `stnotes*` keeps blob versions. The archive account does not. Its immutability policy protects the logs (DEC-003).
  - The platform stack adds 10 activity log alerts and 1 Service Health alert in each subscription. The alerts in `sub-management` go in the new resource group `rg-monitoring`. The alerts in `sub-logging` go in `rg-logging`.
  - The alerts have no action group. Sentinel reads the same events from `AzureActivity`.
  - `scripts/entra_tenant_settings.sh` sets the tenant authorization policy. Users cannot create apps, security groups, or tenants. Users cannot give consent to apps. Only admins and the Guest Inviter role can invite guests. Guests get the restricted guest role.
- **Need:**
  - An activity log alert must be in the subscription that it watches.
  - The `azuread` provider has no resource for the authorization policy.
- **Rejected options:**
  - Add Network Watcher in all regions: the `allowed-locations` policy blocks resources outside `eastasia`. `NetworkWatcher_eastasia` already exists in both subscriptions. Azure made it, and Terraform does not manage it.
  - Add an action group with an email address: the address is private data, and the lab has no on-call person.
- **Risk accepted:**
  - Prowler still fails `network_watcher_enabled`, because it checks all regions.
  - Prowler fails `monitor_alert_service_health_exists`. Azure stores the incident type in a nested `anyOf` condition, and Prowler reads only the top level. The alert works.
  - Tenant settings are outside Terraform. Drift shows only when you run the script.
- **Check:** `scripts/entra_tenant_settings.sh` and `az monitor activity-log alert list -g rg-monitoring --query "[].name"`
