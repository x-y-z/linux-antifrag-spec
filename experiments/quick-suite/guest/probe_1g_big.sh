#!/bin/bash
# probe_1g_big.sh OUTDIR TAG [N] — probe_1g.sh (findings/13) for the large guests (findings/19): pass 3 also freezes/thaws the work
#   filesystem (/var/tmp/fragwork on /dev/vdb, env WORKFS) when it is a mount point, as the root fs is; otherwise identical.
# probe_1g.sh OUTDIR TAG [N] — the 1 GiB hugetlb probe with the allocator's answer per 1 GiB-aligned candidate (findings/13).
#
# Three passes, each asking for N gigantic pages (default as probe.sh: MemTotal/2 GiB rounded down) and freeing them again:
#   pass 1 "asis"   exactly what probe.sh does (write N to nr_hugepages), traced;
#   pass 2 "drain"  the same request issued right after lru_add_drain_all(), triggered from userspace with
#                   posix_fadvise(DONTNEED) on a dirty page (mm/fadvise.c), from one process without forks in between;
#   pass 3 "flush"  the same after a journal flush of the root filesystem (FIFREEZE + FITHAW: ext4_freeze ->
#                   jbd2_journal_flush checkpoints every transaction and drops the journal heads' buffer references)
#                   followed by the drain.
# Why: alloc_contig_frozen_pages() refuses a candidate range if page_is_unmovable() says no for any page *before* it
# calls alloc_contig_range() (which would drain the per-CPU LRU folio batches via lru_cache_disable()).  Folios in a
# per-CPU activate/deactivate batch have PG_lru cleared, new folios in an lru_add batch are not on the LRU yet; both hold a
# reference, so they count as unmovable although they are ordinary movable anon/file pages — pass 2 removes that artefact.
# Block-device buffer pages of ext4 metadata (GFP_NOFS|__GFP_MOVABLE|__GFP_NOFAIL, PG_private) are movable by label but
# buffer_migrate_folio_norefs() refuses them while jbd2 holds b_count on their buffers (until the checkpoint); then the
# range fails test_pages_isolated() after migration — pass 3 removes the transient part of that (the superblock and group
# descriptor buffers stay pinned for the life of the mount).  Pass 1 is the old metric.
# Kprobes (tracefs, $argN in return probes: v6.11+) on alloc_contig_frozen_pages -> page_is_unmovable (filter: refusals
# only) -> alloc_contig_frozen_range -> start_isolate_page_range -> isolate_migratepages_range / migrate_pages ->
# test_pages_isolated give, per candidate and attempt, the stage reached and the page that stopped it (pfn, kernel
# flags/refcount/mapping at that instant, its kpageflags now, its page_owner record).
# Output: OUTDIR/probe/TAG.p1g.{asis,drain,flush}.{json,txt,trace}; one summary line on stdout. Does not touch probe.sh's files.
out=$1; tag=$2; G=$(dirname "$0"); TR=/sys/kernel/tracing
mkdir -p "$out/probe"
MEMG=$(( $(awk '/MemTotal/{print $2}' /proc/meminfo) / 1048576 ))
N=${3:-$(( MEMG / 2 ))}
H1=/sys/kernel/mm/hugepages/hugepages-1048576kB/nr_hugepages
[ -e $H1 ] || { echo "[probe_1g $tag] no 1 GiB hugetlb size"; exit 0; }
I=$TR/instances/p1g; mkdir -p $I 2>/dev/null       # own trace instance: the suite's extfrag trace is not disturbed
EVS="acfp_e acfp_r acfr_e acfr_r sipr_e sipr_r smi_e imr_r mp_r piu_r"
cleanup() {
  for e in $EVS; do echo 0 > $I/events/kprobes/$e/enable 2>/dev/null; done
  echo 0 > $I/events/page_isolation/test_pages_isolated/enable 2>/dev/null
  for e in $EVS; do echo "-:$e" >> $TR/kprobe_events 2>/dev/null; done
  rmdir $I 2>/dev/null
}
trap cleanup EXIT
for e in $EVS; do echo "-:$e" >> $TR/kprobe_events 2>/dev/null; done    # stale definitions of an interrupted run
{
  echo 'p:acfp_e alloc_contig_frozen_pages_noprof nr=$arg1:u64 gfp=$arg2:x32 nid=$arg3:s32'
  echo 'r:acfp_r alloc_contig_frozen_pages_noprof page=$retval:x64'
  echo 'p:acfr_e alloc_contig_frozen_range_noprof start=$arg1:u64 end=$arg2:u64'
  echo 'r:acfr_r alloc_contig_frozen_range_noprof ret=$retval:s32'
  echo 'p:sipr_e start_isolate_page_range start=$arg1:u64 end=$arg2:u64'
  echo 'r:sipr_r start_isolate_page_range ret=$retval:s32'
  echo 'p:smi_e set_migratetype_isolate page=$arg1:x64 pfn=$arg3:u64'               # page_to_pfn(page) == pfn: vmemmap calibration
  echo 'r:imr_r isolate_migratepages_range ret=$retval:s32'
  echo 'r:mp_r migrate_pages ret=$retval:s32'
  echo 'r:piu_r page_is_unmovable page=$arg2:x64 ret=$retval:u8 flags=+0($arg2):x64 mapping=+24($arg2):x64 refc=+52($arg2):u32'
} >> $TR/kprobe_events 2> "$out/probe/$tag.p1g.kprobe.err" || echo "[probe_1g $tag] some kprobes failed: $(tr '\n' ' ' < "$out/probe/$tag.p1g.kprobe.err")"
echo 'ret != 0' > $I/events/kprobes/piu_r/filter 2>/dev/null
echo 8192 > $I/buffer_size_kb

