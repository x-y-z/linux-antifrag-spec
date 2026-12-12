#!/bin/bash
# creep36_plan.sh STEP.. — the host plan of findings/36 §7: production form v2's step cost per tainted region at constant free memory.
# The growing creep of findings/34 (`longgrow<RATE>`, residents that do not exit) with the ballast of guest/suite_wm36.sh (token `bal`):
#   smoke  15 min of churn, one resident per second up to 700, both guests of the pair, phases at scale 0.1, with an automatic check
#   pair   batch c36-pair, two guests of production form v2 launched together:
#            H  8 GiB guest, ballast GROW_MAX x 1843 KiB shrinking to zero — the mix has, from the first hour, the memory that
#               findings/34's run left it at the end (2.6 GiB less than the guest)
#            L  11 GiB guest, ballast 3072 MiB shrinking to 3072 - GROW_MAX x 1843 KiB, the mix sized for an 8 GiB guest (MIX_MB) —
#               the mix has what an 8 GiB guest has with no creep at all
#          In both the memory left to the mix is constant while the creep opens regions.
# Every batch goes through host/thp24_batch.sh (waits for room: running + batch <= 8 small-guest equivalents; a host line every
# 15 min in results/logs/thp24-host.log) with guest/suite_wm36.sh. Env: LONG_T (64800), PORT0 (3641), RATE (90), GROW_MAX (1450), REP (1).
set -u
HERE=$(cd "$(dirname "$0")" && pwd); cd "$(dirname "$HERE")"
LONG_T=${LONG_T:-64800}; P=${PORT0:-3641}; RATE=${RATE:-90}; GROW_MAX=${GROW_MAX:-1450}; REP=${REP:-1}
MAXT=$(( LONG_T + 7200 )); S=suite_wm36.sh; MIX_MB=${MIX_MB:-7907}
V2=steer10rdagecaprsv32wmstrictacct
H=${V2}longgrow${RATE}bal; L=${V2}longgrow${RATE}bal-11g
LOG=results/logs/c36-plan.log; mkdir -p results/logs; log() { echo "[c36-plan $(date '+%F %T')] $*" | tee -a "$LOG"; }
for step in "$@"; do case $step in
smoke)
  log "smoke: H and L, 1 resident/s up to 700, 15 min of churn, scale 0.1"
  # one SUITE_ENV for the batch: the L guest needs BAL_MB / MIX_MB, the H guest its default ballast — two batches of one guest, launched together
  SCALE=0.1 SUITE_ENV="AGE_T=900 AGE_SAMPLE=150 CREEP_PERIOD=1 GROW_MAX=700" "$HERE/thp24_batch.sh" c36-smokeH $H:smoke:$((P + 8)):3600:steer10rd:$S &
  sleep 5
  SCALE=0.1 SUITE_ENV="AGE_T=900 AGE_SAMPLE=150 CREEP_PERIOD=1 GROW_MAX=700 BAL_MB=3072 MIX_MB=$MIX_MB" "$HERE/thp24_batch.sh" c36-smokeL $L:smoke:$((P + 9)):3600:steer10rd:$S &
  wait
  ok=1
  for R in results/$H/runsmoke results/$L/runsmoke; do
    [ -f $R/DONE ] || { log "smoke: no DONE in $R"; ok=0; }
    L1=$(ls $R/age/sample-*.txt 2>/dev/null | tail -1)
    [ -n "$L1" ] && grep -q '^## ballast' "$L1" || { log "smoke: no ballast section in ${L1:-no sample of $R}"; ok=0; }
    [ -n "$L1" ] && grep -E '^residents=[1-9]' "$L1" >/dev/null || { log "smoke: no live residents in the last sample of $R"; ok=0; }
    grep -q 'bal=1' $R/env.txt || { log "smoke: bal token not parsed in $R"; ok=0; }
    grep -q 'vm.steer_wm_account = 1' $R/env.txt || { log "smoke: v2 without vm.steer_wm_account = 1 in $R"; ok=0; }
    [ "$(grep -c '^ballast t=' $R/age/ballast.log 2>/dev/null)" -ge 100 ] || { log "smoke: the ballast shrank fewer than 100 times in $R"; ok=0; }
    grep -q 'did not compile' $R/suite.log && { log "smoke: a helper did not compile in $R"; ok=0; }
    log "smoke: $R: $(grep -E '^residents=' "$L1") ; $(grep -A1 '^## ballast' "$L1" | tail -1) ; first $(grep -A1 '^## ballast' $R/age/sample-000.txt | tail -1)"
  done
  if [ $ok = 1 ]; then log "smoke OK"; else log "smoke FAILED — stopping the plan"; exit 1; fi ;;
pair)
  log "pair: H ($H) and L ($L) under longgrow$RATE with the ballast, GROW_MAX=$GROW_MAX LONG_T=$LONG_T MAXT=$MAXT"
  NEED=2 SUITE_ENV="LONG_T=$LONG_T GROW_MAX=$GROW_MAX" "$HERE/thp24_batch.sh" c36-pairH $H:$REP:$P:$MAXT:steer10rd:$S &
  sleep 5
  NEED=1 SUITE_ENV="LONG_T=$LONG_T GROW_MAX=$GROW_MAX BAL_MB=3072 MIX_MB=$MIX_MB" "$HERE/thp24_batch.sh" c36-pairL $L:$REP:$((P + 1)):$MAXT:steer10rd:$S &
  wait
  log "pair: both returned" ;;
*) log "unknown step $step"; exit 2 ;;
esac; done
log "plan steps done: $*"
