#!/usr/bin/env bash
# Pull wanmon.csv from the router and summarize CONCURRENT usage to answer the
# only question that matters for plan sizing: do you ever sustain > ~1 Gbps?
#
# Usage:
#   ROUTER=root@192.168.1.1 ./scripts/analyze.sh            # pull live from router
#   ./scripts/analyze.sh path/to/wanmon.csv                 # analyze a local copy
set -euo pipefail

if [[ "${1:-}" && -f "${1:-}" ]]; then
  CSV="$1"
else
  ROUTER="${ROUTER:-root@192.168.1.1}"
  SSH="${SSH_CMD:-ssh}"
  CSV="$(mktemp)"; trap 'rm -f "$CSV"' EXIT
  $SSH -o StrictHostKeyChecking=accept-new -o ConnectTimeout=8 "$ROUTER" \
    'cat /root/wanmon/wanmon.csv' > "$CSV"
fi

awk -F, 'NR>1 {
  rows++; dgb+=$2; ugb+=$3; samp+=$6; s5+=$7; s7+=$8; s9+=$9
  if ($4>pdown) pdown=$4
  if ($5>pup)   pup=$5
}
END {
  if (rows==0) { print "No hourly data yet — the logger writes one row at the top of each hour."; exit }
  printf "Hours logged:             %d  (~%.1f days)\n", rows, rows/24
  printf "Total down / up:          %.1f GB / %.1f GB\n", dgb, ugb
  printf "Peak download (any 5s):   %d Mbps\n", pdown
  printf "Peak upload   (any 5s):   %d Mbps\n", pup
  printf "5s windows >= 500 Mbps:   %d\n", s5
  printf "5s windows >= 750 Mbps:   %d\n", s7
  printf "5s windows >= 940 Mbps:   %d   <-- the 1G-vs-2G decider\n", s9
  print  "-----------------------------------------------------------"
  if (s9==0)
    print "VERDICT: nothing ever sustained >1 Gbps. A 1 Gbps plan would feel\n         identical to 2 Gbps here -> DOWNGRADE and save the money."
  else if (s9 < rows*0.5)
    printf "VERDICT: only %d short windows crossed 1 Gbps. 2 Gbps is marginal —\n         keep it only if those moments matter to you.\n", s9
  else
    print "VERDICT: you regularly sustain >1 Gbps -> KEEP the 2 Gbps plan."
}' "$CSV"
