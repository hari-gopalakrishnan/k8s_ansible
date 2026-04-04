#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")"

HOST=$(grep 'remote_host' inventory.ini | awk -F'=' '{print $2}' | tr -d ' ')
HOST_USER=$(grep 'remote_user' inventory.ini | awk -F'=' '{print $2}' | tr -d ' ')
HOST_PASS=$(grep 'remote_pass' inventory.ini | awk -F'=' '{print $2}' | tr -d ' ')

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

echo "→ Restarting VMware Fusion on remote host..."
sshpass -p "$HOST_PASS" ssh -o StrictHostKeyChecking=no "${HOST_USER}@${HOST}" \
  "osascript -e 'quit app \"VMware Fusion\"' 2>/dev/null || true; sleep 3; open -a 'VMware Fusion'" 2>/dev/null || true

echo "✓ Done."
