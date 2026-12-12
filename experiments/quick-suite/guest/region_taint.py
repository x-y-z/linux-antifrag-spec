#!/usr/bin/env python3
"""Per-1 GiB-region taint on any kernel. Two views per region: kpageflags content (blocks with a page that is
neither free/buddy nor LRU/anon/swapbacked — includes pcp-held pages) and page_owner (allocated pages whose gfp
migratetype is non-movable, migrated records excluded; distinct blocks; their current labels).
Since 2026-12-11 `po_nm_blocks` are 2 MiB blocks by pfn on every kernel; the kernel's own pageblocks (order read from
/proc/pagetypeinfo, recorded as `pageblock_order`) are `po_nm_pageblocks`, and the labels are per kernel pageblock.
Usage: region_taint.py [--json]"""
import struct, re, sys, json, collections
PB = 9; REG = 18          # 2 MiB block and 1 GiB region by pfn, whatever the kernel's pageblock is
try: KPB = int(re.search(r'Page block order:\s*(\d+)', open('/proc/pagetypeinfo').read()).group(1))
except Exception: KPB = 9
NOPAGE = 1 << 20; BUDDY = 1 << 10; LRU = 1 << 5; ANON = 1 << 12; SWAPBACKED = 1 << 14; SLAB = 1 << 7; RESERVED = 1 << 32
ranges = []
for line in open('/proc/iomem'):
    m = re.match(r'\s*([0-9a-f]+)-([0-9a-f]+) : System RAM', line)
    if m: ranges.append((int(m.group(1), 16) >> 12, (int(m.group(2), 16) >> 12) + 1))
content = collections.defaultdict(lambda: [0, 0, 0])      # region -> [blocks with unmovable content, unmovable pages, reserved pages]
f = open('/proc/kpageflags', 'rb')
for s, e in ranges:
    f.seek(s * 8); data = f.read((e - s) * 8)
    blk_u = collections.Counter(); blk_r = collections.Counter()
    for i in range(e - s):
        fl = struct.unpack_from('<Q', data, i * 8)[0]
        if fl & NOPAGE: continue
        pfn = s + i
        if not (fl & (BUDDY | LRU | ANON | SWAPBACKED)):
            blk_u[pfn >> PB] += 1
    for b, n in blk_u.items():
        content[b >> (REG - PB)][0] += 1; content[b >> (REG - PB)][1] += n
po = collections.defaultdict(lambda: [0, set(), collections.Counter(), 0, set()])   # region -> [nm pages, nm blocks, labels of nm blocks, migrated nm pages]
rec = []
def flush(rec):
    if len(rec) < 2: return
    m = re.match(r'Page allocated via order (\d+)', rec[0]); m2 = re.match(r'PFN 0x([0-9a-f]+) type (\w+) Block (\d+) type (\w+)', rec[1])
    if not (m and m2): return
    if m2.group(2) not in ('Unmovable', 'Reclaimable', 'HighAtomic'): return
    pfn = int(m2.group(1), 16); r = pfn >> REG; n = 1 << int(m.group(1)); blk = int(m2.group(3))
    if any(l.startswith('Page has been migrated') for l in rec[2:]): po[r][3] += n; return
    po[r][0] += n; po[r][1].add(pfn >> PB); po[r][2][(blk, m2.group(4))] = 1; po[r][4].add(blk)
for line in open('/sys/kernel/debug/page_owner', errors='replace'):
    if line.strip() == '': flush(rec); rec = []
    else: rec.append(line.rstrip('\n'))
flush(rec)
out = []
for r in sorted(set(content) | set(po)):
    c = content.get(r, [0, 0, 0]); p = po.get(r, [0, set(), collections.Counter(), 0, set()])
    labels = collections.Counter(k[1] for k in p[2])
    out.append({'region': r, 'content_blocks': c[0], 'content_pages': c[1], 'po_nm_pages': p[0], 'po_nm_blocks': len(p[1]), 'po_nm_pageblocks': len(p[4]), 'pageblock_order': KPB,
                'po_nm_block_labels': dict(labels), 'po_migrated_nm_pages': p[3]})
if '--json' in sys.argv: print(json.dumps(out)); sys.exit()
print('region  content: blocks pages | page_owner non-movable: pages blocks labels(migrated pages)')
for o in out:
    print('%6d  %7d %8d | %8d %6d %s (%d)' % (o['region'], o['content_blocks'], o['content_pages'], o['po_nm_pages'], o['po_nm_blocks'], o['po_nm_block_labels'], o['po_migrated_nm_pages']))
tc = sum(1 for o in out if o['content_blocks']); tp = sum(1 for o in out if o['po_nm_pages'])
print('regions with content taint: %d ; with page_owner non-movable pages: %d ; of %d' % (tc, tp, len(out)))
