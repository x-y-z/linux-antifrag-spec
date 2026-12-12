#!/bin/bash
# suite_l0fp36.sh ARM OUT [SCALE] — the fast-path cost of the level-0 packing rule (patch 25; findings/36 §6), in the calling
# convention of host/run-arm-wm.sh. One guest on the `hier25` build, production-form sysctls, vm.min_free_kbytes pinned, THP off;
# REPS (default 9) interleaved rounds of
#   h15   vm.steer_h=15   the prototype, level 0 in free-list order
#   h47   vm.steer_h=47   + the level-0 rule (pick from the fullest partly free labelled unit)
#   pack  vm.steer_h=15 with vm.steer_nonmovable bit 4 (patch 3's budgeted pick over the list head)
# each measured with fault_bench files 200000 (slab growth and release: non-movable order-0/1 requests), loopback iperf3 with
# 8 streams for IPERF_T s (default 10) and fault_bench anon 8 threads 4 s (movable faults, the control). One JSON line per
# measurement in OUT/l0fp.jsonl with the deltas of the level-0 counters. Writes OUT/DONE.
set -u
ARM=$1; OUT=$2; G=$(cd "$(dirname "$0")" && pwd); mkdir -p "$OUT"; REPS=${REPS:-9}; IPERF_T=${IPERF_T:-10}
exec > "$OUT/suite.log" 2>&1
W=/var/tmp/l0fp; mkdir -p $W; gcc -O2 -pthread -o $W/fault_bench "$G/fault_bench.c" || exit 1
sysctl -w vm.steer_nonmovable=65545 vm.steer_reserve=32 vm.steer_reserve_strict=1 vm.steer_wm_blocks=32 vm.steer_wm_account=1 vm.steer_refuse_kswapd=1 > /dev/null
sysctl -w vm.min_free_kbytes=${MINFREE:-45056} > /dev/null
echo never > /sys/kernel/mm/transparent_hugepage/enabled
{ uname -a; echo "arm=$ARM script $(basename "$0") reps $REPS iperf_t $IPERF_T"; sysctl vm.min_free_kbytes vm.steer_nonmovable vm.steer_h vm.steer_scan0; head -3 /sys/kernel/debug/steer; } > "$OUT/env.txt"
KEYS="open_0 claim_tainted_1 claim_fresh_1 l0_picks l0_served l0_cache_hits l0_scans l0_scan_blocks l0_scan_empty scan0_cap nm_refused_strict_1 picks"
snapc() { awk -v keys="$KEYS" 'BEGIN{n=split(keys,k," "); for(i=1;i<=n;i++) want[k[i]]=1} ($1 in want)&&NF==2{print $1, $2}' /sys/kernel/debug/steer
          awk '$1=="pgalloc_dma"||$1=="pgalloc_normal"{print $1, $2}' /proc/vmstat; }
delta() { awk 'NR==FNR{a[$1]=$2; next} {printf "%s\"%s\":%d", (n++?",":""), $1, $2-a[$1]}' "$1" "$2"; }
setcfg() { case $1 in
  h47)  sysctl -w vm.steer_h=47 vm.steer_nonmovable=65545 > /dev/null ;;
  pack) sysctl -w vm.steer_h=15 vm.steer_nonmovable=65549 > /dev/null ;;
  *)    sysctl -w vm.steer_h=15 vm.steer_nonmovable=65545 > /dev/null ;;
  esac; }
iperf3 -s -D -p 5201 > /dev/null 2>&1; sleep 1
for r in $(seq 1 $REPS); do for c in h15 h47 pack; do
  setcfg $c
  snapc > $W/c0; j=$($W/fault_bench files 200000 $W/files); snapc > $W/c1
  echo "{\"cfg\":\"$c\",\"round\":$r,${j#\{}" | sed "s/}\$/,$(delta $W/c0 $W/c1)}/" >> "$OUT/l0fp.jsonl"
  snapc > $W/c0
  j=$(iperf3 -c 127.0.0.1 -p 5201 -P 8 -t $IPERF_T -J 2>/dev/null | python3 -I -c 'import json,sys
try: print(json.load(sys.stdin)["end"]["sum_received"]["bits_per_second"])
except Exception: print(0)')
  snapc > $W/c1
  echo "{\"cfg\":\"$c\",\"round\":$r,\"bench\":\"iperf\",\"bits_per_s\":$j,$(delta $W/c0 $W/c1)}" >> "$OUT/l0fp.jsonl"
  snapc > $W/c0; j=$($W/fault_bench anon 8 4 256); snapc > $W/c1
  echo "{\"cfg\":\"$c\",\"round\":$r,${j#\{}" | sed "s/}\$/,$(delta $W/c0 $W/c1)}/" >> "$OUT/l0fp.jsonl"
done; done
pkill iperf3; setcfg h15
grep -E '^zone .*(l0_fill|l0_check|mid_check)' /sys/kernel/debug/steer > "$OUT/l0fp-state.txt"
touch "$OUT/DONE"
