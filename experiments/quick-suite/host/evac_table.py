#!/usr/bin/env python3
"""Tables for the evacuation runs (findings/23): guest/suite_wm23.sh output (and suite_wm.sh runs, whose evac columns read —).
Usage: evac_table.py RESULTS_DIR ARM[/runN]... [--main|--evac|--series|--census]
  --main   : per run — rule, fresh claims (forced) churn → end, regions label / page_owner after churn → end, clean regions at the
             end, breaches / soft fallbacks / strict refusals, movable pages inside the tainted regions by the census (first sample,
             last sample, end of run; Normal zone; with the THP / anon / file-with-buffers / file split of the last sample), whole
             free blocks of the tainted Normal region at the last sample, THP fallback share in the churn, direct reclaim and
             allocation stalls in the churn, kswapd / kcompactd CPU seconds in the churn
  --evac   : per run — the evac_* counters at the end of the churn and the end of the run, wm passes and blocks, kcompactd CPU per
             block (wm + evac) and per evacuated page
  --series : per run — one row per phase-A sample: movable pages in tainted Normal regions (and THP / filepriv part), region-8 whole
             free blocks and mov_blocks estimate, evac migrated / blocks freed / sweeps / stuck, strict refusals, claims, kcompactd s
  --census : per run — the end-of-run census per region (free blocks, movable, thp, anon, filepriv, file, other) with the taint
ARM may be given as arm/runN to select one run (the batch control is a numbered run of an older arm)."""
import json, sys, os, glob, re
args = [a for a in sys.argv[1:] if not a.startswith('--')]
root, arms = args[0], args[1:]
MODE = 'series' if '--series' in sys.argv else 'evac' if '--evac' in sys.argv else 'census' if '--census' in sys.argv else 'main'

def steer_section(text):
    d = {'nm': {}, 'free': {}, 'wm': {}, 'evac': {}}
    for line in text.splitlines():
        w = line.split()
        if not w: continue
        if len(w) == 2 and re.match(r'^[a-z_0-9]+$', w[0]):
            try: d[w[0]] = int(w[1])
            except ValueError: pass
        elif w[0] == 'zone' and 'nm_blocks:' in w: d['nm'][w[1]] = [int(x) for x in w[w.index('nm_blocks:') + 1:]]
        elif w[0] == 'zone' and 'region_free_blocks:' in w: d['free'][w[1]] = w[w.index('region_free_blocks:') + 1:]
        elif w[0] == 'zone' and len(w) > 2 and w[2] == 'wm:':
            kv = w[3:]; d['wm'][w[1]] = {kv[i]: kv[i + 1] for i in range(0, len(kv) - 1, 2)}
        elif w[0] == 'zone' and len(w) > 2 and w[2] == 'evac:':
            e = {}; key = None
            for tok in w[3:]:
                if tok.endswith(':'): key = tok[:-1]; e[key] = []
                elif key: e[key].append(tok)
            flat = w[3:w.index('mov_blocks:')] if 'mov_blocks:' in w else w[3:]
            e.update({flat[i]: flat[i + 1] for i in range(0, len(flat) - 1, 2)})
            if 'resist_blocks' in w: e['resist_blocks'] = w[w.index('resist_blocks') + 1]
            d['evac'][w[1]] = e
        elif w[0] == 'steer_nonmovable':
            for k in ('reserve', 'wm_blocks', 'reserve_strict', 'evacuate'):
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

def delta(run, a, b, key):
    x, y = vm(run, a, key), vm(run, b, key)
    return None if x is None or y is None else y - x

def kcost(run, tag):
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

def fmt(x, nd=0, div=1):
    if x is None: return '—'
    if div != 1: x = x / div
    if isinstance(x, float): return f'{x:.{nd}f}'
    return str(x)

