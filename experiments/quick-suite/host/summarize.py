#!/usr/bin/env python3
"""Aggregate quick-suite results into markdown tables.
Usage: summarize.py RESULTS_DIR [run-glob]   (default glob: run[0-9]*)
Headline capability (since 2026-11-04, findings/13 §5.2): clean 1 GiB regions = regions with no allocated non-movable page in
the page_owner view (snap/<tag>.taint.json, po_nm_pages == 0; older runs without a taint file: 8 - regions_1g of the
page_owner aggregate, migrated records excluded where the field exists), as host/probe1g_table.py computes it. The hugetlb
1 GiB got/asked column is the old metric (the kpageflags content view: refused by one batch-held or journal-pinned page)."""
import json, sys, glob, os, statistics, re, collections
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pbsize import po_fixed
root = sys.argv[1]
pat = sys.argv[2] if len(sys.argv) > 2 else 'run[0-9]*'
TAGS = ['p0-boot', 'p0-after-probe', 'pA-aged', 'p1-slab', 'p2-proc', 'p3-net', 'p4-cache', 'p5-before', 'p5-after-compact']
PROBES = ['p0-boot', 'p5-before', 'p5-after-compact']

def load(p):
    try:
        return json.load(open(p))
    except Exception:
        return None

def med(xs):
    xs = [x for x in xs if x is not None]
    if not xs: return None
    return statistics.median(xs)

def fmt(x, nd=3):
    if x is None: return '—'
    if isinstance(x, float): return f'{x:.{nd}f}'
    return str(x)

def vmstat_val(run, tag, key):
    p = os.path.join(run, 'snap', tag + '.txt')
    try:
        for line in open(p):
            parts = line.split()
            if len(parts) == 2 and parts[0] == key:
                return int(parts[1])
    except Exception:
        pass
    return None

NORMAL_FIRST = 4   # 8 GiB guest: ZONE_DMA = regions 1..3, ZONE_NORMAL = 4..8

def clean_regions(run, tag):
    """(clean regions, all regions, clean ZONE_NORMAL regions or None) in the page_owner view, as probe1g_table.py."""
    b = load(os.path.join(run, 'snap', tag + '.blocks1g.json'))
    nreg = b['blocks'] if b else 8
    t = load(os.path.join(run, 'snap', tag + '.taint.json'))
    if t:
        dirty = {o['region'] for o in t if o['po_nm_pages']}
        nnorm = max(0, nreg - (NORMAL_FIRST - 1))
        return nreg - len(dirty), nreg, (nnorm - len([x for x in dirty if x >= NORMAL_FIRST])) if nreg > NORMAL_FIRST - 1 else None
    po = po_fixed(load(os.path.join(run, 'snap', tag + '.po.json')), run, tag)
    if po and 'nonmovable_alloc' in po:
        nm = po.get('nonmovable_alloc_excl_migrated') or po['nonmovable_alloc']
        if nm.get('regions_1g') is None: return None
        return nreg - nm['regions_1g'], nreg, None
    return None

