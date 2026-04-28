# HA Kubernetes Cluster — Ansible + Vagrant

Fully automated, single-command deployment of a 9-node HA Kubernetes cluster using VMware Fusion VMs managed by Vagrant and orchestrated by Ansible.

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

## Common Scenarios

### Scenario 1: All VMs on your local Mac
Set `vagrant_host=local` for all nodes. No remote credentials needed.
```ini
[all_nodes]
klb       ansible_host=192.168.0.200 vagrant_host=local vm_role=lb
kmaster-1 ansible_host=192.168.0.201 vagrant_host=local vm_role=master
# ... etc
```

### Scenario 2: Splitting VMs between local Mac and a Remote Server
Set some nodes to `local` and others to the remote IP.
```ini
[all_nodes]
klb       ansible_host=192.168.0.200 vagrant_host=local vm_role=lb
kmaster-1 ansible_host=192.168.0.201 vagrant_host=192.168.0.129 vm_role=master

[all:vars]
remote_hosts={"192.168.0.129": {"user": "mac_user", "pass": "mac_pass"}}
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

## Key Features

- **Security**: Built-in **Ansible Vault** integration to protect all sensitive infrastructure credentials.
- **Modern Orchestration**: Dynamic K8s join logic using memory-resident facts, eliminating local temporary files.
- **Reliable Automation**: Uses native Ansible modules (`apt`, `systemd`, `hostname`, `cron`) for robust, idempotent configuration.
- **Infrastructure Stability**: Dynamic Vagrant configuration with built-in environment safety checks.
- **Clean Lifecycle**: automated teardown with precise `/etc/hosts` and VM cleanup.
