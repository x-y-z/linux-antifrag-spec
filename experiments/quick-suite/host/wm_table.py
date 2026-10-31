#!/usr/bin/env python3
"""Tables for the reserve-as-watermark runs (findings/14): guest/suite_wm.sh (and suite_pilot.sh / suite.sh) output.
Usage: wm_table.py RESULTS_DIR ARM... [--series] [--cost]
  default  : one row per run — regions, fresh claims, breaches / soft fallbacks / strict refusals, churn work, THP during the
             churn, reclaim, allocstall, compaction, kcompactd watermark passes and blocks, THP probe p99, hugetlb 1 GiB,
             regions with zero page_owner non-movable content at the end
  --cost   : one row per run — CPU seconds of kswapd0 / kcompactd0 (schedstat) over the churn and over the whole run,
             compaction and migration counters, wm_* counters, reclaim by kswapd / direct
  --series : the phase-A sampler series per run (MemFree, Normal free blocks per region, avail/low, wm passes and blocks,
             soft fallbacks / strict refusals, forced fresh claims, kswapd / kcompactd CPU seconds)
"""
import json, sys, os, glob, re
args = [a for a in sys.argv[1:] if not a.startswith('--')]
root, arms = args[0], args[1:]
MODE = 'series' if '--series' in sys.argv else 'cost' if '--cost' in sys.argv else 'main'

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
            m = re.search(r'reserve (\d+)', line); d['reserve'] = int(m.group(1)) if m else 0
            m = re.search(r'wm_blocks (\d+)', line); d['wm_blocks'] = int(m.group(1)) if m else 0
            m = re.search(r'reserve_strict (\d+)', line); d['reserve_strict'] = int(m.group(1)) if m else 0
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

def kcost(run, tag):
    """CPU seconds of kswapd0 / kcompactd0 from the snapshot's cost file (suite_wm.sh), else None."""
    p = os.path.join(run, 'snap', tag + '.cost.txt')
    if not os.path.exists(p): return None
    out = {}
    for line in open(p):
        m = re.match(r'(kswapd0|kcompactd0) schedstat (\d+) (\d+) (\d+)', line)
        if m: out[m.group(1)] = int(m.group(2)) / 1e9
    return out or None

def jload(p):
    try: return json.load(open(p))
    except Exception: return None

def label_tainted(d):
    if not d or not d['nm']: return None
    allr = [x for z in d['nm'].values() for x in z]
    return sum(1 for x in allr if x), len(allr)

def po_regions(run, tag, total=8):
    t = jload(os.path.join(run, 'snap', tag + '.taint.json'))
    if not t: return None
    n = sum(1 for o in t if o['po_nm_pages'])
    return n, total - n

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

def rule(run, s0):
    """From the steer header of the snapshot after the churn (the strict/wm sysctls may have been set after env.txt was written)."""
    sA = snap_steer(run, 'pA-aged') or s0
    if not sA.get('reserve'): return 'control (patches 1–4)'
    r = f"r = {sA['reserve']}"
    strict = sA.get('strict') or sA.get('reserve_strict')
    wm = sA.get('wm_blocks', 0)
    if wm: r += f", wm {wm} " + ('strict' if strict else 'soft')
    elif strict: r += ', strict (patch 9)'
    else: r += ', escape'
    return r

def header_main():
    print('| run | rule | fresh claims (forced): churn → end | regions label / page_owner: after churn → end, of 8 | regions with no non-movable content, end | breaches ; soft fallbacks ; strict refusals (k) | churn work: compiles / cache passes / tree cycles / anon rounds | THP faults churn: fallback / allocated (k) | pgsteal direct / kswapd churn (M) | allocstall run | compact_stall / success churn (k) | kcompactd wakes churn ; wm passes ; blocks tainted / clean | kswapd / kcompactd CPU s churn | THP probe p99 µs ; 1 GiB got of 3, end |')
    print('|---|' + '---|' * 13)

