#!/usr/bin/env python3
"""peak_extrap.py RESULTS ARM.. [--sizes 8:8,256:64,765:128] [--boot 3] — the bound per machine size (findings/22 §5).

For each arm's peak census (max nm_pages excl. the page_owner observer over its run<N>/census.jsonl, or a bare
RESULTS/ARM/census.jsonl) the classes are scaled to a machine of M GiB and C cpus under two stated scenarios:

  working-set  : classes that follow the *workload's* working set stay at their measured size (slab, bdev metadata cache,
                 pipe, other); classes that follow RAM scale with M (user page tables, boot-static tables), classes that
                 follow cpus scale with C (kernel stacks, percpu, vmalloc, kernel page tables), network page frags follow
                 connections, taken as proportional to C.
  ram-filling  : as above, but the reclaimable caches (reclaimable slab = dentries, inodes, buffer heads, extent status;
                 bdev metadata cache) also scale with M — the "caches grow until reclaim" reading, which is what a 53-day
                 build host looks like (Rik van Riel: 13 % of the machine non-movable).

Then: peak in whole pageblocks (ceil(pages/512)), ⌈peak/K⌉ with K = 512 blocks per 1 GiB region (BinModel.taint_bound),
⌈peak/r⌉ with r = 32 (MovableSide.taint_bound_reserve, the production form), both + boot, the regions left 1 GiB-capable
out of M, and r* = the smallest reserve for which boot + ⌈peak/r*⌉ ≤ M − F leaves F free regions (F = M/8 here).
Boot taint is kept at the guest's 3 regions (kernel image, memmap and DMA zone content); say so when quoting.
"""
import sys, os, json, glob, math, re

args = [a for a in sys.argv[1:] if not a.startswith('--')]
opts = {}
av = sys.argv[1:]
for i, a in enumerate(av):
    if a.startswith('--'): opts[a[2:]] = av[i + 1] if i + 1 < len(av) and not av[i + 1].startswith('--') else True
RES, ARMS = args[0], args[1:]
SIZES = [(int(m), int(c)) for m, c in (s.split(':') for s in opts.get('sizes', '8:8,256:64,765:128').split(','))]
PB, K, R, BOOT = 512, 512, 32, 3
BOOT = int(opts.get('boot', BOOT))
G0_MEM, G0_CPU = 8, 8   # the measured guest; overridden per run from samples.jsonl (MemTotal) and env.txt (nproc)

def guest_size(p):
    mem, cpu = G0_MEM, G0_CPU
    try:
        s = json.loads(open(os.path.join(p, 'samples.jsonl')).readline()); mem = s['mem']['MemTotal'] / (1024 * 1024)
    except Exception: pass
    try:
        for l in open(os.path.join(p, 'env.txt')):
            if re.fullmatch(r'\d+', l.strip()): cpu = int(l.strip()); break
    except Exception: pass
    return mem, cpu

SCALE = {   # class -> (working-set scenario, ram-filling scenario); 'M' = with RAM, 'C' = with cpus, '1' = constant
    'slab-reclaimable': ('1', 'M'), 'bdev-cache': ('1', 'M'), 'filemap-unmovable': ('1', 'M'),
    'slab-unreclaimable': ('1', '1'), 'other': ('1', '1'), 'pipe': ('1', '1'), 'hugetlb-cma-contig': ('1', '1'),
    'pagetable': ('M', 'M'), 'boot-static': ('M', 'M'),
    'kernel-stack': ('C', 'C'), 'percpu': ('C', 'C'), 'vmalloc': ('C', 'C'), 'pagetable-kernel': ('C', 'C'),
    'net-pagefrag': ('C', 'C'),
    'page_owner-observer': ('0', '0'),
}

def runs(arm):
    ps = sorted(glob.glob(os.path.join(RES, arm, 'run*'))) or [os.path.join(RES, arm)]
    return [p for p in ps if os.path.exists(os.path.join(p, 'census.jsonl'))]

def peak_census(p):
    best = None
    for l in open(os.path.join(p, 'census.jsonl')):
        d = json.loads(l)
        ex = d['nm_pages'] - d['by_class'].get('page_owner-observer', {}).get('pages', 0)
        if best is None or ex > best[0]: best = (ex, d)
    return best

def scaled(by_class, M, C, scen, g0=(G0_MEM, G0_CPU)):
    G0_MEM, G0_CPU = g0
    tot = 0; parts = {}
    for c, v in by_class.items():
        rule = SCALE.get(c, ('1', '1'))[scen]
        f = {'M': M / G0_MEM, 'C': C / G0_CPU, '1': 1.0, '0': 0.0}[rule]
        parts[c] = v['pages'] * f; tot += parts[c]
    return tot, parts

