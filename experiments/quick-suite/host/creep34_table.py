#!/usr/bin/env python3
"""Tables of findings/34 (the unsteered control under the long creep; the growing creep): guest/suite_wm34.sh or suite_wm24.sh output.
Usage: creep34_table.py RESULTS_DIR ARM[/runN]... [--volume | --opens | --levels | --thp] [--every N] [--boot B] [--rsv R]
  --volume (default): one row per hour — live residents, the live non-movable volume by page_owner (pages; whole pageblocks' worth =
            ceil(pages / 512)), its running peak, pageblocks holding a non-movable page (page_owner), the kernel's label count of
            non-movable blocks per ZONE_NORMAL region, regions tainted (page_owner), regions opened (claim_fresh, forced), and the
            volume term of the bound on that peak: ceil(peak / K) for K = 512 (a whole region) and K - r (its claimable capacity under
            a reserve of r blocks), and ceil(peak / r); walk misses, reserve misses at an open, breaches
  --opens : one row per sample interval in which claim_fresh rose — when, at how many residents and what volume, which region's label
            count left zero, how full the tainted regions were at the sample before
  --levels: the cost per tainted-region count: the samples grouped by the number of regions opened so far (intervals that contain an
            open are left out), per group the hours, residents, and per hour: kcompactd / kswapd CPU s, direct reclaim pages scanned,
            allocation stalls, direct compaction stalls and their success share, the mix's THP faults and fallback share, the probe's
            mean THP success, watermark blocks produced in tainted / clean regions, strict refusals
  --thp   : one row per hour for all the arms side by side — polluted pageblocks (page_owner, % of blocks), regions tainted, the mix's
            THP fallback share over the hour, the probe's THP success at the sample
The sample parser is host/thp24_table.py's (copied: that file runs on import)."""
import sys, os, re, glob, json, math
argv = sys.argv[1:]
def opt(name, default):
    if name in argv:
        i = argv.index(name); v = argv[i + 1]; del argv[i:i + 2]; return type(default)(v)
    return default
EVERY = opt('--every', 0); BOOT = opt('--boot', 2); RSV = opt('--rsv', 32)
MODE = next((m for m in ('opens', 'levels', 'thp') if '--' + m in argv), 'volume')
args = [a for a in argv if not a.startswith('--')]
root, arms = args[0], args[1:]
K = 512

def section(text, name):
    try: return text.split('## %s\n' % name, 1)[1].split('\n## ', 1)[0]
    except IndexError: return ''

