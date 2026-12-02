provider "azurerm" {
  features {
    key_vault {
      # Purge protection blocks a purge, so Terraform must not try one.
      purge_soft_delete_on_destroy    = false
      recover_soft_deleted_key_vaults = false
    }

    storage {
      # The app storage account has no public network access.
      data_plane_available = false
    }
  }
  subscription_id     = var.workload_subscription_id
  storage_use_azuread = true
}

provider "azurerm" {
  alias = "logging"
  features {}
  subscription_id = var.logging_subscription_id
}

provider "azuread" {}
