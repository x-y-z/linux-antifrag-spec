#!/usr/bin/env python3
"""Tables for the scaling runs of findings/19 (64 GiB / 16 vCPU guests, guest/suite_big.sh), region-count agnostic: the zone
geometry (first / last 1 GiB region per zone) is read from snap/<tag>.geom.txt (guest/zone_geom.py), else from env.txt, else the
8 GiB default (DMA 1–3, Normal 4–8), so the same tables can be made for the 8 GiB runs of findings/14 and /16 next to the new ones.
Usage: scale_table.py RESULTS_DIR ARM... [--main|--counters|--cost|--probe|--regions|--series|--reserve]
  --main      regions tainted (label / page_owner / content) at boot, after the churn, at the end, of N; clean regions by page_owner
              (all / ZONE_NORMAL); regions opened during the churn (label view beyond boot; our claim_fresh (forced)); breaches
  --counters  his scan / claim / evacuation counters (giga) and our claim / breach / wm counters (steer), churn → run
  --cost      THP fallback share in the churn, direct reclaim, allocstall, compaction, kswapd / kcompactd CPU s and the kcompactd share
              of the guest's vCPUs over the churn, pages migrated, churn work
  --reserve   reserve blocks held: tainted regions per zone x r (nominal) and the free whole blocks actually inside tainted regions
              capped at r, as a share of the zone's pageblocks; after the churn and at the end
  --probe     the three-pass 1 GiB probe at the end (got / asked per pass, how the failed candidates stopped) next to the clean count
  --regions   per-region table at pA-aged and p5-before (only regions with any content: label blocks, page_owner pages / blocks,
              content blocks, free whole blocks, movable pages)
  --series    the phase-A sampler: tainted regions (label / content), Normal tainted regions' free blocks, claims / breaches / wm
              passes (steer) or scan misses / evacuation (giga), THP fallbacks, kswapd / kcompactd CPU s
"""
import json, sys, os, glob, re
args = [a for a in sys.argv[1:] if not a.startswith('--')]
root, arms = args[0], args[1:]
MODE = next((a[2:] for a in sys.argv[1:] if a.startswith('--')), 'main')

def rtext(p):
    try: return open(p).read()
    except OSError: return None
def jload(p):
    try: return json.load(open(p))
    except (OSError, ValueError): return None
def section(text, name):
    try: return text.split('## %s\n' % name, 1)[1].split('\n## ', 1)[0]
    except (IndexError, AttributeError): return ''
def fmt(x, nd=0, div=1):
    if x is None: return '—'
    if div != 1: x = x / div
    return f'{x:.{nd}f}' if isinstance(x, float) else str(x)
def lst(st): return '—' if st is None else (','.join(str(x) for x in sorted(st)) or '∅')
def nfmt(st): return '—' if st is None else str(len(st))

# ---------------------------------------------------------------- geometry
def geometry(run):
    """{'zones': {'DMA': (1, 3), 'Normal': (4, 64)}, 'regions': [1..64], 'nreg': 64, 'normal_first': 4}"""
    zones = {}
    for src in [rtext(os.path.join(run, 'snap', 'p0-boot.geom.txt')), rtext(os.path.join(run, 'env.txt'))]:
        for m in re.finditer(r'^geom zone (\w+) .* first_region (\d+) last_region (\d+)', src or '', re.M):
            zones[m.group(1)] = (int(m.group(2)), int(m.group(3)))
        if zones: break
    if not zones:
        b = jload(os.path.join(run, 'snap', 'p0-boot.blocks1g.json')); n = b['blocks'] if b else 8
        zones = {'DMA': (1, 3), 'Normal': (4, n)} if n > 3 else {'DMA': (1, n)}
    regions = sorted({r for a, b in zones.values() for r in range(a, b + 1)})
    return {'zones': zones, 'regions': regions, 'nreg': len(regions), 'normal_first': zones.get('Normal', (regions[-1] + 1,))[0]}

def nproc(run):
    e = rtext(os.path.join(run, 'env.txt')) or ''
    m = re.search(r'^(\d+)$', e, re.M); return int(m.group(1)) if m else None

