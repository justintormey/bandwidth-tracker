#!/bin/sh
# wandash.sh — live dashboard feed for the real-time network-load display.
# Samples the WAN counters once per second and writes www/live.json on the
# shape in dashboard/live.sample.json (current down/up Mbps, rolling peaks,
# ~3-min history, level, online). Atomic writes so the web server never serves
# a half-written file. Runs as a procd instance (see wandash.init).
#
# REQUIRES OpenWrt/GL.iNet (root shell, procd, /sys counters) — see README.

IFACE="${IFACE:-eth1}"
DIR=/tmp/wandash                 # memory, not flash: these files are rewritten every second
WWW=$DIR/www
HIST=$DIR/dash_hist.csv          # rolling "t,d,u" lines (survives a respawn, not a reboot)
LIVE=$WWW/live.json
TMPJ=$WWW/.live.json.tmp
TMPH=$DIR/.dash_hist.tmp
PIDF=$DIR/wandash.pid
INTERVAL="${INTERVAL:-1}"        # seconds between samples
CAP="${CAP:-1000}"              # your plan speed in Mbps
N=180                            # history points to keep (~3 min at 1s)
LO=500; HI=940                  # level thresholds (Mbps, download): ok<LO, busy, saturated>=HI
RX=/sys/class/net/$IFACE/statistics/rx_bytes
TX=/sys/class/net/$IFACE/statistics/tx_bytes
CARRIER=/sys/class/net/$IFACE/carrier

mkdir -p $WWW
echo $$ > $PIDF
[ -f "$HIST" ] || : > "$HIST"
prx=$(cat $RX); ptx=$(cat $TX)

while :; do
  sleep $INTERVAL
  crx=$(cat $RX 2>/dev/null) || continue
  ctx=$(cat $TX 2>/dev/null) || continue
  ts=$(date +%s)
  online=0; [ "$(cat $CARRIER 2>/dev/null)" = "1" ] && online=1
  awk -v prx="$prx" -v ptx="$ptx" -v crx="$crx" -v ctx="$ctx" -v iv="$INTERVAL" \
      -v ts="$ts" -v cap="$CAP" -v n="$N" -v online="$online" -v lo="$LO" -v hi="$HI" \
      -v HISTOUT="$TMPH" -v JSONOUT="$TMPJ" '
    BEGIN{ md=(crx-prx)*8/iv/1e6; if(md<0)md=0; mu=(ctx-ptx)*8/iv/1e6; if(mu<0)mu=0 }
    { lines[++nl]=$0 }
    END{
      lines[++nl]=ts","sprintf("%.1f",md)","sprintf("%.1f",mu)
      start=nl-n+1; if(start<1)start=1
      ja=""; pd=0; pu=0
      for(i=start;i<=nl;i++){
        print lines[i] > HISTOUT
        split(lines[i],a,",")
        if(a[2]+0>pd)pd=a[2]+0
        if(a[3]+0>pu)pu=a[3]+0
        sep=""; if(ja!="")sep=","
        ja=ja sep "{\"t\":" a[1] ",\"d\":" a[2] ",\"u\":" a[3] "}"
      }
      lvl=(md>=hi?"saturated":(md>=lo?"busy":"ok"))
      printf "{\"ts\":%d,\"down_mbps\":%.1f,\"up_mbps\":%.1f,\"peak_down_mbps\":%.1f,\"peak_up_mbps\":%.1f,\"capacity_down_mbps\":%d,\"capacity_up_mbps\":%d,\"online\":%s,\"level\":\"%s\",\"history\":[%s]}\n", ts,md,mu,pd,pu,cap,cap,(online?"true":"false"),lvl,ja > JSONOUT
      close(HISTOUT); close(JSONOUT)
    }' "$HIST"
  mv "$TMPH" "$HIST" 2>/dev/null
  mv "$TMPJ" "$LIVE" 2>/dev/null
  prx=$crx; ptx=$ctx
done
