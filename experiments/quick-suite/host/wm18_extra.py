#!/usr/bin/env python3
"""Summary tables for findings/18 (watermark sweep, third runs, kswapd page-cache pilot, churn-time THP latency).
Usage: wm18_extra.py RESULTS_DIR ARM... [--sweep | --lat | --host]
  --sweep (default): one row per run — the watermark point (wm_blocks, trigger, defer), containment (fresh claims churn → end,
           regions by page_owner at the end, regions with no non-movable content, breaches), THP fallback share of attempts over
           the churn, direct / kswapd reclaim over the churn, kswapd / kcompactd CPU seconds over the churn (schedstat), watermark
           passes, no-progress share, blocks gained tainted / clean, churn work (compiles)
  --lat  : the `lat` sampler (age/thp_lat.txt): samples, THP success of the probe (min / median), fault latency p50 / p99 over all
           samples (median of per-sample values, and the worst sample), the end-of-run probe for comparison
  --host : the host record of each run (load at start / end, other guests, guest RAM AnonHugePages share)
Reads the same files as wm_table.py (snap/<tag>.txt steer section, snap/<tag>.cost.txt, suite.log, env.txt)."""
import sys, os, re, glob, json, statistics
args = [a for a in sys.argv[1:] if not a.startswith('--')]
root, arms = args[0], args[1:]
MODE = 'lat' if '--lat' in sys.argv else 'host' if '--host' in sys.argv else 'sweep'

def section(text, name):
    try: return text.split('## %s\n' % name, 1)[1].split('\n## ', 1)[0]
    except IndexError: return ''
def snap_text(run, tag):
    p = os.path.join(run, 'snap', tag + '.txt'); return open(p).read() if os.path.exists(p) else None
def steer(run, tag):
    s = snap_text(run, tag)
    if not s or '## steer' not in s: return None
    d = {'nm': []}
    for line in section(s, 'steer').splitlines():
        w = line.split()
        if not w: continue
        if len(w) == 2 and re.match(r'^[a-z_]+$', w[0]):
            try: d[w[0]] = int(w[1])
            except ValueError: pass
        elif w[0] == 'zone' and 'nm_blocks:' in w: d['nm'] += [int(x) for x in w[w.index('nm_blocks:') + 1:]]
        elif w[0] == 'steer_nonmovable':
            for k in ('reserve', 'wm_blocks', 'reserve_strict', 'wm_trigger', 'wm_defer_ms'):
                m = re.search(r'\b%s (\d+)' % k, line); d[k] = int(m.group(1)) if m else None
            m = re.search(r' strict (\d+)', line); d['strict'] = int(m.group(1)) if m else d.get('reserve_strict')
    return d
def vm(run, tag, key):
    s = snap_text(run, tag)
    if not s: return None
    m = re.search(r'^%s (\d+)$' % re.escape(key), section(s, 'vmstat'), re.M); return int(m.group(1)) if m else None
def delta(run, a, b, key):
    x, y = vm(run, a, key), vm(run, b, key); return None if x is None or y is None else y - x
def kcost(run, tag):
    p = os.path.join(run, 'snap', tag + '.cost.txt')
    if not os.path.exists(p): return None
    out = {}
    for line in open(p):
        m = re.match(r'(kswapd0|kcompactd0) schedstat (\d+)', line)
        if m: out[m.group(1)] = int(m.group(2)) / 1e9
    return out or None
def po_clean(run, tag):
    p = os.path.join(run, 'snap', tag + '.taint.json')
    if not os.path.exists(p): return None
    t = json.load(open(p)); n = sum(1 for o in t if o["po_nm_pages"]); return n, 8 - n   # 8 regions on the 8 GiB guest (as wm_table.py)
def env(run):
    try: return open(os.path.join(run, 'env.txt')).read()
    except Exception: return ''
def work(run):
    w = {}
    try:
        for line in open(os.path.join(run, 'suite.log')):
            m = re.match(r'age (compiles|page-cache passes|tree cycles|anon rounds): (\d+)', line)
            if m: w[m.group(1)] = int(m.group(2))
    except Exception: pass
    return w
def f(x, nd=0, div=1):
    if x is None: return '—'
    x = x / div if div != 1 else x
    return f'{x:.{nd}f}' if isinstance(x, float) or nd else str(x)
