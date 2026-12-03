# Home Lab DevSecOps — Architecture & Infrastructure Document

Host: Proxmox VE on i5 6th-gen (assumed 4C/4T) · 32GB RAM · single host
Purpose: Learn production DevSecOps patterns under real resource constraints
Version: 1.0 · Owner: (you) · Review cadence: quarterly

## 1. Purpose & Scope

This document defines the architecture for a single-host Proxmox home lab that reproduces a production-grade DevSecOps toolchain: Git forge → CI (Jenkins) → security gates → private registry → Kubernetes (k3s) via GitOps → secrets management (Vault) → Infrastructure-as-Code (Terraform + Ansible).

In scope: hypervisor layout, guest inventory, network segmentation, storage, IaC workflow, pipeline flow, security posture, backup/restore, implementation roadmap.
Out of scope: HA clustering, multi-host, external WAN exposure, enterprise SSO.

## 2. Design Principles

| #  | Principle                           | Consequence in this lab                                                 |
|----|-------------------------------------|-------------------------------------------------------------------------|
| P1 | Density over isolation              | LXC by default; VM only when a workload needs its own kernel            |
| P2 | One service, one guest              | Independent restart, upgrade, rollback, and blast radius                |
| P3 | Thin controllers, elastic execution | Jenkins controller has 0 executors; builds run on agents                |
| P4 | Everything as code                  | Guests created by Terraform, configured by Ansible, workloads by GitOps |
| P5 | Default-deny network                | VLAN segmentation; allow only required flows                            |
| P6 | Backups are a primitive             | Backup job exists before the first service is deployed; restore tested  |
| P7 | The hypervisor stays boring         | Proxmox host runs Proxmox only — no Docker, no builds, no tooling       |
| P8 | Ephemeral by default                | Scanning tools (Trivy, Gitleaks, Semgrep) exist only during a build     |


## 3. Hardware Baseline & Resource Budget

| Resource | Value                       | Notes                                                                                    |
|----------|-----------------------------|------------------------------------------------------------------------------------------|
| CPU      | i5 6th-gen, 4C/4T           | No HT; CPU limits set per guest, moderate oversubscription acceptable (most guests idle) |
| RAM      | 32GB                        | ~3GB reserved for hypervisor; ~4GB ZFS ARC cap if ZFS used                               |
| Storage  | (fill in) SSD recommended   | LVM-thin (simpler) or ZFS (snapshots, ARC-capped)                                        |
| NIC      | (fill in)                   | VLAN-aware Linux bridge required                                                         |
| Uplink   | 1GbE sufficient             |                                                                                          |
| P6       | Backups are a primitive     | Backup job exists before the first service is deployed; restore tested                   |
| P7       | The hypervisor stays boring | Proxmox host runs Proxmox only — no Docker, no builds, no tooling                        |
| P8       | Ephemeral by default        | Scanning tools (Trivy, Gitleaks, Semgrep) exist only during a build                      |

RAM budget: allocated ≈ 21.5GB · reserved ≈ 3GB · headroom ≈ 7.5GB (burst builds, image layers, host ops).

## 4. Layered Architecture
```text

LAYER 0

         ┌──────────────────────────────────────────────────────────────┐
         │  Proxmox VE host (bare metal)                                │
         │  Hypervisor ONLY · vmbr0 VLAN-aware · firewall · backups     │
         └──────────────────────────────────────────────────────────────┘

LAYER 1 Guests (Lxc default, vM by exceptioL) − one role each

         ┌───────────┐ ┌───────────┐ ┌───────────┐ ┌───────────┐
         │ automation│ │ git-forge │ │ jenkins-  │ │ jenkins-  │
         │ TF + Ansi │ │  Gitea    │ │controller │ │ agent-    │
         │           │ │           │ │(0 exec)   │ │ docker    │
         └───────────┘ └───────────┘ └───────────┘ └───────────┘
         ┌───────────┐ ┌───────────┐ ┌───────────┐ ┌───────────┐
         │  vault    │ │ sonarqube │ │ registry  │ │k3s-server │
         │           │ │           │ │           │ │ Flux+apps │
         └───────────┘ └───────────┘ └───────────┘ └───────────┘

LAYER 2 Workloads inside guests
         · Jenkins Docker agents (ephemeral, per build)
         · k3s pods: Flux controller, apps, optional ArgoCD
         · CI step containers: Trivy, Gitleaks, Semgrep, cosign
```

