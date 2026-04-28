# -*- mode: ruby -*-
# vi: set ft=ruby :
require 'fileutils'
ENV['VAGRANT_DEFAULT_PROVIDER'] = 'vmware_desktop'

def vm_path_for(node_name)
  if node_name.start_with?('worker')
    base = File.expand_path(ENV['VM_PATH_WORKER'] || '~/K8s_VMs/kworker')
  else
    base = File.expand_path(ENV['VM_PATH_MASTER'] || '~/K8s_VMs/kmaster')
  end
  dir = "#{base}/#{node_name}.vmwarevm"
  FileUtils.mkdir_p(dir)
  dir
end

# Parse cluster nodes from inventory.ini — edit specs there, not here
inventory_file = File.join(File.dirname(__FILE__), 'inventory.ini')
inventory_content = File.read(inventory_file)

# Parse vm_defaults dict
defaults = {}
if inventory_content =~ /vm_defaults=(\{.+\})/
  require 'json'
  defaults = JSON.parse($1)
end

# Parse admin password from vault via ansible-inventory
begin
  vault_pass_file = File.join(File.dirname(__FILE__), '.vault_pass')
  inventory_json = `ansible-inventory -i inventory.ini --list --vault-password-file #{vault_pass_file}`
  parsed_inventory = JSON.parse(inventory_json)
  ADMIN_PASSWORD = parsed_inventory['all']['vars']['vault_ansible_password'] || 'admin'
rescue
  ADMIN_PASSWORD = 'admin'
end

CLUSTER_NODES = inventory_content.lines.filter_map do |line|
  next unless line =~ /^\w.*ansible_host=/
  next if line =~ /ansible_connection=local/
  parts = line.split
  vars = parts[1..].each_with_object({}) { |p, h| k, v = p.split('=', 2); h[k] = v&.strip }
  hostname = parts[0].strip
  role = vars['vm_role'] || 'worker'
  d = defaults[role] || {}
  { name: hostname.sub(/^k/, ''), hostname: hostname, ip: vars['ansible_host'],
    cpus: (vars['vm_cpus'] || d['cpus']).to_i,
    mem:  (vars['vm_mem']  || d['mem']).to_s.gsub(/GB$/i, '').to_i * 1024,
    disk: (vars['vm_disk'] || d['disk']) }
end

Vagrant.configure("2") do |config|
  config.vm.box = "bento/ubuntu-22.04"
  config.vm.boot_timeout = 600
  config.vm.synced_folder ".", "/vagrant", disabled: true
  config.ssh.insert_key = false
  config.ssh.private_key_path = File.expand_path("~/.vagrant.d/insecure_private_key")

  config.vm.provision "shell", inline: <<-SHELL
    useradd -m -s /bin/bash admin
    echo "admin:#{ADMIN_PASSWORD}" | chpasswd
    usermod -aG sudo admin
    echo "admin ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/admin

    # Fix IP: disable cloud-init networking, set static IP on eth0
    mkdir -p /etc/cloud/cloud.cfg.d
    echo 'network: {config: disabled}' > /etc/cloud/cloud.cfg.d/99-disable-network-config.cfg
    rm -f /etc/netplan/01-netcfg.yaml /etc/netplan/50-cloud-init.yaml
    NODE_CIDR=$(ip -4 addr show eth1 | grep -oP '(?<=inet )[\d.]+/\d+' | head -1)
    NODE_IP=${NODE_CIDR%%/*}
    if [ -n "$NODE_CIDR" ]; then
      cat > /etc/netplan/99-static.yaml << EOF
network:
  version: 2
  ethernets:
    eth0:
      dhcp4: true
      dhcp4-overrides:
        route-metric: 200
    eth1:
      dhcp4: no
      addresses: [$NODE_CIDR]
      nameservers:
        addresses: [8.8.8.8, 8.8.4.4]
EOF
      chmod 600 /etc/netplan/99-static.yaml
      netplan apply 2>/dev/null || true
      # Gratuitous ARP to announce IP to network
      sleep 2
      arping -c 3 -A -I eth1 $NODE_IP 2>/dev/null || true
    fi
    # Set kubelet node-ip to match
    echo "KUBELET_EXTRA_ARGS=--node-ip=$NODE_IP" > /etc/default/kubelet
  SHELL

  CLUSTER_NODES.each do |node|
    config.vm.define node[:name] do |nodeconfig|
      nodeconfig.vm.hostname = node[:hostname]
      nodeconfig.vm.network "public_network", ip: node[:ip]

      nodeconfig.vm.provider "vmware_desktop" do |v|
        v.vmx["numvcpus"] = node[:cpus].to_s
        v.vmx["memsize"]  = node[:mem].to_s
        v.vmx["ethernet0.connectiontype"] = "nat"
        v.vmx["ethernet1.connectiontype"] = "bridged"
        v.vmx["ethernet1.vnet"] = "vmnet0"
        v.vmx["scsi0:0.size"] = node[:disk]
        v.clone_directory = vm_path_for(node[:name])
        v.gui = true
      end
    end
  end
end
