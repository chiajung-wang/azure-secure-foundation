variable "resource_group_name" {
  description = "Resource group for the identities."
  type        = string
}

variable "location" {
  description = "Azure region."
  type        = string
}

variable "identities" {
  description = "User-assigned managed identities to make, by name, with their purpose. Each workload gets its own identity."
  type        = map(string)
}

variable "tags" {
  description = "Tags for all resources in this module."
  type        = map(string)
  default     = {}
}
