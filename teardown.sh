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

DRY_RUN=""
if [[ "${1:-}" == "--dry-run" ]]; then
  DRY_RUN="--check"
  echo "→ Dry-run mode — no changes will be made."
else
  read -p "⚠️  This will destroy all VMs and reset the cluster. Are you sure? (yes/no): " confirm
  [ "$confirm" != "yes" ] && echo "Aborted." && exit 0
fi

# ── Get inventory for remote host processing ──────────────────────────────────
INVENTORY_JSON=$(ansible-inventory -i inventory.ini --list --vault-password-file "$VAULT_PASS")

echo "→ Running teardown playbook..."
ansible-playbook -i inventory.ini playbooks/teardown.yml $DRY_RUN --vault-password-file "$VAULT_PASS"

echo "→ Restarting VMware Fusion on controller..."
osascript -e 'quit app "VMware Fusion"' 2>/dev/null || true
sleep 3
open -a "VMware Fusion"

echo "→ Restarting VMware Fusion on remote hosts..."
python3 - << PYEOF
import json, subprocess

inventory = json.loads('''$INVENTORY_JSON''')
hosts = inventory['all']['vars'].get('remote_hosts', {})

if not isinstance(hosts, dict):
    if isinstance(hosts, str):
        import json as json_parser
        try: hosts = json_parser.loads(hosts)
        except: hosts = {}

for ip, creds in hosts.items():
    user, passwd = creds['user'], creds['pass']
    print(f"→ Restarting VMware Fusion on {ip}...")
    escaped = passwd.replace("'", "'\\''")
    cmd = f"sshpass -p '{escaped}' ssh -o StrictHostKeyChecking=no {user}@{ip} \"osascript -e 'quit app \\\"VMware Fusion\\\"' 2>/dev/null || true; sleep 3; open -a 'VMware Fusion'\""
    subprocess.run(cmd, shell=True)
PYEOF

echo "✓ Done."
