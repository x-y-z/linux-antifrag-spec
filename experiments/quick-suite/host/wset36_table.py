#!/usr/bin/env python3
"""Working-set tables for findings/37 (scripts named 36) (guest/suite_swap36.sh + guest/wset36.c): touch rate and per-touch latency of the resident
anonymous working set, per class (hot = random re-touch, cold = once per period, scattered) and per window:
  churn = wset-marks churn_start..churn_end (phase A), rest = churn_end..stop (phases 1–4), run = start..stop.
Usage: wset36_table.py RESULTS_DIR ARM/runN... [--main|--series]
  --main    (default) touches done / missed, rate, p50 / p99 / p99.9 / max µs, share of touches over 100 µs and over 10 ms, time
            spent in touches (histogram estimate), the process's major faults, its swapped-out size (peak, at churn end, at stop)
  --series  per 150 s of the run: cold and hot touches done / missed, cold p50 / p99 / max, hot p99 / max, major faults, VmSwap, VmRSS
Latencies come from the log histogram (8 sub-buckets per octave: a value is the lower edge of its bucket, at most 12.5 % low).
"""
import sys, os, re
args = [a for a in sys.argv[1:] if not a.startswith('--')]
root, runs = args[0], args[1:]
MODE = next((a[2:] for a in sys.argv[1:] if a.startswith('--')), 'main')
def lo(b):
    if b < 8: return b
    o = b // 8 + 2; return (1 << o) | ((b & 7) << (o - 3))
def mid(b): return (lo(b) + lo(b + 1)) / 2
def rtext(p):
    try: return open(p).read()
    except OSError: return ''
def load(run):
    marks = {m.group(1): int(m.group(2)) for m in re.finditer(r'^(\w+) (\d+) ', rtext(os.path.join(run, 'wset-marks.txt')), re.M)}
    hist = []   # (epoch, cls, done, missed, max_ns, {bucket: n})
    for l in rtext(os.path.join(run, 'wset.hist')).splitlines():
        p = l.split()
        hist.append((int(p[1]), p[2], int(p[3]), int(p[4]), int(p[5]), {int(x.split(':')[0]): int(x.split(':')[1]) for x in p[6:]}))
    log = []    # (epoch, majflt, rss_kb, swap_kb)
    head = ''
    for l in rtext(os.path.join(run, 'wset.log')).splitlines():
        if l.startswith('# wset36'): head = l
        if l.startswith('#') or not l.strip(): continue
        p = l.split(); log.append((int(p[1]), int(p[12]), int(p[14]), int(p[15])))
    return dict(marks=marks, hist=hist, log=log, head=head)
def agg(d, cls, a, b):
    """intervals whose end epoch lies in (a, b]"""
    done = missed = mx = 0; h = {}
    for e, c, dn, ms, m, hh in d['hist']:
        if c != cls or not (a < e <= b): continue
        done += dn; missed += ms; mx = max(mx, m)
        for k, n in hh.items(): h[k] = h.get(k, 0) + n
    return dict(done=done, missed=missed, max=mx, h=h, secs=b - a)
def pct(x, p):
    n = sum(x['h'].values())
    if not n: return None
    want, c = int(n * p), 0
    for b in sorted(x['h']):
        c += x['h'][b]
        if c > want: return lo(b) / 1000.0
    return None
def over(x, ns):
    n = sum(x['h'].values()); return 100.0 * sum(v for b, v in x['h'].items() if lo(b) >= ns) / n if n else None
def spent(x): return sum(mid(b) * v for b, v in x['h'].items()) / 1e9
def f(x, nd=0):
    return '—' if x is None else f'{x:,.{nd}f}'
