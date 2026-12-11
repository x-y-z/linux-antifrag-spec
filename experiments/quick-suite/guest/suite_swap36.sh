#!/bin/bash
# Working-set variant of the swap suite for findings/36 (what does the production form v2's extra anonymous reclaim cost a resident,
# re-touched anonymous working set?). guest/suite_swap35.sh verbatim below, plus:
#   * token `wset`: guest/wset36.c holds WSET_PCT (25) % of RAM as 4 KiB anonymous pages from before phase A to the end of phase 4;
#     the first WSET_HOT_PCT (20) % of it is touched at random with a mean re-touch time of WSET_HOT_RETOUCH (20) s, every page of
#     the rest exactly once per WSET_COLD_PERIOD (300) s in a scattered order; touches per 10 s and per-touch latency histograms in
#     wset.log / wset.hist, phase marks (epoch) in wset-marks.txt. Variants: `wsetf` cold period 100 s, `wsetl` 35 % of RAM;
#   * the pilot's anon rounds stay 40..70 % of RAM, so with the working set the peak anonymous demand is 95 % of RAM next to the
#     3/8-of-RAM page-cache file: dropping page cache is not enough and reclaim must swap. Token `wsetm` (moderate) lowers the rounds
#     to 25 55 40 50 30 45 % (peak 80 %; the 8 GiB smoke run with these swapped 5 % of the set at most).
# Swap variant of the large-guest suite for findings/35 (does the production form v2's extra kswapd reclaim turn into swapping
# once the guest has swap?). guest/suite_big29.sh verbatim below, plus:
#   * token `swap`: a swap file of SWAP_GB (default 16) GiB on the work filesystem (second virtio disk), default vm.swappiness;
#   * token `zswap`: the same swap file with zswap enabled in front of it (compressed in-RAM tier; these kernels are built without
#     CONFIG_ZRAM, zswap is the compressed variant they have);
#   * every snapshot also keeps the whole /proc/vmstat (snap/<tag>.vmstat.txt) and PSI + swap usage (snap/<tag>.swap.txt), the
#     phase-A sampler gets a `## swap` section (pswp*, pgsteal_anon/file, workingset_*, pgmajfault, zswp*, PSI, SwapFree);
#   * the anon stressor reports its bogo-ops (--metrics-brief into age/anon-metrics.txt) — reporting only, same workload;
#   * swapoff before the work filesystem is removed.
# A separate file so that guest/suite_big29.sh is never edited while another VM executes it.
# Large-guest suite for the 128 GiB / 32 vCPU guests of findings/29 §5 (Rik van Riel's per-claim visit budget of 64 gigablocks, which
# cannot bind below 65 gigablocks per zone: ZONE_NORMAL has 125 here). guest/suite_big26.sh verbatim below — the mix scales as
# findings/19 §3 scaled it from 8 to 64 GiB and nothing new is needed at 128 GiB: anon rounds and the page-cache file are shares of RAM
# (25–50 % / 1/4 aged), TREE_DIRS = 40 x MemTotal / 8 GiB directories of 500 files (640 here, 320 k files per cycle), anon stressor
# workers = vCPUs / 2 (16), the capped storm keeps its 512 MB memcg (the region is still 1 GiB), phase 4 keeps its 3 GiB memcg, the
# aging time and sample period are unchanged (3 h, 900 s; region_census_big.py reads kpageflags once per sample, 33.5 M pages here).
# Tokens: `acct` (vm.steer_wm_account=1 + vm.steer_refuse_kswapd=1, the production form v2 on the steer10rd kernel), the rest as in
# suite_big.sh; the `giga` kernel takes no sysctl. Launched by host/big29_batch.sh (-smp 32 -m 128G, second disk 3 x RAM) only when
# the host runs no other guest. A separate file so that guest/suite_big26.sh is never edited while another VM executes it.
# Large-guest suite for the refusal-redirect runs at 64 GiB (findings/26 §6): guest/suite_big.sh plus the tokens of suite_wm26.sh —
#   `redir` (vm.steer_redirect=1), `acct` (vm.steer_wm_account=1 + vm.steer_refuse_kswapd=1), `kwake` (vm.steer_refuse_kswapd=1 alone);
#   steer10rd kernel, patch 15. A separate file so that guest/suite_big.sh is never edited while another VM executes it. The rest is suite_big.sh verbatim:
# Quick suite variant for the large guests of findings/19 (scaling: 64 GiB / 16 vCPU): guest/suite_giga.sh (gigablock capture and
# the three-pass 1 GiB probe on every kernel) plus the suite_wm.sh fixes of 2026-11-03 (phase 2 without stress-ng --exec, token `nowm`,
# vm.steer_reserve_wm / vm.steer_r4 and the script hash in env.txt), and what a guest eight times larger needs:
#   * the work directory /var/tmp/fragwork is a fresh ext4 on the second virtio disk (/dev/vdb, WORKDEV=; run-arm-big.sh attaches it):
#     the root image has 16 GiB and the page-cache file alone is 1/4 of RAM (16 GiB; 3/8 = 24 GiB in the pilot);
#   * the zone geometry (zoneinfo spans -> 1 GiB regions per zone, guest/zone_geom.py) is written to env.txt and to every snapshot's
#     .geom.txt;
#   * the per-region census of the phase-A sampler reads kpageflags only (guest/region_census_big.py, one pass: content view and
#     free / movable / other pages per region); page_owner (region_taint.py, pageowner_agg.py) is read in the snapshots as before —
#     during an anon round of 32 GiB the page_owner text is tens of millions of records, too much for a 15-minute sampler;
#   * the 1 GiB probe is guest/probe_1g_big.sh (pass 3 also flushes the work filesystem's journal).
# Mix scaling (findings/19 §2): everything defined in percent of RAM scales by itself (anon rounds 25–50 % / 40–70 %, page-cache file
# 1/4 or 3/8 of RAM, phase-4 memcg = 70 % capped at 3 GiB — the cap is left, phase 4 follows the churn and never moves the region
# set, 14 §8.3); the file-tree churn is scaled with RAM (TREE_DIRS = 40 x RAM/8 GiB directories of 500 files: 313 on the 64 GiB guest (MemTotal 64150 MB),
# 160 k files per cycle) so that its slab residue per GiB is the 8 GiB mix's; the anon stressor gets vCPUs/2 workers (4 on 8 vCPUs, 8
# on 16) so that the per-vCPU churn rate is kept; the capped storm keeps its 512 MB memcg because the region is still 1 GiB — the
# storm's peak of ≈ 0.45 region is a per-region quantity, and boot + 1 stays the target; the storm's own file counts (200 x 1000 files,
# 4 x 50 k dentries) stay inside that cap. Nothing else changes. Tokens as in suite_wm.sh / suite_giga.sh.
#   suite_swap36.sh ARM OUTDIR [SCALE]
set -u
ARM=$1; OUT=$2; SCALE=${3:-1}
G=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$OUT"; exec >> "$OUT/suite.log" 2>&1   # plain redirect: a tee process substitution makes bare `wait` hang (bash 5.2)
dur() { python3 -I -c "import sys; print(max(5, int($1*$SCALE)))"; }
say() { echo "=== [$(date +%T) up=$(cut -d. -f1 /proc/uptime)s] $*"; }
WORK=/var/tmp/fragwork; mkdir -p $WORK
WORKDEV=${WORKDEV:-/dev/vdb}; WORKFS=none
if [ -b "$WORKDEV" ] && ! mountpoint -q $WORK; then
  mkfs.ext4 -q -F -E lazy_itable_init=0,lazy_journal_init=0 "$WORKDEV" && mount "$WORKDEV" $WORK && WORKFS=$WORKDEV
