#!/usr/bin/env python3
"""Time-series tables of the long-horizon THP-decay runs (findings/24): guest/suite_wm24.sh output (age/sample-NNN.txt).
Usage: thp24_table.py RESULTS_DIR ARM[/runN]... [--series | --cost | --csv | --creep] [--every N]
  --series (default): one row per hour (the sample nearest each hour mark; interval quantities are over the hour before it) —
            the mix's THP fault fallback share over the interval (probe faults excluded), the 128 x 2 MiB probe's THP success and
            fault p99, pageblocks holding a non-movable page by page_owner / by kpageflags (blockscan HAS_UNMOVABLE) / by
            region_taint's content view, as count and share of all blocks, regions tainted by page_owner, free order-9 + order-10
            Movable buddies (both zones) and the whole-zone order-9 / order-10 totals, fresh claims (forced) and breaches cumulative
  --cost  : one row per hour — direct compaction stalls and success share over the interval, direct reclaim pages, kcompactd and
            kswapd CPU seconds over the interval (schedstat) and cumulative, watermark passes and blocks, residents, PageTables /
            Slab unreclaimable / KernelStack MB, guest load average
  --csv   : every sample as CSV (for plots and for the separation horizon)
  --creep : the creep log — spawns, live residents per sample, the resident-held memory
  --every N : rows every N samples instead of per hour (--series / --cost)
Reads the same files as age_series.py / wm_table.py --series; runs are RESULTS_DIR/ARM/run*/ or ARM/runN."""
import sys, os, re, glob, json
args = [a for a in sys.argv[1:] if not a.startswith('--')]
MODE = 'cost' if '--cost' in sys.argv else 'csv' if '--csv' in sys.argv else 'creep' if '--creep' in sys.argv else 'series'
EVERY = None
if '--every' in sys.argv:
    EVERY = int(sys.argv[sys.argv.index('--every') + 1]); args = [a for a in args if a != str(EVERY)]