def ceil(a, b): return -(-a // b)

def md(rows, hdr):
    print('| ' + ' | '.join(hdr) + ' |'); print('|' + '---|' * len(hdr))
    for r in rows: print('| ' + ' | '.join(str(x) for x in r) + ' |')
    print()

print(f'### The bound per machine size (K = {K} whole pageblocks per 1 GiB region, r = {R}; boot taint kept at {BOOT} regions; peak excl. the page_owner observer)\n')
print('Scenario *working-set*: slab, bdev metadata cache, pipe and "other" stay at the measured size; user page tables and boot-static tables scale with RAM; '
      'kernel stacks, percpu, vmalloc, kernel page tables and network page frags scale with cpus (connections taken ∝ cpus). '
      'Scenario *ram-filling*: additionally the reclaimable caches (reclaimable slab, bdev metadata cache, unmovable file pages) scale with RAM.\n')
print("**Reference: Rik van Riel's observed level** — 13.1 % of the machine non-movable after 53 days (B.3.1), evaluated as `peak` directly:\n")
rows = []
for M, C in SIZES:
    pages = int(0.131 * M * 262144); blocks = ceil(pages, PB); bK, bR = ceil(blocks, K), ceil(blocks, R)
    F = max(1, M // 8); rstar = ceil(blocks, M - BOOT - F) if M - BOOT - F > 0 else None
    rows.append([f'{M} GiB', '13.1 % of RAM', f'{pages:,}', f'{blocks:,}', f'{BOOT} + {bK} = {BOOT + bK}', f'{max(0, M - BOOT - bK)} of {M}',
                 f'{BOOT} + {bR} = {BOOT + bR}' + (' (vacuous)' if BOOT + bR >= M else ''), f'{max(0, M - BOOT - bR)} of {M}',
                 f'{rstar} blocks ({rstar * 2} MiB, {100 * rstar / K:.0f} % of a region)' if rstar and rstar <= K else '≥ K: impossible'])
md(rows, ['machine', 'input', 'peak pages', 'peak blocks', 'tainted ≤ boot + ⌈peak/K⌉', '1 GiB-capable (K)', 'tainted ≤ boot + ⌈peak/r⌉, r = 32', '1 GiB-capable (r = 32)', 'r* for M/8 free regions'])
for arm in ARMS:
    for p in runs(arm):
        ex, d = peak_census(p); g0 = guest_size(p); gpages = g0[0] * 262144
        print(f'**`{arm}`/{os.path.basename(p)}** — guest {g0[0] * 1024:.0f} MB / {g0[1]} cpus; measured peak {ex:,} pages ({ex * 4 / 1024:.0f} MB, {100 * ex / gpages:.2f} % of RAM) at census {d.get("tag")} n={d.get("n")}; '
              f'reclaimable share (recl. slab + bdev cache) {100 * (d["by_class"].get("slab-reclaimable", {}).get("pages", 0) + d["by_class"].get("bdev-cache", {}).get("pages", 0)) / ex:.0f} %\n')
        rows = []
        for M, C in SIZES:
            for si, sname in ((0, 'working-set'), (1, 'ram-filling')):
                tot, parts = scaled(d['by_class'], M, C, si, g0)
                pages = int(round(tot)); blocks = ceil(pages, PB)
                bK, bR = ceil(blocks, K), ceil(blocks, R)
                freeK, freeR = max(0, M - BOOT - bK), max(0, M - BOOT - bR)
                F = max(1, M // 8)
                rstar = ceil(blocks, max(1, M - BOOT - F)) if M - BOOT - F > 0 else None
                rows.append([f'{M} GiB / {C} cpu', sname, f'{pages:,}', f'{100 * pages / (M * 262144):.2f} %', f'{blocks:,}',
                             f'{BOOT} + {bK} = {BOOT + bK}', f'{freeK} of {M}',
                             f'{BOOT} + {bR} = {BOOT + bR}' + (' (vacuous)' if BOOT + bR >= M else ''), f'{freeR} of {M}',
                             f'{rstar} blocks ({rstar * 2} MiB, {100 * rstar / K:.0f} % of a region)' if rstar and rstar <= K else ('≥ K: impossible' if rstar else '—')])
        md(rows, ['machine', 'scenario', 'peak pages', '% of RAM', 'peak blocks', 'tainted ≤ boot + ⌈peak/K⌉', '1 GiB-capable (K)',
                  'tainted ≤ boot + ⌈peak/r⌉, r = 32', '1 GiB-capable (r = 32)', f'r* for M/8 free regions'])
        # which classes carry the scaled peak at the largest size
        M, C = SIZES[-1]
        for si, sname in ((0, 'working-set'), (1, 'ram-filling')):
            tot, parts = scaled(d['by_class'], M, C, si, g0)
            top = sorted(parts.items(), key=lambda kv: -kv[1])[:6]
            print(f'- {M} GiB, *{sname}*: ' + ', '.join(f'{c} {v / 262144:.1f} GiB ({100 * v / tot:.0f} %)' for c, v in top) + '\n')
