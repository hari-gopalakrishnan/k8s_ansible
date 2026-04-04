# HA Kubernetes Cluster — Ansible Deployment

9-node HA Kubernetes cluster across two Apple Silicon Macs using VMware Fusion VMs.

## Infrastructure

| Node | IP | Role | Host |
|------|----|------|------|
| klb | 192.168.0.200 | HAProxy load balancer | Mac mini |
| kmaster-1/2/3 | 192.168.0.201-203 | Control plane | Mac mini |
| kworker-1/2/3 | 192.168.0.211-213 | Workers | MacBook Air |
| kworker-4/5 | 192.168.0.214-215 | Workers | Mac mini |

## Prerequisites

- MacBook Air with Remote Login enabled (System Settings → Sharing → Remote Login)
- VMware Fusion installed on both Macs
- Ansible and Vagrant auto-installed by `deploy.sh` if missing

## Files

```
Ansible/
├── deploy.sh            # deploy the cluster
├── teardown.sh          # destroy the cluster
├── inventory.ini        # hosts, credentials, and VM-to-host assignment
├── vars.yml             # IPs, K8s version, VM paths, network config
├── ansible.cfg          # Ansible settings
├── Vagrantfile          # VM definitions — auto-copied to Mac mini by deploy.sh
├── site.yml             # main playbook
└── playbooks/
    ├── provision_vms.yml    # ping check → vagrant up only if node unreachable
    ├── prepare_nodes.yml    # install containerd + kubeadm (skipped if already installed)
    ├── masters.yml          # kubeadm init/join (skipped if node already in cluster)
    ├── workers.yml          # kubeadm join (skipped if node already in cluster)
    ├── setup_foundation.yml # install kubectl on MacBook Air + setup kubeconfig
    └── teardown.yml         # kubeadm reset + vagrant destroy on all nodes
```

## Configuration

### VM placement — `inventory.ini`
Nodes under `[macmini]` are provisioned on Mac mini, nodes under `[macbook]` on MacBook Air.

### VM storage paths — `vars.yml`
```yaml
vm_path_master: "~/K8s_VMs/kmaster"   # lb + masters on Mac mini
vm_path_worker: "~/K8s_VMs/kworker"   # workers on respective host
```

## Usage

### Deploy
```bash
bash deploy.sh             # full deployment
bash deploy.sh --dry-run   # preview changes without applying
```

### Teardown
```bash
bash teardown.sh             # destroy all VMs and reset cluster (prompts for confirmation)
bash teardown.sh --dry-run   # preview what would be destroyed
```

### Verify cluster
```bash
kubectl get nodes -o wide
```

Run directly on MacBook Air — kubeconfig is set up by `setup_foundation.yml`.

## Idempotent — Safe to Re-run

Re-running `deploy.sh` on an already running cluster skips all steps:
- VMs reachable → skip `vagrant up`
- kubeadm installed → skip package install
- Node in cluster → skip kubeadm init/join

## Adding/Removing Nodes

1. Update `inventory.ini` — add node to `[macmini]` or `[macbook]` and the appropriate role group
2. Update `vars.yml` if IPs change
3. Run `bash deploy.sh`
