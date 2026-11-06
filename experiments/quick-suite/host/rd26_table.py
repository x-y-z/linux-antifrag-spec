#!/usr/bin/env python3
"""Tables for the refusal-redirect runs (findings/26): guest/suite_wm26.sh output (and suite_wm.sh runs as controls).
Usage: rd26_table.py RESULTS_DIR ARM[/runN]... [--series] [--pick]
  default  : one row per run — containment (fresh claims, regions by label / page_owner, clean regions), breaches, the strict
             refusals and what became of them (redirect claim / steal / fail, guard refusals, kswapd wakes, watermark denials),
             then the requester's bill over the churn (THP fallback share, direct reclaim, allocation stalls, direct compaction
             stalls / successes / failures) and the daemons' (kswapd / kcompactd CPU s, pageoutrun, kcompactd wakes, wm passes)
  --pick   : the movable pick's outcome counters at the end of the churn (head clean / tainted, redirect clean / tainted,
             deferred, refused) next to the fallback counters — where the whole-block picks went
  --series : the phase-A sampler series per run (MemFree, Normal free blocks per region, refusals, redirects, guard refusals,
             watermark denials, kswapd wakes, THP fallback / alloc, pgsteal direct / kswapd, kswapd / kcompactd CPU s)
Churn deltas are p0-boot → pA-aged; 'run' deltas p0-boot → p5-before. pageoutrun comes from vmstat-start.txt / vmstat-end.txt
(the only full copies of /proc/vmstat the suite keeps), i.e. over the whole run.
"""
import json, sys, os, glob, re
args = [a for a in sys.argv[1:] if not a.startswith('--')]
root, arms = args[0], args[1:]
MODE = 'series' if '--series' in sys.argv else 'pick' if '--pick' in sys.argv else 'main'

def steer_section(text):
    d = {'nm': {}, 'free': {}, 'wm': {}}
    for line in text.splitlines():
        w = line.split()
        if not w: continue
        if len(w) == 2 and re.match(r'^[a-z_]+$', w[0]):
            try: d[w[0]] = int(w[1])
            except ValueError: pass
        elif w[0] == 'zone' and 'nm_blocks:' in w: d['nm'][w[1]] = [int(x) for x in w[w.index('nm_blocks:') + 1:]]
        elif w[0] == 'zone' and 'region_free_blocks:' in w: d['free'][w[1]] = w[w.index('region_free_blocks:') + 1:]
        elif w[0] == 'zone' and len(w) > 2 and w[2] == 'wm:':
            kv = w[3:]; d['wm'][w[1]] = {kv[i]: kv[i + 1] for i in range(0, len(kv) - 1, 2)}
        elif w[0] == 'zone' and 'index_check' in w: d.setdefault('index', []).append(w[1] + ':' + w[w.index('index_check') + 1])
        elif w[0] == 'steer_nonmovable':
            for k in ('reserve', 'wm_blocks', 'reserve_strict', 'redirect', 'wm_account', 'refuse_kswapd'):
                m = re.search(r'\b%s (\d+)' % k, line); d[k] = int(m.group(1)) if m else 0
            m = re.search(r' strict (\d+)', line); d['strict'] = int(m.group(1)) if m else d['reserve_strict']
    return d

def section(text, name):
    try: return text.split('## %s\n' % name, 1)[1].split('\n## ', 1)[0]
    except IndexError: return ''

def snap_text(run, tag):
    p = os.path.join(run, 'snap', tag + '.txt')
    return open(p).read() if os.path.exists(p) else None

def snap_steer(run, tag):
    s = snap_text(run, tag)
    return steer_section(section(s, 'steer')) if s and '## steer' in s else None

def vm(run, tag, key):
    s = snap_text(run, tag)
    if not s: return None
    m = re.search(r'^%s (\d+)$' % re.escape(key), section(s, 'vmstat'), re.M)
    return int(m.group(1)) if m else None

def vmfile(run, name, key):
    p = os.path.join(run, name)
    if not os.path.exists(p): return None
    m = re.search(r'^%s (\d+)$' % re.escape(key), open(p).read(), re.M)
    return int(m.group(1)) if m else None

