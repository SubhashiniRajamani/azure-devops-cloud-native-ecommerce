output "aks_cluster_name" {
  value = module.aks.name
}

output "aks_cluster_id" {
  value = module.aks.id
}

output "aks_resource_group" {
  value = module.resource_group.name
}

output "aks_node_resource_group" {
  value = module.aks.node_resource_group
}

output "aks_oidc_issuer_url" {
  value = module.aks.oidc_issuer_url
}

output "aks_vnet_id" {
  value = azurerm_virtual_network.aks.id
}

output "aks_subnet_id" {
  value = azurerm_subnet.aks.id
}

output "acr_login_server" {
  value = data.azurerm_container_registry.shared.login_server
}

output "keyvault_name" {
  value = data.azurerm_key_vault.shared.name
}

output "backend_identity_client_id" {
  value = azurerm_user_assigned_identity.backend.client_id
}

output "backend_identity_principal_id" {
  value = azurerm_user_assigned_identity.backend.principal_id
}

output "tenant_id" {
  value = data.azurerm_client_config.current.tenant_id
}