variable "vapp_name" {
  description = "Имя vApp"
  type        = string
}

variable "vapp_description" {
  description = "Описание vApp"
  type        = string
  default     = "dev test prod autodeploy"
}

variable "vm_template" {
  type    = string
  default = "OracleLinux9"
}

variable "catalog_name" {
  type    = string
  default = "Public_Template"
}

variable "catalog_org" {
  type    = string
  default = "Public_Distros"
}

variable "bus_type" {
  type    = string
  default = "paravirtual"
}

variable "bus_number" {
  type    = number
  default = 0
}

variable "unit_number" {
  type    = number
  default = 0
}

variable "iops" {
  type    = number
  default = 0
}

variable "admin_passwd" {
  type    = string
  default = "1ezcajas11"
}

variable "auto_generate_password" {
  type    = bool
  default = false
}

variable "vm_storage_profile" {
  type    = string
  default = "SSD 01"
}

variable "edge_gateway_name" {
  type    = string
  default = "terraform_test-edge" # заменить для prod
}

variable "vm_name_prefixes" {
  type    = list(string)
  default = ["dev", "test", ""]
}

variable "vm_cpu_prod" {
  description = "Number of CPUs for the production virtual machine"
  type        = number
  default     = 14
}

variable "vm_ram_prod" {
  description = "Amount of RAM in GB for the production virtual machine"
  type        = number
  default     = 28
}

variable "internal_disk_size_prod" {
  description = "Size of the internal disk in GB for production VM"
  type        = number
  default     = 80
}

variable "vm_cpu_nonprod" {
  description = "Number of CPUs for non-production virtual machines"
  type        = number
  default     = 8
}

variable "vm_ram_nonprod" {
  description = "Amount of RAM in GB for non-production virtual machines"
  type        = number
  default     = 18
}

variable "internal_disk_size_nonprod" {
  description = "Size of the internal disk in GB for non-production VMs"
  type        = number
  default     = 80
}

variable "network_cidr" {
  description = "CIDR блок для сети vApp (например, 172.16.31.0/24)"
  type        = string
}

variable "snat_translated_address" {
  description = "Translated address для SNAT"
  type        = string
  default     = "46.243.181.111" # заменить для prod
}
