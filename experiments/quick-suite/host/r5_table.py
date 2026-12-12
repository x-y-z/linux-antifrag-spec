#!/usr/bin/env python3
"""Tables for the R5 movable-side reserve runs (findings/11): guest/suite_pilot.sh output of the steer4 control and steer5 rsv<N> arms.
Usage: r5_table.py RESULTS_DIR ARM... [--series] [--trace]
  default : per run, the headline table (tainted regions by label / content / page_owner at boot, after the churn, after the storm and at the end;
            claims tainted/fresh; the R5 counters; movable pages and free blocks in the tainted regions; probes; cost counters; fio/iperf)
  --series: the phase-A sampler time series per run (free memory, regions, free blocks per region as the rule sees them, claims, R5 counters, reclaim)
  --trace : non-movable claims per 1 GiB region per phase from extfrag.raw.gz (cached in extfrag_by_region.json)
"""
import json, sys, os, glob, re, gzip, collections
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pbsize import po_fixed
args = [a for a in sys.argv[1:] if not a.startswith('--')]
root, arms = args[0], args[1:]
MODE = 'series' if '--series' in sys.argv else 'trace' if '--trace' in sys.argv else 'summary' if '--summary' in sys.argv else 'main'
NM_REGIONS_ORDER = 18

def steer_section(text):
    """Parse a '## steer' section (snapshot or sample): counters, per-zone nm_blocks, region_free_blocks."""
    d = {'nm': {}, 'free': {}}
    for line in text.splitlines():
        w = line.split()
        if not w: continue
        if len(w) == 2 and re.match(r'^[a-z_]+$', w[0]):
            try: d[w[0]] = int(w[1])
            except ValueError: pass
        elif w[0] == 'zone' and 'nm_blocks:' in w: d['nm'][w[1]] = [int(x) for x in w[w.index('nm_blocks:') + 1:]]
        elif w[0] == 'zone' and 'region_free_blocks:' in w: d['free'][w[1]] = w[w.index('region_free_blocks:') + 1:]
        elif w[0] == 'zone' and 'index_check' in w: d.setdefault('index', []).append(w[1] + ':' + w[w.index('index_check') + 1])
        elif w[0] == 'steer_nonmovable':
            m = re.search(r'reserve (\d+)', line); d['reserve'] = int(m.group(1)) if m else 0
    return d

def snap_steer(run, tag):
    p = os.path.join(run, 'snap', tag + '.txt')
    try: return steer_section(open(p).read().split('## steer\n', 1)[1])
    except Exception: return None

def jload(p):
    try: return json.load(open(p))
    except Exception: return None

def label_tainted(d):
    """(regions with non-movable-labelled blocks, total regions) over all zones."""
    if not d or not d['nm']: return None
    allr = [x for z in d['nm'].values() for x in z]
    return sum(1 for x in allr if x), len(allr)

def taint_counts(run, tag):
    t = jload(os.path.join(run, 'snap', tag + '.taint.json'))
    if not t: return None
    return sum(1 for o in t if o['content_blocks']), sum(1 for o in t if o['po_nm_pages']), len(t)

def vm(run, tag, key):
    p = os.path.join(run, 'snap', tag + '.txt')
    try:
        for line in open(p):
            if line.startswith(key + ' '): return int(line.split()[1])
    except Exception: pass
    return None

def vmfile(run, name, key):
    try:
        for line in open(os.path.join(run, name)):
            if line.startswith(key + ' '): return int(line.split()[1])
    except Exception: pass
    return None

def fmt(x, nd=0):
    if x is None: return '—'
    if isinstance(x, float): return f'{x:.{nd}f}' if nd else f'{x:.3g}'
    return str(x)

