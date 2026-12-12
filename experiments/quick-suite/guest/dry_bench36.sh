#!/bin/bash
# dry_bench36.sh OUT [ROUNDS] — what a refused level-1 claim costs, measured directly (findings/36 §5; TODO "What a refused level-1
# claim costs, and patch 22"). One guest, production-form sysctls; guest/dry_pin36.c holds ZONE_NORMAL in the dry state (no wholly
# free 2 MiB block can form, the zone's memory otherwise free) and is started and killed once per round, so that every
# configuration is measured ROUNDS (default 6) times, interleaved:
#   nodry    the zone as booted                                   (hier25: vm.steer_h=15; any other kernel: its own rules)
#   dry      the zone held dry                                    (vm.steer_h=15)
#   drystamp the same with the per-zone dry stamp of patch 22     (vm.steer_h=31)            hier25 only
#   drytime  the same as dry with vm.steer_refuse_timing=1        (the walk's time, patch 24) hier25 only
# Per configuration and round: loopback iperf3 with 8 streams for IPERF_T s (default 10; socket buffers = non-movable requests of
# orders 0-3, the workload of findings/33 §5.3), fault_bench files 200000 (dentry / inode slab growth) and fault_bench anon 8
# threads for 4 s (movable order-0 faults, the control: the refusal is on the non-movable side only). One JSON line per
# measurement in OUT/dry.jsonl with the deltas of the refusal counters over the measurement and of pgalloc_dma / pgalloc_normal.
set -u
OUT=$1; ROUNDS=${2:-6}; IPERF_T=${IPERF_T:-10}; G=$(cd "$(dirname "$0")" && pwd); mkdir -p "$OUT"
W=/var/tmp/dry36; mkdir -p $W
gcc -O2 -pthread -o $W/fault_bench "$G/fault_bench.c" || exit 1
gcc -O1 -o $W/dry_pin "$G/dry_pin36.c" || exit 1
gcc -O1 -o $W/dry_fill "$G/dry_fill36.c" || exit 1
sysctl -w vm.steer_nonmovable=65545 vm.steer_reserve=32 vm.steer_reserve_strict=1 vm.steer_wm_blocks=32 vm.steer_wm_account=1 vm.steer_refuse_kswapd=1 > /dev/null
sysctl -w vm.min_free_kbytes=${MINFREE:-45056} > /dev/null
echo never > /sys/kernel/mm/transparent_hugepage/enabled
HIER=0; sysctl -n vm.steer_refuse_timing > /dev/null 2>&1 && HIER=1
if [ $HIER = 1 ]; then DRYCFGS="dry drystamp drytime"; else DRYCFGS="dry"; fi
ZS=$(awk '/zone +Normal/{z=1} z&&/start_pfn:/{print $2; exit}' /proc/zoneinfo)
ZN=$(awk '/zone +Normal/{z=1} z&&/spanned/{print $2; exit}' /proc/zoneinfo)
{ uname -r; sysctl vm.min_free_kbytes vm.steer_nonmovable vm.steer_reserve vm.steer_h 2>/dev/null; head -3 /sys/kernel/debug/steer
  echo "normal start_pfn $ZS spanned $ZN rounds $ROUNDS iperf_t $IPERF_T dry configs: $DRYCFGS"; } > "$OUT/dry-env.txt"
KEYS="nm_refused_strict_1 nm_ref1_walks nm_ref1_walk_ns nm_ref1_req nm_ref1_req_served dry1_set dry1_skip nm_claim_walks nm_claim_walk_ns claim_tainted_1 claim_fresh_1 claim_tainted claim_fresh nm_refused_strict fresh_reserve_miss_1 viol_1 viol_2"
snapc() { awk -v keys="$KEYS" 'BEGIN{n=split(keys,k," "); for(i=1;i<=n;i++) want[k[i]]=1} ($1 in want)&&NF==2{print $1, $2}' /sys/kernel/debug/steer 2>/dev/null
          awk '$1=="pgalloc_dma"||$1=="pgalloc_normal"||$1=="allocstall_normal"||$1=="compact_stall"{print $1, $2}' /proc/vmstat; }
