#!/usr/bin/env python3
"""Swap / reclaim tables for findings/35 (guest/suite_swap35.sh): does the production form v2's extra kswapd reclaim turn into
swapping and lost work once the guest has swap? One column per run, one row per quantity; churn = p0-boot -> pA-aged, run =
p0-boot -> p5-before (the whole /proc/vmstat is kept per snapshot in snap/<tag>.vmstat.txt; PSI and swap usage in snap/<tag>.swap.txt).
Usage: swap35_table.py RESULTS_DIR ARM/runN... [--swap|--series]
  --swap    (default) swap-out / swap-in, anon / file steal, workingset refaults and restores, major faults, PSI, kswapd / kcompactd
            CPU, allocation stalls, THP fallback share, churn work (compiles, cache passes, tree cycles, anon rounds, anon bogo-ops),
            THP probe p99
  --series  the phase-A sampler: swap used, cumulative pswpout / zswpout / pswpin / zswpin, file steal, file refaults, PSI memory
            `some` total, per sample
Containment (regions opened, clean regions, misses, breaches) comes from host/scale_table.py on the same runs.
"""
import sys, os, re, glob, json
args = [a for a in sys.argv[1:] if not a.startswith('--')]
root, runs = args[0], args[1:]
MODE = next((a[2:] for a in sys.argv[1:] if a.startswith('--')), 'swap')

def rtext(p):
    try: return open(p).read()
    except OSError: return ''
def vm(run, tag):
    return {m.group(1): int(m.group(2)) for m in re.finditer(r'^([a-z_0-9]+) (\d+)$', rtext(os.path.join(run, 'snap', tag + '.vmstat.txt')), re.M)}
def kcost(run, tag):
    return {m.group(1): int(m.group(2)) / 1e9 for m in re.finditer(r'(kswapd0|kcompactd0) schedstat (\d+)', rtext(os.path.join(run, 'snap', tag + '.cost.txt')))}
def psi(text):
    out = {}
    for res in ('memory', 'io', 'cpu'):
        sec = text.split('## psi %s\n' % res, 1)[1].split('\n## ', 1)[0] if '## psi %s\n' % res in text else ''
        for m in re.finditer(r'^(some|full) .*total=(\d+)', sec, re.M): out[f'{res}_{m.group(1)}'] = int(m.group(2)) / 1e6
    return out
def swapused(text):
    t, f = re.search(r'SwapTotal:\s+(\d+)', text), re.search(r'SwapFree:\s+(\d+)', text)
    return (int(t.group(1)) - int(f.group(1))) / 1024 if t and f else None
def zswapped(text):
    z = re.search(r'Zswapped:\s+(\d+)', text); return int(z.group(1)) / 1024 if z else None
def work(run):
    return {m.group(1): int(m.group(2)) for m in re.finditer(r'age (compiles|page-cache passes|tree cycles|anon rounds): (\d+)', rtext(os.path.join(run, 'suite.log')))}
def bogo(run):
    ops = [int(m.group(1)) for m in re.finditer(r'metrc: \[\d+\] vm\s+(\d+)\s', rtext(os.path.join(run, 'age', 'anon-metrics.txt')))]
    return (sum(ops), len(ops)) if ops else (None, 0)
def churn_s(run):
    u = {}
    for m in re.finditer(r'=== \[\S+ up=(\d+)s\] (phase A done|phase A)', rtext(os.path.join(run, 'suite.log'))): u.setdefault(m.group(2), int(m.group(1)))
    return u['phase A done'] - u['phase A'] if len(u) == 2 else None
def thp99(run, tag):
    try: return json.load(open(os.path.join(run, 'probe', tag + '.thp.json')))['fault_ns_p99'] // 1000
    except (OSError, ValueError, KeyError): return None
def f(x, nd=0, div=1):
    if x is None: return '—'
    x = x / div
    return f'{x:,.{nd}f}'
