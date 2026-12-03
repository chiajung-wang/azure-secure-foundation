variable "name_prefix" {
  description = "Prefix for the alert names, for example the subscription name."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group for the alert rules. It must be in the same subscription as the scope."
  type        = string
}

variable "subscription_id" {
  description = "Subscription that the alerts watch."
  type        = string
}

variable "tags" {
  description = "Tags for the alert rules."
  type        = map(string)
  default     = {}
}
