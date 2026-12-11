#!/bin/bash
# swap36_plan.sh STEP.. — the host plan of findings/37 (scripts named 36): what does production form v2's extra anonymous reclaim cost a resident,
# re-touched anonymous working set, against Rik van Riel's GigaBlocks tree in the same batch? Every batch is one pair of 64 GiB /
# 16 vCPU guests (4 small-guest equivalents) through host/big_batch.sh (waits for room: running + batch <= 8) with
# guest/suite_swap36.sh (= suite_swap35.sh + token wset: guest/wset36.c holds 25 % of RAM, 20 % of it hot, the rest re-touched once
# per 300 s in a scattered order; the pilot's anon rounds unchanged, peak anonymous demand 95 % of RAM). 16 GiB swap file, default vm.swappiness.
# v2 = kernel steer19 (patches 1–12 + 15 + 19), tokens rsv32 wm strict acct. Cost comparisons only inside one step.
#   pair1   W36a: memory-full pilot + swap + working set
#   pair2   W36b: the same again (run2: batch-to-batch noise)
#   fast    W36f: cold period 100 s instead of 300 s (token wsetf: three times the cold touch rate)
#   mod     W36m: anon rounds lowered by 15 points (token wsetm: peak anonymous demand 80 % of RAM)
#   large   W36l: working set 35 % of RAM (token wsetl)
set -u
HERE=$(cd "$(dirname "$0")" && pwd); cd "$(dirname "$HERE")"
S=suite_swap36.sh; V=steer19; P=${PORT0:-2581}
LOG=results/logs/swap36-plan.log; mkdir -p results/logs; log() { echo "[swap36-plan $(date -u '+%F %T')] $*" | tee -a "$LOG"; }
pair() { # BATCH TOKEN REP MAXT
  local b=$1 tok=$2 rep=$3 maxt=$4
  log "$b: ${V}pilotcaprsv32wmstrictacctswap${tok}-64g/run$rep + gigapilotcapswap${tok}-64g/run$rep"
  "$HERE/big_batch.sh" $b ${V}pilotcaprsv32wmstrictacctswap${tok}-64g:$rep:$P:$maxt:$V:$S gigapilotcapswap${tok}-64g:$rep:$((P + 1)):$maxt:giga:$S
  log "$b: batch returned $?"
}
for step in "$@"; do case $step in
  pair1) pair W36a wset 1 9000 ;;
  pair2) pair W36b wset 2 9000 ;;
  fast)  pair W36f wsetf 1 9000 ;;
  mod)   pair W36m wsetm 1 9000 ;;
  large) pair W36l wsetl 1 9000 ;;
  *) log "unknown step $step" ;;
esac; done
log "plan done: $*"
