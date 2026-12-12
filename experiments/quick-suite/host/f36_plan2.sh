#!/bin/bash
# f36_plan2.sh STEP.. — host/f36_plan.sh's 8 GiB batches with the pageblock-size control added (production form v2 built with
# 64 KiB pageblocks, build `steer10rdpb4`, reserve and watermark 1024 pageblocks = 64 MiB): five guests per batch.
#   l0age     batch L36a: production mix 3 h — hier25 (free-list order), + `pack`, + hbits47 (patch 25), v2, the 64 KiB control
#   l0pilot   batch L36p: the same five arms under the memory-full pilot mix
#   wm1       batch W36: lv1r8 w1p25 with patch 23's count off (w1c0) and on, and lv1r8 alone (as in f36_plan.sh)
# Env: REP (36), PORT0 (3651).
set -u
HERE=$(cd "$(dirname "$0")" && pwd); cd "$(dirname "$HERE")"
REP=${REP:-36}; P=${PORT0:-3651}; S=suite_hier36.sh; K=hier25
LOG=results/logs/f36-plan.log; log() { echo "[f36-plan $(date '+%F %T')] $*" | tee -a "$LOG"; }
T=caprsv32wmstrictacctlat; C=caprsv1024wm1024strictacctlat
for step in "$@"; do log "step $step (plan2)"; case $step in
l0age)    "$HERE/hier_batch.sh" L36a ${K}age$T:$REP:$P:21600:$K:$S ${K}agecappackrsv32wmstrictacctlat:$REP:$((P+1)):21600:$K:$S ${K}age${T}hbits47:$REP:$((P+2)):21600:$K:$S steer10rdage$T:$REP:$((P+3)):21600:steer10rd:$S steer10rdpb4age$C:$REP:$((P+11)):21600:steer10rdpb4:$S ;;
l0pilot)  "$HERE/hier_batch.sh" L36p ${K}pilot$T:$REP:$((P+4)):9000:$K:$S ${K}pilotcappackrsv32wmstrictacctlat:$REP:$((P+5)):9000:$K:$S ${K}pilot${T}hbits47:$REP:$((P+6)):9000:$K:$S steer10rdpilot$T:$REP:$((P+7)):9000:steer10rd:$S steer10rdpb4pilot$C:$REP:$((P+12)):9000:steer10rdpb4:$S ;;
wm1)      "$HERE/hier_batch.sh" W36 ${K}pilot${T}lv1r8w1p25w1c0:$REP:$((P+8)):9000:$K:$S ${K}pilot${T}lv1r8w1p25:$REP:$((P+9)):9000:$K:$S ${K}pilot${T}lv1r8:$REP:$((P+10)):9000:$K:$S ;;
*) log "unknown step $step"; exit 2 ;;
esac; log "step $step returned rc=$?"; done
