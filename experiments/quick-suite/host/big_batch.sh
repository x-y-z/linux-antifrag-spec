#!/bin/bash
# big_batch.sh BATCHNAME SPEC... — the large-guest batches of findings/19 (scaling). SPEC = ARM:REP:PORT:MAXT[:KERNEL[:SUITE]];
#   ARM carries the -<N>g suffix (steer10agecaprsv32wmstrict-64g, steer4agecap-64g, gigaagecap-64g). Host rule: a guest of
#   M GiB counts ceil(M / 32) small-guest equivalents (a 64 GiB / 16 vCPU guest = 2, an 8 GiB guest = 1); the batch is launched only
#   when the equivalents already running plus the batch's are at most 8, re-checked every 10 min, and never more than 3 large guests
#   at once (this script's own limit). All guests of a batch start within a minute of each other (same-batch comparisons only).
#   Runner: host/run-arm-big.sh. Logs: results/logs/<arm>-run<rep>.log, results/logs/big-<batch>.log.
set -u
HERE=$(cd "$(dirname "$0")" && pwd); ROOT=$(dirname "$HERE"); cd "$ROOT"
BATCH=$1; shift
LOG=$ROOT/results/logs/big-$BATCH.log
log() { echo "[big $(date '+%F %T') $BATCH] $*" | tee -a "$LOG"; }
equiv() { local e=0 m; for m in $(pgrep -af '^qemu-system' | sed -nE 's/.* -m ([0-9]+)G.*/\1/p'); do e=$((e + (m + 31) / 32)); done; echo $e; }
need=0; large=0
for spec in "$@"; do IFS=: read -r arm rep port maxt kernel suite <<< "$spec"; g=${arm##*-}; g=${g%g}; case "$g" in ''|*[!0-9]*) g=64 ;; esac; need=$((need + (g + 31) / 32)); [ $g -ge 32 ] && large=$((large + 1)); done
[ $large -le 3 ] || { log "refusing: $large large guests in one batch (limit 3)"; exit 2; }
while :; do
  running=$(equiv)
  [ $((running + need)) -le 8 ] && break
  log "host has $running small-guest equivalents running; this batch needs $need — waiting 10 min"; sleep 600
done
log "launching $# guests ($need equivalents) with $running equivalents already running: $*"
pids=()
for spec in "$@"; do
  IFS=: read -r arm rep port maxt kernel suite <<< "$spec"
  env_extra=""; [ -n "${kernel:-}" ] && env_extra="KERNEL=$kernel $env_extra"; [ -n "${suite:-}" ] && env_extra="SUITE=$suite $env_extra"
  log "  $arm run$rep port $port maxt $maxt ${env_extra:+($env_extra)}"
  sg kvm -c "$env_extra PORT=$port MAXT=$maxt $HERE/run-arm-big.sh $arm $rep" > "$ROOT/results/logs/$arm-run$rep.log" 2>&1 &
  pids+=($!); sleep 20
done
rc=0; for p in "${pids[@]}"; do wait $p || rc=1; done
log "batch finished (rc=$rc): $(for spec in "$@"; do IFS=: read -r arm rep _ <<< "$spec"; printf '%s/run%s=%s ' $arm $rep $([ -f results/$arm/run$rep/DONE ] && echo DONE || echo FAILED); done)"
exit $rc
