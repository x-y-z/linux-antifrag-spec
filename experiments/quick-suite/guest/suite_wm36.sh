#!/bin/bash
# suite_wm36.sh (2026-12-11, findings/36 §7) = suite_wm34.sh + the constant-free-memory form of the growing creep:
#   token `bal`  — a movable ballast (guest/creep_ballast36.c: idle anonymous 4 KiB pages) of BAL_MB MiB is held from the start of
#                  phase A and handed back as the residents pin memory: after every spawn its target is
#                  BAL_MB - live residents x BAL_KB_PER_RES (default 1843 KiB, the measured footprint of an `ro` resident in
#                  findings/34: (1434 - 136) blocks' worth for 1450 residents), so that ballast + pinned volume is constant and the
#                  mix keeps the memory it started with while the tainted regions go 2, 3, 4, 5. BAL_MB defaults to
#                  GROW_MAX x BAL_KB_PER_RES (the ballast ends at zero: an 8 GiB guest under the pressure of findings/34's end
#                  state from the first hour); on a larger guest pass BAL_MB = the extra RAM (the mix then has what an 8 GiB guest
#                  has without any creep).
#   MIX_MB       — the RAM figure the phase-A mix is sized by (default: MemTotal): pass the 8 GiB guest's value on a larger guest.
#   every sample gets a `## ballast` section (target, the ballast's RSS, MemFree, MemAvailable).
# A separate file so that suite_wm34.sh is never edited while a VM executes it. The rest is suite_wm34.sh verbatim:
# Quick suite variant for the long-creep controls and the growing creep (findings/34): guest/suite_wm24.sh plus
#   tokens `redir` / `acct` / `kwake` of suite_wm26.sh (steer10rd kernel, patch 15; `acct` = production form v2: vm.steer_wm_account=1
#                      and vm.steer_refuse_kswapd=1), so that v2 runs under the long creep;
#   token `grow<N>`  — the growing creep: N residents per hour (guest/creep_resident34.c = creep_resident.c with a read-only touch, so a
#                      resident pins its 256 PTE pages, 400 open files and 4 kernel stacks but no anonymous page) that do not exit before
#                      the end of phase A; spawning stops at GROW_MAX (1400) live residents. The live non-movable volume grows linearly
#                      (about 2 MiB per resident) past one region's claimable capacity several times, then holds. Implies creep<N>.
# A separate file so that suite_wm24.sh is never edited while a VM executes it. The rest is suite_wm24.sh verbatim:
# Quick suite variant for the long-horizon THP-decay run (findings/24): guest/suite_wm.sh plus
#   token `long`     — phase A (the production mix's churn) runs LONG_T s (default 86400 = 24 h) instead of 10800; sample every AGE_SAMPLE (900) s;
#   token `creep<N>` — the slow non-movable creep that mimics long uptime, applied identically to every arm: N residents per hour
#                      (guest/creep_resident.c: a process that maps CREEP_MAP_MB (512) MiB touching one byte per 2 MiB = 256 PTE pages,
#                      keeps CREEP_FILES (400) small files open and CREEP_THREADS (4) idle threads, lives CREEP_LIFE_MIN..MAX s
#                      (3600..18000, uniform) and exits, so the population plateaus at ~N x 3 h and then turns over; log age/creep.log);
#   the phase-A sampler gains, per sample: a 128 x 2 MiB MADV_HUGEPAGE probe with the thp_fault_* deltas around it (as `lat`),
#   /proc/pagetypeinfo (free order-9 / order-10 buddies per migratetype), blockscan.py (pageblocks with any non-movable page by
#   kpageflags, next to region_taint.py's page_owner and content views), PSI, the resident count, nr_page_table_pages / slab / kernel
#   stack; a snapshot `pA-aged-live` is taken with the residents still alive before they are killed and the usual `pA-aged` follows.
# The rest is suite_wm.sh verbatim (a separate file so that suite_wm.sh is never edited while another VM executes it):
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
LONG=0; case "$ARM" in *long*) LONG=1 ;; esac; LONG_T=${LONG_T:-86400}
CREEP=0; case "$ARM" in *creep[0-9]*) CREEP=$(echo "$ARM" | sed -E 's/.*creep([0-9]+).*/\1/') ;; *creep*) CREEP=60 ;; esac
GROW=0; case "$ARM" in *grow[0-9]*) GROW=1; CREEP=$(echo "$ARM" | sed -E 's/.*grow([0-9]+).*/\1/') ;; *grow*) GROW=1; CREEP=90 ;; esac
GROW_MAX=${GROW_MAX:-1400}
BAL=0; case "$ARM" in *bal*) BAL=1 ;; esac
BAL_KB_PER_RES=${BAL_KB_PER_RES:-1843}; BAL_MB=${BAL_MB:-$(( GROW_MAX * BAL_KB_PER_RES / 1024 ))}
REDIR=0; case "$ARM" in *redir*) REDIR=1 ;; esac   # findings/26, patch 15
ACCT=0; case "$ARM" in *acct*) ACCT=1 ;; esac
KWAKE=0; case "$ARM" in *acct*|*kwake*) KWAKE=1 ;; esac
CREEP_MAP_MB=${CREEP_MAP_MB:-512}; CREEP_FILES=${CREEP_FILES:-400}; CREEP_THREADS=${CREEP_THREADS:-4}
CREEP_LIFE_MIN=${CREEP_LIFE_MIN:-3600}; CREEP_LIFE_MAX=${CREEP_LIFE_MAX:-18000}
CREEP_PERIOD=${CREEP_PERIOD:-$(( CREEP > 0 ? 3600 / CREEP : 0 ))}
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
echo "pilot=$PILOT reserve=$RSV strict=$STRICT wm=$WM nowm=$NOWM redir=$REDIR acct=$ACCT kwake=$KWAKE grow=$GROW grow_max=$GROW_MAX bal=$BAL bal_mb=$BAL_MB bal_kb_per_res=$BAL_KB_PER_RES mix_mb=${MIX_MB:-}" >> "$OUT/env.txt"
echo "long=$LONG long_t=$LONG_T creep_per_h=$CREEP creep_period=$CREEP_PERIOD creep_map_mb=$CREEP_MAP_MB creep_files=$CREEP_FILES creep_threads=$CREEP_THREADS creep_life=$CREEP_LIFE_MIN-$CREEP_LIFE_MAX" >> "$OUT/env.txt"
echo "script $(basename "$0") sha256 $(sha256sum "$0" | cut -c1-16)" >> "$OUT/env.txt"
# CPU time of the background workers: schedstat = run_ns wait_ns timeslices; stat fields 14/15 = utime stime (ticks)
kcost() { for k in kswapd0 kcompactd0; do p=$(pgrep -x $k | head -1); [ -n "$p" ] && echo "$k schedstat $(cat /proc/$p/schedstat) utime_stime $(awk '{print $14, $15}' /proc/$p/stat)"; done; }
cp /proc/vmstat "$OUT/vmstat-start.txt"
# per-region page census + cost counters next to every snapshot (snap.sh itself is shared with running VMs and is not edited)
xsnap() { "$G/snap.sh" "$OUT" "$1"
  python3 -I "$G/region_movable.py" --json > "$OUT/snap/$1.movable.json" 2>/dev/null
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
  if [ $LONG = 1 ]; then T=${AGE_T:-$LONG_T}; fi
  say "phase A: aging churn ${T}s pilot=$PILOT (anon rounds of $PCTS % of RAM, fork/pthread + compile loop, file-tree slab churn, page-cache file $FNUM/$FDEN of RAM + drop_caches; sample every ${AS}s)"
  mkdir -p "$OUT/age" $WORK/age
  AEND=$((SECONDS+T))
  MEMM=$(( $(awk '/MemTotal/{print $2}' /proc/meminfo) / 1024 )); [ -n "${MIX_MB:-}" ] && MEMM=$MIX_MB
  if [ $BAL = 1 ]; then   # the ballast first, so that the mix starts in the memory it will keep
    mkdir -p $WORK/creep && gcc -O1 -o $WORK/creep/ballast "$G/creep_ballast36.c" 2>> "$OUT/suite.log" || echo "WARN: ballast did not compile"
    echo $(( BAL_MB * 1024 )) > $WORK/creep/ballast.target
    ( setsid $WORK/creep/ballast $BAL_MB $WORK/creep/ballast.target >> "$OUT/age/ballast.log" 2>&1 < /dev/null & )   # not a job of this shell: the bare `wait` below must not wait for it
    sleep 1; BALPID=$(pgrep -x ballast | head -1)
    for i in $(seq 1 120); do grep -q '^ballast t=0' "$OUT/age/ballast.log" 2>/dev/null && break; sleep 1; done
    say "phase A: ballast ${BAL_MB} MiB up (pid $BALPID), ${BAL_KB_PER_RES} KiB handed back per live resident; mix sized by ${MEMM} MiB"
  fi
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
  if [ $CREEP -gt 0 ]; then   # creep<N>: N long-lived residents per hour (findings/24), lifetimes uniform in CREEP_LIFE_MIN..MAX
    RSRC=creep_resident.c; RO=""; if [ $GROW = 1 ]; then RSRC=creep_resident34.c; RO=ro; fi
    mkdir -p $WORK/creep && gcc -O1 -pthread -o $WORK/creep/resident "$G/$RSRC" 2>> "$OUT/suite.log" || echo "WARN: resident did not compile"
    [ $GROW = 1 ] && say "phase A: growing creep — residents do not exit, spawning stops at $GROW_MAX live"
    say "phase A: creep $CREEP residents/h (period ${CREEP_PERIOD}s, ${CREEP_MAP_MB} MiB map, $CREEP_FILES files, $CREEP_THREADS threads, life $CREEP_LIFE_MIN-$CREEP_LIFE_MAX s)"
    ( n=0; while [ $SECONDS -lt $AEND ]; do
        life=$(( CREEP_LIFE_MIN + (RANDOM * 32768 + RANDOM) % (CREEP_LIFE_MAX - CREEP_LIFE_MIN + 1) ))
        [ $life -gt $((AEND - SECONDS + 60)) ] && life=$((AEND - SECONDS + 60))
        if [ $GROW = 1 ]; then life=$((AEND - SECONDS + 60))
          if [ "$(pgrep -c -x resident)" -ge $GROW_MAX ]; then s=$((AEND-SECONDS)); [ $s -gt $CREEP_PERIOD ] && s=$CREEP_PERIOD; [ $s -gt 0 ] && sleep $s; continue; fi
        fi
        setsid $WORK/creep/resident $CREEP_MAP_MB $CREEP_FILES $WORK/creep/r$n $life $CREEP_THREADS $RO >> "$OUT/age/creep.log" 2>&1 < /dev/null &
        echo "spawn n=$n t=$SECONDS up=$(cut -d' ' -f1 /proc/uptime) pid=$! life=$life live=$(pgrep -c -x resident)" >> "$OUT/age/creep.log"
        if [ $BAL = 1 ]; then tk=$(( BAL_MB * 1024 - $(pgrep -c -x resident) * BAL_KB_PER_RES )); [ $tk -lt 0 ] && tk=0; echo $tk > $WORK/creep/ballast.target.new && mv $WORK/creep/ballast.target.new $WORK/creep/ballast.target; fi
        n=$((n+1)); s=$((AEND-SECONDS)); [ $s -gt $CREEP_PERIOD ] && s=$CREEP_PERIOD; [ $s -gt 0 ] && sleep $s; done; echo "age creep spawns: $n" ) &
  fi
  # sampler: per-region taint, buddyinfo, steer counters, meminfo; findings/24 additions: THP probe, pagetypeinfo, blockscan, PSI, residents
  ( n=0; while [ $SECONDS -lt $AEND ]; do
      a0=$(awk '/^thp_fault_alloc /{print $2}' /proc/vmstat); f0=$(awk '/^thp_fault_fallback /{print $2}' /proc/vmstat)
      pj=$(python3 -I "$G/thp_probe.py" 0.25 2>/dev/null)
      a1=$(awk '/^thp_fault_alloc /{print $2}' /proc/vmstat); f1=$(awk '/^thp_fault_fallback /{print $2}' /proc/vmstat)
      { echo "### n=$n t=$SECONDS up=$(cut -d' ' -f1 /proc/uptime)"; python3 -I "$G/region_taint.py"; echo "## buddyinfo"; cat /proc/buddyinfo
        echo "## steer"; cat /sys/kernel/debug/steer 2>/dev/null; echo "## meminfo"; grep -E 'MemFree|^Cached|^Slab|SReclaimable|SUnreclaim|AnonPages|AnonHugePages|PageTables|KernelStack' /proc/meminfo
        echo "## movable"; python3 -I "$G/region_movable.py"; echo "## vmstat"; grep -E '^(allocstall|pgscan|pgsteal|oom_kill|compact_|pgmigrate_success|thp_fault|nr_free_pages|nr_page_table_pages|nr_slab_|nr_kernel_stack|nr_anon_transparent)' /proc/vmstat; echo "## kcost"; kcost
        echo "## thp_probe"; echo "thp_alloc_before=$a0 thp_fallback_before=$f0 thp_alloc_after=$a1 thp_fallback_after=$f1 thp_alloc_d=$((a1-a0)) thp_fallback_d=$((f1-f0)) $pj"
        echo "## pagetypeinfo"; cat /proc/pagetypeinfo; echo "## blocks2m"; python3 -I "$G/blockscan.py"; echo "## psi"; cat /proc/pressure/memory 2>/dev/null
        echo "## creep"; echo "residents=$(pgrep -c -x resident) spawns=$(awk '/^spawn/{n++} END{print n+0}' "$OUT/age/creep.log" 2>/dev/null) open_files=$(awk '{print $1}' /proc/sys/fs/file-nr) procs=$(ls -d /proc/[0-9]* | wc -l)"
        echo "## loadavg"; cat /proc/loadavg; echo "## df"; df -k $WORK | tail -1; df -i $WORK | tail -1
        echo "## ballast"; echo "target_kb=$(cat $WORK/creep/ballast.target 2>/dev/null) rss_kb=$(awk '/VmRSS/{print $2}' /proc/$(pgrep -x ballast | head -1)/status 2>/dev/null) $(grep -E 'MemFree|MemAvailable' /proc/meminfo | tr -s ' ' | tr '\n' ' ')"; } > "$OUT/age/sample-$(printf %03d $n).txt" 2>&1
      n=$((n+1)); s=$((AEND-SECONDS)); [ $s -gt $AS ] && s=$AS; [ $s -gt 0 ] && sleep $s; done ) &
  wait
  pkill -x stress-ng
  if [ $CREEP -gt 0 ]; then   # the aged state with the residents still alive (what a long-uptime host looks like under load), then release them
    say "phase A: creep residents alive at the end: $(pgrep -c -x resident)"; xsnap pA-aged-live
    pkill -x resident; pkill -x ballast; sleep 5; echo "creep residents after kill: $(pgrep -c -x resident)"; rm -rf $WORK/creep
  fi
  rm -rf $WORK/age; sync; echo 3 > /proc/sys/vm/drop_caches; sleep 2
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
