# ---------------------------------------------------------
# Dedicated Database Management Cluster (k3s + KubeBlocks)
# ---------------------------------------------------------
resource "proxmox_virtual_environment_container" "k3s_db" {
  description  = "Dedicated k3s + KubeBlocks Database Management Node"
  node_name    = var.proxmox_node
  vm_id        = var.db_node_vm_id
  unprivileged = true

  initialization {
    hostname = "k3s-db"
    ip_config {
      ipv4 {
        address = var.db_node_ip
        gateway = var.network_gateway
      }
    }
    user_account {
      keys = var.ssh_keys
    }
  }

  network_interface {
    name   = "eth0"
    bridge = "vmbr0"
  }

  disk {
    datastore_id = "local-lvm"
    size         = var.db_node_disk_gb
  }

  operating_system {
    template_file_id = "local:vztmpl/debian-12-standard_12.12-1_amd64.tar.zst"
    type             = "debian"
  }

  cpu {
    cores = var.db_node_cores
  }

  memory {
    dedicated = var.db_node_memory_mb
    swap      = var.db_node_swap_mb
  }

  # Required for running k3s + containerd inside an unprivileged LXC
  features {
    nesting = true
  }
}

output "k3s_db_vm_id" {
  description = "Proxmox VM ID of the KubeBlocks database node"
  value       = proxmox_virtual_environment_container.k3s_db.vm_id
}

output "k3s_db_ip" {
  description = "Assigned IPv4 CIDR of the KubeBlocks database node"
  value       = var.db_node_ip
}