fi
geom() { python3 -I "$G/zone_geom.py"; }
# findings/35: swap tokens (set up before env.txt so that its `free -m` shows the swap)
SWAPTOK=none; case "$ARM" in *zswap*) SWAPTOK=zswap ;; *swap*) SWAPTOK=swap ;; esac
SWAPFILE=$WORK/swapfile; SWAP_GB=${SWAP_GB:-16}
if [ $SWAPTOK != none ]; then
  fallocate -l ${SWAP_GB}G $SWAPFILE || dd if=/dev/zero of=$SWAPFILE bs=1M count=$((SWAP_GB * 1024)) status=none
  chmod 600 $SWAPFILE; mkswap -q $SWAPFILE
  if ! swapon $SWAPFILE; then   # a fallocated file refused: write it out
    dd if=/dev/zero of=$SWAPFILE bs=1M count=$((SWAP_GB * 1024)) status=none; mkswap -q $SWAPFILE; swapon $SWAPFILE || echo "WARN: swapon failed"
  fi
  if [ $SWAPTOK = zswap ]; then echo 1 > /sys/module/zswap/parameters/enabled || echo "WARN: zswap not enabled"; fi
fi
# findings/36: the resident working set (started after the phase-0 snapshots)
WSET=0; case "$ARM" in *wset*) WSET=1 ;; esac
WSET_PCT=${WSET_PCT:-25}; WSET_HOT_PCT=${WSET_HOT_PCT:-20}; WSET_HOT_RETOUCH=${WSET_HOT_RETOUCH:-20}; WSET_COLD_PERIOD=${WSET_COLD_PERIOD:-300}
case "$ARM" in *wsetf*) WSET_COLD_PERIOD=100 ;; *wsetl*) WSET_PCT=35 ;; esac
WSETPID=""; wmark() { [ $WSET = 1 ] && echo "$1 $(date +%s) up=$(cut -d' ' -f1 /proc/uptime)" >> "$OUT/wset-marks.txt"; return 0; }
swapinfo() { echo "## psi memory"; cat /proc/pressure/memory 2>/dev/null; echo "## psi io"; cat /proc/pressure/io 2>/dev/null; echo "## psi cpu"; cat /proc/pressure/cpu 2>/dev/null
  echo "## meminfo swap"; grep -E '^(Swap|Zswap|Zswapped|Dirty|Writeback|Active|Inactive)' /proc/meminfo; echo "## swaps"; cat /proc/swaps; }
