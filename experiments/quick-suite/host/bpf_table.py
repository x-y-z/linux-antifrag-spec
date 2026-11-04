#!/usr/bin/env python3
"""Tables for the eBPF hook runs (findings/21): guest/suite_bpf.sh output (and suite_wm.sh controls).
Usage: bpf_table.py RESULTS_DIR ARM... [--hook] [--series]
  default  : one row per run — policy, fresh claims (forced), breaches, strict refusals, index check, label / page_owner regions
             after the churn and at the end, churn work, kswapd / kcompactd CPU over the churn
  --hook   : one row per run and callback kind — hook calls, program calls, refusals, bad returns, calls on which the program's
             answer differed from the built-in's, mean / p50 / p99 / max call latency from the kernel's log2-ns histogram
             (hook_<kind>_ns_hist: bucket b holds durations in [2^(b-1), 2^b) ns; the midpoint is reported), over the whole run
  --series : the phase-A sampler series — hook calls per kind and differs per sample
"""
import sys, os, glob, re
args = [a for a in sys.argv[1:] if not a.startswith('--')]
root, arms = args[0], args[1:]
MODE = 'hook' if '--hook' in sys.argv else 'series' if '--series' in sys.argv else 'main'
KINDS = ('tainted', 'clean', 'movable', 'compact')

def section(text, name):
    try: return text.split('## %s\n' % name, 1)[1].split('\n## ', 1)[0]
    except IndexError: return ''

def steer_section(text):
    d = {'nm': {}, 'hook': {}, 'hist': {}, 'index': []}
    for line in text.splitlines():
        w = line.split()
        if not w: continue
        if len(w) == 2 and re.match(r'^[a-z_]+$', w[0]):
            try: d[w[0]] = int(w[1])
            except ValueError: pass
        elif w[0] == 'policy': d['policy'] = w[1]; d['hook_timing'] = int(w[3]) if len(w) > 3 else None
        elif w[0].startswith('hook_') and w[0].endswith('_ns_hist'): d['hist'][w[0][5:-8]] = [int(x) for x in w[1:]]
        elif w[0].startswith('hook_'): d['hook'][w[0][5:]] = {w[i]: int(w[i + 1]) for i in range(1, len(w) - 1, 2)}
        elif w[0] == 'zone' and 'nm_blocks:' in w: d['nm'][w[1]] = [int(x) for x in w[w.index('nm_blocks:') + 1:]]
        elif w[0] == 'zone' and 'index_check' in w: d['index'].append(w[1] + ':' + w[w.index('index_check') + 1])
    return d

def snap_text(run, tag):
    p = os.path.join(run, 'snap', tag + '.txt')
    return open(p).read() if os.path.exists(p) else None

def snap_steer(run, tag):
    s = snap_text(run, tag)
    return steer_section(section(s, 'steer')) if s and '## steer' in s else None

def kcost(run, tag):
    p = os.path.join(run, 'snap', tag + '.cost.txt')
    if not os.path.exists(p): return {}
    return {m.group(1): int(m.group(2)) / 1e9 for m in re.finditer(r'(kswapd0|kcompactd0) schedstat (\d+)', open(p).read())}

def churn_work(run):
    w = {}
    try:
        for line in open(os.path.join(run, 'suite.log')):
            m = re.match(r'age (compiles|page-cache passes|tree cycles|anon rounds): (\d+)', line)
            if m: w[m.group(1)] = int(m.group(2))
    except Exception: pass
    return w

def po_regions(run, tag, total=8):
    import json
    try: t = json.load(open(os.path.join(run, 'snap', tag + '.taint.json')))
    except Exception: return None
    n = sum(1 for o in t if o['po_nm_pages'])
    return n

def label_tainted(d):
    if not d or not d['nm']: return None
    allr = [x for z in d['nm'].values() for x in z]
    return sum(1 for x in allr if x)

def env(run):
    try: return open(os.path.join(run, 'env.txt')).read()
    except Exception: return ''

def policy(run, sE):
    if not (sE or {}).get('policy'): return 'fixed C (steer-wm)'   # kernel without the hook: the policy is compiled in
    m = re.search(r'^bpf_policy=(\S*)', env(run), re.M)
    if m and m.group(1): return {'steer_policy.bpf.o': 'fixed (program)', 'steer_alt.bpf.o': 'alt (program)'}.get(m.group(1), m.group(1))
    return 'built-in (no program)'

def pct(hist, q):
    """value at quantile q from log2 buckets (bucket b = [2^(b-1), 2^b)), midpoint, in ns."""
    n = sum(hist)
    if not n: return None
    acc = 0
    for b, c in enumerate(hist):
        acc += c
        if acc >= q * n: return (2 ** max(b - 1, 0) + 2 ** b) / 2 if b else 0.5
    return None

