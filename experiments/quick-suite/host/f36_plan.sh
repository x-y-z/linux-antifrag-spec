#!/bin/bash
# f36_plan.sh STEP.. — the 8 GiB batches of findings/36 on the `hier25` build (patches 20-25), each through host/hier_batch.sh
# (waits for room: running + batch <= 8 small-guest equivalents) with guest/suite_hier36.sh. Steps run in the order given.
#   drysmoke  one round of the dry-zone bench on hier25 (guest/suite_dry36.sh), a check of the pin
#   dry       batch D36: the dry-zone bench, hier25 and production form v2 together (ROUNDS=6)
#   l0age     batch L36a: production mix 3 h — hier25 (free-list order), + `pack` (patch 3's budgeted pick), + hbits47 (patch 25), v2
#   l0pilot   batch L36p: the same four arms under the memory-full pilot mix
#   wm1       batch W36: the level-1 watermark pass — lv1r8 w1p25 with patch 23's count off (w1c0) and on, and lv1r8 alone
# Env: REP (36), PORT0 (3651).
set -u
HERE=$(cd "$(dirname "$0")" && pwd); cd "$(dirname "$HERE")"
REP=${REP:-36}; P=${PORT0:-3651}; S=suite_hier36.sh; K=hier25
LOG=results/logs/f36-plan.log; log() { echo "[f36-plan $(date '+%F %T')] $*" | tee -a "$LOG"; }
T=caprsv32wmstrictacctlat
for step in "$@"; do log "step $step"; case $step in
drysmoke) SUITE_ENV="ROUNDS=1 IPERF_T=5" "$HERE/hier_batch.sh" D36s ${K}drybench:smoke:$((P+20)):3600:$K:suite_dry36.sh ;;
dry)      SUITE_ENV="ROUNDS=6" "$HERE/hier_batch.sh" D36 ${K}drybench:$REP:$((P+21)):7200:$K:suite_dry36.sh steer10rddrybench:$REP:$((P+22)):7200:steer10rd:suite_dry36.sh ;;
l0age)    "$HERE/hier_batch.sh" L36a ${K}age$T:$REP:$P:21600:$K:$S ${K}agecappackrsv32wmstrictacctlat:$REP:$((P+1)):21600:$K:$S ${K}age${T}hbits47:$REP:$((P+2)):21600:$K:$S steer10rdage$T:$REP:$((P+3)):21600:steer10rd:$S ;;
l0pilot)  "$HERE/hier_batch.sh" L36p ${K}pilot$T:$REP:$((P+4)):9000:$K:$S ${K}pilotcappackrsv32wmstrictacctlat:$REP:$((P+5)):9000:$K:$S ${K}pilot${T}hbits47:$REP:$((P+6)):9000:$K:$S steer10rdpilot$T:$REP:$((P+7)):9000:steer10rd:$S ;;
wm1)      "$HERE/hier_batch.sh" W36 ${K}pilot${T}lv1r8w1p25w1c0:$REP:$((P+8)):9000:$K:$S ${K}pilot${T}lv1r8w1p25:$REP:$((P+9)):9000:$K:$S ${K}pilot${T}lv1r8:$REP:$((P+10)):9000:$K:$S ;;
*) log "unknown step $step"; exit 2 ;;
esac; log "step $step returned rc=$?"; done
