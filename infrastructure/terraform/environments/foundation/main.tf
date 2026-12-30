
# Common tags
locals {
  common_tags = {
    Project   = "CloudCart"
    ManagedBy = "Terraform"
    Purpose   = "DevOps-Portfolio"
  }
}

# Shared resource group
module "shared_resource_group" {
  source = "../../modules/resource-group"

  name     = "rg-${var.project_name}-shared"
  location = var.location

  tags = merge(local.common_tags, {
    Environment = "shared"
  })
}

# Development resource group
module "dev_resource_group" {
  source = "../../modules/resource-group"

  name     = "rg-${var.project_name}-dev"
  location = var.location

  tags = merge(local.common_tags, {
    Environment = "dev"
  })
}

# Azure Container Registry
module "acr" {
  source = "../../modules/acr"

  name                = var.acr_name
  resource_group_name = module.shared_resource_group.name
  location            = module.shared_resource_group.location
  sku                 = "Basic"

  tags = merge(local.common_tags, {
    Environment = "shared"
  })
}
