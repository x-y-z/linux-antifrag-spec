#!/usr/bin/env python3
"""Census of live non-movable pages from page_owner, by class of allocation (findings/22).

Reads /sys/kernel/debug/page_owner (or a dump file, .gz allowed) once, streaming, and prints one JSON object:
  nm_pages        allocated pages whose gfp migratetype is Unmovable / Reclaimable / HighAtomic, records with
                  "Page has been migrated" excluded (the same test as region_taint.py: the type travels with the record,
                  so an LRU page compaction moved reads as its allocation type)
  nm_migrated     the excluded pages
  by_class        pages and records per class (slab-reclaimable, slab-unreclaimable, pagetable, pagetable-kernel, kernel-stack,
                  vmalloc, percpu, net-pagefrag, pipe, bdev-cache, filemap-unmovable, page_owner-observer, boot-static, other), the class being the
                  first match of CLASSES over the stack frames of the record (order matters; slab first because every slab
                  page's stack starts with allocate_slab whoever the caller is)
  by_type         pages per gfp type (Unmovable / Reclaimable / HighAtomic)
  by_class_type   pages per (class, type)
  regions         per 1 GiB region: non-movable pages, distinct 2 MiB blocks, movable pages (records of type Movable)
  nm_regions / nm_blocks   regions and blocks with at least one non-movable page
  movable_pages   pages of type Movable (one record per folio head; the page count is 1 << order)
  top_sites       the 30 largest non-movable sites (first three frames after the allocator wrappers)
  records         records read
Usage: peak_census.py [DUMP|-] [--dump OUT.gz] [--no-sites]
  --dump OUT.gz   also keep the raw text, gzipped (gzip -1 in a child; never gzip the debugfs file directly)
"""
import sys, re, json, gzip, time, collections, subprocess
dump_to = None
argv = sys.argv[1:]
if '--dump' in argv: i = argv.index('--dump'); dump_to = argv[i + 1]; argv = argv[:i] + argv[i + 2:]
args = [a for a in argv if not a.startswith('--')]
sites_on = '--no-sites' not in sys.argv
src_path = args[0] if args and args[0] != '-' else '/sys/kernel/debug/page_owner'
PB = 9; REG = 18
CLASSES = [
 ('page_owner-observer', re.compile(r'register_early_stack|register_dummy_stack|init_page_owner|depot_alloc_stack|stack_depot|page_ext_init')),
 ('boot-static', re.compile(r'alloc_large_system_hash|btf_parse|bpf_prog_pack|execmem_alloc|cma_alloc|__cma_alloc|mempool_init|\bits_|ring_buffer_resize|__rb_allocate_pages|ftrace_init|ftrace_process_locs|do_one_initcall|kernel_init_freeable|start_kernel|mm_core_init|atomic_pool_expand|virtblk_probe|_probe\+|dma_alloc_|swiotlb')),
 ('slab', re.compile(r'allocate_slab|new_slab|alloc_slab_page|___kmalloc_large_node|__kmalloc_large_node|kmalloc_large')),
 ('pagetable-kernel', re.compile(r'__pte_alloc_kernel|vmap_small_pages|__vmap_pages_range|vmap_pte_range|vmap_pmd_range|apply_to_pte_range|pte_alloc_one_kernel|__pmd_alloc.*vmap|pmd_alloc.*vmap')),
 ('pagetable', re.compile(r'pte_alloc|pmd_alloc|pud_alloc|pgd_alloc|pagetable_alloc|alloc_new_pud|p4d_alloc|copy_page_range|do_huge_pmd_anonymous_page|pgtable_trans_huge_deposit')),  # the last two: the deposited pte table of a THP fault (pte_alloc_one inlined)
 ('kernel-stack', re.compile(r'alloc_thread_stack|dup_task_struct|(vm_area_alloc_pages|__vmalloc_area_node|__vmalloc_node_range).*(copy_process|kernel_clone|create_worker|kthread)')),
 ('percpu', re.compile(r'pcpu_')),
 ('net-pagefrag', re.compile(r'page_frag|napi_alloc|skb_page_frag_refill|sk_page_frag_refill|page_pool|__alloc_skb|skb_|tcp_sendmsg|virtnet|virtio_net|xdp_|netdev_alloc')),
 ('pipe', re.compile(r'pipe_write|alloc_pipe_info|splice|pipe_buf')),
 ('bdev-cache', re.compile(r'__getblk_slow|bdev_getblk|__bread|__find_get_block|block_read_full_folio|blkdev_|bdev_read_folio|grow_dev_folio|ext4_sb_breadahead|ext4_sb_bread')),
 ('vmalloc', re.compile(r'vm_area_alloc_pages|__vmalloc_area_node|__vmalloc_node_range|vmalloc|vzalloc|vmap')),
 ('hugetlb-cma-contig', re.compile(r'alloc_contig|hugetlb|alloc_fresh_hugetlb|alloc_gigantic')),
 ('filemap-unmovable', re.compile(r'shmem_alloc|filemap_alloc_folio|__filemap_get_folio|page_cache_ra|ra_alloc_folio')),
]
SKIP = re.compile(r'^(get_page_from_freelist|__alloc_frozen_pages|__alloc_pages|alloc_pages|alloc_frozen_pages|folio_alloc|__folio_alloc|vma_alloc_folio|alloc_pages_mpol|folio_alloc_mpol|__get_free_pages|get_free_pages|___slab_alloc|__slab_alloc|allocate_slab|new_slab|__kmalloc|kmalloc|kmem_cache_alloc|__kmem_cache_alloc|slab_alloc|kvmalloc|__vmalloc|vmalloc|vzalloc|__vmalloc_node|vm_area_alloc_pages|alloc_pages_bulk|__pte_alloc|pte_alloc_one|__pmd_alloc|alloc_slab_page|refill_objects|refill_sheaf|__pcs_replace_empty_main|alloc_from_pcs|__refill_objects|kmem_cache_alloc_bulk|__kmem_cache_alloc_bulk|kmalloc_sheaf|__kmalloc_node|__kmalloc_large_node|___kmalloc_large_node|__kvmalloc_node|kmalloc_large|slab_alloc_node|__do_kmalloc_node|kmem_cache_alloc_noprof|kmem_cache_alloc_node_noprof|kmalloc_node_track_caller|__kmalloc_cache_noprof|__kmalloc_noprof|kmalloc_noprof|kvmalloc_node_noprof|__vmalloc_node_range_noprof|__vmalloc_node_noprof|vmalloc_noprof|vzalloc_noprof|__vmalloc_area_node|get_free_pages_noprof|__get_free_pages_noprof|pagetable_alloc_noprof|__pagetable_alloc)')
HDR = re.compile(r'Page allocated via order (\d+)')
PFN = re.compile(r'PFN 0x([0-9a-f]+) type (\w+) Block (\d+) type (\w+)')
NM = ('Unmovable', 'Reclaimable', 'HighAtomic')
by_class = collections.defaultdict(lambda: [0, 0]); by_type = collections.Counter(); by_ct = collections.Counter()
regions = collections.defaultdict(lambda: [0, set(), 0])       # region -> [nm pages, nm blocks, movable pages]
sites = collections.defaultdict(lambda: [0, 0])
nm_pages = nm_migrated = movable_pages = records = 0
blk_labels = collections.Counter()
t0 = time.time(); uptime = float(open('/proc/uptime').read().split()[0]) if src_path.startswith('/sys') else None
def classify(frames):
    joined = ' '.join(frames)
    for c, r in CLASSES:
        if r.search(joined): return c
    return 'other'