def rule(run):
    sA = snap_steer(run, 'pA-aged') or snap_steer(run, 'p0-boot') or {}
    if not sA.get('reserve'): return 'control (patches 1–4)'
    r = f"r = {sA['reserve']}"
    strict = sA.get('strict') or sA.get('reserve_strict'); wm = sA.get('wm_blocks', 0)
    if wm: r += f", wm {wm} " + ('strict' if strict else 'soft')
    elif strict: r += ', strict (patch 9)'
    else: r += ', escape'
    if sA.get('evacuate'): r += f", evac {sA['evacuate']}"
    return r

# ---- the census: movable pages inside the tainted regions ----
def tainted_regions(st):
    """Absolute region numbers that the label view calls tainted, from a steer section; Normal only when normal=True."""
    out = {}
    for zone, nm in st['nm'].items():
        first = {'DMA': 1, 'Normal': 4}.get(zone, 1)
        out[zone] = [first + i for i, x in enumerate(nm) if x]
    return out

def parse_census(text):
    """The '## movable' table of a sample (region_movable23.py or region_movable.py) -> {region: dict}."""
    rows = {}
    hdr = None
    for line in text.splitlines():
        w = line.split()
        if not w: continue
        if w[0] == 'region': hdr = [h for h in w if h != '(blocks)']; continue
        if hdr and re.match(r'^\d+$', w[0]):
            vals = [x for x in w if not x.startswith('(')]
            try: rows[int(vals[0])] = dict(zip(hdr[1:], map(int, vals[1:])))
            except ValueError: pass
    return rows

def sample_files(run): return sorted(glob.glob(os.path.join(run, 'age', 'sample-*.txt')))

def sample(f):
    s = open(f).read()
    st = steer_section(section(s, 'steer')) if '## steer\n' in s else None
    cen = parse_census(section(s, 'movable')) if '## movable\n' in s else {}
    t = int(re.search(r' t=(\d+)', s).group(1))
    kc = {m.group(1): int(m.group(2)) / 1e9 for m in re.finditer(r'(kswapd0|kcompactd0) schedstat (\d+)', s)}
    def vmv(k):
        m = re.search(r'^%s (\d+)' % k, s, re.M); return int(m.group(1)) if m else None
    return {'t': t, 'st': st, 'cen': cen, 'kc': kc, 'vm': vmv}

def mov_in_tainted(sm, zone='Normal'):
    if not sm['st'] or not sm['cen']: return None
    regs = tainted_regions(sm['st']).get(zone, [])
    agg = {'movable': 0, 'thp': 0, 'anon': 0, 'filepriv': 0, 'file': 0, 'free_blocks': 0, 'n': len(regs)}
    for r in regs:
        c = sm['cen'].get(r, {})
        for k in agg:
            if k != 'n': agg[k] += c.get(k, 0)
    return agg

def snap_census(run, tag):
    """End-of-run census from snap/<tag>.movable.json + taint from the snapshot's steer section."""
    cen = jload(os.path.join(run, 'snap', tag + '.movable.json')); st = snap_steer(run, tag)
    if not cen or not st: return None
    cen = {o['region']: o for o in cen}
    return mov_in_tainted({'st': st, 'cen': cen})

def region8_blocks(st):
    """Whole free blocks of the tainted Normal region(s) from region_free_blocks (first tainted Normal region, usually 8)."""
    if not st or 'Normal' not in st['free']: return None
    out = []
    for i, x in enumerate(st['free']['Normal']):
        m = re.match(r'(\d+)([ctT])\[(\d+)\]', x)
        if m and m.group(2) != 'c': out.append(f"{m.group(1)}{m.group(2)}[{m.group(3)}]")
    return ' '.join(out) or '—'

def header_main():
    print('| run | rule | fresh claims (forced): churn → end | regions label / page_owner: after churn → end, of 8 | clean regions (page_owner), end | breaches ; soft fallbacks ; strict refusals (k), end | movable pages in tainted Normal regions, census (k): first sample → last sample → end of run | of the last sample: THP / anon / file+buffers / file (k) | tainted Normal region whole free blocks [free in blocks], last sample | THP fallback / attempts churn (%) | pgsteal direct / kswapd churn (M) ; allocstall churn (k) | kswapd / kcompactd CPU s churn |')
    print('|---|' + '---|' * 11)

