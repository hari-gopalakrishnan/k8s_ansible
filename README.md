# HA Kubernetes Cluster — Ansible + Vagrant

Fully automated, single-command deployment of a 9-node HA Kubernetes cluster using VMware Fusion VMs managed by Vagrant and orchestrated by Ansible.

## Cluster

| Node | IP | Role |
|------|----|------|
| klb | 192.168.0.200 | HAProxy load balancer |
| kmaster-1/2/3 | 192.168.0.201–203 | Control plane (etcd, API server) |
| kworker-1..5 | 192.168.0.211–215 | Workers |

**Stack:** Kubernetes 1.31 · Calico CNI · HAProxy · Ubuntu 22.04 · VMware Fusion · Vagrant

## Prerequisites

- macOS with VMware Fusion installed
- `vagrant plugin install vagrant-vmware-desktop`
- `brew install hudochenkov/sshpass/sshpass`
- Ansible and Vagrant auto-installed by `deploy.sh` if missing

## Configuration

Edit **`inventory.ini`** — the only file you need to change:

```ini
[all_nodes]
klb       ansible_host=192.168.0.200 vagrant_host=192.168.0.129 vm_role=lb
kmaster-1 ansible_host=192.168.0.201 vagrant_host=192.168.0.129 vm_role=master
kworker-1 ansible_host=192.168.0.211 vagrant_host=local          vm_role=worker
# ...

[all:vars]
remote_hosts={"192.168.0.129": {"user": "your_username", "pass": "your_password"}}
vm_defaults={"lb": {"cpus": 2, "mem": "2GB", "disk": "10GB"}, "master": {"cpus": 4, "mem": "8GB", "disk": "40GB"}, "worker": {"cpus": 2, "mem": "4GB", "disk": "50GB"}}
k8s_version=1.31
pod_cidr=10.244.0.0/16
vm_path_master=~/K8s_VMs/kmaster
vm_path_worker=~/K8s_VMs/kworker
```

- `vagrant_host=local` — VM runs on this machine
- `vagrant_host=<IP>` — VM runs on that remote machine (add credentials to `remote_hosts`)
- `vm_role` — sets CPU/RAM/disk from `vm_defaults` automatically

## Deploy

```bash
bash deploy.sh
```

Total time: ~25 minutes on first run. Safe to re-run — all tasks are idempotent.

## Teardown

```bash
ansible-playbook -i inventory.ini playbooks/teardown.yml
```

Destroys all VMs, cleans up kubeconfig and `/etc/hosts`.

## Verify

```bash
kubectl get nodes -o wide
kubectl top nodes
```

## Documentation

Full guide: [`docs/cluster-guide.html`](docs/cluster-guide.html)

## File Structure

```
├── deploy.sh                        # Entry point
├── site.yml                         # Master playbook
├── inventory.ini                    # Single source of truth
├── Vagrantfile                      # VM definitions (reads from inventory.ini)
├── ansible.cfg                      # Ansible settings
├── docs/cluster-guide.html          # Full documentation
└── playbooks/
    ├── provision_vms.yml            # Spin up VMs
    ├── prepare_nodes.yml            # OS prep + /etc/hosts
    ├── setup_lb.yml                 # HAProxy
    ├── masters.yml                  # kubeadm init + Calico + master joins
    ├── workers.yml                  # Worker joins
    ├── setup_foundation.yml         # kubectl + metrics-server
    ├── teardown.yml                 # Destroy everything
    └── tasks/
        ├── configure_network.yml    # Static IP via netplan
        └── install_packages.yml     # containerd + kubelet + kubeadm + kubectl
```
