## Fix the automation LXC Network
Since you already created the container, you don't need to delete it.

In the Proxmox UI, select your automation container (CT 201).

Go to Network and double-click eth0.

Remove the tag (leave it blank).

Change the IPv4/CIDR to 192.168.100.50/24.

Change the Gateway to 192.168.100.1.

Click OK.

Reboot the container (or stop and start it) for the network changes to apply.

Try to SSH from your laptop again: ssh root@192.168.100.50. It should now ask for a password or use your SSH key.

## Install the Tools

```
apt update && apt upgrade -y

apt install -y curl gnupg lsb-release software-properties-common unzip

# Install Terraform

wget -O- https://apt.releases.hashicorp.com/gpg | gpg --dearmor -o /usr/share/keyrings/hashicorp-archive-keyring.gpg

echo "deb [signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] \
  https://apt.releases.hashicorp.com $(lsb_release -cs) main" \
  > /etc/apt/sources.list.d/hashicorp.list

apt update && apt install -y terraform

## terraform verion


# Ansible
apt install -y ansible

## ansible --version


# kubectl and helm (versions current at time of writing)

curl -LO "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"

install -o root -g root -m 0755 kubectl /usr/local/bin/kubectl

curl https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash

## kubectl version --client

```


## Create the Proxmox API Token

Terraform needs permission to talk to the Proxmox API. Do not use the root password.

1. Open the Proxmox Shell (click on pve1 -> >_ Shell in the UI).

2. Copy and paste these commands one by one:

``` bash
# 1. Create a role with the necessary privileges
pveum role add TerraformProv -privs "Datastore.AllocateSpace Datastore.AllocateTemplate Datastore.Audit Pool.Allocate Sys.Audit Sys.Console Sys.Modify VM.Allocate VM.Audit VM.Clone VM.Config.CDROM VM.Config.Cloudinit VM.Config.CPU VM.Config.Disk VM.Config.HWType VM.Config.Memory VM.Config.Network VM.Config.Options VM.Migrate VM.PowerMgmt SDN.Use"

# 2. Create the user
pveum user add terraform-prov@pve --comment "Terraform Provisioning User"

# 3. Attach the role to the user
pveum aclmod / -user terraform-prov@pve -role TerraformProv

# 4. Create the API Token
pveum user token add terraform-prov@pve terraform_id --privsep=0

```

⚠️ IMPORTANT: The last command will output a secret key (a long string of letters and numbers). Copy this immediately and save it in a notepad. You cannot see it again.

##  Configure Terraform in the automation LXC

Now, SSH into your automation container from your laptop: ssh root@192.168.100.50

Create a directory for your Terraform project:
```
mkdir -p ~/terraform/lab && cd ~/terraform/lab
```
Create the provider file:

```
nano providers.tf
```

Paste this code. Replace YOUR_TOKEN_SECRET_HERE with the secret you just copied from Step 6a. (Keep the terraform-prov@pve!terraform_id= part).


```hcl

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
  api_token = "terraform-prov@pve!terraform_id=YOUR_TOKEN_SECRET_HERE"
  insecure  = true
}
```

Save and exit (Ctrl+O, Enter, Ctrl+X).

## Declare the Test Guest

Create the file for your first guest:

```bash
nano test-guest.tf
```

Paste the following code. I have already updated it for your flat network (no VLAN tags), and used the exact Debian 12 template filename we saw in your screenshot.

```
resource "proxmox_virtual_environment_container" "test_guest" {
  description = "Phase 0 Terraform smoke test"
  node_name   = "pve1" # Check your node name in the top left of the Proxmox UI
  vm_id       = 299

  unprivileged = true

  initialization {
    hostname = "test-guest"

    ip_config {
      ipv4 {
        address = "192.168.100.99/24"
        gateway = "192.168.100.1"
      }
    }

    # If you want to add your SSH key, put it here. 
    # Otherwise, Terraform will just set a random root password.
    user_account {
      keys = [
        "ssh-ed25519 AAAA... your-public-key-here ..."
      ]
    }
  }

  network_interface {
    name   = "eth0"
    bridge = "vmbr0"
    # tag = "20"  <-- Kept removed for your flat network
  }

  disk {
    datastore_id = "local-lvm"
    size         = 8
  }

  operating_system {
    template_file_id = "local:vztmpl/debian-12-standard_12.12-1_amd64.tar.zst" 
    type             = "debian"
  }

  cpu {
    cores = 1
  }

  memory {
    dedicated = 1024
    swap      = 512
  }
}

```

## Initialize, Plan, and Apply

Run these commands in the automation container inside ~/terraform/lab:

1. Initialize Terraform (Downloads the Proxmox plugin)

```bash
terraform init
```

2. Plan the changes (Shows you what will happen without doing it)

```bash
terraform plan
```

You should see a message saying 1 to add, 0 to change, 0 to destroy.

3. Apply the changes (Actually creates the container)

```bash
terraform apply
```
Terraform will ask you to type yes to confirm.

Once you confirm it works, you can prove Terraform owns the lifecycle by destroying it:

```bash
terraform destroy

```


## Phase 0 Exit Checklist

- [x] Proxmox VE installed; management IP static (`192.168.100.10`)
- [x] Storage chosen (LVM-thin); no ZFS RAM penalty
- [x] Network configured (Flat `192.168.100.x` for now to get things working)
- [x] Automation LXC exists (`192.168.100.50`); Terraform and Ansible installed
- [x] Scoped `terraform-prov@pve` user + API token created (No root passwords in code!)
- [x] `terraform apply` creates a test LXC end-to-end; `terraform destroy` removes it cleanly
- [ ] Proxmox UI 2FA enabled (Did you do this? If not, do it right now before moving on! Datacenter → Permissions → Two Factor)