def kcost(run, tag):
    p = os.path.join(run, 'snap', tag + '.cost.txt')
    if not os.path.exists(p): return None
    out = {}
    for line in open(p):
        m = re.match(r'(kswapd0|kcompactd0) schedstat (\d+)', line)
        if m: out[m.group(1)] = int(m.group(2)) / 1e9
    return out if len(out) == 2 else None

def jload(p):
    try: return json.load(open(p))
    except Exception: return None

def label_tainted(d):
    if not d or not d['nm']: return None
    allr = [x for z in d['nm'].values() for x in z]
    return sum(1 for x in allr if x), len(allr)

def nregions(run, tag):
    """Regions of the guest: from the snapshot's .geom.txt (suite_big: one 'geom zone NAME ... first_region F last_region L' line per zone),
    else 8 (the 8 GiB guest: ZONE_DMA regions 1-3, ZONE_NORMAL 4-8). region_taint.py lists only regions with some content."""
    p = os.path.join(run, 'snap', tag + '.geom.txt')
    if os.path.exists(p):
        n = sum(int(m.group(2)) - int(m.group(1)) + 1 for m in re.finditer(r'first_region (\d+) last_region (\d+)', open(p).read()))
        if n: return n
    return 8

def po_regions(run, tag):
    t = jload(os.path.join(run, 'snap', tag + '.taint.json'))
    if not t: return None
    n = sum(1 for o in t if o['po_nm_pages'])
    return n, nregions(run, tag) - n

def churn_work(run):
    w = {}
    try:
        for line in open(os.path.join(run, 'suite.log')):
            m = re.match(r'age (compiles|page-cache passes|tree cycles|anon rounds): (\d+)', line)
            if m: w[m.group(1)] = int(m.group(2))
    except Exception: pass
    return w

def delta(run, a, b, key):
    x, y = vm(run, a, key), vm(run, b, key)
    return None if x is None or y is None else y - x

def fmt(x, nd=0, div=1):
    if x is None: return '—'
    if div != 1: x = x / div
    if isinstance(x, float): return f'{x:.{nd}f}'
    return str(x)

def pct(a, b):
    return '—' if a is None or not b else f'{100.0 * a / b:.2f} %'

def rule(run, s0):
    sA = snap_steer(run, 'pA-aged') or s0
    if not sA.get('reserve'): return 'control (patches 1–4)'
    r = f"r = {sA['reserve']}"
    strict = sA.get('strict') or sA.get('reserve_strict')
    wm = sA.get('wm_blocks', 0)
    if wm: r += f", wm {wm} " + ('strict' if strict else 'soft')
    elif strict: r += ', strict (patch 9)'
    else: r += ', escape'
    extra = [k for k in ('redirect', 'wm_account', 'refuse_kswapd') if sA.get(k)]
    if extra: r += ' + ' + ' + '.join(extra)
    elif 'redirect' in sA: r += ' (patch 15, all off)'
    return r

def header_main():
    print('| run | rule | fresh claims (forced): churn → end | regions label / page_owner: after churn → end | clean regions (page_owner), end | breaches ; guard refusals | strict refusals (k) ; redirect claim / steal / fail (k) | kswapd wakes from refusals ; wm denials (k) | churn work: compiles / cache passes / tree cycles / anon rounds | THP faults churn: fallback / alloc (k) = share | pgsteal direct / kswapd churn (M) ; pgscan direct (M) | allocstall run | compact_stall / success / fail churn (k) | kswapd / kcompactd CPU s churn ; pageoutrun run | kcompactd wakes churn ; wm passes ; kswapd unbalanced (k) | THP probe p99 µs ; 1 GiB got, end |')
    print('|---|' + '---|' * 16)