def parse_sample(path):
    s = open(path, errors='replace').read()
    d = {'file': os.path.basename(path)}
    m = re.search(r'^### n=(\d+) t=(\d+) up=([\d.]+)', s, re.M)
    d['n'], d['t'], d['up'] = int(m.group(1)), int(m.group(2)), float(m.group(3))
    head = s.split('## buddyinfo', 1)[0]
    rows = re.findall(r'^\s*(\d+)\s+(\d+)\s+(\d+) \|\s+(\d+)\s+(\d+)', head, re.M)
    d['po_blocks'] = sum(int(r[4]) for r in rows); d['po_pages'] = sum(int(r[3]) for r in rows)
    d['regions_po'] = sum(1 for r in rows if int(r[3])); d['nregions'] = len(rows)
    d['po_region_pages'] = {int(r[0]): int(r[3]) for r in rows}; d['po_region_blocks'] = {int(r[0]): int(r[4]) for r in rows}
    st = {}
    steer = section(s, 'steer')
    for line in steer.splitlines():
        w = line.split()
        if len(w) == 2 and re.match(r'^[a-z_0-9]+$', w[0]):
            try: st[w[0]] = int(w[1])
            except ValueError: pass
    d['steer'] = st
    d['nm_blocks'] = {}   # zone -> (first_region, [label count per region])
    for m in re.finditer(r'^zone (\w+) node \d+ first_region (\d+) nregions \d+ nm_blocks: ([\d ]+)$', steer, re.M):
        d['nm_blocks'][m.group(1)] = (int(m.group(2)), [int(x) for x in m.group(3).split()])
    d['free_blocks'] = {}
    for m in re.finditer(r'^zone (\w+) region_free_blocks: (.*?) reserved_free', steer, re.M):
        d['free_blocks'][m.group(1)] = m.group(2).split()
    mi = {}
    for line in section(s, 'meminfo').splitlines():
        w = line.replace(':', '').split()
        if len(w) >= 2 and w[1].isdigit(): mi[w[0]] = int(w[1])
    d['mem'] = mi
    vm = {}
    for line in section(s, 'vmstat').splitlines():
        w = line.split()
        if len(w) == 2 and w[1].lstrip('-').isdigit(): vm[w[0]] = int(w[1])
    d['vm'] = vm
    kc = {}
    for m in re.finditer(r'^(kswapd0|kcompactd0) schedstat (\d+) (\d+) (\d+)', section(s, 'kcost'), re.M):
        kc[m.group(1)] = int(m.group(2)) / 1e9
    d['kcost'] = kc
    tp = {}
    sec = section(s, 'thp_probe')
    for m in re.finditer(r'(\w+)=(-?\d+)', sec): tp[m.group(1)] = int(m.group(2))
    m = re.search(r'(\{.*\})', sec)
    if m:
        try: tp['probe'] = json.loads(m.group(1))
        except Exception: pass
    d['thp'] = tp
    b2 = section(s, 'blocks2m').strip()
    try: d['blocks2m'] = json.loads(b2.splitlines()[0]) if b2 else {}
    except Exception: d['blocks2m'] = {}
    d['kpf_blocks'] = d['blocks2m'].get('HAS_UNMOVABLE'); d['blocks_total'] = d['blocks2m'].get('blocks') or 4096
    m = re.search(r'residents=(\d+) spawns=(\d+)', section(s, 'creep')); d['residents'], d['spawns'] = (int(m.group(1)), int(m.group(2))) if m else (None, None)
    return d

def runs_of(arm):
    if '/run' in arm:
        a, r = arm.split('/', 1); p = os.path.join(root, a, r)
        return [(a, p)] if os.path.isdir(p) else []
    return [(arm, p) for p in sorted(glob.glob(os.path.join(root, arm, 'run[0-9]*')))]

def samples(run):
    out = []
    for f in sorted(glob.glob(os.path.join(run, 'age', 'sample-*.txt'))):
        try: out.append(parse_sample(f))
        except Exception as e: print(f'<!-- {f}: {e} -->', file=sys.stderr)
    return out

def hourly(ss):
    if EVERY: return ss[::EVERY] + ([ss[-1]] if (len(ss) - 1) % EVERY else [])
    out = []
    if not ss: return out
    for h in range(0, int(round(ss[-1]['t'] / 3600)) + 1):
        best = min(ss, key=lambda d: abs(d['t'] - h * 3600))
        if abs(best['t'] - h * 3600) <= 1800 and (not out or best is not out[-1]): out.append(best)
    return out

def mix_thp(a, b):
    ta, tb = a['thp'], b['thp']
    if 'thp_alloc_after' in ta and 'thp_alloc_before' in tb:
        return tb['thp_alloc_before'] - ta['thp_alloc_after'], tb['thp_fallback_before'] - ta['thp_fallback_after']
    return b['vm'].get('thp_fault_alloc', 0) - a['vm'].get('thp_fault_alloc', 0), b['vm'].get('thp_fault_fallback', 0) - a['vm'].get('thp_fault_fallback', 0)

def pct(num, den, nd=2): return '—' if not den else f'{100.0 * num / den:.{nd}f}'
def g(d, k): return d.get(k, '—')
def normal_labels(d):
    z = d['nm_blocks'].get('Normal')
    return ' '.join(str(x) for x in z[1]) if z else '—'
def opened(d): return d['steer'].get('claim_fresh')

