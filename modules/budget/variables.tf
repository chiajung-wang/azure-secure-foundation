variable "subscription_id" {
  description = "ID of the subscription that the budget watches."
  type        = string
}

variable "name" {
  description = "Name of the budget."
  type        = string
  default     = "budget-monthly"
}

variable "amount" {
  description = "Monthly budget in the billing currency."
  type        = number
}

variable "start_date" {
  description = "First day of the first budget month, in RFC 3339 format."
  type        = string
  default     = "2026-12-01T00:00:00Z"
}

variable "thresholds" {
  description = "Alert thresholds in percent of the actual cost."
  type        = list(number)
  default     = [50, 80, 100]
}

variable "contact_roles" {
  description = "Subscription roles that get the alerts."
  type        = list(string)
  default     = ["Owner"]
}
