variable "name" {
  description = "Name of the AKS cluster"
  type        = string
}

variable "resource_group_name" {
  description = "Resource group for AKS"
  type        = string
}

variable "location" {
  description = "Azure deployment region"
  type        = string
}

variable "kubernetes_version" {
  description = "AKS Kubernetes version"
  type        = string
  default     = "1.37.2"
}

variable "vm_size" {
  description = "System node pool VM size"
  type        = string
  default     = "Standard_D4ds_v6"
}

variable "node_count" {
  description = "Number of system pool nodes"
  type        = number
  default     = 2
}

variable "vnet_id" {
  description = "AKS virtual network resource ID"
  type        = string
}

variable "subnet_id" {
  description = "AKS node subnet resource ID"
  type        = string
}

variable "acr_id" {
  description = "Azure Container Registry resource ID"
  type        = string
}

variable "tenant_id" {
  description = "Microsoft Entra tenant ID"
  type        = string
}

variable "operator_object_id" {
  description = "Object ID of the AKS administrator"
  type        = string
}

variable "tags" {
  description = "Azure resource tags"
  type        = map(string)
  default     = {}
}