def main_table(arm, run):
    name = f'`{arm}/{os.path.basename(run)}`'
    tags = ['p0-boot', 'pA-aged', 'p1-slab', 'p5-before', 'p5-after-compact']
    have = [t for t in tags if os.path.exists(os.path.join(run, 'snap', t + '.txt'))]
    if not have: print(f'\n#### {name}\n\n(no snapshots yet)'); return
    s0 = snap_steer(run, have[0]) or {}
    print(f"\n#### {name} — reserve {s0.get('reserve', 0)} pageblocks, steer bits {open(os.path.join(run,'env.txt')).read().split('vm.steer_nonmovable = ')[-1].split()[0] if os.path.exists(os.path.join(run,'env.txt')) else '?'}\n")
    print('| | ' + ' | '.join(have) + ' |'); print('|---|' + '---|' * len(have))
    rows = collections.OrderedDict()
    for t in have:
        st = snap_steer(run, t) or {}; tc = taint_counts(run, t)
        lt = label_tainted(st)
        rows.setdefault('regions tainted: label (steer) / content (kpageflags) / page_owner, of all', []).append(
            f"{lt[0] if lt else '—'} / {tc[0] if tc else '—'} / {tc[1] if tc else '—'} of {lt[1] if lt else (tc[2] if tc else '—')}")
        rows.setdefault('`ZONE_NORMAL` non-movable blocks per region', []).append('`' + ' '.join(map(str, st.get('nm', {}).get('Normal', []))) + '`')
        rows.setdefault('`ZONE_NORMAL` free pageblocks per region (c clean, t tainted ok, T below reserve)', []).append('`' + ' '.join(st.get('free', {}).get('Normal', ['—'])) + '`')
        rows.setdefault('claims tainted / fresh (forced) ; deferred', []).append(f"{st.get('claim_tainted','—')} / {st.get('claim_fresh','—')} ({st.get('claim_fresh_forced','—')}) ; {st.get('claim_deferred','—')}")
        rows.setdefault('steals tainted / fresh', []).append(f"{st.get('steal_tainted','—')} / {st.get('steal_fresh','—')}")
        if 'mov_picks' in st:
            rows.setdefault('R5 movable picks: head clean / head tainted (reserve ok)', []).append(f"{st['mov_head_clean']} / {st['mov_head_tainted']}")
            rows.setdefault('R5 redirected to clean / to tainted ; deferred to higher order ; refused → head (reserve broken)', []).append(
                f"{st['mov_redirect_clean']} / {st['mov_redirect_tainted']} ; {st['mov_deferred']} ; {st['mov_refused_fallback']}")
            red = st['mov_redirect_clean'] + st['mov_redirect_tainted'] + st['mov_walk_miss']
            rows.setdefault('R5 walk: misses / mean steps per redirect', []).append(f"{st['mov_walk_miss']} / {st['mov_walk_steps'] / red if red else 0:.0f}")
            rows.setdefault('openFresh: clean region with ≥ r free found / not found (open breaches)', []).append(f"{st['fresh_reserve_ok']} / {st['fresh_reserve_miss']}")
            if 'mov_breach' in st: rows.setdefault('breaches: tainted regions pushed below r by a movable allocation (crossings)', []).append(str(st['mov_breach']))
        mv = jload(os.path.join(run, 'snap', t + '.movable.json')); tj = jload(os.path.join(run, 'snap', t + '.taint.json'))
        if mv and tj:
            nm_norm = st.get('nm', {}).get('Normal', [])
            # regions of ZONE_NORMAL are 4.. on the 8 GiB guest: first_region 4
            tainted = {4 + i for i, x in enumerate(nm_norm) if x}
            cells = []
            for o in mv:
                if o['region'] in tainted: cells.append(f"{o['region']}: {o['movable'] // 1024} MiB mov, {o['free_blocks']} free blk")
            rows.setdefault('movable content / free blocks in label-tainted `ZONE_NORMAL` regions', []).append('; '.join(cells) or '—')
        po = po_fixed(jload(os.path.join(run, 'snap', t + '.po.json')), run, t); b2 = jload(os.path.join(run, 'snap', t + '.blocks2m.json'))
        rows.setdefault('page_owner non-movable pages / blocks (`U_po`) ; `U_2M`', []).append(
            f"{po['nonmovable_alloc']['pages'] // 1000}k / {po['nonmovable_alloc']['blocks']} ({po['nonmovable_alloc']['blocks'] / b2['blocks']:.3f}) ; {b2['U']:.3f}" if po and b2 and po['nonmovable_alloc'].get('blocks') is not None else '—')
        hp = jload(os.path.join(run, 'probe', t + '.hugetlb.json')); th = jload(os.path.join(run, 'probe', t + '.thp.json'))
        rows.setdefault('hugetlb 1 GiB got / asked ; THP success / p99 µs', []).append(
            f"{hp['hugetlb_1g_got_of_4']} / {hp['hugetlb_1g_asked']} ; {th['thp_success']:.3f} / {th['fault_ns_p99'] // 1000}" if hp and th else '—')
        rows.setdefault('allocstall (direct reclaim) ; pgsteal direct / kswapd (k) ; oom_kill ; compact_stall', []).append(
            f"{(vm(run,t,'allocstall_normal') or 0) + (vm(run,t,'allocstall_dma') or 0) + (vm(run,t,'allocstall_movable') or 0)} ; "
            f"{fmt((vm(run,t,'pgsteal_direct') or 0)//1000)} / {fmt((vm(run,t,'pgsteal_kswapd') or 0)//1000)} ; "
            f"{fmt(vmfile(run, 'snap/'+t+'.cost.txt', 'oom_kill'))} ; {fmt(vm(run,t,'compact_stall'))}")
    for k, v in rows.items(): print(f'| {k} | ' + ' | '.join(v) + ' |')
    # workload and throughput
    fio = jload(os.path.join(run, 'fio.json')); ip = jload(os.path.join(run, 'iperf.json'))
    extra = []
    if fio:
        j = fio['jobs'][0]['read']; extra.append(f"fio randread {j['iops']/1000:.1f} k IOPS, {j['bw_bytes']/2**20:.0f} MiB/s")
    if ip:
        try: extra.append(f"iperf3 {ip['end']['sum_received']['bits_per_second']/1e9:.1f} Gbit/s")
        except Exception: pass
    try:
        for line in open(os.path.join(run, 'suite.log')):
            m = re.match(r'(age compiles|age anon rounds|age tree cycles|age page-cache passes|compiles): (\d+)', line)
            if m: extra.append(f'{m.group(1)} {m.group(2)}')
    except Exception: pass
    di = os.path.join(run, 'dmesg-issues.txt')
    if os.path.exists(di):
        bad = [l for l in open(di) if re.search(r'oom-kill|Killed process|WARNING|BUG|Call trace', l)]
        extra.append(f'dmesg: {len(bad)} oom/warn/bug lines')
    if extra: print('\n' + '; '.join(extra))

