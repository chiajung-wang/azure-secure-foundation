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
  description = "Default effect for the policy baseline. Step 12 started with Audit. Step 13 sets Deny."
  type        = string
  default     = "Deny"
}

variable "policy_effect_overrides" {
  description = "Effect for each policy key that must differ from policy_effect."
  type        = map(string)
  default = {
    # The main Key Vault needs public network access with a firewall (DEC-017).
    kv-no-public-net = "Audit"
  }
}