D = [load(os.path.join(root, r)) for r in runs]
if MODE == 'series':
    for name, d in zip(runs, D):
        m = d['marks']
        if 'start' not in m: continue
        end = m.get('stop', max([e for e, *_ in d['hist']] or [m['start']]))
        print(f'\n`{name}` (churn {m.get("churn_start", 0) - m["start"]}–{m.get("churn_end", end) - m["start"]} s)\n')
        print('| t s | cold done (k) | cold missed (k) | cold p50 µs | cold p99 µs | cold max ms | hot done (k) | hot missed (k) | hot p99 µs | hot max ms | major faults (k) | VmSwap MiB | VmRSS MiB |'); print('|---|' + '---|' * 12)
        t = m['start']
        while t < end:
            u = min(t + 150, end); c, h = agg(d, 'cold', t, u), agg(d, 'hot', t, u)
            lg = [x for x in d['log'] if t < x[0] <= u]
            print(f"| {u - m['start']} | {f(c['done'] / 1e3, 1)} | {f(c['missed'] / 1e3, 1)} | {f(pct(c, .5), 1)} | {f(pct(c, .99), 1)} | {f(c['max'] / 1e6, 1)} | {f(h['done'] / 1e3, 1)} | {f(h['missed'] / 1e3, 1)} | {f(pct(h, .99), 1)} | {f(h['max'] / 1e6, 1)} | {f(sum(x[1] for x in lg) / 1e3, 1)} | {f(lg[-1][3] / 1024) if lg else '—'} | {f(lg[-1][2] / 1024) if lg else '—'} |")
            t = u
    sys.exit(0)
def win(d, w):
    m = d['marks']
    if 'start' not in m: return None
    end = m.get('stop', max([e for e, *_ in d['hist']] or [m['start']]))
    a, b = {'churn': (m.get('churn_start'), m.get('churn_end')), 'rest': (m.get('churn_end'), end), 'run': (m['start'], end)}[w]
    return (a, b) if a is not None and b is not None else None
def cell(fn):
    def c(d):
        out = []
        for w in ('churn', 'run'):
            ab = win(d, w); out.append('—' if ab is None else fn(d, *ab))
        return ' → '.join(out)
    return c
def per(cls, fn): return cell(lambda d, a, b: fn(agg(d, cls, a, b)))
def maj(d, a, b): return f(sum(x[1] for x in d['log'] if a < x[0] <= b))
def swp(d):
    m = d['marks']
    if not d['log'] or 'start' not in m: return '—'
    ce = m.get('churn_end'); at = [x[3] for x in d['log'] if ce and x[0] <= ce]
    return f"{f(max(x[3] for x in d['log']) / 1024)} ; {f(at[-1] / 1024) if at else '—'} ; {f(d['log'][-1][3] / 1024)}"
rows = [('working set (from wset.log)', lambda d: re.sub(r'^# wset36 | stride.*$', '', d['head']) or '—'),
        ('window seconds', cell(lambda d, a, b: f(b - a)))]
for cls in ('cold', 'hot'):
    rows += [
        (f'**{cls}** touches done (M)', per(cls, lambda x: f(x['done'] / 1e6, 3))),
        (f'{cls} touches missed (k; schedule more than 1 s behind)', per(cls, lambda x: f(x['missed'] / 1e3, 1))),
        (f'{cls} touch rate /s', per(cls, lambda x: f(x['done'] / x['secs']) if x['secs'] else '—')),
        (f'**{cls} latency p50 / p99 / p99.9 µs**', per(cls, lambda x: ' / '.join(f(pct(x, p), 1) for p in (.5, .99, .999)))),
        (f'{cls} latency max ms', per(cls, lambda x: f(x['max'] / 1e6, 1))),
        (f'{cls} touches over 100 µs / over 10 ms, %', per(cls, lambda x: f"{f(over(x, 100e3), 3)} / {f(over(x, 10e6), 4)}")),
        (f'{cls} time spent in touches, s', per(cls, lambda x: f(spent(x), 1))),
    ]
rows += [('major faults of the working-set process', cell(maj)),
         ('its swapped-out size MiB (VmSwap): peak ; at churn end ; at stop', swp)]
print('| quantity (churn → run unless said) | ' + ' | '.join(f'`{r}`' for r in runs) + ' |')
print('|---|' + '---|' * len(runs))
for name, fn in rows:
    print(f'| {name} | ' + ' | '.join(fn(d) for d in D) + ' |')
