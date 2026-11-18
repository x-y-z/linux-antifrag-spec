#!/bin/bash
# Quick suite variant for the GigaBlocks index runs of findings/29 (patches 6-7 of kernels/gigablock-index): guest/suite_gigaidx.sh
# (findings/17) plus two tokens of the rebuilt `gigaidx` kernel —
#   token `acct`    -> vm.gigablock_strict_account=1 (patch 7: a movable caller's watermark view excludes the non-movable free pool,
#                      compaction's finish test follows, a targetless strict refusal wakes kswapd; meaningful with the stem `gigastrict`);
#   token `nowhole` -> vm.gigablock_index_whole=0 (patch 6 off: order >= pageblock_order requests refused by the placement path again,
#                      the 5-patch behaviour of findings/17). Default on the rebuilt kernel: whole-block requests go through the index.
# Both sysctls are recorded in env.txt. A separate file so that guest/suite_gigaidx.sh is never edited while another VM executes it.
# The rest is suite_gigaidx.sh verbatim:
# Quick suite variant for the GigaBlocks index runs (findings/17): guest/suite_giga.sh (findings/16: suite_wm.sh plus Rik van Riel's
# gigablock observability at every snapshot and phase-A sample) plus
#   - the free-buddy index of the `gigaidx` kernel (kernels/gigablock-index): debugfs extfrag/gigablock_index is appended to every
#     snapshot's and sample's giga text ("## giga index"; empty on kernels without it). /proc/pagetypeinfo is already in snap/<tag>.txt,
#     so the index can be checked against the free lists at every snapshot;
#   - the arm tokens of that kernel's sysctls: stem `gigastrict` -> vm.gigablock_movable_strict=1 (his design plus our strict refusal
#     of movable fallback onto the non-movable lists); token `noseed` -> vm.gigablock_claim_ahead=0 (no seeding / refill);
#     token `noidx` -> vm.gigablock_index=0 (his budgeted scan again); token `relgate` -> vm.gigablock_release_gate=1 (the release
#     pass runs from the kcompactd poll whenever the watermark closes the evacuation gate). Stem `gigaidx` = index on, nothing else;
#   - the steer sysctls are set only on a kernel that has them (the token `strict` also appears in `gigastrict`).
# A separate file so that guest/suite_giga.sh is never edited while another VM executes it (bash parses incrementally).
# The rest is suite_wm.sh / suite_pilot.sh:
#   token `strict`  — vm.steer_nonmovable bit 16 (0x10000) and vm.steer_reserve_strict=1 (steer kernels);
#   token `wm[<N>]` — vm.steer_wm_blocks=N (default 32); every snapshot's cost file and every phase-A sample record kswapd0 /
#                     kcompactd0 CPU time (/proc/<pid>/schedstat, utime/stime);
#   token `pilot`   — phase A runs the memory-full pilot mix (anon up to 70 % of RAM + 3/8-of-RAM file, AGE_T 1500 s, AGE_SAMPLE 150 s);
#                     `age` alone keeps the production mix (AGE_T 10800, AGE_SAMPLE 900);
#   token `rsv<N>`  — vm.steer_reserve=N pageblocks per region and vm.steer_nonmovable bit 8;
#   `cap` — the phase-1 storm inside a 512 MB memcg; the sampler and every snapshot also write the per-region page census
#   (guest/region_movable.py) and selected /proc/vmstat counters for the cost side.
#   suite_gigaidx29.sh ARM OUTDIR [SCALE]
set -u
ARM=$1; OUT=$2; SCALE=${3:-1}
G=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$OUT"; exec >> "$OUT/suite.log" 2>&1   # plain redirect: a tee process substitution makes bare `wait` hang (bash 5.2)
dur() { python3 -I -c "import sys; print(max(5, int($1*$SCALE)))"; }
say() { echo "=== [$(date +%T) up=$(cut -d. -f1 /proc/uptime)s] $*"; }
WORK=/var/tmp/fragwork; mkdir -p $WORK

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
WM=0; case "$ARM" in *wm*) WM=$(echo "$ARM" | sed -E 's/.*wm([0-9]*).*/\1/'); [ -z "$WM" ] && WM=32 ;; esac
if [ -e /proc/sys/vm/steer_nonmovable ]; then   # steer kernels only (findings/17: `strict` is also part of the stem `gigastrict`)
  if [ $SB -ne 1 ]; then sysctl -w vm.steer_nonmovable=$SB; fi
  if [ $RSV -gt 0 ]; then sysctl -w vm.steer_reserve=$RSV || echo "WARN: no vm.steer_reserve on this kernel"; fi
  if [ $STRICT = 1 ]; then sysctl -w vm.steer_reserve_strict=1 || echo "WARN: no vm.steer_reserve_strict on this kernel"; fi
  if [ $WM -gt 0 ]; then sysctl -w vm.steer_wm_blocks=$WM || echo "WARN: no vm.steer_wm_blocks on this kernel"; fi
