variable "name" {
  description = "Name of the storage account. It must be globally unique."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group for the storage account."
  type        = string
}

variable "location" {
  description = "Azure region."
  type        = string
}

variable "cmk_identity_id" {
  description = "Resource ID of the user-assigned identity that reads the CMK."
  type        = string
}

variable "cmk_key_versionless_id" {
  description = "Data-plane ID of the CMK with no version."
  type        = string
}

variable "containers" {
  description = "Private containers to make."
  type        = list(string)
  default     = ["notes"]
}

variable "pe_subnet_id" {
  description = "Resource ID of the subnet for the private endpoint."
  type        = string
}

variable "private_dns_zone_id" {
  description = "Resource ID of the privatelink.blob.core.windows.net zone."
  type        = string
}

variable "workspace_id" {
  description = "Resource ID of the central Log Analytics workspace."
  type        = string
}

variable "tags" {
  description = "Tags for all resources in this module."
  type        = map(string)
  default     = {}
}
