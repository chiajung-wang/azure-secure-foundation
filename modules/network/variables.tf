variable "resource_group_name" {
  description = "Resource group for the network."
  type        = string
}

variable "location" {
  description = "Azure region."
  type        = string
}

variable "vnet_name" {
  description = "Name of the virtual network."
  type        = string
  default     = "vnet-workload"
}

variable "address_space" {
  description = "Address space of the virtual network."
  type        = string
  default     = "10.20.0.0/24"
}

variable "app_subnet_prefix" {
  description = "Address prefix of snet-app. The VM uses it."
  type        = string
  default     = "10.20.0.0/27"
}

variable "pe_subnet_prefix" {
  description = "Address prefix of snet-pe. The private endpoints use it."
  type        = string
  default     = "10.20.0.32/27"
}

variable "enable_nat_gateway" {
  description = "If true, add a NAT gateway on snet-app and allow outbound HTTPS to the internet. It costs about USD 0.045 an hour."
  type        = bool
  default     = false
}

variable "private_dns_zones" {
  description = "Private DNS zones for the private endpoints, by short name."
  type        = map(string)
  default = {
    blob     = "privatelink.blob.core.windows.net"
    keyvault = "privatelink.vaultcore.azure.net"
  }
}

variable "tags" {
  description = "Tags for all resources in this module."
  type        = map(string)
  default     = {}
}
