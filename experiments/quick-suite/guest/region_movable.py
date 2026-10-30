#!/usr/bin/env python3
"""Per-1 GiB-region page census from /proc/kpageflags: free (buddy) pages, movable content (LRU/anon/swapbacked),
other content (the kpageflags view of non-movable content; includes pcp-held pages) and reserved pages.
Companion to region_taint.py for the R5 movable-side reserve (findings/11): how many movable pages sit in each
region, and how many pageblocks of it are free.  Usage: region_movable.py [--json]"""
import struct, re, sys, json, collections
PB = 9; REG = 18
NOPAGE = 1 << 20; BUDDY = 1 << 10; LRU = 1 << 5; ANON = 1 << 12; SWAPBACKED = 1 << 14; RESERVED = 1 << 32
ranges = []
for line in open('/proc/iomem'):
    m = re.match(r'\s*([0-9a-f]+)-([0-9a-f]+) : System RAM', line)
    if m: ranges.append((int(m.group(1), 16) >> 12, (int(m.group(2), 16) >> 12) + 1))
reg = collections.defaultdict(lambda: [0, 0, 0, 0, 0])   # region -> [pages, free, movable, other, reserved]
f = open('/proc/kpageflags', 'rb')
for s, e in ranges:
    f.seek(s * 8); data = f.read((e - s) * 8)
    for i in range(e - s):
        fl = struct.unpack_from('<Q', data, i * 8)[0]
        if fl & NOPAGE: continue
        c = reg[(s + i) >> REG]; c[0] += 1
        if fl & BUDDY: c[1] += 1
        elif fl & (LRU | ANON | SWAPBACKED): c[2] += 1
        elif fl & RESERVED: c[4] += 1
        else: c[3] += 1
out = [{'region': r, 'pages': c[0], 'free': c[1], 'free_blocks': c[1] >> PB, 'movable': c[2], 'other': c[3], 'reserved': c[4]}
       for r, c in sorted(reg.items())]
if '--json' in sys.argv: print(json.dumps(out)); sys.exit()
print('region   pages    free (blocks)  movable    other reserved')
for o in out:
    print('%6d %7d %7d (%3d) %8d %8d %8d' % (o['region'], o['pages'], o['free'], o['free_blocks'], o['movable'], o['other'], o['reserved']))
