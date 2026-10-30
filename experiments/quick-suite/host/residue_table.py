#!/usr/bin/env python3
"""Step table for a churn-residue guest (findings/09): per snapshot of results/residue/NAME/snap, the page_owner non-movable
pages and blocks, the blocks that are new since the boot snapshot (from the dumps), the ZONE_NORMAL regions they taint, the
kpageflags content view, and a few meminfo lines.  Usage: residue_table.py RESULTS/residue/NAME [--zone-normal-from=4]"""
import sys, os, re, json, glob, gzip, collections
d = sys.argv[1]; ZN = int(next((a.split('=')[1] for a in sys.argv if a.startswith('--zone-normal-from=')), 4))
PFN = re.compile(r'PFN 0x([0-9a-f]+) type (\w+) Block (\d+) type (\w+)')
def blocks(path):
    out = set(); rec = []
    def flush(rec):
        if len(rec) < 2: return
        m2 = PFN.match(rec[1])
        if m2 and m2.group(2) in ('Unmovable', 'Reclaimable', 'HighAtomic') and not any(l.startswith('Page has been migrated') for l in rec[2:]):
            out.add(int(m2.group(3)))
    for line in gzip.open(path, 'rt', errors='replace'):
        if line.strip() == '': flush(rec); rec = []
        else: rec.append(line.rstrip('\n'))
    flush(rec); return out
tags = sorted({os.path.basename(p)[:-len('.taint.json')] for p in glob.glob(os.path.join(d, 'snap', '*.taint.json'))},
              key=lambda t: int(re.match(r's(\d+)', t).group(1)) if re.match(r's(\d+)', t) else 99)
boot = blocks(os.path.join(d, 'snap', tags[0] + '.po.dump.gz'))
print('| snapshot | po non-movable pages | po blocks | blocks new since boot (ZONE_NORMAL regions they taint) | regions with po pages | content blocks ZONE_NORMAL / regions | Slab / SUnreclaim / KernelStack kB |')
print('|---|---|---|---|---|---|---|')
for t in tags:
    tj = {o['region']: o for o in json.load(open(os.path.join(d, 'snap', t + '.taint.json')))}
    b = blocks(os.path.join(d, 'snap', t + '.po.dump.gz')); new = b - boot
    newreg = collections.Counter(blk >> 9 for blk in new if (blk >> 9) >= ZN)
    mem = open(os.path.join(d, 'snap', t + '.mem.txt')).read()
    g = lambda k: re.search(r'^' + k + r':\s+(\d+)', mem, re.M).group(1)
    print(f"| `{t}` | {sum(o['po_nm_pages'] for o in tj.values())} | {len(b)} | {len(new)} ({' '.join(f'{r}:{n}' for r, n in sorted(newreg.items()))}) | {sum(1 for o in tj.values() if o['po_nm_pages'])} of {len(tj)} | {sum(o['content_blocks'] for r, o in tj.items() if r >= ZN)} / {sum(1 for r, o in tj.items() if r >= ZN and o['content_blocks'])} | {g('Slab')} / {g('SUnreclaim')} / {g('KernelStack')} |")
