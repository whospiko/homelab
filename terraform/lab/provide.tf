terraform {
  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      version = ">= 0.60.0"
    }
  }
}

provider "proxmox" {
  endpoint  = "https://192.168.100.10:8006/"
  api_token = var.proxmox_api_token
  insecure  = true
}
