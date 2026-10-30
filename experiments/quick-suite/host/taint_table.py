#!/usr/bin/env python3
"""Per-1 GiB-region taint tables from the snap/<tag>.taint.json files that guest/snap.sh writes (guest/region_taint.py --json).
Usage: taint_table.py RESULTS_DIR ARM... [--tags t1,t2,...]   (default tags: p0-boot pA-aged p1-slab p5-before p5-after-compact)
For every arm/run/tag: per region, blocks with non-movable content (kpageflags; includes pcp-held pages), page_owner non-movable
pages and distinct blocks, and the labels of those blocks; then the region counts; plus the steer counters of that snapshot."""
import json, sys, os, glob, re
args = [a for a in sys.argv[1:] if not a.startswith('--')]
tags = ['p0-boot', 'pA-aged', 'p1-slab', 'p5-before', 'p5-after-compact']
for a in sys.argv[1:]:
    if a.startswith('--tags='): tags = a.split('=', 1)[1].split(',')
root, arms = args[0], args[1:]
def steer(run, tag):
    p = os.path.join(run, 'snap', tag + '.txt')
    try: s = open(p).read().split('## steer\n', 1)[1]
    except Exception: return ''
    d = {}; regs = []
    for line in s.splitlines():
        w = line.split()
        if not w: continue
        if w[0] in ('claim_tainted', 'claim_fresh', 'steal_tainted', 'steal_fresh', 'steal_refused',
                    'claim_fresh_forced', 'claim_deferred', 'walk_miss', 'walk_steps', 'picks'): d[w[0]] = w[1]
        if w[0] == 'zone' and 'nm_blocks:' in w: regs += w[w.index('nm_blocks:') + 1:]
        if w[0] == 'zone' and 'index_check' in w: d['index_check'] = (d.get('index_check', '') + ' ' + w[1] + ':' + w[w.index('index_check') + 1]).strip()
    if not regs: return ''
    s = 'steer: nm blocks/region `%s` (%d tainted); claims tainted/fresh %s/%s; steals tainted/fresh/refused %s/%s/%s' % (
        ' '.join(regs), sum(1 for x in regs if int(x) > 0), d.get('claim_tainted', '?'), d.get('claim_fresh', '?'),
        d.get('steal_tainted', '?'), d.get('steal_fresh', '?'), d.get('steal_refused', '?'))
    if 'picks' in d:   # patch 4: exact region index
        s += '; fresh forced %s, deferred %s, picks %s, walk miss/steps %s/%s, index %s' % (d.get('claim_fresh_forced', '?'), d.get('claim_deferred', '?'),
            d['picks'], d.get('walk_miss', '?'), d.get('walk_steps', '?'), d.get('index_check', '?'))
    return s
for arm in arms:
    for run in sorted(glob.glob(os.path.join(root, arm, 'run[0-9]*'))):
        print(f'\n#### `{arm}/{os.path.basename(run)}`\n')
        rows = {}
        for tag in tags:
            p = os.path.join(run, 'snap', tag + '.taint.json')
            if os.path.exists(p):
                try: rows[tag] = {o['region']: o for o in json.load(open(p))}
                except Exception: pass
        if not rows: print('(no taint files)'); continue
        regions = sorted(set().union(*[set(r) for r in rows.values()]))
        print('| region | ' + ' | '.join(rows) + ' |')
        print('|---|' + '---|' * len(rows))
        print('| *(content blocks / po nm pages / po nm blocks {labels})* |' + ' |' * len(rows))
        for r in regions:
            cells = []
            for tag in rows:
                o = rows[tag].get(r)
                if not o: cells.append('—'); continue
                lab = ' '.join(f'{k[0]}{v}' for k, v in sorted(o['po_nm_block_labels'].items()))
                cells.append(f"{o['content_blocks']} / {o['po_nm_pages']} / {o['po_nm_blocks']}" + (f' {{{lab}}}' if lab else ''))
            print(f'| {r} | ' + ' | '.join(cells) + ' |')
        cells = []
        for tag in rows:
            tc = sum(1 for o in rows[tag].values() if o['content_blocks']); tp = sum(1 for o in rows[tag].values() if o['po_nm_pages'])
            cells.append(f'content {tc}, page_owner {tp}')
        print('| **regions tainted** | ' + ' | '.join(cells) + ' |')
        for tag in rows:
            s = steer(run, tag)
            if s: print(f'- {tag}: {s}')
