variable "management_subscription_id" {
  description = "ID of sub-management. It holds the Terraform state."
  type        = string
}

variable "location" {
  description = "Azure region. It must match the Sentinel workspace region."
  type        = string
  default     = "eastasia"
}

variable "tags" {
  description = "Tags for all resources in this stack."
  type        = map(string)
  default = {
    project = "azure-secure-foundation"
    stack   = "00-bootstrap"
  }
}
