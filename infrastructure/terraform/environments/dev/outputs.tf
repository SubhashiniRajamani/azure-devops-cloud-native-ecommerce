
output "container_app_environment_id" {
  value = azurerm_container_app_environment.this.id
}

output "container_app_environment_name" {
  value = azurerm_container_app_environment.this.name
}

output "managed_identity_id" {
  value = azurerm_user_assigned_identity.aca.id
}

output "acr_login_server" {
  value = data.azurerm_container_registry.shared.login_server
}

output "postgres_subnet_id" {
  value = azurerm_subnet.database.id
}

output "postgres_server_name" {
  value = azurerm_postgresql_flexible_server.this.name
}

output "postgres_fqdn" {
  value = azurerm_postgresql_flexible_server.this.fqdn
}

output "postgres_database_name" {
  value = azurerm_postgresql_flexible_server_database.cloudcart.name
}

output "database_vnet_id" {
  value = azurerm_virtual_network.database.id
}

output "postgres_location" {
  value = azurerm_postgresql_flexible_server.this.location
}