def point(run, s):
    e = env(run)
    if not s or not s.get('reserve'): return 'control (patches 1–4)'
    p = f"r {s['reserve']}, wm {s.get('wm_blocks') or 0} " + ('strict' if s.get('strict') else 'soft')
    if s.get('wm_trigger') is not None: p += f", trigger {s['wm_trigger']}, defer {s['wm_defer_ms']} ms"
    m = re.search(r'pc_eighths=(\d+)', e)
    if m and int(m.group(1)): p += f', page cache {m.group(1)}/8'
    if 'lat=1' in e: p += ', lat'
    return p

def header_sweep():
    print('| run | point | fresh claims churn → end (forced) | regions tainted, page_owner, end / clean of 8 | breaches ; strict refusals (M) | THP faults churn: fallback / attempts (share) | pgsteal direct / kswapd churn (M) | allocstall run | kswapd / kcompactd CPU s churn | wm passes churn ; no-progress share ; blocks tainted / clean | compiles churn |')
    print('|---|' + '---|' * 10)
def row_sweep(arm, run):
    name = f'`{arm}/{os.path.basename(run)}`'
    sA, sE = steer(run, 'pA-aged'), steer(run, 'p5-before')
    s0 = steer(run, 'p0-boot') or {}
    if not sA:
        print(f'| {name} | {point(run, s0)} | (churn not finished) |' + ' |' * 8); return
    end = 'p5-before' if sE else 'pA-aged'; sE = sE or sA
    fresh = f"{sA.get('claim_fresh','—')} → {sE.get('claim_fresh','—')} ({sE.get('claim_fresh_forced','—')})"
    po = po_clean(run, end)
    regs = f"{po[0]} / {po[1]}" if po else '—'
    br = f"{sE.get('mov_breach','—')} ; {f(sE.get('mov_refused_strict'),1,1e6) if 'mov_refused_strict' in sE else '—'}"
    fb, al = delta(run,'p0-boot','pA-aged','thp_fault_fallback'), delta(run,'p0-boot','pA-aged','thp_fault_alloc')
    thp = f"{f(fb,1,1000)} k / {f((fb or 0)+(al or 0),0,1000)} k ({100*fb/(fb+al):.2f} %)" if fb is not None and al else '—'
    steal = f"{f(delta(run,'p0-boot','pA-aged','pgsteal_direct'),1,1e6)} / {f(delta(run,'p0-boot','pA-aged','pgsteal_kswapd'),1,1e6)}"
    alloc = sum(vm(run, end, k) or 0 for k in ('allocstall_normal','allocstall_dma','allocstall_movable','allocstall_device'))
    c0, cA = kcost(run,'p0-boot'), kcost(run,'pA-aged')
    cpu = f"{cA['kswapd0']-c0['kswapd0']:.1f} / {cA['kcompactd0']-c0['kcompactd0']:.1f}" if c0 and cA else '—'
    if 'wm_runs' in sA and sA['wm_runs']:
        wm = f"{sA['wm_runs']} ; {100*sA.get('wm_noprogress',0)/sA['wm_runs']:.0f} % ; {sA.get('wm_blocks_tainted','—')} / {sA.get('wm_blocks_clean','—')}"
    else: wm = '—'
    print(f"| {name} | {point(run, s0)} | {fresh} | {regs} | {br} | {thp} | {steal} | {alloc} | {cpu} | {wm} | {f(work(run).get('compiles'))} |")

