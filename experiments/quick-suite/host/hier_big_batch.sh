#!/bin/bash
# hier_big_batch.sh BATCHNAME SPEC... — the large-guest batch of findings/33 (two-level prototype against production form v2 at 64 GiB).
#   SPEC = ARM:REP:PORT:MAXT[:KERNEL[:SUITE]]; ARM carries -64g. host/big29_batch.sh with the ordinary host rule instead of
#   "whole host": a guest of M GiB gets ceil(M / 32) x 8 vCPUs and counts ceil(M / 32) small-guest equivalents; the batch launches
#   when running + this batch <= 8 (re-checked every 10 min). Default SUITE guest/suite_bighier.sh. Never stops anyone else's guest.
#   Logs: results/logs/<arm>-run<rep>.log, results/logs/hierbig-<batch>.log.
set -u
HERE=$(cd "$(dirname "$0")" && pwd); ROOT=$(dirname "$HERE"); cd "$ROOT"
BATCH=$1; shift
mkdir -p results/logs
LOG=$ROOT/results/logs/hierbig-$BATCH.log
log() { echo "[hierbig $(date '+%F %T') $BATCH] $*" | tee -a "$LOG"; }
others() { pgrep -af '^qemu-system' | grep -v pgrep | sed -nE 's/.*-m ([0-9]+)G.*hostfwd=tcp::([0-9]+)-.*/\1G:\2/p' | tr '\n' ' '; }
need=0
for spec in "$@"; do IFS=: read -r arm rep port maxt kernel suite <<< "$spec"; g=${arm##*-}; g=${g%g}; case "$g" in ''|*[!0-9]*) g=64 ;; esac; need=$((need + (g + 31) / 32)); done
[ $need -le 8 ] || { log "refusing: $need equivalents in one batch (the host is 8)"; exit 2; }
guest_load() { local n=0 g; while read -r g; do n=$((n + (g + 31) / 32)); done < <(ps -eo cmd | sed -nE 's/^qemu-system-aarch64 .* -m ([0-9]+)G.*/\1/p'); echo $n; }
while :; do
  running=$(guest_load)
  if [ $((running + need)) -le 8 ]; then break; fi
  log "host has $running small-guest equivalents; need room for $need — waiting 10 min"; sleep 600
done
log "launching $# guests ($need equivalents) with $running equivalent(s) on the host: $*"
pids=()
for spec in "$@"; do
  IFS=: read -r arm rep port maxt kernel suite <<< "$spec"
  g=${arm##*-}; g=${g%g}; case "$g" in ''|*[!0-9]*) g=64 ;; esac; cpus=$(( (g + 31) / 32 * 8 ))
  while pgrep -af "hostfwd=tcp::$port-" | grep -vq pgrep || ss -ltn 2>/dev/null | grep -q ":$port "; do
    log "  port $port is taken — trying $((port + 100))"; port=$((port + 100)); done
  env_extra="CPUS=$cpus SUITE=${suite:-suite_bighier.sh}"; [ -n "${kernel:-}" ] && env_extra="KERNEL=$kernel $env_extra"
  log "  $arm run$rep port $port maxt $maxt ($env_extra)"
  sg kvm -c "$env_extra PORT=$port MAXT=$maxt $HERE/run-arm-big.sh $arm $rep" > "$ROOT/results/logs/$arm-run$rep.log" 2>&1 &
  pids+=($!); sleep 20
done
rc=0; for p in "${pids[@]}"; do wait $p || rc=1; done
log "batch finished (rc=$rc): $(for spec in "$@"; do IFS=: read -r arm rep _ <<< "$spec"; printf '%s/run%s=%s ' $arm $rep $([ -f results/$arm/run$rep/DONE ] && echo DONE || echo FAILED); done)"
exit $rc