Provisioning flow: Terraform apply → Proxmox API → empty guests exist → Ansible playbook → software installed & configured → workloads run.

## 5. Guest Inventory (authoritative)

| VMID | Hostname             | Type       | vCPU    | RAM          | Disk | VLAN | IP          | Role                                       |
|------|----------------------|------------|---------|--------------|------|------|-------------|--------------------------------------------|
| —    | pve-01               | host       | —       | 3GB reserved | —    | 10   | 10.10.10.10 | Hypervisor                                 |
| 201  | automation           | LXC        | 2       | 2GB          | 16GB | 20   | 10.10.20.10 | Terraform/OpenTofu, Ansible, kubectl, helm |
| 202  | git-forge            | LXC        | 2       | 2GB          | 16GB | 20   | 10.10.20.11 | Gitea/Forgejo + SSH                        |
| 203  | jenkins-controller   | LXC        | 2       | 3GB          | 16GB | 20   | 10.10.20.12 | Jenkins master, numExecutors=0             |
| 204  | jenkins-agent-docker | LXC        | 2       | 2GB          | 24GB | 20   | 10.10.20.13 | Docker host for ephemeral build agents     |
| 205  | vault                | LXC        | 1       | 1.5GB        | 8GB  | 20   | 10.10.20.14 | HashiCorp Vault (Raft or dev-mode)         |
| 206  | sonarqube            | LXC        | 2       | 3GB          | 16GB | 20   | 10.10.20.15 | SonarQube CE (JVM heap capped)             |
| 207  | registry             | LXC        | 1       | 1GB          | 32GB | 20   | 10.10.20.16 | registry:2 (Harbor = on-demand exercise)   |
| 210  | k3s-server           | LXC or VM¹ | 2       | 4GB          | 32GB | 30   | 10.10.30.10 | k3s single node + Flux                     |
| —    | Total                |            | 14 vCPU | 21.5GB       |      |      |             | 7.5GB headroom                             |


¹ Prefer VM for k3s if nesting/keyctl in LXC proves unstable — this is the one justified VM exception.

On-demand guests (start → exercise → stop, do not run 24/7): Harbor, Nexus, Prometheus/Grafana pair, PBS restore tests.

CPU note: LXC cores sets a cpuset limit. With only 4 physical cores, avoid pinning >4 cores across always-busy guests. Most guests idle, so oversubscription is acceptable — but if CPU contention appears, express limits as cpulimit shares instead of hard cores.

## 6. Network Design

| VLAN | Name            | Subnet        | Gateway | Members                                          |
|------|-----------------|---------------|---------|--------------------------------------------------|
| 10   | Management      | 10.10.10.0/24 | .1      | pve-01, switch/AP                                |
| 20   | Services        | 10.10.20.0/24 | .1      | automation, git, Jenkins, Vault, Sonar, registry |
| 30   | Lab / Workloads | 10.10.30.0/24 | .1      | k3s-server, future k3s agents                    |

Segmentation rule: inter-VLAN default-deny; allow only flows in the matrix below.

### Firewall matrix (allow-list)

| Source               	| Destination              	| Port(s)                          	| Purpose                                  	|   	|
|----------------------	|--------------------------	|----------------------------------	|------------------------------------------	|---	|
| Admin workstation    	| VLAN 10/20/30 (UIs, SSH) 	| 22, 8006, 3000, 8080, 8200, 9000 	| Administration                           	|   	|
| All VLANs            	| DNS resolver             	| 53                               	| Name resolution                          	|   	|
| All VLANs            	| NTP                      	| 123                              	| Time sync (Vault, TLS, k3s depend on it) 	|   	|
| All VLANs            	| Internet                 	| 443                              	| Package/image pulls                      	|   	|
| jenkins-agent-docker 	| jenkins-controller       	| 8080, 50000                      	| Agent ↔ controller (JNLP)                	|   	|
| jenkins-agent-docker 	| git-forge                	| 3000, 2222                       	| Clone                                    	|   	|
| jenkins-agent-docker 	| registry                 	| 5000                             	| Push images                              	|   	|
| jenkins-agent-docker 	| sonarqube                	| 9000                             	| Quality gate                             	|   	|
| jenkins-agent-docker 	| vault                    	| 8200                             	| AppRole creds                            	|   	|
| automation           	| k3s-server               	| 6443                             	| kubectl / bootstrap                      	|   	|
| k3s-server           	| git-forge                	| 3000, 2222                       	| Flux pull (GitOps)                       	|   	|
| k3s-server           	| registry                 	| 5000                             	| Image pull                               	|   	|
| k3s-server           	| vault                    	| 8200                             	| Runtime secrets (if used)                	|   	|

