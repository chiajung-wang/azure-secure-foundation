# azure-secure-foundation

A small Azure landing zone in Terraform, with four layers of security checks. I built the base, broke it in six ways, and measured which layer caught each break and how fast. Then I fixed each break and added a guardrail that blocks a repeat.

**Result:** at least one layer caught each of the 6 planted misconfigurations. No single layer caught all 6. Prowler failures went from 108 to 78. Six of the seven policy assignments now deny bad changes.

| Measure | Baseline (2026-12-02) | Final (2026-12-03) |
|---|---|---|
| Checkov failed checks | 0 (105 passed) | 0 (117 passed) |
| Prowler failed checks | 108 (59 high) | 78 (50 high) |
| Defender for Cloud secure score | 8.2 of 23 | 8.2 of 23 |
| Azure Policy non-compliant resources | 1 (`kv-notes`, accepted in DEC-017) | 1 (same) |
| gitleaks findings | 0 | 0 (all history) |

The final column is equal to or better than the baseline in every row. 38 of the 78 open Prowler findings need a paid feature, such as Defender plans or Bastion. The project does not use paid features. The full results and the evidence for each plant are in [docs/results/](docs/results/README.md).

## Architecture

```mermaid
flowchart TB
  subgraph Tenant["Entra ID tenant"]
    GROUPS["Entra groups<br/>platform-admins, security-readers,<br/>workload-devs, soc-analysts"]
    subgraph ROOT["Management group: mg-asf"]
      POL["Azure Policy baseline<br/>7 assignments, Deny"]
      subgraph PLAT["mg-platform"]
        subgraph MGMT["sub-management"]
          TFSTATE["rg-tfstate<br/>Terraform state, versioned, locked"]
          MON["rg-monitoring<br/>activity log alerts"]
          subgraph WORK["rg-notes-workload (DEC-001)"]
            VNET["vnet-workload<br/>no public IPs"]
            VM["vm-notes<br/>runs notes-api"]
            KV["Key Vault<br/>RBAC, purge protection"]
            ST["Storage account<br/>CMK, no shared keys"]
            PE["Private endpoints"]
            MI["Managed identities"]
          end
        end
        subgraph LOG["sub-logging"]
          LAW["log-asf-sentinel<br/>Microsoft Sentinel, 10 rules"]
          ARCH["Log archive storage<br/>immutable container"]
        end
      end
      WLMG["mg-workloads<br/>(empty in this lab)"]
    end
  end

  ROOT --> POL
  VM --> MI
  MI -- "Blob Data Contributor<br/>(one container)" --> ST
  MI -- "Secrets User<br/>(one secret)" --> KV
  KV -- "CMK" --> ST
  VNET --> PE --> ST
  PE --> KV
  WORK -- "Resource logs" --> LAW
  MGMT -- "Activity log" --> LAW
  MGMT -- "Activity log" --> ARCH
  LOG -- "Activity log" --> LAW
  LOG -- "Activity log" --> ARCH
```

The lab has two subscriptions, not three. Azure did not let a new personal billing account make a third one. So the workload uses a resource group in `sub-management` ([DEC-001](docs/decision-log.md)). A real company puts the workload in its own subscription under `mg-workloads`.

## IAM model

Groups get the access, not users. Each workload identity gets only the data role that it needs, on the smallest scope that works.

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

- The full model, the exceptions, and the access tests are in [docs/iam-model.md](docs/iam-model.md).
- Each role assignment and each trade-off has an entry in [docs/decision-log.md](docs/decision-log.md) (DEC-001 to DEC-020).

## Detection results

Each misconfiguration was planted alone, measured, and fixed before the next one. The times count from the apply. Full records are in [docs/misconfig-record.md](docs/misconfig-record.md).

