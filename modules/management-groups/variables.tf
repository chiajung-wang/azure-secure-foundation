variable "root_name" {
  description = "ID of the root management group for this project."
  type        = string
  default     = "mg-asf"
}

variable "root_display_name" {
  description = "Display name of the root management group."
  type        = string
  default     = "Azure Secure Foundation"
}

variable "platform_subscription_ids" {
  description = "IDs of the subscriptions that go under mg-platform."
  type        = list(string)
}

variable "workload_subscription_ids" {
  description = "IDs of the subscriptions that go under mg-workloads. Empty in this lab (DEC-001)."
  type        = list(string)
  default     = []
}