def phases(run):
    ups = {}
    for line in rtext(os.path.join(run, 'suite.log')) or '':
        pass
    for m in re.finditer(r'=== \[\S+ up=(\d+)s\] (phase \w+( done)?|suite done)', rtext(os.path.join(run, 'suite.log')) or ''):
        ups.setdefault(m.group(2), int(m.group(1)))
    return ups

def churn_seconds(run):
    u = phases(run)
    if 'phase A' in u and 'phase A done' in u: return u['phase A done'] - u['phase A']
    return None

# ---------------------------------------------------------------- parsers
def parse_steer(text):
    d = {'nm': {}, 'free': {}, 'wm': {}, 'zones': {}}
    for line in text.splitlines():
        w = line.split()
        if not w: continue
        if len(w) == 2 and re.match(r'^[a-z_]+$', w[0]):
            try: d[w[0]] = int(w[1])
            except ValueError: pass
        elif w[0] == 'zone' and 'nm_blocks:' in w and 'first_region' in w:
            first = int(w[w.index('first_region') + 1]); d['zones'][w[1]] = first
            for i, c in enumerate(w[w.index('nm_blocks:') + 1:]): d['nm'][first + i] = int(c)
        elif w[0] == 'zone' and 'region_free_blocks:' in w:
            first = d['zones'].get(w[1])
            cells = [x for x in w[w.index('region_free_blocks:') + 1:] if re.match(r'\d+[ctT]\[\d+\]$', x)]
            for i, x in enumerate(cells):
                m = re.match(r'(\d+)([ctT])\[(\d+)\]$', x)
                if first is not None: d['free'][first + i] = (int(m.group(1)), m.group(2), int(m.group(3)))
        elif w[0] == 'zone' and len(w) > 2 and w[2] == 'wm:':
            kv = w[3:]; d['wm'][w[1]] = {kv[i]: kv[i + 1] for i in range(0, len(kv) - 1, 2)}
        elif w[0] == 'zone' and 'index_check' in w: d.setdefault('index', []).append(w[1] + ':' + w[w.index('index_check') + 1])
        elif w[0] == 'steer_nonmovable':
            for k in ('reserve', 'wm_blocks', 'reserve_strict', 'strict'):
                m = re.search(r'\b%s (\d+)' % k, line); d[k] = int(m.group(1)) if m else 0
    return d

def parse_giga(text, geo):
    d = {'vm': {}, 'free_nonmovable': {}, 'nm': {}, 'seen': {}, 'total': {}}
    for line in section(text, 'giga vmstat').splitlines():
        w = line.split()
        if len(w) == 2: d['vm'][w[0]] = int(w[1])
    for m in re.finditer(r'zone\s+(\w+)\s+free_nonmovable:\s+(\d+)', section(text, 'giga zoneinfo')): d['free_nonmovable'][m.group(1)] = int(m.group(2))
    for m in re.finditer(r'zone\s+(\w+) gigablock\s+(\d+) nonmovable_blocks\s+(\d+) nonmovable_seen\s+(\d+) of\s+(\d+)', section(text, 'giga gigablocks')):
        r = geo['zones'].get(m.group(1), (0,))[0] + int(m.group(2)); d['nm'][r] = int(m.group(3)); d['seen'][r] = int(m.group(4)); d['total'][r] = int(m.group(5))
    return d

def parse_census(text):
    """guest/region_census_big.py text (sampler): region -> dict(free_blocks, movable, other, content_blocks)."""
    out = {}
    for m in re.finditer(r'^\s*(\d+)\s+(\d+)\s+(\d+) \(\s*(\d+)\)\s+(\d+)\s+(\d+)\s+(\d+) \|\s+(\d+)\s+(\d+)', text, re.M):
        out[int(m.group(1))] = {'free_blocks': int(m.group(4)), 'movable': int(m.group(5)), 'other': int(m.group(6)), 'content_blocks': int(m.group(8))}
    return out

