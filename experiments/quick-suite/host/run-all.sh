#!/bin/bash
# run-all.sh [REPS] [SCALE] — run the arms in $ARMS (default: base defrag; see run-arm.sh for the <kernel>[defrag][-Ng] naming), REPS reps each (numbered from REP0, default 1), as parallel VMs (ports from PORT0, default 2222)
cd "$(dirname "$0")/.."; REPS=${1:-3}; SCALE=${2:-1}; mkdir -p results/logs
port=${PORT0:-2222}
for arm in ${ARMS:-base defrag}; do for rep in $(seq ${REP0:-1} $(( ${REP0:-1} + REPS - 1 ))); do
  PORT=$port ./host/run-arm.sh $arm $rep $SCALE > results/logs/$arm-run$rep.log 2>&1 &
  port=$((port+1)); sleep 15
done; done
wait; echo "ALL DONE $(date +%T)" > results/logs/ALL_DONE
