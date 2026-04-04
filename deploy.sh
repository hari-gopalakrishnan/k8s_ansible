#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")"

export HOMEBREW_NO_AUTO_UPDATE=1
export HOMEBREW_NO_ENV_HINTS=1

# ── Parse VM paths and remote hosts from inventory.ini ────────────────────────
export VM_PATH_MASTER=$(grep 'vm_path_master' inventory.ini | awk -F'=' '{print $2}' | tr -d ' ')
export VM_PATH_WORKER=$(grep 'vm_path_worker' inventory.ini | awk -F'=' '{print $2}' | tr -d ' ')

DRY_RUN=""
if [[ "${1:-}" == "--dry-run" ]]; then
  DRY_RUN="--check"
  echo "→ Dry-run mode — no changes will be made."
fi

# ── Check / install tools locally ─────────────────────────────────────────────
for tool in ansible vagrant; do
  if ! command -v $tool &>/dev/null; then
    echo "→ $tool not found locally, installing via brew..."
    brew install $tool
  else
    echo "✓ $tool already installed locally"
  fi
done

# ── Check / install vagrant on all remote hosts ───────────────────────────────
python3 - << 'PYEOF'
import json, re, subprocess, sys

with open('inventory.ini') as f:
    content = f.read()

m = re.search(r'remote_hosts=(\{.+\})', content)
if not m:
    sys.exit(0)

hosts = json.loads(m.group(1))
for ip, creds in hosts.items():
    user, passwd = creds['user'], creds['pass']
    print(f"→ Checking vagrant on remote host ({ip})...")
    escaped = passwd.replace("'", "'\\''")
    cmd = f"""sshpass -p '{escaped}' ssh -o StrictHostKeyChecking=no {user}@{ip} bash << 'EOF'
eval "$(/opt/homebrew/bin/brew shellenv)"
if command -v vagrant &>/dev/null; then
  echo "✓ vagrant already installed on {ip}"
else
  brew install --cask vagrant && echo "→ vagrant installed on {ip}"
fi
EOF"""
    subprocess.run(cmd, shell=True)
PYEOF

# ── Run Ansible ───────────────────────────────────────────────────────────────
echo "→ Running Ansible playbook..."
ansible-playbook -i inventory.ini site.yml $DRY_RUN