def row_main(arm, run):
    name = f'`{arm}/{os.path.basename(run)}`'
    s0 = snap_steer(run, 'p0-boot') or {}; sA = snap_steer(run, 'pA-aged'); sE = snap_steer(run, 'p5-before')
    if not sA:
        print(f'| {name} | {rule(run, s0)} | (churn not finished) |' + ' |' * 11); return
    if not sE: sE = sA; end = 'pA-aged'
    else: end = 'p5-before'
    def regs(st, tag):
        lt = label_tainted(st); po = po_regions(run, tag)
        return f"{lt[0] if lt else '—'} / {po[0] if po else '—'}"
    fresh = f"{sA.get('claim_fresh','—')} ({sA.get('claim_fresh_forced','—')}) → {sE.get('claim_fresh','—')} ({sE.get('claim_fresh_forced','—')})"
    poE = po_regions(run, end)
    br = f"{sE.get('mov_breach','—')} ; {sE.get('wm_soft_fallback','—')} ; {fmt(sE.get('mov_refused_strict'), 1, 1000) if 'mov_refused_strict' in sE else '—'}"
    w = churn_work(run)
    work = ' / '.join(fmt(w.get(k)) for k in ('compiles', 'page-cache passes', 'tree cycles', 'anon rounds'))
    thp = f"{fmt(delta(run,'p0-boot','pA-aged','thp_fault_fallback'),1,1000)} / {fmt(delta(run,'p0-boot','pA-aged','thp_fault_alloc'),0,1000)}"
    steal = f"{fmt(delta(run,'p0-boot','pA-aged','pgsteal_direct'),1,1e6)} / {fmt(delta(run,'p0-boot','pA-aged','pgsteal_kswapd'),1,1e6)}"
    alloc = sum(vm(run, end, k) or 0 for k in ('allocstall_normal', 'allocstall_dma', 'allocstall_movable', 'allocstall_device'))
    comp = f"{fmt(delta(run,'p0-boot','pA-aged','compact_stall'),1,1000)} / {fmt(delta(run,'p0-boot','pA-aged','compact_success'),1,1000)}"
    kw = delta(run, 'p0-boot', 'pA-aged', 'compact_daemon_wake')
    kc = f"{fmt(kw)} ; {fmt(sA.get('wm_runs')) if 'wm_runs' in sA else '—'} ; {fmt(sA.get('wm_blocks_tainted')) if 'wm_runs' in sA else '—'} / {fmt(sA.get('wm_blocks_clean')) if 'wm_runs' in sA else '—'}"
    c0, cA = kcost(run, 'p0-boot'), kcost(run, 'pA-aged')
    cpu = f"{cA['kswapd0']-c0['kswapd0']:.1f} / {cA['kcompactd0']-c0['kcompactd0']:.1f}" if c0 and cA else '—'
    th = jload(os.path.join(run, 'probe', 'p5-before.thp.json')); hp = jload(os.path.join(run, 'probe', 'p5-before.hugetlb.json'))
    probe = f"{th['fault_ns_p99']//1000} ; {hp['hugetlb_1g_got_of_4']}/{hp['hugetlb_1g_asked']}" if th and hp else '—'
    print(f"| {name} | {rule(run, s0)} | {fresh} | {regs(sA,'pA-aged')} → {regs(sE,end)} | {poE[1] if poE else '—'} | {br} | {work} | {thp} | {steal} | {alloc} | {comp} | {kc} | {cpu} | {probe} |")

def header_cost():
    print('| run | rule | kswapd CPU s churn / run | kcompactd CPU s churn / run | kcompactd wakes ; daemon migrate / free scanned (M) churn | pgmigrate_success churn (k) | wm: wakeups ; passes ; no-progress ; backoffs | wm blocks tainted / clean | wm: kswapd unbalanced ; suit continue ; finish continue (k) | wm migrate / free scanned (M) | compact_stall / success / fail run (k) | pgsteal kswapd / direct run (M) | allocstall run | THP fallback / alloc run (k) |')
    print('|---|' + '---|' * 13)

