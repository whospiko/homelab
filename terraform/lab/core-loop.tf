# ---------------------------------------------------------
# 1. Gitea / Git Forge (CT 202)
# ---------------------------------------------------------
resource "proxmox_virtual_environment_container" "git_forge" {
  description = "Gitea Git Forge"
  node_name   = "pve1"
  vm_id       = 202
  unprivileged = true

  initialization {
    hostname = "git-forge"
    ip_config {
      ipv4 {
        address = "192.168.100.51/24"
        gateway = "192.168.100.1"
      }
    }
    user_account {
      keys = [var.ssh_public_key] 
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
    dedicated = 2048
    swap      = 512
  }
}

# ---------------------------------------------------------
# 2. Jenkins Controller (CT 203)
# ---------------------------------------------------------
resource "proxmox_virtual_environment_container" "jenkins_controller" {
  description = "Jenkins Controller - 0 Executors"
  node_name   = "pve1"
  vm_id       = 203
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
      keys = [var.ssh_public_key]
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
  memory { # More RAM for Java
    dedicated = 3072
    swap      = 512
  }
}

# ---------------------------------------------------------
# 3. Jenkins Agent Docker (CT 204)
# ---------------------------------------------------------
resource "proxmox_virtual_environment_container" "jenkins_agent_docker" {
  description = "Jenkins Agent (Docker host)"
  node_name   = "pve1"
  vm_id       = 204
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
      keys = [var.ssh_public_key]
    }
  }

  network_interface {
    name   = "eth0"
    bridge = "vmbr0"
  }

  disk {
    datastore_id = "local-lvm"
    size         = 24 # Larger disk for Docker images
  }

  operating_system {
    template_file_id = "local:vztmpl/debian-12-standard_12.12-1_amd64.tar.zst" 
    type             = "debian"
  }

  cpu { cores = 2 }
  memory {
    dedicated = 2048
    swap      = 512
  }

  # CRUCIAL FOR DOCKER INSIDE LXC:
  features {
    nesting = true
    keyctl  = true
  }
}