Deliberately absent: Jenkins → k3s. Deployment is pull-based via Flux. This is the production pattern.

### Service ports reference

| Service                   	| Port(s)                  	| Protocol   	|
|---------------------------	|--------------------------	|------------	|
| Proxmox UI                	| 8006                     	| HTTPS      	|
| Gitea                     	| 3000 (HTTP), 2222 (SSH)  	| TCP        	|
| Jenkins                   	| 8080 (UI), 50000 (agent) 	| TCP        	|
| Vault                     	| 8200                     	| HTTP/HTTPS 	|
| SonarQube                 	| 9000                     	| HTTP       	|
| Registry                  	| 5000                     	| HTTP       	|
| k3s API                   	| 6443                     	| HTTPS      	|
| k3s VXLAN (if multi-node) 	| 8472/udp                 	| UDP        	|
| kubelet                   	| 10250                    	| HTTPS      	|

## 7. Storage Design

| Volume                 	| Size               	| Content                   	|
|------------------------	|--------------------	|---------------------------	|
| local-lvm or local-zfs 	| remainder          	| Guest root disks          	|
| local                  	| 32–64GB            	| ISOs, templates, snippets 	|
| Backup target          	| external USB / NAS 	| vzdump archives           	|

- LVM-thin if RAM is precious (no ARC cost). ZFS if you want snapshots/checksums — then cap ARC at 4GB (zfs_arc_max).

- Disk sizes are thin-provisioned; monitor actual usage. Registry and k3s disks grow with images.

- Snapshot before every upgrade; delete after verification.

## 8. Infrastructure-as-Code Workflow
```text
┌──────────────────────────── automation LXC (10.10.20.10) ────────────────────────────┐
│                                                                                      │
│  terraform/                 ansible/                       kubectl/helm               │
│  └─ apply ──► Proxmox API   └─ site.yml ──► SSH into guests  └─ bootstrap k3s, Flux   │
│      creates guests             configures software                                  │
└──────────────────────────────────────────────────────────────────────────────────────┘

```

Division of responsibility:

| Tool                    	| Answers                                	| Runs           	| State                                        	|
|-------------------------	|----------------------------------------	|----------------	|----------------------------------------------	|
| Terraform (bpg/proxmox) 	| Does the guest exist, with what shape? 	| automation LXC 	| terraform.tfstate (local + encrypted backup) 	|
| Ansible                 	| What software runs inside it?          	| automation LXC 	| Stateless (idempotent playbooks)             	|
| Flux                    	| What runs in k3s?                      	| k3s-server     	| Git is the state                             	|

Credential rules: Proxmox API token with scoped ACL for Terraform — never root password. Jenkins registry/Vault credentials fetched via Vault AppRole at build time — never stored in Jenkins. Terraform state may contain secrets → encrypt at rest, never commit.

### Repository structure
```text
homelab-infra/
├── terraform/
│   ├── modules/lxc/            # reusable container module
│   └── envs/lab/
│       ├── providers.tf
│       ├── network.tf
│       ├── guests.tf           # one resource per VMID
│       └── terraform.tfvars    # (gitignored if it holds secrets)
├── ansible/
│   ├── inventories/lab/hosts.yml
│   ├── group_vars/all.yml
│   ├── roles/                  # jenkins, gitea, vault, sonarqube, k3s, ...
│   └── site.yml
├── gitops/                     # Flux-managed k8s manifests
│   ├── clusters/lab/
│   └── apps/
└── docs/
    └── ARCHITECTURE.md         # this document
```

