#!/usr/bin/env python3
"""What keeps a 1 GiB region from being allocatable as a gigantic page although nothing non-movable was *placed* there?
For every 1 GiB region: pages that alloc_contig_range would refuse (page_is_unmovable: refcount > 0, not LRU/anon/swapbacked,
not buddy, not reserved/hugetlb), joined with their page_owner record (gfp type, top frames), as a histogram per region.
/proc/kpagecount + /proc/kpageflags + /sys/kernel/debug/page_owner.  With --lru the LRU/anon pages of each region are also histogrammed by the kpageflags that matter for migration (private =
buffer heads, dirty, writeback, mlocked, unevictable, mapped, compound, anon/file).  Usage: pin_probe.py [--regions=4,5,6] [--top=N] [--lru]"""
import struct, re, sys, collections
PB = 9; REG = 18
NOPAGE = 1 << 20; BUDDY = 1 << 10; LRU = 1 << 5; ANON = 1 << 12; SWAPBACKED = 1 << 14; RESERVED = 1 << 32; HUGE = 1 << 17; SLAB = 1 << 7
want = None; top = 12; lru_hist = '--lru' in sys.argv
NAMES = [(1 << 4, 'dirty'), (1 << 8, 'writeback'), (1 << 11, 'private'), (1 << 12, 'anon'), (1 << 15, 'compound_head'), (1 << 16, 'compound_tail'),
         (1 << 18, 'unevictable'), (1 << 33, 'mlocked'), (1 << 6, 'active'), (1 << 7, 'slab')]
lru = collections.defaultdict(collections.Counter)
for a in sys.argv[1:]:
    if a.startswith('--regions='): want = {int(x) for x in a.split('=', 1)[1].split(',')}
    if a.startswith('--top='): top = int(a.split('=', 1)[1])
ranges = []
for line in open('/proc/iomem'):
    m = re.match(r'\s*([0-9a-f]+)-([0-9a-f]+) : System RAM', line)
    if m: ranges.append((int(m.group(1), 16) >> 12, (int(m.group(2), 16) >> 12) + 1))
pinned = {}   # pfn -> flags
ff = open('/proc/kpageflags', 'rb'); fc = open('/proc/kpagecount', 'rb')
for s, e in ranges:
    ff.seek(s * 8); fl = ff.read((e - s) * 8); fc.seek(s * 8); cn = fc.read((e - s) * 8)
    for i in range(e - s):
        f = struct.unpack_from('<Q', fl, i * 8)[0]
        if lru_hist and f & (LRU | ANON | SWAPBACKED) and (want is None or ((s + i) >> REG) in want):
            lru[(s + i) >> REG][' '.join(n for b, n in NAMES if f & b) or 'plain'] += 1
        if f & (NOPAGE | BUDDY | LRU | ANON | SWAPBACKED | RESERVED | HUGE): continue
        if struct.unpack_from('<q', cn, i * 8)[0] <= 0: continue
        pfn = s + i
        if want is None or (pfn >> REG) in want: pinned[pfn] = f
# page_owner: map every pfn of each allocated record to (type, frames)
owner = {}
rec = []
def flush(rec):
    if len(rec) < 2: return
    m = re.match(r'Page allocated via order (\d+)', rec[0]); m2 = re.match(r'PFN 0x([0-9a-f]+) type (\w+)', rec[1])
    if not (m and m2): return
    base = int(m2.group(1), 16); n = 1 << int(m.group(1))
    if want is not None and (base >> REG) not in want and ((base + n - 1) >> REG) not in want: return
    frames = [l.strip().split('+')[0] for l in rec[2:] if l.startswith(' ') and '+' in l]
    key = (m2.group(2), ' <- '.join(frames[:4]), 'migrated' if any(l.startswith('Page has been migrated') for l in rec) else '')
    for p in range(base, base + n):
        if p in pinned: owner[p] = key
for line in open('/sys/kernel/debug/page_owner', errors='replace'):
    if line.strip() == '': flush(rec); rec = []
    else: rec.append(line.rstrip('\n'))
flush(rec)
byreg = collections.defaultdict(collections.Counter); blocks = collections.defaultdict(set)
for pfn in pinned:
    r = pfn >> REG; blocks[r].add(pfn >> PB)
    byreg[r][owner.get(pfn, ('?', 'no page_owner record', ''))] += 1
for r in sorted(byreg):
    print('region %d: %d pinned pages in %d blocks' % (r, sum(byreg[r].values()), len(blocks[r])))
    for (typ, site, mig), n in byreg[r].most_common(top):
        print('  %6d  %-11s %s%s' % (n, typ, site, ' [' + mig + ']' if mig else ''))
if lru_hist:
    for r in sorted(lru):
        print('region %d: %d LRU/anon pages by flags' % (r, sum(lru[r].values())))
        for k, n in lru[r].most_common(top): print('  %6d  %s' % (n, k))
