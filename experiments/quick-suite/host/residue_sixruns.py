#!/usr/bin/env python3
"""Part 1 of findings/09: what the six aging runs' snapshots say about the churn residue (no full page_owner dumps exist
for them, only snap/<tag>.taint.json per region and the top-40 non-movable sites in snap/<tag>.po.json).
Usage: residue_sixruns.py RESULTS_DIR ARM...   -> markdown: per-region p0-boot -> pA-aged diff (page_owner and content
views), the sites whose page counts changed consistently across all runs, and the phase-A claims per task and region
from extfrag.raw.gz."""
import sys, os, glob, json, re, gzip, collections
root, arms = sys.argv[1], sys.argv[2:]
runs = [r for a in arms for r in sorted(glob.glob(os.path.join(root, a, 'run[0-9]*')))]
def taint(run, tag): return {o['region']: o for o in json.load(open(os.path.join(run, 'snap', tag + '.taint.json')))}
print('### Per region, `p0-boot` → `pA-aged` (page_owner non-movable pages / blocks; content view blocks)\n')
print('| run | region | po pages boot → aged (Δ) | po blocks boot → aged (Δ) | content blocks boot → aged (Δ) | aged block labels |')
print('|---|---|---|---|---|---|')
tot = collections.defaultdict(list)
for run in runs:
    b, e = taint(run, 'p0-boot'), taint(run, 'pA-aged'); name = '/'.join(run.split('/')[-2:])
    dp = db = dc = 0; nreg_b = nreg_e = 0
    for r in sorted(set(b) | set(e)):
        x = b.get(r, {'po_nm_pages': 0, 'po_nm_blocks': 0, 'content_blocks': 0}); y = e.get(r, {'po_nm_pages': 0, 'po_nm_blocks': 0, 'content_blocks': 0, 'po_nm_block_labels': {}})
        if y['po_nm_pages'] == x['po_nm_pages'] and y['po_nm_blocks'] == x['po_nm_blocks'] and y['content_blocks'] == x['content_blocks']: continue
        lab = ' '.join(f'{k[0]}{v}' for k, v in sorted(y.get('po_nm_block_labels', {}).items()))
        print(f"| `{name}` | {r} | {x['po_nm_pages']} → {y['po_nm_pages']} ({y['po_nm_pages']-x['po_nm_pages']:+d}) | {x['po_nm_blocks']} → {y['po_nm_blocks']} ({y['po_nm_blocks']-x['po_nm_blocks']:+d}) | {x['content_blocks']} → {y['content_blocks']} ({y['content_blocks']-x['content_blocks']:+d}) | {lab} |")
        if r >= 4: dp += y['po_nm_pages'] - x['po_nm_pages']; db += y['po_nm_blocks'] - x['po_nm_blocks']; dc += y['content_blocks'] - x['content_blocks']
    nb = sum(1 for o in b.values() if o['po_nm_pages']); ne = sum(1 for o in e.values() if o['po_nm_pages'])
    nb4 = sum(1 for r, o in b.items() if o['po_nm_pages'] and r >= 4); ne4 = sum(1 for r, o in e.items() if o['po_nm_pages'] and r >= 4)
    tot['pages'].append(dp); tot['blocks'].append(db); tot['content'].append(dc); tot['regions'].append((nb, ne, nb4, ne4))
    print(f"| `{name}` | **ZONE_NORMAL total** | Δ {dp:+d} pages | Δ {db:+d} blocks | Δ {dc:+d} content blocks | regions with po pages: {nb} → {ne} (ZONE_NORMAL {nb4} → {ne4}) |")
print()
print('### Sites whose page count changed in the same direction in every run (`top_nonmovable_sites`, top 40 only — a site that leaves the top 40 reads as 0)\n')
diffs = collections.defaultdict(list)
for run in runs:
    b = {s['site']: s['pages'] for s in json.load(open(os.path.join(run, 'snap', 'p0-boot.po.json')))['top_nonmovable_sites']}
    e = {s['site']: s['pages'] for s in json.load(open(os.path.join(run, 'snap', 'pA-aged.po.json')))['top_nonmovable_sites']}
    for k in set(b) | set(e): diffs[k].append((b.get(k, 0), e.get(k, 0)))
print('| site (page type \\| first frames) | boot pages (median) | aged pages (median) | Δ median | runs |')
print('|---|---|---|---|---|')
rows = []
for k, v in diffs.items():
    if len(v) < len(runs): continue
    d = sorted(y - x for x, y in v)
    if all(x > 0 for x in d) or all(x < 0 for x in d):
        rows.append((d[len(d)//2], k, sorted(x for x, _ in v)[len(v)//2], sorted(y for _, y in v)[len(v)//2], len(v)))
for d, k, mb, me, n in sorted(rows, key=lambda r: -abs(r[0])):
    if abs(d) >= 100: print(f'| `{k}` | {mb} | {me} | {d:+d} | {n} |')
print()
print('### Phase-A claims by non-movable requests (`extfrag.raw.gz`, change_ownership=1), by task and 1 GiB region\n')
print('| run | claims | by region | stress-ng (vm/fork/pthread workers) | bash (the tree loop) | dd / cat / compile tools / other |')
print('|---|---|---|---|---|---|')
for run in runs:
    log = open(os.path.join(run, 'suite.log')).read()
    a0 = int(re.search(r'up=(\d+)s\] phase A: aging', log).group(1)); a1 = int(re.search(r'up=(\d+)s\] phase A done', log).group(1))
    byreg = collections.Counter(); bycomm = collections.Counter()
    for line in gzip.open(os.path.join(run, 'extfrag.raw.gz'), 'rt', errors='replace'):
        m = re.search(r'^\s*(\S+?)-\d+\s+\[\d+\].*?\s([\d.]+): mm_page_alloc_extfrag: .*pfn=0x([0-9a-f]+) .*alloc_migratetype=(\d) fallback_migratetype=\d fragmenting=\d change_ownership=1', line)
        if not m: continue
        comm, t, pfn, amt = m.groups(); t = float(t)
        if not (a0 <= t <= a1) or amt not in '02': continue
        byreg[int(pfn, 16) >> 18] += 1
        bycomm['stress-ng' if comm.startswith('stress-ng') else 'bash' if comm == 'bash' else 'other'] += 1
    name = '/'.join(run.split('/')[-2:])
    print(f"| `{name}` | {sum(byreg.values())} | {' '.join(f'{r}:{n}' for r, n in sorted(byreg.items()))} | {bycomm['stress-ng']} | {bycomm['bash']} | {bycomm['other']} |")
