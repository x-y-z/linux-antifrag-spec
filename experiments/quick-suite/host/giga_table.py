#!/usr/bin/env python3
"""Tables for the GigaBlocks comparison (findings/16): runs made with guest/suite_giga.sh (gigaagecap / gigapilotcap on Rik van
Riel's kernel, steer10 arms in the same batch), and older suite_wm.sh runs where the columns exist.
Usage: giga_table.py RESULTS_DIR ARM... [--main|--counters|--cost|--probe|--regions|--series|--index] [--md]
  --main      one row per run: regions tainted after the churn and at the end (label view / page_owner view), clean regions by
              page_owner (all / ZONE_NORMAL), regions opened during churn and run (label view beyond boot; our claim_fresh), the
              breach proxy (page_owner pages allocated Movable that sit in Unmovable/Reclaimable-labelled blocks) after churn / end
  --counters  his claim / scan / evacuation counters next to our claim_fresh / claim_fresh_forced / mov_breach / wm_* (churn, run)
  --cost      THP fault fallback share, direct reclaim, allocstall, compaction, kswapd / kcompactd CPU seconds in the churn and run
  --probe     hugetlb 1 GiB pages at the end (probe.sh, his number) and the three-pass probe (probe_1g.sh) at p5-before / p5-after-compact
  --regions   per-region table at pA-aged and p5-before: label blocks (his nonmovable_blocks / our nm_blocks), page_owner pages and
              blocks, kpageflags content blocks, free whole blocks, movable pages
  --series    phase-A sampler: tainted regions (label / page_owner), his scan and evacuation counters, THP fallbacks, kcompactd CPU
Label view on the giga kernel: debugfs extfrag/gigablocks nonmovable_blocks > 0 (snap/<tag>.giga.txt); gigablock numbers are
zone-relative: DMA gigablock i = region 1+i, Normal gigablock i = region 4+i on the 8 GiB guest.
"""
import json, sys, os, glob, re, gzip
args = [a for a in sys.argv[1:] if not a.startswith('--')]
root, arms = args[0], args[1:]
MODE = next((a[2:] for a in sys.argv[1:] if a.startswith('--') and a != '--md'), 'main')
ZONE_FIRST = {'DMA': 1, 'Normal': 4}; NORMAL_FIRST = 4; NREG = 8
GCOUNT = ['gigablock_claim_free_block', 'gigablock_claim_used_block', 'gigablock_claim_from_mixed', 'gigablock_target_tried',
          'gigablock_target_served', 'gigablock_claim_full_scan', 'gigablock_claim_partial_scan', 'gigablock_claim_scan_limit',
          'gigablock_claim_nothing_free', 'gigablock_claim_smaller_only', 'gigablock_mix_avoided', 'gigablock_mix_fallback',
          'gigablock_steal_skipped', 'gigablock_claim_ahead_blocks', 'gigablock_refill', 'gigablock_release_block',
          'gigablock_convert_to_nonmovable', 'gigablock_convert_to_movable', 'gigablock_keep_nonmovable',
          'gigablock_movable_claim_free', 'gigablock_movable_claim_used', 'gigablock_movable_added_marked',
          'gigablock_movable_added_unmarked', 'gigablock_evac_request', 'gigablock_evac_scanned', 'gigablock_evac_cleared',
          'gigablock_evac_migrated', 'gigablock_evac_gate_open', 'gigablock_evac_gate_wmark', 'gigablock_evac_gate_share',
          'gigablock_evac_gate_epoch', 'gigablock_evac_gate_probe', 'gigablock_evac_cycle_empty', 'gigablock_evac_epoch_arrival',
          'contig_frozen_range_skipped', 'contig_frozen_range_taken', 'contig_frozen_range_failed', 'contig_frozen_range_deferred']

def section(text, name):
    try: return text.split('## %s\n' % name, 1)[1].split('\n## ', 1)[0]
    except IndexError: return ''