# request() MODE: the hugetlb request from one python process; MODE=drain first forces lru_add_drain_all(), MODE=flush
# first flushes the root fs journal (freeze + thaw) and then drains; prints "got seconds"
request() {
  python3 -I - "$1" "$N" "$H1" <<'EOF'
import os, sys, time, fcntl
mode, n, h1 = sys.argv[1], sys.argv[2], sys.argv[3]
if mode == 'flush':
    FIFREEZE, FITHAW = 0xC0045877, 0xC0045878
    for mp in ['/'] + [m for m in [os.environ.get('WORKFS', '/var/tmp/fragwork')] if os.path.ismount(m)]:
        fd = os.open(mp, os.O_RDONLY)
        try: fcntl.ioctl(fd, FIFREEZE, 0)
        except OSError as e: print('freeze failed:', mp, e, file=sys.stderr)
        else: fcntl.ioctl(fd, FITHAW, 0)
        os.close(fd)
if mode in ('drain', 'flush'):
    # a dirty page that invalidate_mapping_pages() must skip makes fadvise(DONTNEED) call lru_add_drain_all() (mm/fadvise.c)
    fd = os.open('/var/tmp/.p1g-drain', os.O_RDWR | os.O_CREAT | os.O_TRUNC, 0o600)
    os.write(fd, b'\0' * 4096); os.posix_fadvise(fd, 0, 0, os.POSIX_FADV_DONTNEED); os.close(fd); os.unlink('/var/tmp/.p1g-drain')
t0 = time.monotonic()
fd = os.open(h1, os.O_WRONLY)
try: os.write(fd, n.encode())
except OSError: pass
os.close(fd)
t1 = time.monotonic()
print(open(h1).read().strip(), round(t1 - t0, 3))
EOF
}
run_pass() {   # run_pass MODE
  local m=$1 mf0 r got secs
  echo > $I/trace
  for e in $EVS; do echo 1 > $I/events/kprobes/$e/enable 2>/dev/null; done
  echo 1 > $I/events/page_isolation/test_pages_isolated/enable 2>/dev/null
  mf0=$(awk '/MemFree/{print $2}' /proc/meminfo)
  r=$(request $m 2>>"$out/probe/$tag.p1g.kprobe.err"); got=${r%% *}; secs=${r##* }
  for e in $EVS; do echo 0 > $I/events/kprobes/$e/enable 2>/dev/null; done
  echo 0 > $I/events/page_isolation/test_pages_isolated/enable 2>/dev/null
  cat $I/trace > "$out/probe/$tag.p1g.$m.trace"
  echo 0 > $H1
  python3 -I "$G/probe_1g.py" "$out/probe/$tag.p1g.$m.trace" --tag "$tag" --mode $m --asked $N --got "$got" --memfree-kb $mf0 \
    --seconds "$secs" ${VMM:+--vmemmap $VMM} --json "$out/probe/$tag.p1g.$m.json" > "$out/probe/$tag.p1g.$m.txt" 2>&1
  echo "$got"
}
# vmemmap calibration from the earliest pass of this boot that isolated something (a pass that allocates nothing cannot calibrate itself)
VMM=$(python3 -I -c 'import json,glob,sys
for f in sorted(glob.glob(sys.argv[1]+"/probe/*.p1g.*.json"), key=lambda f: json.load(open(f)).get("t0", 0) if False else f):
    try: v = json.load(open(f)).get("vmemmap")
    except Exception: v = None
    if v: print(v); break' "$out" 2>/dev/null)
g1=$(run_pass asis)
g2=$(run_pass drain)
g3=$(run_pass flush)
echo "[probe_1g $tag] 1G got $g1/$N as is, $g2/$N after lru_add_drain_all, $g3/$N after journal flush + drain; asis: $(grep -m1 '^candidates' "$out/probe/$tag.p1g.asis.txt" | cut -c1-200)"
