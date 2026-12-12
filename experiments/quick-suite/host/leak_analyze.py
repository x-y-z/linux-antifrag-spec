#!/usr/bin/env python3
"""Leak hunt for findings/06 §3.7: which non-movable pages sit in Movable-labelled pageblocks, and how
the block got (or kept) that label.   Usage: leak_analyze.py RESULTS/arm/runX > report.md

Needs a run made with SUITE_ENV=LEAK=1: extfrag.raw.gz then also holds the `relabel` kprobe events
(set_pageblock_migratetype(page, mt) with a stack trace) and po/<tag>.dump.gz holds raw page_owner dumps.
struct page pointers are mapped to pfns by pairing claim relabels with the mm_page_alloc_extfrag event
that follows on the same CPU (vmemmap base = page - block_start_pfn * sizeof(struct page)).
page_owner's page "type" is the allocation gfp's migratetype and is copied across migration, so a record with a
"last migrate reason" line is an LRU page that compaction moved into the block, not a label leak; those are
reported separately and only the rest get a label-history verdict."""
import sys, os, re, gzip, json, collections, statistics

run = sys.argv[1]
SZ = 64                      # sizeof(struct page)
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pbsize import run_pb_order
PB = run_pb_order(run)        # pageblock_order of the kernel the run booted (snap/*.txt: `Page block order`)
MT = {0: 'Unmovable', 1: 'Movable', 2: 'Reclaimable', 3: 'HighAtomic', 4: 'CMA', 5: 'Isolate'}
NONMOV = ('Unmovable', 'Reclaimable', 'HighAtomic')
SKIP = re.compile(r'^(get_page_from_freelist|__alloc_frozen_pages|__alloc_pages|alloc_pages|alloc_frozen_pages|folio_alloc|__folio_alloc|vma_alloc_folio|alloc_pages_mpol|folio_alloc_mpol|__get_free_pages|___slab_alloc|__slab_alloc|allocate_slab|new_slab|__kmalloc|kmalloc|kmem_cache_alloc|__kmem_cache_alloc|slab_alloc|kvmalloc|__vmalloc|vmalloc|__vmalloc_node|vm_area_alloc_pages|alloc_pages_bulk|__pte_alloc|pte_alloc_one|__pmd_alloc|alloc_slab_page|refill_objects|refill_sheaf|__pcs_replace_empty_main|alloc_from_pcs|__refill_objects|kmem_cache_alloc_bulk|__kmem_cache_alloc_bulk|kmalloc_sheaf|__kmalloc_node|__kmalloc_large_node|___kmalloc_large_node|__kvmalloc_node|kmalloc_large|slab_alloc_node|__do_kmalloc_node|kmem_cache_alloc_noprof|kmem_cache_alloc_node_noprof|kmalloc_node_track_caller|__kmalloc_cache_noprof|__kmalloc_noprof|kmalloc_noprof|kvmalloc_node_noprof|__vmalloc_node_range_noprof|__vmalloc_node_noprof|vmalloc_noprof|vzalloc_noprof|__vmalloc_area_node)')
TRACE_SKIP = ('kprobe_trace_func', 'kprobe_dispatcher', 'kprobe_brk_handler', 'do_el1_brk64', 'el1_brk64',
              'el1h_64_sync_handler', 'el1h_64_sync', 'set_pageblock_migratetype')

# ---- phases
phases = []
for line in open(os.path.join(run, 'suite.log'), errors='replace'):
    m = re.match(r'=== \[\S+ up=(\d+)s\] (phase \d|suite done)', line)
    if m: phases.append((int(m.group(1)), m.group(2)))
def phase_of(t):
    ph = 'p0'
    for b, name in phases:
        if t >= b: ph = name.replace('phase ', 'p').replace('suite done', 'end')
    return ph

