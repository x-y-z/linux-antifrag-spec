#!/usr/bin/env python3
"""Phase 4 (fio + anon stressor in a 3 GiB memcg) of swap-suite runs: p3-net -> p4-cache deltas of the swap counters and the split of
reclaim between anon and file, next to the cgroup's own events and fio's read IOPS. For the memcg swap-in reading of findings/35 §4.4
(findings/37). Usage: wset36_phase4.py RESULTS_DIR ARM/runN..."""
import sys, re, json, os
root, runs = sys.argv[1], sys.argv[2:]
print('| run | pswpin (k) | zswpin (k) | pswpout (k) | pgsteal_anon (k) | pgsteal_file (k) | anon share of steal | refault_anon (k) | memcg max events | memcg pgscan (k) | fio read IOPS |'); print('|---|' + '---|' * 10)
for r in runs:
    p = os.path.join(root, r)
    def vm(t):
        try: return {m.group(1): int(m.group(2)) for m in re.finditer(r'^([a-z_0-9]+) (\d+)$', open(f'{p}/snap/{t}.vmstat.txt').read(), re.M)}
        except OSError: return None
    a, b = vm('p3-net'), vm('p4-cache')
    if not a or not b: continue
    d = lambda k: b.get(k, 0) - a.get(k, 0)
    try: fc = open(f'{p}/fragcg.txt').read()
    except OSError: fc = ''
    def g(k):
        m = re.search(rf'^{k} (\d+)', fc, re.M); return int(m.group(1)) if m else 0
    try: fio = f"{json.load(open(f'{p}/fio.json'))['jobs'][0]['read']['iops']:,.0f}"
    except Exception: fio = '—'
    sa, sf = d('pgsteal_anon'), d('pgsteal_file')
    print(f"| `{r}` | {d('pswpin') / 1e3:,.0f} | {d('zswpin') / 1e3:,.0f} | {d('pswpout') / 1e3:,.0f} | {sa / 1e3:,.0f} | {sf / 1e3:,.0f} | {100 * sa / (sa + sf) if sa + sf else 0:.0f} % | {d('workingset_refault_anon') / 1e3:,.0f} | {g('max'):,} | {g('pgscan') / 1e3:,.0f} | {fio} |")
