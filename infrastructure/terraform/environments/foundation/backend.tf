
terraform {
  backend "azurerm" {
    resource_group_name  = "rg-cloudcart-tfstate"
    storage_account_name = "stcloudcarttfstate2026"
    container_name       = "tfstate"
    key                  = "foundation.tfstate"

    use_azuread_auth = true
    use_cli          = true
  }
}