fi
# gigaidx kernel (kernels/gigablock-index, findings/17): the four sysctls from the arm name; absent sysctls only warn
if [ -e /proc/sys/vm/gigablock_index ]; then
  case "$ARM" in gigastrict*) sysctl -w vm.gigablock_movable_strict=1 ;; esac
  case "$ARM" in *noseed*) sysctl -w vm.gigablock_claim_ahead=0 ;; esac
  case "$ARM" in *noidx*) sysctl -w vm.gigablock_index=0 ;; esac
  case "$ARM" in *relgate*) sysctl -w vm.gigablock_release_gate=1 ;; esac
  # findings/29 (patches 6-7): `acct` = the strict refusal's watermark accounting, `nowhole` = whole-block requests refused again
  case "$ARM" in *acct*) sysctl -w vm.gigablock_strict_account=1 || echo "WARN: no vm.gigablock_strict_account on this kernel" ;; esac
  case "$ARM" in *nowhole*) sysctl -w vm.gigablock_index_whole=0 || echo "WARN: no vm.gigablock_index_whole on this kernel" ;; esac
  sysctl vm.gigablock_index vm.gigablock_claim_ahead vm.gigablock_movable_strict vm.gigablock_release_gate >> "$OUT/env.txt"
  sysctl vm.gigablock_index_whole vm.gigablock_strict_account >> "$OUT/env.txt" 2>/dev/null || echo "gigablock_index_whole/strict_account: n/a (5-patch kernel)" >> "$OUT/env.txt"
else
  case "$ARM" in gigastrict*|*noseed*|*noidx*|*relgate*|*nowhole*) echo "WARN: arm $ARM asks for gigablock sysctls this kernel lacks" ;; esac
fi
PILOT=0; case "$ARM" in *pilot*) PILOT=1 ;; esac
# cap: run the phase-1 storm inside a 512 MB memory cgroup so its slab peak stays well under one 1 GiB region
CAP=0; case "$ARM" in *cap*) CAP=1 ;; esac
# age: hours of mixed churn before phase 1 so that free-list order no longer tracks pfn order (findings/05 suite 2, findings/07 §3c);
# AGE_T seconds (default 10800, not scaled by SCALE), a taint sample every AGE_SAMPLE s (default 900)
AGE=0; case "$ARM" in *age*|*pilot*) AGE=1 ;; esac
sysctl vm.defrag_mode >> "$OUT/env.txt"; sysctl vm.steer_nonmovable vm.steer_scan vm.steer_pack_scan vm.steer_reserve vm.steer_reserve_strict vm.steer_wm_blocks >> "$OUT/env.txt" 2>/dev/null || true
echo "pilot=$PILOT reserve=$RSV strict=$STRICT wm=$WM" >> "$OUT/env.txt"
# CPU time of the background workers: schedstat = run_ns wait_ns timeslices; stat fields 14/15 = utime stime (ticks)
kcost() { for k in kswapd0 kcompactd0; do p=$(pgrep -x $k | head -1); [ -n "$p" ] && echo "$k schedstat $(cat /proc/$p/schedstat) utime_stime $(awk '{print $14, $15}' /proc/$p/stat)"; done; }
cp /proc/vmstat "$OUT/vmstat-start.txt"
# Rik's gigablock observability (findings/16) and the free-buddy index (findings/17): small text every time, the per-pageblock scan only in snapshots
gtext() { echo "## giga vmstat"; grep -E '^(gigablock_|highatomic_free_to_movable|contig_frozen_range_)' /proc/vmstat
  echo "## giga zoneinfo"; awk '/^Node/ {z=$0} /free_nonmovable/ {print z, $0}' /proc/zoneinfo
  echo "## giga gigablocks"; cat /sys/kernel/debug/extfrag/gigablocks 2>/dev/null
  echo "## giga index"; cat /sys/kernel/debug/extfrag/gigablock_index 2>/dev/null; }