swapvm() { grep -E '^(pswp|pgpg|pgsteal_|pgscan_|pgfault|pgmajfault|workingset_|thp_swpout|thp_fault_|zswp|swap_ra|pgactivate|pgdeactivate|pgrefill|allocstall|nr_anon_pages|nr_file_pages|nr_swapcached)' /proc/vmstat; }

say "suite start arm=$ARM scale=$SCALE kernel=$(uname -r)"
{ uname -a; cat /proc/cmdline; sysctl vm.defrag_mode vm.min_free_kbytes vm.extfrag_threshold vm.compaction_proactiveness 2>/dev/null
  cat /sys/kernel/mm/transparent_hugepage/enabled /sys/kernel/mm/transparent_hugepage/defrag; nproc; free -m; } > "$OUT/env.txt"
case "$ARM" in
  *defrag*) sysctl -w vm.defrag_mode=1 ;;
  *)      sysctl -w vm.defrag_mode=0 ;;
esac
# steer kernel bits (vm.steer_nonmovable): 1 steer, +2 nosteal (no non-movable steal from Movable blocks), +4 pack (R3 best-fit)
SB=1; case "$ARM" in *nosteal*) SB=$((SB|2)) ;; esac; case "$ARM" in *pack*) SB=$((SB|4)) ;; esac
RSV=0; case "$ARM" in *rsv[0-9]*) RSV=$(echo "$ARM" | sed -E 's/.*rsv([0-9]+).*/\1/'); SB=$((SB|8)) ;; esac
STRICT=0; case "$ARM" in *strict*) STRICT=1; SB=$((SB|65536)) ;; esac
NOWM=0; case "$ARM" in *nowm*) NOWM=1 ;; esac
WM=0; case "$ARM" in *nowm*) ;; *wm*) WM=$(echo "$ARM" | sed -E 's/.*wm([0-9]*).*/\1/'); [ -z "$WM" ] && WM=32 ;; esac
REDIR=0; case "$ARM" in *redir*) REDIR=1 ;; esac   # findings/26, patch 15
ACCT=0; case "$ARM" in *acct*) ACCT=1 ;; esac
KWAKE=0; case "$ARM" in *acct*|*kwake*) KWAKE=1 ;; esac
if [ $SB -ne 1 ]; then sysctl -w vm.steer_nonmovable=$SB; fi
if [ $RSV -gt 0 ]; then sysctl -w vm.steer_reserve=$RSV || echo "WARN: no vm.steer_reserve on this kernel"; fi
if [ $STRICT = 1 ]; then sysctl -w vm.steer_reserve_strict=1 || echo "WARN: no vm.steer_reserve_strict on this kernel"; fi
if [ $WM -gt 0 ]; then sysctl -w vm.steer_wm_blocks=$WM || echo "WARN: no vm.steer_wm_blocks on this kernel"; fi
if [ $NOWM = 1 ]; then sysctl -w vm.steer_reserve_wm=0 || echo "WARN: no vm.steer_reserve_wm on this kernel"; fi
if [ $REDIR = 1 ]; then sysctl -w vm.steer_redirect=1 || echo "WARN: no vm.steer_redirect on this kernel"; fi
if [ $ACCT = 1 ]; then sysctl -w vm.steer_wm_account=1 || echo "WARN: no vm.steer_wm_account on this kernel"; fi
if [ $KWAKE = 1 ]; then sysctl -w vm.steer_refuse_kswapd=1 || echo "WARN: no vm.steer_refuse_kswapd on this kernel"; fi
PILOT=0; case "$ARM" in *pilot*) PILOT=1 ;; esac
# cap: run the phase-1 storm inside a 512 MB memory cgroup so its slab peak stays well under one 1 GiB region
CAP=0; case "$ARM" in *cap*) CAP=1 ;; esac
# age: hours of mixed churn before phase 1 so that free-list order no longer tracks pfn order (findings/05 suite 2, findings/07 §3c);
# AGE_T seconds (default 10800, not scaled by SCALE), a taint sample every AGE_SAMPLE s (default 900)
AGE=0; case "$ARM" in *age*|*pilot*) AGE=1 ;; esac
sysctl vm.defrag_mode >> "$OUT/env.txt"; sysctl vm.steer_nonmovable vm.steer_scan vm.steer_pack_scan vm.steer_reserve vm.steer_reserve_wm vm.steer_reserve_strict vm.steer_wm_blocks vm.steer_r4 >> "$OUT/env.txt" 2>/dev/null || true
sysctl vm.steer_redirect vm.steer_wm_account vm.steer_refuse_kswapd >> "$OUT/env.txt" 2>/dev/null || true
echo "pilot=$PILOT reserve=$RSV strict=$STRICT wm=$WM nowm=$NOWM redir=$REDIR acct=$ACCT kwake=$KWAKE" >> "$OUT/env.txt"
{ echo "swaptok=$SWAPTOK swap_gb=$SWAP_GB"; sysctl vm.swappiness vm.page-cluster vm.watermark_scale_factor; cat /proc/swaps
  echo "zswap: $(grep -H . /sys/module/zswap/parameters/* 2>/dev/null | sed 's|/sys/module/zswap/parameters/||' | tr '\n' ' ')"
  echo "lru_gen enabled: $(cat /sys/kernel/mm/lru_gen/enabled 2>/dev/null)"; } >> "$OUT/env.txt" 2>&1
