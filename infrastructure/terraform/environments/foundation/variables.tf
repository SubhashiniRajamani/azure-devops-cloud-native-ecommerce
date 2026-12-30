
variable "location" {
  description = "Azure region for CloudCart"
  type        = string
  default     = "eastus"
}

variable "project_name" {
  description = "CloudCart project name"
  type        = string
  default     = "cloudcart"
}

variable "acr_name" {
  description = "Globally unique name of the Azure Container Registry"
  type        = string
  default     = "acrcloudcartsh20261230"
}