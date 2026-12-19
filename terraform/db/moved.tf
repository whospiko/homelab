# Zero-downtime state migration block for refactoring into ../modules/lxc-container.
# Terraform updates the state address in-place without destroying or recreating CT 220.

moved {
  from = proxmox_virtual_environment_container.k3s_db
  to   = module.k3s_db.proxmox_virtual_environment_container.this
}
