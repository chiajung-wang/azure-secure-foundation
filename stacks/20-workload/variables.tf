variable "workload_subscription_id" {
  description = "ID of the subscription for the workload. In this lab it is sub-management (DEC-001)."
  type        = string
}

variable "location" {
  description = "Azure region. It must match the Sentinel workspace region."
  type        = string
  default     = "eastasia"
}

variable "resource_group_name" {
  description = "Workload resource group. The 10-platform stack makes it (DEC-014)."
  type        = string
  default     = "rg-notes-workload"
}

variable "tags" {
  description = "Tags for all resources in this stack."
  type        = map(string)
  default = {
    project  = "azure-secure-foundation"
    stack    = "20-workload"
    workload = "notes-api"
  }
}

variable "enable_nat_gateway" {
  description = "If true, add a NAT gateway for package installs. It costs about USD 0.045 an hour. Turn it off after the install."
  type        = bool
  default     = false
}
