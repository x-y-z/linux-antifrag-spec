#!/usr/bin/env python3
"""Tables for findings/30 (redirect variants, the reserve as a fraction; steer16 / patch 16) and findings/31 (evacuation's scanner
and gate; steer17 / patch 17): the columns the older readers (rd26_table.py, evac_table.py, wm_table.py) do not have.
Usage: f30_table.py RESULTS_DIR ARM[/runN]... [--redirect | --evac | --series]
  --redirect : per run — effective r (and pct), the redirect variant's sysctls, regions opened (churn → end) and the minute of the
               first fresh claim, regions by label / page_owner and clean regions at the end, breaches, the strict refusals and what
               the redirect did with them (claim / steal / fail, held back by the relabel threshold / the boot confinement), the guard
               counters split (plain path / bulk continuation / redirected), R4 refusals (nm_refused_strict, nm_walk_refused), the
               boot region of ZONE_NORMAL (boot_nm, nm blocks and whole free blocks at pA-aged and at the end), the requester's bill
               over the churn (THP fallback share, pgsteal direct / kswapd, allocstall, compact stall / fail) and kcompactd / kswapd CPU
  --evac     : per run — the evacuation counters of patch 17 at the end of the churn: pfns scanned per page moved, passes / sweeps /
               stuck / deep, blocks walked / skipped free / skipped non-movable, pages migrated / failed and the failures by class
               (THP / anon / file with buffers / file / other), the gate's residue record (mixed_pages) and movable estimate of the
               tainted Normal region at pA-aged and at the end, the census residue of that region by class at the end
  --series   : per run — per phase-A sample: minute, claim_fresh, Normal free blocks per region, Normal boot region nm, redirect
               claim / steal / fail, relabel / bootrd held, guard plain / bulk, mixed_pages and mov_blocks of the tainted Normal
               region, evac migrated / scanned
Churn deltas are p0-boot → pA-aged; 'run' deltas p0-boot → p5-before (or the last snapshot present)."""
import json, sys, os, glob, re
args = [a for a in sys.argv[1:] if not a.startswith('--')]
root, arms = args[0], args[1:]
MODE = 'series' if '--series' in sys.argv else 'evac' if '--evac' in sys.argv else 'redirect'

def steer_section(text):
    d = {'nm': {}, 'boot': {}, 'free': {}, 'wm': {}, 'evac': {}}
    for line in text.splitlines():
        w = line.split()
        if not w: continue
        if len(w) == 2 and re.match(r'^[a-z_0-9]+$', w[0]):
            try: d[w[0]] = int(w[1])
            except ValueError: pass
        elif w[0] == 'zone' and 'nm_blocks:' in w: d['nm'][w[1]] = [int(x) for x in w[w.index('nm_blocks:') + 1:]]
        elif w[0] == 'zone' and w[2] == 'boot_nm:': d['boot'][w[1]] = [int(x) for x in w[3:]]
        elif w[0] == 'zone' and 'region_free_blocks:' in w: d['free'][w[1]] = w[w.index('region_free_blocks:') + 1:]
        elif w[0] == 'zone' and len(w) > 2 and w[2] == 'wm:':
            kv = w[3:]; d['wm'][w[1]] = {kv[i]: kv[i + 1] for i in range(0, len(kv) - 1, 2)}
        elif w[0] == 'zone' and len(w) > 2 and w[2] == 'evac:':
            e = {}; key = None
            for tok in w[3:]:
                if tok.endswith(':'): key = tok[:-1]; e[key] = []
                elif key: e[key].append(tok)
            d['evac'][w[1]] = e
        elif w[0] == 'zone' and 'index_check' in w: d.setdefault('index', []).append(w[1] + ':' + w[w.index('index_check') + 1])
        elif w[0] == 'steer_nonmovable':
            for k in ('reserve', 'wm_blocks', 'reserve_strict', 'redirect', 'wm_account', 'refuse_kswapd', 'r_relabel', 'redirect_boot', 'redirect_whole',
                      'reserve_pct', 'wm_pct', 'evacuate', 'evac_index'):
                m = re.search(r'\b%s (\d+)' % k, line); d[k] = int(m.group(1)) if m else 0
            m = re.search(r' strict (\d+)', line); d['strict'] = int(m.group(1)) if m else d['reserve_strict']
    return d

def section(text, name):
    try: return text.split('## %s\n' % name, 1)[1].split('\n## ', 1)[0]
    except IndexError: return ''
def snap_text(run, tag):
    p = os.path.join(run, 'snap', tag + '.txt'); return open(p).read() if os.path.exists(p) else None
def snap_steer(run, tag):
    s = snap_text(run, tag); return steer_section(section(s, 'steer')) if s and '## steer' in s else None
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
    return out if len(out) == 2 else None
