#!/bin/bash
# storm_probe.sh [SECONDS] — run the phase-1 slab/dentry storm standalone with storm_sampler.py; prints the series.
T=${1:-90}; G=$(dirname "$0"); W=/var/tmp/fragwork; mkdir -p $W/files
python3 "$G/storm_sampler.py" > /var/tmp/storm_samples.txt 2>&1 &
SP=$!
( for i in $(seq 1 200); do d=$W/files/d$i; mkdir -p $d; for j in $(seq 1 1000); do : > $d/f$j; done; done ) &
stress-ng --temp-path $W --dentry 4 --dentries 50000 --getdent 2 -t $T -q &
( end=$((SECONDS+T)); while [ $SECONDS -lt $end ]; do timeout $T find / -xdev -type f -print0 2>/dev/null | timeout $T xargs -0 stat >/dev/null 2>&1; done ) &
sleep $((T+5)); pkill -x stress-ng; pkill -x find; pkill -x xargs; sleep 3
rm -rf $W/files; sleep 3; kill $SP
cat /var/tmp/storm_samples.txt
