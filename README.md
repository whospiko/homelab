# Homelab Infrastructure

Infrastructure-as-Code for a Proxmox-based homelab managed from a dedicated automation LXC (`192.168.100.50`), combining **Terraform** (LXC provisioning), **Ansible** (role-based configuration management), and **Kubernetes** (`k3s` + **KubeBlocks** database management).

## Architecture Overview

```mermaid
flowchart LR
  Auto["automation (CT 201)<br/>192.168.100.50<br/>Terraform + Ansible + kubectl"]
  PVE["Proxmox Host (pve1)<br/>192.168.100.10:8006"]

  subgraph Platform["terraform/platform"]
    JC["jenkins-controller (CT 203)<br/>192.168.100.52:8080"]
    JA["jenkins-agent-docker (CT 204)<br/>192.168.100.53"]
    KA["k3s-apps (CT 210)<br/>192.168.100.60<br/>Headlamp :30080"]
  end

  subgraph Database["terraform/db"]
    KD["k3s-db (CT 220)<br/>192.168.100.70<br/>KubeBlocks + Postgres :5432<br/>Headlamp :30080 | CloudBeaver :30088"]
  end

  Auto -->|Terraform API| PVE
  Auto -->|Ansible / SSH| JC
  Auto -->|Ansible / SSH| JA
  Auto -->|Ansible / SSH| KA
  Auto -->|Ansible / SSH| KD
  JC -->|SSH agent| JA
  KA -->|LAN TCP :5432| KD
```

### Node Inventory

| Node | VM ID | IP Address | CPU | RAM / Swap | Disk | Purpose |
| :--- | :---: | :--- | :---: | :---: | :---: | :--- |
| `automation` | 201 | `192.168.100.50` | — | — | — | Control node (Terraform, Ansible, `kubectl`) |
| `jenkins-controller` | 203 | `192.168.100.52` | 2 | 4 GB / 512 MB | 16 GB | Jenkins Controller (0 executors) |
| `jenkins-agent-docker` | 204 | `192.168.100.53` | 2 | 6 GB / 2 GB | 40 GB | Jenkins Docker build agent (`nesting = true`) |
| `k3s-apps` | 210 | `192.168.100.60` | 2 | 8 GB / 2 GB | 24 GB | Application `k3s` cluster + Headlamp |
| `k3s-db` | 220 | `192.168.100.70` | 2 | 8 GB / 2 GB | 32 GB | Dedicated DB `k3s` cluster + KubeBlocks |

### Web UI Endpoints

| Service | URL | Auth / Notes |
| :--- | :--- | :--- |
| Jenkins Controller | `http://192.168.100.52:8080` | Jenkins admin account |
| Headlamp (`k3s-apps`) | `http://192.168.100.60:30080` | Token via `KUBECONFIG=~/.kube/k3s.yaml kubectl create token headlamp-admin -n headlamp --duration=24h` |
| Headlamp (`k3s-db`) | `http://192.168.100.70:30080` | Token via `KUBECONFIG=~/.kube/k3s-db.yaml kubectl create token headlamp-admin -n headlamp --duration=24h` |
| CloudBeaver (`k3s-db`) | `http://192.168.100.70:30088` | Persistent `2Gi` PVC (UID/GID `8978`) |

## Repository Structure

```text
homelab/
├── terraform/
│   ├── modules/lxc-container/     # Reusable Proxmox LXC module (bpg/proxmox)
│   ├── platform/                  # Isolated state: Jenkins + k3s-apps (moved.tf included)
│   └── db/                        # Isolated state: k3s-db (moved.tf included)
├── ansible/
│   ├── ansible.cfg                # pipelining, roles_path, yaml output
│   ├── inventories/homelab/
│   │   ├── hosts.ini              # Active hosts and child groups
│   │   └── group_vars/            # Shared vars (all, k3s_apps, k3s_db)
│   ├── playbooks/
│   │   ├── site.yml               # Runs jenkins, k3s-apps, and k3s-db
│   │   ├── jenkins.yml            # Controller + Docker agent
│   │   ├── k3s-apps.yml           # k3s + Headlamp
│   │   ├── k3s-db.yml             # k3s + KubeBlocks + Headlamp + CloudBeaver
│   │   └── gitea.yml              # Optional Gitea playbook (disabled in inventory)
│   └── roles/                     # java, k3s, headlamp, jenkins_controller, jenkins_agent,
│                                  # kubeblocks, cloudbeaver, gitea
└── k8s/
    └── db/
        └── postgres.yaml          # KubeBlocks PostgreSQL cluster (pg-main) + LoadBalancer :5432
```

