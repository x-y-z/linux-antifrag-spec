#!/usr/bin/env python3
"""Capability table with the corrected 1 GiB metric (findings/13).

For every results/<arm>/run*/ and snapshot tag (default p5-before, p5-after-compact) one row:
  old probe        hugetlb 1 GiB pages got / asked (probe/<tag>.hugetlb.json) — the number findings 06..12 quote
  clean regions    1 GiB regions with no allocated non-movable page in the page_owner view, of all regions
                   (snap/<tag>.taint.json: po_nm_pages == 0; older runs: 8 - nonmovable_alloc.regions_1g of snap/<tag>.po.json)
  clean Normal     the same for the ZONE_NORMAL regions only (regions 4..8 of the 8 GiB guest), the candidates the probe
                   scans first; needs taint.json
  content-free     regions with no kpageflags "content" block at all (neither free nor LRU/anon pages: pcp-held and
                   LRU-batch-held pages count here) — the old content view, for comparison
  new probe        probe_1g.sh: got as is / after lru_add_drain_all / after a root-fs journal flush + drain, and how the
                   failed candidates stopped (probe/<tag>.p1g.{asis,drain,flush}.json; only runs after 2026-10-31)
Usage: probe1g_table.py RESULTS_DIR [ARM_REGEX] [--tags p5-before,p5-after-compact] [--md]
"""
import sys, os, re, json, glob

root = sys.argv[1] if len(sys.argv) > 1 else 'results'
pat = re.compile(sys.argv[2]) if len(sys.argv) > 2 and not sys.argv[2].startswith('--') else re.compile('.')
tags = ['p5-before', 'p5-after-compact']
md = '--md' in sys.argv
for i, a in enumerate(sys.argv):
    if a == '--tags': tags = sys.argv[i + 1].split(',')
NORMAL_FIRST = 4   # 8 GiB guest: ZONE_DMA = regions 1..3, ZONE_NORMAL = 4..8

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pbsize import po_fixed

def load(p):
    try: return json.load(open(p))
    except (OSError, ValueError): return None

def row(run, tag):
    r = {'run': run, 'tag': tag}
    h = load(os.path.join(run, 'probe', tag + '.hugetlb.json'))
    if h: r['old'] = '%s / %s' % (h.get('hugetlb_1g_got_of_4'), h.get('hugetlb_1g_asked', '?'))   # the oldest runs did not record 'asked' (3 on 8 GiB, 1 on 3 GiB)
    b = load(os.path.join(run, 'snap', tag + '.blocks1g.json'))
    nreg = b['blocks'] if b else 8
    t = load(os.path.join(run, 'snap', tag + '.taint.json'))
    po = po_fixed(load(os.path.join(run, 'snap', tag + '.po.json')), run, tag)
    if t:
        dirty = {o['region'] for o in t if o['po_nm_pages']}
        content = {o['region'] for o in t if o['content_blocks']}
        r['clean'] = '%d / %d' % (nreg - len(dirty), nreg)
        nnorm = max(0, nreg - (NORMAL_FIRST - 1))
        r['clean_normal'] = '%d / %d' % (nnorm - len([x for x in dirty if x >= NORMAL_FIRST]), nnorm) if nreg > NORMAL_FIRST - 1 else '-'
        r['content_free'] = '%d / %d' % (nreg - len(content), nreg)
        r['clean_list'] = ','.join(str(x) for x in range(1, nreg + 1) if x not in dirty)
    elif po and 'nonmovable_alloc' in po:
        # the taint rule excludes migrated records; the older aggregate field includes them (triage A7, 2026-11-03)
        nm = po.get('nonmovable_alloc_excl_migrated') or po['nonmovable_alloc']
        r['clean'] = '%d / %d' % (nreg - nm['regions_1g'], nreg) if nm.get('regions_1g') is not None else '-'
        r['clean_normal'] = '-'; r['content_free'] = '%d / %d' % (b['FREE'] + b['MOVABLE_ONLY'], nreg) if b else '-'
    for mode in ('asis', 'drain', 'flush'):
        p = load(os.path.join(run, 'probe', '%s.p1g.%s.json' % (tag, mode)))
        if not p: continue
        s = p['summary']
        stops = []
        for c in p['candidates']:
            if c['allocated'] or not c['tries']: continue
            last = c['tries'][-1]; sb = last.get('stopped_by') or {}
            why = sb.get('why') or last['stage']
            why = re.sub(r'refcount \d+', 'refcount>0', why).replace(', not on LRU, no movable_ops', ' not on LRU').replace('test_pages_isolated: not a free buddy after isolation + migration', 'test_pages_isolated')
            po = sb.get('page_owner') or {}
            if po.get('mask', '').startswith('0x148c48'): why += ' (ext4 bdev buffer page)'
            stops.append('%d:%s' % (c['region'], why))
        r['p1g_' + mode] = '%s / %s' % (p['got'], p['asked'])
        r['p1g_' + mode + '_stops'] = ' '.join(stops)
    return r

rows = []
for arm in sorted(os.listdir(root)):
    if not pat.search(arm): continue
    for run in sorted(glob.glob(os.path.join(root, arm, 'run*'))):
        if not os.path.isdir(os.path.join(run, 'snap')): continue
        for tag in tags:
            r = row(run, tag)
            if 'old' in r or 'clean' in r: rows.append(r)
cols = [('run', 'run'), ('tag', 'tag'), ('old', 'old probe got/asked'), ('clean', 'clean regions (page_owner)'), ('clean_normal', 'clean Normal'),
        ('clean_list', 'clean regions'), ('content_free', 'content-free'), ('p1g_asis', 'probe as is'), ('p1g_drain', 'after drain'), ('p1g_flush', 'after flush'),
        ('p1g_asis_stops', 'as-is stops'), ('p1g_drain_stops', 'drain stops'), ('p1g_flush_stops', 'flush stops')]
if md:
    print('| ' + ' | '.join(c[1] for c in cols) + ' |'); print('|' + '---|' * len(cols))
    for r in rows: print('| ' + ' | '.join(str(r.get(c[0], '')).replace(root + '/', '') for c in cols) + ' |')
else:
    w = [max(len(c[1]), max((len(str(r.get(c[0], '')).replace(root + '/', '')) for r in rows), default=0)) for c in cols]
    print('  '.join(c[1].ljust(w[i]) for i, c in enumerate(cols)))
    for r in rows: print('  '.join(str(r.get(c[0], '')).replace(root + '/', '').ljust(w[i]) for i, c in enumerate(cols)))