# ---- trace
HDR = re.compile(r'^\s*(\S.*?)-(\d+)\s+\[(\d+)\]\s+\S+\s+(\d+\.\d+):\s+(\w+):\s*(.*)$')
extfrag = []            # (ts, cpu, pfn, amt, fmt, frag, co, aorder, forder)
relabel = []            # dicts: ts, cpu, ptr, mt, stack
unres = []
cur = None
for line in gzip.open(os.path.join(run, 'extfrag.raw.gz'), 'rt', errors='replace'):
    if line.startswith(' => '):
        if cur is not None:
            f = line[4:].split('+')[0].strip()
            if f not in TRACE_SKIP: cur['stack'].append(f)
        continue
    m = HDR.match(line)
    if not m:
        continue
    comm, pid, cpu, ts, ev, rest = m.group(1).strip(), int(m.group(2)), int(m.group(3)), float(m.group(4)), m.group(5), m.group(6)
    if ev == 'mm_page_alloc_extfrag':
        d = dict(re.findall(r'(\w+)=(0x[0-9a-f]+|\d+)', rest))
        extfrag.append((ts, cpu, int(d['pfn'], 16), int(d['alloc_migratetype']), int(d['fallback_migratetype']),
                        int(d['fragmenting']), int(d['change_ownership']), int(d['alloc_order']), int(d['fallback_order'])))
        cur = None
    elif ev == 'relabel':
        d = dict(re.findall(r'(\w+)=(0x[0-9a-f]+)', rest))
        cur = dict(ts=ts, cpu=cpu, ptr=int(d['page'], 16), mt=int(d['mt'], 16), stack=[], comm=comm, pid=pid)
        relabel.append(cur)
    elif ev == 'unres':
        unres.append(ts); cur = None
    elif rest.startswith('<stack trace>') or ev == '<stack trace>':
        pass
    else:
        cur = None

# ---- vmemmap base from (claim relabel, following extfrag claim on same cpu)
ext_by_cpu = collections.defaultdict(list)
for e in extfrag: ext_by_cpu[e[1]].append(e)
import bisect
cands = collections.Counter()
for r in relabel:
    lst = ext_by_cpu.get(r['cpu'], [])
    i = bisect.bisect_left([e[0] for e in lst], r['ts']) if lst else 0
    for e in lst[i:i + 3]:
        if e[0] - r['ts'] > 0.002: break
        if e[6] == 1 and e[3] == r['mt']:
            cands[r['ptr'] - ((e[2] >> PB) << PB) * SZ] += 1
            break
if not cands:
    sys.exit('could not derive vmemmap base (no claim relabel paired with an extfrag event)')
base, nb = cands.most_common(1)[0]
def ptr2pfn(p): return (p - base) // SZ
for r in relabel:
    r['pfn'] = ptr2pfn(r['ptr']); r['block'] = r['pfn'] >> PB

# ---- page_owner dumps
def parse_dump(path):
    """-> list of (pfn, block, order, ptype, btype, ts_s, pid, comm, frames, migrate_reason|None)"""
    out = []; rec = []
    def flush(rec):
        if len(rec) < 2: return
        m = re.match(r'Page allocated via order (\d+), mask \S+ pid (\d+), tgid \d+ \((.*?)\), ts (\d+) ns', rec[0])
        m2 = re.match(r'PFN 0x([0-9a-f]+) type (\w+) Block (\d+) type (\w+)', rec[1])
        if not (m and m2): return
        frames = [l.strip().split('+')[0] for l in rec[2:] if l.strip() and not l.startswith(('PFN', 'Page'))]
        frames = [f for f in frames if not SKIP.match(f)][:4]
        mig = next((l.split(':', 1)[1].strip() for l in rec[2:] if l.startswith('Page has been migrated')), None)
        out.append((int(m2.group(1), 16), int(m2.group(3)), int(m.group(1)), m2.group(2), m2.group(4),
                    int(m.group(4)) / 1e9, int(m.group(2)), m.group(3), tuple(frames), mig))
    for line in gzip.open(path, 'rt', errors='replace'):
        if line.strip() == '': flush(rec); rec = []
        else: rec.append(line.rstrip('\n'))
    flush(rec)
    return out

tags = ['p1-slab', 'p4-cache', 'p5-before', 'p5-after-compact', 'p6-end']
dumps = {t: parse_dump(os.path.join(run, 'po', t + '.dump.gz')) for t in tags
         if os.path.exists(os.path.join(run, 'po', t + '.dump.gz')) and os.path.getsize(os.path.join(run, 'po', t + '.dump.gz')) > 0}

# ---- report
hist = collections.defaultdict(list)          # block -> [(ts, mt, stacksig)]
for r in relabel:
    hist[r['block']].append((r['ts'], r['mt'], ' <- '.join(r['stack'][:4]), r['comm']))
ext_by_block = collections.defaultdict(list)
for e in extfrag: ext_by_block[e[2] >> PB].append(e)

print(f'# Leak analysis: `{run}`\n')
print(f'vmemmap base derived from {nb} paired claim events: `0x{base:x}` ({sum(cands.values())} pairs, '
      f'{len(cands)} distinct candidates). Trace: {len(extfrag)} extfrag events, {len(relabel)} relabel events, '
      f'{len(unres)} unreserve_highatomic_pageblock calls.\n')

