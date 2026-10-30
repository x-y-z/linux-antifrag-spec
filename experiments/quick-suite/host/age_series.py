#!/usr/bin/env python3
"""Time series of the phase-A (aging churn) sampler of an `age` arm: per sample, regions with page_owner non-movable pages /
with content taint, non-movable page_owner pages outside the boot-tainted regions, Normal-zone free buddies of order 9 and 10,
steer claims into tainted / fresh regions (steer kernel).  Usage: age_series.py RESULTS_DIR ARM..."""
import sys, os, glob, re
root, arms = sys.argv[1], sys.argv[2:]
for arm in arms:
    for run in sorted(glob.glob(os.path.join(root, arm, 'run[0-9]*'))):
        files = sorted(glob.glob(os.path.join(run, 'age', 'sample-*.txt')))
        if not files: continue
        print(f'\n#### `{arm}/{os.path.basename(run)}` — {len(files)} samples\n')
        print('| t (min) | regions: page_owner / content | po nm pages per region | Normal free o9 / o10 | steer claims tainted / fresh (forced) | steals tainted / fresh | free Movable o9+o10 per Normal region (index, patch 4) |')
        print('|---|---|---|---|---|---|---|')
        for f in files:
            s = open(f).read()
            t = int(re.search(r' t=(\d+)', s).group(1))
            per = {int(m.group(1)): int(m.group(2)) for m in re.finditer(r'^\s*(\d+)\s+\d+\s+\d+ \|\s+(\d+)\s+\d+', s, re.M)}
            cnt = re.search(r'regions with content taint: (\d+) ; with page_owner non-movable pages: (\d+)', s)
            bi = re.search(r'zone\s+Normal\s+((?:\d+\s*)+)', s)
            o = bi.group(1).split() if bi else []
            ct = re.search(r'claim_tainted (\d+)', s); cf = re.search(r'claim_fresh (\d+)', s); ff = re.search(r'claim_fresh_forced (\d+)', s)
            st = re.search(r'steal_tainted (\d+)', s); sf = re.search(r'steal_fresh (\d+)', s)
            fr = re.search(r'^zone Normal node \d+ first_region (\d+)', s, re.M); fr = int(fr.group(1)) if fr else 0   # debugfs regions are zone-relative
            idx = {fr + int(m.group(1)): sum(int(x) for x in m.group(2).split()[9:11]) for m in re.finditer(r'^zone Normal region (\d+) Movable free_buddies:((?: \d+)+)', s, re.M)}
            print('| %d | %s / %s | %s | %s / %s | %s / %s | %s / %s | %s |' % (
                t // 60, cnt.group(2) if cnt else '?', cnt.group(1) if cnt else '?',
                ' '.join(f'{r}:{n}' for r, n in sorted(per.items()) if n),
                o[9] if len(o) > 10 else '?', o[10] if len(o) > 10 else '?',
                ct.group(1) if ct else '—', (cf.group(1) + (f' ({ff.group(1)})' if ff else '')) if cf else '—', st.group(1) if st else '—', sf.group(1) if sf else '—',
                ' '.join(f'{r}:{n}' for r, n in sorted(idx.items())) if idx else '—'))
