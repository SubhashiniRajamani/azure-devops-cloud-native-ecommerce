# Database Virtual Network in East US 2

resource "azurerm_virtual_network" "database" {
  name                = "vnet-cloudcart-db-dev"
  resource_group_name = data.azurerm_resource_group.dev.name
  location            = "eastus2"
  address_space       = ["10.21.0.0/16"]

  tags = local.tags
}

# PostgreSQL delegated subnet

resource "azurerm_subnet" "database" {
  name                 = "snet-postgresql"
  resource_group_name  = data.azurerm_resource_group.dev.name
  virtual_network_name = azurerm_virtual_network.database.name
  address_prefixes     = ["10.21.2.0/28"]
  service_endpoints    = ["Microsoft.Storage"]

  delegation {
    name = "postgres-delegation"

    service_delegation {
      name = "Microsoft.DBforPostgreSQL/flexibleServers"

      actions = [
        "Microsoft.Network/virtualNetworks/subnets/join/action"
      ]
    }
  }
}

# Peering from application VNet to database VNet

resource "azurerm_virtual_network_peering" "app_to_db" {
  name                      = "peer-app-to-db"
  resource_group_name       = data.azurerm_resource_group.dev.name
  virtual_network_name      = "vnet-cloudcart-dev"
  remote_virtual_network_id = azurerm_virtual_network.database.id

  allow_virtual_network_access = true
  allow_forwarded_traffic      = false
  allow_gateway_transit        = false
  use_remote_gateways          = false

  depends_on = [module.network]
}

# Peering from database VNet to application VNet

resource "azurerm_virtual_network_peering" "db_to_app" {
  name                      = "peer-db-to-app"
  resource_group_name       = data.azurerm_resource_group.dev.name
  virtual_network_name      = azurerm_virtual_network.database.name
  remote_virtual_network_id = module.network.vnet_id

  allow_virtual_network_access = true
  allow_forwarded_traffic      = false
  allow_gateway_transit        = false
  use_remote_gateways          = false

  depends_on = [
    azurerm_virtual_network_peering.app_to_db
  ]
}

# Link existing Private DNS Zone to database VNet

resource "azurerm_private_dns_zone_virtual_network_link" "database" {
  name                  = "cloudcart-db-eastus2-dns-link"
  resource_group_name   = data.azurerm_resource_group.dev.name
  private_dns_zone_name = "cloudcart.postgres.database.azure.com"
  virtual_network_id    = azurerm_virtual_network.database.id
  registration_enabled  = false

  depends_on = [module.network]
}