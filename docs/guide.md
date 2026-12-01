# Project 1 — Secure Cloud Foundation in Terraform: Step-by-Step Guide (Azure)

> **Goal:** Build a multi-subscription Azure environment in Terraform. Design a least-privilege IAM model for a sample app. Plant six misconfigurations, detect each one with four layers of tools, and fix each one in code.
> **Covers:** Cloud misconfiguration hunt, least-privilege IAM design, and a secure cloud foundation in Terraform
> **Deliverable:** A public Terraform repo, an architecture diagram, an IAM model with a decision log, a misconfiguration record, and before and after scanner results.
> **Time:** About 80–110 hours over 8 weeks at 10–15 hours a week.
> **Matching certs:** Microsoft SC-500, then HashiCorp Terraform Associate.

This guide is self-contained. You can copy it into any folder or repo. Section 0 lists everything that must exist before you start.

---

## Contents

0. [Prerequisites and Inputs](#0-prerequisites-and-inputs)
1. [Lab Design](#1-lab-design)
2. [Safety and Cost Rules](#2-safety-and-cost-rules)
3. [Repo Layout](#3-repo-layout)
4. [Step 1 — Prepare the Tools and the Tenant](#step-1--prepare-the-tools-and-the-tenant)
5. [Step 2 — Make the Subscriptions and Budgets](#step-2--make-the-subscriptions-and-budgets)
6. [Step 3 — Bootstrap the Terraform State](#step-3--bootstrap-the-terraform-state)
7. [Step 4 — Build the Management Group Hierarchy](#step-4--build-the-management-group-hierarchy)
8. [Step 5 — Build Central Logging](#step-5--build-central-logging)
9. [Step 6 — Build the Policy Baseline](#step-6--build-the-policy-baseline)
10. [Step 7 — Design the IAM Model](#step-7--design-the-iam-model)
11. [Step 8 — Build the Workload Network](#step-8--build-the-workload-network)
12. [Step 9 — Build Key Vault and Encrypted Storage](#step-9--build-key-vault-and-encrypted-storage)
13. [Step 10 — Deploy the Sample App](#step-10--deploy-the-sample-app)
14. [Step 11 — Take the Clean Baseline Scans](#step-11--take-the-clean-baseline-scans)
15. [Step 12 — Plant, Detect, and Fix the Misconfigurations](#step-12--plant-detect-and-fix-the-misconfigurations)
16. [Step 13 — Take the Final Scans](#step-13--take-the-final-scans)
17. [Step 14 — Write Up and Publish](#step-14--write-up-and-publish)
18. [Week-by-Week Plan](#week-by-week-plan)
19. [Troubleshooting](#troubleshooting)
20. [Done Checklist](#done-checklist)

---

## 0. Prerequisites and Inputs

### 0.1 What you need before you start

| Item | Why | If you do not have it |
|---|---|---|
| An Azure account on a pay-as-you-go plan | A free trial cannot add subscriptions. | Make an account at <https://azure.microsoft.com/free>, then upgrade it to pay-as-you-go. |
| Global Administrator rights in the Entra ID tenant | You make Entra groups and management groups. | The person who makes a new account is Global Administrator by default. |
| Multifactor authentication on your account | Your account controls the security tooling and the logs. | Turn it on in **My Sign-Ins → Security info**. |
| A Log Analytics workspace with Microsoft Sentinel turned on | It is the SIEM for Layer 4 detection. | Do 0.3. |
| A GitHub account | The deliverable is a public repo. | Make one at <https://github.com>. |
| Basic Terraform and KQL knowledge | Each step uses both. | Do the HashiCorp "Get Started — Azure" tutorial and the Microsoft Learn KQL module first. |

### 0.2 Inputs

This guide uses the values below in all code and commands. If your values are different, replace them everywhere in this guide.

| Input | Value in this guide | Where to find your value |
|---|---|---|
| Region | `eastasia` | `az monitor log-analytics workspace show -g <rg> -n <name> --query location -o tsv` |
| Sentinel workspace name | `log-asf-sentinel` | **Log Analytics workspaces** in the Azure portal |
| Sentinel workspace resource group | `rg-logging` | The same page |
| Subscription that holds the workspace | becomes `sub-logging` | `az account show --query name` |

Use the same region as the workspace for all resources in this project.

### 0.3 If you do not have a Sentinel workspace

> **CAUTION:** Sentinel charges for each GB of data. The steps below set a daily cap. `AzureActivity` data is free in Sentinel, so this project adds almost no cost.

1. Sign in with `az login`.
2. Make the resource group and the workspace:

   ```bash
   az group create --name rg-logging --location eastasia
   az monitor log-analytics workspace create \
     --resource-group rg-logging \
     --workspace-name log-asf-sentinel \
     --location eastasia \
     --retention-time 30
   ```

3. Set a daily cap. Open **Log Analytics workspaces → log-asf-sentinel → Usage and estimated costs → Daily cap**. Set it to 0.5 GB.
4. Turn on Sentinel. Open **Microsoft Sentinel → Create**. Select `log-asf-sentinel`. Click **Add**.
5. If the portal asks you to connect to the Defender portal, connect `log-asf-sentinel` as the primary workspace.

**Check:** `az monitor log-analytics workspace show -g rg-logging -n log-asf-sentinel --query provisioningState` returns `"Succeeded"`.

---

## 1. Lab Design

### 1.1 What you build

You build a small "landing zone." A landing zone is the secure base that a company puts in place before teams deploy apps. It has four parts:

1. **Structure:** management groups and separate subscriptions.
2. **Guardrails:** Azure Policy rules that block unsafe resources.
3. **Identity:** Entra ID groups, Azure RBAC roles, and managed identities.
4. **Visibility:** central logs that the workload owner cannot turn off.

Then you put one small sample app on top. The app is called `notes-api`. It stores notes in Blob Storage and reads one secret from Key Vault. The app is small on purpose. The project is about the foundation, not the app.

### 1.2 Subscriptions

| Subscription | Holds | Lifetime |
|---|---|---|
| `sub-management` | Terraform state storage | Keep |
| `sub-logging` | The existing Sentinel workspace `log-asf-sentinel` (Section 0), the log archive storage | Keep |
| `sub-workload` | The network, Key Vault, storage, VM, and identities for `notes-api` | Destroy after each session |

Use the subscription that already holds the Sentinel workspace as `sub-logging`. Do not move the workspace. Azure does not support a move of a workspace that has Sentinel turned on.

### 1.3 Architecture

```mermaid
flowchart TB
  subgraph Tenant["Entra ID tenant"]
    GROUPS["Entra groups<br/>platform-admins, security-readers,<br/>workload-devs, soc-analysts"]
    subgraph ROOT["Management group: mg-asf"]
      POL["Azure Policy baseline<br/>Audit → Deny"]
      subgraph PLAT["mg-platform"]
        subgraph MGMT["sub-management"]
          TFSTATE["Terraform state<br/>storage (versioned)"]
        end
        subgraph LOG["sub-logging"]
          LAW["log-asf-sentinel<br/>Microsoft Sentinel"]
          ARCH["Log archive storage<br/>immutable container"]
        end
      end
      subgraph WL["mg-workloads"]
        subgraph WORK["sub-workload"]
          VNET["vnet-workload<br/>no public IPs"]
          VM["vm-notes<br/>runs notes-api"]
          KV["Key Vault<br/>RBAC, purge protection"]
          ST["Storage account<br/>CMK, no shared keys"]
          PE["Private endpoints"]
          MI["Managed identities"]
        end
      end
    end
  end

  ROOT --> POL
  VM --> MI
  MI -- "Blob Data Contributor<br/>(one container)" --> ST
  MI -- "Secrets User<br/>(one secret)" --> KV
  KV -- "CMK" --> ST
  VNET --> PE --> ST
  PE --> KV
  WORK -- "Activity log +<br/>resource logs" --> LAW
  WORK -- "Activity log" --> ARCH
  MGMT -- "Activity log" --> LAW
```

### 1.4 Detection layers

Each misconfiguration meets four detection layers. Each layer catches a problem at a different time. The comparison of the layers is the core lesson of this project.

```mermaid
flowchart LR
  CODE["Terraform code<br/>on a branch"] --> L1["Layer 1: Checkov<br/>before deploy"]
  L1 --> APPLY["terraform apply"]
  APPLY --> L2["Layer 2: Azure Policy<br/>at deploy time"]
  APPLY --> L3["Layer 3: Prowler +<br/>Defender for Cloud<br/>after deploy"]
  APPLY --> L4["Layer 4: Sentinel<br/>activity log rules<br/>near real time"]
```

| Layer | Tool | When it catches the problem | Cost |
|---|---|---|---|
| 1 | Checkov | Before deploy, on the code | Free |
| 2 | Azure Policy | At deploy time. `Audit` reports it. `Deny` blocks it. | Free |
| 3 | Prowler, Defender for Cloud (Foundational CSPM) | After deploy. Prowler is immediate. Defender can take up to 24 hours. | Free |
| 4 | Sentinel analytics rules on `AzureActivity` | Minutes after a change in the portal or by CLI | `AzureActivity` ingestion is free in Sentinel |

Layer 1 does not see changes that a person makes in the portal. Layer 4 sees them. This is why you need more than one layer.

### 1.5 Naming

Use these names in all steps. Add a random suffix where Azure needs a globally unique name.

| Item | Name |
|---|---|
| Region | `eastasia` (the same region as `log-asf-sentinel`) |
| Root management group | `mg-asf` |
| Child management groups | `mg-platform`, `mg-workloads` |
| State resource group | `rg-tfstate` |
| Workload resource group | `rg-notes-workload` |
| Key Vault | `kv-notes-<suffix>` |
| App storage account | `stnotes<suffix>` |
| Archive storage account | `stlogarch<suffix>` |
| VM | `vm-notes` |
| App identity | `id-notes-api` |
| CMK identity | `id-notes-cmk` |

---

## 2. Safety and Cost Rules

> **WARNING:** Bots scan the internet and GitHub all the time. A public blob or an open SSH port gets found in minutes. A leaked key gets used in minutes. Obey these rules.

1. Put only a harmless canary file in the public blob container. Do not put real data in it.
2. Do not push a real secret to GitHub. Plant misconfiguration 3 in a local branch only. Use a key that you rotate at once.
3. Use SSH key authentication only on `vm-notes`. Turn off password authentication.
4. Keep each misconfiguration open for the shortest time that you need to collect evidence. One hour is enough.
5. Do not put the subscription IDs, tenant ID, or public IP addresses in the public repo. Use `terraform.tfvars` and add it to `.gitignore`.

> **CAUTION:** Azure charges real money. Obey these rules.

1. Before you make any resource, set a budget alert for each subscription (Step 2).
2. Destroy the workload stack at the end of each work session. Keep the platform stack. It costs almost nothing.
3. Do not use Azure Firewall, a VPN gateway, DDoS Protection, or Azure Bastion Basic or Standard. They cost money every hour.
4. Turn on only the free Foundational CSPM in Defender for Cloud. Do not turn on paid Defender plans.
5. Do not lock an immutability policy. A locked policy stops you from deleting the storage account until the retention period ends.
6. Read the current prices in the Azure pricing calculator before you start. The prices in this guide are estimates.

### 2.1 Cost estimate

| Item | When it runs | Estimated cost |
|---|---|---|
| Management groups, policy, RBAC, Entra groups | Always | Free |
| Terraform state storage | Always | Less than USD 0.10 a month |
| Archive storage | Always | Less than USD 0.50 a month |
| `AzureActivity` in Sentinel | Always | Free |
| Key Vault and storage resource logs | When the workload runs | A few cents a GB |
| `vm-notes` (small B-series) | During sessions only | About USD 0.01–0.02 an hour |
| 2 private endpoints | During sessions only | About USD 0.01 an hour each |
| NAT gateway (optional) | During sessions only | About USD 0.045 an hour |
| Key Vault keys and secrets (software) | During sessions only | Cents |

If you destroy the workload stack after each session, the total cost is about USD 5–15 for the full project.

---

## 3. Repo Layout

Make a new public repo called `azure-secure-foundation`. Use this layout:

```text
azure-secure-foundation/
├── stacks/
│   ├── 00-bootstrap/       # state storage, local state first
│   ├── 10-platform/        # management groups, policy, logging, budgets, Entra groups, RBAC
│   └── 20-workload/        # network, Key Vault, storage, identities, VM
├── modules/
│   ├── management-groups/
│   ├── policy-baseline/
│   ├── central-logging/
│   ├── budget/
│   ├── network/
│   ├── key-vault/
│   ├── secure-storage/
│   ├── workload-identity/
│   └── linux-vm/
├── app/
│   └── notes-api/          # small Python app
├── detections/
│   └── sentinel/           # KQL rules for Step 12
├── docs/
│   ├── architecture.md
│   ├── iam-model.md
│   ├── decision-log.md
│   ├── misconfig-record.md
│   └── results/            # scanner output, screenshots
├── .gitignore
├── .gitleaks.toml
└── README.md
```

**Why three stacks:** Each stack has its own state file. You can destroy `20-workload` every day and keep `10-platform`. A mistake in the workload stack cannot delete the management groups or the logs. Small state files also make `plan` faster and limit the damage of a bad `apply`.

Add these lines to `.gitignore`:

```text
.terraform/
*.tfstate
*.tfstate.*
*.tfvars
!example.tfvars
crash.log
.terraform.lock.hcl.bak
```

Commit `.terraform.lock.hcl`. It pins the provider versions.

---

## Step 1 — Prepare the Tools and the Tenant

**Why:** Each tool in this step has one job in the detection layers or in the build. If you install all of them now, you do not stop in the middle of a later step.

1. Install the tools on your host:

   | Tool | Use | Install |
   |---|---|---|
   | Terraform 1.9 or later | Build everything | <https://developer.hashicorp.com/terraform/install> |
   | Azure CLI | Sign in, run checks | <https://learn.microsoft.com/cli/azure/install-azure-cli> |
   | Checkov | Layer 1 scanner | `pipx install checkov` |
   | Prowler | Layer 3 scanner | `pipx install prowler` |
   | gitleaks | Secret scanner | `brew install gitleaks` |
   | TFLint | Terraform linter | `brew install tflint` |
   | pre-commit | Runs checks before each commit | `pipx install pre-commit` |

2. Sign in to the tenant that holds `log-asf-sentinel`:

   ```bash
   az login
   az account show --query "{tenant:tenantId, sub:name}" -o table
   ```

3. Make sure that your account is a Global Administrator in this tenant. You need this role to make Entra groups and management groups.
4. Make sure that multifactor authentication is on for your account.
5. Register the resource providers that this project uses:

   ```bash
   for ns in Microsoft.Management Microsoft.Authorization Microsoft.PolicyInsights \
             Microsoft.Network Microsoft.KeyVault Microsoft.Storage Microsoft.Compute \
             Microsoft.ManagedIdentity Microsoft.Security Microsoft.Consumption; do
     az provider register --namespace "$ns"
   done
   ```

6. Make the repo and turn on pre-commit with Terraform format, TFLint, Checkov, and gitleaks hooks.

**Check:** `terraform version`, `checkov --version`, `prowler --version`, and `gitleaks version` each print a version.

---

## Step 2 — Make the Subscriptions and Budgets

**Why:** A subscription is a hard boundary for billing, quotas, and access. Separate subscriptions stop a workload owner from changing the logs that record what that owner did. Budgets come first because cost mistakes happen fast.

1. Rename the subscription that holds the Sentinel workspace to `sub-logging`:
   1. Open **Subscriptions** in the Azure portal.
   2. Select the subscription that holds `rg-logging`.
   3. Click **Rename**. Type `sub-logging`.
2. Make two new subscriptions on the same billing account. Name them `sub-management` and `sub-workload`:
   1. Open **Subscriptions → Add**.
   2. Select your billing account and the pay-as-you-go offer.
   3. Type the name. Click **Review + create**.
3. Write down the three subscription IDs. Put them in `stacks/10-platform/terraform.tfvars`. Do not commit this file.
4. Set a budget for each subscription. Set the budget in the portal now. Step 4 brings the budgets into Terraform:
   - `sub-workload`: USD 20 a month, alerts at 50%, 80%, and 100%
   - `sub-logging`: USD 10 a month
   - `sub-management`: USD 5 a month

> **NOTE:** A budget sends an alert. It does not stop the spend. Azure also updates cost data only a few times a day. Your daily `terraform destroy` is the real cost control.

> **NOTE:** If your billing account does not let you add subscriptions, use one subscription with three resource groups. Write this limit in the decision log. Explain that production uses separate subscriptions, and explain why.

**Check:** `az account list --query "[].name" -o tsv` shows all three subscriptions.

---

## Step 3 — Bootstrap the Terraform State

**Why:** The state file holds every resource ID and some secret values. It needs the same protection as a password store. The bootstrap stack starts with local state, makes the storage, and then moves its own state into that storage.

1. In `stacks/00-bootstrap`, write the state storage account. Use these settings:

   ```hcl
   resource "azurerm_storage_account" "tfstate" {
     name                            = "sttfstate${random_string.suffix.result}"
     resource_group_name             = azurerm_resource_group.tfstate.name
     location                        = var.location
     account_tier                    = "Standard"
     account_replication_type        = "LRS"
     min_tls_version                 = "TLS1_2"
     https_traffic_only_enabled      = true
     allow_nested_items_to_be_public = false
     shared_access_key_enabled       = false   # Entra ID auth only

     blob_properties {
       versioning_enabled = true
       delete_retention_policy {
         days = 14
       }
       container_delete_retention_policy {
         days = 14
       }
     }
   }

   resource "azurerm_storage_container" "tfstate" {
     name                  = "tfstate"
     storage_account_id    = azurerm_storage_account.tfstate.id   # management plane, no keys
     container_access_type = "private"
   }

   resource "azurerm_role_assignment" "me_state" {
     scope                = azurerm_storage_account.tfstate.id
     role_definition_name = "Storage Blob Data Contributor"
     principal_id         = data.azurerm_client_config.current.object_id
   }
   ```

2. Set the provider to use Entra ID for storage. Without this setting, Terraform tries to use account keys, and the keys are off:

   ```hcl
   provider "azurerm" {
     features {}
     subscription_id     = var.management_subscription_id
     storage_use_azuread = true
   }
   ```

3. Run `terraform init` and `terraform apply`.
4. Add a backend block to the bootstrap stack:

   ```hcl
   terraform {
     backend "azurerm" {
       resource_group_name  = "rg-tfstate"
       storage_account_name = "sttfstate<suffix>"
       container_name       = "tfstate"
       key                  = "00-bootstrap.tfstate"
       use_azuread_auth     = true
     }
   }
   ```

5. Run `terraform init -migrate-state`. Type `yes`.
6. Delete the local `terraform.tfstate` file.
7. Add a `CanNotDelete` resource lock on `rg-tfstate`.
8. Use the same backend in the other two stacks. Change only `key` to `10-platform.tfstate` and `20-workload.tfstate`.

**Check:** `az storage blob list --account-name sttfstate<suffix> -c tfstate --auth-mode login -o table` shows `00-bootstrap.tfstate`.

---

## Step 4 — Build the Management Group Hierarchy

**Why:** A policy or a role that you assign to a management group applies to every subscription under it. One assignment at the top replaces many assignments in each subscription. It also stops a subscription owner from removing the rule, because the owner has no rights on the parent.

```mermaid
flowchart TB
  TRG["Tenant Root Group"] --> ROOT["mg-asf"]
  ROOT --> PLAT["mg-platform"]
  ROOT --> WL["mg-workloads"]
  PLAT --> SM["sub-management"]
  PLAT --> SL["sub-logging"]
  WL --> SW["sub-workload"]
```

1. In `modules/management-groups`, write the three management groups:

   ```hcl
   resource "azurerm_management_group" "root" {
     name         = "mg-asf"
     display_name = "Azure Secure Foundation"
   }

   resource "azurerm_management_group" "platform" {
     name                       = "mg-platform"
     display_name               = "Platform"
     parent_management_group_id = azurerm_management_group.root.id
     subscription_ids           = [var.management_subscription_id, var.logging_subscription_id]
   }

   resource "azurerm_management_group" "workloads" {
     name                       = "mg-workloads"
     display_name               = "Workloads"
     parent_management_group_id = azurerm_management_group.root.id
     subscription_ids           = [var.workload_subscription_id]
   }
   ```

2. Call the module from `stacks/10-platform`.
3. In `modules/budget`, write one `azurerm_consumption_budget_subscription` for each subscription. Use the amounts from Step 2. Import the budgets that you made in the portal, or delete them first.
4. Run `terraform apply`.

**Check:** The Azure portal shows **Management groups → mg-asf** with two children and three subscriptions.

---

## Step 5 — Build Central Logging

**Why:** An attacker who gets into a subscription often turns off logging first (ATT&CK T1562.008). If the logs go to a different subscription, and the workload owner has no rights there, the attacker cannot delete the evidence that already left.

1. Refer to the existing Sentinel workspace with a data source. Do not import it. If Terraform does not manage the workspace, `terraform destroy` cannot delete it:

   ```hcl
   data "azurerm_log_analytics_workspace" "sentinel" {
     provider            = azurerm.logging
     name                = "log-asf-sentinel"
     resource_group_name = "rg-logging"
   }
   ```

2. Make the archive storage account `stlogarch<suffix>` in `sub-logging`. Use the same hardened settings as the state storage account.
3. Make a container `activity-archive`. Add an unlocked immutability policy:

   ```hcl
   resource "azurerm_storage_container_immutability_policy" "archive" {
     storage_container_resource_manager_id = azurerm_storage_container.archive.id
     immutability_period_in_days           = 1
     protected_append_writes_enabled       = true
     locked                                = false   # lab only. Production locks it.
   }
   ```

4. Send the activity log of each subscription to the workspace and to the archive:

   ```hcl
   resource "azurerm_monitor_diagnostic_setting" "activity" {
     for_each                   = var.subscription_ids   # map of name => id
     name                       = "activity-to-central"
     target_resource_id         = "/subscriptions/${each.value}"
     log_analytics_workspace_id = data.azurerm_log_analytics_workspace.sentinel.id
     storage_account_id         = azurerm_storage_account.archive.id

     enabled_log { category = "Administrative" }
     enabled_log { category = "Security" }
     enabled_log { category = "Policy" }
     enabled_log { category = "Alert" }
   }
   ```

5. If the Sentinel **Azure Activity** data connector already made a diagnostic setting on `sub-logging`, import it or remove it. Run `az monitor diagnostic-settings subscription list --subscription <logging-id>` to check. Two settings send each event twice.
6. Turn on Defender for Cloud Foundational CSPM on all three subscriptions. It is on by default and free. Do not turn on a paid plan.
7. Run `terraform apply`.

> **NOTE:** The storage account for diagnostic logs must be in the same region as the source resource. Keep everything in `eastasia`.

**Check:** Wait 15 minutes. Then run this query in Sentinel. Each subscription returns rows:

```kql
AzureActivity
| where TimeGenerated > ago(1h)
| summarize events = count() by SubscriptionId
```

---

## Step 6 — Build the Policy Baseline

**Why:** Azure Policy is the guardrail layer. It acts at deploy time, so it catches changes from Terraform, the portal, and the CLI. You start in `Audit` mode. In Step 12, you plant each misconfiguration while the policy only reports it. Then you switch to `Deny` as part of the fix. The switch shows how a guardrail stops the same mistake next time.

1. In `modules/policy-baseline`, add a variable for the effect:

   ```hcl
   variable "policy_effect" {
     type    = string
     default = "Audit"
     validation {
       condition     = contains(["Audit", "Deny", "Disabled"], var.policy_effect)
       error_message = "Use Audit, Deny, or Disabled."
     }
   }
   ```

2. Find each built-in policy by its display name, then assign it to `mg-asf`:

   ```hcl
   data "azurerm_policy_definition" "this" {
     for_each     = local.policies   # map of key => display name
     display_name = each.value
   }

   resource "azurerm_management_group_policy_assignment" "this" {
     for_each             = local.policies
     name                 = each.key   # 24 characters or less
     management_group_id  = var.root_management_group_id
     policy_definition_id = data.azurerm_policy_definition.this[each.key].id
     parameters           = jsonencode({ effect = { value = var.policy_effect } })
   }
   ```

3. Use these built-in policies. Each one maps to a misconfiguration in Step 12:

   | Key | Built-in policy display name | Misconfig |
   |---|---|---|
   | `st-no-public` | Storage account public access should be disallowed | 1 |
   | `st-no-shared-key` | Storage accounts should prevent shared key access | 3 |
   | `nic-no-public-ip` | Network interfaces should not have public IPs | 4 |
   | `st-secure-transfer` | Secure transfer to storage accounts should be enabled | 5 |
   | `kv-purge-protect` | Key vaults should have deletion protection enabled | 5 |
   | `kv-no-public-net` | Azure Key Vault should disable public network access | 5 |
   | `allowed-locations` | Allowed locations | All |

4. Look up each display name before you use it. Microsoft renames policies sometimes:

   ```bash
   az policy definition list \
     --query "[?displayName=='Storage account public access should be disallowed'].{name:name, effects:parameters.effect.allowedValues}" \
     -o json
   ```

5. Check the allowed effect values for each policy. Some policies use `audit` and `deny` in lower case. Some policies do not accept `Deny`. Set the parameter per policy where needed.
6. Run `terraform apply` with `policy_effect = "Audit"`.

**Check:** **Policy → Compliance** shows the assignments on `mg-asf`. The first compliance scan can take up to 30 minutes. To start a scan now, run `az policy state trigger-scan --subscription <sub-workload-id>`.

---

## Step 7 — Design the IAM Model

**Why:** This step is the least-privilege IAM design. The model is the most important design document in the project. Interviewers ask "why does this identity have this permission?" The decision log is your answer for each permission.

### 7.1 Rules for the model

1. Give access to groups, not to users.
2. Give each workload its own managed identity. Do not share identities.
3. Use the smallest scope that works: secret, then container, then resource, then resource group. Use a subscription or a management group only for platform roles.
4. Use a data-plane role for data access. Do not use `Owner` or `Contributor` for data access.
5. Do not use keys or connection strings when a managed identity works.
6. Write one decision log entry for each role assignment.

### 7.2 Principals and roles

| Principal | Type | Role | Scope | Reason |
|---|---|---|---|---|
| `grp-platform-admins` | Entra group | Owner | `mg-asf` | Runs Terraform for the platform. Only you are a member. |
| `grp-security-readers` | Entra group | Security Reader, Reader | `mg-asf` | Sees Defender and Policy findings. Cannot change anything. |
| `grp-workload-devs` | Entra group | Contributor | `rg-notes-workload` | Deploys the app. Cannot change policy, logging, or RBAC. |
| `grp-soc-analysts` | Entra group | Microsoft Sentinel Responder | `log-asf-sentinel` | Handles incidents. Cannot change rules. |
| `id-notes-api` | User-assigned managed identity | Storage Blob Data Contributor | Container `notes` only | Reads and writes notes. |
| `id-notes-api` | User-assigned managed identity | Key Vault Secrets User | Secret `notes-api-config` only | Reads one config secret. |
| `id-notes-cmk` | User-assigned managed identity | Key Vault Crypto Service Encryption User | Key `cmk-notes` only | Lets the storage account use the CMK. |
| `sp-terraform-ci` (future CI work, not built in this project) | Service principal with GitHub OIDC | Contributor, Role Based Access Control Administrator with a condition | `sub-workload` | CI deploys the workload. The condition limits which roles it can assign. |

```mermaid
flowchart LR
  subgraph Humans
    PA["grp-platform-admins"]
    SR["grp-security-readers"]
    WD["grp-workload-devs"]
    SOC["grp-soc-analysts"]
  end
  subgraph Workloads
    API["id-notes-api"]
    CMK["id-notes-cmk"]
  end
  PA -- "Owner" --> MG["mg-asf"]
  SR -- "Security Reader + Reader" --> MG
  WD -- "Contributor" --> RG["rg-notes-workload"]
  SOC -- "Sentinel Responder" --> LAW["log-asf-sentinel"]
  API -- "Blob Data Contributor" --> CONT["container: notes"]
  API -- "Secrets User" --> SEC["secret: notes-api-config"]
  CMK -- "Crypto Service Encryption User" --> KEY["key: cmk-notes"]
```

### 7.3 Important consequences

- `grp-workload-devs` has `Contributor` on one resource group only. A member cannot delete the subscription diagnostic setting. That action needs rights at subscription scope. This one choice protects the logs in Step 5.
- `id-notes-api` cannot list storage account keys. `listKeys` needs a control-plane role, and the identity has only a data-plane role.
- Nobody has standing `Owner` on `sub-workload` except through `mg-asf`.

### 7.4 Optional: Privileged Identity Management

If you start an Entra ID P2 trial, make `grp-platform-admins` eligible for `Owner`, not active. Then you must activate the role for each session, with a reason and a time limit. Write the trial end date in the decision log. If you do not use P2, record that you accept standing access in the lab, and why.

### 7.5 Write the decision log

Use this template in `docs/decision-log.md`. Write one entry for each row in the table in 7.2:

```markdown
## DEC-005 — id-notes-api gets Storage Blob Data Contributor on one container

- **Date:** 2027-01-12
- **Principal:** id-notes-api (user-assigned managed identity)
- **Permission:** Storage Blob Data Contributor
- **Scope:** /subscriptions/<sub>/.../blobServices/default/containers/notes
- **Need:** The app creates, reads, and deletes note blobs.
- **Rejected options:**
  - Storage account key in app config: a key gives full access and does not expire.
  - Role at storage account scope: the app does not need the other containers.
  - Storage Blob Data Owner: the app does not need to change ACLs.
- **Risk accepted:** The app can delete any note in the container.
- **Check:** `az role assignment list --assignee <principal-id> --all -o table`
```

### 7.6 Build it

1. In `stacks/10-platform`, make the four Entra groups with the `azuread` provider. Add yourself to `grp-platform-admins` only.
2. Assign the four group roles.
3. In `modules/workload-identity`, make `id-notes-api` and `id-notes-cmk`. Assign their roles in Step 9, after the resources exist.

**Check:** `az role assignment list --scope /providers/Microsoft.Management/managementGroups/mg-asf -o table` shows the group roles.

---

## Step 8 — Build the Workload Network

**Why:** The app needs no inbound access from the internet. Private endpoints keep traffic to storage and Key Vault on the Microsoft network. Restricted outbound traffic makes data theft and command-and-control harder.

```mermaid
flowchart LR
  subgraph VNET["vnet-workload 10.20.0.0/24"]
    subgraph SNA["snet-app 10.20.0.0/27"]
      VM["vm-notes<br/>no public IP"]
    end
    subgraph SNP["snet-pe 10.20.0.32/27"]
      PEST["pe-storage"]
      PEKV["pe-keyvault"]
    end
  end
  VM --> PEST --> ST["stnotes"]
  VM --> PEKV --> KV["kv-notes"]
  VM -- "443 only, through<br/>NAT gateway (optional)" --> NET["Internet"]
  DNS["Private DNS zones<br/>privatelink.blob.core.windows.net<br/>privatelink.vaultcore.azure.net"] -.-> VNET
```

1. In `modules/network`, make `vnet-workload` with two subnets. Set `default_outbound_access_enabled = false` on both subnets.
2. Make one NSG for `snet-app` with these rules:

   | Direction | Priority | Source | Destination | Port | Action |
   |---|---|---|---|---|---|
   | Inbound | 4096 | Any | Any | Any | Deny |
   | Outbound | 100 | VirtualNetwork | VirtualNetwork | 443 | Allow |
   | Outbound | 110 | VirtualNetwork | AzureMonitor | 443 | Allow |
   | Outbound | 120 | VirtualNetwork | Internet | 443 | Allow (only if you use the NAT gateway) |
   | Outbound | 4096 | Any | Any | Any | Deny |

3. Make the two private DNS zones. Link them to `vnet-workload`.
4. Optional: make a NAT gateway and attach it to `snet-app`. The VM needs it only to install packages. You can also build the VM, install the app, and then remove the NAT gateway.
5. Run `terraform apply` in `stacks/20-workload`.

> **NOTE:** An NSG filters by IP address and service tag. It cannot filter by domain name. An allowlist of domains needs Azure Firewall, which costs about USD 0.40 an hour or more. Write this gap in the decision log. Explain that production uses Azure Firewall with an FQDN allowlist.

**Check:** `az network vnet subnet show -g rg-notes-workload --vnet-name vnet-workload -n snet-app --query defaultOutboundAccess` returns `false`.

---

## Step 9 — Build Key Vault and Encrypted Storage

**Why:** Data at rest in Azure always uses platform-managed encryption. A customer-managed key (CMK) adds control. You can disable or rotate the key, and Key Vault logs each use of the key. Purge protection stops an attacker from destroying the key and the data with it.

1. In `modules/key-vault`, make `kv-notes-<suffix>` with these settings:

   ```hcl
   resource "azurerm_key_vault" "this" {
     name                          = "kv-notes-${var.suffix}"
     location                      = var.location
     resource_group_name           = var.resource_group_name
     tenant_id                     = var.tenant_id
     sku_name                      = "standard"
     enable_rbac_authorization     = true    # newer 4.x releases rename this to rbac_authorization_enabled
     purge_protection_enabled      = true
     soft_delete_retention_days    = 7
     public_network_access_enabled = true    # Terraform needs data-plane access. See the network_acls block.

     network_acls {
       default_action = "Deny"
       bypass         = "AzureServices"
       ip_rules       = [var.my_public_ip]   # your IP during deploy only
     }
   }
   ```

2. Make the key `cmk-notes` (RSA 3072) and the secret `notes-api-config`. Add a rotation policy to the key.
3. Make the private endpoint `pe-keyvault` in `snet-pe`.
4. In `modules/secure-storage`, make `stnotes<suffix>`:

   ```hcl
   resource "azurerm_storage_account" "this" {
     name                              = "stnotes${var.suffix}"
     resource_group_name               = var.resource_group_name
     location                          = var.location
     account_tier                      = "Standard"
     account_replication_type          = "LRS"
     min_tls_version                   = "TLS1_2"
     https_traffic_only_enabled        = true
     allow_nested_items_to_be_public   = false
     shared_access_key_enabled         = false
     public_network_access_enabled     = false
     infrastructure_encryption_enabled = true

     identity {
       type         = "UserAssigned"
       identity_ids = [var.cmk_identity_id]
     }

     customer_managed_key {
       key_vault_key_id          = var.cmk_key_versionless_id
       user_assigned_identity_id = var.cmk_identity_id
     }
   }
   ```

5. Make the container `notes` with `storage_account_id`. Terraform then uses the management plane. The storage account has no public network access, so a data-plane call from your laptop fails.
6. Make the private endpoint `pe-storage` in `snet-pe`.
7. Assign the workload identity roles from Step 7.2 at their exact scopes.
8. Send the Key Vault `AuditEvent` logs and the storage `StorageRead`, `StorageWrite`, and `StorageDelete` logs to `log-asf-sentinel`.
9. Add these provider settings. Purge protection blocks a purge, so Terraform must not try one:

   ```hcl
   provider "azurerm" {
     features {
       key_vault {
         purge_soft_delete_on_destroy    = false
         recover_soft_deleted_key_vaults = false
       }
     }
     subscription_id     = var.workload_subscription_id
     storage_use_azuread = true
   }
   ```

10. Run `terraform apply`.

> **NOTE:** Attribute names change between provider versions. If `terraform validate` reports an unknown attribute, check the `azurerm` docs for your version.

**Check:** `az storage account show -n stnotes<suffix> --query "{cmk:encryption.keySource, sharedKey:allowSharedKeyAccess, public:publicNetworkAccess}"` returns `Microsoft.Keyvault`, `false`, and `Disabled`.

---

## Step 10 — Deploy the Sample App

**Why:** The app gives the IAM model a real use. Without a running app, nobody can test that the roles are enough and not too much.

1. Write `app/notes-api` as a small FastAPI app with three endpoints: `POST /notes`, `GET /notes/{id}`, `DELETE /notes/{id}`.
2. Use `DefaultAzureCredential` with the client ID of `id-notes-api`. Do not put any key or connection string in the code.
3. At start, read `notes-api-config` from Key Vault.
4. In `modules/linux-vm`, make `vm-notes` with these settings:
   - Ubuntu LTS, small B-series size
   - No public IP
   - SSH key authentication only, password authentication off
   - `id-notes-api` attached
   - Encryption at host on, if your subscription supports it
   - A cloud-init file that installs the app and runs it as a `systemd` service on `127.0.0.1:8080`
5. Run `terraform apply`.
6. Test the app from inside the VM. Use Run Command, so that you do not need SSH:

   ```bash
   az vm run-command invoke -g rg-notes-workload -n vm-notes \
     --command-id RunShellScript \
     --scripts "curl -s -X POST localhost:8080/notes -H 'content-type: application/json' -d '{\"text\":\"hello\"}'"
   ```

7. Test the negative cases. Each one must fail:
   - The app reads a blob in a different container.
   - The app reads a different Key Vault secret.
   - `az storage account keys list` from the VM with the app identity.

8. Record each negative test result in `docs/iam-model.md`. A failed negative test is proof that the least-privilege design works.

**Check:** The `POST` returns a note ID. The `GET` returns the note. The three negative tests return `403` or `AuthorizationFailed`.

---

## Step 11 — Take the Clean Baseline Scans

**Why:** You need a "before" score to show what each misconfiguration changes. The clean `main` branch is your baseline.

1. Run Checkov on all stacks and modules:

   ```bash
   checkov -d . --framework terraform --compact \
     -o cli -o json --output-file-path docs/results/baseline/
   ```

2. Run Prowler on the three subscriptions:

   ```bash
   prowler azure --az-cli-auth \
     --subscription-ids <mgmt-id> <logging-id> <workload-id> \
     -M csv html -o docs/results/baseline/
   ```

3. Wait 24 hours. Then record the Defender for Cloud secure score for each subscription.
4. Record the Azure Policy compliance percentage for `mg-asf`.
5. Run gitleaks on the full Git history:

   ```bash
   gitleaks git -v --report-path docs/results/baseline/gitleaks.json
   ```

6. Fix or suppress each finding on `main`. For each suppression, add a comment that gives the reason. Do not suppress a finding only to raise the score.
7. Remove the subscription IDs from the Prowler and Defender reports before you commit them.

**Check:** `docs/results/baseline/` holds Checkov, Prowler, and gitleaks output, plus a `scores.md` file with the Defender and Policy numbers.

---

## Step 12 — Plant, Detect, and Fix the Misconfigurations

**Why:** This step is the misconfiguration hunt. Each misconfiguration is a real cause of cloud breaches. For each one, you record which layer caught it, how fast, and which layer missed it.

### 12.1 Work method

1. Make the branch `lab/misconfig` from `main`.
2. Plant each misconfiguration in its own commit. Tag the commit, for example `mc-01-planted`.
3. Keep `policy_effect = "Audit"` while you plant.
4. Run the four detection layers. Record the result of each layer.
5. Fix the misconfiguration on `main` in a separate commit. Tag it, for example `mc-01-fixed`.
6. Switch the matching policy to `Deny`. Try to plant the misconfiguration again. Record the deny error.
7. Fill in the record for the misconfiguration (12.9).

For misconfigs 1, 4, and 6, also make the change once in the portal or the CLI, not in Terraform. This shows which layers see changes outside of code.

### 12.2 Misconfiguration overview

| # | Misconfiguration | ATT&CK | L1 Checkov | L2 Policy | L3 Prowler / Defender | L4 Sentinel |
|---|---|---|---|---|---|---|
| 1 | Public blob container | T1530 | Yes | Yes | Yes | Yes (rule MC-01) |
| 2 | Owner role for the app identity at subscription scope | T1098.003 | Partly | No built-in | Yes | Yes (rule MC-02) |
| 3 | Storage account key in code, shared key access on | T1552.001 | Partly | Yes | Yes | Yes (rule MC-03) |
| 4 | Public IP and SSH open to the internet | T1133 | Yes | Yes | Yes | Yes (rule MC-04) |
| 5 | Key Vault and storage open to public networks, no purge protection | T1485, T1530 | Yes | Yes | Yes | Partly |
| 6 | Activity log export deleted | T1562.008 | No | Partly | Yes | Yes (rule MC-06) |

Fill in the "L" columns with your real results. The values here are expected results, not proof. A "No" or "Partly" in your real results is a finding. Explain it in the write-up.

### 12.3 Misconfig 1 — Public blob container

**Plant:**

```hcl
allow_nested_items_to_be_public = true
public_network_access_enabled   = true
# container "public-canary" with container_access_type = "blob"
```

Upload one file, `canary.txt`, that contains only the text `canary`.

**Detect in Sentinel (rule MC-01):**

```kql
AzureActivity
| where OperationNameValue =~ "MICROSOFT.STORAGE/STORAGEACCOUNTS/WRITE"
| where tostring(Properties_d.requestbody) has '"allowBlobPublicAccess":true'
| project TimeGenerated, Caller, CallerIpAddress, _ResourceId
```

**Also check:** Download `canary.txt` with `curl` and no credentials. Record that the download works.

**Fix:** Set `allow_nested_items_to_be_public = false` and `public_network_access_enabled = false`. Switch `st-no-public` to `Deny`.

### 12.4 Misconfig 2 — Owner role for the app identity

**Plant:**

```hcl
resource "azurerm_role_assignment" "bad" {
  scope                = "/subscriptions/${var.workload_subscription_id}"
  role_definition_name = "Owner"
  principal_id         = module.identity.notes_api_principal_id
}
```

**Show the impact:** From the VM, use the app identity to list the storage account keys. Record that the call now works. An attacker who controls the app now controls the subscription.

**Detect in Sentinel (rule MC-02):** `8e3af657-a8ff-443c-a75c-2fe8c4bcb635` is the ID of the built-in Owner role.

```kql
AzureActivity
| where OperationNameValue =~ "MICROSOFT.AUTHORIZATION/ROLEASSIGNMENTS/WRITE"
| where tostring(Properties_d.requestbody) has "8e3af657-a8ff-443c-a75c-2fe8c4bcb635"
| project TimeGenerated, Caller, CallerIpAddress, _ResourceId, Properties_d.requestbody
```

**Fix:** Remove the assignment. Add a Checkov custom rule that fails on `Owner` or `Contributor` for a managed identity. Run it in pre-commit now. Run it in CI later.

> **NOTE:** No built-in Azure Policy denies a role assignment by role name. You can write a custom policy on `Microsoft.Authorization/roleAssignments` that denies `Owner` for principals of type `ServicePrincipal`. Writing this custom policy is a strong extra item for the portfolio.

### 12.5 Misconfig 3 — Storage key in code

> **WARNING:** Do this in a local branch only. Do not push this commit. Rotate the key at once after the test.

**Plant:**

1. Set `shared_access_key_enabled = true` and apply.
2. Get the key with `az storage account keys list`.
3. Put the key in `app/notes-api/config.py`. Commit it to the local branch.

**Detect:**

- `gitleaks git -v` finds the key in the commit.
- The Sentinel rule MC-03 finds the `listKeys` call:

  ```kql
  AzureActivity
  | where OperationNameValue =~ "MICROSOFT.STORAGE/STORAGEACCOUNTS/LISTKEYS/ACTION"
  | where ActivityStatusValue =~ "Success"
  | project TimeGenerated, Caller, CallerIpAddress, _ResourceId
  ```

- Use the key once with `az storage blob list --account-key`. Then find the use in the storage logs:

  ```kql
  StorageBlobLogs
  | where AuthenticationType == "AccountKey"
  | project TimeGenerated, OperationName, CallerIpAddress, Uri
  ```

**Fix:**

1. Rotate both keys with `az storage account keys renew`.
2. Set `shared_access_key_enabled = false`. Switch `st-no-shared-key` to `Deny`.
3. Delete the local branch. Run `git reflog expire --expire=now --all` and `git gc --prune=now`.
4. Add the gitleaks hook to pre-commit if it is not there. Record that the hook now blocks the commit.

### 12.6 Misconfig 4 — Public IP and open SSH

**Plant:** Add a public IP to the NIC of `vm-notes`. Add an inbound NSG rule that allows port 22 from `Internet`.

**Detect in Sentinel (rule MC-04):**

```kql
AzureActivity
| where OperationNameValue =~ "MICROSOFT.NETWORK/NETWORKSECURITYGROUPS/SECURITYRULES/WRITE"
    or OperationNameValue =~ "MICROSOFT.NETWORK/NETWORKSECURITYGROUPS/WRITE"
| extend body = tostring(Properties_d.requestbody)
| where body has '"destinationPortRange":"22"' and (body has '"sourceAddressPrefix":"*"' or body has '"sourceAddressPrefix":"Internet"')
| project TimeGenerated, Caller, CallerIpAddress, _ResourceId
```

**Optional evidence:** Send `/var/log/auth.log` from the VM to Sentinel through the Azure Monitor Agent. Count the failed SSH logins in the first hour. This number shows how fast bots find an open port.

**Fix:** Remove the public IP and the inbound rule. For admin access, use Run Command or Azure Bastion Developer, which is free in supported regions. Switch `nic-no-public-ip` to `Deny`.

### 12.7 Misconfig 5 — Public Key Vault and storage, no purge protection

**Plant:** Make a second Key Vault `kv-weak-<suffix>` with `purge_protection_enabled = false`, `public_network_access_enabled = true`, and no network ACLs. Set `public_network_access_enabled = true` on `stnotes`.

**Show the impact:** Delete `kv-weak` and purge it. Record that the purge works and the keys are gone for good. With a CMK in this vault, the encrypted data would be lost too (T1485).

**Detect:** Checkov, Policy (`kv-purge-protect`, `kv-no-public-net`), and Prowler all report it. In Sentinel, look for the purge:

```kql
AzureActivity
| where OperationNameValue has "MICROSOFT.KEYVAULT/LOCATIONS/DELETEDVAULTS/PURGE"
| project TimeGenerated, Caller, CallerIpAddress, _ResourceId
```

**Fix:** Delete `kv-weak` from the code. Set `public_network_access_enabled = false` on `stnotes`. Switch the Key Vault policies to `Deny`.

### 12.8 Misconfig 6 — Activity log export deleted

**Plant:** Sign in as a member of `grp-platform-admins`. Delete the `activity-to-central` diagnostic setting on `sub-workload` in the portal.

**Detect in Sentinel (rule MC-06):**

```kql
AzureActivity
| where OperationNameValue =~ "MICROSOFT.INSIGHTS/DIAGNOSTICSETTINGS/DELETE"
| where ActivityStatusValue =~ "Success"
| project TimeGenerated, Caller, CallerIpAddress, _ResourceId
```

Also add a heartbeat rule. It finds a subscription that stops sending logs, for any reason:

```kql
let expected = dynamic(["<mgmt-id>", "<logging-id>", "<workload-id>"]);
AzureActivity
| where TimeGenerated > ago(24h)
| summarize last_seen = max(TimeGenerated) by SubscriptionId
| join kind=rightouter (print SubscriptionId = expected | mv-expand SubscriptionId to typeof(string)) on SubscriptionId
| where isnull(last_seen) or last_seen < ago(6h)
```

**Test the guardrail:** Add a test user to `grp-workload-devs` only. Sign in as that user and try the same delete. Record the `AuthorizationFailed` error. This result proves the IAM decision from Step 7.3.

**Fix:** Run `terraform apply` on the platform stack. Terraform makes the setting again. Later, run `terraform plan` on a schedule in CI to find drift like this.

### 12.9 Record template

Write one record for each misconfiguration in `docs/misconfig-record.md`:

```markdown
## MC-01 — Public blob container

| Field | Value |
|---|---|
| ATT&CK | T1530 Data from Cloud Storage |
| Planted | commit `abc1234`, tag `mc-01-planted`, 2027-01-20 14:02 UTC |
| Why it is dangerous | Anyone on the internet can list and read the container. |
| L1 Checkov | Failed check <ID>, before deploy |
| L2 Azure Policy | Non-compliant after 22 min (Audit) |
| L3 Prowler | Failed check <ID>, at once |
| L3 Defender for Cloud | Recommendation after <N> hours |
| L4 Sentinel | Incident MC-01 after <N> min |
| Change in portal | L1 missed it. L2, L3, and L4 caught it. |
| Fix | commit `def5678`, tag `mc-01-fixed` |
| Guardrail | Policy set to Deny. Replant failed with `RequestDisallowedByPolicy`. |
| Evidence | docs/results/mc-01/ |
| Lesson | Code scanning alone misses console changes. |
```

**Check:** Six records are complete. Each record has evidence for all four layers, or a reason that a layer missed it.

---

## Step 13 — Take the Final Scans

**Why:** The "after" scores prove that the fixes work and that the guardrails stay in place.

1. Make sure that all policies are in `Deny` mode, except the ones that do not support it.
2. Repeat each command from Step 11. Save the output to `docs/results/final/`.
3. Make a comparison table in `docs/results/README.md`:

   | Measure | Baseline | Worst (all planted) | Final |
   |---|---|---|---|
   | Checkov failed checks | | | |
   | Prowler failed checks | | | |
   | Defender secure score | | | |
   | Policy compliance | | | |
   | gitleaks findings | | | |

4. Record the "worst" column during Step 12, while all six misconfigurations exist at the same time.

**Check:** The final column is equal to or better than the baseline in every row.

---

## Step 14 — Write Up and Publish

**Why:** The write-up is the project. A hiring manager reads the README for two minutes. The README must show the result in that time.

1. Write the README in this order:
   1. One-paragraph summary and the comparison table from Step 13
   2. The architecture diagram
   3. The IAM model diagram and a link to the decision log
   4. The detection layer matrix from 12.2, with your real results
   5. How to deploy, with the cost warning
2. Write the portfolio write-up. Use these seven parts:

   | Part | Content for this project |
   |---|---|
   | Problem | Misconfiguration causes many cloud breaches. |
   | Architecture | The diagrams from Section 1.3 and Step 4 |
   | Attack | The six misconfigurations with ATT&CK IDs |
   | Detection | The four layers, with the KQL rules |
   | Hardening | The fixes and the switch to `Deny` |
   | Results | The table from Step 13 |
   | Lessons learned | Which layer missed what, and what you would change |

3. Run gitleaks on the repo one more time. Search the repo for your subscription IDs, tenant ID, and email address. Remove each one that you find.
4. Make the repo public.
5. Add the project to your portfolio site.
6. Run `terraform destroy` on `20-workload`. Keep `10-platform` and `00-bootstrap` for later projects.

### Interview story

"I built a three-subscription Azure landing zone in Terraform. Then I broke it in six ways. I measured which of four detection layers caught each break, and how fast. Checkov missed every change that I made in the portal. Sentinel caught all of them in minutes. The IAM design stopped a workload developer from deleting the audit logs. Here is the decision log for each permission."

---

## Week-by-Week Plan

```mermaid
gantt
  title Project 1 (10–15 hours a week)
  dateFormat YYYY-MM-DD
  axisFormat %d %b
  section Foundation
  Steps 1–3 tools, subscriptions, state   :w1, 2027-01-12, 1w
  Steps 4–6 management groups, logging, policy :w2, after w1, 1w
  section Identity and workload
  Step 7 IAM model and decision log       :w3, after w2, 1w
  Steps 8–10 network, Key Vault, storage, app :w4, after w3, 1w
  section Break and fix
  Step 11 baseline scans                  :w5, after w4, 4d
  Step 12 misconfigs 1–3                  :w6, after w5, 1w
  Step 12 misconfigs 4–6                  :w7, after w6, 1w
  section Publish
  Steps 13–14 final scans, write-up       :w8, after w7, 1w
```

Change the start date to your own start date. If one week runs long, take the time from the week after Step 11. Do not cut the write-up.

---

## Troubleshooting

| Problem | Cause | Fix |
|---|---|---|
| `403 This request is not authorized` on a storage container | The storage account has no public network access, and Terraform calls the data plane. | Use `storage_account_id`, not `storage_account_name`, on `azurerm_storage_container`. |
| `Key based authentication is not permitted` | `shared_access_key_enabled = false`, but the provider uses keys. | Set `storage_use_azuread = true` in the provider block. |
| `VaultAlreadyExists` after a destroy | The soft-deleted vault still holds the name. Purge protection blocks a purge. | Use a random suffix that changes on each deploy, or wait 7 days. |
| `Forbidden` on a Key Vault key or secret | The vault blocks your IP, or you have no data-plane role. | Add your IP to `ip_rules`. Give yourself `Key Vault Administrator` on the vault. |
| `RequestDisallowedByPolicy` during a plant | The policy is already in `Deny` mode. | Set `policy_effect = "Audit"` while you plant. |
| Destroy fails on the storage account | The CMK identity or key was deleted first. | Add `depends_on` from the storage account to the role assignment for `id-notes-cmk`. |
| No rows in `AzureActivity` for a subscription | The diagnostic setting is missing, or data is not there yet. | Wait 15 minutes. Run `az monitor diagnostic-settings subscription list --subscription <id>`. |
| Defender recommendation does not show | Defender assesses on a schedule. | Wait up to 24 hours. Use Prowler for immediate results. |
| Management group apply fails with `AuthorizationFailed` | Your account has no rights on the Tenant Root Group. | In Entra ID, open **Properties → Access management for Azure resources**. Turn it on, sign out, and sign in. Turn it off again after the apply. |
| Cannot delete the archive storage account | The immutability policy is locked. | You cannot undo a lock. Wait until the retention period ends. This is why Section 2 says do not lock it. |

---

## Done Checklist

- [ ] Budgets exist on all three subscriptions.
- [ ] Terraform state is in versioned storage with Entra ID auth and a delete lock.
- [ ] `mg-asf` has two children and three subscriptions.
- [ ] All three subscriptions send the activity log to `log-asf-sentinel` and to the archive.
- [ ] The policy baseline is assigned at `mg-asf` and is in `Deny` mode.
- [ ] The IAM model diagram is complete. Each role assignment has a decision log entry.
- [ ] `notes-api` works. The three negative IAM tests fail as expected.
- [ ] Baseline, worst, and final scan results are saved.
- [ ] Six misconfiguration records are complete with evidence for all four layers.
- [ ] Sentinel rules MC-01 to MC-06 and the heartbeat rule are saved in `detections/sentinel/`.
- [ ] The repo is public and contains no IDs, keys, or personal data.
- [ ] The portfolio site links to the project.
- [ ] `20-workload` is destroyed. `00-bootstrap` and `10-platform` remain.

**Next:** Keep `00-bootstrap` and `10-platform`. A later detection-as-code project can reuse this repo: run Checkov and gitleaks in CI, convert rules MC-01 to MC-06 to Sigma with tests, and add `sp-terraform-ci` with GitHub OIDC. This project also prepares you for the SC-500 exam, which tests Azure Policy, RBAC, Key Vault, and Defender for Cloud.
