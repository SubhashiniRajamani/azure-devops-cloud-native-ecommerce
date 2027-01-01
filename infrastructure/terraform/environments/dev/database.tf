# Generate a globally unique server name

resource "random_id" "postgres_suffix" {
  byte_length = 4
}

# Generate a secure database password

resource "random_password" "postgres" {
  length           = 32
  special          = true
  min_upper        = 1
  min_lower        = 1
  min_numeric      = 1
  min_special      = 1
  override_special = "!#%&*+-=?@"
}

# Azure Database for PostgreSQL Flexible Server

resource "azurerm_postgresql_flexible_server" "this" {
  name                = "pg-cloudcart-${random_id.postgres_suffix.hex}"
  resource_group_name = data.azurerm_resource_group.dev.name
  location            = "eastus2"

  version                = "16"
  zone                   = "1"
  administrator_login    = "cloudcartadmin"
  administrator_password = random_password.postgres.result

  sku_name              = "B_Standard_B1ms"
  storage_mb            = 32768
  backup_retention_days = 7

  geo_redundant_backup_enabled = false

  delegated_subnet_id = azurerm_subnet.database.id
  private_dns_zone_id = module.network.postgres_dns_zone_id

  public_network_access_enabled = false

  tags = local.tags

  depends_on = [
    azurerm_private_dns_zone_virtual_network_link.database,
    azurerm_virtual_network_peering.db_to_app
  ]
}

# CloudCart application database

resource "azurerm_postgresql_flexible_server_database" "cloudcart" {
  name      = "cloudcart"
  server_id = azurerm_postgresql_flexible_server.this.id
  charset   = "UTF8"
  collation = "en_US.utf8"
}