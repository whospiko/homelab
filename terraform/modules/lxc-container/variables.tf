variable "node_name" {
  description = "Target Proxmox node name"
  type        = string
  default     = "pve1"
}

variable "vm_id" {
  description = "Proxmox LXC container VM ID"
  type        = number

  validation {
    condition     = var.vm_id >= 100 && var.vm_id <= 999999999
    error_message = "vm_id must be a valid Proxmox ID (>= 100)."
  }
}

variable "hostname" {
  description = "Container hostname"
  type        = string
}

variable "description" {
  description = "Container description shown in Proxmox UI"
  type        = string
  default     = ""
}

variable "unprivileged" {
  description = "Run container as unprivileged LXC"
  type        = bool
  default     = true
}

variable "ipv4_address" {
  description = "Static IPv4 address in CIDR notation (e.g. 192.168.100.60/24)"
  type        = string

  validation {
    condition     = can(cidrhost(var.ipv4_address, 0))
    error_message = "ipv4_address must be valid IPv4 CIDR notation."
  }
}

variable "gateway" {
  description = "Default IPv4 gateway"
  type        = string
  default     = "192.168.100.1"
}

variable "network_interface_name" {
  description = "Network interface name inside the container"
  type        = string
  default     = "eth0"
}

variable "bridge" {
  description = "Proxmox network bridge"
  type        = string
  default     = "vmbr0"
}

variable "ssh_keys" {
  description = "List of SSH public keys authorized for root"
  type        = list(string)
}

variable "datastore_id" {
  description = "Proxmox datastore ID for root disk"
  type        = string
  default     = "local-lvm"
}

variable "disk_gb" {
  description = "Root disk size in GB"
  type        = number

  validation {
    condition     = var.disk_gb >= 8
    error_message = "disk_gb must be at least 8 GB."
  }
}

variable "template_file_id" {
  description = "Proxmox LXC template file ID"
  type        = string
  default     = "local:vztmpl/debian-12-standard_12.12-1_amd64.tar.zst"
}

variable "os_type" {
  description = "Container OS type"
  type        = string
  default     = "debian"
}

variable "cores" {
  description = "Allocated CPU cores"
  type        = number

  validation {
    condition     = var.cores >= 1
    error_message = "cores must be at least 1."
  }
}

variable "memory_mb" {
  description = "Dedicated RAM in MB"
  type        = number

  validation {
    condition     = var.memory_mb >= 512
    error_message = "memory_mb must be at least 512 MB."
  }
}

variable "swap_mb" {
  description = "Swap memory in MB"
  type        = number
  default     = 512
}

variable "nesting" {
  description = "Enable LXC nesting feature (required for Docker or k3s)"
  type        = bool
  default     = false
}

variable "keyctl" {
  description = "Enable LXC keyctl feature"
  type        = bool
  default     = false
}
