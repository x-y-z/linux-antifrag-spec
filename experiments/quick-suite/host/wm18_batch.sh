#!/bin/bash
# wm18_batch.sh — the batches of findings/18 (watermark sweep, third runs, kswapd page-cache pilot, churn-time THP latency, alone run).
#   wm18_batch.sh BATCHNAME SPEC...      SPEC = ARM:REP:PORT:MAXT[:KERNEL[:SUITE]]
# Waits until the host has room (other guests + this batch <= 8 small guests, re-checked every 10 min), launches every guest of
# the batch within a minute of each other (same-batch comparisons only, findings/14 §6), waits for all runners, logs to
# results/logs/<arm>-run<rep>.log and results/logs/wm18-<batch>.log. Runners: host/run-arm-wm.sh (SUITE= selects the guest script,
# KERNEL= a build stem when the arm carries tokens the runner does not strip, e.g. `lat`, `pc6`).
set -u
HERE=$(cd "$(dirname "$0")" && pwd); ROOT=$(dirname "$HERE"); cd "$ROOT"
BATCH=$1; shift
LOG=$ROOT/results/logs/wm18-$BATCH.log
log() { echo "[wm18 $(date '+%F %T') $BATCH] $*" | tee -a "$LOG"; }
N=$#
while :; do
  running=$(( $(pgrep -af qemu-system | grep -vc pgrep) ))
  if [ $((running + N)) -le 8 ]; then break; fi
  log "host has $running guests; need room for $N — waiting 10 min"; sleep 600
done
log "launching $N guests with $running other guest(s) on the host: $*"
pids=()
for spec in "$@"; do
  IFS=: read -r arm rep port maxt kernel suite <<< "$spec"
  # port guard: other sessions pick ports too; step by 100 until no guest forwards it and nothing listens on it
  while pgrep -af "hostfwd=tcp::$port-" | grep -vq pgrep || ss -ltn 2>/dev/null | grep -q ":$port "; do
    log "  port $port is taken — trying $((port + 100))"; port=$((port + 100)); done
  env_extra=""; [ -n "${kernel:-}" ] && env_extra="KERNEL=$kernel $env_extra"; [ -n "${suite:-}" ] && env_extra="SUITE=$suite $env_extra"
  log "  $arm run$rep port $port maxt $maxt ${env_extra:+($env_extra)}"
  sg kvm -c "$env_extra PORT=$port MAXT=$maxt $HERE/run-arm-wm.sh $arm $rep" > "$ROOT/results/logs/$arm-run$rep.log" 2>&1 &
  pids+=($!); sleep 20
done
rc=0; for p in "${pids[@]}"; do wait $p || rc=1; done
log "batch finished (rc=$rc): $(for spec in "$@"; do IFS=: read -r arm rep _ <<< "$spec"; printf '%s/run%s=%s ' $arm $rep $([ -f results/$arm/run$rep/DONE ] && echo DONE || echo FAILED); done)"
exit $rc
