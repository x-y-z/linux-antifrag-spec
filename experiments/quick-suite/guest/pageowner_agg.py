#!/usr/bin/env python3
"""Aggregate /sys/kernel/debug/page_owner: pages by (page migratetype, pageblock migratetype) and the
top call sites of non-movable pages.  Usage: pageowner_agg.py [dump-file] > out.json
The page "type" is the migratetype of the allocation's gfp mask and page_owner copies it across migration,
so an LRU page that compaction moved into a Movable block still reads "Unmovable" if it was allocated without
__GFP_MOVABLE (block-device page cache, ext4 buddy cache).  Such records carry a "last migrate reason" line;
they are counted separately (migrated_*) and excluded from nonmovable_alloc_excl_migrated.
Since 2026-12-11 the unit sizes do not depend on the kernel's pageblock: `blocks` are 2 MiB blocks and `regions_1g`
1 GiB regions by pfn; the kernel's pageblock order is taken from the dump itself (the first record's PFN and Block
number), `pageblocks` counts the kernel's own pageblocks and `blocks_by_block_label` is per kernel pageblock
(the label is a pageblock's). On a 2 MiB-pageblock kernel every field reads as before."""
import sys, re, json, collections
src = open(sys.argv[1]) if len(sys.argv) > 1 else open('/sys/kernel/debug/page_owner')
SKIP = re.compile(r'^(get_page_from_freelist|__alloc_frozen_pages|__alloc_pages|alloc_pages|alloc_frozen_pages|folio_alloc|__folio_alloc|vma_alloc_folio|alloc_pages_mpol|folio_alloc_mpol|__get_free_pages|___slab_alloc|__slab_alloc|allocate_slab|new_slab|__kmalloc|kmalloc|kmem_cache_alloc|__kmem_cache_alloc|slab_alloc|kvmalloc|__vmalloc|vmalloc|__vmalloc_node|vm_area_alloc_pages|alloc_pages_bulk|__pte_alloc|pte_alloc_one|__pmd_alloc|alloc_slab_page|refill_objects|refill_sheaf|__pcs_replace_empty_main|alloc_from_pcs|__refill_objects|kmem_cache_alloc_bulk|__kmem_cache_alloc_bulk|kmalloc_sheaf|__kmalloc_node|__kmalloc_large_node|___kmalloc_large_node|__kvmalloc_node|kmalloc_large|slab_alloc_node|__do_kmalloc_node|kmem_cache_alloc_noprof|kmem_cache_alloc_node_noprof|kmalloc_node_track_caller|__kmalloc_cache_noprof|__kmalloc_noprof|kmalloc_noprof|kvmalloc_node_noprof|__vmalloc_node_range_noprof|__vmalloc_node_noprof|vmalloc_noprof|vzalloc_noprof|__vmalloc_area_node)')
pair = collections.Counter(); pair_pages = collections.Counter()
sites = collections.defaultdict(lambda: [0, 0])      # key -> [pages, records]
order_hist = collections.defaultdict(collections.Counter)
nm_blocks = set(); nm_regions = set(); nm_pages = 0; nm_block_label = collections.Counter(); seen_label = {}
mig_pages = collections.Counter()                     # (pt, bt) -> pages with a "last migrate reason" line
x_blocks = set(); x_regions = set(); x_pages = 0; x_block_label = collections.Counter()   # non-movable, migrated excluded
B2M = 9; REG = 18     # 2 MiB block and 1 GiB region in pages, by pfn (not by the kernel's pageblock)
pb_order = None       # the kernel's pageblock order, read off the first record whose Block number is not 0
nm_pb = set(); x_pb = set()
def infer_pb(pfn, blk):
    for o in range(0, 19):
        if pfn >> o == blk: return o
    return None
rec = []
def flush(rec):
    global nm_pages, x_pages, pb_order
    if len(rec) < 2: return
    m = re.match(r'Page allocated via order (\d+)', rec[0])
    m2 = re.search(r'PFN (?:0x)?([0-9a-f]+) type (\w+) Block (\d+) type (\w+)', rec[1])
    if not (m and m2): return
    order = int(m.group(1)); pt, pb, bt = m2.group(2), int(m2.group(3)), m2.group(4)
    pfn = int(m2.group(1), 16)
    if pb_order is None and pb: pb_order = infer_pb(pfn, pb)
    blk = pfn >> B2M; reg = pfn >> REG
    npages = 1 << order
    migrated = any(l.startswith('Page has been migrated') for l in rec[2:])
    if migrated: mig_pages[(pt, bt)] += npages
    if pt in ('Unmovable', 'Reclaimable', 'HighAtomic'):
        nm_pages += npages
        nm_blocks.add(blk)
        if pb not in nm_pb:
            nm_pb.add(pb); nm_block_label[bt] += 1
        nm_regions.add(reg)
        if not migrated:
            x_pages += npages
            x_blocks.add(blk)
            if pb not in x_pb:
                x_pb.add(pb); x_block_label[bt] += 1
            x_regions.add(reg)
    pair[(pt, bt)] += 1; pair_pages[(pt, bt)] += npages
    order_hist[pt][order] += 1
    if pt in ('Unmovable', 'Reclaimable', 'HighAtomic'):
        frames = [l.strip().split('+')[0] for l in rec[2:] if l.strip() and not l.startswith('PFN') and not l.startswith('Page')]
        frames = [f for f in frames if not SKIP.match(f)][:3]
        key = pt + ' | ' + ' <- '.join(frames) if frames else pt + ' | ?'
        s = sites[key]; s[0] += npages; s[1] += 1
for line in src:
    if line.strip() == '':
        flush(rec); rec = []
    else:
        rec.append(line.rstrip('\n'))
flush(rec)
if pb_order is None:
    try: pb_order = int(re.search(r'Page block order:\s*(\d+)', open('/proc/pagetypeinfo').read()).group(1))
    except Exception: pb_order = 9
out = {
    'pageblock_order': pb_order,
    'nonmovable_alloc': {'pages': nm_pages, 'blocks': len(nm_blocks), 'pageblocks': len(nm_pb), 'regions_1g': len(nm_regions),
                         'blocks_by_block_label': dict(nm_block_label)},
    'nonmovable_alloc_excl_migrated': {'pages': x_pages, 'blocks': len(x_blocks), 'pageblocks': len(x_pb), 'regions_1g': len(x_regions),
                                       'blocks_by_block_label': dict(x_block_label)},
    'pages_by_pagetype_blocktype': {f'{pt} in {bt} block': n for (pt, bt), n in sorted(pair_pages.items(), key=lambda kv: -kv[1])},
    'migrated_pages_by_pagetype_blocktype': {f'{pt} in {bt} block': n for (pt, bt), n in sorted(mig_pages.items(), key=lambda kv: -kv[1])},
    'records_by_pagetype_blocktype': {f'{pt} in {bt} block': n for (pt, bt), n in sorted(pair.items(), key=lambda kv: -kv[1])},
    'order_hist_by_pagetype': {pt: dict(sorted(c.items())) for pt, c in order_hist.items()},
    'top_nonmovable_sites': [{'site': k, 'pages': v[0], 'allocs': v[1]} for k, v in sorted(sites.items(), key=lambda kv: -kv[1][0])[:40]],
}
json.dump(out, sys.stdout, indent=1); print()
