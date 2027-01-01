# Docker image tag published by GitHub Actions

locals {
  cloudcart_image_tag = "0ddbcbe846f2fa74cdf74630c40aa348d5f7f5fa"
}

# Backend Container App

resource "azurerm_container_app" "backend" {
  name                         = "backend"
  container_app_environment_id = azurerm_container_app_environment.this.id
  resource_group_name          = data.azurerm_resource_group.dev.name

  revision_mode         = "Single"
  workload_profile_name = "Consumption"

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.aca.id]
  }

  registry {
    server   = data.azurerm_container_registry.shared.login_server
    identity = azurerm_user_assigned_identity.aca.id
  }

  # Reference PostgreSQL password from Azure Key Vault

  secret {
    name                = "postgres-password"
    identity            = azurerm_user_assigned_identity.aca.id
    key_vault_secret_id = azurerm_key_vault_secret.postgres_password.versionless_id
  }

  template {
    min_replicas = 1
    max_replicas = 2

    container {
      name   = "backend"
      image  = "${data.azurerm_container_registry.shared.login_server}/cloudcart-backend:${local.cloudcart_image_tag}"
      cpu    = 0.25
      memory = "0.5Gi"

      env {
        name  = "DB_HOST"
        value = azurerm_postgresql_flexible_server.this.fqdn
      }

      env {
        name  = "DB_PORT"
        value = "5432"
      }

      env {
        name  = "DB_NAME"
        value = azurerm_postgresql_flexible_server_database.cloudcart.name
      }

      env {
        name  = "DB_USER"
        value = "cloudcartadmin"
      }

      env {
        name        = "DB_PASSWORD"
        secret_name = "postgres-password"
      }

      env {
        name  = "PGSSLMODE"
        value = "require"
      }

      liveness_probe {
        transport = "HTTP"
        port      = 8000
        path      = "/health"
      }

      readiness_probe {
        transport = "HTTP"
        port      = 8000
        path      = "/ready"
      }
    }
  }

  ingress {
    external_enabled           = false
    target_port                = 8000
    transport                  = "http"
    allow_insecure_connections = true

    traffic_weight {
      latest_revision = true
      percentage      = 100
    }
  }

  tags = local.tags

  depends_on = [
    azurerm_role_assignment.acr_pull,
    azurerm_role_assignment.keyvault_aca
  ]
}

# Frontend Container App

resource "azurerm_container_app" "frontend" {
  name                         = "frontend"
  container_app_environment_id = azurerm_container_app_environment.this.id
  resource_group_name          = data.azurerm_resource_group.dev.name

  revision_mode         = "Single"
  workload_profile_name = "Consumption"

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.aca.id]
  }

  registry {
    server   = data.azurerm_container_registry.shared.login_server
    identity = azurerm_user_assigned_identity.aca.id
  }

  template {
    min_replicas = 1
    max_replicas = 2

    container {
      name   = "frontend"
      image  = "${data.azurerm_container_registry.shared.login_server}/cloudcart-frontend:${local.cloudcart_image_tag}"
      cpu    = 0.25
      memory = "0.5Gi"

      env {
        name  = "BACKEND_UPSTREAM"
        value = azurerm_container_app.backend.name
      }

      liveness_probe {
        transport = "HTTP"
        port      = 80
        path      = "/healthz"
      }

      readiness_probe {
        transport = "HTTP"
        port      = 80
        path      = "/healthz"
      }
    }
  }

  ingress {
    external_enabled           = true
    target_port                = 80
    transport                  = "http"
    allow_insecure_connections = false

    traffic_weight {
      latest_revision = true
      percentage      = 100
    }
  }
  lifecycle {
    ignore_changes = [
      template[0].container[0].image
    ]
  }
  tags = local.tags
}

# Application outputs

output "frontend_url" {
  value = "https://${azurerm_container_app.frontend.ingress[0].fqdn}"
}

output "backend_fqdn" {
  value = azurerm_container_app.backend.ingress[0].fqdn
}