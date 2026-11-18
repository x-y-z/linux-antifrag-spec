#!/bin/bash
# giga29_driver.sh — the batches of findings/29 in order, each a host/giga29_batch.sh that waits for host room on its own; the next
# batch's wait starts 150 s after the previous batch has launched (not finished), so two batches overlap only when the host has room
# for both and two waits never fire at once. Then the 128 GiB batch (host/big29_batch.sh) waits for an empty host (12 h at most).
#   P: memory-full pilot — his tree, the strict hybrid without and with the accounting of patch 7, our production form v2 (acct)
#   E, F: production mix — his tree (control) and the three index arms, runs 2 and 3 (patch 6 on: whole-block requests through the index)
#   G: 128 GiB / 32 vCPU, production mix — his tree and our v2, the whole host
# Run numbers: giga controls from run5 (16/17 used 1–4), index arms 2–3, gigastrict pilot run2, steer10rd pilot acct run3, big run1.
# Ports 2461–2499 (17 used 2371–2398). Run from experiments/quick-suite:  nohup ./host/giga29_driver.sh > results/logs/giga29-driver.log 2>&1 &
cd "$(dirname "$0")/.."; mkdir -p results/logs
run_batch() { # NAME SPEC...
  local name=$1; shift
  echo "[driver $(date '+%F %T')] queue batch $name"
  ./host/giga29_batch.sh "$name" "$@" > /dev/null 2>&1 &
  until grep -q "launching" "results/logs/giga29-$name.log" 2>/dev/null; do sleep 30; done
  echo "[driver $(date '+%F %T')] batch $name launched"; sleep 150
}
run_batch P gigapilotcap:5:2461:7200:giga gigastrictpilotcap:2:2462:7200:gigaidx gigastrictpilotcapacct:1:2463:7200:gigaidx steer10rdpilotcaprsv32wmstrictacct:3:2464:7200:steer10rd:suite_wm26.sh
run_batch E gigaagecap:5:2471:16200:giga gigaidxagecap:2:2472:16200:gigaidx gigaidxagecapnoseed:2:2473:16200:gigaidx gigaidxagecaprelgate:2:2474:16200:gigaidx
run_batch F gigaagecap:6:2481:16200:giga gigaidxagecap:3:2482:16200:gigaidx gigaidxagecapnoseed:3:2483:16200:gigaidx gigaidxagecaprelgate:3:2484:16200:gigaidx
wait
echo "[driver $(date '+%F %T')] small batches finished; queue the 128 GiB batch G (waits for an empty host, 12 h at most)"
./host/big29_batch.sh G gigaagecap-128g:1:2491:21600:giga steer10rdagecaprsv32wmstrictacct-128g:1:2492:21600:steer10rd
echo "[driver $(date '+%F %T')] all batches finished (G rc=$?)"