def hmax(hist):
    for b in range(len(hist) - 1, -1, -1):
        if hist[b]: return 2 ** b
    return None

def fmt(x, nd=0):
    if x is None: return '—'
    return f'{x:.{nd}f}' if isinstance(x, float) else str(x)

def main_row(arm, run):
    s0, sA, sE = snap_steer(run, 'p0-boot'), snap_steer(run, 'pA-aged'), snap_steer(run, 'p5-after-compact') or snap_steer(run, 'p5-before')
    if not sE: return
    w = churn_work(run); kA, k0 = kcost(run, 'pA-aged'), kcost(run, 'p0-boot')
    kc = ' / '.join(fmt((kA.get(k, 0) - k0.get(k, 0)), 0) if kA and k0 else '—' for k in ('kswapd0', 'kcompactd0'))
    idx = ','.join(sorted(set(x.split(':')[1] for x in sE['index']))) or '—'
    print(f"| `{arm}/{os.path.basename(run)}` | {policy(run, sE)} | {fmt((sA or {}).get('claim_fresh_forced'))} → {fmt(sE.get('claim_fresh_forced'))} ({fmt(sE.get('claim_fresh'))}) | "
          f"{fmt(sE.get('mov_breach'))} | {fmt(sE.get('nm_refused_strict'))} ; {fmt(sE.get('mov_refused_strict'), 0) if sE.get('mov_refused_strict') is None else fmt(sE['mov_refused_strict'] / 1e6, 1)} M | {idx} | "
          f"{fmt(label_tainted(sA))} / {fmt(po_regions(run, 'pA-aged'))} → {fmt(label_tainted(sE))} / {fmt(po_regions(run, 'p5-after-compact') or po_regions(run, 'p5-before'))} | "
          + ' / '.join(fmt(w.get(k)) for k in ('compiles', 'page-cache passes', 'tree cycles', 'anon rounds')) + f" | {kc} |")

def hook_rows(arm, run):
    sE = snap_steer(run, 'p5-after-compact') or snap_steer(run, 'p5-before')
    if not sE or not sE['hook']: return
    for k in KINDS:
        h = sE['hook'].get(k, {}); hist = sE['hist'].get(k, [])
        calls = h.get('calls', 0); mean = sE.get('_', None)
        ns_sum = h.get('ns_sum'); timed = sum(hist)
        print(f"| `{arm}/{os.path.basename(run)}` | {policy(run, sE)} | {k} | {calls} | {fmt(h.get('prog'))} | {fmt(h.get('refused'))} | {fmt(h.get('bad_return'))} | {fmt(h.get('differs'))} | "
              f"{fmt(ns_sum / timed, 0) if ns_sum and timed else '—'} | {fmt(pct(hist, 0.5), 0)} | {fmt(pct(hist, 0.99), 0)} | {fmt(hmax(hist))} |")

def series(arm, run):
    print(f'\n#### `{arm}/{os.path.basename(run)}`\n\n| sample | up (s) | ' + ' | '.join(f'{k}: calls / prog / refused / differs' for k in KINDS) + ' |\n|---|---|' + '---|' * len(KINDS))
    for p in sorted(glob.glob(os.path.join(run, 'age', 'sample-*.txt'))):
        s = open(p).read(); m = re.search(r'up=([\d.]+)', s)
        st = steer_section(section(s, 'steer'))
        print(f"| {os.path.basename(p)[7:10]} | {fmt(float(m.group(1)), 0) if m else '—'} | " + ' | '.join(
            ' / '.join(fmt(st['hook'].get(k, {}).get(x)) for x in ('calls', 'prog', 'refused', 'differs')) for k in KINDS) + ' |')

if MODE == 'main':
    print('| run | policy | fresh claims forced: churn → end (claim_fresh) | breaches | nm strict refusals ; movable strict refusals | index_check | regions label / page_owner: after churn → end, of 8 | churn work: compiles / cache passes / tree cycles / anon rounds | kswapd / kcompactd CPU s, churn |')
    print('|---|---|---|---|---|---|---|---|---|')
elif MODE == 'hook':
    print('| run | policy | callback | calls | program calls | refused | bad returns | differs from built-in | mean ns | p50 ns | p99 ns | max ns |')
    print('|---|---|---|---|---|---|---|---|---|---|---|---|')
for arm in arms:
    for run in sorted(glob.glob(os.path.join(root, arm, 'run[0-9]*'))):
        if not os.path.exists(os.path.join(run, 'DONE')) and MODE != 'series': continue
        {'main': main_row, 'hook': hook_rows, 'series': series}[MODE](arm, run)