gsnap() { { echo "### tag=$1 up=$(cut -d' ' -f1 /proc/uptime)"; gtext; } > "$OUT/snap/$1.giga.txt"
  [ -e /sys/kernel/debug/extfrag/gigablock_contig ] && cat /sys/kernel/debug/extfrag/gigablock_contig 2>/dev/null | gzip -c > "$OUT/snap/$1.gigablock_contig.txt.gz"; }
# per-region page census + cost counters next to every snapshot (snap.sh itself is shared with running VMs and is not edited)
xsnap() { "$G/snap.sh" "$OUT" "$1"
  python3 -I "$G/region_movable.py" --json > "$OUT/snap/$1.movable.json" 2>/dev/null
  { echo "### tag=$1 up=$(cut -d' ' -f1 /proc/uptime)"; grep -E '^(allocstall|pgscan|pgsteal|oom_kill|compact_|pgmigrate|thp_fault|nr_free_pages|pgalloc_)' /proc/vmstat; kcost; } > "$OUT/snap/$1.cost.txt";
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
[ -x "$G/probe_1g.sh" ] && "$G/probe_1g.sh" "$OUT" p0-boot   # per-candidate 1 GiB probe, three passes (findings/13)
xsnap p0-after-probe

if [ $AGE = 1 ]; then
  if [ $PILOT = 1 ]; then T=${AGE_T:-1500}; AS=${AGE_SAMPLE:-150}; PCTS=${AGE_PCTS:-"40 70 55 65 45 60"}; FNUM=${AGE_FILE_NUM:-3}; FDEN=${AGE_FILE_DEN:-8}
  else T=${AGE_T:-10800}; AS=${AGE_SAMPLE:-900}; PCTS=${AGE_PCTS:-"25 50 35 45 30 40"}; FNUM=${AGE_FILE_NUM:-1}; FDEN=${AGE_FILE_DEN:-4}; fi
  say "phase A: aging churn ${T}s pilot=$PILOT (anon rounds of $PCTS % of RAM, fork/pthread + compile loop, file-tree slab churn, page-cache file $FNUM/$FDEN of RAM + drop_caches; sample every ${AS}s)"
  mkdir -p "$OUT/age" $WORK/age
  AEND=$((SECONDS+T))
  MEMM=$(( $(awk '/MemTotal/{print $2}' /proc/meminfo) / 1024 ))
  # anon: mmap/touch/munmap cycles over 25–50 % of RAM (stress-ng divides --vm-bytes among its workers), every other round with
  # MADV_HUGEPAGE so order-9 buddies are allocated and freed as well.  With the 1/4-of-RAM page-cache file below the peak is
  # ~ 3/4 of RAM: the lists are churned but non-movable fallbacks keep a choice of blocks (a 70 % + 3/8 pilot was memory-full and
  # scattered the churn's own residue over every region in 4 minutes, which makes the placement test moot; findings/08)
  ( i=0; while [ $SECONDS -lt $AEND ]; do for pct in $PCTS; do
        [ $SECONDS -lt $AEND ] || break
        adv=""; [ $((i%2)) = 1 ] && adv="--vm-madvise hugepage"
        stress-ng --vm 4 --vm-bytes $(( MEMM * pct / 100 ))M $adv -t 45 -q; i=$((i+1))
      done; done; echo "age anon rounds: $i" ) &
  # processes: fork/pthread bursts and a compile loop (fork+exec of gcc, cc1, as, ld; slab for task structs, mm, vmas, dentries)
  ( while [ $SECONDS -lt $AEND ]; do stress-ng --fork 2 --pthread 1 -t 60 -q; done ) &
  ( n=0; while [ $SECONDS -lt $AEND ]; do printf 'int main(){return %d;}\n' $n > $WORK/age/t.c; gcc -O1 -o $WORK/age/t $WORK/age/t.c 2>/dev/null; $WORK/age/t; n=$((n+1)); done; echo "age compiles: $n" ) &
  # build-like slab churn: a tree of 20 k small files is created, stat'ed, read and removed, over and over (dentries, inodes, buffer heads)
  ( n=0; while [ $SECONDS -lt $AEND ]; do d=$WORK/age/tree; mkdir -p $d
      for i in $(seq 1 40); do mkdir -p $d/d$i; for j in $(seq 1 500); do echo $j > $d/d$i/f$j; done; done
      find $d -type f -print0 | xargs -0 stat > /dev/null; find $d -type f -print0 | xargs -0 cat > /dev/null; rm -rf $d; n=$((n+1)); done; echo "age tree cycles: $n" ) &
  # page cache: a file of 1/4 of RAM read again and again; every 4th pass the caches are dropped, which frees order-0 pages in
  # LRU order, not pfn order, and merges them back into the high-order lists in that order
  dd if=/dev/zero of=$WORK/age/pc.bin bs=1M count=$(( MEMM * FNUM / FDEN )) status=none
  ( n=0; while [ $SECONDS -lt $AEND ]; do cat $WORK/age/pc.bin > /dev/null; n=$((n+1)); if [ $((n%4)) = 0 ]; then sync; echo 3 > /proc/sys/vm/drop_caches; fi; done; echo "age page-cache passes: $n" ) &
  # sampler: per-region taint, buddyinfo, steer counters, meminfo
  ( n=0; while [ $SECONDS -lt $AEND ]; do
      { echo "### n=$n t=$SECONDS up=$(cut -d' ' -f1 /proc/uptime)"; python3 -I "$G/region_taint.py"; echo "## buddyinfo"; cat /proc/buddyinfo
        echo "## steer"; cat /sys/kernel/debug/steer 2>/dev/null; echo "## meminfo"; grep -E 'MemFree|^Cached|^Slab|SReclaimable|AnonPages|AnonHugePages' /proc/meminfo
        echo "## movable"; python3 -I "$G/region_movable.py"; echo "## vmstat"; grep -E '^(allocstall|pgscan|pgsteal|oom_kill|compact_|pgmigrate_success|thp_fault)' /proc/vmstat; echo "## kcost"; kcost; gtext; } > "$OUT/age/sample-$(printf %03d $n).txt" 2>&1
      n=$((n+1)); s=$((AEND-SECONDS)); [ $s -gt $AS ] && s=$AS; [ $s -gt 0 ] && sleep $s; done ) &
  wait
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
stress-ng --fork 4 --exec 2 --pthread 2 --vfork 1 -t $T -q &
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

say "phase 5: probes before/after compaction"
"$G/probe.sh" "$OUT" p5-before
[ -x "$G/probe_1g.sh" ] && "$G/probe_1g.sh" "$OUT" p5-before   # per-candidate 1 GiB probe, three passes (findings/13)
xsnap p5-before
echo 1 > /proc/sys/vm/compact_memory
"$G/probe.sh" "$OUT" p5-after-compact
[ -x "$G/probe_1g.sh" ] && "$G/probe_1g.sh" "$OUT" p5-after-compact   # per-candidate 1 GiB probe, three passes (findings/13)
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
rm -rf $WORK
say "suite done"
touch "$OUT/DONE"