def parse_giga(text):
    """{'vm': {counter: n}, 'free_nonmovable': {zone: n}, 'nm': {region: nonmovable_blocks}, 'seen': {region: n}} from a giga text."""
    d = {'vm': {}, 'free_nonmovable': {}, 'nm': {}, 'seen': {}}
    for line in section(text, 'giga vmstat').splitlines():
        w = line.split()
        if len(w) == 2: d['vm'][w[0]] = int(w[1])
    for m in re.finditer(r'zone\s+(\w+)\s+free_nonmovable:\s+(\d+)', section(text, 'giga zoneinfo')): d['free_nonmovable'][m.group(1)] = int(m.group(2))
    for m in re.finditer(r'zone\s+(\w+) gigablock\s+(\d+) nonmovable_blocks\s+(\d+) nonmovable_seen\s+(\d+) of\s+(\d+)', section(text, 'giga gigablocks')):
        r = ZONE_FIRST.get(m.group(1), 0) + int(m.group(2)); d['nm'][r] = int(m.group(3)); d['seen'][r] = int(m.group(4))
    return d

def parse_steer(text):
    d = {'nm': {}, 'free': {}, 'wm': {}}
    for line in text.splitlines():
        w = line.split()
        if not w: continue
        if len(w) == 2 and re.match(r'^[a-z_]+$', w[0]):
            try: d[w[0]] = int(w[1])
            except ValueError: pass
        elif w[0] == 'zone' and 'nm_blocks:' in w and 'first_region' in w:
            first = int(w[w.index('first_region') + 1])
            for i, c in enumerate(w[w.index('nm_blocks:') + 1:]): d['nm'][first + i] = int(c)
        elif w[0] == 'zone' and len(w) > 2 and w[2] == 'wm:':
            kv = w[3:]; d['wm'][w[1]] = {kv[i]: kv[i + 1] for i in range(0, len(kv) - 1, 2)}
        elif w[0] == 'steer_nonmovable':
            for k in ('reserve', 'wm_blocks', 'reserve_strict', 'strict'):
                m = re.search(r'\b%s (\d+)' % k, line); d[k] = int(m.group(1)) if m else 0
    return d

def rtext(p):
    try: return open(p).read()
    except OSError: return None

def snap(run, tag):
    """One snapshot: steer section, giga section, vmstat of the snapshot, cost counters, kcost, taint, po, movable."""
    s = {'tag': tag, 'text': rtext(os.path.join(run, 'snap', tag + '.txt'))}
    if s['text'] is None: return None
    s['steer'] = parse_steer(section(s['text'], 'steer')) if '## steer\n' in s['text'] else {'nm': {}, 'free': {}, 'wm': {}}
    g = rtext(os.path.join(run, 'snap', tag + '.giga.txt')); s['giga'] = parse_giga(g) if g else {'vm': {}, 'free_nonmovable': {}, 'nm': {}, 'seen': {}}
    s['vm'] = {}
    for src in (section(s['text'], 'vmstat'), rtext(os.path.join(run, 'snap', tag + '.cost.txt')) or ''):
        for m in re.finditer(r'^([a-z_0-9]+) (\d+)$', src, re.M): s['vm'][m.group(1)] = int(m.group(2))
    s['kcost'] = {m.group(1): int(m.group(2)) / 1e9 for m in re.finditer(r'(kswapd0|kcompactd0) schedstat (\d+)', rtext(os.path.join(run, 'snap', tag + '.cost.txt')) or '')}
    for k in ('taint', 'po', 'movable'):
        try: s[k] = json.load(open(os.path.join(run, 'snap', '%s.%s.json' % (tag, k))))
        except (OSError, ValueError): s[k] = None
    return s

def kernel(run):
    k = rtext(os.path.join(run, 'kernel.txt')) or ''
    m = re.search(r'linux-([a-z0-9-]+)/arch', k); return m.group(1) if m else 'base'

def giga_cfg(run):
    """the gigaidx kernel's sysctls as the suite recorded them in env.txt (findings/17): {name: value}."""
    return {m.group(1): int(m.group(2)) for m in re.finditer(r'^vm\.gigablock_(\w+) = (\d+)', rtext(os.path.join(run, 'env.txt')) or '', re.M)}