def samples(run):
    out = []
    for p in sorted(glob.glob(os.path.join(run, 'age', 'sample-*.txt'))):
        s = open(p).read(); sw = s.split('## swap\n', 1)[1] if '## swap\n' in s else ''
        v = {m.group(1): int(m.group(2)) for m in re.finditer(r'^([a-z_0-9]+) (\d+)$', sw, re.M)}
        out.append({'t': int(re.search(r' t=(\d+)', s).group(1)), 'vm': v, 'used': swapused(sw), 'zsw': zswapped(sw), 'psi': psi(sw)})
    return out

R = [os.path.join(root, r) for r in runs]
if MODE == 'series':
    for name, run in zip(runs, R):
        print(f'\n`{name}`\n'); print('| t s | swap used MiB | zswapped MiB | pswpout (k) | zswpout (k) | pswpin (k) | zswpin (k) | pgsteal_file (M) | refault_file (k) | refault_anon (k) | PSI memory some s | PSI io some s |'); print('|---|' + '---|' * 11)
        for x in samples(run):
            v = x['vm']
            print(f"| {x['t']} | {f(x['used'])} | {f(x['zsw'])} | {f(v.get('pswpout'),1,1e3)} | {f(v.get('zswpout'),1,1e3)} | {f(v.get('pswpin'),1,1e3)} | {f(v.get('zswpin'),1,1e3)} | {f(v.get('pgsteal_file'),2,1e6)} | {f(v.get('workingset_refault_file'),1,1e3)} | {f(v.get('workingset_refault_anon'),1,1e3)} | {f(x['psi'].get('memory_some'),1)} | {f(x['psi'].get('io_some'),1)} |")
    sys.exit(0)

D = []
for run in R:
    v0, vA, vE = vm(run, 'p0-boot'), vm(run, 'pA-aged'), vm(run, 'p5-before')
    k0, kA, kE = kcost(run, 'p0-boot'), kcost(run, 'pA-aged'), kcost(run, 'p5-before')
    sw = {t: rtext(os.path.join(run, 'snap', t + '.swap.txt')) for t in ('p0-boot', 'pA-aged', 'p5-before')}
    p0, pA, pE = psi(sw['p0-boot']), psi(sw['pA-aged']), psi(sw['p5-before'])
    sm = samples(run)
    D.append(dict(v0=v0, vA=vA, vE=vE or vA, k0=k0, kA=kA, kE=kE or kA, p0=p0, pA=pA, pE=pE or pA, sw=sw, sm=sm, run=run, done=bool(vA)))
def two(key, nd=0, div=1):
    def cell(d):
        a, b, e = d['v0'].get(key), d['vA'].get(key), d['vE'].get(key)
        if a is None or b is None: return '—'
        return f"{f(b - a, nd, div)} → {f(e - a, nd, div)}"
    return cell
def two_k(k):
    def cell(d):
        if k not in d['k0'] or k not in d['kA']: return '—'
        return f"{f(d['kA'][k] - d['k0'][k], 1)} → {f(d['kE'][k] - d['k0'][k], 1)}"
    return cell
def two_p(k):
    def cell(d):
        if k not in d['p0'] or k not in d['pA']: return '—'
        return f"{f(d['pA'][k] - d['p0'][k], 1)} → {f(d['pE'][k] - d['p0'][k], 1)}"
    return cell
def thp(d):
    def sh(a, b):
        fb, al = b.get('thp_fault_fallback', 0) - a.get('thp_fault_fallback', 0), b.get('thp_fault_alloc', 0) - a.get('thp_fault_alloc', 0)
        return f"{100.0 * fb / (fb + al):.3f} % ({fb / 1e3:,.1f} k / {al / 1e3:,.0f} k)" if fb + al else '—'
    return f"{sh(d['v0'], d['vA'])} → {sh(d['v0'], d['vE'])}"
