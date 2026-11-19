#!/usr/bin/env python3
"""findings/28 tables: the walk-length histogram of the steered pick (debug kernels steer4wh / steer10rdwh, kernels/walkhist-debug/)
and the per-request strict-refusal counters.
Usage: walk28_table.py RESULTS_DIR ARM[/runN]... [--tags TAG,TAG] [--series]
  default: one row per run and snapshot tag (p0-boot, pA-aged, p1-slab, p5-before by default): picks, walk_miss, walk_steps,
           mean steps per pick, the found / missed histograms (log2 buckets of steps: 0, 1, 2-3, ..., 2048-4095, >= 4096) and the
           per-target-count table (targets = buddies of the chosen region on the walked list by the index: 0, 1, 2-3, ..., >= 64 ->
           walks, misses, mean steps, mean nr_free of the area); the refusal counters mov_refused_strict (attempts) and
           mov_refused_{hi,lo}_{ok,fail} (requests) where the kernel has them
  --series: the same per phase-A sample (age/sample-NNN.txt), deltas between samples
Reads snap/<tag>.txt and age/sample-*.txt '## steer' sections; python3 -I."""
import sys, os, re, glob
args = [a for a in sys.argv[1:] if not a.startswith('--')]
root, arms = args[0], args[1:]
tags = ['p0-boot', 'pA-aged', 'p1-slab', 'p5-before']
if '--tags' in sys.argv: tags = sys.argv[sys.argv.index('--tags') + 1].split(',')
SERIES = '--series' in sys.argv
HB = ['0', '1', '2-3', '4-7', '8-15', '16-31', '32-63', '64-127', '128-255', '256-511', '512-1k', '1k-2k', '2k-4k', '>=4096']
TB = ['0', '1', '2-3', '4-7', '8-15', '16-31', '32-63', '>=64']

def section(text, name):
    try: return text.split('## %s\n' % name, 1)[1].split('\n## ', 1)[0]
    except IndexError: return ''
def steer(text):
    d = {}
    for line in section(text, 'steer').splitlines():
        w = line.split()
        if not w: continue
        if len(w) == 2 and re.match(r'^[a-z_0-9]+$', w[0]):
            try: d[w[0]] = int(w[1])
            except ValueError: pass
        elif w[0] in ('walk_hist_found:', 'walk_hist_missed:'):
            d[w[0][:-1]] = [int(x) for x in w[1:]]
        elif w[0] == 'walk_targets:':
            d['walk_targets'] = [[int(y) for y in x.split('/')] for x in w[1:]]
    return d
def fmt(n):
    if n is None: return '—'
    if abs(n) >= 1e6: return '%.2f M' % (n / 1e6)
    if abs(n) >= 1e4: return '%.1f k' % (n / 1e3)
    return str(n)
def hist_str(h):
    if not h: return '—'
    tot = sum(h)
    if not tot: return '0'
    return ' '.join('%s:%s' % (HB[i], fmt(v)) for i, v in enumerate(h) if v)
def tgt_str(t):
    if not t: return '—'
    out = []
    for i, (w, m, s, nf) in enumerate(t):
        if not w: continue
        out.append('%s: %s walks, %s miss, %.0f steps, nr_free %.0f' % (TB[i], fmt(w), fmt(m), s / w, nf / w))
    return '; '.join(out) or '0'
def sub(a, b):
    if a is None or b is None: return None
    if isinstance(a, list):
        if isinstance(a[0], list): return [[x - y for x, y in zip(p, q)] for p, q in zip(a, b)]
        return [x - y for x, y in zip(a, b)]
    return a - b
def diff(cur, prev):
    if prev is None: return cur
    return {k: sub(cur.get(k), prev.get(k)) if k in prev else cur.get(k) for k in cur}
def row(name, d):
    picks, miss, steps = d.get('picks'), d.get('walk_miss'), d.get('walk_steps')
    mean = '%.0f' % (steps / picks) if picks and steps is not None else '—'
    ref = [d.get(k) for k in ('mov_refused_strict', 'mov_refused_hi_ok', 'mov_refused_hi_fail', 'mov_refused_lo_ok', 'mov_refused_lo_fail')]
    refs = '%s ; %s / %s ; %s / %s' % tuple(fmt(x) for x in ref) if any(x is not None for x in ref) else '—'
    print('| `%s` | %s | %s | %s | %s | %s | %s | %s | %s |' % (name, fmt(picks), fmt(miss), fmt(steps), mean,
          hist_str(d.get('walk_hist_found')), hist_str(d.get('walk_hist_missed')), tgt_str(d.get('walk_targets')), refs))

print('| run / point | picks | walk_miss | walk_steps | steps per pick | walk length, found (log2 buckets) | walk length, cap hit | by targets on the walked list (index count): walks, misses, mean steps, mean nr_free | refusals: attempts ; hi requests ok / fail ; lo ok / fail |')
print('|---|---|---|---|---|---|---|---|---|')
for arm in arms:
    runs = [os.path.join(root, arm)] if '/' in arm else sorted(glob.glob(os.path.join(root, arm, 'run[0-9]*')))
    for run in runs:
        name = os.path.relpath(run, root)
        if SERIES:
            prev = None
            for f in sorted(glob.glob(os.path.join(run, 'age', 'sample-*.txt'))):
                d = steer(open(f, errors='replace').read())
                if not d: continue
                row('%s/%s Δ' % (name, os.path.basename(f)[7:10]), diff(d, prev)); prev = d
            continue
        prev = None
        for tag in tags:
            p = os.path.join(run, 'snap', tag + '.txt')
            if not os.path.exists(p): continue
            d = steer(open(p, errors='replace').read())
            row('%s %s (cumulative)' % (name, tag), d)
            if prev is not None: row('%s %s Δ since previous' % (name, tag), diff(d, prev))
            prev = d
