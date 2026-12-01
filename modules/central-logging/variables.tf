variable "resource_group_name" {
  description = "Resource group for the archive storage account. It is in sub-logging."
  type        = string
}

variable "location" {
  description = "Azure region. It must match the workspace region."
  type        = string
}

variable "workspace_id" {
  description = "Resource ID of the central Log Analytics workspace."
  type        = string
}

variable "subscription_ids" {
  description = "Subscriptions that send their activity log to the central logs, by name."
  type        = map(string)
}

variable "blob_log_storage_ids" {
  description = "Other storage accounts that send blob logs to the workspace, by name."
  type        = map(string)
  default     = {}
}

variable "immutability_days" {
  description = "Days that a blob in the archive cannot change. The lab uses 1 day."
  type        = number
  default     = 1
}

variable "tags" {
  description = "Tags for all resources in this module."
  type        = map(string)
  default     = {}
}