def row_cost(arm, run):
    name = f'`{arm}/{os.path.basename(run)}`'
    s0 = snap_steer(run, 'p0-boot') or {}; sA = snap_steer(run, 'pA-aged'); sE = snap_steer(run, 'p5-before') or sA
    if not sA: print(f'| {name} | {rule(run, s0)} | (churn not finished) |' + ' |' * 11); return
    end = 'p5-before' if snap_text(run, 'p5-before') else 'pA-aged'
    c0, cA, cE = kcost(run, 'p0-boot'), kcost(run, 'pA-aged'), kcost(run, end)
    ks = f"{cA['kswapd0']-c0['kswapd0']:.1f} / {cE['kswapd0']-c0['kswapd0']:.1f}" if c0 and cA and cE else '—'
    kc = f"{cA['kcompactd0']-c0['kcompactd0']:.1f} / {cE['kcompactd0']-c0['kcompactd0']:.1f}" if c0 and cA and cE else '—'
    dw = f"{fmt(delta(run,'p0-boot','pA-aged','compact_daemon_wake'))} ; {fmt(delta(run,'p0-boot','pA-aged','compact_daemon_migrate_scanned'),1,1e6)} / {fmt(delta(run,'p0-boot','pA-aged','compact_daemon_free_scanned'),1,1e6)}"
    mig = fmt(delta(run, 'p0-boot', 'pA-aged', 'pgmigrate_success'), 0, 1000)
    def w(k, st=sE, nd=0, div=1): return fmt(st.get(k), nd, div) if k in st else '—'
    wm1 = f"{w('wm_wakeups')} ; {w('wm_runs')} ; {w('wm_noprogress')} ; {w('wm_backoff')}"
    wm2 = f"{w('wm_blocks_tainted')} / {w('wm_blocks_clean')}"
    wm3 = f"{w('wm_kswapd_unbalanced',sE,1,1000)} ; {w('wm_suit_continue',sE,1,1000)} ; {w('wm_finish_continue',sE,1,1000)}"
    wm4 = f"{w('wm_migrate_scanned',sE,1,1e6)} / {w('wm_free_scanned',sE,1,1e6)}"
    comp = f"{fmt(delta(run,'p0-boot',end,'compact_stall'),1,1000)} / {fmt(delta(run,'p0-boot',end,'compact_success'),1,1000)} / {fmt(delta(run,'p0-boot',end,'compact_fail'),1,1000)}"
    steal = f"{fmt(delta(run,'p0-boot',end,'pgsteal_kswapd'),1,1e6)} / {fmt(delta(run,'p0-boot',end,'pgsteal_direct'),1,1e6)}"
    alloc = sum(vm(run, end, k) or 0 for k in ('allocstall_normal', 'allocstall_dma', 'allocstall_movable', 'allocstall_device'))
    thp = f"{fmt(delta(run,'p0-boot',end,'thp_fault_fallback'),1,1000)} / {fmt(delta(run,'p0-boot',end,'thp_fault_alloc'),0,1000)}"
    print(f"| {name} | {rule(run, s0)} | {ks} | {kc} | {dw} | {mig} | {wm1} | {wm2} | {wm3} | {wm4} | {comp} | {steal} | {alloc} | {thp} |")

def series(arm, run):
    files = sorted(glob.glob(os.path.join(run, 'age', 'sample-*.txt')))
    if not files: return
    print(f'\n#### `{arm}/{os.path.basename(run)}` — {len(files)} samples\n')
    print('| t (min) | MemFree MB | Normal free blocks per region (c clean, t ok, T below r) | Normal avail / low | wm passes ; blocks tainted / clean ; no-progress | soft fallbacks ; strict refusals (k) ; breaches | claims tainted / fresh (forced) | THP fallback / alloc (k) | kswapd / kcompactd CPU s |')
    print('|---|---|---|---|---|---|---|---|---|')
    for f in files:
        s = open(f).read(); t = int(re.search(r' t=(\d+)', s).group(1))
        st = steer_section(section(s, 'steer')) if '## steer\n' in s else {'nm': {}, 'free': {}, 'wm': {}}
        mf = re.search(r'MemFree:\s+(\d+)', s)
        def vmv(k):
            m = re.search(r'^%s (\d+)' % k, s, re.M); return int(m.group(1)) if m else None
        kc = {m.group(1): int(m.group(2)) / 1e9 for m in re.finditer(r'(kswapd0|kcompactd0) schedstat (\d+)', s)}
        wmN = st['wm'].get('Normal', {})
        print('| %d | %s | `%s` | %s / %s | %s ; %s / %s ; %s | %s ; %s ; %s | %s / %s (%s) | %s / %s | %s |' % (
            t // 60, int(mf.group(1)) // 1024 if mf else '?', ' '.join(x for x in st['free'].get('Normal', ['—']) if re.match(r'\d+[ctT]\[', x)),
            wmN.get('avail', '—'), wmN.get('low', '—'),
            st.get('wm_runs', '—'), st.get('wm_blocks_tainted', '—'), st.get('wm_blocks_clean', '—'), st.get('wm_noprogress', '—'),
            st.get('wm_soft_fallback', '—'), fmt(st.get('mov_refused_strict'), 1, 1000) if 'mov_refused_strict' in st else '—', st.get('mov_breach', '—'),
            st.get('claim_tainted', '—'), st.get('claim_fresh', '—'), st.get('claim_fresh_forced', '—'),
            fmt(vmv('thp_fault_fallback'), 1, 1000), fmt(vmv('thp_fault_alloc'), 0, 1000),
            f"{kc['kswapd0']:.1f} / {kc['kcompactd0']:.1f}" if kc else '—'))

if MODE == 'main': header_main()
if MODE == 'cost': header_cost()
for arm in arms:
    for run in sorted(glob.glob(os.path.join(root, arm, 'run[0-9]*'))):
        {'main': row_main, 'cost': row_cost, 'series': series}[MODE](arm, run)
