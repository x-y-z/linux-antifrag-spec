#!/bin/bash
# giga29_batch.sh BATCHNAME SPEC...   SPEC = ARM:REP:PORT:MAXT:KERNEL[:SUITE] — the batches of findings/29 (GigaBlocks: whole-block
# requests through the index, the strict refusal's watermark accounting, the index-arm repeats). gigaidx_batch.sh (findings/17) with
# three changes: the guest script can be named per spec (default guest/suite_gigaidx29.sh, which knows the tokens `acct` / `nowhole`
# of patches 6-7; the steer10rd control runs guest/suite_wm26.sh), a taken PORT is stepped by 100, and the host count is in
# small-guest equivalents (a guest of M GiB counts ceil(M / 32): a 64 GiB guest 2, a 128 GiB guest 4), read from the qemu command
# lines. Host rule (2026-11-04): launch only when running + this batch <= 8 equivalents, re-check every 10 min, at most 4 guests per
# batch, cost compared within a batch only. Every guest runs host/run-arm-gigaidx.sh (-> run-arm-wm.sh with SUITE) under `sg kvm`.
# Logs: results/logs/<arm>-run<rep>.log and results/logs/giga29-<batch>.log. Run from anywhere:
#   nohup ./host/giga29_batch.sh P gigapilotcap:5:2461:7200:giga gigastrictpilotcap:2:2462:7200:gigaidx ... > /dev/null 2>&1 &
set -u
HERE=$(cd "$(dirname "$0")" && pwd); ROOT=$(dirname "$HERE"); cd "$ROOT"
BATCH=$1; shift
mkdir -p results/logs
LOG=$ROOT/results/logs/giga29-$BATCH.log
log() { echo "[giga29 $(date '+%F %T') $BATCH] $*" | tee -a "$LOG"; }
equiv() { local e=0 m; for m in $(pgrep -af '^qemu-system' | sed -nE 's/.* -m ([0-9]+)G.*/\1/p'); do e=$((e + (m + 31) / 32)); done; echo $e; }
N=$#
[ $N -le 4 ] || { log "refusing: $N guests in one batch (max 4)"; exit 2; }
while :; do
  running=$(equiv)
  if [ $((running + N)) -le 8 ]; then break; fi
  log "host has $running small-guest equivalents; need room for $N — waiting 10 min"; sleep 600
done
log "launching $N guests next to $running small-guest equivalent(s): $*"
pids=()
for spec in "$@"; do
  IFS=: read -r arm rep port maxt kernel suite <<< "$spec"
  while pgrep -af "hostfwd=tcp::$port-" | grep -vq pgrep || ss -ltn 2>/dev/null | grep -q ":$port "; do
    log "  port $port is taken — trying $((port + 100))"; port=$((port + 100)); done
  suite=${suite:-suite_gigaidx29.sh}
  log "  $arm run$rep port $port maxt $maxt kernel=$kernel suite=$suite"
  sg kvm -c "SUITE=$suite KERNEL=$kernel PORT=$port MAXT=$maxt $HERE/run-arm-gigaidx.sh $arm $rep" > "$ROOT/results/logs/$arm-run$rep.log" 2>&1 &
  pids+=($!); sleep 20
done
rc=0; for p in "${pids[@]}"; do wait $p || rc=1; done
log "batch finished (rc=$rc): $(for spec in "$@"; do IFS=: read -r arm rep _ <<< "$spec"; printf '%s/run%s=%s ' $arm $rep $([ -f results/$arm/run$rep/DONE ] && echo DONE || echo FAILED); done)"
exit $rc