root, arms = args[0], args[1:]
MTS = ['Unmovable', 'Movable', 'Reclaimable', 'HighAtomic', 'CMA', 'Isolate']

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
    d['po_blocks'] = sum(int(r[4]) for r in rows); d['content_blocks'] = sum(int(r[1]) for r in rows)
    d['po_pages'] = sum(int(r[3]) for r in rows)
    d['regions_po'] = sum(1 for r in rows if int(r[3])); d['regions_content'] = sum(1 for r in rows if int(r[1]))
    d['per_region_po_blocks'] = {int(r[0]): int(r[4]) for r in rows}
    d['nregions'] = len(rows)
    bi = {}
    for m in re.finditer(r'^Node\s+\d+, zone\s+(\w+)\s+((?:\d+\s*)+)$', section(s, 'buddyinfo'), re.M):
        bi[m.group(1)] = [int(x) for x in m.group(2).split()]
    d['o9'] = sum(v[9] for v in bi.values() if len(v) > 10); d['o10'] = sum(v[10] for v in bi.values() if len(v) > 10)
    st = {}
    for line in section(s, 'steer').splitlines():
        w = line.split()
        if len(w) == 2 and re.match(r'^[a-z_]+$', w[0]):
            try: st[w[0]] = int(w[1])
            except ValueError: pass
    d['steer'] = st
    mi = {}
    for line in section(s, 'meminfo').splitlines():
        w = line.replace(':', '').split()
        if len(w) >= 2 and w[1].isdigit(): mi[w[0]] = int(w[1])   # kB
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
    pti = {}
    for m in re.finditer(r'^Node\s+\d+, zone\s+(\w+), type\s+(\w+)\s+((?:\d+\s*)+)$', section(s, 'pagetypeinfo'), re.M):
        pti[(m.group(1), m.group(2))] = [int(x) for x in m.group(3).split()]
    d['pti'] = pti
    d['free_mov_o9'] = sum(v[9] for (z, t), v in pti.items() if t == 'Movable' and len(v) > 10)
    d['free_mov_o10'] = sum(v[10] for (z, t), v in pti.items() if t == 'Movable' and len(v) > 10)
    d['free_unm_o9p'] = sum(v[9] + v[10] for (z, t), v in pti.items() if t in ('Unmovable', 'Reclaimable') and len(v) > 10)
    b2 = section(s, 'blocks2m').strip()
    try: d['blocks2m'] = json.loads(b2.splitlines()[0]) if b2 else {}
    except Exception: d['blocks2m'] = {}
    d['kpf_blocks'] = d['blocks2m'].get('HAS_UNMOVABLE'); d['blocks_total'] = d['blocks2m'].get('blocks') or 4096
    m = re.search(r'full avg10=([\d.]+) avg60=([\d.]+) avg300=([\d.]+)', section(s, 'psi')); d['psi_full300'] = float(m.group(3)) if m else None
    m = re.search(r'some avg10=([\d.]+) avg60=([\d.]+) avg300=([\d.]+)', section(s, 'psi')); d['psi_some300'] = float(m.group(3)) if m else None
    m = re.search(r'residents=(\d+) spawns=(\d+)', section(s, 'creep')); d['residents'], d['spawns'] = (int(m.group(1)), int(m.group(2))) if m else (None, None)
    m = re.search(r'^([\d.]+) ([\d.]+) ([\d.]+)', section(s, 'loadavg')); d['load'] = float(m.group(1)) if m else None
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
    """The sample nearest each hour mark (0, 1, 2, …), or every EVERY-th sample."""
    if EVERY: return ss[::EVERY] + ([ss[-1]] if (len(ss) - 1) % EVERY else [])
    if not ss: return []
    out, last_h = [], -1
    hmax = int(round(ss[-1]['t'] / 3600))
    for h in range(0, hmax + 1):
        best = min(ss, key=lambda d: abs(d['t'] - h * 3600))
        if abs(best['t'] - h * 3600) <= 1800 and (not out or best is not out[-1]): out.append(best)
    return out

def f(x, nd=0):
    if x is None: return '—'
    return f'{x:.{nd}f}' if nd else str(int(round(x)))
def pct(num, den, nd=2):
    return '—' if not den else f'{100.0 * num / den:.{nd}f}'
def mix_thp(a, b):
    """The mix's THP faults between sample a (its probe done) and sample b (before its probe)."""
    ta, tb = a['thp'], b['thp']
    if 'thp_alloc_after' in ta and 'thp_alloc_before' in tb:
        al = tb['thp_alloc_before'] - ta['thp_alloc_after']; fb = tb['thp_fallback_before'] - ta['thp_fallback_after']
    else:
        al = b['vm'].get('thp_fault_alloc', 0) - a['vm'].get('thp_fault_alloc', 0); fb = b['vm'].get('thp_fault_fallback', 0) - a['vm'].get('thp_fault_fallback', 0)
    return al, fb

