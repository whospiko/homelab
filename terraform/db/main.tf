# ---------------------------------------------------------
# Dedicated Database Management Cluster (k3s + KubeBlocks)
# ---------------------------------------------------------
module "k3s_db" {
  source = "../modules/lxc-container"

  node_name    = var.proxmox_node
  vm_id        = var.db_node_vm_id
  hostname     = "k3s-db"
  description  = "Dedicated k3s + KubeBlocks Database Management Node"
  ipv4_address = var.db_node_ip
  gateway      = var.network_gateway
  ssh_keys     = var.ssh_keys

  cores     = var.db_node_cores
  memory_mb = var.db_node_memory_mb
  swap_mb   = var.db_node_swap_mb
  disk_gb   = var.db_node_disk_gb
  nesting   = true
}