def stalls(d):
    def one(a, b): return ' / '.join(f(b.get(k, 0) - a.get(k, 0)) for k in ('allocstall_normal', 'allocstall_movable', 'allocstall_dma'))
    return f"{one(d['v0'], d['vA'])} → {one(d['v0'], d['vE'])}"
def used(d):
    pk = max([x['used'] for x in d['sm'] if x['used'] is not None] or [None], key=lambda x: -1 if x is None else x)
    return f"{f(pk)} ; {f(swapused(d['sw']['pA-aged']))} ; {f(swapused(d['sw']['p5-before']))}"
def wk(d):
    w = work(d['run']); return ' / '.join(f(w.get(k)) for k in ('compiles', 'page-cache passes', 'tree cycles', 'anon rounds'))
def bg(d):
    b, n = bogo(d['run']); return f"{f(b, 1, 1e6)} M in {n} rounds" if b else '—'
rows = [
    ('churn seconds', lambda d: f(churn_s(d['run']))),
    ('**pswpout** (pages written to the swap file)', two('pswpout')),
    ('**pswpin**', two('pswpin')),
    ('swpout_zero (zero-filled pages, counted in pswpout, not written) / swpin_zero', lambda d: f"{two('swpout_zero')(d)} / {two('swpin_zero')(d)}"),
    ('zswpout / zswpin / zswpwb (zswap arms)', lambda d: ' / '.join(two(k)(d) for k in ('zswpout', 'zswpin', 'zswpwb')) if 'zswpout' in d['v0'] else '—'),
    ('thp_swpout / thp_swpout_fallback', lambda d: f"{two('thp_swpout')(d)} / {two('thp_swpout_fallback')(d)}"),
    ('swap used MiB: sampler peak ; after churn ; end', used),
    ('pgsteal_anon (M)', two('pgsteal_anon', 3, 1e6)),
    ('pgsteal_file (M)', two('pgsteal_file', 2, 1e6)),
    ('pgsteal_kswapd (M)', two('pgsteal_kswapd', 2, 1e6)),
    ('pgsteal_direct (M)', two('pgsteal_direct', 2, 1e6)),
    ('pgscan_anon (M)', two('pgscan_anon', 3, 1e6)),
    ('pgscan_file (M)', two('pgscan_file', 2, 1e6)),
    ('workingset_refault_anon (k)', two('workingset_refault_anon', 1, 1e3)),
    ('workingset_refault_file (k)', two('workingset_refault_file', 1, 1e3)),
    ('workingset_restore_anon (k)', two('workingset_restore_anon', 1, 1e3)),
    ('workingset_restore_file (k)', two('workingset_restore_file', 1, 1e3)),
    ('pgmajfault', two('pgmajfault')),
    ('PSI memory some / full, s', lambda d: f"{two_p('memory_some')(d)} / {two_p('memory_full')(d)}"),
    ('PSI io some / full, s', lambda d: f"{two_p('io_some')(d)} / {two_p('io_full')(d)}"),
    ('kswapd CPU s', two_k('kswapd0')),
    ('kcompactd CPU s', two_k('kcompactd0')),
    ('allocstall normal / movable / dma', stalls),
    ('THP fault fallback share (fallback / allocated)', thp),
    ('pgmigrate_success (M)', two('pgmigrate_success', 2, 1e6)),
    ('oom_kill', two('oom_kill')),
    ('churn work: compiles / cache passes / tree cycles / anon rounds', wk),
    ('anon stressor bogo-ops, churn', bg),
    ('THP probe p99 µs: boot ; end', lambda d: f"{f(thp99(d['run'], 'p0-boot'))} ; {f(thp99(d['run'], 'p5-before'))}"),
]
print('| quantity (churn → run unless said) | ' + ' | '.join(f'`{r}`' for r in runs) + ' |')
print('|---|' + '---|' * len(runs))
for name, fn in rows:
    print(f'| {name} | ' + ' | '.join(fn(d) if d['done'] else '(churn not finished)' for d in D) + ' |')