def rule(run, s0, sA):
    st = (sA or s0 or {}).get('steer') or {}
    if kernel(run) == 'gigaidx':
        c = giga_cfg(run); parts = ['index' if c.get('index', 1) else 'his scan']
        if not c.get('claim_ahead', 1): parts.append('no seeding')
        if c.get('movable_strict'): parts.append('strict movable' + (' + accounting' if c.get('strict_account') else ''))
        if c.get('release_gate'): parts.append('release on gate')
        if 'index_whole' in c: parts.append('whole-block requests ' + ('through the index' if c['index_whole'] else 'refused'))   # patch 6 (29)
        return 'gigablocks + ' + ', '.join(parts)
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

def po_set(s):
    return {o['region'] for o in s['taint'] if o['po_nm_pages']} if s and s['taint'] else None

def breach_pages(s):
    """page_owner pages allocated with a Movable gfp type that sit in a non-movable-labelled block (all records, migrated ones included)."""
    if not s or not s['po']: return None
    d = s['po'].get('pages_by_pagetype_blocktype', {})
    return sum(v for k, v in d.items() if k.startswith('Movable in ') and ('Unmovable' in k or 'Reclaimable' in k or 'HighAtomic' in k))

def fmt(x, nd=0, div=1):
    if x is None: return '—'
    if div != 1: x = x / div
    return f'{x:.{nd}f}' if isinstance(x, float) else str(x)

def setfmt(st): return '—' if st is None else '%d' % len(st)
def lst(st): return '—' if st is None else (','.join(str(x) for x in sorted(st)) or '∅')

def churn_work(run):
    w = {}
    for line in rtext(os.path.join(run, 'suite.log')) or '':
        pass
    for m in re.finditer(r'age (compiles|page-cache passes|tree cycles|anon rounds): (\d+)', rtext(os.path.join(run, 'suite.log')) or ''): w[m.group(1)] = int(m.group(2))
    return w

def dv(a, b, key):
    """delta of a vmstat/cost counter between two snapshots."""
    if not a or not b or key not in a['vm'] or key not in b['vm']: return None
    return b['vm'][key] - a['vm'][key]

def dg(a, b, key):
    if not a or not b or key not in a['giga']['vm'] or key not in b['giga']['vm']: return None
    return b['giga']['vm'][key] - a['giga']['vm'][key]

def ds(a, b, key):
    if not a or not b or key not in a['steer'] or key not in b['steer']: return None
    return b['steer'][key] - a['steer'][key]

