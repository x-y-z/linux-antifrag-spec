#!/bin/bash
# fastpath_bench.sh OUT [REPS] — the fast-path cost of the two-level prototype, measured before anything else (findings/25 TODO):
# order-0 anonymous faults at 1 and 8 threads (pcp allocation/free, refill under zone->lock) and a file create/unlink loop
# (slab growth = the non-movable claim path), REPS (default 5) rounds of every configuration, the configurations interleaved
# so that drift over the run hits all of them alike. Production-form sysctls first (as suite_wm26.sh with rsv32 wm strict acct).
# On a kernel with the middle level (vm.steer_h exists) the configurations are
#   off    vm.steer_pcp_recheck=0 vm.steer_h=0     64 KiB pageblocks, region rules only, stock pcp path
#   pcp    vm.steer_pcp_recheck=1 vm.steer_h=0     + the label re-check on the pcp allocation path (patch 20)
#   full   vm.steer_pcp_recheck=1 vm.steer_h=15    + the two-level rules (patch 20)
# and on any other kernel the single configuration `v2`. One JSON line per measurement in OUT/fastpath.jsonl.
set -u
OUT=$1; REPS=${2:-5}; G=$(cd "$(dirname "$0")" && pwd); mkdir -p "$OUT"
W=/var/tmp/fpb; mkdir -p $W; gcc -O2 -pthread -o $W/fault_bench "$G/fault_bench.c" || exit 1
sysctl -w vm.steer_nonmovable=65545 vm.steer_reserve=32 vm.steer_reserve_strict=1 vm.steer_wm_blocks=32 vm.steer_wm_account=1 vm.steer_refuse_kswapd=1 > /dev/null
[ -n "${MINFREE:-}" ] && sysctl -w vm.min_free_kbytes=$MINFREE > /dev/null
echo never > /sys/kernel/mm/transparent_hugepage/enabled
if sysctl -n vm.steer_h > /dev/null 2>&1; then CFGS="off pcp full"; else CFGS="v2"; fi
{ uname -r; sysctl vm.min_free_kbytes vm.steer_nonmovable vm.steer_reserve 2>/dev/null; head -2 /sys/kernel/debug/steer; echo "configs: $CFGS reps: $REPS"; } > "$OUT/fastpath-env.txt"
setcfg() { case $1 in
  off)  sysctl -w vm.steer_pcp_recheck=0 vm.steer_h=0 > /dev/null ;;
  pcp)  sysctl -w vm.steer_pcp_recheck=1 vm.steer_h=0 > /dev/null ;;
  full) sysctl -w vm.steer_pcp_recheck=1 vm.steer_h=15 > /dev/null ;;
  esac; }
cnt() { awk -v k="$1" '$1==k{print $2}' /sys/kernel/debug/steer 2>/dev/null; }
for rep in $(seq 1 $REPS); do for c in $CFGS; do
  setcfg $c
  for t in 1 8; do
    j=$($W/fault_bench anon $t 8 256); echo "{\"cfg\":\"$c\",\"rep\":$rep,${j#\{}" >> "$OUT/fastpath.jsonl"
  done
  c0=$(cnt claim_tainted_1); p0=$(cnt picks)
  j=$($W/fault_bench files 200000 $W/files); c1=$(cnt claim_tainted_1); p1=$(cnt picks)
  echo "{\"cfg\":\"$c\",\"rep\":$rep,\"claims_1\":$(( ${c1:-0} - ${c0:-0} )),\"picks\":$(( ${p1:-0} - ${p0:-0} )),${j#\{}" >> "$OUT/fastpath.jsonl"
done; done
cat /sys/kernel/debug/steer > "$OUT/fastpath-steer-end.txt" 2>/dev/null
grep -E '^(pcp_stale|claim_|mov_.*_1 |walk_miss|relabel|merge|viol)' /sys/kernel/debug/steer | tr '\n' ' ' >> "$OUT/fastpath-env.txt"
touch "$OUT/DONE"
