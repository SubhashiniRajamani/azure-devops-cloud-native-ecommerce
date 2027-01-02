variable "location" {
  description = "AKS deployment region"
  type        = string
  default     = "eastus2"
}

variable "resource_group_name" {
  description = "Dedicated AKS resource group"
  type        = string
  default     = "rg-cloudcart-aks"
}

variable "cluster_name" {
  description = "CloudCart AKS cluster name"
  type        = string
  default     = "aks-cloudcart-dev"
}

variable "kubernetes_version" {
  description = "Kubernetes version"
  type        = string
  default     = "1.37.2"
}

variable "vm_size" {
  description = "AKS node VM size"
  type        = string
  default     = "Standard_D4ds_v6"
}

variable "node_count" {
  description = "Number of AKS system nodes"
  type        = number
  default     = 2
}

variable "acr_name" {
  description = "Existing Azure Container Registry"
  type        = string
  default     = "acrcloudcartsh20261230"
}

variable "keyvault_name" {
  description = "Existing Azure Key Vault"
  type        = string
  default     = "kv-cloudcart-aee96c04"
}