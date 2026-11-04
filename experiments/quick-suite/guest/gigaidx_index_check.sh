#!/bin/bash
# gigaidx_index_check.sh (2026-11-04, findings/17): read debugfs extfrag/gigablock_index and /proc/pagetypeinfo back to back,
# alternating which comes first, on a quiet guest, under an anon + slab + page-cache load, and quiet again. Output is parsed by
# host/gigaidx_index_pairs.py. Runs over ssh from host/gigaidx_index_check.sh; prints to stdout.
set -u
pair() {
  echo "== pair $1 $2 first=$3"
  if [ "$3" = index ]; then echo "-- index"; cat /sys/kernel/debug/extfrag/gigablock_index; echo "-- pti"; cat /proc/pagetypeinfo
  else echo "-- pti"; cat /proc/pagetypeinfo; echo "-- index"; cat /sys/kernel/debug/extfrag/gigablock_index; fi
  echo "-- vmstat"; grep -E '^gigablock_claim_index|^gigablock_index_walk|^gigablock_claim_partial' /proc/vmstat
}
first() { [ $(( $1 % 2 )) = 1 ] && echo index || echo pti; }
echo "== uname"; uname -r
sleep 5
for i in 1 2 3 4 5; do pair quiet $i "$(first $i)"; sleep 1; done
# load: page cache + dentries, small-file slab churn, anon bursts that empty the movable high orders
( while :; do find / -xdev -type f -print0 2>/dev/null | xargs -0 cat >/dev/null 2>&1; done ) & P1=$!
( while :; do for d in $(seq 1 20); do mkdir -p /var/tmp/ic/$d; for f in $(seq 1 1000); do : > /var/tmp/ic/$d/$f; done; done; rm -rf /var/tmp/ic; done ) & P2=$!
python3 - <<'PY' &
import mmap, time, random
end = time.time() + 75
while time.time() < end:
    ms = []
    for i in range(random.randint(2, 6)):
        m = mmap.mmap(-1, 1 << 30); m[::4096] = b'x' * (1 << 18); ms.append(m)
    time.sleep(1); del ms
PY
P3=$!
sleep 10
for i in $(seq 1 10); do pair load $i "$(first $i)"; sleep 3; done
kill $P1 $P2 2>/dev/null; wait $P3 2>/dev/null; pkill -x find; pkill -x xargs; pkill -x cat; sleep 1; rm -rf /var/tmp/ic
sleep 10
for i in 1 2 3 4 5; do pair after $i "$(first $i)"; sleep 1; done
echo "== dmesg"; dmesg | grep -iE 'WARN|BUG|Oops' | tail -3
echo "== end"
