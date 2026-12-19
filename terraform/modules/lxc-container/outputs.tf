output "vm_id" {
  description = "Proxmox VM ID of the container"
  value       = proxmox_virtual_environment_container.this.vm_id
}

output "hostname" {
  description = "Hostname of the container"
  value       = var.hostname
}

output "ipv4_address" {
  description = "Configured IPv4 CIDR address"
  value       = var.ipv4_address
}

output "ipv4_ip" {
  description = "Container IPv4 address without CIDR mask"
  value       = split("/", var.ipv4_address)[0]
}