def row_main(arm, run):
    name = f'`{arm}/{os.path.basename(run)}`'
    sA = snap_steer(run, 'pA-aged'); sE = snap_steer(run, 'p5-before')
    if not sA: print(f'| {name} | {rule(run)} | (churn not finished) |' + ' |' * 9); return
    end = 'p5-before' if sE else 'pA-aged'; sE = sE or sA
    def regs(st, tag):
        lt = label_tainted(st); po = po_regions(run, tag)
        return f"{lt[0] if lt else '—'} / {po[0] if po else '—'}"
    fresh = f"{sA.get('claim_fresh','—')} ({sA.get('claim_fresh_forced','—')}) → {sE.get('claim_fresh','—')} ({sE.get('claim_fresh_forced','—')})"
    poE = po_regions(run, end)
    br = f"{sE.get('mov_breach','—')} ; {sE.get('wm_soft_fallback','—')} ; {fmt(sE.get('mov_refused_strict'), 1, 1000) if 'mov_refused_strict' in sE else '—'}"
    sf = sample_files(run)
    s0 = sample(sf[0]) if sf else None; s1 = sample(sf[-1]) if sf else None
    m0 = mov_in_tainted(s0) if s0 else None; m1 = mov_in_tainted(s1) if s1 else None; mE = snap_census(run, end)
    census = ' → '.join(fmt(m['movable'], 1, 1000) if m else '—' for m in (m0, m1, mE))
    split = f"{fmt(m1['thp'],1,1000)} / {fmt(m1['anon'],1,1000)} / {fmt(m1['filepriv'],1,1000)} / {fmt(m1['file'],1,1000)}" if m1 and ('thp' in (s1['cen'].get(8) or {})) else '—'
    r8 = region8_blocks(s1['st']) if s1 else '—'
    fb, al = delta(run, 'p0-boot', 'pA-aged', 'thp_fault_fallback'), delta(run, 'p0-boot', 'pA-aged', 'thp_fault_alloc')
    thp = f"{fmt(fb,1,1000)} / {fmt((fb or 0)+(al or 0),0,1000)} ({100*fb/((fb+al) or 1):.2f} %)" if fb is not None and al is not None else '—'
    a0 = sum(vm(run, 'p0-boot', k) or 0 for k in ('allocstall_normal', 'allocstall_dma', 'allocstall_movable', 'allocstall_device'))
    aA = sum(vm(run, 'pA-aged', k) or 0 for k in ('allocstall_normal', 'allocstall_dma', 'allocstall_movable', 'allocstall_device'))
    steal = f"{fmt(delta(run,'p0-boot','pA-aged','pgsteal_direct'),2,1e6)} / {fmt(delta(run,'p0-boot','pA-aged','pgsteal_kswapd'),1,1e6)} ; {fmt(aA-a0,1,1000)}"
    c0, cA = kcost(run, 'p0-boot'), kcost(run, 'pA-aged')
    cpu = f"{cA['kswapd0']-c0['kswapd0']:.1f} / {cA['kcompactd0']-c0['kcompactd0']:.1f}" if c0 and cA else '—'
    print(f"| {name} | {rule(run)} | {fresh} | {regs(sA,'pA-aged')} → {regs(sE,end)} | {poE[1] if poE else '—'} | {br} | {census} | {split} | `{r8}` | {thp} | {steal} | {cpu} |")

EV = ['evac_passes', 'evac_sweeps', 'evac_sweeps_stuck', 'evac_isolated', 'evac_migrated', 'evac_failed', 'evac_blocks_freed',
      'evac_noprogress', 'evac_no_target', 'evac_target_exhausted', 'evac_target_split', 'evac_target_tainted', 'evac_target_refused',
      'evac_resist_marked', 'evac_resist_skipped', 'evac_pick_clean', 'evac_pick_clean_defer', 'evac_pick_clean_miss']