def row_lat(arm, run):
    name = f'`{arm}/{os.path.basename(run)}`'
    p = os.path.join(run, 'age', 'thp_lat.txt')
    if not os.path.exists(p): print(f'| {name} | (no lat sampler) |' + ' |' * 6); return
    rows = []
    for line in open(p):
        m = re.match(r'n=(\d+) t=(\d+) up=\S+ thp_alloc_d=(\d+) thp_fallback_d=(\d+) (\{.*\})', line.strip())
        if m: rows.append((int(m.group(2)), int(m.group(3)), int(m.group(4)), json.loads(m.group(5))))
    if not rows: print(f'| {name} | (empty) |' + ' |' * 6); return
    succ = [r[3]['thp_success'] for r in rows if r[3].get('thp_success') is not None]
    p50 = [r[3]['fault_ns_p50']/1000 for r in rows]; p99 = [r[3]['fault_ns_p99']/1000 for r in rows]; p90 = [r[3]['fault_ns_p90']/1000 for r in rows]
    tot = [r[3]['total_ms'] for r in rows]
    fbs = sum(r[2] for r in rows); als = sum(r[1] for r in rows)
    worst = max(rows, key=lambda r: r[3]['fault_ns_p99'])
    endp = os.path.join(run, 'probe', 'p5-before.thp.json')
    e = json.load(open(endp)) if os.path.exists(endp) else None
    print(f"| {name} | {point(run, steer(run,'p0-boot'))} | {len(rows)} | {min(succ):.3f} / {statistics.median(succ):.3f} ; {fbs} / {fbs+als} | "
          f"{statistics.median(p50):.0f} / {statistics.median(p90):.0f} / {statistics.median(p99):.0f} | {max(p50):.0f} / {max(p90):.0f} / {max(p99):.0f} (t = {worst[0]//60} min) | "
          f"{statistics.median(tot):.0f} / {max(tot)} | {e['fault_ns_p50']//1000} / {e['fault_ns_p99']//1000} ; {e['thp_success']:.3f} |" if e else
          f"| {name} | {point(run, steer(run,'p0-boot'))} | {len(rows)} | {min(succ):.3f} / {statistics.median(succ):.3f} ; {fbs} / {fbs+als} | "
          f"{statistics.median(p50):.0f} / {statistics.median(p90):.0f} / {statistics.median(p99):.0f} | {max(p50):.0f} / {max(p90):.0f} / {max(p99):.0f} (t = {worst[0]//60} min) | {statistics.median(tot):.0f} / {max(tot)} | — |")
def header_lat():
    print('| run | point | samples | probe THP success min / median ; fallbacks / faults (vmstat) | fault µs p50 / p90 / p99, median over samples | worst sample p50 / p90 / p99 µs | 128 faults total ms median / max | end-of-run probe p50 / p99 µs ; success |')
    print('|---|' + '---|' * 7)
def lat_series(arm, run):
    p = os.path.join(run, 'age', 'thp_lat.txt')
    if not os.path.exists(p): return
    print(f'\n#### `{arm}/{os.path.basename(run)}`\n\n| t (min) | THP success | p50 µs | p90 µs | p99 µs | total ms | fallbacks / faults |\n|---|---|---|---|---|---|---|')
    for line in open(p):
        m = re.match(r'n=(\d+) t=(\d+) up=\S+ thp_alloc_d=(\d+) thp_fallback_d=(\d+) (\{.*\})', line.strip())
        if not m: continue
        j = json.loads(m.group(5)); t = int(m.group(2))
        print(f"| {t//60} | {j['thp_success']:.3f} | {j['fault_ns_p50']//1000} | {j['fault_ns_p90']//1000} | {j['fault_ns_p99']//1000} | {j['total_ms']} | {m.group(4)} / {int(m.group(3))+int(m.group(4))} |")

def row_host(arm, run):
    name = f'`{arm}/{os.path.basename(run)}`'
    out = []
    for tag in ('host-start.txt', 'host-end.txt'):
        p = os.path.join(run, tag)
        if not os.path.exists(p): out.append('—'); continue
        s = open(p).read()
        la = re.search(r'loadavg (\S+) (\S+) (\S+)', s); g = re.search(r'guests running \((\d+)\)', s)
        rss = re.search(r'Rss:\s+(\d+)', s); ahp = re.search(r'AnonHugePages:\s+(\d+)', s)
        out.append(f"load {la.group(1)} ; guests {g.group(1) if g else '?'} ; AnonHuge {int(ahp.group(1))//1024 if ahp else '?'} / RSS {int(rss.group(1))//1024 if rss else '?'} MB")
    print(f"| {name} | {out[0]} | {out[1]} |")

if MODE == 'sweep': header_sweep()
if MODE == 'lat': header_lat()
if MODE == 'host': print('| run | host at start: load 1 min ; guests ; guest RAM THP-backed | host at end |\n|---|---|---|')
for arm in arms:
    for run in sorted(glob.glob(os.path.join(root, arm, 'run[0-9]*'))):
        {'sweep': row_sweep, 'lat': row_lat, 'host': row_host}[MODE](arm, run)
if MODE == 'lat':
    for arm in arms:
        for run in sorted(glob.glob(os.path.join(root, arm, 'run[0-9]*'))): lat_series(arm, run)
