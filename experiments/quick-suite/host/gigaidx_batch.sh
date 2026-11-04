#!/bin/bash
# gigaidx_batch.sh BATCHNAME SPEC...      SPEC = ARM:REP:PORT:MAXT:KERNEL — the batches of findings/17 (GigaBlocks index runs).
# Host rule (2026-11-04, several sessions run batches at once): count the guests already running (pgrep -af qemu-system minus the
# pgrep shell), launch only when running + this batch <= 8 small guests, otherwise re-check every 10 min; at most 4 guests per
# batch; cost figures are compared only within a batch. Every guest runs host/run-arm-gigaidx.sh (guest/suite_gigaidx.sh) under
# `sg kvm`; logs in results/logs/<arm>-run<rep>.log and results/logs/gigaidx-<batch>.log. Run from anywhere:
#   nohup ./host/gigaidx_batch.sh A gigaagecap:3:2371:16200:giga gigaidxagecap:1:2372:16200:gigaidx ... > /dev/null 2>&1 &
set -u
HERE=$(cd "$(dirname "$0")" && pwd); ROOT=$(dirname "$HERE"); cd "$ROOT"
BATCH=$1; shift
mkdir -p results/logs
LOG=$ROOT/results/logs/gigaidx-$BATCH.log
log() { echo "[gigaidx $(date '+%F %T') $BATCH] $*" | tee -a "$LOG"; }
N=$#
[ $N -le 4 ] || { log "refusing: $N guests in one batch (max 4)"; exit 2; }
while :; do
  running=$(( $(pgrep -af qemu-system | grep -vc pgrep) ))
  big=$(pgrep -af qemu-system | grep -v pgrep | grep -c -- '-m 64G')   # a 64 GiB guest counts as 2
  if [ $((running + big + N)) -le 8 ]; then break; fi
  log "host has $running guests ($big large); need room for $N — waiting 10 min"; sleep 600
done
log "launching $N guests next to $running other guest(s): $*"
pids=()
for spec in "$@"; do
  IFS=: read -r arm rep port maxt kernel <<< "$spec"
  log "  $arm run$rep port $port maxt $maxt kernel=$kernel"
  sg kvm -c "KERNEL=$kernel PORT=$port MAXT=$maxt $HERE/run-arm-gigaidx.sh $arm $rep" > "$ROOT/results/logs/$arm-run$rep.log" 2>&1 &
  pids+=($!); sleep 20
done
rc=0; for p in "${pids[@]}"; do wait $p || rc=1; done
log "batch finished (rc=$rc): $(for spec in "$@"; do IFS=: read -r arm rep _ <<< "$spec"; printf '%s/run%s=%s ' $arm $rep $([ -f results/$arm/run$rep/DONE ] && echo DONE || echo FAILED); done)"
exit $rc