delta() { awk 'NR==FNR{a[$1]=$2; next} {printf "%s\"%s\":%d", (n++?",":""), $1, $2-a[$1]}' "$1" "$2"; }
setcfg() { case $1 in
  drystamp) sysctl -w vm.steer_h=31 vm.steer_refuse_timing=0 > /dev/null 2>&1 ;;
  drytime)  sysctl -w vm.steer_h=15 vm.steer_refuse_timing=1 > /dev/null 2>&1 ;;
  *)        sysctl -w vm.steer_h=15 vm.steer_refuse_timing=0 > /dev/null 2>&1 ;;
  esac; }
measure() {   # measure CFG ROUND
  local c=$1 r=$2 j
  setcfg $c
  snapc > $W/c0
  j=$(iperf3 -c 127.0.0.1 -p 5201 -P 8 -t $IPERF_T -J 2>/dev/null | python3 -I -c 'import json,sys
try: print(json.load(sys.stdin)["end"]["sum_received"]["bits_per_second"])
except Exception: print(0)')
  snapc > $W/c1
  echo "{\"cfg\":\"$c\",\"round\":$r,\"bench\":\"iperf\",\"bits_per_s\":$j,$(delta $W/c0 $W/c1)}" >> "$OUT/dry.jsonl"
  snapc > $W/c0; j=$($W/fault_bench files 200000 $W/files); snapc > $W/c1
  echo "{\"cfg\":\"$c\",\"round\":$r,${j#\{}" | sed "s/}\$/,$(delta $W/c0 $W/c1)}/" >> "$OUT/dry.jsonl"
  snapc > $W/c0; j=$($W/fault_bench anon 8 4 256); snapc > $W/c1
  echo "{\"cfg\":\"$c\",\"round\":$r,${j#\{}" | sed "s/}\$/,$(delta $W/c0 $W/c1)}/" >> "$OUT/dry.jsonl"
}
iperf3 -s -D -p 5201 > /dev/null 2>&1; sleep 1
for r in $(seq 1 $ROUNDS); do
  measure nodry $r
  ( setsid $W/dry_pin $ZS $((ZS + ZN)) > $W/pin.out 2>> "$OUT/dry-pin.err" < /dev/null & )
  for i in $(seq 1 180); do [ -s $W/pin.out ] && break; sleep 1; done
  echo "{\"round\":$r,\"pin\":$(cat $W/pin.out)}" >> "$OUT/dry-pin.jsonl"
  # use up the non-movable side's own labelled units in the zone, so that the measurements start in the dry state
  $W/fault_bench files 200000 $W/files > /dev/null
  # ... and the free pages inside them (guest/dry_fill36.c: pipe buffers, until the zone below starts to serve them)
  ( setsid $W/dry_fill ${FILL_STOP:-4096} > $W/fill.out 2>> "$OUT/dry-pin.err" < /dev/null & )
  for i in $(seq 1 120); do [ -s $W/fill.out ] && break; sleep 1; done
  echo "{\"round\":$r,\"fill\":$(cat $W/fill.out)}" >> "$OUT/dry-fill.jsonl"
  { echo "### round $r dry"; grep -E '^zone|^levels' /sys/kernel/debug/steer | cut -c1-400; grep -A3 'zone +Normal' /proc/buddyinfo; cat /proc/buddyinfo; } >> "$OUT/dry-state.txt"
  for c in $DRYCFGS; do measure $c $r; done
  pkill -x dry_fill; rm -f $W/fill.out
  pkill -x dry_pin; for i in $(seq 1 60); do pgrep -x dry_pin > /dev/null || break; sleep 1; done
  rm -f $W/pin.out; sleep 3
done
pkill iperf3
cat /sys/kernel/debug/steer > "$OUT/dry-steer-end.txt" 2>/dev/null
touch "$OUT/DONE"
