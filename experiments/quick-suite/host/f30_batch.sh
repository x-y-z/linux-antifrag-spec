#!/bin/bash
# f30_batch.sh — the batches of findings/30 and 31 (redirect variants, reserve fraction, evacuation scanner): evac_batch.sh with its own log name and guest/suite_wm30.sh as the
# default guest script (tokens redir / acct / kwake; pass KERNEL=steer10rd in the spec, the runner cannot derive it from the arm).
#   f30_batch.sh BATCHNAME SPEC...      SPEC = ARM:REP:PORT:MAXT[:KERNEL[:SUITE]]
# Waits until the host has room: running guests are counted with `pgrep -c -f '^qemu-system-aarch64 '` (not the shell wrappers)
# and a 64 GiB guest counts as two small ones; launches when running + this batch <= 8, re-checking every 10 min. Then every guest
# of the batch starts within a minute (same-batch comparisons only), via host/run-arm-wm.sh (KERNEL= build stem for arms whose
# tokens the runner does not strip, e.g. `evac`; SUITE= the guest script, default guest/suite_wm30.sh). Logs:
# results/logs/<arm>-run<rep>.log and results/logs/f30-<batch>.log.
set -u
HERE=$(cd "$(dirname "$0")" && pwd); ROOT=$(dirname "$HERE"); cd "$ROOT"
BATCH=$1; shift
LOG=$ROOT/results/logs/f30-$BATCH.log
log() { echo "[f30 $(date '+%F %T') $BATCH] $*" | tee -a "$LOG"; }
guest_load() {   # small-guest equivalents running on the host
  local n=0 w
  while read -r line; do
    w=1; case "$line" in *" -m 128G"*) w=4 ;; *" -m 64G"*|*" -m 32G"*) w=2 ;; esac; n=$((n + w))   # 2026-11-19: a 128 GiB guest is four equivalents (a 2 × 128G batch is the whole host)
  done < <(pgrep -af '^qemu-system-aarch64 ' | grep -v pgrep)
  echo $n
}
N=$#
while :; do
  running=$(guest_load)
  if [ $((running + N)) -le 8 ]; then break; fi
  log "host has $running small-guest equivalents; need room for $N — waiting 10 min"; sleep 600
done
log "launching $N guests with $running small-guest equivalent(s) on the host: $*"
pids=()
for spec in "$@"; do
  IFS=: read -r arm rep port maxt kernel suite <<< "$spec"
  while pgrep -af "hostfwd=tcp::$port-" | grep -vq pgrep || ss -ltn 2>/dev/null | grep -q ":$port "; do
    log "  port $port is taken — trying $((port + 100))"; port=$((port + 100)); done
  env_extra="SUITE=${suite:-suite_wm30.sh}"; [ -n "${kernel:-}" ] && env_extra="KERNEL=$kernel $env_extra"
  log "  $arm run$rep port $port maxt $maxt ($env_extra)"
  sg kvm -c "$env_extra PORT=$port MAXT=$maxt $HERE/run-arm-wm.sh $arm $rep" > "$ROOT/results/logs/$arm-run$rep.log" 2>&1 &
  pids+=($!); sleep 20
done
rc=0; for p in "${pids[@]}"; do wait $p || rc=1; done
log "batch finished (rc=$rc): $(for spec in "$@"; do IFS=: read -r arm rep _ <<< "$spec"; printf '%s/run%s=%s ' $arm $rep $([ -f results/$arm/run$rep/DONE ] && echo DONE || echo FAILED); done)"
exit $rc
