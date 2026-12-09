#!/bin/bash
# swap35_plan.sh STEP.. — the host plan of findings/35: does production form v2's extra kswapd reclaim turn into swapping and lost
# work once the guest has swap, against Rik van Riel's GigaBlocks tree in the same batch? Every batch is one pair of 64 GiB / 16 vCPU
# guests (4 small-guest equivalents) through host/big_batch.sh (waits for room: running + batch <= 8) with guest/suite_swap35.sh
# (= suite_big29.sh + tokens swap / zswap: a 16 GiB swap file on the work disk, default vm.swappiness; zswap in front of it).
# 64 GiB and not the 128 GiB geometry of findings/32: the 24 h creep batches of findings/34 hold 2–3 equivalents of the host until
# 2026-12-11 and a 128 GiB pair is the whole host. v2 = kernel steer19 (patches 1–12 + 15 + 19), tokens rsv32 wm strict acct.
# Steps (run in the order given; cost comparisons only inside one step):
#   pilot    S35p: memory-full pilot mix (anon up to 70 % + 3/8-of-RAM file, 1500 s) with swap
#   aged     S35a: the 3 h aged mix of findings/32 with swap
#   zpilot   S35z: the pilot with zswap
#   pilot2   S35q: the pilot with swap again (run2: batch-to-batch noise)
#   zaged    S35y: the aged mix with zswap
set -u
HERE=$(cd "$(dirname "$0")" && pwd); cd "$(dirname "$HERE")"
S=suite_swap35.sh; V=steer19; P=${PORT0:-2561}
LOG=results/logs/swap35-plan.log; mkdir -p results/logs; log() { echo "[swap35-plan $(date -u '+%F %T')] $*" | tee -a "$LOG"; }
pair() { # BATCH MIX SWAPTOKEN REP MAXT
  local b=$1 mix=$2 tok=$3 rep=$4 maxt=$5
  log "$b: ${V}${mix}caprsv32wmstrictacct${tok}-64g/run$rep + giga${mix}cap${tok}-64g/run$rep"
  "$HERE/big_batch.sh" $b ${V}${mix}caprsv32wmstrictacct${tok}-64g:$rep:$P:$maxt:$V:$S giga${mix}cap${tok}-64g:$rep:$((P + 1)):$maxt:giga:$S
  log "$b: batch returned $?"
}
for step in "$@"; do case $step in
  pilot)  pair S35p pilot swap 1 9000 ;;
  aged)   pair S35a age swap 1 21600 ;;
  zpilot) pair S35z pilot zswap 1 9000 ;;
  pilot2) pair S35q pilot swap 2 9000 ;;
  zaged)  pair S35y age zswap 1 21600 ;;
  *) log "unknown step $step" ;;
esac; done
log "plan done: $*"
