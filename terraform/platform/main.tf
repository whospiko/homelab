# ---------------------------------------------------------
# 1. Jenkins Controller (CT 203)
# ---------------------------------------------------------
module "jenkins_controller" {
  source = "../modules/lxc-container"

  node_name        = var.proxmox_node
  vm_id            = 203
  hostname         = "jenkins-controller"
  description      = "Jenkins Controller - 0 Executors"
  ipv4_address     = "192.168.100.52/24"
  gateway          = var.network_gateway
  bridge           = var.network_bridge
  datastore_id     = var.datastore_id
  template_file_id = var.template_file_id
  ssh_keys         = var.ssh_keys

  cores     = 2
  memory_mb = 4096
  swap_mb   = 512
  disk_gb   = 16
  nesting   = false
}

# ---------------------------------------------------------
# 2. Jenkins Agent Docker (CT 204)
# ---------------------------------------------------------
module "jenkins_agent_docker" {
  source = "../modules/lxc-container"

  node_name        = var.proxmox_node
  vm_id            = 204
  hostname         = "jenkins-agent-docker"
  description      = "Jenkins Agent (Docker host)"
  ipv4_address     = "192.168.100.53/24"
  gateway          = var.network_gateway
  bridge           = var.network_bridge
  datastore_id     = var.datastore_id
  template_file_id = var.template_file_id
  ssh_keys         = var.ssh_keys

  cores     = 2
  memory_mb = 6144
  swap_mb   = 2048
  disk_gb   = 40
  nesting   = true
}

# ---------------------------------------------------------
# 3. k3s Apps (CT 210)
# ---------------------------------------------------------
module "k3s_apps" {
  source = "../modules/lxc-container"

  node_name        = var.proxmox_node
  vm_id            = 210
  hostname         = "k3s-apps"
  description      = "k3s Apps Node"
  ipv4_address     = "192.168.100.60/24"
  gateway          = var.network_gateway
  bridge           = var.network_bridge
  datastore_id     = var.datastore_id
  template_file_id = var.template_file_id
  ssh_keys         = var.ssh_keys

  cores     = 2
  memory_mb = 8192
  swap_mb   = 2048
  disk_gb   = 24
  nesting   = true
}