def jload(p):
    try: return json.load(open(p))
    except Exception: return None
def fmt(x, nd=0, div=1):
    if x is None: return '—'
    if div != 1: x = x / div
    return f'{x:.{nd}f}' if isinstance(x, float) else str(x)
def pct(a, b): return '—' if a is None or not b else f'{100.0 * a / b:.2f} %'
def w(st, k, nd=0, div=1): return fmt(st.get(k), nd, div) if st and k in st else '—'
def label_tainted(d):
    if not d or not d['nm']: return None
    allr = [x for z in d['nm'].values() for x in z]; return sum(1 for x in allr if x), len(allr)
def nregions(run, tag):
    p = os.path.join(run, 'snap', tag + '.geom.txt')
    if os.path.exists(p):
        n = sum(int(m.group(2)) - int(m.group(1)) + 1 for m in re.finditer(r'first_region (\d+) last_region (\d+)', open(p).read()))
        if n: return n
    return 8
def po_regions(run, tag):
    t = jload(os.path.join(run, 'snap', tag + '.taint.json'))
    if not t: return None
    n = sum(1 for o in t if o['po_nm_pages']); return n, nregions(run, tag) - n
def free_blocks(tok):
    m = re.match(r'(\d+)([ctT])\[(\d+)\]', tok); return (int(m.group(1)), m.group(2), int(m.group(3))) if m else (None, '?', None)
def boot_region(st):
    """ZONE_NORMAL's boot-tainted region (the highest with boot_nm > 0, else the last): (index, boot_nm, nm, whole free, kind)."""
    nm = st['nm'].get('Normal'); fr = st['free'].get('Normal')
    if not nm: return None
    boot = st['boot'].get('Normal') or [0] * len(nm)
    idx = max([i for i, b in enumerate(boot) if b] or [len(nm) - 1])
    fb = free_blocks(fr[idx]) if fr and idx < len(fr) else (None, '?', None)
    return idx, boot[idx], nm[idx], fb[0], fb[1]
def first_open(run):
    """Minute of the first fresh claim in phase A (sampler), or None."""
    base = None
    for f in sorted(glob.glob(os.path.join(run, 'age', 'sample-*.txt'))):
        s = open(f).read(); t = int(re.search(r' t=(\d+)', s).group(1))
        st = steer_section(section(s, 'steer')) if '## steer\n' in s else {}
        c = st.get('claim_fresh')
        if c is None: continue
        if base is None: base = c
        if c > base: return t // 60
    return None
def rule(st):
    if not st or not st.get('reserve'): return 'control'
    r = f"r = {st['reserve']}" + (f" ({st['reserve_pct']} %)" if st.get('reserve_pct') else '')
    r += f", wm {st.get('wm_blocks', 0)} " + ('strict' if st.get('strict') else 'soft')
    extra = [k for k in ('redirect', 'wm_account') if st.get(k)]
    if st.get('redirect') and st.get('r_relabel'): extra.append(f"r_relabel {st['r_relabel']}")
    if st.get('redirect_boot'): extra.append('redirect_boot')
    if st.get('redirect_whole'): extra.append('redirect_whole')
    if st.get('evacuate'): extra.append(f"evacuate {st['evacuate']}" + (' + index' if st.get('evac_index') else ''))
    return r + (' + ' + ' + '.join(extra) if extra else '')
def end_tag(run):
    for t in ('p5-before', 'p4-cache', 'p3-net', 'p2-proc', 'p1-slab', 'pA-aged'):
        if snap_steer(run, t): return t
    return None

def header_redirect():
    print('| run | rule | fresh claims (forced): churn → end ; first open (min) | regions label / page_owner: churn → end ; clean (po) end | breaches | strict refusals (k) ; redirect claim / steal / fail (k) | held: relabel / bootrd / whole (k) | guard refusals: plain / bulk / redirected | R4: nm_refused_strict / nm_walk_refused | Normal boot region: boot_nm ; nm → ; whole free → (pA-aged → end) | THP churn: fallback / alloc (k) = share | pgsteal direct / kswapd churn (M) | allocstall run | compact stall / success / fail churn (k) | kswapd / kcompactd CPU s churn |')
    print('|---|' + '---|' * 14)
