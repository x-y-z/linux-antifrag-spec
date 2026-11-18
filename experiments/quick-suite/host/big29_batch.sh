#!/bin/bash
# big29_batch.sh BATCHNAME SPEC... — the 128 GiB / 32 vCPU batch of findings/29 §5 (his visit budget at > 64 gigablocks).
#   SPEC = ARM:REP:PORT:MAXT[:KERNEL[:SUITE]]; ARM carries -128g (gigaagecap-128g, steer10rdagecaprsv32wmstrictacct-128g).
#   host/big_batch.sh (findings/19) with the geometry of this batch: a guest of M GiB gets ceil(M / 32) x 8 vCPUs (32 at 128 GiB,
#   CPUS= to run-arm-big.sh) and counts ceil(M / 32) small-guest equivalents (4 at 128 GiB), so two 128 GiB guests are the whole
#   host (8). Host rule for this batch (2026-11-18): launch only when the host runs NO other guest (`pgrep -f '^qemu-system'`
#   empty), re-checked every 10 min for at most WAIT_H hours (default 12); if the host never empties the batch gives up and the
#   wait log (results/logs/big29-<batch>.log) is the record. Never stops anyone else's guest. Default SUITE guest/suite_big29.sh.
#   Logs: results/logs/<arm>-run<rep>.log, results/logs/big29-<batch>.log.
set -u
HERE=$(cd "$(dirname "$0")" && pwd); ROOT=$(dirname "$HERE"); cd "$ROOT"
BATCH=$1; shift
mkdir -p results/logs
LOG=$ROOT/results/logs/big29-$BATCH.log
log() { echo "[big29 $(date '+%F %T') $BATCH] $*" | tee -a "$LOG"; }
others() { pgrep -af '^qemu-system' | grep -v pgrep | sed -nE 's/.*-m ([0-9]+)G.*hostfwd=tcp::([0-9]+)-.*/\1G:\2/p' | tr '\n' ' '; }
need=0
for spec in "$@"; do IFS=: read -r arm rep port maxt kernel suite <<< "$spec"; g=${arm##*-}; g=${g%g}; case "$g" in ''|*[!0-9]*) g=64 ;; esac; need=$((need + (g + 31) / 32)); done
[ $need -le 8 ] || { log "refusing: $need equivalents in one batch (the host is 8)"; exit 2; }
WAIT_H=${WAIT_H:-12}; t0=$(date +%s)
while :; do
  o=$(others)
  if [ -z "$o" ]; then break; fi
  if [ $(( $(date +%s) - t0 )) -ge $((WAIT_H * 3600)) ]; then log "host never empty in $WAIT_H h (still running: $o) — giving up"; exit 3; fi
  log "host still runs other guest(s) (mem:port): $o — need the whole host ($need equivalents); waiting 10 min ($(( ($(date +%s) - t0) / 60 )) min so far)"; sleep 600
done
log "host empty after $(( ($(date +%s) - t0) / 60 )) min; launching $# guests ($need equivalents): $*"
pids=()
for spec in "$@"; do
  IFS=: read -r arm rep port maxt kernel suite <<< "$spec"
  g=${arm##*-}; g=${g%g}; case "$g" in ''|*[!0-9]*) g=64 ;; esac; cpus=$(( (g + 31) / 32 * 8 ))
  while pgrep -af "hostfwd=tcp::$port-" | grep -vq pgrep || ss -ltn 2>/dev/null | grep -q ":$port "; do
    log "  port $port is taken — trying $((port + 100))"; port=$((port + 100)); done
  env_extra="CPUS=$cpus SUITE=${suite:-suite_big29.sh}"; [ -n "${kernel:-}" ] && env_extra="KERNEL=$kernel $env_extra"
  log "  $arm run$rep port $port maxt $maxt ($env_extra)"
  sg kvm -c "$env_extra PORT=$port MAXT=$maxt $HERE/run-arm-big.sh $arm $rep" > "$ROOT/results/logs/$arm-run$rep.log" 2>&1 &
  pids+=($!); sleep 20
done
rc=0; for p in "${pids[@]}"; do wait $p || rc=1; done
log "batch finished (rc=$rc): $(for spec in "$@"; do IFS=: read -r arm rep _ <<< "$spec"; printf '%s/run%s=%s ' $arm $rep $([ -f results/$arm/run$rep/DONE ] && echo DONE || echo FAILED); done)"
exit $rc
