#!/bin/bash
# thp24_plan.sh — the host plan of findings/24: a short smoke of the long-run suite on the production-form kernel (so that a script
# bug cannot waste a day), its sanity check, then the 24 h pair — the control (`steer4`, patches 1–4) and the production form
# (`steer10`, strict reserve 32 whole pageblocks per tainted region + kcompactd watermark 32) — side by side in one batch with the
# same creep (60 residents/h). Room on the host is checked for the whole plan (3 small guests) before the smoke so that the pair
# follows the smoke without another wait. Env: REP (default 1), LONG_T (default 86400), PORT0 (default 2401), SKIP_SMOKE=1.
set -u
HERE=$(cd "$(dirname "$0")" && pwd); cd "$(dirname "$HERE")"
REP=${REP:-1}; LONG_T=${LONG_T:-86400}; P=${PORT0:-2401}
MAXT=$(( LONG_T + 5400 ))      # phase A + the storm, the phases after it, the probes and the attribution (≈ 1 h on an 8 GiB guest)
CTRL=steer4agecaplongcreep60; PROD=steer10agecaprsv32wmstrictlongcreep60
LOG=results/logs/thp24-plan.log; log() { echo "[thp24-plan $(date '+%F %T')] $*" | tee -a "$LOG"; }
if [ "${SKIP_SMOKE:-0}" != 1 ]; then
  log "smoke: 7 min of churn, creep every 20 s with 1–3 min lives, phases at scale 0.1"
  NEED=3 SCALE=0.1 SUITE_ENV="AGE_T=420 AGE_SAMPLE=120 CREEP_PERIOD=20 CREEP_LIFE_MIN=60 CREEP_LIFE_MAX=200" \
    "$HERE/thp24_batch.sh" smoke $PROD:smoke:$((P + 2)):2400:steer10
  R=results/$PROD/runsmoke; ok=1
  [ -f $R/DONE ] || { log "smoke: no DONE"; ok=0; }
  S=$(ls $R/age/sample-*.txt 2>/dev/null | tail -1)
  [ -n "$S" ] && grep -q '^## thp_probe' "$S" && grep -q '^## blocks2m' "$S" && grep -q '^## pagetypeinfo' "$S" || { log "smoke: sampler sections missing in ${S:-no sample}"; ok=0; }
  [ -n "$S" ] && grep -E '^residents=[1-9]' "$S" >/dev/null || { log "smoke: no live residents in the last sample"; ok=0; }
  [ -n "$S" ] && grep -E 'thp_alloc_d=[1-9]' "$S" >/dev/null || { log "smoke: the THP probe faulted no THP"; ok=0; }
  [ "$(grep -c '^spawn' $R/age/creep.log 2>/dev/null)" -ge 5 ] || { log "smoke: fewer than 5 creep spawns"; ok=0; }
  [ -f $R/snap/pA-aged-live.taint.json ] || { log "smoke: no pA-aged-live snapshot"; ok=0; }
  grep -q 'resident did not compile' $R/suite.log && { log "smoke: resident did not compile"; ok=0; }
  if [ $ok = 1 ]; then log "smoke OK: $(grep -E '^residents=' "$S") ; $(grep -E 'age creep spawns' $R/suite.log)"; else log "smoke FAILED — not launching the pair"; exit 1; fi
fi
log "pair: $CTRL and $PROD, LONG_T=$LONG_T MAXT=$MAXT"
"$HERE/thp24_batch.sh" pair $CTRL:$REP:$P:$MAXT:steer4 $PROD:$REP:$((P + 1)):$MAXT:steer10