def flush(rec):
    global nm_pages, nm_migrated, movable_pages, records
    if len(rec) < 2: return
    m = HDR.match(rec[0]); m2 = PFN.match(rec[1])
    if not (m and m2): return
    records += 1
    order = int(m.group(1)); n = 1 << order; pt = m2.group(2); pfn = int(m2.group(1), 16); blk = int(m2.group(3)); bt = m2.group(4)
    r = pfn >> REG
    if pt not in NM:
        movable_pages += n; regions[r][2] += n; return
    if any(l.startswith('Page has been migrated') for l in rec[2:]):
        nm_migrated += n; return
    nm_pages += n; by_type[pt] += n
    reg = regions[r]; reg[0] += n
    if blk not in reg[1]: reg[1].add(blk); blk_labels[bt] += 1
    frames = [l.strip().split('+')[0] for l in rec[2:] if l.startswith(' ') and '+' in l]
    c = classify(frames)
    if c == 'slab': c = 'slab-reclaimable' if pt == 'Reclaimable' else 'slab-unreclaimable'
    bc = by_class[c]; bc[0] += n; bc[1] += 1; by_ct[(c, pt)] += n
    if sites_on:
        key = c + ' | ' + ' <- '.join([f for f in frames if not SKIP.match(f)][:3])
        s = sites[key]; s[0] += n; s[1] += 1
if src_path.endswith('.gz'): src = gzip.open(src_path, 'rt', errors='replace')
else: src = open(src_path, errors='replace')
gz = None
if dump_to:
    gz = subprocess.Popen(['sh', '-c', 'gzip -1 > "$0"', dump_to], stdin=subprocess.PIPE)
rec = []
for line in src:
    if gz: gz.stdin.write(line.encode('utf-8', 'replace'))
    if line.strip() == '': flush(rec); rec = []
    else: rec.append(line.rstrip('\n'))
flush(rec)
if gz: gz.stdin.close(); gz.wait()
out = {'t': int(time.time()), 'uptime': uptime, 'read_s': round(time.time() - t0, 1), 'records': records,
       'nm_pages': nm_pages, 'nm_migrated': nm_migrated, 'movable_pages': movable_pages,
       'nm_blocks': sum(len(v[1]) for v in regions.values()), 'nm_regions': sum(1 for v in regions.values() if v[0]),
       'nm_block_labels': dict(blk_labels),
       'by_type': dict(by_type),
       'by_class': {c: {'pages': v[0], 'records': v[1]} for c, v in sorted(by_class.items(), key=lambda kv: -kv[1][0])},
       'by_class_type': {f'{c}|{t}': n for (c, t), n in sorted(by_ct.items(), key=lambda kv: -kv[1])},
       'regions': [{'region': r, 'nm_pages': v[0], 'nm_blocks': len(v[1]), 'movable_pages': v[2]} for r, v in sorted(regions.items())],
       'top_sites': [{'site': k, 'pages': v[0], 'records': v[1]} for k, v in sorted(sites.items(), key=lambda kv: -kv[1][0])[:30]]}
json.dump(out, sys.stdout); print()
