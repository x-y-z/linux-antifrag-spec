#!/bin/bash
# gigaidx_driver.sh — the four batches of findings/17 in order (A aged, B pilot, C aged variants, D pilot variants). Each batch is
# host/gigaidx_batch.sh, which waits for host room on its own; the next batch's wait starts 150 s after the previous batch has
# launched (not finished), so two batches overlap when the host has room for 8 and never over-commit it. Control run numbers
# start at 11 so that they cannot collide with other sessions' steer10 runs. Run from experiments/quick-suite:
#   nohup ./host/gigaidx_driver.sh > results/logs/gigaidx-driver.log 2>&1 &
cd "$(dirname "$0")/.."; mkdir -p results/logs
run_batch() { # NAME SPEC...
  local name=$1; shift
  echo "[driver $(date '+%F %T')] queue batch $name"
  ./host/gigaidx_batch.sh "$name" "$@" > /dev/null 2>&1 &
  until grep -q "launching" "results/logs/gigaidx-$name.log" 2>/dev/null; do sleep 30; done
  echo "[driver $(date '+%F %T')] batch $name launched"; sleep 150
}
run_batch A gigaagecap:3:2371:16200:giga gigaidxagecap:1:2372:16200:gigaidx gigastrictagecap:1:2373:16200:gigaidx steer10agecaprsv32wmstrict:11:2374:16200:steer10
run_batch B gigapilotcap:3:2375:7200:giga gigaidxpilotcap:1:2376:7200:gigaidx gigastrictpilotcap:1:2377:7200:gigaidx steer10pilotcaprsv32wmstrict:11:2378:7200:steer10
run_batch C gigaagecap:4:2391:16200:giga gigaidxagecapnoseed:1:2392:16200:gigaidx gigaidxagecaprelgate:1:2393:16200:gigaidx steer10agecaprsv32wmstrict:12:2394:16200:steer10
run_batch D gigapilotcap:4:2395:7200:giga gigaidxpilotcapnoseed:1:2396:7200:gigaidx gigaidxpilotcaprelgate:1:2397:7200:gigaidx steer10pilotcaprsv32wmstrict:12:2398:7200:steer10
wait
echo "[driver $(date '+%F %T')] all batches finished"