def snap(run, tag, geo):
    s = {'tag': tag, 'text': rtext(os.path.join(run, 'snap', tag + '.txt'))}
    if s['text'] is None: return None
    s['steer'] = parse_steer(section(s['text'], 'steer')) if '## steer\n' in s['text'] else {'nm': {}, 'free': {}, 'wm': {}, 'zones': {}}
    g = rtext(os.path.join(run, 'snap', tag + '.giga.txt')); s['giga'] = parse_giga(g, geo) if g else {'vm': {}, 'free_nonmovable': {}, 'nm': {}, 'seen': {}, 'total': {}}
    s['vm'] = {}
    for src in (section(s['text'], 'vmstat'), rtext(os.path.join(run, 'snap', tag + '.cost.txt')) or ''):
        for m in re.finditer(r'^([a-z_0-9]+) (\d+)$', src, re.M): s['vm'][m.group(1)] = int(m.group(2))
    s['kcost'] = {m.group(1): int(m.group(2)) / 1e9 for m in re.finditer(r'(kswapd0|kcompactd0) schedstat (\d+)', rtext(os.path.join(run, 'snap', tag + '.cost.txt')) or '')}
    for k in ('taint', 'po', 'movable', 'content'): s[k] = jload(os.path.join(run, 'snap', '%s.%s.json' % (tag, k)))
    m = re.search(r'up(?:time)?=([\d.]+)', s['text']); s['up'] = float(m.group(1)) if m else None
    return s

def kernel(run):
    k = rtext(os.path.join(run, 'kernel.txt')) or ''
    m = re.search(r'linux-([a-z0-9-]+)/arch', k); return m.group(1) if m else 'base'

def rule(run, s0, sA):
    st = (sA or s0 or {}).get('steer') or {}
    if kernel(run).startswith('giga'): return 'gigablocks (Rik, default on)'
    if not st.get('reserve'): return 'control (patches 1–4)' if st else 'v7.3'
    r = f"r = {st['reserve']}"; strict = st.get('strict') or st.get('reserve_strict'); wm = st.get('wm_blocks', 0)
    if wm: r += f", wm {wm} " + ('strict' if strict else 'soft')
    elif strict: r += ', strict'
    else: r += ', escape'
    return r

def label_set(s):
    nm = s['giga']['nm'] or s['steer']['nm']
    return {r for r, c in nm.items() if c} if nm else None
def po_set(s): return {o['region'] for o in s['taint'] if o['po_nm_pages']} if s and s['taint'] else None
def content_set(s):
    if s and s['taint']: return {o['region'] for o in s['taint'] if o['content_blocks']}
    if s and s['content']: return {o['region'] for o in s['content'] if o['content_blocks']}
    return None
def breach_pages(s):
    if not s or not s['po']: return None
    d = s['po'].get('pages_by_pagetype_blocktype', {})
    return sum(v for k, v in d.items() if k.startswith('Movable in ') and ('Unmovable' in k or 'Reclaimable' in k or 'HighAtomic' in k))
def churn_work(run):
    return {m.group(1): int(m.group(2)) for m in re.finditer(r'age (compiles|page-cache passes|tree cycles|anon rounds): (\d+)', rtext(os.path.join(run, 'suite.log')) or '')}
def dv(a, b, key):
    if not a or not b or key not in a['vm'] or key not in b['vm']: return None
    return b['vm'][key] - a['vm'][key]
def dg(a, b, key):
    if not a or not b or key not in a['giga']['vm'] or key not in b['giga']['vm']: return None
    return b['giga']['vm'][key] - a['giga']['vm'][key]
def cpu(a, b, k):
    if not a or not b or k not in a['kcost'] or k not in b['kcost']: return None
    return b['kcost'][k] - a['kcost'][k]

