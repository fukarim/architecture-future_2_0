variable "cloud_id" {
  description = "Yandex Cloud identifier."
  type        = string
}

variable "folder_id" {
  description = "Yandex Cloud folder identifier."
  type        = string
}

variable "project_name" {
  description = "Lowercase project prefix used in cloud resource names."
  type        = string
  default     = "future20"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{2,20}$", var.project_name))
    error_message = "project_name must start with a letter and contain lowercase letters, digits or hyphens."
  }
}

variable "environment" {
  description = "Environment name."
  type        = string
  default     = "demo"
}

variable "zone" {
  description = "Availability zone for this single-zone educational pilot."
  type        = string
  default     = "ru-central1-a"
}

variable "public_subnet_cidr" {
  description = "CIDR of the public subnet with the bastion host."
  type        = string
  default     = "10.20.0.0/24"
}

variable "private_subnet_cidr" {
  description = "CIDR of the private subnet with portal VMs."
  type        = string
  default     = "10.20.10.0/24"
}

variable "admin_cidrs" {
  description = "Administrator public CIDRs allowed to connect to the bastion over SSH."
  type        = list(string)

  validation {
    condition     = length(var.admin_cidrs) > 0 && !contains(var.admin_cidrs, "0.0.0.0/0")
    error_message = "Use one or more trusted /32 or corporate CIDRs; unrestricted SSH is forbidden."
  }
}

variable "ssh_public_key" {
  description = "Public SSH key for the ubuntu user."
  type        = string
}

variable "image_family" {
  description = "Yandex Compute image family."
  type        = string
  default     = "ubuntu-2204-lts"
}

variable "platform_id" {
  description = "Yandex Compute platform."
  type        = string
  default     = "standard-v3"
}

variable "portal_instance_count" {
  description = "Number of portal VMs behind the load balancer."
  type        = number
  default     = 2

  validation {
    condition     = var.portal_instance_count >= 2 && var.portal_instance_count <= 3
    error_message = "Use 2 or 3 VMs for this pilot."
  }
}

variable "portal_cores" {
  description = "vCPU count for each portal VM."
  type        = number
  default     = 2
}

variable "portal_memory_gb" {
  description = "RAM in GB for each portal VM."
  type        = number
  default     = 4
}

variable "core_fraction" {
  description = "Guaranteed vCPU performance percentage."
  type        = number
  default     = 50
}

variable "boot_disk_size_gb" {
  description = "Boot disk size for each portal VM."
  type        = number
  default     = 20
}

variable "data_disk_size_gb" {
  description = "Separate data/log disk size for each portal VM."
  type        = number
  default     = 50
}

variable "disk_type" {
  description = "Network disk type for VM boot disks."
  type        = string
  default     = "network-ssd"
}

variable "data_disk_type" {
  description = "Network disk type for portal data disks. HDD reduces SSD quota usage in the educational environment."
  type        = string
  default     = "network-hdd"
}

variable "application_port" {
  description = "TCP port exposed by the portal application on private VMs."
  type        = number
  default     = 8080
}

variable "preemptible" {
  description = "Use interruptible VMs only for a cheap short-lived demo."
  type        = bool
  default     = false
}
