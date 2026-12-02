# azure-secure-foundation

A small Azure landing zone in Terraform. The repo builds management groups, a policy baseline, central logging, and a least-privilege IAM model. A sample app, `notes-api`, runs on top.

The project plants six misconfigurations. Four detection layers find each one: Checkov, Azure Policy, Prowler with Defender for Cloud, and Sentinel. Then the code fixes each one.

## Status

Work in progress. See [docs/guide.md](docs/guide.md) for the full plan.

## Layout

| Path | Holds |
|---|---|
| `stacks/00-bootstrap/` | The Terraform state storage. It uses local state first. |
| `stacks/10-platform/` | Management groups, policy, logging, budgets, Entra groups, and RBAC. |
| `stacks/20-workload/` | The network, Key Vault, storage, identities, and VM. Destroy it after each session. |
| `modules/` | Reusable modules for the stacks. |
| `app/notes-api/` | The small Python sample app. |
| `detections/sentinel/` | KQL rules that Terraform deploys to Sentinel. |
| `scripts/` | Helper scripts, for example the script that removes IDs from scanner output. |
| `docs/` | Architecture, IAM model, decision log, misconfiguration record, and scanner results. |

## Safety

- This repo contains no subscription IDs, tenant IDs, or public IP addresses. Put them in `terraform.tfvars`. Git ignores that file.
- Pre-commit runs `terraform fmt`, TFLint, Checkov, and gitleaks before each commit.
