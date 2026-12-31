
locals {
  tags = {
    Project     = "CloudCart"
    Environment = "dev"
    ManagedBy   = "Terraform"
  }
}

# Reference existing Terraform-managed resources

data "azurerm_resource_group" "dev" {
  name = "rg-cloudcart-dev"
}

data "azurerm_container_registry" "shared" {
  name                = "acrcloudcartsh20261230"
  resource_group_name = "rg-cloudcart-shared"
}

# Networking

module "network" {
  source = "../../modules/network"

  resource_group_name = data.azurerm_resource_group.dev.name
  location            = data.azurerm_resource_group.dev.location
  tags                = local.tags
}

# Log Analytics Workspace

resource "azurerm_log_analytics_workspace" "this" {
  name                = "law-cloudcart-dev"
  resource_group_name = data.azurerm_resource_group.dev.name
  location            = data.azurerm_resource_group.dev.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

# Managed Identity

resource "azurerm_user_assigned_identity" "aca" {
  name                = "id-cloudcart-aca"
  resource_group_name = data.azurerm_resource_group.dev.name
  location            = data.azurerm_resource_group.dev.location
  tags                = local.tags
}

# Permission to pull images from ACR

resource "azurerm_role_assignment" "acr_pull" {
  scope                            = data.azurerm_container_registry.shared.id
  role_definition_name             = "AcrPull"
  principal_id                     = azurerm_user_assigned_identity.aca.principal_id
  skip_service_principal_aad_check = true
}

# Azure Container Apps Environment

resource "azurerm_container_app_environment" "this" {
  name                       = "cae-cloudcart-dev"
  resource_group_name        = data.azurerm_resource_group.dev.name
  location                   = data.azurerm_resource_group.dev.location
  infrastructure_subnet_id   = module.network.aca_subnet_id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.this.id
  logs_destination           = "log-analytics"

  internal_load_balancer_enabled = false

  workload_profile {
    name                  = "Consumption"
    workload_profile_type = "Consumption"
  }

  tags = local.tags
}
