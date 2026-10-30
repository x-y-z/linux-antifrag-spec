#!/bin/bash
# residue_probe.sh — guest side of the churn-residue experiment (findings/09).  Driven over ssh by host/residue_steps.sh.
#   residue_probe.sh snap OUT TAG            per-region taint (region_taint.py, text + json), a gzipped page_owner dump,
#                                            meminfo/vmstat/buddyinfo/pagetypeinfo, slabinfo and the process list
#   residue_probe.sh churn OUT SECONDS WORK  the phase-A mix of suite.sh (anon rounds, fork/pthread, compile loop, 20 k-file
#                                            tree churn, 1/4-of-RAM page-cache file with drop_caches every 4th pass) on WORK;
#                                            ends with pkill stress-ng + rm of the tree + sync, but NO final drop_caches
#   residue_probe.sh newprocs OUT BOOTTAG    user processes that did not exist at the BOOTTAG snapshot (pid comm etimes)
set -u
G=$(cd "$(dirname "$0")" && pwd)
cmd=$1; OUT=$2; shift 2; mkdir -p "$OUT/snap"
case "$cmd" in
snap)
  tag=$1
  python3 -I "$G/region_taint.py" > "$OUT/snap/$tag.taint.txt"
  python3 -I "$G/region_taint.py" --json > "$OUT/snap/$tag.taint.json"
  cat /sys/kernel/debug/page_owner | gzip -c > "$OUT/snap/$tag.po.dump.gz"      # never gzip the debugfs file directly
  { echo "### tag=$tag t=$(date +%s) uptime=$(cut -d' ' -f1 /proc/uptime)"
    echo "## meminfo"; cat /proc/meminfo
    echo "## vmstat"; grep -E '^(nr_free_pages|nr_slab_|nr_page_table_pages|nr_kernel_stack|nr_file_pages|nr_anon_pages|pgsteal_|pgscan_|compact_|drop_pagecache|drop_slab)' /proc/vmstat
    echo "## buddyinfo"; cat /proc/buddyinfo; echo "## pagetypeinfo"; cat /proc/pagetypeinfo; } > "$OUT/snap/$tag.mem.txt"
  cat /proc/slabinfo > "$OUT/snap/$tag.slabinfo.txt" 2>/dev/null
  ps -eo pid,ppid,etimes,comm --no-headers > "$OUT/snap/$tag.ps.txt"
  cat /proc/buddyinfo > /dev/null
  tail -1 "$OUT/snap/$tag.taint.txt"
  ;;
churn)
  T=$1; WORK=$2; mkdir -p $WORK/age
  AEND=$((SECONDS+T)); MEMM=$(( $(awk '/MemTotal/{print $2}' /proc/meminfo) / 1024 ))
  echo "[churn] ${T}s on $WORK, MemTotal ${MEMM}M, start up=$(cut -d. -f1 /proc/uptime)"
  ( i=0; while [ $SECONDS -lt $AEND ]; do for pct in 25 50 35 45 30 40; do
        [ $SECONDS -lt $AEND ] || break
        adv=""; [ $((i%2)) = 1 ] && adv="--vm-madvise hugepage"
        stress-ng --vm 4 --vm-bytes $(( MEMM * pct / 100 ))M $adv -t 45 -q; i=$((i+1))
      done; done; echo "[churn] anon rounds: $i" ) &
  ( while [ $SECONDS -lt $AEND ]; do stress-ng --fork 2 --pthread 1 -t 60 -q; done ) &
  ( n=0; while [ $SECONDS -lt $AEND ]; do printf 'int main(){return %d;}\n' $n > $WORK/age/t.c; gcc -O1 -o $WORK/age/t $WORK/age/t.c 2>/dev/null; $WORK/age/t; n=$((n+1)); done; echo "[churn] compiles: $n" ) &
  ( n=0; while [ $SECONDS -lt $AEND ]; do d=$WORK/age/tree; mkdir -p $d
      for i in $(seq 1 40); do mkdir -p $d/d$i; for j in $(seq 1 500); do echo $j > $d/d$i/f$j; done; done
      find $d -type f -print0 | xargs -0 stat > /dev/null; find $d -type f -print0 | xargs -0 cat > /dev/null; rm -rf $d; n=$((n+1)); done; echo "[churn] tree cycles: $n" ) &
  dd if=/dev/zero of=$WORK/age/pc.bin bs=1M count=$(( MEMM / 4 )) status=none
  ( n=0; while [ $SECONDS -lt $AEND ]; do cat $WORK/age/pc.bin > /dev/null; n=$((n+1)); if [ $((n%4)) = 0 ]; then sync; echo 3 > /proc/sys/vm/drop_caches; fi; done; echo "[churn] page-cache passes: $n" ) &
  wait
  pkill -x stress-ng; sleep 1; rm -rf $WORK/age; sync
  echo "[churn] done up=$(cut -d. -f1 /proc/uptime)"
  ;;
newprocs)
  boot=$1
  ps -eo pid,ppid,etimes,comm --no-headers | awk -v f="$OUT/snap/$boot.ps.txt" 'BEGIN { while ((getline l < f) > 0) { split(l, w, " "); seen[w[1]" "w[4]] = 1 } }
      !($1" "$4 in seen) && $4 !~ /^(kworker|ksoftirqd|migration|cpuhp|rcu_|kcompactd|kswapd|jbd2|scsi|ext4|kthreadd|idle_inject|watchdog|khungtaskd|oom_reaper|writeback|kblockd|ata_|md|edac|kdevtmpfs|netns|kauditd|khugepaged|kintegrityd|ipv6_addrconf|hwrng|mld|card|sshd|bash|ps|awk|residue)/ { print }'
  ;;
*) echo "usage: residue_probe.sh snap|churn|newprocs OUT ..." >&2; exit 2 ;;
esac
