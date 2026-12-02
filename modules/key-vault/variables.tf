variable "name" {
  description = "Name of the Key Vault. It must be globally unique."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group for the Key Vault."
  type        = string
}

variable "location" {
  description = "Azure region."
  type        = string
}

variable "tenant_id" {
  description = "Entra ID tenant ID."
  type        = string
}

variable "allowed_ip_addresses" {
  description = "Public IPv4 addresses that can reach the Key Vault data plane. Use the IP of the machine that runs Terraform."
  type        = list(string)
}

variable "admin_principal_id" {
  description = "Object ID of the group that manages keys and secrets with Terraform."
  type        = string
}

variable "pe_subnet_id" {
  description = "Resource ID of the subnet for the private endpoint."
  type        = string
}

variable "private_dns_zone_id" {
  description = "Resource ID of the privatelink.vaultcore.azure.net zone."
  type        = string
}

variable "workspace_id" {
  description = "Resource ID of the central Log Analytics workspace."
  type        = string
}

variable "cmk_name" {
  description = "Name of the customer-managed key."
  type        = string
  default     = "cmk-notes"
}

variable "secrets" {
  description = "Secrets to store, by name. Each value is a JSON string."
  type        = map(string)
  sensitive   = true
}

variable "tags" {
  description = "Tags for all resources in this module."
  type        = map(string)
  default     = {}
}