def series(arm, run):
    ss = samples(run)
    if not ss: return
    hs = hourly(ss); tot = ss[0]['blocks_total']
    print(f'\n#### `{arm}/{os.path.basename(run)}` — {len(ss)} samples, {ss[-1]["t"] / 3600:.1f} h of churn, {tot} pageblocks\n')
    print('| h | THP fallback, mix: fallbacks / attempts (share %) | probe: THP success % ; fault p50 / p99 µs | polluted blocks: page_owner / kpageflags / content (% of blocks, po / kpf) | regions tainted (po) | free Movable o9 / o10 ; zone o9 / o10 ; non-movable o9+ | fresh claims (forced) ; breaches ; walk miss |')
    print('|---|---|---|---|---|---|---|')
    prev = None
    for d in hs:
        if prev is not None:
            al, fb = mix_thp(prev, d); thp = f'{fb} / {al + fb} ({pct(fb, al + fb)})'
        else: thp = '—'
        p = d['thp'].get('probe', {})
        probe = f"{f(100 * p.get('thp_success', 0), 1)} ; {f(p.get('fault_ns_p50', 0) / 1e3)} / {f(p.get('fault_ns_p99', 0) / 1e3)}" if p else '—'
        st = d['steer']
        claims = f"{st.get('claim_fresh', '—')} ({st.get('claim_fresh_forced', '—')}) ; {st.get('mov_breach', '—')} ; {st.get('walk_miss', '—')}"
        print(f"| {d['t'] / 3600:.0f} | {thp} | {probe} | {d['po_blocks']} / {f(d['kpf_blocks'])} / {d['content_blocks']} ({pct(d['po_blocks'], tot, 1)} / {pct(d['kpf_blocks'] or 0, tot, 1)}) | {d['regions_po']} / {d['nregions']} | {d['free_mov_o9']} / {d['free_mov_o10']} ; {d['o9']} / {d['o10']} ; {d['free_unm_o9p']} | {claims} |")
        prev = d

def cost(arm, run):
    ss = samples(run)
    if not ss: return
    hs = hourly(ss)
    print(f'\n#### `{arm}/{os.path.basename(run)}` — cost per hour\n')
    print('| h | direct compaction: stalls Δ (success %) ; cumulative stalls (success %) | direct reclaim pages Δ ; allocstall Δ | kcompactd CPU s Δ (cum) | kswapd CPU s Δ (cum) | wm runs Δ ; blocks tainted / clean Δ | residents ; PageTables / SUnreclaim / KernelStack MB | PSI some / full avg300 | load |')
    print('|---|---|---|---|---|---|---|---|---|')
    prev = None
    for d in hs:
        vm, mem, kc, st = d['vm'], d['mem'], d['kcost'], d['steer']
        def dv(k, p=prev): return (vm.get(k, 0) - p['vm'].get(k, 0)) if p else None
        if prev:
            cs, cok = dv('compact_stall'), dv('compact_success'); comp = f'{cs} ({pct(cok, cs, 1)})'
            rec = f"{dv('pgscan_direct')} ; {sum(dv(k) for k in vm if k.startswith('allocstall'))}"
            kcd = f"{f(kc.get('kcompactd0', 0) - prev['kcost'].get('kcompactd0', 0), 1)} ({f(kc.get('kcompactd0', 0), 1)})"
            ksw = f"{f(kc.get('kswapd0', 0) - prev['kcost'].get('kswapd0', 0), 1)} ({f(kc.get('kswapd0', 0), 1)})"
            wm = f"{st.get('wm_runs', 0) - prev['steer'].get('wm_runs', 0)} ; {st.get('wm_blocks_tainted', 0) - prev['steer'].get('wm_blocks_tainted', 0)} / {st.get('wm_blocks_clean', 0) - prev['steer'].get('wm_blocks_clean', 0)}" if 'wm_runs' in st else '—'
        else:
            comp = rec = kcd = ksw = wm = '—'
        cum = f"{vm.get('compact_stall', 0)} ({pct(vm.get('compact_success', 0), vm.get('compact_stall', 0), 1)})"
        res = f"{f(d['residents'])} ; {f(mem.get('PageTables', 0) / 1024)} / {f(mem.get('SUnreclaim', 0) / 1024)} / {f(mem.get('KernelStack', 0) / 1024)}"
        psi = f"{f(d['psi_some300'], 2)} / {f(d['psi_full300'], 2)}"
        print(f"| {d['t'] / 3600:.0f} | {comp} ; {cum} | {rec} | {kcd} | {ksw} | {wm} | {res} | {psi} | {f(d['load'], 1)} |")
        prev = d

