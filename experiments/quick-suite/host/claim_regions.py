#!/usr/bin/env python3
"""Claims by non-movable requests per 1 GiB region, from the whole-run mm_page_alloc_extfrag trace (extfrag.raw.gz,
change_ownership=1, alloc_migratetype 0 or 2), split into the aging churn (phase A), the storm (phase 1) and the rest of
the run; plus, for every region that was label-clean at boot (no non-movable block, i.e. the steer kernel's Normal regions
4-7), the claims that opened it: a claim is "fresh" when the trace shows no non-movable-labelled block in its region at that
moment (block labels are followed through the claims themselves; boot labels per region come from the p0-boot steer counter
when present, else region 4 is assumed boot-tainted as on v7.3).  Usage: claim_regions.py RESULTS_DIR ARM..."""
import sys, os, glob, gzip, re
root, arms = sys.argv[1], sys.argv[2:]
REGION_SHIFT = 18   # pfn >> 18 = 1 GiB region on 4 KiB pages
def phases(run):
    """uptime bounds: {'churn': (a, b), 'storm': (a, b)} from suite.log."""
    ups = {}
    for line in open(os.path.join(run, 'suite.log'), errors='replace'):
        m = re.match(r'=== \[\S+ up=(\d+)s\] (phase \w+|suite done)', line)
        if m: ups.setdefault(m.group(2), int(m.group(1)))
    b = {}
    if 'phase A' in ups: b['churn'] = (ups['phase A'], ups.get('phase 1', ups['phase A']))
    if 'phase 1' in ups: b['storm'] = (ups['phase 1'], ups.get('phase 2', ups['phase 1']))
    return b
def boot_nm(run):
    """non-movable-labelled blocks per region at p0-boot from the steer counters (steer kernel), else from Rik's
    extfrag/gigablocks (giga kernel, snap/p0-boot.giga.txt: DMA gigablock i = region 1+i, Normal gigablock i = region 4+i), else None."""
    p = os.path.join(run, 'snap', 'p0-boot.txt'); d = {}
    try: s = open(p).read().split('## steer\n', 1)[1]
    except Exception:
        try: g = open(os.path.join(run, 'snap', 'p0-boot.giga.txt')).read()
        except Exception: return None
        for m in re.finditer(r'zone\s+(\w+) gigablock\s+(\d+) nonmovable_blocks\s+(\d+)', g):
            d[{'DMA': 1, 'Normal': 4}.get(m.group(1), 0) + int(m.group(2))] = int(m.group(3))
        return d or None
    for line in s.splitlines():
        w = line.split()
        if len(w) > 7 and w[0] == 'zone' and 'nm_blocks:' in w:
            first = int(w[w.index('first_region') + 1]); counts = w[w.index('nm_blocks:') + 1:]
            for i, c in enumerate(counts): d[first + i] = int(c)
    return d or None
for arm in arms:
    for run in sorted(glob.glob(os.path.join(root, arm, 'run[0-9]*'))):
        p = os.path.join(run, 'extfrag.raw.gz')
        if not os.path.exists(p): continue
        ph = phases(run); nm0 = boot_nm(run)
        label = {}                      # block -> migratetype after its last claim
        nm_in = {}                      # region -> number of blocks currently labelled non-movable (boot + traced)
        if nm0:
            for r, c in nm0.items(): nm_in[r] = c
        else:
            nm_in[4] = 150              # v7.3: the kernel boots at the bottom of ZONE_NORMAL; region 3 (DMA) too
            nm_in[3] = 1
        per = {k: {} for k in ('churn', 'storm', 'rest')}
        opened = {}                     # region -> list of (t_rel, order, task, kind) for boot-clean regions
        orders_fresh = {}
        for line in gzip.open(p, 'rt', errors='replace'):
            if 'mm_page_alloc_extfrag' not in line or 'change_ownership=1' not in line: continue
            m = re.search(r'^\s*(\S+)\s+\[\d+\].*?\s(\d+\.\d+): .*pfn=0x([0-9a-f]+) alloc_order=(\d+) fallback_order=(\d+) .*alloc_migratetype=(\d) fallback_migratetype=(\d)', line)
            if not m: continue
            task, t, pfn, aorder, forder, amt, fmt = m.group(1), float(m.group(2)), int(m.group(3), 16), int(m.group(4)), int(m.group(5)), int(m.group(6)), int(m.group(7))
            blk = pfn >> 9; r = pfn >> REGION_SHIFT
            old = label.get(blk)
            was_nm = (old in (0, 2)) if old is not None else None
            now_nm = amt in (0, 2)
            # follow the label count: a block whose label we have not seen yet is assumed Movable unless boot says otherwise (approximation)
            if was_nm is None:
                if now_nm: nm_in[r] = nm_in.get(r, 0) + 1
            elif was_nm != now_nm:
                nm_in[r] = nm_in.get(r, 0) + (1 if now_nm else -1)
            label[blk] = amt
            if not now_nm: continue
            k = 'rest'
            for name, (a, b) in ph.items():
                if a <= t < b: k = name
            per[k][r] = per[k].get(r, 0) + 1
            fresh = (nm_in.get(r, 0) - 1) <= 0      # the region had no non-movable block before this claim
            if fresh:
                orders_fresh[forder] = orders_fresh.get(forder, 0) + 1
            if (nm0 and nm0.get(r, 0) == 0 and r >= 4) or (not nm0 and r >= 5):
                opened.setdefault(r, []).append((t - ph.get('churn', (t, t))[0], forder, task, 'fresh' if fresh else ''))
        print(f'\n#### `{arm}/{os.path.basename(run)}`\n')
        for k in ('churn', 'storm', 'rest'):
            d = per[k]; tot = sum(d.values())
            print(f'- non-movable claims, {k}: ' + ' '.join(f'{r}:{n}' for r, n in sorted(d.items())) + f' ({tot})')
        print('- fresh claims (region label-clean at that moment) by fallback order: ' + ' '.join(f'o{o}:{n}' for o, n in sorted(orders_fresh.items())))
        for r in sorted(opened):
            ev = opened[r]; fr = [e for e in ev if e[3]]
            first = ev[0]
            s = f'- region {r}: {len(ev)} claims, first at churn +{first[0]:.1f} s (order {first[1]}, {first[2]})'
            if fr: s += '; fresh: ' + ', '.join(f'+{e[0]:.0f}s o{e[1]} {e[2]}' for e in fr[:12]) + (' …' if len(fr) > 12 else '')
            print(s)
