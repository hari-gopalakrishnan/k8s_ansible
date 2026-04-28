# HA Kubernetes Cluster — Ansible + Vagrant (Refactored)

Fully automated, single-command deployment of a 9-node HA Kubernetes cluster using VMware Fusion VMs managed by Vagrant and orchestrated by Ansible.

> **Note:** This version (in the `gemini_code` branch) has been refactored for modern Ansible best practices and security.

## Cluster

| Node | IP | Role |
|------|----|------|
| klb | 192.168.0.200 | HAProxy load balancer |
| kmaster-1/2/3 | 192.168.0.201–203 | Control plane (etcd, API server) |
| kworker-1..5 | 192.168.0.211–215 | Workers |

**Stack:** Kubernetes 1.34 · Calico CNI · HAProxy · Ubuntu 22.04 · VMware Fusion · Vagrant

## Prerequisites

- macOS with VMware Fusion installed
- `vagrant plugin install vagrant-vmware-desktop`
- `brew install hudochenkov/sshpass/sshpass`
- Ansible and Vagrant auto-installed by `deploy.sh` if missing

## Security (Ansible Vault)

This project now uses **Ansible Vault** to protect sensitive data.
- **`group_vars/all/vault.yml`**: Encrypted file containing remote host passwords and VM credentials.
- **`.vault_pass`**: Plaintext file containing the vault password (added to `.gitignore`).
- **Default Password**: `Ansible12#$56`

To change the vault password:
1. Update `.vault_pass`.
2. Run `ansible-vault rekey group_vars/all/vault.yml`.

## Configuration

Edit **`inventory.ini`** — the source of truth for your cluster layout. Sensitive variables like `remote_hosts` and `ansible_password` are now securely referenced from the vault.

```ini
[all_nodes]
klb       ansible_host=192.168.0.200 vagrant_host=192.168.0.129 vm_role=lb
kmaster-1 ansible_host=192.168.0.201 vagrant_host=192.168.0.129 vm_role=master
# ...

[all:vars]
# Credentials are now pulled from the vault
ansible_password="{{ vault_ansible_password }}"
remote_hosts="{{ vault_remote_hosts }}"

vm_defaults={"lb": {"cpus": 2, "mem": "2GB", "disk": "10GB"}, "master": {"cpus": 4, "mem": "8GB", "disk": "30GB"}, "worker": {"cpus": 2, "mem": "4GB", "disk": "20GB"}}
k8s_version=1.34
pod_cidr=10.244.0.0/16
vm_path_master=~/K8s_VMs/kmaster
vm_path_worker=~/K8s_VMs/kworker
```

## Deploy

```bash
bash deploy.sh
```

Total time: ~25 minutes on first run. The script automatically handles vault decryption using the `.vault_pass` file.

## Teardown

```bash
bash teardown.sh
```
OR
```bash
ansible-playbook -i inventory.ini playbooks/teardown.yml --vault-password-file .vault_pass
```

## Verify

```bash
kubectl get nodes -o wide
kubectl top nodes
```

## Improvements in this Branch
- **Security**: Hardcoded passwords removed and replaced with Ansible Vault.
- **Orchestration**: K8s join tokens and certs shared in-memory via `delegate_facts` (no local temp files).
- **Native Modules**: Replaced brittle `shell` commands with native Ansible modules (`apt`, `systemd`, `hostname`, `cron`).
- **Stability**: Vagrantfile handles environment variables gracefully and skips local-only control nodes.
- **Cleanup**: Teardown logic uses `blockinfile` for clean `/etc/hosts` management.
