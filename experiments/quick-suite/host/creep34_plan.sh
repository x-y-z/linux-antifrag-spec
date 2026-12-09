#!/bin/bash
# creep34_plan.sh STEP.. — the host plan of findings/34 (the two opens of findings/24): the unsteered control under the long creep and
# the growing creep. Steps, run in the order given:
#   gate   wait for $GATE (default /raid/ziy/cap128.done: another session's whole-host batch) before any guest is launched
#   smoke  15 min of churn on two guests — `base` under the creep and production form v2 under the growing creep at one resident per
#          second up to 700 — phases at scale 0.1, with an automatic check (a script bug must not waste a day)
#   ctl    batch c34-ctl, 24 h, three guests in one batch: base (v7.3 unpatched), steer4 (patches 1–4), production form v2
#          (steer10rd, patches 1–12 + 15, accounting on), all with the `longcreep60` tokens of findings/24
#   grow   batch c34-grow, 24 h, two guests: steer4 and production form v2 with `longgrow<RATE>` (residents that do not exit;
#          RATE default 90 per hour, GROW_MAX default 1400)
# Every batch goes through host/thp24_batch.sh (waits for room: running + batch <= 8 small-guest equivalents; a line every 15 min in
# results/logs/thp24-host.log) with guest/suite_wm34.sh. Env: LONG_T (86400), PORT0 (2441), RATE, GROW_MAX, REPC / REPG (run numbers).
set -u
HERE=$(cd "$(dirname "$0")" && pwd); cd "$(dirname "$HERE")"
GATE=${GATE:-/raid/ziy/cap128.done}; LONG_T=${LONG_T:-86400}; P=${PORT0:-2441}; RATE=${RATE:-90}; GROW_MAX=${GROW_MAX:-1400}
MAXT=$(( LONG_T + 7200 )); S=suite_wm34.sh; BASEK=/raid/ziy/build/linux/arch/arm64/boot/Image
V2=steer10rdagecaprsv32wmstrictacct
LOG=results/logs/c34-plan.log; mkdir -p results/logs; log() { echo "[c34-plan $(date '+%F %T')] $*" | tee -a "$LOG"; }
for step in "$@"; do case $step in
gate)
  log "gate: waiting for $GATE"; until [ -e "$GATE" ]; do sleep 120; done; log "gate: $GATE exists" ;;
smoke)
  log "smoke: base under the creep, v2 under the growing creep (1 resident/s up to 700), 15 min of churn, scale 0.1"
  SCALE=0.1 SUITE_ENV="AGE_T=900 AGE_SAMPLE=150 CREEP_PERIOD=1 GROW_MAX=700 CREEP_LIFE_MIN=60 CREEP_LIFE_MAX=200" \
    "$HERE/thp24_batch.sh" c34-smoke baseagecaplongcreep60:smoke:$((P + 8)):3600:$BASEK:$S ${V2}longgrow$RATE:smoke:$((P + 9)):3600:steer10rd:$S
  ok=1
  for R in results/baseagecaplongcreep60/runsmoke results/${V2}longgrow$RATE/runsmoke; do
    [ -f $R/DONE ] || { log "smoke: no DONE in $R"; ok=0; }
    L=$(ls $R/age/sample-*.txt 2>/dev/null | tail -1)
    [ -n "$L" ] && grep -q '^## thp_probe' "$L" && grep -q '^## blocks2m' "$L" && grep -q '^## df' "$L" || { log "smoke: sampler sections missing in ${L:-no sample of $R}"; ok=0; }
    [ -n "$L" ] && grep -E '^residents=[1-9]' "$L" >/dev/null || { log "smoke: no live residents in the last sample of $R"; ok=0; }
    [ -n "$L" ] && grep -E 'thp_alloc_d=[1-9]' "$L" >/dev/null || { log "smoke: the THP probe faulted no THP in the last sample of $R"; }
    [ -f $R/snap/pA-aged-live.taint.json ] || { log "smoke: no pA-aged-live snapshot in $R"; ok=0; }
    grep -q 'resident did not compile' $R/suite.log && { log "smoke: resident did not compile in $R"; ok=0; }
    log "smoke: $R last sample: $(grep -E '^residents=' "$L") ; $(grep -E '^claim_fresh ' "$L" | tr '\n' ' ')"
  done
  R=results/${V2}longgrow$RATE/runsmoke
  grep -q 'vm.steer_wm_account = 1' $R/env.txt || { log "smoke: v2 without vm.steer_wm_account = 1"; ok=0; }
  grep -q 'grow=1' $R/env.txt || { log "smoke: grow token not parsed"; ok=0; }
  [ "$(grep -c ' ro 1$' $R/age/creep.log)" -ge 300 ] || { log "smoke: fewer than 300 read-only residents"; ok=0; }
  grep -q '^steer_nonmovable' results/baseagecaplongcreep60/runsmoke/age/sample-000.txt && { log "smoke: the base guest has a steer debugfs — wrong kernel"; ok=0; }
  if [ $ok = 1 ]; then log "smoke OK"; else log "smoke FAILED — stopping the plan"; exit 1; fi ;;
ctl)
  log "ctl: base, steer4, v2 under longcreep60, LONG_T=$LONG_T MAXT=$MAXT"
  SUITE_ENV="LONG_T=$LONG_T" "$HERE/thp24_batch.sh" c34-ctl baseagecaplongcreep60:${REPC:-1}:$P:$MAXT:$BASEK:$S \
    steer4agecaplongcreep60:${REPC4:-2}:$((P + 1)):$MAXT:steer4:$S ${V2}longcreep60:${REPC:-1}:$((P + 2)):$MAXT:steer10rd:$S
  log "ctl: batch returned $?" ;;
grow)
  log "grow: steer4 and v2 under longgrow$RATE (GROW_MAX=$GROW_MAX), LONG_T=$LONG_T MAXT=$MAXT"
  SUITE_ENV="LONG_T=$LONG_T GROW_MAX=$GROW_MAX" "$HERE/thp24_batch.sh" c34-grow steer4agecaplonggrow$RATE:${REPG:-1}:$((P + 4)):$MAXT:steer4:$S \
    ${V2}longgrow$RATE:${REPG:-1}:$((P + 5)):$MAXT:steer10rd:$S
  log "grow: batch returned $?" ;;
*) log "unknown step $step"; exit 2 ;;
esac; done
log "plan steps done: $*"
