#!/bin/sh
# wanmon.sh — WAN concurrent-throughput logger for OpenWrt / GL.iNet routers.
#
# Samples the WAN interface byte counters every INTERVAL seconds and, once per
# hour, appends ONE summary row to wanmon.csv capturing how much SIMULTANEOUS
# bandwidth was actually in use — peak throughput and how many short windows
# crossed key rate thresholds — NOT just total bytes transferred.
#
# Why: total GB/month tells you how much you downloaded; it does NOT tell you
# whether you ever needed more than 1 Gbps. Only peak concurrent throughput
# answers that. See README.md.
#
# Runs as a procd service (see wanmon.init). Persistent log, tiny footprint.
#
# REQUIRES an OpenWrt-based router (e.g. GL.iNet) with root shell, procd, and
# /sys/class/net counters. NOT portable to stock consumer firmware
# (Netgear, Asus and so on): those have no shell to run it on.

IFACE="${IFACE:-eth1}"          # WAN interface; `ip route | grep default` on the router shows yours
DIR=/root/wanmon
LOG=$DIR/wanmon.csv
PIDF=$DIR/wanmon.pid
INTERVAL="${INTERVAL:-5}"       # seconds between samples
RX=/sys/class/net/$IFACE/statistics/rx_bytes   # rx = download (from internet)
TX=/sys/class/net/$IFACE/statistics/tx_bytes   # tx = upload   (to internet)

mkdir -p $DIR
echo $$ > $PIDF
[ -f "$LOG" ] || echo "hour,down_GB,up_GB,peak_down_mbps,peak_up_mbps,samples,n_ge500,n_ge750,n_ge940" > "$LOG"

prx=$(cat $RX); ptx=$(cat $TX)
cur=$(date +%Y-%m-%dT%H)
dsum=0; usum=0; pd=0; pu=0; n=0; n5=0; n7=0; n9=0

while :; do
  sleep $INTERVAL
  nrx=$(cat $RX 2>/dev/null) || continue
  ntx=$(cat $TX 2>/dev/null) || continue
  dd=$((nrx - prx)); du=$((ntx - ptx)); prx=$nrx; ptx=$ntx
  [ $dd -lt 0 ] && dd=0          # guard counter reset (reboot / iface flap)
  [ $du -lt 0 ] && du=0
  md=$((dd * 8 / INTERVAL / 1000000)); mu=$((du * 8 / INTERVAL / 1000000))  # Mbps
  dsum=$((dsum + dd)); usum=$((usum + du)); n=$((n + 1))
  [ $md -gt $pd ] && pd=$md      # peak-hold this hour
  [ $mu -gt $pu ] && pu=$mu
  [ $md -ge 500 ] && n5=$((n5 + 1))
  [ $md -ge 750 ] && n7=$((n7 + 1))
  [ $md -ge 940 ] && n9=$((n9 + 1))   # >= ~1 Gbps : the metric that decides 1G vs 2G
  h=$(date +%Y-%m-%dT%H)
  if [ "$h" != "$cur" ]; then    # hour rollover -> flush one summary row
    dgb=$(awk "BEGIN{printf \"%.2f\", $dsum/1000000000}")
    ugb=$(awk "BEGIN{printf \"%.2f\", $usum/1000000000}")
    echo "$cur,$dgb,$ugb,$pd,$pu,$n,$n5,$n7,$n9" >> "$LOG"
    cur=$h; dsum=0; usum=0; pd=0; pu=0; n=0; n5=0; n7=0; n9=0
  fi
done