echo "wset=$WSET pct=$WSET_PCT hot_pct=$WSET_HOT_PCT hot_retouch=$WSET_HOT_RETOUCH cold_period=$WSET_COLD_PERIOD" >> "$OUT/env.txt"
echo "script $(basename "$0") sha256 $(sha256sum "$0" | cut -c1-16)" >> "$OUT/env.txt"
echo "workfs $WORKFS at $WORK: $(df -h $WORK | tail -1)" >> "$OUT/env.txt"
geom >> "$OUT/env.txt"
# CPU time of the background workers: schedstat = run_ns wait_ns timeslices; stat fields 14/15 = utime stime (ticks)
kcost() { for k in kswapd0 kcompactd0; do p=$(pgrep -x $k | head -1); [ -n "$p" ] && echo "$k schedstat $(cat /proc/$p/schedstat) utime_stime $(awk '{print $14, $15}' /proc/$p/stat)"; done; }
cp /proc/vmstat "$OUT/vmstat-start.txt"
# Rik's gigablock observability (findings/16): small text every time, the per-pageblock scan only in snapshots
gtext() { echo "## giga vmstat"; grep -E '^(gigablock_|highatomic_free_to_movable|contig_frozen_range_)' /proc/vmstat
  echo "## giga zoneinfo"; awk '/^Node/ {z=$0} /free_nonmovable/ {print z, $0}' /proc/zoneinfo
  echo "## giga gigablocks"; cat /sys/kernel/debug/extfrag/gigablocks 2>/dev/null; }
gsnap() { { echo "### tag=$1 up=$(cut -d' ' -f1 /proc/uptime)"; gtext; } > "$OUT/snap/$1.giga.txt"
  [ -e /sys/kernel/debug/extfrag/gigablock_contig ] && cat /sys/kernel/debug/extfrag/gigablock_contig 2>/dev/null | gzip -c > "$OUT/snap/$1.gigablock_contig.txt.gz"; }
# per-region page census + cost counters next to every snapshot (snap.sh itself is shared with running VMs and is not edited)
xsnap() { "$G/snap.sh" "$OUT" "$1"
  python3 -I "$G/region_census_big.py" --movable-json "$OUT/snap/$1.movable.json" --content-json "$OUT/snap/$1.content.json" > /dev/null 2>&1
  { echo "### tag=$1"; geom; } > "$OUT/snap/$1.geom.txt"
  { echo "### tag=$1 up=$(cut -d' ' -f1 /proc/uptime)"; grep -E '^(allocstall|pgscan|pgsteal|oom_kill|compact_|pgmigrate|thp_fault|nr_free_pages|pgalloc_)' /proc/vmstat; kcost; } > "$OUT/snap/$1.cost.txt";
  cp /proc/vmstat "$OUT/snap/$1.vmstat.txt"; { echo "### tag=$1 up=$(cut -d' ' -f1 /proc/uptime)"; swapinfo; } > "$OUT/snap/$1.swap.txt"
  gsnap "$1"; }
