#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")"

export HOMEBREW_NO_AUTO_UPDATE=1
export HOMEBREW_NO_ENV_HINTS=1

DRY_RUN=""
if [[ "${1:-}" == "--dry-run" ]]; then
  DRY_RUN="--check"
  echo "→ Dry-run mode — no changes will be made."
else
  read -p "⚠️  This will destroy all VMs and reset the cluster. Are you sure? (yes/no): " confirm
  [ "$confirm" != "yes" ] && echo "Aborted." && exit 0
fi

echo "→ Running teardown..."
ansible-playbook -i inventory.ini playbooks/teardown.yml $DRY_RUN

echo "→ Restarting VMware Fusion on controller..."
osascript -e 'quit app "VMware Fusion"' 2>/dev/null || true
sleep 3
open -a "VMware Fusion"

echo "→ Restarting VMware Fusion on remote hosts..."
python3 - << 'PYEOF'
import json, re, subprocess

with open('inventory.ini') as f:
    content = f.read()

m = re.search(r'remote_hosts=(\{.+\})', content)
if not m:
    exit(0)

for ip, creds in json.loads(m.group(1)).items():
    subprocess.run(
        f"sshpass -p '{creds['pass']}' ssh -o StrictHostKeyChecking=no {creds['user']}@{ip} "
        f"\"osascript -e 'quit app \\\"VMware Fusion\\\"' 2>/dev/null || true; sleep 3; open -a 'VMware Fusion'\"",
        shell=True
    )
PYEOF

echo "✓ Done."
