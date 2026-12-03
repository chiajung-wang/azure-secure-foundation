output "alert_ids" {
  description = "IDs of all activity log alerts in this module."
  value = concat(
    [for a in azurerm_monitor_activity_log_alert.operation : a.id],
    [azurerm_monitor_activity_log_alert.service_health.id],
  )
}
