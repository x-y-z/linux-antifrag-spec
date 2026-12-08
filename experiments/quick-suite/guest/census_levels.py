#!/usr/bin/env python3
"""Clean-unit census per level of the nest (findings/25, the headline of the measurement rules at every level):
64 KiB units, 2 MiB blocks and 1 GiB regions that hold no allocated non-movable page in the page_owner view
(gfp migratetype Unmovable / Reclaimable / HighAtomic, migrated records excluded — the rule of region_taint.py),
and none of the pages memblock kept (kpageflags RESERVED: kernel image, memmap — boot taint no page_owner record shows).
Works on any kernel: the levels are pfn arithmetic, not the kernel's pageblock. Only units wholly inside System RAM count.
Usage: census_levels.py [--json] [DUMP]      (DUMP: a saved page_owner dump instead of /sys/kernel/debug/page_owner)"""
import re, sys, json, array
SH = (('unit64k', 4), ('block2m', 9), ('region1g', 18))
RESERVED = 1 << 32; NOPAGE = 1 << 20
args = [a for a in sys.argv[1:] if not a.startswith('--')]
ranges = []
for line in open('/proc/iomem'):
    m = re.match(r'\s*([0-9a-f]+)-([0-9a-f]+) : System RAM', line)
    if m: ranges.append((int(m.group(1), 16) >> 12, (int(m.group(2), 16) >> 12) + 1))
def whole(sh):
    n = 0; ids = set()
    for s, e in ranges:
        a = (s + (1 << sh) - 1) >> sh; b = e >> sh
        if b > a: ids.update(range(a, b))
    return ids
res_units = set()
try:
    f = open('/proc/kpageflags', 'rb')
    for s, e in ranges:
        f.seek(s * 8); a = array.array('Q'); a.frombytes(f.read((e - s) * 8))
        for i in range(0, len(a), 16):
            for x in a[i:i + 16]:
                if x & RESERVED and not x & NOPAGE:
                    res_units.add((s + i) >> 4); break
except OSError:
    pass
nm_units = set(); nm_pages = 0; migrated = 0; by_type = {}
rec = []
def flush(rec):
    global nm_pages, migrated
    if len(rec) < 2: return
    m = re.match(r'Page allocated via order (\d+)', rec[0]); m2 = re.match(r'PFN 0x([0-9a-f]+) type (\w+)', rec[1])
    if not (m and m2) or m2.group(2) not in ('Unmovable', 'Reclaimable', 'HighAtomic'): return
    pfn = int(m2.group(1), 16); n = 1 << int(m.group(1))
    if any(l.startswith('Page has been migrated') for l in rec[2:]): migrated += n; return
    nm_pages += n; by_type[m2.group(2)] = by_type.get(m2.group(2), 0) + n
    nm_units.update(range(pfn >> 4, ((pfn + n - 1) >> 4) + 1))
for line in open(args[0] if args else '/sys/kernel/debug/page_owner', errors='replace'):
    if line.strip() == '': flush(rec); rec = []
    else: rec.append(line.rstrip('\n'))
flush(rec)
out = {'nm_pages': nm_pages, 'nm_pages_by_type': by_type, 'migrated_nm_pages': migrated, 'levels': {}}
for name, sh in SH:
    w = whole(sh)
    po = {u >> (sh - 4) for u in nm_units} & w
    rs = {u >> (sh - 4) for u in res_units} & w
    out['levels'][name] = {'total': len(w), 'po_tainted': len(po), 'reserved': len(rs), 'tainted': len(po | rs),
                           'clean': len(w) - len(po | rs)}
# the level-0 fill: non-movable pages per tainted unit, and tainted units per tainted block (what the reserve profile prices)
u = out['levels']['unit64k']['po_tainted']; b = out['levels']['block2m']['po_tainted']
out['pages_per_tainted_unit'] = round(nm_pages / u, 2) if u else 0
out['units_per_tainted_block'] = round(u / b, 2) if b else 0
if '--json' in sys.argv: print(json.dumps(out)); sys.exit()
print('non-movable pages (page_owner, migrated excluded): %d  %s' % (nm_pages, by_type))
for name, _ in SH:
    l = out['levels'][name]
    print('%-9s total %7d  tainted %7d (page_owner %d, reserved %d)  clean %7d' % (name, l['total'], l['tainted'], l['po_tainted'], l['reserved'], l['clean']))
print('pages per tainted unit %.2f of 16 ; tainted units per tainted block %.2f of 32' % (out['pages_per_tainted_unit'], out['units_per_tainted_block']))