def header_evac():
    print('| run | rule | passes ; sweeps (stuck) | isolated / migrated / failed pages (k), churn → run | blocks freed (source whole-block delta), churn → run | no-progress ; no-target ; target exhausted ; target split ; target tainted | targets refused in tainted regions (k) | resist marked / skipped | pick clean / defer / miss (k) | wm passes ; blocks tainted / clean, churn | kcompactd CPU s churn ; per block (wm + evac) ms ; per evacuated page µs | pgmigrate_success churn (k) ; thp_migration_success |')
    print('|---|' + '---|' * 11)

def row_evac(arm, run):
    name = f'`{arm}/{os.path.basename(run)}`'
    sA = snap_steer(run, 'pA-aged'); sE = snap_steer(run, 'p5-before') or sA
    if not sA: print(f'| {name} | {rule(run)} | (churn not finished) |' + ' |' * 9); return
    if 'evac_passes' not in sA: print(f'| {name} | {rule(run)} | — (no evac counters on this kernel) |' + ' |' * 9); return
    def g(st, k): return st.get(k, 0)
    c0, cA = kcost(run, 'p0-boot'), kcost(run, 'pA-aged')
    kc = cA['kcompactd0'] - c0['kcompactd0'] if c0 and cA else None
    blocks = g(sA, 'wm_blocks_tainted') + g(sA, 'wm_blocks_clean') + g(sA, 'evac_blocks_freed')
    perblk = f"{1000*kc/blocks:.1f}" if kc and blocks else '—'
    perpg = f"{1e6*kc/g(sA,'evac_migrated'):.1f}" if kc and g(sA, 'evac_migrated') else '—'
    print(f"| {name} | {rule(run)} | {g(sA,'evac_passes')} ; {g(sA,'evac_sweeps')} ({g(sA,'evac_sweeps_stuck')}) | "
          f"{fmt(g(sA,'evac_isolated'),1,1000)} / {fmt(g(sA,'evac_migrated'),1,1000)} / {fmt(g(sA,'evac_failed'),1,1000)} → {fmt(g(sE,'evac_isolated'),1,1000)} / {fmt(g(sE,'evac_migrated'),1,1000)} / {fmt(g(sE,'evac_failed'),1,1000)} | "
          f"{g(sA,'evac_blocks_freed')} → {g(sE,'evac_blocks_freed')} | {g(sA,'evac_noprogress')} ; {g(sA,'evac_no_target')} ; {g(sA,'evac_target_exhausted')} ; {g(sA,'evac_target_split')} ; {g(sA,'evac_target_tainted')} | "
          f"{fmt(g(sA,'evac_target_refused'),1,1000)} | {g(sA,'evac_resist_marked')} / {g(sA,'evac_resist_skipped')} | "
          f"{fmt(g(sA,'evac_pick_clean'),1,1000)} / {fmt(g(sA,'evac_pick_clean_defer'),1,1000)} / {fmt(g(sA,'evac_pick_clean_miss'),1,1000)} | "
          f"{g(sA,'wm_runs')} ; {g(sA,'wm_blocks_tainted')} / {g(sA,'wm_blocks_clean')} | {fmt(kc,1)} ; {perblk} ; {perpg} | "
          f"{fmt(delta(run,'p0-boot','pA-aged','pgmigrate_success'),0,1000)} ; {fmt(delta(run,'p0-boot','pA-aged','thp_migration_success'))} |")