def samples(run, geo):
    out = []
    for f in sorted(glob.glob(os.path.join(run, 'age', 'sample-*.txt'))):
        s = open(f).read(); t = int(re.search(r' t=(\d+)', s).group(1))
        st = parse_steer(section(s, 'steer')) if '## steer\n' in s else {'nm': {}, 'free': {}, 'wm': {}, 'zones': {}}
        g = parse_giga(s, geo)
        vmv = {m.group(1): int(m.group(2)) for m in re.finditer(r'^([a-z_0-9]+) (\d+)$', section(s, 'vmstat'), re.M)}
        kc = {m.group(1): int(m.group(2)) / 1e9 for m in re.finditer(r'(kswapd0|kcompactd0) schedstat (\d+)', s)}
        cen = parse_census(section(s, 'census')) if '## census\n' in s else {}
        po = set(); content = set()
        if not cen:   # 8 GiB suites: region_taint.py text at the top
            for m in re.finditer(r'^\s*(\d+)\s+(\d+)\s+(\d+) \|\s+(\d+)\s+(\d+) ', s, re.M):
                if int(m.group(4)): po.add(int(m.group(1)))
                if int(m.group(2)): content.add(int(m.group(1)))
        else: content = {r for r, c in cen.items() if c['content_blocks']}; po = None
        mf = re.search(r'MemFree:\s+(\d+)', s)
        out.append({'t': t, 'steer': st, 'giga': g, 'vm': vmv, 'kcost': kc, 'po': po, 'content': content, 'census': cen, 'memfree_mb': int(mf.group(1)) // 1024 if mf else None})
    return out

def opened(run, s0, snaps, samps):
    boot = label_set(s0)
    if boot is None: return None, None
    churn = set()
    for x in samps:
        nm = x['giga']['nm'] or x['steer']['nm']; churn |= {r for r, c in nm.items() if c}
    if snaps.get('pA-aged') and label_set(snaps['pA-aged']) is not None: churn |= label_set(snaps['pA-aged'])
    allr = set(churn)
    for tag in ('p1-slab', 'p2-proc', 'p3-net', 'p4-cache', 'p5-before'):
        if snaps.get(tag) and label_set(snaps[tag]) is not None: allr |= label_set(snaps[tag])
    return churn - boot, allr - boot

TAGS = ['p0-boot', 'p0-after-probe', 'pA-aged', 'p1-slab', 'p2-proc', 'p3-net', 'p4-cache', 'p5-before', 'p5-after-compact']
def load_run(run, geo):
    sn = {t: snap(run, t, geo) for t in TAGS}
    return {k: v for k, v in sn.items() if v}

def name_of(arm, run): return f'`{arm}/{os.path.basename(run)}`'

# ---------------------------------------------------------------- tables
def main_header():
    print('| run | kernel / rule | regions of N: label / page_owner / content at boot → after churn → end | clean by page_owner at end: all / Normal (which Normal) | regions opened beyond boot, label view: churn → run (which) | claim_fresh (forced): churn → end | mov_breach ; soft fallbacks ; strict refusals (k), end | breach proxy (Movable-gfp pages in non-movable blocks): boot / churn / end | his LRU adds into non-movable blocks, run | churn work: compiles / cache passes / tree cycles / anon rounds |')
    print('|---|' + '---|' * 9)

def main_row(arm, run):
    geo = geometry(run); sn = load_run(run, geo); s0, sA = sn.get('p0-boot'), sn.get('pA-aged'); sE = sn.get('p5-before') or sA
    name = name_of(arm, run)
    if not sA: print(f'| {name} | {kernel(run)}: {rule(run, s0, None)} | (churn not finished; N = {geo["nreg"]}) |' + ' |' * 7); return
    def regs(s): return f"{nfmt(label_set(s))} / {nfmt(po_set(s))} / {nfmt(content_set(s))}"
    poE = po_set(sE); clean = set(geo['regions']) - poE if poE is not None else None
    cn = [r for r in clean if r >= geo['normal_first']] if clean is not None else None
    cl = f"{nfmt(clean)} / {nfmt(cn)} ({lst(cn)})"
    oc, orun = opened(run, s0, sn, samples(run, geo)); op = f"{nfmt(oc)} → {nfmt(orun)} ({lst(orun)})"
    st, stE = sA['steer'], sE['steer']
    cf = f"{st.get('claim_fresh','—')} ({st.get('claim_fresh_forced','—')}) → {stE.get('claim_fresh','—')} ({stE.get('claim_fresh_forced','—')})" if 'claim_fresh' in st else '—'
    br = f"{stE.get('mov_breach','—')} ; {stE.get('wm_soft_fallback','—')} ; {fmt(stE.get('mov_refused_strict'),1,1000) if 'mov_refused_strict' in stE else '—'}" if 'mov_breach' in stE else '—'
    bp = f"{fmt(breach_pages(s0))} / {fmt(breach_pages(sA))} / {fmt(breach_pages(sE))}"
    adds = fmt(dg(s0, sE, 'gigablock_movable_added_marked'))
    w = churn_work(run); work = ' / '.join(fmt(w.get(k)) for k in ('compiles', 'page-cache passes', 'tree cycles', 'anon rounds'))
    print(f"| {name} | {kernel(run)}: {rule(run, s0, sA)} | N = {geo['nreg']}: {regs(s0)} → {regs(sA)} → {regs(sE)} | {cl} | {op} | {cf} | {br} | {bp} | {adds} | {work} |")

def counters_header():
    print('| run | kernel | his claims: free block / used block (churn → run) | from mixed search ; target tried / served | scan budgets hit: full sweep / 4-walk (partial_scan) / 256-block (scan_limit), churn → run | nothing free / smaller only ; mix avoided / fallback | seeded blocks ; refills ; released ; convert → nm / → mov | evacuation: requests ; scanned / cleared ; migrated (churn → run) | gate: open / wmark / share / epoch / probe | ours, end: claim_tainted ; claim_fresh (forced) ; deferred ; walk_miss ; fresh_reserve_miss ; mov_breach ; strict refusals (k) ; wm passes ; wm blocks tainted / clean ; no-progress ; index_check | free_nonmovable DMA / Normal, end |')
    print('|---|' + '---|' * 11)

def counters_row(arm, run):
    geo = geometry(run); sn = load_run(run, geo); s0, sA = sn.get('p0-boot'), sn.get('pA-aged'); sE = sn.get('p5-before') or sA
    name = name_of(arm, run)
    if not sA: print(f'| {name} | {kernel(run)} | (churn not finished) |' + ' |' * 9); return
    def two(k): return f"{fmt(dg(s0, sA, k))} → {fmt(dg(s0, sE, k))}"
    def one(k): return fmt(dg(s0, sE, k))
    c1 = f"{two('gigablock_claim_free_block')} / {two('gigablock_claim_used_block')}"
    c2 = f"{two('gigablock_claim_from_mixed')} ; {one('gigablock_target_tried')} / {one('gigablock_target_served')}"
    c3 = f"{two('gigablock_claim_full_scan')} / {two('gigablock_claim_partial_scan')} / {two('gigablock_claim_scan_limit')}"
    c4 = f"{one('gigablock_claim_nothing_free')} / {one('gigablock_claim_smaller_only')} ; {one('gigablock_mix_avoided')} / {one('gigablock_mix_fallback')}"
    c5 = f"{one('gigablock_claim_ahead_blocks')} ; {one('gigablock_refill')} ; {one('gigablock_release_block')} ; {one('gigablock_convert_to_nonmovable')} / {one('gigablock_convert_to_movable')}"
    c6 = f"{two('gigablock_evac_request')} ; {two('gigablock_evac_scanned')} / {two('gigablock_evac_cleared')} ; {two('gigablock_evac_migrated')}"
    c7 = f"{one('gigablock_evac_gate_open')} / {one('gigablock_evac_gate_wmark')} / {one('gigablock_evac_gate_share')} / {one('gigablock_evac_gate_epoch')} / {one('gigablock_evac_gate_probe')}"
    st = sE['steer']
    def w(k, nd=0, div=1): return fmt(st.get(k), nd, div) if k in st else '—'
    ix = ' '.join(st.get('index', [])) or '—'
    ours = f"{w('claim_tainted')} ; {w('claim_fresh')} ({w('claim_fresh_forced')}) ; {w('claim_deferred')} ; {w('walk_miss')} ; {w('fresh_reserve_miss')} ; {w('mov_breach')} ; {w('mov_refused_strict',1,1000)} ; {w('wm_runs')} ; {w('wm_blocks_tainted')} / {w('wm_blocks_clean')} ; {w('wm_noprogress')} ; {ix}"
    fn = sE['giga']['free_nonmovable']; fnm = f"{fn.get('DMA','—')} / {fn.get('Normal','—')}" if fn else '—'
    print(f"| {name} | {kernel(run)} | {c1} | {c2} | {c3} | {c4} | {c5} | {c6} | {c7} | {ours} | {fnm} |")

def cost_header():
    print('| run | kernel / rule | vCPUs ; churn s | THP faults in churn: fallback / allocated (k), share of attempts | pgsteal direct / kswapd, churn (M) | pgscan direct, churn (M) | allocstall run: normal / movable / dma | compact_stall / success / fail, churn (k) | kcompactd wakes, churn | kswapd / kcompactd CPU s, churn ; kcompactd share of the guest | kswapd / kcompactd CPU s, run | pgmigrate_success churn / run (M) | oom_kill run | THP probe p99 µs, end |')
    print('|---|' + '---|' * 13)

def cost_row(arm, run):
    geo = geometry(run); sn = load_run(run, geo); s0, sA = sn.get('p0-boot'), sn.get('pA-aged'); sE = sn.get('p5-before') or sA
    name = name_of(arm, run)
    if not sA: print(f'| {name} | {kernel(run)}: {rule(run, s0, None)} | (churn not finished) |' + ' |' * 11); return
    np_, cs = nproc(run), churn_seconds(run)
    fb, al = dv(s0, sA, 'thp_fault_fallback'), dv(s0, sA, 'thp_fault_alloc')
    share = f"{100.0 * fb / (fb + al):.3f} %" if fb is not None and al and (fb + al) else '—'
    thp = f"{fmt(fb,1,1000)} / {fmt(al,0,1000)}, {share}"
    steal = f"{fmt(dv(s0,sA,'pgsteal_direct'),2,1e6)} / {fmt(dv(s0,sA,'pgsteal_kswapd'),2,1e6)}"
    scan = fmt(dv(s0, sA, 'pgscan_direct'), 2, 1e6)
    alloc = ' / '.join(fmt(dv(s0, sE, k)) for k in ('allocstall_normal', 'allocstall_movable', 'allocstall_dma'))
    comp = f"{fmt(dv(s0,sA,'compact_stall'),1,1000)} / {fmt(dv(s0,sA,'compact_success'),1,1000)} / {fmt(dv(s0,sA,'compact_fail'),1,1000)}"
    kw = fmt(dv(s0, sA, 'compact_daemon_wake'))
    kc = cpu(s0, sA, 'kcompactd0'); ks = cpu(s0, sA, 'kswapd0')
    sh = f"{100.0 * kc / (cs * np_):.3f} % of {np_} vCPUs ({100.0 * kc / cs:.2f} % of one)" if kc is not None and cs and np_ else '—'
    c_churn = f"{fmt(ks,1)} / {fmt(kc,1)} ; {sh}"
    c_run = f"{fmt(cpu(s0, sE, 'kswapd0'),1)} / {fmt(cpu(s0, sE, 'kcompactd0'),1)}"
    mig = f"{fmt(dv(s0,sA,'pgmigrate_success'),2,1e6)} / {fmt(dv(s0,sE,'pgmigrate_success'),2,1e6)}"
    oom = fmt(dv(s0, sE, 'oom_kill'))
    th = jload(os.path.join(run, 'probe', 'p5-before.thp.json')); p99 = th['fault_ns_p99'] // 1000 if th else '—'
    print(f"| {name} | {kernel(run)}: {rule(run, s0, sA)} | {fmt(np_)} ; {fmt(cs)} | {thp} | {steal} | {scan} | {alloc} | {comp} | {kw} | {c_churn} | {c_run} | {mig} | {oom} | {p99} |")

def reserve_header():
    print('| run | tag | r | zone | regions in zone | tainted (label) | nominal reserve = tainted x r blocks, share of zone blocks | free whole blocks inside tainted regions, capped at r per region (held) ; uncapped | tainted regions below r (`T`) | wm: avail / low |')
    print('|---|' + '---|' * 9)

def reserve_rows(arm, run):
    geo = geometry(run); sn = load_run(run, geo)
    for tag in ('pA-aged', 'p5-before'):
        s = sn.get(tag)
        if not s or not s['steer'].get('reserve'): continue
        st = s['steer']; r = st['reserve']
        for z, first in sorted(st['zones'].items(), key=lambda kv: kv[1]):
            regs = [x for x in geo['regions'] if geo['zones'].get(z, (0, -1))[0] <= x <= geo['zones'].get(z, (0, -1))[1]]
            tainted = [x for x in regs if st['nm'].get(x)]
            zb = sum(st['free'][x][2] for x in regs if x in st['free']) or None
            held = sum(min(st['free'][x][0], r) for x in tainted if x in st['free']); unc = sum(st['free'][x][0] for x in tainted if x in st['free'])
            below = [x for x in tainted if x in st['free'] and st['free'][x][1] == 'T']
            nom = len(tainted) * r
            wm = st['wm'].get(z, {})
            print(f"| {name_of(arm, run)} | {tag} | {r} | {z} | {len(regs)} | {len(tainted)} ({lst(set(tainted))}) | {nom} blocks, {100.0 * nom / zb if zb else 0:.2f} % of {zb} | {held} ; {unc} | {len(below)} ({lst(set(below))}) | {wm.get('avail','—')} / {wm.get('low','—')} |")

def probe_header():
    print('| run | kernel | tag | hugetlb 1 GiB got / asked (probe.sh) | three-pass probe got / asked: as is / after drain / after flush + drain | stop classes of the failed candidates, last pass | clean regions by page_owner: all / Normal (which Normal) | content-free regions | his contig_frozen_range skipped / taken / failed / deferred, run |')
    print('|---|' + '---|' * 8)

def probe_rows(arm, run):
    geo = geometry(run); sn = load_run(run, geo); s0 = sn.get('p0-boot')
    for tag in ('p5-before', 'p5-after-compact'):
        s = sn.get(tag)
        if not s: continue
        h = jload(os.path.join(run, 'probe', tag + '.hugetlb.json')); old = f"{h['hugetlb_1g_got_of_4']} / {h['hugetlb_1g_asked']}" if h else '—'
        got = []; stops = '—'
        for mode in ('asis', 'drain', 'flush'):
            p = jload(os.path.join(run, 'probe', f'{tag}.p1g.{mode}.json'))
            if not p: got.append('—'); continue
            got.append(f"{p.get('got')} / {p.get('asked')}")
            sc = p['summary'].get('stop_classes', {}); stops = '; '.join(f"{v} x {re.sub(r'refcount [0-9]+', 'refcount>0', k)}" for k, v in sorted(sc.items(), key=lambda kv: -kv[1])) or 'none'
            regs = {}
            for c in p['candidates']:
                if c['allocated'] or not c['tries']: continue
                regs.setdefault(c['zone'], []).append(c['region'])
            if regs: stops += ' [' + ' '.join(f"{z}: {','.join(map(str, sorted(v)))}" for z, v in regs.items()) + ']'
        po = po_set(s); clean = set(geo['regions']) - po if po is not None else None
        cn = [x for x in clean if x >= geo['normal_first']] if clean is not None else None
        content = content_set(s); cf = nfmt(set(geo['regions']) - content) if content is not None else '—'
        cr = ' / '.join(fmt(dg(s0, s, k)) for k in ('contig_frozen_range_skipped', 'contig_frozen_range_taken', 'contig_frozen_range_failed', 'contig_frozen_range_deferred'))
        print(f"| {name_of(arm, run)} | {kernel(run)} | {tag} | {old} | {' / '.join(got)} | {stops} | {nfmt(clean)} / {nfmt(cn)} ({lst(cn)}) | {cf} | {cr} |")

def regions_table(arm, run):
    geo = geometry(run); sn = load_run(run, geo)
    for tag in ('p0-boot', 'pA-aged', 'p5-before'):
        s = sn.get(tag)
        if not s or not s['taint']: continue
        print(f"\n#### {name_of(arm, run)} ({kernel(run)}) at {tag} — regions with any content, of {geo['nreg']}\n")
        print('| region | zone | label: non-movable blocks (his nonmovable_blocks / our nm_blocks) | his nonmovable_seen | page_owner: non-movable pages / blocks (labels) | kpageflags content blocks / pages | free whole blocks (steer: marker) | movable pages | other pages |')
        print('|---|---|---|---|---|---|---|---|---|')
        nm = s['giga']['nm'] or s['steer']['nm']; t = {o['region']: o for o in s['taint']}; mv = {o['region']: o for o in (s['movable'] or [])}
        for r in geo['regions']:
            o = t.get(r, {}); m = mv.get(r, {})
            if not (o.get('content_blocks') or o.get('po_nm_pages') or (nm and nm.get(r))): continue
            zone = next((z for z, (a, b) in geo['zones'].items() if a <= r <= b), '?')
            fr = s['steer']['free'].get(r); frs = f"{fr[0]} {fr[1]}" if fr else fmt(m.get('free_blocks'))
            print(f"| {r} | {zone} | {nm.get(r, '—') if nm else '—'} | {s['giga']['seen'].get(r, '—') if s['giga']['seen'] else '—'} | {o.get('po_nm_pages', 0)} / {o.get('po_nm_blocks', 0)} {o.get('po_nm_block_labels', {}) or ''} | {o.get('content_blocks', 0)} / {o.get('content_pages', 0)} | {frs} | {m.get('movable', '—')} | {m.get('other', '—')} |")

def series_table(arm, run):
    geo = geometry(run); sm = samples(run, geo)
    if not sm: return
    print(f"\n#### {name_of(arm, run)} ({kernel(run)}) — {len(sm)} samples, N = {geo['nreg']}\n")
    print('| t (min) | MemFree MB | tainted regions label / content (label list beyond boot) | Normal tainted regions: free whole blocks (c clean, t ≥ r, T below r) | free_nonmovable DMA / Normal | his claims free / used ; from mixed ; full / partial / limit | his evac: requests ; scanned / cleared ; migrated | ours: claim_tainted ; claim_fresh (forced) ; mov_breach ; wm passes ; blocks tainted / clean | THP fallback / alloc (k) | kswapd / kcompactd CPU s |')
    print('|---|---|---|---|---|---|---|---|---|---|')
    s0 = snap(run, 'p0-boot', geo); boot = label_set(s0) if s0 else set()
    for x in sm:
        nm = x['giga']['nm'] or x['steer']['nm']; lab = {r for r, c in nm.items() if c} if nm else None
        g = x['giga']['vm']; st = x['steer']
        def gv(k): return fmt(g.get(k)) if k in g else '—'
        def sv(k): return fmt(st.get(k)) if k in st else '—'
        fn = x['giga']['free_nonmovable']
        fr = ' '.join(f"{r}:{st['free'][r][0]}{st['free'][r][1]}" for r in sorted(st['free']) if r >= geo['normal_first'] and st['free'][r][1] != 'c') or ('—' if not st['free'] else 'all clean')
        print('| %d | %s | %s / %s (%s) | %s | %s / %s | %s / %s ; %s ; %s / %s / %s | %s ; %s / %s ; %s | %s ; %s (%s) ; %s ; %s ; %s / %s | %s / %s | %s |' % (
            x['t'] // 60, x['memfree_mb'] if x['memfree_mb'] is not None else '?', nfmt(lab), nfmt(x['content']), lst((lab or set()) - (boot or set())) if lab is not None else '—', fr,
            fn.get('DMA', '—'), fn.get('Normal', '—'),
            gv('gigablock_claim_free_block'), gv('gigablock_claim_used_block'), gv('gigablock_claim_from_mixed'), gv('gigablock_claim_full_scan'), gv('gigablock_claim_partial_scan'), gv('gigablock_claim_scan_limit'),
            gv('gigablock_evac_request'), gv('gigablock_evac_scanned'), gv('gigablock_evac_cleared'), gv('gigablock_evac_migrated'),
            sv('claim_tainted'), sv('claim_fresh'), sv('claim_fresh_forced'), sv('mov_breach'), sv('wm_runs'), sv('wm_blocks_tainted'), sv('wm_blocks_clean'),
            fmt(x['vm'].get('thp_fault_fallback'), 1, 1000), fmt(x['vm'].get('thp_fault_alloc'), 0, 1000),
            f"{x['kcost']['kswapd0']:.1f} / {x['kcost']['kcompactd0']:.1f}" if x['kcost'] else '—'))

HEAD = {'main': main_header, 'counters': counters_header, 'cost': cost_header, 'probe': probe_header, 'reserve': reserve_header}
ROW = {'main': main_row, 'counters': counters_row, 'cost': cost_row, 'probe': probe_rows, 'regions': regions_table, 'series': series_table, 'reserve': reserve_rows}
if MODE in HEAD: HEAD[MODE]()
# an arm may be given as ARM (every numbered run with a DONE file) or ARM/runX (that run, DONE or not: smoke and geometry records)
for spec in arms:
    arm, _, one = spec.partition('/')
    runs = [os.path.join(root, arm, one)] if one else sorted(r for r in glob.glob(os.path.join(root, arm, 'run[0-9]*'))
                                                              if os.path.isfile(os.path.join(r, 'DONE')))
    for run in runs:
        if os.path.isdir(run): ROW[MODE](arm, run)