# page_owner stacks: lower the threshold for attribution later
echo 1000 > /sys/kernel/debug/page_owner_stacks/count_threshold 2>/dev/null
# extfrag tracing for the whole run via tracefs (trace-cmd record did not survive the detached session).
# The reader is started inside a command substitution so it is not a job of this shell: the bare `wait`s below must not wait for it.
TR=/sys/kernel/tracing
echo 2048 > $TR/buffer_size_kb; echo > $TR/trace; echo 1 > $TR/events/kmem/mm_page_alloc_extfrag/enable
if [ "${LEAK:-0}" = 1 ]; then
  # Leak hunt (findings/06 §3.7): trace every pageblock relabel (set_pageblock_migratetype is the only runtime
  # writer of the label; the kprobe gets a stack) and every unreserve_highatomic_pageblock call, and keep raw
  # page_owner dumps (snap.sh, phase 6) for host/leak_analyze.py.  struct page pointers are mapped to pfns on the
  # host by pairing claim relabels with the mm_page_alloc_extfrag event that follows (__free_one_page cannot be probed).
  echo 'p:relabel set_pageblock_migratetype page=$arg1 mt=$arg2' >> $TR/kprobe_events
  echo 'p:unres unreserve_highatomic_pageblock' >> $TR/kprobe_events
  echo stacktrace > $TR/events/kprobes/relabel/trigger
  echo 1 > $TR/events/kprobes/relabel/enable; echo 1 > $TR/events/kprobes/unres/enable
  mkdir -p "$OUT/po"
fi
export LEAK
TRACEPID=$( cat $TR/trace_pipe > $WORK/extfrag.raw 2>/dev/null & echo $! )
sleep 2

say "phase 0: baseline"
xsnap p0-boot
"$G/probe.sh" "$OUT" p0-boot
[ -x "$G/probe_1g_big.sh" ] && "$G/probe_1g_big.sh" "$OUT" p0-boot   # per-candidate 1 GiB probe, three passes (findings/13)
xsnap p0-after-probe

if [ $WSET = 1 ]; then
  MEMM=$(( $(awk '/MemTotal/{print $2}' /proc/meminfo) / 1024 )); WMB=$(( MEMM * WSET_PCT / 100 ))
  WHOT=$(( WMB * 256 * WSET_HOT_PCT / 100 / WSET_HOT_RETOUCH ))   # hot touches per second: hot pages / mean re-touch time
  gcc -O2 -pthread -o /var/tmp/wset36 "$G/wset36.c" || echo "WARN: wset36 did not compile"
  say "working set: ${WMB} MB, hot ${WSET_HOT_PCT} % at ${WHOT}/s, cold period ${WSET_COLD_PERIOD}s"
  WSETPID=$( /var/tmp/wset36 $WMB $WSET_HOT_PCT $WHOT $WSET_COLD_PERIOD 2 4 "$OUT/wset" > /var/tmp/wset36.out 2>&1 & echo $! )
  for i in $(seq 1 300); do grep -q ready /var/tmp/wset36.out 2>/dev/null && break; sleep 1; done
  echo "wset pid $WSETPID $(cat /var/tmp/wset36.out)"; wmark start
  case "$ARM" in *wsetm*) [ "$PILOT" = 1 ] && AGE_PCTS=${AGE_PCTS:-"25 55 40 50 30 45"} ;; esac
fi