def volume(arm, run):
    ss = samples(run)
    if not ss: return
    print(f'\n#### `{arm}/{os.path.basename(run)}` — {len(ss)} samples, {ss[-1]["t"] / 3600:.1f} h of churn; boot = {BOOT} regions, K = {K}, r = {RSV}\n')
    print(f'| h | residents | live non-movable volume (page_owner): pages (blocks\' worth) ; peak blocks | polluted blocks (po) | label non-movable blocks per ZONE_NORMAL region | regions tainted (po) | regions opened: claim_fresh (forced) | ⌈peak/K⌉ ; ⌈peak/(K−r)⌉ ; ⌈peak/r⌉ | boot + ⌈peak/(K−r)⌉ | walk miss ; reserve miss ; breaches |')
    print('|---|---|---|---|---|---|---|---|---|---|')
    peak = 0; rows = hourly(ss); idx = {id(d): i for i, d in enumerate(ss)}
    for d in rows:
        peak = max(x['po_pages'] for x in ss[:idx[id(d)] + 1]); pb = math.ceil(peak / 512); st = d['steer']
        print(f"| {d['t'] / 3600:.0f} | {g(d, 'residents')} | {d['po_pages']} ({math.ceil(d['po_pages'] / 512)}) ; {pb} | {d['po_blocks']} | {normal_labels(d)} | {d['regions_po']} / {d['nregions']} | {g(st, 'claim_fresh')} ({g(st, 'claim_fresh_forced')}) | {math.ceil(pb / K)} ; {math.ceil(pb / (K - RSV))} ; {math.ceil(pb / RSV)} | {BOOT + math.ceil(pb / (K - RSV))} | {g(st, 'walk_miss')} ; {g(st, 'fresh_reserve_miss')} ; {g(st, 'mov_breach')} |")

def opens(arm, run):
    ss = samples(run)
    if not ss or opened(ss[0]) is None: return
    print(f'\n#### `{arm}/{os.path.basename(run)}` — the opens\n')
    print('| open # (cumulative claim_fresh) | between h | residents | live volume, pages (blocks\' worth) | region whose label count left zero | label counts per ZONE_NORMAL region before → after | free whole blocks per ZONE_NORMAL region before | fresh_reserve_ok / miss after |')
    print('|---|---|---|---|---|---|---|---|')
    for a, b in zip(ss, ss[1:]):
        if opened(b) > opened(a):
            za, zb = a['nm_blocks'].get('Normal'), b['nm_blocks'].get('Normal')
            new = [str(za[0] + i) for i, (x, y) in enumerate(zip(za[1], zb[1])) if x == 0 and y > 0] if za and zb else []
            print(f"| {opened(a) + 1}–{opened(b)} | {a['t'] / 3600:.2f}–{b['t'] / 3600:.2f} | {g(a, 'residents')} → {g(b, 'residents')} | {a['po_pages']} ({math.ceil(a['po_pages'] / 512)}) → {b['po_pages']} ({math.ceil(b['po_pages'] / 512)}) | {', '.join(new) or '—'} | {normal_labels(a)} → {normal_labels(b)} | {' '.join(a['free_blocks'].get('Normal', []))} | {g(b['steer'], 'fresh_reserve_ok')} / {g(b['steer'], 'fresh_reserve_miss')} |")

