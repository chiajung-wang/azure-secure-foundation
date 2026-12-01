# CLAUDE.md

## Project

Azure secure foundation in Terraform. The step-by-step plan is in `docs/guide.md`. Follow its step order. Read the relevant step before you change code.

## Layout

- Three stacks, each with its own state: `stacks/00-bootstrap`, `stacks/10-platform`, `stacks/20-workload`.
- Shared modules go in `modules/<name>/`. A stack calls modules. A module does not call a stack.
- Two subscriptions only: `sub-logging` and `sub-management`. `sub-workload` does not exist. The workload uses `rg-notes-workload` in `sub-management` (see `docs/decision-log.md` DEC-001). Where the guide says `sub-workload`, use `sub-management`.
- Names come from guide section 1.5. Region is `eastasia`. Root management group is `mg-asf`.

## Hard rules

- Do not commit subscription IDs, tenant IDs, public IPs, keys, or `*.tfvars` (except `example.tfvars`).
- Do not commit `*.tfstate`. Commit `.terraform.lock.hcl`.
- Plant misconfiguration 3 (storage key in code) in a local branch only. Never push that branch.
- Do not run `terraform apply` or `terraform destroy` without explicit user approval.
- Do not add paid services: Azure Firewall, VPN gateway, DDoS Protection, Bastion Basic or Standard, paid Defender plans.
- Do not lock an immutability policy.

## Commands

- Format: `terraform fmt -recursive`
- Validate a stack: `terraform -chdir=stacks/<stack> init -backend=false && terraform -chdir=stacks/<stack> validate`
- Scan: `checkov -d .` and `tflint --recursive`
- Hooks: `pre-commit run --all-files`

## Writing style

Write docs in ASD-STE100 Simplified Technical English.