if [ $AGE = 1 ]; then
  if [ $PILOT = 1 ]; then T=${AGE_T:-1500}; AS=${AGE_SAMPLE:-150}; PCTS=${AGE_PCTS:-"40 70 55 65 45 60"}; FNUM=${AGE_FILE_NUM:-3}; FDEN=${AGE_FILE_DEN:-8}
  else T=${AGE_T:-10800}; AS=${AGE_SAMPLE:-900}; PCTS=${AGE_PCTS:-"25 50 35 45 30 40"}; FNUM=${AGE_FILE_NUM:-1}; FDEN=${AGE_FILE_DEN:-4}; fi
  say "phase A: aging churn ${T}s pilot=$PILOT (anon rounds of $PCTS % of RAM, fork/pthread + compile loop, file-tree slab churn, page-cache file $FNUM/$FDEN of RAM + drop_caches; sample every ${AS}s)"
  mkdir -p "$OUT/age" $WORK/age
  AEND=$((SECONDS+T)); wmark churn_start
  MEMM=$(( $(awk '/MemTotal/{print $2}' /proc/meminfo) / 1024 ))
  VMW=$(( $(nproc) / 2 )); [ $VMW -lt 1 ] && VMW=1        # anon stressor workers: vCPUs / 2 (4 on the 8 GiB / 8 vCPU guest)
  TREE_DIRS=$(( 40 * MEMM / 8192 )); [ $TREE_DIRS -lt 40 ] && TREE_DIRS=40   # file-tree churn scaled with RAM: 40 dirs x 500 files per 8 GiB
  echo "age workers: vm $VMW, tree dirs $TREE_DIRS (x 500 files), page-cache file $(( MEMM * FNUM / FDEN )) MB" | tee -a "$OUT/env.txt"
  # anon: mmap/touch/munmap cycles over 25–50 % of RAM (stress-ng divides --vm-bytes among its workers), every other round with
  # MADV_HUGEPAGE so order-9 buddies are allocated and freed as well.  With the 1/4-of-RAM page-cache file below the peak is
  # ~ 3/4 of RAM: the lists are churned but non-movable fallbacks keep a choice of blocks (a 70 % + 3/8 pilot was memory-full and
  # scattered the churn's own residue over every region in 4 minutes, which makes the placement test moot; findings/08)
  ( i=0; while [ $SECONDS -lt $AEND ]; do for pct in $PCTS; do
        [ $SECONDS -lt $AEND ] || break
        adv=""; [ $((i%2)) = 1 ] && adv="--vm-madvise hugepage"
        echo "### round $i pct $pct adv '$adv' t=$SECONDS" >> "$OUT/age/anon-metrics.txt"
        stress-ng --vm $VMW --vm-bytes $(( MEMM * pct / 100 ))M $adv -t 45 --metrics-brief >> "$OUT/age/anon-metrics.txt" 2>&1; i=$((i+1))
      done; done; echo "age anon rounds: $i" ) &
  # processes: fork/pthread bursts and a compile loop (fork+exec of gcc, cc1, as, ld; slab for task structs, mm, vmas, dentries)
  ( while [ $SECONDS -lt $AEND ]; do stress-ng --fork 2 --pthread 1 -t 60 -q; done ) &
  ( n=0; while [ $SECONDS -lt $AEND ]; do printf 'int main(){return %d;}\n' $n > $WORK/age/t.c; gcc -O1 -o $WORK/age/t $WORK/age/t.c 2>/dev/null; $WORK/age/t; n=$((n+1)); done; echo "age compiles: $n" ) &
  # build-like slab churn: a tree of TREE_DIRS x 500 small files (20 k on 8 GiB, 160 k on 64 GiB) is created, stat'ed, read and removed, over and over (dentries, inodes, buffer heads)
  ( n=0; while [ $SECONDS -lt $AEND ]; do d=$WORK/age/tree; mkdir -p $d
      for i in $(seq 1 $TREE_DIRS); do mkdir -p $d/d$i; for j in $(seq 1 500); do echo $j > $d/d$i/f$j; done; done
      find $d -type f -print0 | xargs -0 stat > /dev/null; find $d -type f -print0 | xargs -0 cat > /dev/null; rm -rf $d; n=$((n+1)); done; echo "age tree cycles: $n" ) &
  # page cache: a file of 1/4 of RAM read again and again; every 4th pass the caches are dropped, which frees order-0 pages in
  # LRU order, not pfn order, and merges them back into the high-order lists in that order
  dd if=/dev/zero of=$WORK/age/pc.bin bs=1M count=$(( MEMM * FNUM / FDEN )) status=none
  ( n=0; while [ $SECONDS -lt $AEND ]; do cat $WORK/age/pc.bin > /dev/null; n=$((n+1)); if [ $((n%4)) = 0 ]; then sync; echo 3 > /proc/sys/vm/drop_caches; fi; done; echo "age page-cache passes: $n" ) &
  # sampler: per-region taint, buddyinfo, steer counters, meminfo
  ( n=0; while [ $SECONDS -lt $AEND ]; do
      { echo "### n=$n t=$SECONDS up=$(cut -d' ' -f1 /proc/uptime)"; echo "## census"; python3 -I "$G/region_census_big.py"; echo "## buddyinfo"; cat /proc/buddyinfo
        echo "## steer"; cat /sys/kernel/debug/steer 2>/dev/null; echo "## meminfo"; grep -E 'MemFree|^Cached|^Slab|SReclaimable|AnonPages|AnonHugePages' /proc/meminfo
        echo "## vmstat"; grep -E '^(allocstall|pgscan|pgsteal|oom_kill|compact_|pgmigrate_success|thp_fault)' /proc/vmstat; echo "## kcost"; kcost; gtext; echo "## swap"; swapvm; swapinfo; [ -n "$WSETPID" ] && { echo "## wset"; grep -E '^(VmRSS|VmSwap)' /proc/$WSETPID/status; }; } > "$OUT/age/sample-$(printf %03d $n).txt" 2>&1
      n=$((n+1)); s=$((AEND-SECONDS)); [ $s -gt $AS ] && s=$AS; [ $s -gt 0 ] && sleep $s; done ) &
  wait; wmark churn_end
  pkill -x stress-ng; rm -rf $WORK/age; sync; echo 3 > /proc/sys/vm/drop_caches; sleep 2
  say "phase A done"
  xsnap pA-aged