### Workflow commands
```bash
# 1. Provision / change infrastructure
cd terraform/envs/lab && terraform plan && terraform apply

# 2. Configure everything (idempotent, safe to re-run)
cd ansible && ansible-playbook -i inventories/lab/hosts.yml site.yml --diff

# 3. Bootstrap cluster GitOps
export KUBECONFIG=~/.kube/k3s-lab.yaml
flux bootstrap git --url ssh://git@10.10.20.11:2222/you/gitops.git --path clusters/lab

# 4. Rebuild a single guest from zero
terraform apply -replace='proxmox_lxc.jenkins_controller' && ansible-playbook ... --limit jenkins-controller
```

## 9. CI/CD & DevSecOps Pipeline
```text
 Developer                Git Forge            Jenkins                Security Gates (ephemeral)     Registry         k3s (Flux)
    │                        │                    │                          │                          │                │
    ├── git push ───────────►│                    │                          │                          │                │
    │                        ├── webhook ────────►│ controller (0 exec)      │                          │                │
    │                        │                    ├── schedules Docker agent ─┤                          │                │
    │                        │                    │   (agent LXC, per build)  │                          │                │
    │                        │                    │  1. Gitleaks (secrets) ───┤                          │                │
    │                        │                    │  2. Semgrep (SAST) ───────┤                          │                │
    │                        │                    │  3. build image ──────────┤                          │                │
    │                        │                    │  4. Trivy (CVE, fail CRIT)┤                          │                │
    │                        │                    │  5. SonarQube gate ───────┤                          │                │
    │                        │                    │  6. cosign sign (opt.) ───┤                          │                │
    │                        │                    │  7. push image ───────────┼─────────────────────────►│                │
    │                        │                    │  8. update tag in git ────┤ (GitOps repo)            │                │
    │                        │◄───────────────────┤                           │                          │                │
    │                        │                    │  agent destroyed          │                          │                │
    │                        │                    │                          │                          ├── Flux pull ──►│
    │                        │                    │                          │                          │  reconcile     │
```

Always-on: controllers (Jenkins, k3s, Vault, SonarQube, Git, registry).
Ephemeral: every build agent, every scanner, every signer. This is the density mechanism — and the production lesson.

Failure policy: fail fast on cheap gates (Gitleaks → Semgrep → build → Trivy → Sonar). A CRITICAL CVE or a detected secret aborts before the image reaches the registry.

## 10. Secrets Management

| Secret class         	| Storage                         	| Access path                  	|   	|
|----------------------	|---------------------------------	|------------------------------	|---	|
| Git repo credentials 	| Vault KV                        	| Jenkins AppRole → build step 	|   	|
| Registry push creds  	| Vault KV                        	| Jenkins AppRole              	|   	|
| k3s runtime secrets  	| Vault (opt.) or SOPS+age in Git 	| Flux decryption              	|   	|
| Proxmox API token    	| Ansible Vault / Vault KV        	| Terraform env var at runtime 	|   	|
| Terraform state      	| Encrypted at rest, off-repo     	| Manual/CI access only        	|   	|

Rules: no plaintext secrets in Git, in Jenkins job config, or in Terraform .tf files. Vault runs in dev mode only for first exercises, then Raft-backed with unseal keys stored offline.

## 11. Backup & Restore

| What              	| Method                 	| Frequency  	| Target                      	| Retention   	|
|-------------------	|------------------------	|------------	|-----------------------------	|-------------	|
| Guest volumes     	| vzdump (snapshot mode) 	| Weekly     	| External USB/NAS            	| 4 weeks     	|
| Guest volumes     	| PBS in LXC             	| Weekly     	| PBS datastore               	| 4 weeks     	|
| terraform.tfstate 	| Encrypted copy         	| On change  	| External + git-ignored dir  	| 10 versions 	|
| IaC repositories  	| Git forge              	| Continuous 	| git-forge + external mirror 	| —           	|
| Vault             	| Raft snapshot          	| Weekly     	| External                    	| 4 weeks     	|

Non-negotiable: restore one LXC and one k3s workload before trusting the backup job. A backup that has never been restored is a hypothesis, not a backup.

## 12. Security Posture Checklist

