#!/usr/bin/env python3
"""Tables for the peak study (findings/22) from results/<arm>/run<N>/{census.jsonl,samples.jsonl,env.txt}.
Usage: peak_table.py RESULTS ARM.. [--summary] [--classes] [--series] [--xcheck] [--bound] [--regions] [--all]
  summary  boot / steady / peak live non-movable pages per run (page_owner census), as a fraction of RAM, with and without the
           page_owner observer; reclaimable-slab share of the peak; the kernel's own sum at the peak sample
  classes  composition by class at the peak census and at the steady level (pages and % of the non-movable total)
  series   one row per census: uptime, tag, nm pages, blocks, regions, top classes
  xcheck   page_owner census vs /proc/meminfo classes at every census: slab, page tables, kernel stacks, percpu, vmalloc
  bound    ceil(peak/K) with K = 512 whole pageblocks per 1 GiB region and ceil(peak/r) with r = 32, against the measured regions
           and blocks with non-movable pages at the peak (scatter = blocks / ideal blocks)
  regions  regions with non-movable pages over time (and the steer counters when present)
Steady = median of the 'load' censuses in the second half of the load window; peak = the maximum census (observer excluded or not,
see columns).  RAM = MemTotal of the first sample."""
import sys, os, json, glob, math, statistics, collections
args = [a for a in sys.argv[1:] if not a.startswith('--')]; opts = [a[2:] for a in sys.argv[1:] if a.startswith('--')]
if not args: print(__doc__); sys.exit(1)
RES = args[0]; ARMS = args[1:]
if 'all' in opts or not opts: opts = ['summary', 'classes', 'bound', 'xcheck', 'series', 'regions']
PB = 512; K = 512; R = 32
OBS = 'page_owner-observer'
def pages_mb(p): return p * 4 / 1024
def load_run(path):
    env = {}
    for line in open(os.path.join(path, 'env.txt')):
        for kv in line.split():
            if '=' in kv:
                k, v = kv.split('=', 1); env.setdefault(k, v)
    cens = [json.loads(l) for l in open(os.path.join(path, 'census.jsonl')) if l.strip()]
    samples = [json.loads(l) for l in open(os.path.join(path, 'samples.jsonl')) if l.strip()] if os.path.exists(os.path.join(path, 'samples.jsonl')) else []
    for c in cens: c['nm_excl'] = c['nm_pages'] - c['by_class'].get(OBS, {}).get('pages', 0)
    return env, cens, samples
def nearest_sample(samples, t):
    if not samples: return None
    return min(samples, key=lambda s: abs(s['t'] - t))
