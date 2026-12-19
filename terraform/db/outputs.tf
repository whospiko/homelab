output "k3s_db_vm_id" {
  description = "Proxmox VM ID of the KubeBlocks database node"
  value       = module.k3s_db.vm_id
}

output "k3s_db_ip" {
  description = "Assigned IPv4 CIDR of the KubeBlocks database node"
  value       = module.k3s_db.ipv4_address
}

output "db_node" {
  description = "Summary of the KubeBlocks database LXC container"
  value = {
    vm_id = module.k3s_db.vm_id
    ip    = module.k3s_db.ipv4_ip
  }
}
