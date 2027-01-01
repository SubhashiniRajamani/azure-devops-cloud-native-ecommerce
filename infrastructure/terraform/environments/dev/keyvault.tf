# Current Azure identity

data "azurerm_client_config" "current" {}

# Azure Key Vault

resource "azurerm_key_vault" "this" {
  name                = "kv-cloudcart-${random_id.postgres_suffix.hex}"
  location            = data.azurerm_resource_group.dev.location
  resource_group_name = data.azurerm_resource_group.dev.name
  tenant_id           = data.azurerm_client_config.current.tenant_id

  sku_name = "standard"

  rbac_authorization_enabled = true
  soft_delete_retention_days = 7
  purge_protection_enabled   = false

  public_network_access_enabled = true

  tags = local.tags
}

# Permission for current Terraform operator

resource "azurerm_role_assignment" "keyvault_operator" {
  scope                = azurerm_key_vault.this.id
  role_definition_name = "Key Vault Secrets Officer"
  principal_id         = data.azurerm_client_config.current.object_id
}

# Permission for Container Apps managed identity

resource "azurerm_role_assignment" "keyvault_aca" {
  scope                = azurerm_key_vault.this.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_user_assigned_identity.aca.principal_id
}

# Key Vault outputs

output "keyvault_name" {
  value = azurerm_key_vault.this.name
}

output "keyvault_uri" {
  value = azurerm_key_vault.this.vault_uri
}

output "keyvault_id" {
  value = azurerm_key_vault.this.id
}