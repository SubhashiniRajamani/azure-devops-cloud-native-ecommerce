
output "shared_resource_group_name" {
  value = module.shared_resource_group.name
}

output "dev_resource_group_name" {
  value = module.dev_resource_group.name
}

output "location" {
  value = var.location
}
