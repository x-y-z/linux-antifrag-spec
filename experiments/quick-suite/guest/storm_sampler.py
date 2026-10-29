#!/usr/bin/env python3
"""Sample per-second: steer claims, Reclaimable-labelled blocks and free Reclaimable pages per order bucket in
ZONE_NORMAL (or the only zone), free Movable order>=9, free Unmovable, slab and nr_free_pages.
Usage: storm_sampler.py [zone] > out.txt   (stop with SIGTERM)"""
import time, re, sys
ZONE = sys.argv[1] if len(sys.argv) > 1 else 'Normal'
def pti():
    out = {}
    for line in open('/proc/pagetypeinfo'):
        m = re.match(r'Node\s+\d+, zone\s+(\w+), type\s+(\w+)\s+(.*)', line)
        if m: out[(m.group(1), m.group(2))] = [int(x) for x in m.group(3).split()]; continue
        m = re.match(r'Node\s+\d+, zone\s+(\w+)\s+((?:\d+\s*)+)$', line)
        if m: out[('blocks', m.group(1))] = [int(x) for x in m.group(2).split()]
    return out
def vm(k):
    for line in open('/proc/vmstat'):
        if line.startswith(k + ' '): return int(line.split()[1])
def claims():
    s = 0
    try:
        for line in open('/sys/kernel/debug/steer'):
            if line.startswith('claim_'): s += int(line.split()[1])
    except Exception: pass
    return s
def pages(cnt, lo, hi): return sum(c << o for o, c in enumerate(cnt) if lo <= o <= hi)
t0 = time.time()
print('t claims Rblk Rfree_o0-3 Rfree_o4-8 Rfree_o9-10 Mfree_o9+ Ufree slab_recl slab_unrecl nr_free', flush=True)
while True:
    p = pti()
    if (ZONE, 'Reclaimable') not in p: ZONE = [z for z, mt in p if mt == 'Reclaimable'][-1]
    R = p[(ZONE, 'Reclaimable')]; M = p[(ZONE, 'Movable')]; U = p[(ZONE, 'Unmovable')]
    print('%4.0f %5d %5d %7d %7d %7d %7d %7d %7d %6d %8d' % (time.time() - t0, claims(), p[('blocks', ZONE)][1],
          pages(R, 0, 3), pages(R, 4, 8), pages(R, 9, 10), pages(M, 9, 10), pages(U, 0, 10),
          vm('nr_slab_reclaimable'), vm('nr_slab_unreclaimable'), vm('nr_free_pages')), flush=True)
    time.sleep(1)
