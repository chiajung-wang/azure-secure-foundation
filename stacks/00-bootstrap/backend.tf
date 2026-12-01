terraform {
  backend "azurerm" {
    resource_group_name  = "rg-tfstate"
    storage_account_name = "sttfstate4dk8lc"
    container_name       = "tfstate"
    key                  = "00-bootstrap.tfstate"
    use_azuread_auth     = true
  }
}
