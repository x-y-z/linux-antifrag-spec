#!/usr/bin/env python3 -I
"""Classify every pageblock (or 1G region with --order 18) of the system as
FREE / MOVABLE_ONLY / HAS_UNMOVABLE from /proc/kpageflags, and count unmovable
pages. Output: one JSON line. Bits per Documentation/admin-guide/mm/pagemap.rst.
The default unit is the 2 MiB block by pfn (order 9) on every kernel; `--order pageblock` scans the kernel's own
pageblock, whose order is read from /proc/pagetypeinfo and recorded as `pageblock_order` (2026-12-11)."""
import struct, re, sys, json
try: KPB = int(re.search(r'Page block order:\s*(\d+)', open('/proc/pagetypeinfo').read()).group(1))
except Exception: KPB = 9
order = 9
if len(sys.argv) > 2 and sys.argv[1] == '--order':
    order = KPB if sys.argv[2] == 'pageblock' else int(sys.argv[2])
LRU, SLAB, BUDDY, MMAP, ANON, SWAPBACKED, NOPAGE, PGTABLE = 5, 7, 10, 11, 12, 14, 20, 26
MOVABLE_MASK = (1 << LRU) | (1 << ANON) | (1 << SWAPBACKED) | (1 << MMAP)
zi = open('/proc/zoneinfo').read()
zones = []
for m in re.finditer(r'Node\s+(\d+), zone\s+(\w+)\n(.*?)(?=Node\s+\d+, zone|\Z)', zi, re.S):
    body = m.group(3)
    s = re.search(r'start_pfn:\s+(\d+)', body); n = re.search(r'spanned\s+(\d+)', body)
    p = re.search(r'present\s+(\d+)', body)
    if s and n and p and int(p.group(1)) > 0:
        zones.append((m.group(2), int(s.group(1)), int(n.group(1))))
f = open('/proc/kpageflags', 'rb')
tot = {'FREE': 0, 'MOVABLE_ONLY': 0, 'HAS_UNMOVABLE': 0, 'blocks': 0,
       'unmovable_pages': 0, 'pages': 0, 'order': order, 'pageblock_order': KPB}
per_zone = {}
step = 1 << order
for zname, s, n in zones:
    zt = {'FREE': 0, 'MOVABLE_ONLY': 0, 'HAS_UNMOVABLE': 0}
    first = (s + step - 1) >> order
    last = (s + n) >> order
    for pb in range(first, last):
        f.seek((pb << order) * 8)
        raw = f.read(8 << order)
        if len(raw) < 8 << order:
            break
        flags = struct.unpack('%dQ' % (len(raw) // 8), raw)
        tot['pages'] += len(flags)
        unm = 0
        allbuddy = True
        for fl in flags:
            if fl & (1 << NOPAGE):
                continue
            if fl & (1 << BUDDY):
                continue
            allbuddy = False
            if not (fl & MOVABLE_MASK):
                unm += 1
        tot['unmovable_pages'] += unm
        if allbuddy:
            cls = 'FREE'
        elif unm == 0:
            cls = 'MOVABLE_ONLY'
        else:
            cls = 'HAS_UNMOVABLE'
        tot[cls] += 1; zt[cls] += 1; tot['blocks'] += 1
    per_zone[zname] = zt
tot['zones'] = per_zone
if tot['blocks']:
    tot['U'] = round(tot['HAS_UNMOVABLE'] / tot['blocks'], 4)
    tot['A_after_compaction'] = round((tot['FREE'] + tot['MOVABLE_ONLY']) / tot['blocks'], 4)
    tot['A_now'] = round(tot['FREE'] / tot['blocks'], 4)
    up = tot['unmovable_pages'] / tot['pages'] if tot['pages'] else 0
    tot['unmovable_page_frac'] = round(up, 5)
    tot['scatter'] = round(tot['U'] / up, 2) if up > 0 else None
print(json.dumps(tot))
