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

variable "logging_subscription_id" {
  description = "ID of sub-logging. It holds the Sentinel workspace."
  type        = string
}

variable "my_public_ip" {
  description = "Public IPv4 address of the machine that runs Terraform. The Key Vault firewall allows it. Do not commit it."
  type        = string
}

variable "workspace_name" {
  description = "Name of the Sentinel workspace in sub-logging."
  type        = string
  default     = "log-asf-sentinel"
}

variable "workspace_resource_group_name" {
  description = "Resource group of the Sentinel workspace."
  type        = string
  default     = "rg-logging"
}

variable "admin_group_name" {
  description = "Entra group that manages Key Vault keys and secrets with Terraform."
  type        = string
  default     = "grp-platform-admins"
}

variable "ssh_public_key_path" {
  description = "Path to the SSH public key for vm-notes. Tests use Run Command, not SSH."
  type        = string
  default     = "~/.ssh/asf_vm_ed25519.pub"
}