def row_redirect(arm, run):
    name = f'`{arm}/{os.path.basename(run)}`'
    sA = snap_steer(run, 'pA-aged'); endt = end_tag(run); sE = snap_steer(run, endt) if endt else None
    if not sA: print(f'| {name} | {rule(snap_steer(run, "p0-boot"))} | (churn not finished) |' + ' |' * 12); return
    if not sE: sE, endt = sA, 'pA-aged'
    def regs(st, tag):
        lt = label_tainted(st); po = po_regions(run, tag); return f"{lt[0] if lt else '—'} / {po[0] if po else '—'}"
    poE = po_regions(run, endt)
    fresh = f"{w(sA,'claim_fresh')} ({w(sA,'claim_fresh_forced')}) → {w(sE,'claim_fresh')} ({w(sE,'claim_fresh_forced')}) ; {fmt(first_open(run))}"
    rd = f"{w(sE,'mov_refused_strict',1,1000)} ; {w(sE,'mov_redirect_claim',1,1000)} / {w(sE,'mov_redirect_steal',1,1000)} / {w(sE,'mov_redirect_fail',1,1000)}"
    held = f"{w(sE,'mov_relabel_held',1,1000)} / {w(sE,'mov_bootrd_held',1,1000)} / {w(sE,'mov_whole_held',1,1000)}"
    guard = f"{w(sE,'mov_guard_refused')} / {w(sE,'mov_guard_bulk')} / {w(sE,'mov_redirect_guard')}"
    r4 = f"{w(sE,'nm_refused_strict')} / {w(sE,'nm_walk_refused')}"
    bA, bE = boot_region(sA), boot_region(sE)
    boot = f"{bA[1] if bA else '—'} ; {bA[2] if bA else '—'} → {bE[2] if bE else '—'} ; {bA[3] if bA else '—'}{bA[4] if bA else ''} → {bE[3] if bE else '—'}{bE[4] if bE else ''}"
    fb, al = delta(run, 'p0-boot', 'pA-aged', 'thp_fault_fallback'), delta(run, 'p0-boot', 'pA-aged', 'thp_fault_alloc')
    thp = f"{fmt(fb,1,1000)} / {fmt(al,0,1000)} = {pct(fb, (al or 0) + (fb or 0))}"
    steal = f"{fmt(delta(run,'p0-boot','pA-aged','pgsteal_direct'),1,1e6)} / {fmt(delta(run,'p0-boot','pA-aged','pgsteal_kswapd'),1,1e6)}"
    alloc = sum(vm(run, endt, k) or 0 for k in ('allocstall_normal', 'allocstall_dma', 'allocstall_movable', 'allocstall_device'))
    comp = f"{fmt(delta(run,'p0-boot','pA-aged','compact_stall'),1,1000)} / {fmt(delta(run,'p0-boot','pA-aged','compact_success'),1,1000)} / {fmt(delta(run,'p0-boot','pA-aged','compact_fail'),1,1000)}"
    c0, cA = kcost(run, 'p0-boot'), kcost(run, 'pA-aged')
    cpu = f"{cA['kswapd0']-c0['kswapd0']:.1f} / {cA['kcompactd0']-c0['kcompactd0']:.1f}" if c0 and cA else '—'
    print(f"| {name} | {rule(sA)} | {fresh} | {regs(sA,'pA-aged')} → {regs(sE,endt)} ; {poE[1] if poE else '—'} | {w(sE,'mov_breach')} | {rd} | {held} | {guard} | {r4} | {boot} | {thp} | {steal} | {alloc} | {comp} | {cpu} |")

def census_region(run, tag, region):
    j = jload(os.path.join(run, 'snap', tag + '.movable.json'))
    if not j: return None
    for o in (j if isinstance(j, list) else j.get('regions', [])):
        if int(o.get('region', -1)) == region: return o
    return None
def header_evac():
    print('| run | rule | pfns scanned / page moved (churn) | passes ; sweeps (stuck) ; deep | blocks walked / skipped free / skipped nm (k) | migrated / failed (k) ; failed by class THP / anon / filepriv / file / other (k) | blocks freed (inventory) ; target split ; no target | tainted Normal region: mov_blocks ; mixed_pages (pA-aged → end) | census residue of that region at the end: movable = thp / anon / filepriv / file ; free blocks | kcompactd CPU s churn ; µs per page moved |')
    print('|---|' + '---|' * 9)
