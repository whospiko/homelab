# ---------------------------------------------------------
# 1. Jenkins Controller (CT 203)
# ---------------------------------------------------------
resource "proxmox_virtual_environment_container" "jenkins_controller" {
  description  = "Jenkins Controller - 0 Executors"
  node_name    = "pve1"
  vm_id        = 203
  unprivileged = true

  initialization {
    hostname = "jenkins-controller"
    ip_config {
      ipv4 {
        address = "192.168.100.52/24"
        gateway = "192.168.100.1"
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
    size         = 16
  }

  operating_system {
    template_file_id = "local:vztmpl/debian-12-standard_12.12-1_amd64.tar.zst"
    type             = "debian"
  }

  cpu { cores = 2 }
  memory {
    dedicated = 4096
    swap      = 512
  }
}

# ---------------------------------------------------------
# 2. Jenkins Agent Docker (CT 204)
# ---------------------------------------------------------
resource "proxmox_virtual_environment_container" "jenkins_agent_docker" {
  description  = "Jenkins Agent (Docker host)"
  node_name    = "pve1"
  vm_id        = 204
  unprivileged = true

  initialization {
    hostname = "jenkins-agent-docker"
    ip_config {
      ipv4 {
        address = "192.168.100.53/24"
        gateway = "192.168.100.1"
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
    size         = 40 # Upgraded from 24 GB (+16 GB from Git Forge)
  }

  operating_system {
    template_file_id = "local:vztmpl/debian-12-standard_12.12-1_amd64.tar.zst"
    type             = "debian"
  }

  cpu { cores = 2 }
  memory {
    dedicated = 6144
    swap      = 2048
  }

  features {
    nesting = true
    #keyctl  = true
  }
}

# ---------------------------------------------------------
# 3. k3s Apps (CT 210)
# ---------------------------------------------------------
moved {
  from = proxmox_virtual_environment_container.k3s_server
  to   = proxmox_virtual_environment_container.k3s_apps
}

resource "proxmox_virtual_environment_container" "k3s_apps" {
  description  = "k3s Apps Node"
  node_name    = "pve1"
  vm_id        = 210
  unprivileged = true

  initialization {
    hostname = "k3s-apps"
    ip_config {
      ipv4 {
        address = "192.168.100.60/24"
        gateway = "192.168.100.1"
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
    size         = 24
  }
  operating_system {
    template_file_id = "local:vztmpl/debian-12-standard_12.12-1_amd64.tar.zst"
    type             = "debian"
  }
  cpu {
    cores = 2
  }
  memory {
    dedicated = 8192
    swap      = 2048
  } # 8 GB RAM for k8s

  features { nesting = true }
}