## Usage (from `automation` at `192.168.100.50`)

### 1. Terraform

Each stack maintains its own isolated Terraform state. Always review `terraform plan` before applying.

```bash
# Platform stack (Jenkins + k3s-apps)
cd ~/homelab/terraform/platform
cp terraform.tfvars.example terraform.tfvars   # edit with real ssh_keys & proxmox_api_token
terraform init
terraform plan
terraform apply

# Database stack (k3s-db)
cd ~/homelab/terraform/db
cp terraform.tfvars.example terraform.tfvars   # or copy from ../platform/terraform.tfvars
terraform init
terraform plan
terraform apply
```

> **Note on `moved.tf`:** Both stacks include `moved {}` blocks so refactoring into `../modules/lxc-container` migrates state in-place without destroying running LXCs.

### 2. Ansible

```bash
cd ~/homelab/ansible

# Syntax check
ansible-playbook --syntax-check playbooks/site.yml

# Run all active stacks
ansible-playbook playbooks/site.yml

# Run a single stack
ansible-playbook playbooks/jenkins.yml
ansible-playbook playbooks/k3s-apps.yml
ansible-playbook playbooks/k3s-db.yml

# Run specific roles using tags
ansible-playbook playbooks/k3s-apps.yml --tags headlamp
ansible-playbook playbooks/k3s-db.yml --tags cloudbeaver
```

Ansible fetches kubeconfigs back to the control node automatically:
- `k3s-apps`: `~/.kube/k3s.yaml`
- `k3s-db`: `~/.kube/k3s-db.yaml`

### 3. Deploy & Manage PostgreSQL (KubeBlocks)

```bash
export KUBECONFIG=~/.kube/k3s-db.yaml

# Deploy pg-main (namespace: db-apps, exposed via LoadBalancer 192.168.100.70:5432)
kubectl apply -f ~/homelab/k8s/db/postgres.yaml
kubectl get cluster,pods,pvc,svc -n db-apps -w

# Retrieve generated PostgreSQL credentials
SECRET=$(kubectl get secret -n db-apps -o name | grep -E 'account-postgres|conn-credential' | head -n 1)
kubectl get "$SECRET" -n db-apps -o jsonpath='{.data.username}' | base64 -d; echo
kubectl get "$SECRET" -n db-apps -o jsonpath='{.data.password}' | base64 -d; echo
```

### 4. Cross-Cluster Smoke Test (`k3s-apps` -> `k3s-db`)

```bash
SECRET=$(KUBECONFIG=~/.kube/k3s-db.yaml kubectl get secret -n db-apps -o name | grep -E 'account-postgres|conn-credential' | head -n 1)
PG_USER=$(KUBECONFIG=~/.kube/k3s-db.yaml kubectl get "$SECRET" -n db-apps -o jsonpath='{.data.username}' | base64 -d)
PG_PASS=$(KUBECONFIG=~/.kube/k3s-db.yaml kubectl get "$SECRET" -n db-apps -o jsonpath='{.data.password}' | base64 -d)

KUBECONFIG=~/.kube/k3s.yaml kubectl run pg-test \
  --rm -i --restart=Never \
  --image=postgres:16-alpine \
  --env="PGPASSWORD=$PG_PASS" \
  -- psql -h 192.168.100.70 -p 5432 -U "$PG_USER" -d postgres \
  -c "SELECT current_database(), current_user, inet_server_addr(), now();" \
  -c "\l"
```

## Operational Notes

- **k3s + KubeBlocks `dataprotection`:** `k3s` does not ship CSI `VolumeSnapshot` CRDs by default. The `kubeblocks` role installs `external-snapshotter` `v8.2.0` CRDs before KubeBlocks to prevent `kubeblocks-dataprotection` from entering `CrashLoopBackOff`.
- **CloudBeaver database list:** After creating a new PostgreSQL database (e.g., `CREATE DATABASE myapp_db;`), enable **Show all databases** in the CloudBeaver connection settings and reconnect so it appears in the Navigator tree.
- **Database networking & security:** `pg-main-lan` exposes port `5432` on `192.168.100.70` for LAN access only (`192.168.100.0/24`). Do not port-forward `5432` directly to the public internet, and use dedicated least-privilege users instead of `postgres` for application workloads.
- **Domain names for DBs:** Use a LAN DNS record or Cloudflare **DNS-Only (grey cloud)** `A` record pointing to `192.168.100.70` — do not route raw PostgreSQL TCP traffic through HTTP ingress or Cloudflare Proxy.