print('## Relabel events by new label and caller\n')
print('| new label | caller chain (after set_pageblock_migratetype) | events | phases |')
print('|---|---|---|---|')
c = collections.Counter(); ph = collections.defaultdict(collections.Counter)
for r in relabel:
    k = (MT.get(r['mt'], str(r['mt'])), ' <- '.join(r['stack'][:3])); c[k] += 1; ph[k][phase_of(r['ts'])] += 1
for k, n in c.most_common():
    print(f'| {k[0]} | `{k[1]}` | {n} | {dict(sorted(ph[k].items()))} |')

for tag, recs in dumps.items():
    allnm = [x for x in recs if x[3] in NONMOV and x[4] == 'Movable']
    migrated = [x for x in allnm if x[9]]
    leaked = [x for x in allnm if not x[9]]
    print(f'\n## Dump `{tag}`: {sum(1 << x[2] for x in allnm)} non-movable pages in Movable-labelled blocks '
          f'({len(allnm)} records, {len({x[1] for x in allnm})} blocks)\n')
    print(f'* migrated into the block by compaction/migration (page_owner keeps the allocation-time type; '
          f'LRU content, not a label leak): {sum(1 << x[2] for x in migrated)} pages in {len({x[1] for x in migrated})} blocks, '
          f'reasons {dict(collections.Counter(x[9] for x in migrated))}')
    print(f'* allocated in place (label-leak candidates, analysed below): {sum(1 << x[2] for x in leaked)} pages '
          f'in {len({x[1] for x in leaked})} blocks\n')
    if migrated:
        print('Allocation call sites of the migrated pages (records):')
        for k, n in collections.Counter(f'{x[3]} | ' + ' <- '.join(x[8][:3]) for x in migrated).most_common(6):
            print(f'- {n:5d}  `{k}`')
        print()
    byblk = collections.defaultdict(list)
    for x in leaked: byblk[x[1]].append(x)
    # classification
    print('| block | pfn range | pages | alloc ts range (s) | pid/comm (top) | top sites | label history (ts: label via caller) | traced steals into block by non-movable | verdict |')
    print('|---|---|---|---|---|---|---|---|---|')
    verdicts = collections.Counter()
    for blk, xs in sorted(byblk.items(), key=lambda kv: -sum(1 << x[2] for x in kv[1])):
        pages = sum(1 << x[2] for x in xs)
        t0, t1 = min(x[5] for x in xs), max(x[5] for x in xs)
        comms = collections.Counter(f'{x[7]}' for x in xs).most_common(2)
        sites = collections.Counter(' <- '.join(x[8][:2]) for x in xs).most_common(2)
        h = sorted(hist.get(blk, []))
        hs = '; '.join(f'{ts:.1f}: {MT.get(mt, mt)} via {sig.split(" <- ")[0]}' + (f'/{sig.split(" <- ")[1]}' if ' <- ' in sig else '') for ts, mt, sig, _ in h) or '(none: label since boot)'
        steals = sum(1 for e in ext_by_block.get(blk, []) if e[6] == 0 and e[3] != 1)
        to_mov = [ts for ts, mt, _, _ in h if mt == 1]
        last_mov = max(to_mov) if to_mov else None
        if last_mov is None:
            v = 'Movable since boot; non-movable pages arrived without any relabel or traced steal' if steals == 0 else 'traced steal'
        elif t0 < last_mov:
            v = f'relabelled to Movable at {last_mov:.1f}s while holding non-movable pages allocated earlier'
        else:
            v = f'non-movable pages allocated after the last relabel to Movable ({last_mov:.1f}s), no traced steal' if steals == 0 else 'traced steal after relabel'
        verdicts[v.split(' at ')[0].split(' (')[0]] += pages
        print(f'| {blk} | 0x{blk << PB:x}–0x{((blk + 1) << PB) - 1:x} | {pages} | {t0:.1f}–{t1:.1f} | {comms} | {sites} | {hs[:400]} | {steals} | {v} |')
    print('\nPages by verdict: ' + json.dumps(dict(verdicts)))
    # alloc contexts of leaked pages
    print('\nAllocation call sites of the leaked (non-migrated) pages (records):')
    for k, n in collections.Counter(f'{x[3]} | ' + ' <- '.join(x[8][:3]) for x in leaked).most_common(12):
        print(f'- {n:5d}  `{k}`')
    print('\nAllocating tasks (records): ' + str(collections.Counter(x[7] for x in leaked).most_common(8)))
    print('\nAllocation phase (records): ' + str(dict(sorted(collections.Counter(phase_of(x[5]) for x in leaked).items()))))