def row_main(arm, run):
    name = f'`{arm}/{os.path.basename(run)}`'
    s0 = snap_steer(run, 'p0-boot') or {}; sA = snap_steer(run, 'pA-aged'); sE = snap_steer(run, 'p5-before')
    if not sA:
        print(f'| {name} | {rule(run, s0)} | (churn not finished) |' + ' |' * 14); return
    end = 'p5-before' if sE else 'pA-aged'
    if not sE: sE = sA
    def regs(st, tag):
        lt = label_tainted(st); po = po_regions(run, tag)
        return f"{lt[0] if lt else '—'} / {po[0] if po else '—'}"
    def w(st, k, nd=0, div=1): return fmt(st.get(k), nd, div) if k in st else '—'
    fresh = f"{w(sA,'claim_fresh')} ({w(sA,'claim_fresh_forced')}) → {w(sE,'claim_fresh')} ({w(sE,'claim_fresh_forced')})"
    poE = po_regions(run, end)
    br = f"{w(sE,'mov_breach')} ; {w(sE,'mov_guard_refused')}"
    rd = f"{w(sE,'mov_refused_strict',1,1000)} ; {w(sE,'mov_redirect_claim',1,1000)} / {w(sE,'mov_redirect_steal',1,1000)} / {w(sE,'mov_redirect_fail',1,1000)}"
    kw = f"{w(sE,'refuse_kswapd_wakes')} ; {w(sE,'wm_account_denied',1,1000)}"
    cw = churn_work(run)
    work = ' / '.join(fmt(cw.get(k)) for k in ('compiles', 'page-cache passes', 'tree cycles', 'anon rounds'))
    fb, al = delta(run, 'p0-boot', 'pA-aged', 'thp_fault_fallback'), delta(run, 'p0-boot', 'pA-aged', 'thp_fault_alloc')
    thp = f"{fmt(fb,1,1000)} / {fmt(al,0,1000)} = {pct(fb, (al or 0) + (fb or 0))}"
    steal = f"{fmt(delta(run,'p0-boot','pA-aged','pgsteal_direct'),1,1e6)} / {fmt(delta(run,'p0-boot','pA-aged','pgsteal_kswapd'),1,1e6)} ; {fmt(delta(run,'p0-boot','pA-aged','pgscan_direct'),1,1e6)}"
    alloc = sum(vm(run, end, k) or 0 for k in ('allocstall_normal', 'allocstall_dma', 'allocstall_movable', 'allocstall_device'))
    comp = f"{fmt(delta(run,'p0-boot','pA-aged','compact_stall'),1,1000)} / {fmt(delta(run,'p0-boot','pA-aged','compact_success'),1,1000)} / {fmt(delta(run,'p0-boot','pA-aged','compact_fail'),1,1000)}"
    c0, cA = kcost(run, 'p0-boot'), kcost(run, 'pA-aged')
    por = None
    a, b = vmfile(run, 'vmstat-start.txt', 'pageoutrun'), vmfile(run, 'vmstat-end.txt', 'pageoutrun')
    if a is not None and b is not None: por = b - a
    cpu = (f"{cA['kswapd0']-c0['kswapd0']:.1f} / {cA['kcompactd0']-c0['kcompactd0']:.1f}" if c0 and cA else '—') + f" ; {fmt(por)}"
    dk = delta(run, 'p0-boot', 'pA-aged', 'compact_daemon_wake')
    kc = f"{fmt(dk)} ; {w(sA,'wm_runs')} ; {w(sA,'wm_kswapd_unbalanced',1,1000)}"
    th = jload(os.path.join(run, 'probe', 'p5-before.thp.json')); hp = jload(os.path.join(run, 'probe', 'p5-before.hugetlb.json'))
    probe = f"{th['fault_ns_p99']//1000} ; {hp['hugetlb_1g_got_of_4']}/{hp['hugetlb_1g_asked']}" if th and hp else '—'
    print(f"| {name} | {rule(run, s0)} | {fresh} | {regs(sA,'pA-aged')} → {regs(sE,end)} | {poE[1] if poE else '—'} | {br} | {rd} | {kw} | {work} | {thp} | {steal} | {alloc} | {comp} | {cpu} | {kc} | {probe} |")

def header_pick():
    print('| run | rule | mov_picks (k) | head clean / tainted (k) | redirect clean / tainted | deferred (k) | refused strict (k) = share of picks | redirect claim / steal / fail (k) | guard refusals | overrides | walk miss | index_check (end) |')
    print('|---|' + '---|' * 11)

