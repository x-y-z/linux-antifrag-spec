#!/bin/bash
# thp24_batch.sh — one host batch of findings/24 (long-horizon THP decay): evac_batch.sh with the long-run defaults and a host-load log.
#   thp24_batch.sh BATCHNAME SPEC...      SPEC = ARM:REP:PORT:MAXT[:KERNEL[:SUITE]]
# Waits until the host has room: running guests are counted with `pgrep -af '^qemu-system-aarch64 '` (a 64 GiB / 32 GiB guest counts
# as two small ones) and the batch launches when running + NEED (default: the number of specs) <= 8, re-checking every 10 min. Every
# guest of the batch then starts within a minute (same-batch comparisons only), via host/run-arm-wm.sh with KERNEL= (the build stem —
# the runner does not strip the `long` / `creep<N>` tokens) and SUITE= (default guest/suite_wm24.sh). Env: SCALE (phase scale after
# phase A, default 1), SUITE_ENV (passed to the guest suite, e.g. the smoke's AGE_T / CREEP_PERIOD), NEED. While the batch runs, the
# host's load average, free memory and guest count are appended every 15 min to results/logs/thp24-host.log (the cost figures of a
# 24 h run are read against it). Logs: results/logs/<arm>-run<rep>.log and results/logs/thp24-<batch>.log.
set -u
HERE=$(cd "$(dirname "$0")" && pwd); ROOT=$(dirname "$HERE"); cd "$ROOT"
BATCH=$1; shift
mkdir -p "$ROOT/results/logs"
LOG=$ROOT/results/logs/thp24-$BATCH.log; HLOG=$ROOT/results/logs/thp24-host.log
log() { echo "[thp24 $(date '+%F %T') $BATCH] $*" | tee -a "$LOG"; }
guest_load() {   # small-guest equivalents running on the host
  local n=0 w
  while read -r line; do
    w=1; case "$line" in *" -m 64G"*|*" -m 32G"*) w=2 ;; esac; n=$((n + w))
  done < <(pgrep -af '^qemu-system-aarch64 ' | grep -v pgrep)
  echo $n
}
N=$#; NEED=${NEED:-$N}
while :; do
  running=$(guest_load)
  if [ $((running + NEED)) -le 8 ]; then break; fi
  log "host has $running small-guest equivalents; need room for $NEED — waiting 10 min"; sleep 600
done
log "launching $N guests with $running small-guest equivalent(s) on the host (scale ${SCALE:-1}, suite env '${SUITE_ENV:-}'): $*"
pids=()
for spec in "$@"; do
  IFS=: read -r arm rep port maxt kernel suite <<< "$spec"
  while pgrep -af "hostfwd=tcp::$port-" | grep -vq pgrep || ss -ltn 2>/dev/null | grep -q ":$port "; do
    log "  port $port is taken — trying $((port + 100))"; port=$((port + 100)); done
  env_extra="SUITE=${suite:-suite_wm24.sh}"; [ -n "${kernel:-}" ] && env_extra="KERNEL=$kernel $env_extra"
  log "  $arm run$rep port $port maxt $maxt ($env_extra)"
  sg kvm -c "$env_extra SUITE_ENV='${SUITE_ENV:-}' PORT=$port MAXT=$maxt $HERE/run-arm-wm.sh $arm $rep ${SCALE:-1}" > "$ROOT/results/logs/$arm-run$rep.log" 2>&1 &
  pids+=($!); sleep 20
done
( while :; do echo "$(date -u +%FT%TZ) batch=$BATCH loadavg $(cut -d' ' -f1-3 /proc/loadavg) free_mb $(free -m | awk '/^Mem/{print $4}') guests $(guest_load)" >> "$HLOG"; sleep 900; done ) &
HPID=$!
rc=0; for p in "${pids[@]}"; do wait $p || rc=1; done
kill $HPID 2>/dev/null
log "batch finished (rc=$rc): $(for spec in "$@"; do IFS=: read -r arm rep _ <<< "$spec"; printf '%s/run%s=%s ' $arm $rep $([ -f results/$arm/run$rep/DONE ] && echo DONE || echo FAILED); done)"
exit $rc
