#!/bin/bash
# giga_batch.sh — the findings/16 batch: four GigaBlocks runs and one fresh run of each steer10 production arm, started together so
# that cost figures are comparable (findings/15 §5: same-batch comparisons only). Six guests, ports 2361–2366, overlays under
# /raid/ziy/vmrun, logs in results/logs/<arm>-run<N>.log. Run from experiments/quick-suite with the kvm group:
#   sg kvm -c './host/giga_batch.sh' > results/logs/giga-batch.log 2>&1 &
# REP_GIGA (default "1 2"), REP_AGE / REP_PILOT (the steer10 run numbers, default 3 / 2) can be overridden.
cd "$(dirname "$0")/.."
mkdir -p results/logs
REP_GIGA=${REP_GIGA:-"1 2"}; REP_AGE=${REP_AGE:-3}; REP_PILOT=${REP_PILOT:-2}
port=2361; pids=()
launch() { # ARM REP MAXT
  echo "[batch $(date +%T)] start $1 run$2 port $port maxt $3"
  PORT=$port MAXT=$3 ./host/run-arm-giga.sh "$1" "$2" 1 > "results/logs/$1-run$2.log" 2>&1 &
  pids+=($!); port=$((port+1)); sleep 20
}
for r in $REP_GIGA; do launch gigaagecap $r 16200; done
for r in $REP_GIGA; do launch gigapilotcap $r 7200; done
launch steer10agecaprsv32wmstrict $REP_AGE 16200
launch steer10pilotcaprsv32wmstrict $REP_PILOT 7200
echo "[batch $(date +%T)] ${#pids[@]} guests running: ${pids[*]}"
for p in "${pids[@]}"; do wait $p; echo "[batch $(date +%T)] pid $p exited $?"; done
echo "[batch $(date +%T)] all done"
