#!/usr/bin/env bash
# Deploy the WAN bandwidth logger to an OpenWrt / GL.iNet router over SSH.
#
# Auth is YOUR responsibility (SSH key, ssh-agent, or wrap with sshpass) — no
# credentials are stored in this repo.
#
# Examples:
#   ROUTER=root@192.168.1.1 ./scripts/deploy.sh
#   SSHPASS=... SSH_CMD="sshpass -e ssh" ROUTER=root@192.168.1.1 ./scripts/deploy.sh
#   IFACE=eth1 ROUTER=root@router.lan ./scripts/deploy.sh
set -euo pipefail

ROUTER="${ROUTER:-root@192.168.1.1}"
SSH="${SSH_CMD:-ssh}"
SSHOPTS="-o StrictHostKeyChecking=accept-new -o ConnectTimeout=8"
HERE="$(cd "$(dirname "$0")/.." && pwd)"

echo ">> Deploying wanmon to ${ROUTER} (WAN iface: ${IFACE:-eth1})"

$SSH $SSHOPTS "$ROUTER" 'mkdir -p /root/wanmon'
# Transfer via stdin -> `cat >` (dropbear-safe; no scp/sftp subsystem needed).
$SSH $SSHOPTS "$ROUTER" 'cat > /root/wanmon/wanmon.sh' < "$HERE/src/wanmon.sh"
$SSH $SSHOPTS "$ROUTER" 'cat > /etc/init.d/wanmon'      < "$HERE/src/wanmon.init"

$SSH $SSHOPTS "$ROUTER" "
  chmod +x /root/wanmon/wanmon.sh /etc/init.d/wanmon
  ${IFACE:+sed -i \"s|^IFACE=.*|IFACE=\\\"${IFACE}\\\"|\" /root/wanmon/wanmon.sh}
  /etc/init.d/wanmon enable
  /etc/init.d/wanmon stop  >/dev/null 2>&1
  rm -f /root/wanmon/wanmon.pid
  /etc/init.d/wanmon start
  sleep 3
  P=\$(cat /root/wanmon/wanmon.pid 2>/dev/null)
  if [ -n \"\$P\" ] && kill -0 \"\$P\" 2>/dev/null; then
    echo \"   wanmon ALIVE (pid \$P), boot-enabled.\"
  else
    echo \"   ERROR: wanmon did not start\" >&2; exit 1
  fi
"
echo ">> Done. One summary row accrues to /root/wanmon/wanmon.csv at the top of each hour."
echo ">> Read it later with: ROUTER=${ROUTER} ./scripts/analyze.sh"