def row_evac(arm, run):
    name = f'`{arm}/{os.path.basename(run)}`'
    sA = snap_steer(run, 'pA-aged'); endt = end_tag(run); sE = snap_steer(run, endt) if endt else None
    if not sA: print(f'| {name} | {rule(snap_steer(run, "p0-boot"))} | (churn not finished) |' + ' |' * 7); return
    if not sE: sE, endt = sA, 'pA-aged'
    sc, mig = sA.get('evac_migrate_scanned'), sA.get('evac_migrated')
    ppp = f"{sc / mig:.1f}" if sc and mig else '—'
    sw = f"{w(sA,'evac_passes')} ; {w(sA,'evac_sweeps')} ({w(sA,'evac_sweeps_stuck')}) ; {w(sA,'evac_deep_sweeps')}"
    blk = f"{w(sA,'evac_blocks_walked',1,1000)} / {w(sA,'evac_blocks_skipped_free',1,1000)} / {w(sA,'evac_blocks_skipped_nm',1,1000)}"
    fail = f"{w(sA,'evac_migrated',0,1000)} / {w(sA,'evac_failed',0,1000)} ; {w(sA,'evac_fail_thp',1,1000)} / {w(sA,'evac_fail_anon',1,1000)} / {w(sA,'evac_fail_filepriv',1,1000)} / {w(sA,'evac_fail_file',1,1000)} / {w(sA,'evac_fail_other',1,1000)}"
    inv = f"{w(sA,'evac_blocks_freed')} ; {w(sA,'evac_target_split')} ; {w(sA,'evac_no_target')}"
    b = boot_region(sA); idx = b[0] if b else None
    def gate(st):
        e = st['evac'].get('Normal') if st else None
        if not e or idx is None: return '—'
        mb = e.get('mov_blocks', []); mp = e.get('mixed_pages', [])
        return f"{mb[idx] if idx < len(mb) else '—'} ; {mp[idx] if idx < len(mp) else '—'}"
    first = st_first = sA['nm'].get('Normal')
    region_no = (4 + idx) if idx is not None else None   # ZONE_NORMAL starts at region 4 on the 8 GiB guest
    c = census_region(run, endt, region_no) if region_no is not None else None
    cen = (f"{c.get('movable')} = {c.get('thp')} / {c.get('anon')} / {c.get('filepriv')} / {c.get('file')} ; {c.get('free_blocks', c.get('free_pageblocks', '—'))}" if c else '—')
    c0, cA = kcost(run, 'p0-boot'), kcost(run, 'pA-aged')
    kc = cA['kcompactd0'] - c0['kcompactd0'] if c0 and cA else None
    cpu = f"{fmt(kc,1)} ; {fmt(kc * 1e6 / mig, 1) if kc is not None and mig else '—'}"
    print(f"| {name} | {rule(sA)} | {ppp} | {sw} | {blk} | {fail} | {inv} | {gate(sA)} → {gate(sE)} | {cen} | {cpu} |")

def series(arm, run):
    files = sorted(glob.glob(os.path.join(run, 'age', 'sample-*.txt')))
    if not files: return
    print(f'\n#### `{arm}/{os.path.basename(run)}` — {len(files)} samples\n')
    print('| t (min) | claim_fresh | Normal free blocks per region | boot region nm | redirect claim / steal / fail (k) | held relabel / bootrd / whole (k) | guard plain / bulk | strict refusals (k) | mov_blocks ; mixed_pages (tainted Normal) | evac migrated (k) / scanned (M) ; sweeps (stuck) |')
    print('|---|---|---|---|---|---|---|---|---|---|')
    for f in files:
        s = open(f).read(); t = int(re.search(r' t=(\d+)', s).group(1))
        st = steer_section(section(s, 'steer')) if '## steer\n' in s else {'nm': {}, 'boot': {}, 'free': {}, 'wm': {}, 'evac': {}}
        b = boot_region(st); e = st['evac'].get('Normal', {})
        idx = b[0] if b else None
        g = f"{e.get('mov_blocks', ['—'] * 8)[idx] if e and idx is not None else '—'} ; {e.get('mixed_pages', ['—'] * 8)[idx] if e and idx is not None and 'mixed_pages' in e else '—'}"
        print('| %d | %s | `%s` | %s | %s / %s / %s | %s / %s / %s | %s / %s | %s | %s | %s / %s ; %s (%s) |' % (
            t // 60, w(st, 'claim_fresh'), ' '.join(x for x in st['free'].get('Normal', ['—']) if re.match(r'\d+[ctT]\[', x)),
            b[2] if b else '—', w(st, 'mov_redirect_claim', 1, 1000), w(st, 'mov_redirect_steal', 1, 1000), w(st, 'mov_redirect_fail', 1, 1000),
            w(st, 'mov_relabel_held', 1, 1000), w(st, 'mov_bootrd_held', 1, 1000), w(st, 'mov_whole_held', 1, 1000), w(st, 'mov_guard_refused'), w(st, 'mov_guard_bulk'),
            w(st, 'mov_refused_strict', 1, 1000), g, w(st, 'evac_migrated', 0, 1000), w(st, 'evac_migrate_scanned', 2, 1e6),
            w(st, 'evac_sweeps'), w(st, 'evac_sweeps_stuck')))

if MODE == 'redirect': header_redirect()
if MODE == 'evac': header_evac()
for arm in arms:
    if '/' in arm:
        a, r = arm.split('/', 1); runs = [os.path.join(root, a, r)]
    else:
        a = arm; runs = sorted(glob.glob(os.path.join(root, arm, 'run[0-9]*')))
    for run in runs:
        if os.path.isdir(run):
            {'redirect': row_redirect, 'evac': row_evac, 'series': series}[MODE](a, run)
