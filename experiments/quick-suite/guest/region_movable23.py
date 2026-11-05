#!/usr/bin/env python3
"""Per-1 GiB-region page census from /proc/kpageflags, as region_movable.py (free, movable, other, reserved pages and free
pageblocks per region) plus the movable pages split by the classes that matter for evacuation (findings/23, 13 §4):
  thp     — pages of a transparent huge page (THP flag): compaction migrates them only at pageblock order,
  anon    — other anon/swapbacked pages,
  filepriv — page-cache pages with PG_private (buffer heads: ext4 metadata, the jbd2-pinned class B),
  file    — other page-cache pages.
A new file so that region_movable.py is not edited while another VM runs it.  Usage: region_movable23.py [--json]"""
import struct, re, sys, json, collections
PB = 9; REG = 18
NOPAGE = 1 << 20; BUDDY = 1 << 10; LRU = 1 << 5; ANON = 1 << 12; SWAPBACKED = 1 << 14; RESERVED = 1 << 32
THP = 1 << 22; PRIVATE = 1 << 36
ranges = []
for line in open('/proc/iomem'):
    m = re.match(r'\s*([0-9a-f]+)-([0-9a-f]+) : System RAM', line)
    if m: ranges.append((int(m.group(1), 16) >> 12, (int(m.group(2), 16) >> 12) + 1))
keys = ['pages', 'free', 'movable', 'other', 'reserved', 'thp', 'anon', 'filepriv', 'file']
reg = collections.defaultdict(lambda: dict.fromkeys(keys, 0))
f = open('/proc/kpageflags', 'rb')
for s, e in ranges:
    f.seek(s * 8); data = f.read((e - s) * 8)
    for i in range(e - s):
        fl = struct.unpack_from('<Q', data, i * 8)[0]
        if fl & NOPAGE: continue
        c = reg[(s + i) >> REG]; c['pages'] += 1
        if fl & BUDDY: c['free'] += 1
        elif fl & (LRU | ANON | SWAPBACKED):
            c['movable'] += 1
            if fl & THP: c['thp'] += 1
            elif fl & (ANON | SWAPBACKED): c['anon'] += 1
            elif fl & PRIVATE: c['filepriv'] += 1
            else: c['file'] += 1
        elif fl & RESERVED: c['reserved'] += 1
        else: c['other'] += 1
out = []
for r, c in sorted(reg.items()):
    d = {'region': r}; d.update(c); d['free_blocks'] = c['free'] >> PB; out.append(d)
if '--json' in sys.argv: print(json.dumps(out)); sys.exit()
print('region   pages    free (blocks)  movable    other reserved      thp     anon filepriv     file')
for o in out:
    print('%6d %7d %7d (%3d) %8d %8d %8d %8d %8d %8d %8d' % (o['region'], o['pages'], o['free'], o['free_blocks'], o['movable'],
          o['other'], o['reserved'], o['thp'], o['anon'], o['filepriv'], o['file']))
