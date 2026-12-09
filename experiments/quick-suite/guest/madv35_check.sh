#!/bin/bash
# madv35_check.sh ARM OUTDIR — findings/35 side check: does the anon stressor of the aging mix (stress-ng --vm, no --vm-madvise) page
# its own memory out with madvise(MADV_PAGEOUT) once there is swap? Swap-out with no pgscan_anon is not LRU reclaim. Three 30 s runs at
# 25 % of RAM (far below any watermark): default advice, --vm-madvise hugepage (the mix's odd rounds), --vm-madvise normal.
ARM=$1; OUT=$2; mkdir -p "$OUT"; exec >> "$OUT/suite.log" 2>&1
W=/var/tmp/fragwork; mkdir -p $W; [ -b /dev/vdb ] && mkfs.ext4 -q -F /dev/vdb && mount /dev/vdb $W
fallocate -l 16G $W/swapfile; chmod 600 $W/swapfile; mkswap -q $W/swapfile; swapon $W/swapfile
free -m > "$OUT/env.txt"; stress-ng --version >> "$OUT/env.txt" 2>&1
M=$(( $(awk '/MemTotal/{print $2}' /proc/meminfo) / 4096 ))
v() { grep -E '^(pswpout|pswpin|swpout_zero|pgscan_anon|pgsteal_anon|pgscan_kswapd|pgscan_direct|thp_swpout|thp_swpout_fallback|pgmajfault) ' /proc/vmstat; }
for adv in default hugepage normal; do
  a=""; [ $adv != default ] && a="--vm-madvise $adv"
  v > $W/b; stress-ng --vm 4 --vm-bytes ${M}M $a -t 30 --metrics-brief 2>&1 | grep -E 'metrc.* vm '; v > $W/a
  echo "## advice=$adv (vm-bytes ${M}M, MemFree $(awk '/MemFree/{print int($2/1024)}' /proc/meminfo) MB)"
  paste $W/b $W/a | awk '{printf "%s +%d\n", $1, $4 - $2}'
done > "$OUT/madv.txt"
swapoff -a; touch "$OUT/DONE"
