variable "ssh_keys" {
  description = "List of SSH public keys to authorize on the containers"
  type        = list(string)
}


variable "proxmox_api_token" {
  description = "Proxmox API Token for Terraform"
  type        = string
  sensitive   = true
}
