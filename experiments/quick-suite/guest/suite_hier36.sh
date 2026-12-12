#!/bin/bash
# suite_hier36.sh (2026-12-11, findings/36) = suite_hier.sh + the tokens of patches 23-25 (kernel `hier25`):
#   token `w1c0`     — vm.steer_wm1_count=0: the level-1 watermark pick without the per-block movable-page test (patch 23 off = patch 21's pick)
#   token `rtime`    — vm.steer_refuse_timing=1: time the non-movable claim walk (patch 24; nm_ref1_walk_ns, nm_claim_walk_ns)
#   token `sc0n<N>`  — vm.steer_scan0=N: candidate blocks one level-0 scan may look at (patch 25; kernel default 64)
#   `hbits<N>` as before; bit 16 = the dry stamp of patch 22, bit 32 = the level-0 packing rule of patch 25 (hbits47 = 15 + 32);
#   `pack` (vm.steer_nonmovable bit 4, patch 3's budgeted best-fit over the list head) is level 0's rule without the index on a 64 KiB kernel.
# A separate file so that no script another VM executes is edited. The rest is suite_hier.sh verbatim:
# suite_hier.sh (2026-12-08) = suite_wm28.sh + the tokens of the two-level prototype (findings/25 TODO, kernel `hier`, patches 20-21):
#   token `hbits<N>` — vm.steer_h=N (1 bottom-up claim + run relabel, 2 movable up-chain check, 4 relabel gate, 8 merge rule; kernel default 15)
#   token `lv1r<N>`  — vm.steer_reserve1=N: r_1, wholly free 64 KiB units kept per tainted 2 MiB block (kernel default 32 = no movable content)
#   token `w1p<N>` / `w2p<N>` — vm.steer_wm1_pct / vm.steer_wm2_pct: the per-level kcompactd watermark as a fraction of the fan-out
#   token `norck`    — vm.steer_pcp_recheck=0 (patch 20 off)
#   MINFREE (default 45056, the value every 2 MiB-pageblock guest of this suite boots with): vm.min_free_kbytes is set to it on every
#   kernel, because khugepaged derives it from the pageblock size and a 64 KiB-pageblock kernel would run with a quarter of the watermarks;
#   every snapshot and phase-A sample also gets the clean-unit census per level (guest/census_levels.py: 64 KiB / 2 MiB / 1 GiB by page_owner).
# A separate file so that no script another VM executes is edited. The rest is suite_wm28.sh verbatim:
# Quick suite variant for the refusal-redirect runs (findings/26): guest/suite_wm.sh plus
#   token `redir` — vm.steer_redirect=1 (steer10rd kernel, patch 15): a movable request the strict pick refused goes on into the
#                   typed fallback under the reserve rule (claims a tainted region's whole free non-movable block above r);
#   token `acct`  — vm.steer_wm_account=1 and vm.steer_refuse_kswapd=1: whole blocks a movable request may not take do not
#                   satisfy the zone watermark's high-order check (kswapd's balance test included), and a refusal with no
#                   redirect target wakes kswapd from rmqueue();
#   token `kwake` — vm.steer_refuse_kswapd=1 alone.
#   token `lat`   — suite_wm18.sh's churn-time THP latency sampler (findings/18 §8, review A14): thp_probe.py 0.25 (128 MADV_HUGEPAGE
#                   faults of 2 MiB) every LAT_SAMPLE s (default 300) into age/thp_lat.txt with the thp_fault_* deltas around each
#                   sample — findings/28 item 6: does the strict refusal's THP burst of 24 §3.2 recur under production form v2?
# suite_wm28.sh (2026-11-18) = suite_wm26.sh + the `lat` token; a separate file so that neither suite_wm26.sh nor suite_wm18.sh is
# edited while another VM executes it. The rest is suite_wm26.sh verbatim:
# Quick suite variant for the R5 reserve-as-watermark runs (findings/14): guest/suite_pilot.sh plus
#   token `strict`  — vm.steer_nonmovable bit 16 (0x10000) and vm.steer_reserve_strict=1 (both kernels refuse instead of escaping);
#   token `wm[<N>]` — vm.steer_wm_blocks=N (default 32): kcompactd keeps N whole free pageblocks per zone outside the reserve (patch 10);
#   every snapshot's cost file and every phase-A sample also record kswapd0/kcompactd0 CPU time (/proc/<pid>/schedstat, utime/stime).
# A separate file so that guest/suite_pilot.sh is never edited while another VM executes it. The rest is suite_pilot.sh:
#   token `pilot`   — phase A runs the memory-full pilot mix of findings/08 §3.5 (anon up to 70 % of RAM in 45 s rounds plus a
#                     3/8-of-RAM page-cache file; AGE_T default 1500 s, AGE_SAMPLE 150 s) instead of the production mix;
#                     `age` alone keeps the production mix (AGE_T 10800, AGE_SAMPLE 900). Override: AGE_PCTS, AGE_FILE_NUM/AGE_FILE_DEN.
#   token `rsv<N>`  — vm.steer_reserve=N pageblocks per region and vm.steer_nonmovable bit 8 (R5 on; steer5 kernel);
#   the sampler and every snapshot also write the per-region page census (guest/region_movable.py: free / movable / other pages per
#   1 GiB region) and selected /proc/vmstat counters (allocstall, pgscan, pgsteal, oom_kill, compaction) for the cost side.
# A separate file so that guest/suite.sh is never edited while another VM executes it (bash parses incrementally).
#   suite_pilot.sh ARM OUTDIR [SCALE]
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
NOWM=0; case "$ARM" in *nowm*) NOWM=1 ;; esac   # patch 6's watermark form off (2026-11-03: was read as `wm`)
WM=0; case "$ARM" in *nowm*) ;; *wm*) WM=$(echo "$ARM" | sed -E 's/.*wm([0-9]*).*/\1/'); [ -z "$WM" ] && WM=32 ;; esac
REDIR=0; case "$ARM" in *redir*) REDIR=1 ;; esac   # findings/26, patch 15
ACCT=0; case "$ARM" in *acct*) ACCT=1 ;; esac
KWAKE=0; case "$ARM" in *acct*|*kwake*) KWAKE=1 ;; esac
HB=""; case "$ARM" in *hbits[0-9]*) HB=$(echo "$ARM" | sed -E 's/.*hbits([0-9]+).*/\1/') ;; esac
R1=""; case "$ARM" in *lv1r[0-9]*) R1=$(echo "$ARM" | sed -E 's/.*lv1r([0-9]+).*/\1/') ;; esac
W1P=""; case "$ARM" in *w1p[0-9]*) W1P=$(echo "$ARM" | sed -E 's/.*w1p([0-9]+).*/\1/') ;; esac
W2P=""; case "$ARM" in *w2p[0-9]*) W2P=$(echo "$ARM" | sed -E 's/.*w2p([0-9]+).*/\1/') ;; esac
NORCK=0; case "$ARM" in *norck*) NORCK=1 ;; esac
W1C0=0; case "$ARM" in *w1c0*) W1C0=1 ;; esac
RTIME=0; case "$ARM" in *rtime*) RTIME=1 ;; esac
SC0=""; case "$ARM" in *sc0n[0-9]*) SC0=$(echo "$ARM" | sed -E 's/.*sc0n([0-9]+).*/\1/') ;; esac
[ $W1C0 = 1 ] && { sysctl -w vm.steer_wm1_count=0 || echo "WARN: no vm.steer_wm1_count on this kernel"; }
[ $RTIME = 1 ] && { sysctl -w vm.steer_refuse_timing=1 || echo "WARN: no vm.steer_refuse_timing on this kernel"; }
[ -n "$SC0" ] && { sysctl -w vm.steer_scan0=$SC0 || echo "WARN: no vm.steer_scan0 on this kernel"; }
[ -n "$HB" ] && { sysctl -w vm.steer_h=$HB || echo "WARN: no vm.steer_h on this kernel"; }
[ -n "$R1" ] && { sysctl -w vm.steer_reserve1=$R1 || echo "WARN: no vm.steer_reserve1 on this kernel"; }
[ -n "$W1P" ] && { sysctl -w vm.steer_wm1_pct=$W1P || echo "WARN: no vm.steer_wm1_pct on this kernel"; }
[ -n "$W2P" ] && { sysctl -w vm.steer_wm2_pct=$W2P || echo "WARN: no vm.steer_wm2_pct on this kernel"; }
[ $NORCK = 1 ] && { sysctl -w vm.steer_pcp_recheck=0 || echo "WARN: no vm.steer_pcp_recheck on this kernel"; }
sysctl -w vm.min_free_kbytes=${MINFREE:-45056}
LAT=0; case "$ARM" in *lat*) LAT=1 ;; esac; LAT_SAMPLE=${LAT_SAMPLE:-300}   # findings/28 (suite_wm18.sh's token)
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
sysctl vm.steer_h vm.steer_reserve1 vm.steer_scan1 vm.steer_wm1_pct vm.steer_wm2_pct vm.steer_pcp_recheck >> "$OUT/env.txt" 2>/dev/null || true
sysctl vm.steer_wm1_count vm.steer_refuse_timing vm.steer_scan0 >> "$OUT/env.txt" 2>/dev/null || true
sysctl vm.min_free_kbytes >> "$OUT/env.txt"; echo "hbits=$HB lv1r=$R1 w1p=$W1P w2p=$W2P norck=$NORCK w1c0=$W1C0 rtime=$RTIME sc0=$SC0" >> "$OUT/env.txt"
echo "pilot=$PILOT reserve=$RSV strict=$STRICT wm=$WM nowm=$NOWM redir=$REDIR acct=$ACCT kwake=$KWAKE lat=$LAT lat_sample=$LAT_SAMPLE" >> "$OUT/env.txt"
echo "script $(basename "$0") sha256 $(sha256sum "$0" | cut -c1-16)" >> "$OUT/env.txt"
# CPU time of the background workers: schedstat = run_ns wait_ns timeslices; stat fields 14/15 = utime stime (ticks)
kcost() { for k in kswapd0 kcompactd0; do p=$(pgrep -x $k | head -1); [ -n "$p" ] && echo "$k schedstat $(cat /proc/$p/schedstat) utime_stime $(awk '{print $14, $15}' /proc/$p/stat)"; done; }
cp /proc/vmstat "$OUT/vmstat-start.txt"
# per-region page census + cost counters next to every snapshot (snap.sh itself is shared with running VMs and is not edited)
xsnap() { "$G/snap.sh" "$OUT" "$1"
  python3 -I "$G/region_movable.py" --json > "$OUT/snap/$1.movable.json" 2>/dev/null
  python3 -I "$G/census_levels.py" --json > "$OUT/snap/$1.levels.json" 2>/dev/null
  { echo "### tag=$1 up=$(cut -d' ' -f1 /proc/uptime)"; grep -E '^(allocstall|pgscan|pgsteal|oom_kill|compact_|pgmigrate|thp_fault|nr_free_pages|pgalloc_)' /proc/vmstat; kcost; } > "$OUT/snap/$1.cost.txt"; }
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
  if [ $LAT = 1 ]; then   # lat: churn-time THP fault latency, 128 x 2 MiB MADV_HUGEPAGE faults every LAT_SAMPLE s (18 §8, A14)
    ( n=0; sleep 30; while [ $SECONDS -lt $AEND ]; do
        a0=$(awk '/^thp_fault_alloc /{print $2}' /proc/vmstat); f0=$(awk '/^thp_fault_fallback /{print $2}' /proc/vmstat)
        j=$(python3 -I "$G/thp_probe.py" 0.25 2>/dev/null)
        a1=$(awk '/^thp_fault_alloc /{print $2}' /proc/vmstat); f1=$(awk '/^thp_fault_fallback /{print $2}' /proc/vmstat)
        echo "n=$n t=$SECONDS up=$(cut -d' ' -f1 /proc/uptime) thp_alloc_d=$((a1-a0)) thp_fallback_d=$((f1-f0)) $j" >> "$OUT/age/thp_lat.txt"
        n=$((n+1)); s=$((AEND-SECONDS)); [ $s -gt $LAT_SAMPLE ] && s=$LAT_SAMPLE; [ $s -gt 0 ] && sleep $s; done; echo "lat samples: $n" ) &
  fi
  # sampler: per-region taint, buddyinfo, steer counters, meminfo
  ( n=0; while [ $SECONDS -lt $AEND ]; do
      { echo "### n=$n t=$SECONDS up=$(cut -d' ' -f1 /proc/uptime)"; python3 -I "$G/region_taint.py"; echo "## buddyinfo"; cat /proc/buddyinfo
        echo "## steer"; cat /sys/kernel/debug/steer 2>/dev/null; echo "## meminfo"; grep -E 'MemFree|^Cached|^Slab|SReclaimable|AnonPages|AnonHugePages' /proc/meminfo
        echo "## movable"; python3 -I "$G/region_movable.py"; echo "## levels"; python3 -I "$G/census_levels.py" --json; echo "## vmstat"; grep -E '^(allocstall|pgscan|pgsteal|oom_kill|compact_|pgmigrate_success|thp_fault)' /proc/vmstat; echo "## kcost"; kcost; } > "$OUT/age/sample-$(printf %03d $n).txt" 2>&1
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
stress-ng --fork 4 --pthread 2 --vfork 1 -t $T -q &   # --exec dropped (SIGILL on this guest took the stressor down; suite.sh had the fix since 2026-10-31, here since 2026-11-03)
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
xsnap p5-before
echo 1 > /proc/sys/vm/compact_memory
"$G/probe.sh" "$OUT" p5-after-compact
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
