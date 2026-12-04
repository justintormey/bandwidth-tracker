#!/usr/bin/env bash
# Deploy the real-time dashboard (live feed + web server) to an OpenWrt/GL.iNet
# router. Serves on :8088, separate from the admin UI. Auth is yours (key/agent
# or wrap with sshpass) — no credentials in this repo.
#
# Examples:
#   ROUTER=root@192.168.1.1 ./scripts/deploy-dashboard.sh
#   CAP=1000 IFACE=eth1 PORT=8088 ./scripts/deploy-dashboard.sh   # plan speed in Mbps, WAN interface, port
#   SSHPASS=... SSH_CMD="sshpass -e ssh" ROUTER=root@192.168.1.1 ./scripts/deploy-dashboard.sh
set -euo pipefail

ROUTER="${ROUTER:-root@192.168.1.1}"
SSH="${SSH_CMD:-ssh}"
SSHOPTS="${SSH_OPTS:--o StrictHostKeyChecking=accept-new -o ConnectTimeout=8}"
PORT="${PORT:-8088}"
HERE="$(cd "$(dirname "$0")/.." && pwd)"

echo ">> Deploying dashboard to ${ROUTER} (port ${PORT})"
$SSH $SSHOPTS "$ROUTER" 'mkdir -p /root/wanmon/www'
$SSH $SSHOPTS "$ROUTER" 'cat > /root/wanmon/wandash.sh'     < "$HERE/dashboard/src/wandash.sh"
$SSH $SSHOPTS "$ROUTER" 'cat > /etc/init.d/wandash'         < "$HERE/dashboard/src/wandash.init"
$SSH $SSHOPTS "$ROUTER" 'cat > /root/wanmon/www/index.html' < "$HERE/dashboard/www/index.html"
$SSH $SSHOPTS "$ROUTER" "
  chmod +x /root/wanmon/wandash.sh /etc/init.d/wandash
  sed -i 's|^DASH_PORT=.*|DASH_PORT=${PORT}|' /etc/init.d/wandash
  ${IFACE:+sed -i 's|^IFACE=.*|IFACE=${IFACE}|' /root/wanmon/wandash.sh}
  ${CAP:+sed -i 's|^CAP=.*|CAP=${CAP}|' /root/wanmon/wandash.sh}
  /etc/init.d/wandash enable
  /etc/init.d/wandash stop  >/dev/null 2>&1
  /etc/init.d/wandash start
  sleep 4
  echo -n '   live.json: '; head -c 120 /tmp/wandash/www/live.json 2>/dev/null || echo MISSING
  echo
  echo -n '   listening :${PORT}: '; (netstat -ltn 2>/dev/null || ss -ltn 2>/dev/null) | grep -q ':${PORT}' && echo YES || echo NO
"
echo ">> Dashboard at http://<router-ip>:${PORT}/  (open it on a tablet and add it to the home screen)"