def series(arm, run):
    files = sorted(glob.glob(os.path.join(run, 'age', 'sample-*.txt')))
    if not files: return
    print(f'\n#### `{arm}/{os.path.basename(run)}` — {len(files)} samples\n')
    print('| t (min) | MemFree MB | regions page_owner / content | Normal nm blocks per region | Normal free blocks per region | claims tainted / fresh (forced) | R5 redirect clean / tainted ; deferred ; refused | allocstall ; pgsteal direct k |')
    print('|---|---|---|---|---|---|---|---|')
    prev = None
    for f in files:
        s = open(f).read(); t = int(re.search(r' t=(\d+)', s).group(1))
        st = steer_section(s.split('## steer\n', 1)[1].split('## meminfo')[0]) if '## steer\n' in s else {'nm': {}, 'free': {}}
        cnt = re.search(r'regions with content taint: (\d+) ; with page_owner non-movable pages: (\d+)', s)
        mf = re.search(r'MemFree:\s+(\d+)', s)
        def vmv(k):
            m = re.search(r'^%s (\d+)' % k, s, re.M); return int(m.group(1)) if m else None
        alloc = sum(x for x in (vmv('allocstall_normal'), vmv('allocstall_dma'), vmv('allocstall_movable')) if x) if vmv('allocstall_normal') is not None else None
        r5 = f"{st['mov_redirect_clean']} / {st['mov_redirect_tainted']} ; {st['mov_deferred']} ; {st['mov_refused_fallback']}" + (f" ; breaches {st['mov_breach']}" if 'mov_breach' in st else '') if 'mov_picks' in st else '—'
        print('| %d | %s | %s / %s | `%s` | `%s` | %s / %s (%s) | %s | %s ; %s |' % (
            t // 60, int(mf.group(1)) // 1024 if mf else '?', cnt.group(2) if cnt else '?', cnt.group(1) if cnt else '?',
            ' '.join(map(str, st['nm'].get('Normal', []))), ' '.join(st['free'].get('Normal', ['—'])),
            st.get('claim_tainted', '—'), st.get('claim_fresh', '—'), st.get('claim_fresh_forced', '—'), r5,
            fmt(alloc), fmt((vmv('pgsteal_direct') or 0) // 1000)))

def trace(arm, run):
    cache = os.path.join(run, 'extfrag_by_region.json')
    data = jload(cache)
    if data is None:
        p = os.path.join(run, 'extfrag.raw.gz')
        if not os.path.exists(p): return
        bounds = []
        for line in open(os.path.join(run, 'suite.log')):
            m = re.match(r'=== \[\S+ up=(\d+)s\] (phase [0-9A-Z]|suite done)', line)
            if m: bounds.append((int(m.group(1)), m.group(2)))
        data = collections.defaultdict(lambda: collections.Counter())
        first = {}
        for line in gzip.open(p, 'rt', errors='replace'):
            if 'mm_page_alloc_extfrag' not in line or 'change_ownership=1' not in line: continue
            am = re.search(r'alloc_migratetype=(\d)', line)
            if not am or am.group(1) not in ('0', '2', '3'): continue
            m = re.search(r'\s(\d+)\.(\d+):\s+mm_page_alloc_extfrag', line); pf = re.search(r'pfn=0x([0-9a-f]+)', line)
            fo = re.search(r'fallback_order=(\d+)', line)
            t = int(m.group(1)); ph = 'p0'
            for b, nm in bounds:
                if t >= b: ph = nm.replace('phase ', 'p').replace('suite done', 'end')
            r = int(pf.group(1), 16) >> NM_REGIONS_ORDER
            data[ph][str(r)] += 1
            first.setdefault(str(r), f"{m.group(1)}.{m.group(2)[:1]} s order {fo.group(1) if fo else '?'}")
        data = {ph: dict(c) for ph, c in data.items()}; data['first_claim'] = first
        try: json.dump(data, open(cache, 'w'), indent=1)
        except Exception: pass
    phases = [k for k in ('p0', 'pA', 'p1', 'p2', 'p3', 'p4', 'p5', 'p6') if k in data]
    print(f"\n`{arm}/{os.path.basename(run)}`: " + ' ; '.join(
        f"**{ph}** " + ' '.join(f'{r}:{n}' for r, n in sorted(data[ph].items(), key=lambda x: int(x[0]))) + f' ({sum(data[ph].values())})' for ph in phases))
    print('  first claim per region (uptime): ' + ', '.join(f'{r}: {v}' for r, v in sorted(data.get('first_claim', {}).items(), key=lambda x: int(x[0]))))

def summary_header():
    print('| run | rule | regions label / content / po: after churn → end (of 8) | fresh claims (forced) churn → end | breaches ; strict refusals (k) | whole free blocks in tainted Normal regions, end | 1 GiB got/3 end ; THP p99 µs | allocstall ; pgsteal direct k ; oom | fio k IOPS ; iperf Gbit/s | walk steps (M) |')
    print('|---|---|---|---|---|---|---|---|---|---|')

def summary_row(arm, run):
    sA = snap_steer(run, 'pA-aged') or {}; sE = snap_steer(run, 'p5-before') or {}
    s0 = snap_steer(run, 'p0-boot') or {}
    if not sE: print(f'| `{arm}/{os.path.basename(run)}` | (incomplete) |' + ' |' * 8); return
    env = open(os.path.join(run, 'env.txt')).read() if os.path.exists(os.path.join(run, 'env.txt')) else ''
    rule = f"r = {s0.get('reserve', 0)}" + (', strict' if 'steer_reserve_strict = 1' in env else '') + (', wm off' if 'steer_reserve_wm = 0' in env else '')
    if not s0.get('reserve'): rule = 'none (control)'
    def regs(st, tag):
        lt = label_tainted(st); tc = taint_counts(run, tag)
        return f"{lt[0] if lt else '—'} / {tc[0] if tc else '—'} / {tc[1] if tc else '—'}"
    fresh = f"{sA.get('claim_fresh','—')} ({sA.get('claim_fresh_forced','—')}) → {sE.get('claim_fresh','—')} ({sE.get('claim_fresh_forced','—')})"
    br = f"{sE.get('mov_breach','—')} ; {fmt(sE['mov_refused_strict']//1000) if 'mov_refused_strict' in sE else '—'}"
    fb = sE.get('free', {}).get('Normal', [])
    nmN = sE.get('nm', {}).get('Normal', [])
    whole = ' '.join(f"{4+i}:{re.match(r'(\d+)', x).group(1)}" for i, x in enumerate(fb) if i < len(nmN) and nmN[i]) if fb else '—'
    hp = jload(os.path.join(run, 'probe', 'p5-before.hugetlb.json')); th = jload(os.path.join(run, 'probe', 'p5-before.thp.json'))
    probe = f"{hp['hugetlb_1g_got_of_4']}/{hp['hugetlb_1g_asked']} ; {th['fault_ns_p99']//1000}" if hp and th else '—'
    alloc = (vm(run,'p5-before','allocstall_normal') or 0) + (vm(run,'p5-before','allocstall_dma') or 0) + (vm(run,'p5-before','allocstall_movable') or 0)
    oom = vmfile(run, 'vmstat-end.txt', 'oom_kill')
    cost = f"{alloc} ; {(vm(run,'p5-before','pgsteal_direct') or 0)//1000} ; {fmt(oom)}"
    fio = jload(os.path.join(run, 'fio.json')); ip = jload(os.path.join(run, 'iperf.json'))
    thr = (f"{fio['jobs'][0]['read']['iops']/1000:.1f}" if fio else '—') + ' ; ' + (f"{ip['end']['sum_received']['bits_per_second']/1e9:.0f}" if ip and 'end' in ip and 'sum_received' in ip['end'] else '—')
    walk = f"{(sE.get('walk_steps',0) + sE.get('mov_walk_steps',0))/1e6:.1f}"
    print(f"| `{arm}/{os.path.basename(run)}` | {rule} | {regs(sA,'pA-aged')} → {regs(sE,'p5-before')} | {fresh} | {br} | {whole} | {probe} | {cost} | {thr} | {walk} |")

if MODE == 'summary': summary_header()
for arm in arms:
    for run in sorted(glob.glob(os.path.join(root, arm, 'run[0-9]*'))):
        {'main': main_table, 'series': series, 'trace': trace, 'summary': summary_row}[MODE](arm, run)