fi

T=$(dur 240); say "phase 1: slab/dentry storm ${T}s$([ $CAP = 1 ] && echo ' (memcg-capped 512M)')"
mkdir -p $WORK/files
if [ $CAP = 1 ]; then mkdir -p /sys/fs/cgroup/stormcg && echo 512M > /sys/fs/cgroup/stormcg/memory.max; fi
incg() { if [ $CAP = 1 ]; then echo $BASHPID > /sys/fs/cgroup/stormcg/cgroup.procs; fi; "$@"; }
# 4x50k dentries + 200k files below: image has ~815k free inodes
( incg bash -c 'for i in $(seq 1 200); do d='$WORK'/files/d$i; mkdir -p $d; for j in $(seq 1 1000); do : > $d/f$j; done; done' ) &
( incg stress-ng --temp-path $WORK --dentry 4 --dentries 50000 --getdent 2 -t $T -q ) &
( incg bash -c 'end=$((SECONDS+'$T')); while [ $SECONDS -lt $end ]; do find / -xdev -type f -print0 2>/dev/null | xargs -0 stat >/dev/null 2>&1; done' ) &
wait
if [ $CAP = 1 ]; then { echo "## stormcg memory.events"; cat /sys/fs/cgroup/stormcg/memory.events; grep -E "^(slab_reclaimable|slab_unreclaimable|file) " /sys/fs/cgroup/stormcg/memory.stat; } > "$OUT/stormcg.txt"; fi
rm -rf $WORK/files &
xsnap p1-slab

T=$(dur 300); say "phase 2: process churn ${T}s"
stress-ng --fork 4 --pthread 2 --vfork 1 -t $T -q &   # --exec dropped (SIGILL on this guest took the stressor down; suite.sh fix of 2026-10-31)
( end=$((SECONDS+T)); while [ $SECONDS -lt $end ]; do for i in 1 2 3 4; do bash -c 'exec /bin/true' & done; wait; done ) &   # exec churn in its place
( end=$((SECONDS+T)); i=0; while [ $SECONDS -lt $end ]; do
    printf 'int main(){return %d;}\n' $i > $WORK/t.c; gcc -O1 -o $WORK/t $WORK/t.c 2>/dev/null; $WORK/t; i=$((i+1)); done; echo "compiles: $i" ) &
wait
xsnap p2-proc

T=$(dur 120); say "phase 3: network buffers ${T}s"
iperf3 -s -D -p 5201 >/dev/null 2>&1; sleep 1
iperf3 -c 127.0.0.1 -p 5201 -P 8 -t $T -J > "$OUT/iperf.json" 2>&1 &
stress-ng --sock 4 --udp 2 -t $T -q &
wait
pkill iperf3
xsnap p3-net

wmark phase4_start
T=$(dur 300); say "phase 4: page-cache churn under memcg pressure ${T}s"
MEMM=$(( $(awk '/MemTotal/{print $2}' /proc/meminfo) / 1024 ))
LIM=$(( MEMM * 70 / 100 )); [ $LIM -gt 3072 ] && LIM=3072                 # memcg limit: 3G, or 70 % of RAM on small guests
ANON=$(( LIM * 90 / 100 ))                                                # anon working set just under the limit; 64K-file cache (512M) overflows it
echo "memcg limit ${LIM}M anon ${ANON}M"
mkdir -p /sys/fs/cgroup/fragcg && echo ${LIM}M > /sys/fs/cgroup/fragcg/memory.max
mkdir -p $WORK/fio
( echo $BASHPID > /sys/fs/cgroup/fragcg/cgroup.procs
  fio --name=churn --directory=$WORK/fio --rw=randread --bs=4k --ioengine=psync --direct=0 \
      --numjobs=4 --nrfiles=2048 --filesize=64k --openfiles=128 --file_service_type=random \
      --time_based --runtime=$T --group_reporting --output-format=json --output="$OUT/fio.json" >/dev/null 2>&1 ) &
( echo $BASHPID > /sys/fs/cgroup/fragcg/cgroup.procs
  stress-ng --vm 2 --vm-bytes ${ANON}M --vm-keep -t $T -q ) &
