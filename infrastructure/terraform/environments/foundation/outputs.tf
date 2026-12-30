
output "shared_resource_group_name" {
  description = "Shared resource group name"
  value       = module.shared_resource_group.name
}

output "dev_resource_group_name" {
  description = "Development resource group name"
  value       = module.dev_resource_group.name
}

output "location" {
  description = "Azure deployment region"
  value       = var.location
}

output "acr_name" {
  description = "Azure Container Registry name"
  value       = module.acr.name
}

output "acr_login_server" {
  description = "Azure Container Registry login server"
  value       = module.acr.login_server
}

output "acr_id" {
  description = "Azure Container Registry resource ID"
  value       = module.acr.id
}