def kernel_sum(s):
    """the kernel's own accounting of non-movable memory, in pages: slab + page tables (user and secondary) + kernel stacks + percpu
    + (VmallocUsed - KernelStack: vmalloc pages other than stacks; VmallocUsed counts mapped vmalloc pages); meminfo is in kB"""
    m = s['mem']
    vm_other = max(0, m.get('VmallocUsed', 0) - m.get('KernelStack', 0))
    parts = {'slab': m['Slab'], 'sreclaimable': m['SReclaimable'], 'pagetables': m['PageTables'] + m.get('SecPageTables', 0), 'kstack': m['KernelStack'],
             'percpu': m.get('Percpu', 0), 'vmalloc_other': vm_other}
    return {k: v // 4 for k, v in parts.items()}, (m['Slab'] + m['PageTables'] + m.get('SecPageTables', 0) + m['KernelStack'] + m.get('Percpu', 0) + vm_other) // 4
def steady_set(env, cens):
    t0, t1 = float(env.get('load_start_up', 0)), float(env.get('load_end_up', 1e12))
    mid = t0 + (t1 - t0) / 2
    s = [c for c in cens if c['tag'] == 'load' and c['uptime'] >= mid]
    return s or [c for c in cens if c['tag'] == 'load'] or cens
def fmt(n): return f'{n:,}'
def md(rows, hdr):
    print('| ' + ' | '.join(hdr) + ' |'); print('|' + '---|' * len(hdr))
    for r in rows: print('| ' + ' | '.join(str(x) for x in r) + ' |')
    print()
runs = []
for arm in ARMS:
    for p in sorted(glob.glob(os.path.join(RES, arm, 'run*'))) or ([os.path.join(RES, arm)] if os.path.exists(os.path.join(RES, arm, 'census.jsonl')) else []):
        if os.path.exists(os.path.join(p, 'census.jsonl')): runs.append((arm, os.path.basename(p), p))
if 'summary' in opts:
    print('### Live non-movable pages per run (page_owner census; pages of 4 KiB; "excl." = without the page_owner stack depot)\n')
    rows = []
    for arm, run, p in runs:
        env, cens, samples = load_run(p)
        ram = samples[0]['mem']['MemTotal'] // 4 if samples else 0
        boot = next((c for c in cens if c['tag'] == 'boot'), cens[0]); peak = max(cens, key=lambda c: c['nm_excl']); st = steady_set(env, cens)
        steady = int(statistics.median(c["nm_excl"] for c in st)); steady_all = int(statistics.median(c["nm_pages"] for c in st))
        end = next((c for c in cens if c['tag'] == 'end'), None); dropped = next((c for c in cens if c['tag'] == 'dropped'), None)
        recl = peak['by_class'].get('slab-reclaimable', {}).get('pages', 0); bdev = peak['by_class'].get('bdev-cache', {}).get('pages', 0)
        ks = nearest_sample(samples, peak['t']); ksum = kernel_sum(ks)[1] if ks else 0
        rows.append([f'`{arm}`/{run}', fmt(ram), fmt(boot['nm_pages']), fmt(boot['nm_excl']), f"{fmt(steady)} ({fmt(steady_all)})",
                     f"{fmt(peak['nm_excl'])} ({fmt(peak['nm_pages'])})", f"{peak['tag']} n={peak['n']} up={int(peak['uptime'])}",
                     f"{100*peak['nm_excl']/ram:.2f} %" if ram else '', f"{pages_mb(peak['nm_excl']):.0f} MB",
                     f"{100*recl/peak['nm_excl']:.0f} % / {100*(recl+bdev)/peak['nm_excl']:.0f} %",
                     fmt(end['nm_excl']) if end else '', fmt(dropped['nm_excl']) if dropped else '', fmt(ksum), fmt(peak['nm_regions']), fmt(peak['nm_blocks'])])
    md(rows, ['run', 'RAM pages', 'boot nm', 'boot excl.', 'steady excl. (all)', 'peak excl. (all)', 'peak census', 'peak / RAM', 'peak MB', 'recl. slab / + bdev cache share of peak',
              'end (idle) excl.', 'after drop_caches excl.', 'kernel sum at peak', 'regions at peak', 'blocks at peak'])
if 'classes' in opts:
    print('### Composition by class at the peak census and at the steady level (pages; % of the non-movable total excl. observer)\n')
    for arm, run, p in runs:
        env, cens, samples = load_run(p)
        peak = max(cens, key=lambda c: c['nm_excl']); st = steady_set(env, cens); boot = next((c for c in cens if c['tag'] == 'boot'), cens[0])
        classes = sorted({k for c in cens for k in c['by_class']}, key=lambda k: -peak['by_class'].get(k, {}).get('pages', 0))
        rows = []
        for k in classes:
            pk = peak['by_class'].get(k, {}).get('pages', 0); sm = statistics.median(c['by_class'].get(k, {}).get('pages', 0) for c in st); b = boot['by_class'].get(k, {}).get('pages', 0)
            den = peak['nm_excl'] if k != OBS else peak['nm_pages']
            rows.append([k, fmt(b), fmt(int(sm)), fmt(pk), f'{100*pk/den:.1f} %' if den else '', f'{pages_mb(pk):.1f}'])
        print(f'**`{arm}`/{run}** (peak census {peak["tag"]} n={peak["n"]}, up {int(peak["uptime"])} s; total excl. observer {fmt(peak["nm_excl"])}, by type {peak["by_type"]})\n')
        md(rows, ['class', 'boot', 'steady (median)', 'peak', '% of peak', 'peak MB'])
        print('Top sites at the peak:\n')
        md([[s['site'].replace('|', '\\|'), fmt(s['pages']), fmt(s['records'])] for s in peak['top_sites'][:15]], ['site', 'pages', 'records'])
if 'bound' in opts:
    print(f'### The bound at the peak: ⌈peak/K⌉ with K = {K} whole pageblocks per 1 GiB region, ⌈peak/r⌉ with r = {R} (peak in whole pageblocks, excl. observer; "+boot" adds the regions tainted at the boot census of that run)\n')
    rows = []
    for arm, run, p in runs:
        env, cens, samples = load_run(p)
        ram = samples[0]['mem']['MemTotal'] // 4 if samples else 0
        peak = max(cens, key=lambda c: c['nm_excl']); pb = math.ceil(peak['nm_excl'] / PB); pb_all = math.ceil(peak['nm_pages'] / PB)
        regs = round(ram / (PB * 512)) if ram else 8
        boot = next((c for c in cens if c['tag'] == 'boot'), cens[0]); bt = boot.get('nm_regions', 3)
        rows.append([f'`{arm}`/{run}', fmt(peak['nm_excl']), fmt(pb), fmt(pb_all), math.ceil(pb / K), math.ceil(pb / R), f'{bt} + {math.ceil(pb / K)} = {bt + math.ceil(pb / K)} / {bt} + {math.ceil(pb / R)} = {bt + math.ceil(pb / R)} of {regs}',
                     peak['nm_regions'], fmt(peak['nm_blocks']), f"{peak['nm_blocks'] / pb_all:.1f}×"])
    md(rows, ['run', 'peak pages', 'peak blocks (excl.)', 'peak blocks (all)', '⌈peak/K⌉', '⌈peak/r⌉', 'bound +boot (K / r)', 'measured regions at peak', 'measured blocks at peak', 'scatter'])
if 'xcheck' in opts:
    print('### Cross-check: the census against the kernel\'s own accounting at the same moment (pages). Census classes that /proc/meminfo has no counter for: net-pagefrag, pipe, bdev-cache (page cache allocated without __GFP_MOVABLE), boot-static, observer, other.\n')
    for arm, run, p in runs:
        env, cens, samples = load_run(p)
        rows = []
        for c in cens:
            s = nearest_sample(samples, c['t'])
            if not s: continue
            kp, ksum = kernel_sum(s); bc = {k: v['pages'] for k, v in c['by_class'].items()}
            slab = bc.get('slab-reclaimable', 0) + bc.get('slab-unreclaimable', 0)
            acc = slab + bc.get('pagetable', 0) + bc.get('pagetable-kernel', 0) + bc.get('kernel-stack', 0) + bc.get('percpu', 0) + bc.get('vmalloc', 0)
            unacc = c['nm_excl'] - acc
            rows.append([c['tag'], c['n'], int(c['uptime']), abs(s['t'] - c['t']), fmt(c['nm_excl']), fmt(ksum), f"{fmt(slab)} / {fmt(kp['slab'])}", f"{fmt(bc.get('slab-reclaimable', 0))} / {fmt(kp['sreclaimable'])}",
                         f"{fmt(bc.get('pagetable', 0) + bc.get('pagetable-kernel', 0))} / {fmt(kp['pagetables'])}", f"{fmt(bc.get('kernel-stack', 0))} / {fmt(kp['kstack'])}",
                         f"{fmt(bc.get('percpu', 0))} / {fmt(kp['percpu'])}", f"{fmt(bc.get('vmalloc', 0))} / {fmt(kp['vmalloc_other'])}", fmt(unacc),
                         f"{fmt(bc.get('net-pagefrag', 0))} / {fmt(bc.get('pipe', 0))} / {fmt(bc.get('bdev-cache', 0))} / {fmt(bc.get('boot-static', 0))} / {fmt(bc.get('other', 0))}"])
        print(f'**`{arm}`/{run}** (census / kernel)\n')
        md(rows, ['tag', 'n', 'up s', 'Δt s', 'census excl.', 'kernel sum', 'slab', 'recl. slab', 'page tables', 'kernel stacks', 'percpu', 'vmalloc other', 'census outside kernel classes', 'net / pipe / bdev / boot / other'])
if 'series' in opts:
    print('### Census series (pages excl. observer; top classes)\n')
    for arm, run, p in runs:
        env, cens, samples = load_run(p)
        rows = []
        for c in cens:
            top = ', '.join(f'{k} {fmt(v["pages"])}' for k, v in list(c['by_class'].items())[:4] if k != OBS)
            s = nearest_sample(samples, c['t']); m = s['mem'] if s else {}
            rows.append([c['n'], c['tag'], int(c['uptime']), fmt(c['nm_excl']), fmt(c['nm_blocks']), c['nm_regions'], fmt(c['movable_pages']), c['read_s'],
                         f"{m.get('AnonPages', 0)//1024} / {m.get('Cached', 0)//1024} / {m.get('MemFree', 0)//1024}" if m else '', top])
        print(f'**`{arm}`/{run}**\n')
        md(rows, ['n', 'tag', 'up s', 'nm pages', 'nm blocks', 'regions', 'movable pages', 'read s', 'Anon / Cached / Free MB', 'top classes'])
if 'regions' in opts:
    print('### Regions with non-movable pages per census, and the steer counters when the kernel has them\n')
    for arm, run, p in runs:
        env, cens, samples = load_run(p)
        rows = []
        for c in cens:
            s = nearest_sample(samples, c['t']); st = s.get('steer') if s else None
            per = ' '.join(f"{r['region']}:{r['nm_pages']}" for r in c['regions'] if r['nm_pages'])
            rows.append([c['n'], c['tag'], int(c['uptime']), c['nm_regions'], per, (f"fresh {st.get('claim_fresh')} forced {st.get('claim_fresh_forced')} tainted {st.get('claim_tainted')} refused {st.get('mov_refused')} breach {st.get('mov_breach')}" if st else '')])
        print(f'**`{arm}`/{run}**\n')
        md(rows, ['n', 'tag', 'up s', 'regions', 'nm pages per region', 'steer'])
