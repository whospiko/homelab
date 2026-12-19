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
  description = "List of SSH public keys to authorize on the container"
  type        = list(string)
}

variable "db_node_vm_id" {
  description = "Proxmox LXC VM ID for the KubeBlocks k3s database node"
  type        = number
  default     = 220
}

variable "db_node_ip" {
  description = "Static IPv4/CIDR for the KubeBlocks k3s database node"
  type        = string
  default     = "192.168.100.70/24"
}

variable "network_gateway" {
  description = "Default IPv4 gateway"
  type        = string
  default     = "192.168.100.1"
}

variable "db_node_cores" {
  description = "CPU cores allocated to the KubeBlocks database node"
  type        = number
  default     = 2
}

variable "db_node_memory_mb" {
  description = "Dedicated RAM (MB) allocated to the KubeBlocks database node"
  type        = number
  default     = 8192
}

variable "db_node_swap_mb" {
  description = "Swap (MB) allocated to the KubeBlocks database node"
  type        = number
  default     = 2048
}

variable "db_node_disk_gb" {
  description = "Root/storage disk size (GB) for k3s local-path PVs and container images"
  type        = number
  default     = 32
}
