#!/bin/bash
# wm18_plan.sh — the batch plan of findings/18 after batch A (the wm_blocks sweep on the production mix, launched by hand 2026-11-04 02:44):
#   lane 1 (production mix, 3 h churn):  B = third runs (soft watermark run3, patch-9 strict run3, control run4),
#                                         then C = churn-time THP latency pair (`lat`, suite_wm18.sh: strict + control);
#   lane 2 (pilot mix, 25 min churn):     P1 = wm_blocks sweep + strict control, P2 = third run of the soft pilot + control and the
#                                         kswapd page-cache pair (`pc6`), P3 = trigger / defer sweep on the sweep kernel linux-steer10s + its control;
#   then D = one strict production run alone on the host (only when no other guest runs; gives up after $ALONE_WAIT s).
# Ports 26xx (24xx collided with other sessions' guests on 2026-11-04 06:00; wm18_batch.sh also steps a taken port by 100).
# Each batch goes through host/wm18_batch.sh (room check: other guests + batch <= 8, same-minute launch, <= 4 guests per batch).
set -u
HERE=$(cd "$(dirname "$0")" && pwd); ROOT=$(dirname "$HERE"); cd "$ROOT"
LOG=$ROOT/results/logs/wm18-plan.log
log() { echo "[wm18-plan $(date '+%F %T')] $*" | tee -a "$LOG"; }
B="$HERE/wm18_batch.sh"
WAIT_A=${WAIT_A:-1}
if [ "$WAIT_A" = 1 ]; then
  log "waiting for batch A"
  while ! grep -q 'batch finished' results/logs/wm18-A.log 2>/dev/null; do sleep 120; done
  log "batch A finished"
fi
( $B B steer10agecaprsv32wm:3:2621:16200 steer9agecaprsv32strict:3:2622:16200 steer4agecap:4:2623:16200
  $B C steer10agecaprsv32wmstrictlat:1:2631:16200:steer10:suite_wm18.sh steer4agecaplat:1:2632:16200:steer4:suite_wm18.sh ) &
L1=$!
( sleep 90   # let lane 1 take its slots first
  $B P1 steer10pilotcaprsv32wm8strict:1:2641:7200 steer10pilotcaprsv32wm16strict:1:2642:7200 steer10pilotcaprsv32wm64strict:1:2643:7200 steer10pilotcaprsv32wmstrict:5:2644:7200
  $B P2 steer10pilotcaprsv32wm:3:2651:7200 steer4pilotcap:4:2652:7200 steer10pilotcaprsv32wmstrictpc6:1:2653:7200:steer10:suite_wm18.sh steer4pilotcappc6:1:2654:7200:steer4:suite_wm18.sh
  $B P3 steer10spilotcaprsv32wmstricttrig4:1:2661:7200:steer10s:suite_wm18.sh steer10spilotcaprsv32wmstricttrig16:1:2662:7200:steer10s:suite_wm18.sh steer10spilotcaprsv32wmstrictdefer8000:1:2663:7200:steer10s:suite_wm18.sh steer10spilotcaprsv32wmstrict:1:2664:7200:steer10s:suite_wm18.sh ) &
L2=$!
wait $L1 $L2
log "lanes done; D (alone run) waits for an empty host"
ALONE_WAIT=${ALONE_WAIT:-21600}; t0=$SECONDS
while :; do
  n=$(pgrep -af qemu-system | grep -vc pgrep)
  if [ "$n" = 0 ]; then break; fi
  if [ $((SECONDS - t0)) -ge $ALONE_WAIT ]; then log "D: host never empty within ${ALONE_WAIT}s ($n guest(s) at the last check) — filed, not run"; exit 0; fi
  log "D: $n other guest(s) on the host — re-check in 10 min"; sleep 600
done
$B D steer10agecaprsv32wmstrict:6:2671:16200
log "all done"
