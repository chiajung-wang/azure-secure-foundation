variable "name" {
  description = "Name of the VM."
  type        = string
  default     = "vm-notes"
}

variable "resource_group_name" {
  description = "Resource group for the VM."
  type        = string
}

variable "location" {
  description = "Azure region."
  type        = string
}

variable "size" {
  description = "VM size. The B-series v2 families have no quota in sub-management, so the lab uses Dalv6 (DEC-018)."
  type        = string
  default     = "Standard_D2als_v6"
}

variable "disk_controller_type" {
  description = "Disk controller type. v6 sizes such as Standard_D2als_v6 support NVMe only."
  type        = string
  default     = "NVMe"
}

variable "subnet_id" {
  description = "Resource ID of the subnet for the network interface."
  type        = string
}

variable "admin_username" {
  description = "Admin user name on the VM."
  type        = string
  default     = "azureuser"
}

variable "ssh_public_key" {
  description = "SSH public key for the admin user. Password authentication is off."
  type        = string
}

variable "identity_ids" {
  description = "Resource IDs of the user-assigned identities to attach."
  type        = list(string)
}

variable "custom_data" {
  description = "cloud-init content. The module encodes it in base64."
  type        = string
  sensitive   = true
}

variable "encryption_at_host_enabled" {
  description = "If true, encrypt the temp disk and caches on the host. The subscription must register EncryptionAtHost."
  type        = bool
  default     = true
}

variable "tags" {
  description = "Tags for all resources in this module."
  type        = map(string)
  default     = {}
}
