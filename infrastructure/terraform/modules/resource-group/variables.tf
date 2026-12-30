
variable "name" {
  description = "Name of the resource group"
  type        = string
}

variable "location" {
  description = "Azure deployment region"
  type        = string
}

variable "tags" {
  description = "Tags assigned to the resource group"
  type        = map(string)
  default     = {}
}
