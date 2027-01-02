
# Common resource tags

locals {
  tags = {
    Project     = "CloudCart"
    Environment = "dev"
    ManagedBy   = "Terraform"
    Purpose     = "AKS-Portfolio"
  }
}

# Current Azure identity

data "azurerm_client_config" "current" {}

# Reference existing Azure Container Registry

data "azurerm_container_registry" "shared" {
  name                = var.acr_name
  resource_group_name = "rg-cloudcart-shared"
}

# Reference existing database virtual network

data "azurerm_virtual_network" "database" {
  name                = "vnet-cloudcart-db-dev"
  resource_group_name = "rg-cloudcart-dev"
}

# Reference existing PostgreSQL DNS zone

data "azurerm_private_dns_zone" "postgres" {
  name                = "cloudcart.postgres.database.azure.com"
  resource_group_name = "rg-cloudcart-dev"
}

# Reference existing Azure Key Vault

data "azurerm_key_vault" "shared" {
  name                = var.keyvault_name
  resource_group_name = "rg-cloudcart-dev"
}

# Create AKS resource group using reusable module

module "resource_group" {
  source = "../../modules/resource-group"

  name     = var.resource_group_name
  location = var.location
  tags     = local.tags
}

# Create dedicated AKS virtual network

resource "azurerm_virtual_network" "aks" {
  name                = "vnet-cloudcart-aks"
  location            = module.resource_group.location
  resource_group_name = module.resource_group.name
  address_space       = ["10.22.0.0/16"]

  tags = local.tags
}

# Create AKS node subnet

resource "azurerm_subnet" "aks" {
  name                 = "snet-aks"
  resource_group_name  = module.resource_group.name
  virtual_network_name = azurerm_virtual_network.aks.name
  address_prefixes     = ["10.22.0.0/24"]
}

# VNet peering: AKS to PostgreSQL

resource "azurerm_virtual_network_peering" "aks_to_db" {
  name                      = "peer-aks-to-db"
  resource_group_name       = module.resource_group.name
  virtual_network_name      = azurerm_virtual_network.aks.name
  remote_virtual_network_id = data.azurerm_virtual_network.database.id

  allow_virtual_network_access = true
  allow_forwarded_traffic      = false
  allow_gateway_transit        = false
  use_remote_gateways          = false
}

# VNet peering: PostgreSQL to AKS

resource "azurerm_virtual_network_peering" "db_to_aks" {
  name                      = "peer-db-to-aks"
  resource_group_name       = data.azurerm_virtual_network.database.resource_group_name
  virtual_network_name      = data.azurerm_virtual_network.database.name
  remote_virtual_network_id = azurerm_virtual_network.aks.id

  allow_virtual_network_access = true
  allow_forwarded_traffic      = false
  allow_gateway_transit        = false
  use_remote_gateways          = false

  depends_on = [
    azurerm_virtual_network_peering.aks_to_db
  ]
}

# Link existing PostgreSQL private DNS zone to AKS VNet

resource "azurerm_private_dns_zone_virtual_network_link" "aks" {
  name                  = "cloudcart-aks-dns-link"
  resource_group_name   = data.azurerm_private_dns_zone.postgres.resource_group_name
  private_dns_zone_name = data.azurerm_private_dns_zone.postgres.name
  virtual_network_id    = azurerm_virtual_network.aks.id
  registration_enabled  = false

  tags = local.tags
}

# Deploy reusable AKS module

module "aks" {
  source = "../../modules/aks"

  name                = var.cluster_name
  resource_group_name = module.resource_group.name
  location            = module.resource_group.location

  kubernetes_version = var.kubernetes_version
  vm_size            = var.vm_size
  node_count         = var.node_count

  vnet_id   = azurerm_virtual_network.aks.id
  subnet_id = azurerm_subnet.aks.id
  acr_id    = data.azurerm_container_registry.shared.id

  tenant_id          = data.azurerm_client_config.current.tenant_id
  operator_object_id = data.azurerm_client_config.current.object_id

  tags = local.tags
}

# Dedicated workload identity for CloudCart backend

resource "azurerm_user_assigned_identity" "backend" {
  name                = "id-cloudcart-aks-backend"
  location            = module.resource_group.location
  resource_group_name = module.resource_group.name

  tags = local.tags
}

# Federated credential for Kubernetes ServiceAccount

resource "azurerm_federated_identity_credential" "backend" {
  name                      = "fic-cloudcart-backend"
  user_assigned_identity_id = azurerm_user_assigned_identity.backend.id

  audience = ["api://AzureADTokenExchange"]

  issuer  = module.aks.oidc_issuer_url
  subject = "system:serviceaccount:cloudcart:cloudcart-backend"
}

# Allow backend workload to retrieve Key Vault secrets

resource "azurerm_role_assignment" "backend_keyvault" {
  scope                            = data.azurerm_key_vault.shared.id
  role_definition_name             = "Key Vault Secrets User"
  principal_id                     = azurerm_user_assigned_identity.backend.principal_id
  skip_service_principal_aad_check = true
}