wait
{ echo "## memory.events"; cat /sys/fs/cgroup/fragcg/memory.events; echo "## memory.stat"; cat /sys/fs/cgroup/fragcg/memory.stat; } > "$OUT/fragcg.txt"
rm -rf $WORK/fio &
xsnap p4-cache

if [ -n "$WSETPID" ]; then   # the working set ends with phase 4: the probes below see the zone as in findings/35
  wmark stop; grep -E '^(VmRSS|VmSwap|VmHWM)' /proc/$WSETPID/status > "$OUT/wset-end.txt" 2>&1; cp /proc/vmstat "$OUT/vmstat-wset-stop.txt"
  kill -TERM $WSETPID; for i in $(seq 1 60); do kill -0 $WSETPID 2>/dev/null || break; sleep 1; done; kill -KILL $WSETPID 2>/dev/null
fi
say "phase 5: probes before/after compaction"
"$G/probe.sh" "$OUT" p5-before
[ -x "$G/probe_1g_big.sh" ] && "$G/probe_1g_big.sh" "$OUT" p5-before   # per-candidate 1 GiB probe, three passes (findings/13)
xsnap p5-before
echo 1 > /proc/sys/vm/compact_memory
"$G/probe.sh" "$OUT" p5-after-compact
[ -x "$G/probe_1g_big.sh" ] && "$G/probe_1g_big.sh" "$OUT" p5-after-compact   # per-candidate 1 GiB probe, three passes (findings/13)
xsnap p5-after-compact

say "phase 6: attribution"
cat /sys/kernel/debug/page_owner_stacks/show_stacks > "$OUT/page_owner_stacks.txt" 2>/dev/null
# full page_owner dump: which allocation sites own non-movable pages, and in which kind of pageblock they sit
cat /sys/kernel/debug/page_owner > $WORK/page_owner.dump 2>/dev/null
[ "${LEAK:-0}" = 1 ] && gzip -c $WORK/page_owner.dump > "$OUT/po/p6-end.dump.gz"
python3 -I "$G/pageowner_agg.py" $WORK/page_owner.dump > "$OUT/page_owner_agg.json" 2>"$OUT/page_owner_agg.err"
echo "page_owner: $(python3 -I -c 'import json,sys; d=json.load(open(sys.argv[1])); print(d["pages_by_pagetype_blocktype"])' "$OUT/page_owner_agg.json" 2>/dev/null | cut -c1-300)"
slabtop -o -s c 2>/dev/null | head -40 > "$OUT/slabtop.txt"
echo 0 > $TR/events/kmem/mm_page_alloc_extfrag/enable
if [ "${LEAK:-0}" = 1 ]; then for e in relabel unres; do echo 0 > $TR/events/kprobes/$e/enable; done; fi
sleep 2; kill $TRACEPID 2>/dev/null
echo "extfrag raw lines: $(wc -l < $WORK/extfrag.raw)"; head -3 $WORK/extfrag.raw
gzip -c $WORK/extfrag.raw > "$OUT/extfrag.raw.gz"
# change_ownership=1: the pageblock label now matches the allocation (a claim); =0: the label stays (a steal that
# pollutes the block). fragmenting=1: the buddy taken was smaller than a pageblock. migratetypes: 0 U 1 M 2 R 3 HA 4 CMA
awk '/mm_page_alloc_extfrag/ {
  for (i=1;i<=NF;i++) { split($i,kv,"="); v[kv[1]]=kv[2] }
  key = (v["change_ownership"]==1 ? "claim" : "steal") (v["fragmenting"]==1 ? "-partial" : "-wholeblock") "[" v["alloc_migratetype"] "<-" v["fallback_migratetype"] "] order" v["alloc_order"]
  c[key]++ } END { for (k in c) print c[k], k }' $WORK/extfrag.raw | sort -rn > "$OUT/extfrag_events.txt"
echo "extfrag events: $(awk '{s+=$1} END{print s+0}' "$OUT/extfrag_events.txt") (top: $(head -3 "$OUT/extfrag_events.txt" | tr '\n' ';'))"
dmesg | grep -iE 'oom|warn|bug|error' | tail -20 > "$OUT/dmesg-issues.txt"
cp /proc/vmstat "$OUT/vmstat-end.txt"
if [ $SWAPTOK != none ]; then { echo "### end"; swapinfo; } > "$OUT/swap-end.txt"; swapoff $SWAPFILE 2>/dev/null || swapoff -a; fi
rm -rf $WORK 2>/dev/null; [ "$WORKFS" != none ] && { cd /; umount $WORK 2>/dev/null || true; }
say "suite done"
touch "$OUT/DONE"
