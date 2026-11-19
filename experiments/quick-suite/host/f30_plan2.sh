#!/bin/bash
# f30_plan.sh — the batches of findings/30 and 31, one after another, each through host/f30_batch.sh (which itself waits until the host
# has room: running small-guest equivalents + the batch's <= 8, re-checked every 10 min). Before each batch this driver also yields to
# any other session's batch script that is already waiting for room (its newest results/logs/*-<batch>.log line says "waiting"), so
# that two waiting batches do not launch into the same gap. Logs: results/logs/f30-plan2.log and f30-<batch>.log.
#   f30_plan2.sh [R4 ...]   (f30_plan.sh with batch R4 added while that script runs — never edit a running bash script)
#   R1 — findings/30 item 1: 8 GiB memory-full pilot, v2 / v2 + redirect (26) / v2 + relabel threshold 3r / v2 + boot-confined redirect, steer16
#   R3 — findings/31: 8 GiB production mix, v2 / v2 + evacuation (23) / v2 + evacuation with the index scanner and gate / first form, steer17
#   R2 — findings/30 item 2: 8 GiB, v2 at r = 32 and at 15 % (77 blocks) on the production mix and on the pilot, steer16
#   B2 — findings/30 item 2 at 64 GiB: v2 at r = 32 and at 15 % on the production mix (big_batch.sh, two large guests = 4 equivalents)
set -u
HERE=$(cd "$(dirname "$0")" && pwd); ROOT=$(dirname "$HERE"); cd "$ROOT"
LOG=$ROOT/results/logs/f30-plan2.log
log() { echo "[f30-plan $(date '+%F %T')] $*" | tee -a "$LOG"; }
others_waiting() {   # another session's batch log, written in the last 12 min, whose last line says it is waiting for room
  local f
  for f in $(find results/logs -maxdepth 1 -name '*.log' -mmin -12 ! -name 'f30-*' 2>/dev/null); do
    tail -1 "$f" 2>/dev/null | grep -q 'waiting' && { echo "$f"; return 0; }
  done
  return 1
}
yield() { local w; while w=$(others_waiting); do log "yielding to $w"; sleep 600; done; }
for b in "${@:-R4}"; do
  yield
  case $b in
    R1) log "batch R1"; ./host/f30_batch.sh R1 \
          steer16pilotcaprsv32wmstrictacct:1:2411:7200:steer16 \
          steer16pilotcaprsv32wmstrictrediracct:1:2412:7200:steer16 \
          steer16pilotcaprsv32wmstrictrediracctrelabel:1:2413:7200:steer16 \
          steer16pilotcaprsv32wmstrictacctbootrd:1:2414:7200:steer16 ;;
    R3) log "batch R3"; ./host/f30_batch.sh R3 \
          steer17agecaprsv32wmstrictacct:1:2421:16200:steer17 \
          steer17agecaprsv32wmstrictacctevac:1:2422:16200:steer17 \
          steer17agecaprsv32wmstrictacctevacevidx:1:2423:16200:steer17 \
          steer17agecaprsv32wmstrict:1:2424:16200:steer17 ;;
    R2) log "batch R2"; ./host/f30_batch.sh R2 \
          steer16agecaprsv32wmstrictacct:1:2431:16200:steer16 \
          steer16agecaprsv32wmstrictacctpct15:1:2432:16200:steer16 \
          steer16pilotcaprsv32wmstrictacct:2:2433:7200:steer16 \
          steer16pilotcaprsv32wmstrictacctpct15:1:2434:7200:steer16 ;;
    B2) log "batch B2"; ./host/big_batch.sh F30 \
          steer16agecaprsv32wmstrictacct-64g:1:2441:18000:steer16:suite_big30.sh \
          steer16agecaprsv32wmstrictacctpct15-64g:1:2442:18000:steer16:suite_big30.sh ;;
    R4) log "batch R4"; ./host/f30_batch.sh R4 \
          steer18pilotcaprsv32wmstrictacct:1:2451:7200:steer18:suite_wm30b.sh \
          steer18pilotcaprsv32wmstrictrediracct:1:2452:7200:steer18:suite_wm30b.sh \
          steer18pilotcaprsv32wmstrictacctwhole:1:2453:7200:steer18:suite_wm30b.sh \
          steer18pilotcaprsv32wmstrictacctbootrdwhole:1:2454:7200:steer18:suite_wm30b.sh ;;
    *) log "unknown batch $b" ;;
  esac
  log "batch $b returned rc=$?"
done
log "plan done"