def csv(arm, run):
    ss = samples(run)
    if not ss: return
    cols = ['arm', 'run', 'n', 't_s', 'hour', 'mix_thp_alloc_d', 'mix_thp_fallback_d', 'mix_fallback_share', 'probe_success', 'probe_p50_us', 'probe_p99_us',
            'po_blocks', 'kpf_blocks', 'content_blocks', 'blocks_total', 'regions_po', 'regions_content', 'free_mov_o9', 'free_mov_o10', 'o9', 'o10', 'free_unm_o9p',
            'claim_fresh', 'claim_fresh_forced', 'claim_tainted', 'mov_breach', 'walk_miss', 'compact_stall', 'compact_success', 'compact_fail', 'pgscan_direct', 'pgsteal_kswapd',
            'kcompactd_s', 'kswapd_s', 'wm_runs', 'wm_blocks_tainted', 'wm_blocks_clean', 'residents', 'spawns', 'pagetables_mb', 'sunreclaim_mb', 'kstack_mb', 'memfree_mb',
            'anonhuge_mb', 'psi_some300', 'psi_full300', 'load']
    print(','.join(cols))
    prev = None
    for d in ss:
        al, fb = mix_thp(prev, d) if prev else (None, None)
        p = d['thp'].get('probe', {}); st = d['steer']; vm = d['vm']; mem = d['mem']
        row = [arm, os.path.basename(run), d['n'], d['t'], f"{d['t'] / 3600:.2f}", al, fb, (f'{fb / (al + fb):.5f}' if al is not None and (al + fb) else ''),
               p.get('thp_success'), (p.get('fault_ns_p50') or 0) / 1e3, (p.get('fault_ns_p99') or 0) / 1e3,
               d['po_blocks'], d['kpf_blocks'], d['content_blocks'], d['blocks_total'], d['regions_po'], d['regions_content'], d['free_mov_o9'], d['free_mov_o10'], d['o9'], d['o10'], d['free_unm_o9p'],
               st.get('claim_fresh'), st.get('claim_fresh_forced'), st.get('claim_tainted'), st.get('mov_breach'), st.get('walk_miss'), vm.get('compact_stall'), vm.get('compact_success'), vm.get('compact_fail'),
               vm.get('pgscan_direct'), vm.get('pgsteal_kswapd'), f"{d['kcost'].get('kcompactd0', 0):.1f}", f"{d['kcost'].get('kswapd0', 0):.1f}", st.get('wm_runs'), st.get('wm_blocks_tainted'), st.get('wm_blocks_clean'),
               d['residents'], d['spawns'], mem.get('PageTables', 0) // 1024, mem.get('SUnreclaim', 0) // 1024, mem.get('KernelStack', 0) // 1024, mem.get('MemFree', 0) // 1024,
               mem.get('AnonHugePages', 0) // 1024, d['psi_some300'], d['psi_full300'], d['load']]
        print(','.join('' if x is None else str(x) for x in row))
        prev = d

def creep(arm, run):
    p = os.path.join(run, 'age', 'creep.log')
    if not os.path.exists(p): return
    sp = [l for l in open(p) if l.startswith('spawn')]
    ss = samples(run)
    print(f'\n#### `{arm}/{os.path.basename(run)}` — creep: {len(sp)} spawns\n')
    print('| h | residents alive | PageTables MB | SUnreclaim MB | KernelStack MB | open files |')
    print('|---|---|---|---|---|---|')
    for d in hourly(ss):
        s = open(os.path.join(run, 'age', d['file'])).read(); m = re.search(r'open_files=(\d+)', s)
        print(f"| {d['t'] / 3600:.0f} | {f(d['residents'])} | {f(d['mem'].get('PageTables', 0) / 1024)} | {f(d['mem'].get('SUnreclaim', 0) / 1024)} | {f(d['mem'].get('KernelStack', 0) / 1024)} | {m.group(1) if m else '—'} |")

for arm in arms:
    for a, run in runs_of(arm):
        {'series': series, 'cost': cost, 'csv': csv, 'creep': creep}[MODE](a, run)
