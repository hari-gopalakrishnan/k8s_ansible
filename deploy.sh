#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")"

export HOMEBREW_NO_AUTO_UPDATE=1
export HOMEBREW_NO_ENV_HINTS=1
VAULT_PASS=".vault_pass"

if [ ! -f "$VAULT_PASS" ]; then
    echo "Error: $VAULT_PASS not found."
    exit 1
fi

# ── Parse VM paths and remote hosts ───────────────────────────────────────────
# We use ansible-inventory to get the resolved variables (including vault)
INVENTORY_JSON=$(ansible-inventory -i inventory.ini --list --vault-password-file "$VAULT_PASS")

export VM_PATH_MASTER=$(echo "$INVENTORY_JSON" | python3 -c "import sys, json; print(json.load(sys.stdin)['all']['vars'].get('vm_path_master', ''))")
export VM_PATH_WORKER=$(echo "$INVENTORY_JSON" | python3 -c "import sys, json; print(json.load(sys.stdin)['all']['vars'].get('vm_path_worker', ''))")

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
python3 - << PYEOF
import json, subprocess, sys

inventory = json.loads('''$INVENTORY_JSON''')
hosts = inventory['all']['vars'].get('remote_hosts', {})

if not isinstance(hosts, dict):
    # If it's a string (from INI), it might need parsing, but ansible-inventory should have resolved it to a dict if it was Jinja or JSON
    if isinstance(hosts, str):
        import json as json_parser
        try:
            hosts = json_parser.loads(hosts)
        except:
            hosts = {}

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
ansible-playbook -i inventory.ini site.yml $DRY_RUN --vault-password-file "$VAULT_PASS"
