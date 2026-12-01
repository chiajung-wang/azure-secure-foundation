variable "root_management_group_id" {
  description = "Resource ID of the management group for the assignments."
  type        = string
}

variable "policy_effect" {
  description = "Default effect for all policies in the baseline."
  type        = string
  default     = "Audit"

  validation {
    condition     = contains(["Audit", "Deny", "Disabled"], var.policy_effect)
    error_message = "Use Audit, Deny, or Disabled."
  }
}

variable "effect_overrides" {
  description = "Effect for each policy key that must differ from policy_effect. Step 12 uses this to switch one policy to Deny."
  type        = map(string)
  default     = {}

  validation {
    condition     = alltrue([for e in values(var.effect_overrides) : contains(["Audit", "Deny", "Disabled"], e)])
    error_message = "Use Audit, Deny, or Disabled."
  }
}

variable "allowed_locations" {
  description = "Azure regions where resources are allowed."
  type        = list(string)
  default     = ["eastasia"]
}