arms = sorted(d for d in os.listdir(root) if os.path.isdir(os.path.join(root, d)))
out = []
for arm in arms:
    runs = sorted(glob.glob(os.path.join(root, arm, pat)))
    runs = [r for r in runs if os.path.isdir(os.path.join(r, 'snap'))]
    if not runs: continue
    out.append(f'\n### arm `{arm}` — {len(runs)} run(s): {", ".join(os.path.basename(r) for r in runs)}\n')
    kt = [open(os.path.join(r, 'kernel.txt')).readline().strip() for r in runs if os.path.exists(os.path.join(r, 'kernel.txt'))]
    if kt: out.append(f'kernel: `{sorted(set(kt))[0]}`\n')
    out.append('| phase | U_2M (unmovable-block frac) | A_2M now | A_2M after perfect compaction | unmovable pages | scatter | 1G regions UNM / MOV / FREE | free 2M blocks (pagetypeinfo) | nr_free_pages_blocks |')
    out.append('|---|---|---|---|---|---|---|---|---|')
    for tag in TAGS:
        b2 = [load(os.path.join(r, 'snap', tag + '.blocks2m.json')) for r in runs]
        b1 = [load(os.path.join(r, 'snap', tag + '.blocks1g.json')) for r in runs]
        f2 = [load(os.path.join(r, 'snap', tag + '.free2m.json')) for r in runs]
        b2 = [x for x in b2 if x]; b1 = [x for x in b1 if x]; f2 = [x for x in f2 if x]
        if not b2: continue
        free2m = [sum(v for k, v in d.items() if k.startswith('free2M_')) for d in f2]
        nfpb = [vmstat_val(r, tag, 'nr_free_pages_blocks') for r in runs]
        out.append('| %s | %s | %s | %s | %s | %s | %s / %s / %s | %s | %s |' % (
            tag, fmt(med([d.get('U') for d in b2])), fmt(med([d.get('A_now') for d in b2])),
            fmt(med([d.get('A_after_compaction') for d in b2])),
            fmt(med([d['unmovable_pages'] for d in b2]), 0), fmt(med([d.get('scatter') for d in b2]), 1),
            fmt(med([d['HAS_UNMOVABLE'] for d in b1]), 0), fmt(med([d['MOVABLE_ONLY'] for d in b1]), 0),
            fmt(med([d['FREE'] for d in b1]), 0), fmt(med(free2m), 0), fmt(med(nfpb), 0)))
    # page_owner view per phase: allocated non-movable pages only (pcp-held free pages excluded)
    po_any = any(os.path.exists(os.path.join(r, 'snap', 'p0-boot.po.json')) for r in runs)
    if po_any:
        out.append('')
        out.append('| phase | U_po (blocks with allocated non-movable pages / all) | allocated non-movable pages | 1G regions with allocated non-movable | of those blocks: labelled Movable / Unmovable / Reclaimable |')
        out.append('|---|---|---|---|---|')
        for tag in TAGS:
            pos = [po_fixed(load(os.path.join(r, 'snap', tag + '.po.json')), r, tag) for r in runs]
            b2 = [load(os.path.join(r, 'snap', tag + '.blocks2m.json')) for r in runs]
            # a pre-2026-12-11 po.json of a 64 KiB-pageblock run has no 2 MiB count in the migrated-including view: skip it
            pairs = [(p_['nonmovable_alloc'], b) for p_, b in zip(pos, b2) if p_ and b and p_['nonmovable_alloc'].get('blocks') is not None]
            if not pairs: continue
            out.append('| %s | %s | %s | %s | %s / %s / %s |' % (
                tag, fmt(med([n['blocks'] / b['blocks'] for n, b in pairs])), fmt(med([n['pages'] for n, _ in pairs]), 0),
                fmt(med([n['regions_1g'] for n, _ in pairs]), 0),
                fmt(med([n['blocks_by_block_label'].get('Movable', 0) for n, _ in pairs]), 0),
                fmt(med([n['blocks_by_block_label'].get('Unmovable', 0) for n, _ in pairs]), 0),
                fmt(med([n['blocks_by_block_label'].get('Reclaimable', 0) for n, _ in pairs]), 0)))
    # pageblock labels from /proc/pagetypeinfo ("Number of blocks type")
    def block_types(run, tag):
        p = os.path.join(run, 'snap', tag + '.txt'); hdr = None; tot = {}
        try:
            for line in open(p):
                if line.startswith('Number of blocks type'):
                    hdr = line.split()[4:]
                elif hdr and line.startswith('Node') and 'zone' in line:
                    for k, v in zip(hdr, line.split()[4:]): tot[k] = tot.get(k, 0) + int(v)
        except Exception: pass
        return tot or None
    out.append('')
    out.append('| phase | pageblocks labelled Unmovable | Reclaimable | Movable | HighAtomic | CMA |')
    out.append('|---|---|---|---|---|---|')
    for tag in TAGS:
        bts = [b for b in (block_types(r, tag) for r in runs) if b]
        if not bts: continue
        out.append('| %s | %s | %s | %s | %s | %s |' % (tag, *[fmt(med([b.get(k, 0) for b in bts]), 0) for k in ['Unmovable', 'Reclaimable', 'Movable', 'HighAtomic', 'CMA']]))
    # region steering prototype (steer kernel): "## steer" section of the snapshot text
    def steer_info(run, tag):
        p = os.path.join(run, 'snap', tag + '.txt'); d = {}; regions = []
        try:
            parts = open(p).read().split('## steer\n', 1)
            if len(parts) < 2: return None
            for line in parts[1].splitlines():
                w = line.split()
                if not w: continue
                if w[0] in ('claim_tainted', 'claim_fresh', 'steal_tainted', 'steal_fresh', 'steal_refused',
                            'claim_fresh_forced', 'claim_deferred', 'walk_miss', 'walk_steps', 'picks'): d[w[0]] = int(w[1])   # the last five: patch 4 (region index)
                elif w[0] == 'zone' and 'nm_blocks:' in w: regions += [int(x) for x in w[w.index('nm_blocks:') + 1:]]
                elif w[0] == 'zone' and 'index_check' in w: d['index_check'] = (d.get('index_check', '') + ' ' + w[1] + ':' + w[w.index('index_check') + 1]).strip()
                elif w[0] == 'zone' and 'nm_fill:' in w:
                    h = dict(x.split(':') for x in w[w.index('nm_fill:') + 1:])
                    d['nm_full'] = d.get('nm_full', 0) + int(h['0']); d['nm_empty'] = d.get('nm_empty', 0) + int(h['512'])
                    d['nm_partial'] = d.get('nm_partial', 0) + sum(int(h[k]) for k in ('1-127', '128-255', '256-383', '384-511'))
        except Exception: return None
        if not regions: return None
        d['tainted_regions'] = sum(1 for x in regions if x > 0); d['regions'] = len(regions); d['nm_blocks'] = regions
        return d
    if any(steer_info(r, 'p0-boot') for r in runs):
        out.append('')
        out.append('| phase | label-tainted 1G regions (steer counters) / all | non-movable claims into tainted / fresh regions (cumulative) | steals into tainted / fresh / refused | non-movable-labelled blocks full / partly free / empty | non-movable blocks per region (first run) |')
        out.append('|---|---|---|---|---|---|')
        for tag in TAGS:
            ds = [d for d in (steer_info(r, tag) for r in runs) if d]
            if not ds: continue
            out.append('| %s | %s / %s | %s / %s | %s / %s / %s | %s / %s / %s | %s |' % (
                tag, fmt(med([d['tainted_regions'] for d in ds]), 0), ds[0]['regions'],
                *[fmt(med([d.get(k, 0) for d in ds]), 0) for k in ['claim_tainted', 'claim_fresh', 'steal_tainted', 'steal_fresh', 'steal_refused']],
                *[(fmt(med([d[k] for d in ds]), 0) if all(k in d for d in ds) else '—') for k in ['nm_full', 'nm_partial', 'nm_empty']],
                ' '.join(map(str, ds[0]['nm_blocks']))))
        if any('picks' in d for d in (steer_info(r, 'p5-before') for r in runs) if d):
            out.append('')
            out.append('| phase | fresh claims forced by an empty index (cumulative) | claims deferred to a lower order | steered picks | free-list walk: misses / mean steps | index check (first run) |')
            out.append('|---|---|---|---|---|---|')
            for tag in TAGS:
                ds = [d for d in (steer_info(r, tag) for r in runs) if d and 'picks' in d]
                if not ds: continue
                out.append('| %s | %s | %s | %s | %s / %s | %s |' % (
                    tag, fmt(med([d.get('claim_fresh_forced', 0) for d in ds]), 0), fmt(med([d.get('claim_deferred', 0) for d in ds]), 0),
                    fmt(med([d['picks'] for d in ds]), 0), fmt(med([d.get('walk_miss', 0) for d in ds]), 0),
                    fmt(med([d.get('walk_steps', 0) / max(1, d['picks'] - d.get('claim_deferred', 0)) for d in ds]), 1), ds[0].get('index_check', '—')))
    out.append('')
    out.append('| probe | **clean 1G regions (page_owner) / all** | clean ZONE_NORMAL regions / 5 | THP success (madvise probe) | fault p50 µs | fault p99 µs | thp_fault_alloc Δ | thp_fault_fallback Δ | hugetlb 2M got/asked | hugetlb 1G got/asked (old metric, content view) |')
    out.append('|---|---|---|---|---|---|---|---|---|---|')
    for tag in PROBES:
        th = [load(os.path.join(r, 'probe', tag + '.thp.json')) for r in runs]
        hg = [load(os.path.join(r, 'probe', tag + '.hugetlb.json')) for r in runs]
        cl = [c for c in (clean_regions(r, tag) for r in runs) if c]
        th = [x for x in th if x]; hg = [x for x in hg if x]
        if not th and not cl: continue
        g1 = []
        for d in hg:
            try: g1.append(int(d['hugetlb_1g_got_of_4']))
            except Exception: pass
        out.append('| %s | %s | %s | %s | %s | %s | %s | %s | %s | %s |' % (
            tag,
            ('**%s / %s**' % (fmt(med([c[0] for c in cl]), 0), cl[0][1])) if cl else '—',
            fmt(med([c[2] for c in cl if c[2] is not None]), 0) if any(c[2] is not None for c in cl) else '—',
            fmt(med([d.get('thp_success') for d in th])),
            fmt(med([d['fault_ns_p50'] / 1000 for d in th]), 1), fmt(med([d['fault_ns_p99'] / 1000 for d in th]), 1),
            fmt(med([d['thp_fault_alloc_d'] for d in hg]), 0), fmt(med([d['thp_fault_fallback_d'] for d in hg]), 0),
            '%s/%s' % (fmt(med([d['hugetlb_2m_got_of_512'] for d in hg]), 0), fmt(med([d.get('hugetlb_2m_asked', 512) for d in hg]), 0)),
            '%s/%s' % (fmt(med(g1), 0), fmt(med([d.get('hugetlb_1g_asked', 4) for d in hg]), 0))))
    # extfrag events
    out.append('')
    tot = {}
    for r in runs:
        p = os.path.join(r, 'extfrag_events.txt')
        if not os.path.exists(p): continue
        for line in open(p):
            m = re.match(r'\s*(\d+)\s+(.*)', line)
            if m:
                tot.setdefault(m.group(2), []).append(int(m.group(1)))
    if tot:
        out.append('| extfrag event (median count per run) | count |')
        out.append('|---|---|')
        for k, v in sorted(tot.items(), key=lambda kv: -statistics.median(kv[1]))[:12]:
            out.append(f'| {k} | {fmt(med(v), 0)} |')
    # activity counters: deltas between the boot snapshot and the last snapshot, PSI, memcg events
    def psi_full_total(run, tag):
        p = os.path.join(run, 'snap', tag + '.txt')
        try:
            for line in open(p):
                if line.startswith('full '):
                    m = re.search(r'total=(\d+)', line)
                    if m: return int(m.group(1))
        except Exception: pass
        return None
    def fragcg(run, key):
        try:
            for line in open(os.path.join(run, 'fragcg.txt')):
                parts = line.split()
                if len(parts) == 2 and parts[0] == key: return int(parts[1])
        except Exception: pass
        return None
    out.append('')
    out.append('| activity (boot → p5-after-compact unless noted; median per run) | value |')
    out.append('|---|---|')
    def delta(key, a='p0-boot', b='p5-after-compact'):
        vs = []
        for r in runs:
            x, y = vmstat_val(r, a, key), vmstat_val(r, b, key)
            if x is not None and y is not None: vs.append(y - x)
        return med(vs)
    for key in ['compact_stall', 'compact_success', 'compact_fail', 'compact_daemon_wake', 'pgmigrate_success', 'pgmigrate_fail',
                'allocstall_normal', 'allocstall_movable', 'pgsteal_kswapd', 'pgsteal_direct', 'pgsteal_khugepaged',
                'thp_fault_alloc', 'thp_fault_fallback']:
        out.append(f'| Δ {key} | {fmt(delta(key), 0)} |')
    out.append(f'| Δ compact_success p5-before → p5-after-compact (explicit compact_memory) | {fmt(delta("compact_success", "p5-before", "p5-after-compact"), 0)} |')
    out.append(f'| Δ pgmigrate_success p5-before → p5-after-compact | {fmt(delta("pgmigrate_success", "p5-before", "p5-after-compact"), 0)} |')
    for tag in ['p1-slab', 'p4-cache', 'p5-before']:
        out.append(f'| nr_slab_unreclaimable @ {tag} (pages) | {fmt(med([vmstat_val(r, tag, "nr_slab_unreclaimable") for r in runs]), 0)} |')
        out.append(f'| nr_slab_reclaimable @ {tag} (pages) | {fmt(med([vmstat_val(r, tag, "nr_slab_reclaimable") for r in runs]), 0)} |')
    out.append(f'| PSI memory full total @ p5-before (µs) | {fmt(med([psi_full_total(r, "p5-before") for r in runs]), 0)} |')
    out.append(f'| PSI memory full accrued during p4 (µs) | {fmt(med([(psi_full_total(r, "p4-cache") or 0) - (psi_full_total(r, "p3-net") or 0) for r in runs if psi_full_total(r, "p4-cache") is not None]), 0)} |')
    out.append(f'| fragcg memory.events max / oom_kill | {fmt(med([fragcg(r, "max") for r in runs]), 0)} / {fmt(med([fragcg(r, "oom_kill") for r in runs]), 0)} |')
    # per-run spread of the key endpoints
    out.append('')
    out.append('| run | U_2M p0 | U_2M p1 | U_2M p4 | U_2M p5-before | U_2M p5-after | 1G UNM p5-before | THP success p5-before | clean 1G regions p5-before | clean p5-after | 1G hugetlb p5-before (old) | 1G hugetlb p5-after (old) |')
    out.append('|---|---|---|---|---|---|---|---|---|---|---|---|')
    for r in runs:
        def u(tag):
            d = load(os.path.join(r, 'snap', tag + '.blocks2m.json')); return fmt(d.get('U')) if d else '—'
        b1 = load(os.path.join(r, 'snap', 'p5-before.blocks1g.json'))
        th = load(os.path.join(r, 'probe', 'p5-before.thp.json'))
        hb = load(os.path.join(r, 'probe', 'p5-before.hugetlb.json')); ha = load(os.path.join(r, 'probe', 'p5-after-compact.hugetlb.json'))
        def cl(tag):
            c = clean_regions(r, tag); return ('%d / %d' % (c[0], c[1])) if c else '—'
        out.append('| %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s |' % (
            os.path.basename(r), u('p0-boot'), u('p1-slab'), u('p4-cache'), u('p5-before'), u('p5-after-compact'),
            b1['HAS_UNMOVABLE'] if b1 else '—', fmt(th.get('thp_success')) if th else '—',
            cl('p5-before'), cl('p5-after-compact'),
            hb['hugetlb_1g_got_of_4'] if hb else '—', ha['hugetlb_1g_got_of_4'] if ha else '—'))
    # page_owner attribution (median pages per run), when the full dump was aggregated
    po = [load(os.path.join(r, 'page_owner_agg.json')) for r in runs]; po = [x for x in po if x]
    if po:
        out.append('')
        out.append('| page_owner @ end of run: page type in block type | pages (median) |')
        out.append('|---|---|')
        keys = sorted({k for d in po for k in d['pages_by_pagetype_blocktype']}, key=lambda k: -med([d['pages_by_pagetype_blocktype'].get(k, 0) for d in po]))
        for k in keys[:10]:
            out.append(f'| {k} | {fmt(med([d["pages_by_pagetype_blocktype"].get(k, 0) for d in po]), 0)} |')
        out.append('')
        out.append('| top non-movable allocation sites (first run) | pages | allocs |')
        out.append('|---|---|---|')
        for e in po[0]['top_nonmovable_sites'][:15]:
            out.append(f'| `{e["site"]}` | {e["pages"]} | {e["allocs"]} |')
    # extfrag events per phase (claim = label changed, steal = label unchanged), from the raw trace + phase boundaries
    import gzip
    def phase_bounds(run):
        bounds = []
        try:
            for line in open(os.path.join(run, 'suite.log')):
                m = re.match(r'=== \[\S+ up=(\d+)s\] (phase [0-9A-Z]|suite done)', line)
                if m: bounds.append((int(m.group(1)), m.group(2)))
        except Exception: pass
        return bounds
    def events_by_phase(run):
        # cached next to the raw trace (the raw gz of a steal-heavy run is ~100 MB and is not kept in git)
        cache = os.path.join(run, 'extfrag_by_phase.json')
        if os.path.exists(cache):
            try: return {ph: collections.Counter(c) for ph, c in json.load(open(cache)).items()}
            except Exception: pass
        p = os.path.join(run, 'extfrag.raw.gz'); bounds = phase_bounds(run)
        if not os.path.exists(p) or not bounds: return None
        cnt = collections.defaultdict(collections.Counter)
        for line in gzip.open(p, 'rt', errors='replace'):
            if 'mm_page_alloc_extfrag' not in line: continue
            m = re.search(r'\s(\d+)\.\d+:\s+mm_page_alloc_extfrag', line)
            co = re.search(r'change_ownership=(\d)', line); fr = re.search(r'fragmenting=(\d)', line)
            am = re.search(r'alloc_migratetype=(\d)', line)
            if not (m and co and fr and am): continue
            t = int(m.group(1)); ph = 'p0'
            for b, name in bounds:
                if t >= b: ph = name.replace('phase ', 'p').replace('suite done', 'end')
            kind = ('claim' if co.group(1) == '1' else 'steal') + ('-partial' if fr.group(1) == '1' else '')
            cnt[ph][kind + (' by non-movable' if am.group(1) in ('0', '2', '3') else ' by movable')] += 1
        try: json.dump({ph: dict(c) for ph, c in cnt.items()}, open(cache, 'w'), indent=1)
        except Exception: pass
        return cnt
    ebp = [e for e in (events_by_phase(r) for r in runs) if e]
    if ebp:
        kinds = sorted({k for e in ebp for c in e.values() for k in c})
        out.append('')
        out.append('| extfrag events per phase (median per run) | ' + ' | '.join(kinds) + ' |')
        out.append('|---|' + '---|' * len(kinds))
        for ph in ['p0', 'p1', 'p2', 'p3', 'p4', 'p5', 'p6']:
            vals = [fmt(med([e.get(ph, {}).get(k, 0) for e in ebp]), 0) for k in kinds]
            if any(v not in ('0', '—') for v in vals):
                out.append(f'| {ph} | ' + ' | '.join(vals) + ' |')
    # workload sanity
    comp = []
    for r in runs:
        try:
            for line in open(os.path.join(r, 'suite.log')):
                if line.startswith('compiles:'):
                    comp.append(int(line.split()[1]))
        except Exception: pass
    if comp:
        out.append(f'\nworkload sanity: compiles in phase 2 median {fmt(med(comp),0)}')
print('\n'.join(out))