def samples(run):
    out = []
    for f in sorted(glob.glob(os.path.join(run, 'age', 'sample-*.txt'))):
        s = open(f).read(); t = int(re.search(r' t=(\d+)', s).group(1))
        st = parse_steer(section(s, 'steer')) if '## steer\n' in s else {'nm': {}, 'free': {}, 'wm': {}}
        g = parse_giga(s)
        vmv = {m.group(1): int(m.group(2)) for m in re.finditer(r'^([a-z_0-9]+) (\d+)$', section(s, 'vmstat'), re.M)}
        kc = {m.group(1): int(m.group(2)) / 1e9 for m in re.finditer(r'(kswapd0|kcompactd0) schedstat (\d+)', s)}
        po = set(); 
        for m in re.finditer(r'^\s*(\d+)\s+(\d+)\s+(\d+)\s+\|\s+(\d+)\s+(\d+)', section(s, 'buddyinfo').split('region')[0] if False else s, re.M):
            pass
        # region_taint.py text: "region  content: blocks pages | page_owner non-movable: pages blocks labels(migrated pages)"
        for m in re.finditer(r'^\s*(\d+)\s+(\d+)\s+(\d+) \|\s+(\d+)\s+(\d+) ', s, re.M):
            if int(m.group(4)): po.add(int(m.group(1)))
        mf = re.search(r'MemFree:\s+(\d+)', s)
        out.append({'t': t, 'steer': st, 'giga': g, 'vm': vmv, 'kcost': kc, 'po': po, 'memfree_mb': int(mf.group(1)) // 1024 if mf else None})
    return out

def opened(run, s0, snaps, samps):
    """regions label-tainted at any sample/snapshot beyond the boot set (union), for churn (up to pA-aged) and run."""
    boot = label_set(s0)
    if boot is None: return None, None
    churn = set()
    for x in samps:
        nm = x['giga']['nm'] or x['steer']['nm']
        churn |= {r for r, c in nm.items() if c}
    sA = snaps.get('pA-aged')
    if sA and label_set(sA) is not None: churn |= label_set(sA)
    allr = set(churn)
    for tag in ('p1-slab', 'p2-proc', 'p3-net', 'p4-cache', 'p5-before'):
        if snaps.get(tag) and label_set(snaps[tag]) is not None: allr |= label_set(snaps[tag])
    return churn - boot, allr - boot

def load_run(run):
    tags = ['p0-boot', 'p0-after-probe', 'pA-aged', 'p1-slab', 'p2-proc', 'p3-net', 'p4-cache', 'p5-before', 'p5-after-compact']
    snaps = {t: snap(run, t) for t in tags}
    return {k: v for k, v in snaps.items() if v}

# ---------------------------------------------------------------- tables
def main_header():
    print('| run | kernel / rule | regions label / page_owner: boot → after churn → end (of 8) | clean regions by page_owner, end: all / ZONE_NORMAL (which) | regions opened beyond boot, label view: churn → run (which) | our claim_fresh (forced): churn → end | breach proxy: Movable-gfp pages in non-movable blocks, boot / after churn / end | his movable LRU adds into marked / unmarked non-movable blocks, run | churn work: compiles / cache passes / tree cycles / anon rounds |')
    print('|---|' + '---|' * 8)

def main_row(arm, run):
    sn = load_run(run); s0, sA = sn.get('p0-boot'), sn.get('pA-aged'); sE = sn.get('p5-before') or sA
    name = f'`{arm}/{os.path.basename(run)}`'
    if not sA: print(f'| {name} | {rule(run, s0, None)} | (churn not finished) |' + ' |' * 6); return
    def regs(s): return f"{setfmt(label_set(s))} / {setfmt(po_set(s))}"
    poE = po_set(sE); clean = set(range(1, NREG + 1)) - poE if poE is not None else None
    cl = f"{setfmt(clean)} / {len([r for r in clean if r >= NORMAL_FIRST]) if clean is not None else '—'} ({lst(clean)})"
    oc, orun = opened(run, s0, sn, samples(run))
    op = f"{setfmt(oc)} → {setfmt(orun)} ({lst(orun)})"
    st = sA['steer']; stE = sE['steer']
    cf = f"{st.get('claim_fresh','—')} ({st.get('claim_fresh_forced','—')}) → {stE.get('claim_fresh','—')} ({stE.get('claim_fresh_forced','—')})" if 'claim_fresh' in st else '—'
    br = f"{fmt(breach_pages(s0))} / {fmt(breach_pages(sA))} / {fmt(breach_pages(sE))}"
    adds = f"{fmt(dg(s0, sE, 'gigablock_movable_added_marked'))} / {fmt(dg(s0, sE, 'gigablock_movable_added_unmarked'))}"
    w = churn_work(run); work = ' / '.join(fmt(w.get(k)) for k in ('compiles', 'page-cache passes', 'tree cycles', 'anon rounds'))
    print(f"| {name} | {kernel(run)}: {rule(run, s0, sA)} | {regs(s0)} → {regs(sA)} → {regs(sE)} | {cl} | {op} | {cf} | {br} | {adds} | {work} |")

def counters_header():
    print('| run | kernel | claims: free block / used block (churn → run) | found by mixed search ; target tried / served | scan misses: full sweep / partial (walk budget) / step budget | index (17): hits / exact empties / walk misses / stale ; entries walked (k) ; strict refusals (M) ; release-gate passes (churn → run) | 29: whole-block requests through the index tried / placed ; accounting denials (k) ; refusal kswapd wakes (churn → run) | nothing free / smaller only ; mix avoided / mix fallback ; steals skipped | seed+refill blocks ; refills ; released blocks ; convert → nonmovable / → movable ; kept nonmovable | evacuation: requests ; blocks scanned / cleared ; pages migrated | gate: open / wmark / share / epoch / probe ; empty cycles ; arrivals | ours: claim_tainted ; claim_fresh (forced) ; deferred ; mov_breach ; strict refusals (k) ; wm passes ; wm blocks tainted / clean ; wm migrated-scanned (M) | free_nonmovable DMA / Normal at end |')
    print('|---|' + '---|' * 12)

def counters_row(arm, run):
    sn = load_run(run); s0, sA = sn.get('p0-boot'), sn.get('pA-aged'); sE = sn.get('p5-before') or sA
    name = f'`{arm}/{os.path.basename(run)}`'
    if not sA: print(f'| {name} | {kernel(run)} | (churn not finished) |' + ' |' * 9); return
    def two(k, nd=0, div=1): return f"{fmt(dg(s0, sA, k), nd, div)} → {fmt(dg(s0, sE, k), nd, div)}"
    def one(k, nd=0, div=1): return fmt(dg(s0, sE, k), nd, div)
    c1 = f"{two('gigablock_claim_free_block')} / {two('gigablock_claim_used_block')}"
    c2 = f"{two('gigablock_claim_from_mixed')} ; {one('gigablock_target_tried')} / {one('gigablock_target_served')}"
    c3 = f"{two('gigablock_claim_full_scan')} / {two('gigablock_claim_partial_scan')} / {two('gigablock_claim_scan_limit')}"
    c3b = f"{two('gigablock_claim_index_hit')} / {two('gigablock_claim_index_empty')} / {two('gigablock_claim_index_walk_miss')} / {two('gigablock_claim_index_stale')} ; {two('gigablock_index_walk_steps', 1, 1000)} ; {two('gigablock_movable_refused', 2, 1e6)} ; {two('gigablock_release_gate')}" if 'gigablock_claim_index_hit' in sE['giga']['vm'] else '—'
    # findings/29 (patches 6-7): whole-block requests through the index, the strict refusal's accounting
    c3c = f"{two('gigablock_claim_whole_tried')} / {two('gigablock_claim_whole_placed')} ; {two('gigablock_account_denied', 1, 1000)} ; {two('gigablock_refuse_kswapd_wakes')}" if 'gigablock_claim_whole_tried' in sE['giga']['vm'] else '—'
    c4 = f"{one('gigablock_claim_nothing_free')} / {one('gigablock_claim_smaller_only')} ; {one('gigablock_mix_avoided')} / {one('gigablock_mix_fallback')} ; {one('gigablock_steal_skipped')}"
    c5 = f"{one('gigablock_claim_ahead_blocks')} ; {one('gigablock_refill')} ; {one('gigablock_release_block')} ; {one('gigablock_convert_to_nonmovable')} / {one('gigablock_convert_to_movable')} ; {one('gigablock_keep_nonmovable')}"
    c6 = f"{two('gigablock_evac_request')} ; {two('gigablock_evac_scanned')} / {two('gigablock_evac_cleared')} ; {two('gigablock_evac_migrated')}"
    c7 = f"{one('gigablock_evac_gate_open')} / {one('gigablock_evac_gate_wmark')} / {one('gigablock_evac_gate_share')} / {one('gigablock_evac_gate_epoch')} / {one('gigablock_evac_gate_probe')} ; {one('gigablock_evac_cycle_empty')} ; {one('gigablock_evac_epoch_arrival')}"
    st = sE['steer']
    def w(k, nd=0, div=1): return fmt(st.get(k), nd, div) if k in st else '—'
    ours = f"{w('claim_tainted')} ; {w('claim_fresh')} ({w('claim_fresh_forced')}) ; {w('claim_deferred')} ; {w('mov_breach')} ; {w('mov_refused_strict',1,1000)} ; {w('wm_runs')} ; {w('wm_blocks_tainted')} / {w('wm_blocks_clean')} ; {w('wm_migrate_scanned',1,1e6)}"
    fn = sE['giga']['free_nonmovable']; fnm = f"{fn.get('DMA','—')} / {fn.get('Normal','—')}" if fn else '—'
    print(f"| {name} | {kernel(run)} | {c1} | {c2} | {c3} | {c3b} | {c3c} | {c4} | {c5} | {c6} | {c7} | {ours} | {fnm} |")

def cost_header():
    print('| run | kernel / rule | THP faults in churn: fallback / allocated (k), share | THP fallback / allocated, whole run (k) | pgsteal direct / kswapd, churn (M) | pgscan direct churn (M) | allocstall run (normal / movable / dma) | compact_stall / success / fail, churn (k) | kcompactd wakes churn | kswapd / kcompactd CPU s, churn | kswapd / kcompactd CPU s, run | pgmigrate_success churn / run (M) | oom_kill | THP probe p99 µs (p5-before) |')
    print('|---|' + '---|' * 13)

def cost_row(arm, run):
    sn = load_run(run); s0, sA = sn.get('p0-boot'), sn.get('pA-aged'); sE = sn.get('p5-before') or sA
    name = f'`{arm}/{os.path.basename(run)}`'
    if not sA: print(f'| {name} | {rule(run, s0, None)} | (churn not finished) |' + ' |' * 11); return
    fb, al = dv(s0, sA, 'thp_fault_fallback'), dv(s0, sA, 'thp_fault_alloc')
    share = f"{100.0 * fb / (fb + al):.2f} %" if fb is not None and al and (fb + al) else '—'
    thp = f"{fmt(fb,1,1000)} / {fmt(al,0,1000)}, {share}"
    thpr = f"{fmt(dv(s0,sE,'thp_fault_fallback'),1,1000)} / {fmt(dv(s0,sE,'thp_fault_alloc'),0,1000)}"
    steal = f"{fmt(dv(s0,sA,'pgsteal_direct'),2,1e6)} / {fmt(dv(s0,sA,'pgsteal_kswapd'),2,1e6)}"
    scan = fmt(dv(s0, sA, 'pgscan_direct'), 2, 1e6)
    alloc = ' / '.join(fmt(dv(s0, sE, k)) for k in ('allocstall_normal', 'allocstall_movable', 'allocstall_dma'))
    comp = f"{fmt(dv(s0,sA,'compact_stall'),1,1000)} / {fmt(dv(s0,sA,'compact_success'),1,1000)} / {fmt(dv(s0,sA,'compact_fail'),1,1000)}"
    kw = fmt(dv(s0, sA, 'compact_daemon_wake'))
    def cpu(a, b): return f"{b['kcost']['kswapd0']-a['kcost']['kswapd0']:.1f} / {b['kcost']['kcompactd0']-a['kcost']['kcompactd0']:.1f}" if a['kcost'] and b['kcost'] else '—'
    mig = f"{fmt(dv(s0,sA,'pgmigrate_success'),2,1e6)} / {fmt(dv(s0,sE,'pgmigrate_success'),2,1e6)}"
    oom = fmt(dv(s0, sE, 'oom_kill'))
    try: p99 = json.load(open(os.path.join(run, 'probe', 'p5-before.thp.json')))['fault_ns_p99'] // 1000
    except Exception: p99 = '—'
    print(f"| {name} | {kernel(run)}: {rule(run, s0, sA)} | {thp} | {thpr} | {steal} | {scan} | {alloc} | {comp} | {kw} | {cpu(s0, sA)} | {cpu(s0, sE)} | {mig} | {oom} | {p99} |")

def probe_header():
    print('| run | kernel | tag | hugetlb 1 GiB got / asked (probe.sh, his number) | three-pass probe: as is / after drain / after journal flush + drain | how the failed candidates stopped (last pass) | clean regions by page_owner (which) | content-free regions | his contig_frozen_range skipped / taken / failed / deferred (run) |')
    print('|---|' + '---|' * 8)

def probe_rows(arm, run):
    sn = load_run(run); s0 = sn.get('p0-boot')
    name = f'`{arm}/{os.path.basename(run)}`'
    for tag in ('p5-before', 'p5-after-compact'):
        s = sn.get(tag)
        if not s: continue
        try: h = json.load(open(os.path.join(run, 'probe', tag + '.hugetlb.json'))); old = f"{h['hugetlb_1g_got_of_4']} / {h['hugetlb_1g_asked']}"
        except Exception: old = '—'
        got = []; stops = '—'
        for mode in ('asis', 'drain', 'flush'):
            try: p = json.load(open(os.path.join(run, 'probe', f'{tag}.p1g.{mode}.json')))
            except Exception: got.append('—'); continue
            got.append(str(p.get('got', p['summary'].get('allocated'))))
            st = []
            for c in p['candidates']:
                if c['allocated'] or not c['tries']: continue
                last = c['tries'][-1]; sb = last.get('stopped_by') or {}
                why = sb.get('why') or last['stage']
                why = re.sub(r'refcount \d+', 'refcount>0', why).replace(', not on LRU, no movable_ops', ' not on LRU')
                st.append(f"r{c.get('region', c.get('start_pfn', 0) >> 18)}: {why[:60]}")
            stops = '; '.join(st) or 'none'
        po = po_set(s); clean = set(range(1, NREG + 1)) - po if po is not None else None
        content = {o['region'] for o in s['taint'] if o['content_blocks']} if s['taint'] else None
        cf = setfmt(set(range(1, NREG + 1)) - content) if content is not None else '—'
        cr = ' / '.join(fmt(dg(s0, s, k)) for k in ('contig_frozen_range_skipped', 'contig_frozen_range_taken', 'contig_frozen_range_failed', 'contig_frozen_range_deferred'))
        print(f"| {name} | {kernel(run)} | {tag} | {old} | {' / '.join(got)} | {stops} | {setfmt(clean)} ({lst(clean)}) | {cf} | {cr} |")

def regions_table(arm, run):
    sn = load_run(run)
    for tag in ('p0-boot', 'pA-aged', 'p5-before'):
        s = sn.get(tag)
        if not s or not s['taint']: continue
        print(f"\n#### `{arm}/{os.path.basename(run)}` ({kernel(run)}) at {tag}\n")
        print('| region | zone | label: non-movable blocks (his nonmovable_blocks / our nm_blocks) | his nonmovable_seen | page_owner: non-movable pages / blocks (labels) | kpageflags content blocks / pages | free whole blocks | movable pages | other pages |')
        print('|---|---|---|---|---|---|---|---|---|')
        nm = s['giga']['nm'] or s['steer']['nm']; t = {o['region']: o for o in s['taint']}; mv = {o['region']: o for o in (s['movable'] or [])}
        for r in range(1, NREG + 1):
            o = t.get(r, {}); m = mv.get(r, {})
            print(f"| {r} | {'DMA' if r < NORMAL_FIRST else 'Normal'} | {nm.get(r, '—') if nm else '—'} | {s['giga']['seen'].get(r, '—') if s['giga']['seen'] else '—'} | {o.get('po_nm_pages', 0)} / {o.get('po_nm_blocks', 0)} {o.get('po_nm_block_labels', {}) or ''} | {o.get('content_blocks', 0)} / {o.get('content_pages', 0)} | {m.get('free_blocks', '—')} | {m.get('movable', '—')} | {m.get('other', '—')} |")

def series_table(arm, run):
    sm = samples(run)
    if not sm: return
    s0 = snap(run, 'p0-boot')
    print(f"\n#### `{arm}/{os.path.basename(run)}` ({kernel(run)}) — {len(sm)} samples\n")
    print('| t (min) | MemFree MB | tainted regions label / page_owner (label list) | free_nonmovable DMA / Normal | his claims free / used ; from mixed ; full / partial / limit scans ; index hits / empties / walk misses ; strict refusals (k) | his evac: requests ; scanned / cleared ; migrated | ours: claim_fresh (forced) ; mov_breach ; wm passes ; blocks tainted / clean | THP fallback / alloc (k) | kswapd / kcompactd CPU s |')
    print('|---|---|---|---|---|---|---|---|---|')
    for x in sm:
        nm = x['giga']['nm'] or x['steer']['nm']; lab = {r for r, c in nm.items() if c} if nm else None
        g = x['giga']['vm']; st = x['steer']
        def gv(k): return fmt(g.get(k)) if k in g else '—'
        def sv(k): return fmt(st.get(k)) if k in st else '—'
        fn = x['giga']['free_nonmovable']
        print('| %d | %s | %s / %s (%s) | %s / %s | %s / %s ; %s ; %s / %s / %s ; %s / %s / %s ; %s | %s ; %s / %s ; %s | %s (%s) ; %s ; %s ; %s / %s | %s / %s | %s |' % (
            x['t'] // 60, x['memfree_mb'] if x['memfree_mb'] is not None else '?', setfmt(lab), len(x['po']), lst(lab),
            fn.get('DMA', '—'), fn.get('Normal', '—'),
            gv('gigablock_claim_free_block'), gv('gigablock_claim_used_block'), gv('gigablock_claim_from_mixed'), gv('gigablock_claim_full_scan'), gv('gigablock_claim_partial_scan'), gv('gigablock_claim_scan_limit'),
            gv('gigablock_claim_index_hit'), gv('gigablock_claim_index_empty'), gv('gigablock_claim_index_walk_miss'), fmt(g.get('gigablock_movable_refused'), 1, 1000) if 'gigablock_movable_refused' in g else '—',
            gv('gigablock_evac_request'), gv('gigablock_evac_scanned'), gv('gigablock_evac_cleared'), gv('gigablock_evac_migrated'),
            sv('claim_fresh'), sv('claim_fresh_forced'), sv('mov_breach'), sv('wm_runs'), sv('wm_blocks_tainted'), sv('wm_blocks_clean'),
            fmt(x['vm'].get('thp_fault_fallback'), 1, 1000), fmt(x['vm'].get('thp_fault_alloc'), 0, 1000),
            f"{x['kcost']['kswapd0']:.1f} / {x['kcost']['kcompactd0']:.1f}" if x['kcost'] else '—'))

def index_check(run, tag):
    """(rows compared, mismatching cells, largest |difference|) between the index sums per zone/type/order and /proc/pagetypeinfo of the same snapshot, or None."""
    g = rtext(os.path.join(run, 'snap', tag + '.giga.txt')); t = rtext(os.path.join(run, 'snap', tag + '.txt'))
    if not g or not t or '## giga index\n' not in g: return None
    idx = {}
    for m in re.finditer(r'zone\s+(\w+) gigablock\s+\d+ type (\w+)\s+([\d ]+)$', section(g, 'giga index'), re.M):
        a = idx.setdefault((m.group(1), m.group(2)), [0] * 32)
        for i, n in enumerate(m.group(3).split()): a[i] += int(n)
    if not idx: return None
    pti = {(m.group(1), m.group(2)): m.group(3).split() for m in re.finditer(r'zone\s+(\w+), type\s+(\w+)\s+([\d> ]+)$', section(t, 'pagetypeinfo'), re.M)}
    rows = bad = worst = 0
    for k, a in idx.items():
        if k not in pti: continue
        rows += 1
        for o, b in enumerate(pti[k]):
            if b.startswith('>'): continue
            d = abs(a[o] - int(b))
            if d: bad += 1; worst = max(worst, d)
    return rows, bad, worst

def index_table(arm, run):
    tags = ['p0-boot', 'p0-after-probe', 'pA-aged', 'p1-slab', 'p2-proc', 'p3-net', 'p4-cache', 'p5-before', 'p5-after-compact']
    cells = []
    for tag in tags:
        r = index_check(run, tag)
        cells.append('—' if r is None else ('= (%d rows)' % r[0] if not r[1] else '%d cells off, max %d' % (r[1], r[2])))
    if all(c == '—' for c in cells): return
    if not getattr(index_table, 'hdr', False):
        print('| run | ' + ' | '.join(tags) + ' |'); print('|---|' + '---|' * len(tags)); index_table.hdr = True
    print(f"| `{arm}/{os.path.basename(run)}` | " + ' | '.join(cells) + ' |')

HEAD = {'main': main_header, 'counters': counters_header, 'cost': cost_header, 'probe': probe_header}
ROW = {'main': main_row, 'counters': counters_row, 'cost': cost_row, 'probe': probe_rows, 'regions': regions_table, 'series': series_table, 'index': index_table}
if MODE in HEAD: HEAD[MODE]()
for arm in arms:
    for run in sorted(glob.glob(os.path.join(root, arm, 'run*'))):
        if not os.path.isdir(run): continue
        ROW[MODE](arm, run)