def levels(arm, run):
    ss = samples(run)
    if len(ss) < 2: return
    print(f'\n#### `{arm}/{os.path.basename(run)}` — cost per tainted-region count (boot = {BOOT})\n')
    print('| regions opened (tainted = boot + opened) | h from–to (hours counted) | residents | kcompactd CPU s/h | kswapd CPU s/h | direct reclaim, pages scanned /h | allocation stalls /h | direct compaction stalls /h (success %) | mix THP faults /h ; fallback share % | probe THP success, mean % (samples < 100 %) | wm blocks /h, tainted / clean | strict refusals /h |')
    print('|---|---|---|---|---|---|---|---|---|---|---|---|')
    groups = {}
    for a, b in zip(ss, ss[1:]):
        if opened(a) != opened(b): continue
        groups.setdefault(opened(a), []).append((a, b))
    for lvl in sorted(groups, key=lambda x: (x is None, x)):
        iv = groups[lvl]; hrs = sum(b['t'] - a['t'] for a, b in iv) / 3600.0
        def rate(fn): return sum(fn(b) - fn(a) for a, b in iv) / hrs
        def vmk(k): return lambda d: d['vm'].get(k, 0)
        def stk(k): return lambda d: d['steer'].get(k, 0)
        cs, cok = rate(vmk('compact_stall')), rate(vmk('compact_success'))
        al = sum(mix_thp(a, b)[0] for a, b in iv); fb = sum(mix_thp(a, b)[1] for a, b in iv)
        pr = [b['thp']['probe'].get('thp_success', 0) for a, b in iv if 'probe' in b['thp']]
        stalls = rate(lambda d: sum(v for k, v in d['vm'].items() if k.startswith('allocstall')))
        res = [b['residents'] for a, b in iv if b['residents'] is not None]
        lv = '—' if lvl is None else f'{lvl} ({BOOT + lvl})'
        wm = f"{rate(stk('wm_blocks_tainted')):.0f} / {rate(stk('wm_blocks_clean')):.0f}" if 'wm_runs' in iv[0][0]['steer'] else '—'
        ref = f"{rate(stk('mov_refused_strict')) / 1e6:.1f} M" if 'mov_refused_strict' in iv[0][0]['steer'] else '—'
        print(f"| {lv} | {iv[0][0]['t'] / 3600:.1f}–{iv[-1][1]['t'] / 3600:.1f} ({hrs:.1f}) | {min(res) if res else '—'}–{max(res) if res else '—'} | {rate(lambda d: d['kcost'].get('kcompactd0', 0)):.1f} | {rate(lambda d: d['kcost'].get('kswapd0', 0)):.1f} | {rate(vmk('pgscan_direct')) / 1e6:.2f} M | {stalls / 1e3:.1f} k | {cs / 1e3:.1f} k ({pct(cok, cs, 1)}) | {(al + fb) / hrs / 1e6:.2f} M ; {pct(fb, al + fb, 3)} | {100 * sum(pr) / len(pr) if pr else 0:.1f} ({sum(1 for x in pr if x < 0.999)} of {len(pr)}) | {wm} | {ref} |")

def thp(all_runs):
    data = [(a, r, samples(r)) for a, r in all_runs]; data = [x for x in data if x[2]]
    if not data: return
    print('\n| h | ' + ' | '.join(f'`{a}/{os.path.basename(r)}`: polluted blocks po (%) ; kpageflags ; regions tainted ; mix THP fallback % (attempts) ; probe %' for a, r, _ in data) + ' |')
    print('|---|' + '---|' * len(data))
    hs = [hourly(ss) for _, _, ss in data]
    for i in range(max(len(h) for h in hs)):
        cells = []
        for h in hs:
            if i >= len(h): cells.append('—'); continue
            d = h[i]; prev = h[i - 1] if i else None
            if prev: al, fb = mix_thp(prev, d); share = f'{pct(fb, al + fb, 3)} ({(al + fb) / 1e6:.2f} M)'
            else: share = '—'
            p = d['thp'].get('probe', {})
            cells.append(f"{d['po_blocks']} ({pct(d['po_blocks'], d['blocks_total'], 1)}) ; {d['kpf_blocks'] if d['kpf_blocks'] is not None else '—'} ; {d['regions_po']} ; {share} ; {100 * p.get('thp_success', 0):.0f}" if p else f"{d['po_blocks']} ; — ; {d['regions_po']} ; {share} ; —")
        print(f'| {i} | ' + ' | '.join(cells) + ' |')

allr = [x for arm in arms for x in runs_of(arm)]
if MODE == 'thp': thp(allr)
else:
    for a, run in allr: {'volume': volume, 'opens': opens, 'levels': levels}[MODE](a, run)
