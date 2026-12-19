# Zero-downtime state migration blocks for refactoring into ../modules/lxc-container.
# Terraform updates state addresses in-place without destroying or recreating running LXCs.

moved {
  from = proxmox_virtual_environment_container.jenkins_controller
  to   = module.jenkins_controller.proxmox_virtual_environment_container.this
}

moved {
  from = proxmox_virtual_environment_container.jenkins_agent_docker
  to   = module.jenkins_agent_docker.proxmox_virtual_environment_container.this
}

# Chained move handles states before OR after the k3s_server -> k3s_apps rename.
moved {
  from = proxmox_virtual_environment_container.k3s_server
  to   = proxmox_virtual_environment_container.k3s_apps
}

moved {
  from = proxmox_virtual_environment_container.k3s_apps
  to   = module.k3s_apps.proxmox_virtual_environment_container.this
}