- [ ] Proxmox UI: 2FA enabled, admin access restricted to Mgmt VLAN
- [ ] API tokens scoped per consumer (Terraform ≠ Ansible ≠ human)
- [ ] All guests unprivileged LXC (k3s LXC exception: nesting + keyctl only)
- [ ] Inter-VLAN default-deny verified with a test connection from Lab → Mgmt
- [ ] SSH key-only auth; passwords disabled; no root login
- [ ] Jenkins controller: 0 executors, admin-only UI, no anonymous read
- [ ] CI gates: Gitleaks, Semgrep, Trivy (fail CRITICAL), SonarQube quality gate
- [ ] No secrets in Git — verified by Gitleaks on every push
- [ ] Registry: auth enabled (even in lab); images signed with cosign (stretch)
- [ ] Host patched monthly; guests patched monthly via Ansible
- [ ] Backup restore tested (record date: ________)

## 13. Implementation Roadmap

| Phase                  	| Weeks   	| Deliverable                                                                                                               	| Exit criterion                                                              	|   	|
|------------------------	|---------	|---------------------------------------------------------------------------------------------------------------------------	|-----------------------------------------------------------------------------	|---	|
| 0 — Substrate          	| 1       	| Proxmox installed; VLAN-aware bridge; storage chosen; firewall baseline; automation LXC; Terraform provisions first guest 	| terraform apply creates an empty LXC end-to-end                             	|   	|
| 1 — Core loop          	| 2       	| git-forge, jenkins-controller (0 exec), jenkins-agent-docker; trivial pipeline                                            	| Commit → pipeline runs on agent → status visible in Git                     	|   	|
| 2 — Registry + cluster 	| 3       	| registry, k3s-server; Jenkins pushes image; manual kubectl apply                                                          	| Image built in CI runs as a pod in k3s                                      	|   	|
| 3 — Security gates     	| 4       	| Gitleaks, Semgrep, Trivy as pipeline steps                                                                                	| Pipeline fails on seeded secret and seeded CRITICAL CVE                     	|   	|
| 4 — Secrets + IaC      	| 5       	| vault; AppRole; registry creds moved to Vault; Terraform/Ansible manage full inventory                                    	| Rebuild git-forge from code alone, no manual steps                          	|   	|
| 5 — Quality + GitOps   	| 6       	| sonarqube; Flux bootstrap; tag-update automation                                                                          	| Commit to GitOps repo → Flux reconciles within polling interval, no kubectl 	|   	|
| 6 — On-demand depth    	| ongoing 	| Harbor, Nexus, Prometheus/Grafana as start/stop exercises; network hardening review                                       	| Each runs, is exercised, and is stopped cleanly                             	|   	|

## 14. Naming & Numbering Conventions

| Item                	| Convention                                          	| Example                        	|
|---------------------	|-----------------------------------------------------	|--------------------------------	|
| Hostnames           	| <role>[-<qualifier>]                                	| jenkins-controller, k3s-server 	|
| VMIDs               	| 200s tooling/services, 210s cluster                 	| automation=201, k3s-server=210 	|
| VLANs               	| 10 Mgmt / 20 Services / 30 Lab                      	| —                              	|
| Repos               	| homelab-infra (IaC), gitops (cluster state), apps/* 	| —                              	|
| Ansible roles       	| one per guest role                                  	| roles/jenkins_controller       	|
| Terraform resources 	| proxmox_lxc.<role>                                  	| proxmox_lxc.jenkins_controller 	|

## 15. Known Constraints & Trade-offs (accepted)

| Constraint                	| Mitigation                                                         	| Residual risk                                      	|
|---------------------------	|--------------------------------------------------------------------	|----------------------------------------------------	|
| SonarQube at 3GB is tight 	| Cap JVM heap (-Xmx2g); small projects; run on-demand if needed     	| Slow analysis on large repos                       	|
| Only 4 physical cores     	| CPU limits/shares; most guests idle; heavy builds are single-agent 	| Build queue latency under contention               	|
| No HA anywhere            	| Backups + IaC rebuild path                                         	| Single-host failure = full lab outage (acceptable) 	|
| Vault single-node         	| Raft snapshot weekly; unseal keys offline                          	| Manual unseal after restart                        	|
| Registry on single disk   	| Backup image set; re-push from CI if lost                          	| Rebuild cost, not data loss                        	|


