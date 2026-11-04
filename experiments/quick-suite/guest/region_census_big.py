#!/usr/bin/env python3
"""Per-1 GiB-region census from /proc/kpageflags in one pass, for guests with tens of millions of pages (findings/19):
the content view of region_taint.py (blocks with a page that is neither free/buddy nor LRU/anon/swapbacked; includes pcp-held
pages) and the page census of region_movable.py (free / movable / other / reserved pages, free pageblocks), without reading
page_owner. array('Q') instead of struct.unpack_from per page: 16.7 M pages in a few seconds.
Usage: region_census_big.py [--movable-json FILE] [--content-json FILE]   (text report on stdout)"""
import re, sys, json, collections
from array import array
PB = 9; REG = 18
NOPAGE = 1 << 20; BUDDY = 1 << 10; LRU = 1 << 5; ANON = 1 << 12; SWAPBACKED = 1 << 14; RESERVED = 1 << 32
MOV = LRU | ANON | SWAPBACKED
ranges = []
for line in open('/proc/iomem'):
    m = re.match(r'\s*([0-9a-f]+)-([0-9a-f]+) : System RAM', line)
    if m: ranges.append((int(m.group(1), 16) >> 12, (int(m.group(2), 16) >> 12) + 1))
reg = collections.defaultdict(lambda: [0, 0, 0, 0, 0])        # region -> [pages, free, movable, other, reserved]
cblk = collections.Counter()                                  # block -> pages with unmovable content
f = open('/proc/kpageflags', 'rb')
CH = 1 << 20
for s, e in ranges:
    f.seek(s * 8)
    for c0 in range(s, e, CH):
        n = min(CH, e - c0)
        a = array('Q'); a.frombytes(f.read(n * 8))
        if sys.byteorder != 'little': a.byteswap()
        # one region at a time: chunk boundaries are region-aligned when CH divides 1 << REG
        rid = c0 >> REG
        for i0 in range(0, n, 1 << REG):
            c = reg[rid]; sub = a[i0:i0 + (1 << REG)]
            npg = nfree = nmov = nres = 0
            for i, fl in enumerate(sub):
                if fl & NOPAGE: continue
                npg += 1
                if fl & BUDDY: nfree += 1
                elif fl & MOV: nmov += 1
                else:
                    if fl & RESERVED: nres += 1
                    cblk[(c0 + i0 + i) >> PB] += 1
            c[0] += npg; c[1] += nfree; c[2] += nmov; c[4] += nres; c[3] += npg - nfree - nmov - nres
            rid += 1
content = collections.defaultdict(lambda: [0, 0])
for b, n in cblk.items(): content[b >> (REG - PB)][0] += 1; content[b >> (REG - PB)][1] += n
mov = [{'region': r, 'pages': c[0], 'free': c[1], 'free_blocks': c[1] >> PB, 'movable': c[2], 'other': c[3], 'reserved': c[4]} for r, c in sorted(reg.items())]
cont = [{'region': r, 'content_blocks': content.get(r, [0, 0])[0], 'content_pages': content.get(r, [0, 0])[1]} for r in sorted(reg)]
for i, a in enumerate(sys.argv):
    if a == '--movable-json': json.dump(mov, open(sys.argv[i + 1], 'w'))
    if a == '--content-json': json.dump(cont, open(sys.argv[i + 1], 'w'))
print('region   pages    free (blocks)  movable    other reserved | content blocks pages')
for o, c in zip(mov, cont):
    print('%6d %8d %8d (%3d) %8d %8d %8d | %7d %8d' % (o['region'], o['pages'], o['free'], o['free_blocks'], o['movable'], o['other'], o['reserved'], c['content_blocks'], c['content_pages']))
print('regions with content taint: %d of %d' % (sum(1 for c in cont if c['content_blocks']), len(cont)))
