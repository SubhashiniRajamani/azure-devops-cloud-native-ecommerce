# Store PostgreSQL password in Azure Key Vault

resource "azurerm_key_vault_secret" "postgres_password" {
  name         = "postgres-password"
  value        = random_password.postgres.result
  key_vault_id = azurerm_key_vault.this.id
  content_type = "PostgreSQL database password"

  tags = local.tags

  depends_on = [
    azurerm_role_assignment.keyvault_operator
  ]
}

# Output the secret URI, not the password

output "postgres_password_secret_uri" {
  value = azurerm_key_vault_secret.postgres_password.versionless_id
}