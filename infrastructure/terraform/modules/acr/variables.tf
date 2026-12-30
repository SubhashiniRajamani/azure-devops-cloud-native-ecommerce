
variable "name" {
  description = "Azure Container Registry name"
  type        = string
}

variable "resource_group_name" {
  description = "Resource group for the registry"
  type        = string
}

variable "location" {
  description = "Azure deployment region"
  type        = string
}

variable "sku" {
  description = "Container Registry pricing tier"
  type        = string
  default     = "Basic"
}

variable "tags" {
  description = "Resource tags"
  type        = map(string)
  default     = {}
}
