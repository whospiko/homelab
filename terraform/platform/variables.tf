variable "proxmox_endpoint" {
  description = "Proxmox API endpoint URL"
  type        = string
  default     = "https://192.168.100.10:8006/"
}

variable "proxmox_api_token" {
  description = "Proxmox API Token for Terraform"
  type        = string
  sensitive   = true
}

variable "proxmox_node" {
  description = "Target Proxmox node name"
  type        = string
  default     = "pve1"
}

variable "ssh_keys" {
  description = "List of SSH public keys to authorize on the containers"
  type        = list(string)
}

variable "network_gateway" {
  description = "Default IPv4 gateway"
  type        = string
  default     = "192.168.100.1"
}

variable "network_bridge" {
  description = "Proxmox network bridge"
  type        = string
  default     = "vmbr0"
}

variable "datastore_id" {
  description = "Proxmox datastore ID for container root disks"
  type        = string
  default     = "local-lvm"
}

variable "template_file_id" {
  description = "Proxmox LXC template file ID"
  type        = string
  default     = "local:vztmpl/debian-12-standard_12.12-1_amd64.tar.zst"
}
