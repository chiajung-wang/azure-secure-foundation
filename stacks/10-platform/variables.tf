variable "management_subscription_id" {
  description = "ID of sub-management. It holds the Terraform state and, in this lab, the workload (DEC-001)."
  type        = string
}

variable "logging_subscription_id" {
  description = "ID of sub-logging. It holds the Sentinel workspace."
  type        = string
}

variable "workload_subscription_id" {
  description = "ID of the subscription for the workload. In this lab it is the same as management_subscription_id (DEC-001)."
  type        = string
}

variable "budgets" {
  description = "Monthly budget amount for each subscription, by subscription name."
  type        = map(number)
  default = {
    sub-logging    = 10
    sub-management = 25 # USD 5 for state plus USD 20 for the workload (DEC-001)
  }
}

variable "location" {
  description = "Azure region. It must match the Sentinel workspace region."
  type        = string
  default     = "eastasia"
}

variable "workspace_name" {
  description = "Name of the existing Sentinel workspace in sub-logging."
  type        = string
  default     = "log-asf-sentinel"
}

variable "workspace_resource_group_name" {
  description = "Resource group of the Sentinel workspace and the log archive."
  type        = string
  default     = "rg-logging"
}

variable "state_storage_account_name" {
  description = "Name of the Terraform state storage account in rg-tfstate."
  type        = string
}

variable "tags" {
  description = "Tags for all resources in this stack."
  type        = map(string)
  default = {
    project = "azure-secure-foundation"
    stack   = "10-platform"
  }
}

variable "policy_effect" {
  description = "Default effect for the policy baseline. Start with Audit. Step 12 moves to Deny."
  type        = string
  default     = "Audit"
}

variable "policy_effect_overrides" {
  description = "Effect for each policy key that must differ from policy_effect."
  type        = map(string)
  # Step 12: each policy moves to Deny after its misconfiguration is fixed.
  default = {
    st-no-public     = "Deny" # MC-01
    st-no-shared-key = "Deny" # MC-03
    nic-no-public-ip = "Deny" # MC-04
    kv-purge-protect = "Deny" # MC-05. kv-no-public-net stays Audit (DEC-017).
  }
}