| # | Misconfiguration | ATT&CK | L1 Checkov and gitleaks | L2 Azure Policy | L3 Prowler | L4 Sentinel |
|---|---|---|---|---|---|---|
| 1 | Public blob container | T1530 | Yes, 4 checks. Missed the CLI change. | Yes, 3 min | Yes, 3 high | Yes, 11 min |
| 2 | Owner role for the app identity | T1098.003 | **No.** Yes after the custom check `CKV2_ASF_1`. | No built-in policy | Partly (owner count only) | Yes, 11 min |
| 3 | Storage key in code | T1552.001 | Checkov yes. **gitleaks no.** Yes after a custom rule. | Yes, 13 min | Yes | Yes, 13 min |
| 4 | Public IP and open SSH | T1133 | Yes, 2 checks. Missed the CLI change. | Partly. The NIC yes, 17 min. The NSG rule has no policy. | Partly. SSH yes, public IP no. | Yes, 13 min |
| 5 | Public Key Vault and storage, no purge protection | T1485, T1530 | Yes, 8 checks | Partly. The vault yes, 1.5 min. Storage network has no policy. | Yes, 7 checks | Partly. The purge yes, 9 min after. MC-05b missed. |
| 6 | Activity log export deleted | T1562.008 | Not applicable (no code change) | No policy | Yes | Yes, 16 min |

Defender for Cloud did not report any plant. Each plant was open for 30 minutes or less, and the free tier updates its assessments more slowly.

What the table shows:

- **Code scans miss cloud changes.** Checkov caught every plant in code. It missed each change that I made with the CLI. Only `terraform plan`, Prowler, and Sentinel saw those changes.
- **Default rules are not enough.** Checkov had no check for MC-02, and gitleaks did not find a real Azure storage key. Both needed a custom rule.
- **Sentinel caught all 6 events in 9 to 16 minutes.** For MC-05, it saw the purge only after the data was gone. Prevention must come first.
- **The IAM design worked.** A member of `grp-workload-devs` tried to delete the log export and got `AuthorizationFailed`.
- **Bots are fast.** A login attempt as `root` came 8 minutes after SSH opened to the internet.

The portfolio write-up with the full story is in [docs/write-up.md](docs/write-up.md).

## How to deploy

> **CAUTION:** Azure charges real money. The VM size `Standard_D2als_v6` costs about USD 0.08 to 0.10 an hour (DEC-018). The NAT gateway and the private endpoints cost more each hour. Destroy `20-workload` at the end of each session. The platform stack costs almost nothing.

> **WARNING:** Do not put subscription IDs, tenant IDs, or IP addresses in the repo. Put them in `terraform.tfvars`. Git ignores that file.

You need Terraform 1.17 or later, the Azure CLI, an admin account in the tenant, and two subscriptions with a budget alert on each. The full plan is in [docs/guide.md](docs/guide.md).

1. Install the hooks with `pre-commit install`.
2. In each stack, copy `example.tfvars` to `terraform.tfvars`. Put in your values.
3. In each `backend.tf`, change `storage_account_name` to your state account.
4. Apply `stacks/00-bootstrap` with local state first. Then run `terraform init -migrate-state`.
5. Apply `stacks/10-platform`.
6. Run `scripts/entra_tenant_settings.sh`. If the output is correct, run it again with `apply`.
7. Apply `stacks/20-workload` with `-var enable_nat_gateway=true`.
8. After the app starts, apply `stacks/20-workload` again without the NAT gateway.
9. At the end of the session, run `terraform destroy` in `stacks/20-workload`.

## Layout

| Path | Holds |
|---|---|
| `stacks/00-bootstrap/` | The Terraform state storage. |
| `stacks/10-platform/` | Management groups, policy, logging, Sentinel rules, alerts, budgets, Entra groups, and RBAC. |
| `stacks/20-workload/` | The network, Key Vault, storage, identities, and VM. |
| `modules/` | Modules that the stacks use. |
| `app/notes-api/` | The small Python sample app. |
| `detections/sentinel/` | The KQL rules that Terraform deploys to Sentinel. |
| `.checkov/policies/` | The custom Checkov check `CKV2_ASF_1`. |
| `scripts/` | The tenant settings script and the script that removes IDs from scanner output. |
| `docs/` | The guide, IAM model, decision log, misconfiguration record, write-up, and scan results. |

## Safety

- This repo contains no subscription IDs, tenant IDs, keys, or public IP addresses.
- Pre-commit runs `terraform fmt`, TFLint, Checkov, and gitleaks before each commit.
- `scripts/sanitize_results.py` removed private values from all scanner output in `docs/results/`.
- The MC-03 key was never pushed. Both storage keys were rotated after the test.
