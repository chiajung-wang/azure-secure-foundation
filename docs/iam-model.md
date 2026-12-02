# IAM Model

This document describes who can do what in the lab, and why. Each role assignment has a decision log entry in `decision-log.md`.

## Rules

1. Give access to groups, not to users.
2. Give each workload its own managed identity. Do not share identities.
3. Use the smallest scope that works: secret, then container, then resource, then resource group. Use a subscription or a management group only for platform roles.
4. Use a data-plane role for data access. Do not use Owner or Contributor for data access.
5. Do not use keys or connection strings when a managed identity works.
6. Write one decision log entry for each role assignment.

## Principals and roles

| Principal | Type | Role | Scope | Decision |
|---|---|---|---|---|
| `grp-platform-admins` | Entra group | Owner | `mg-asf` | DEC-006 |
| `grp-platform-admins` | Entra group | Storage Blob Data Reader | Container `insights-activity-logs` | DEC-004 |
| `grp-platform-admins` | Entra group | Key Vault Crypto Officer, Key Vault Secrets Officer | `kv-notes-<suffix>` | DEC-017 |
| `grp-security-readers` | Entra group | Security Reader, Reader | `mg-asf` | DEC-007 |
| `grp-workload-devs` | Entra group | Contributor | `rg-notes-workload` | DEC-008 |
| `grp-soc-analysts` | Entra group | Microsoft Sentinel Responder | `log-asf-sentinel` | DEC-009 |
| `id-notes-api` | User-assigned managed identity | Storage Blob Data Contributor | Container `notes` | DEC-010 (Step 9) |
| `id-notes-api` | User-assigned managed identity | Key Vault Secrets User | Secret `notes-api-config` | DEC-011 (Step 9) |
| `id-notes-cmk` | User-assigned managed identity | Key Vault Crypto Service Encryption User | Key `cmk-notes` | DEC-012 (Step 9) |
| `sp-terraform-ci` | Service principal with GitHub OIDC | Contributor, and Role Based Access Control Administrator with a condition | `rg-notes-workload` | Future work. This project does not build it. |

The admin account is the only member of `grp-platform-admins`. The other groups have no members. Add a test user to a group to test its limits.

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
  PA -- "Blob Data Reader" --> ARC["container: insights-activity-logs"]
  PA -- "Crypto Officer + Secrets Officer" --> KV["kv-notes"]
  SR -- "Security Reader + Reader" --> MG
  WD -- "Contributor" --> RG["rg-notes-workload"]
  SOC -- "Sentinel Responder" --> LAW["log-asf-sentinel"]
  API -- "Blob Data Contributor" --> CONT["container: notes"]
  API -- "Secrets User" --> SEC["secret: notes-api-config"]
  CMK -- "Crypto Service Encryption User" --> KEY["key: cmk-notes"]
```

## Important consequences

- `grp-workload-devs` has Contributor on one resource group only. A member cannot delete the subscription diagnostic setting, because that action needs rights at subscription scope. This choice protects the logs from Step 5.
- `grp-workload-devs` cannot read Key Vault secrets or blob data. Contributor gives control-plane rights only.
- `id-notes-api` cannot list storage account keys. `listKeys` needs a control-plane role, and the identity has only data-plane roles.
- The workload shares `sub-management` with the Terraform state (DEC-001). `grp-workload-devs` has no role on `rg-tfstate`, and a delete lock protects it.
- The platform stack keeps `rg-notes-workload`, so the workload-devs role stays after each workload destroy (DEC-014).
- The lab uses standing admin access, not PIM (DEC-013).

## Known exceptions

These role assignments go to users, not groups. They break rule 1.

| Principal | Role | Scope | Reason |
|---|---|---|---|
| Admin account | Storage Blob Data Contributor | `sttfstate<suffix>` | The bootstrap stack makes it before any group exists. It keeps state access if a group change fails. |
| Admin account | Owner | `sub-logging`, `sub-management` | Step 2 gave these by hand, before `grp-platform-admins` existed. |
| Personal Microsoft account | Owner | `sub-logging`, `sub-management` | This account made the subscriptions. It also owns the billing account. |

## Test results (Step 10)

Date: 2026-12-02. `smoke_test.py` ran on `vm-notes` through Run Command, with the `id-notes-api` identity.

| Test | Kind | Expected | Result |
|---|---|---|---|
| `POST /notes` | Positive | `201` | `201`, pass |
| `GET /notes/{id}` returns the text | Positive | `200` and the text | `200` and `hello`, pass |
| `DELETE /notes/{id}` | Positive | `204` | `204`, pass |
| Read a blob in the container `restricted` | Negative | `403` | `403`, pass |
| Read the secret `notes-api-other` | Negative | `403` | `403`, pass |
| List the storage account keys (`listKeys`) | Negative | `403` | `403`, pass |

Each negative test failed with `403`. This proves that `id-notes-api` has only the roles that it needs:

- Storage Blob Data Contributor applies to the `notes` container only.
- Key Vault Secrets User applies to the `notes-api-config` secret only.
- The identity has no control-plane role, so it cannot list the storage account keys.

The `listKeys` test needs the NAT gateway, because the call goes to Azure Resource Manager. After the test, the NAT gateway was turned off. The app then made, read, and deleted a note through the private endpoints only. A request from the VM to `https://github.com` timed out.