def series(arm, run):
    sf = sample_files(run)
    if not sf: return
    print(f'\n#### `{arm}/{os.path.basename(run)}` — {rule(run)} — {len(sf)} samples\n')
    print('| t (min) | MemFree MB | movable pages in tainted Normal regions (k): all / THP / file+buffers | tainted Normal region: whole free blocks [free] ; mov_blocks est. ; resist | evac migrated (k) ; blocks freed ; sweeps (stuck) ; no-target | pick clean / defer / miss (k) | strict refusals (k) ; soft fallbacks ; breaches | claims tainted / fresh (forced) | THP fallback / alloc (k) | kswapd / kcompactd CPU s |')
    print('|---|' + '---|' * 9)
    for f in sf:
        sm = sample(f); st = sm['st'] or {'nm': {}, 'free': {}, 'wm': {}, 'evac': {}}
        mf = sm['vm']('MemFree') ; m = mov_in_tainted(sm) if sm['st'] else None
        mfm = re.search(r'MemFree:\s+(\d+)', open(f).read())
        ev = st['evac'].get('Normal', {})
        regs = tainted_regions(st).get('Normal', [])
        movb = ' '.join(ev.get('mov_blocks', [])[r - 4] for r in regs if 'mov_blocks' in ev and r - 4 < len(ev['mov_blocks'])) if ev else '—'
        print('| %d | %s | %s / %s / %s | `%s` ; %s ; %s | %s ; %s ; %s (%s) ; %s | %s / %s / %s | %s ; %s ; %s | %s / %s (%s) | %s / %s | %s |' % (
            sm['t'] // 60, int(mfm.group(1)) // 1024 if mfm else '?',
            fmt(m['movable'], 1, 1000) if m else '—', fmt(m['thp'], 1, 1000) if m else '—', fmt(m['filepriv'], 1, 1000) if m else '—',
            region8_blocks(st), movb, ev.get('resist_blocks', '—'),
            fmt(st.get('evac_migrated'), 1, 1000) if 'evac_migrated' in st else '—', st.get('evac_blocks_freed', '—'), st.get('evac_sweeps', '—'), st.get('evac_sweeps_stuck', '—'), st.get('evac_no_target', '—'),
            fmt(st.get('evac_pick_clean'), 1, 1000) if 'evac_pick_clean' in st else '—', fmt(st.get('evac_pick_clean_defer'), 1, 1000) if 'evac_pick_clean_defer' in st else '—', fmt(st.get('evac_pick_clean_miss'), 1, 1000) if 'evac_pick_clean_miss' in st else '—',
            fmt(st.get('mov_refused_strict'), 1, 1000) if 'mov_refused_strict' in st else '—', st.get('wm_soft_fallback', '—'), st.get('mov_breach', '—'),
            st.get('claim_tainted', '—'), st.get('claim_fresh', '—'), st.get('claim_fresh_forced', '—'),
            fmt(sm['vm']('thp_fault_fallback'), 1, 1000), fmt(sm['vm']('thp_fault_alloc'), 0, 1000),
            f"{sm['kc']['kswapd0']:.1f} / {sm['kc']['kcompactd0']:.1f}" if sm['kc'] else '—'))

def census(arm, run):
    for tag in ('pA-aged', 'p5-after-compact'):
        cen = jload(os.path.join(run, 'snap', tag + '.movable.json')); st = snap_steer(run, tag)
        if not cen or not st: continue
        tr = set(x for v in tainted_regions(st).values() for x in v)
        print(f'\n#### `{arm}/{os.path.basename(run)}` — {tag}\n')
        print('| region | tainted (label) | free blocks | free | movable | thp | anon | file+buffers | file | other | reserved |')
        print('|---|' + '---|' * 10)
        for o in cen:
            print(f"| {o['region']} | {'yes' if o['region'] in tr else ''} | {o['free_blocks']} | {o['free']} | {o['movable']} | {o.get('thp','—')} | {o.get('anon','—')} | {o.get('filepriv','—')} | {o.get('file','—')} | {o['other']} | {o['reserved']} |")

if MODE == 'main': header_main()
if MODE == 'evac': header_evac()
for spec in arms:
    arm, _, one = spec.partition('/')
    runs = [os.path.join(root, arm, one)] if one else sorted(glob.glob(os.path.join(root, arm, 'run[0-9]*')))
    for run in runs:
        if not os.path.isdir(run): continue
        {'main': row_main, 'evac': row_evac, 'series': series, 'census': census}[MODE](arm, run)