def row_pick(arm, run):
    name = f'`{arm}/{os.path.basename(run)}`'
    s0 = snap_steer(run, 'p0-boot') or {}; sA = snap_steer(run, 'pA-aged')
    if not sA: print(f'| {name} | {rule(run, s0)} | (churn not finished) |' + ' |' * 9); return
    def w(k, nd=0, div=1): return fmt(sA.get(k), nd, div) if k in sA else '—'
    picks = sA.get('mov_picks')
    ref = sA.get('mov_refused_strict')
    share = f"{w('mov_refused_strict',1,1000)} = {pct(ref, picks)}"
    sE = snap_steer(run, 'p5-before') or sA
    idx = ' '.join(sE.get('index', [])) or '—'
    print(f"| {name} | {rule(run, s0)} | {w('mov_picks',0,1000)} | {w('mov_head_clean',0,1000)} / {w('mov_head_tainted',0,1000)} | {w('mov_redirect_clean')} / {w('mov_redirect_tainted')} | {w('mov_deferred',0,1000)} | {share} | {w('mov_redirect_claim',1,1000)} / {w('mov_redirect_steal',1,1000)} / {w('mov_redirect_fail',1,1000)} | {w('mov_guard_refused')} | {w('mov_refused_override')} | {w('mov_walk_miss')} | {idx} |")

def series(arm, run):
    files = sorted(glob.glob(os.path.join(run, 'age', 'sample-*.txt')))
    if not files: return
    print(f'\n#### `{arm}/{os.path.basename(run)}` — {len(files)} samples\n')
    print('| t (min) | MemFree MB | Normal free blocks per region (c clean, t ok, T below r) | Normal avail | strict refusals (k) | redirect claim / steal / fail (k) | guard refusals ; breaches | wm denials (k) ; kswapd wakes | THP fallback / alloc (k) | pgsteal direct / kswapd (M) | kswapd / kcompactd CPU s |')
    print('|---|---|---|---|---|---|---|---|---|---|---|')
    for f in files:
        s = open(f).read(); t = int(re.search(r' t=(\d+)', s).group(1))
        st = steer_section(section(s, 'steer')) if '## steer\n' in s else {'nm': {}, 'free': {}, 'wm': {}}
        mf = re.search(r'MemFree:\s+(\d+)', s)
        def vmv(k):
            m = re.search(r'^%s (\d+)' % k, s, re.M); return int(m.group(1)) if m else None
        def w(k, nd=0, div=1): return fmt(st.get(k), nd, div) if k in st else '—'
        kc = {m.group(1): int(m.group(2)) / 1e9 for m in re.finditer(r'(kswapd0|kcompactd0) schedstat (\d+)', s)}
        wmN = st['wm'].get('Normal', {})
        print('| %d | %s | `%s` | %s | %s | %s / %s / %s | %s ; %s | %s ; %s | %s / %s | %s / %s | %s |' % (
            t // 60, int(mf.group(1)) // 1024 if mf else '?', ' '.join(x for x in st['free'].get('Normal', ['—']) if re.match(r'\d+[ctT]\[', x)),
            wmN.get('avail', '—'), w('mov_refused_strict', 1, 1000),
            w('mov_redirect_claim', 1, 1000), w('mov_redirect_steal', 1, 1000), w('mov_redirect_fail', 1, 1000),
            w('mov_guard_refused'), w('mov_breach'), w('wm_account_denied', 1, 1000), w('refuse_kswapd_wakes'),
            fmt(vmv('thp_fault_fallback'), 1, 1000), fmt(vmv('thp_fault_alloc'), 0, 1000),
            fmt(vmv('pgsteal_direct'), 1, 1e6), fmt(vmv('pgsteal_kswapd'), 1, 1e6),
            f"{kc['kswapd0']:.1f} / {kc['kcompactd0']:.1f}" if kc else '—'))

if MODE == 'main': header_main()
if MODE == 'pick': header_pick()
for arm in arms:
    if '/' in arm:
        a, r = arm.split('/', 1); runs = [os.path.join(root, a, r)]
    else:
        a = arm; runs = sorted(glob.glob(os.path.join(root, arm, 'run[0-9]*')))
    for run in runs:
        if os.path.isdir(run):
            {'main': row_main, 'pick': row_pick, 'series': series}[MODE](a, run)
