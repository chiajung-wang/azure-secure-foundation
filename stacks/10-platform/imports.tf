# Step 2 made these budgets with the Azure CLI. Terraform now manages them.
import {
  for_each = var.budgets
  to       = module.budget[each.key].azurerm_consumption_budget_subscription.this
  id       = "/subscriptions/${local.subscription_ids[each.key]}/providers/Microsoft.Consumption/budgets/budget-monthly"
}
