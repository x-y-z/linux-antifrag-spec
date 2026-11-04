#!/bin/bash
# bpf_batch.sh — the findings/21 batches, two guests at a time (the host rule for this session): batch 1 = the fixed-policy
# program on the steer-bpf kernel next to a fresh steer10 production control; batch 2 = the steer-bpf kernel with no program
# next to the alt-policy program. Each batch waits until the host runs at most 8 - 2 other small guests (a 64 GiB guest
# counts as 2), then starts its two arms 20 s apart; cost figures are compared within a batch only (findings/15 §5).
# Run from experiments/quick-suite with the kvm group:  sg kvm -c './host/bpf_batch.sh' > results/logs/bpf-batch.log 2>&1 &
cd "$(dirname "$0")/.."
mkdir -p results/logs
MAXT=${MAXT:-16200}; REP_CTL=${REP_CTL:-21}; PORT0=${PORT0:-2441}
guests() { ps -eo args | grep '[q]emu-system-aarch64' | awk '{n=1; for(i=1;i<=NF;i++) if($i=="-m" && $(i+1) ~ /^(6[0-9]|[7-9][0-9]|[1-9][0-9][0-9]+)G$/) n=2; s+=n} END{print s+0}'; }
wait_cap() { # NEED guests
  while :; do g=$(guests); [ $((g + $1)) -le 8 ] && { echo "[batch $(date +%T)] host runs $g guests, starting $1"; return; }
    echo "[batch $(date +%T)] host runs $g guests, waiting for room for $1"; sleep 600; done; }
launch() { # ARM REP PORT
  echo "[batch $(date +%T)] start $1 run$2 port $3 maxt $MAXT"
  PORT=$3 MAXT=$MAXT ./host/run-arm-bpf.sh "$1" "$2" 1 > "results/logs/$1-run$2.log" 2>&1 &
  pids+=($!); sleep 20
}
pids=()
wait_cap 2
launch steerbpfagecaprsv32wmstrictfixed 1 $PORT0
launch steer10agecaprsv32wmstrict $REP_CTL $((PORT0+1))
for p in "${pids[@]}"; do wait $p; echo "[batch $(date +%T)] pid $p exited $?"; done
echo "[batch $(date +%T)] batch 1 done"
pids=()
wait_cap 2
launch steerbpfagecaprsv32wmstrict 1 $((PORT0+2))
launch steerbpfagecaprsv32wmstrictalt 1 $((PORT0+3))
for p in "${pids[@]}"; do wait $p; echo "[batch $(date +%T)] pid $p exited $?"; done
echo "[batch $(date +%T)] batch 2 done"
