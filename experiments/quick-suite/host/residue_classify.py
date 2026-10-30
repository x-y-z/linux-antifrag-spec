#!/usr/bin/env python3
"""Classify the non-movable residue in gzipped page_owner dumps by allocation site and 1 GiB region (findings/09).
Usage: residue_classify.py REF.dump.gz DUMP.dump.gz [DUMP2.dump.gz ...] [--zone-normal-from=4] [--churn-start=UPTIME_S]
Non-movable = page_owner gfp type Unmovable/Reclaimable/HighAtomic, records with "Page has been migrated" excluded
(the same test as guest/region_taint.py).  For every DUMP: pages/blocks/regions per site category, the blocks that are
non-movable in DUMP but clean in REF ("new blocks") with the categories that occupy them, and for each category how many
new blocks / regions would be clean if that category's pages were elsewhere (and the greedy order of categories that cleans
the most new blocks).  With several DUMPs the step-to-step deltas per category are printed as well.  Markdown on stdout."""
import sys, re, gzip, collections
PB = 9; REG = 18
args = [a for a in sys.argv[1:] if not a.startswith('--')]
opts = dict(a[2:].split('=', 1) for a in sys.argv[1:] if a.startswith('--') and '=' in a)
ZN = int(opts.get('zone-normal-from', 4)); CHURN0 = float(opts.get('churn-start', 0))
# (category, regex over the joined frame list; first match wins; order matters)
CATS = [
 ('page_owner stackdepot (observer)', r'register_dummy_stack|register_early_stack|depot_alloc_stack|stack_depot|init_page_owner'),
 ('boot/static (hashes, btf, bpf pack, cma, its, mempool init, ring buffer, probes)',
    r'alloc_large_system_hash|btf_parse|bpf_prog_pack|execmem_alloc|cma_alloc|mempool_init|its_|ring_buffer_resize|__rb_allocate_pages|ftrace_init|ftrace_process_locs|_probe\b|virtblk_probe|loop_add|blk_mq_alloc_tag_set|do_one_initcall|kernel_init|start_kernel|mm_core_init|init_[a-z_]*\+'),
 ('buffer_head slab', r'alloc_buffer_head'),
 ('memcg slab obj_ext', r'alloc_slab_obj_exts|memcg_alloc_slab|__memcg_slab_post_alloc_hook'),
 ('xarray / radix tree nodes', r'xas_alloc|xas_create|xas_store|radix_tree_node_alloc|xa_'),
 ('ext4 inode slab', r'ext4_alloc_inode'),
 ('dentry slab', r'__d_alloc|d_alloc'),
 ('kernfs/sysfs/cgroup (node, inode)', r'kernfs|sysfs_|cgroup_|cgroup'),
 ('proc inodes / proc', r'proc_alloc_inode|proc_pid|proc_|pid_ns'),
 ('other inode slab (debugfs, tracefs, shmem, sock, pipe)', r'alloc_inode|new_inode|debugfs|tracefs|shmem_alloc_inode|sock_alloc'),
 ('bdev page cache: ext4 inode table (__getblk_slow)', r'__getblk_slow.*(ext4_get_inode_loc|ext4_sb_breadahead|__ext4_get_inode_loc)'),
 ('bdev page cache: ext4 directory blocks (__getblk_slow)', r'__getblk_slow.*(ext4_bread|ext4_append|do_split|ext4_dx|ext4_find_entry|__ext4_read_dirblock|ext4_getblk)'),
 ('bdev page cache: ext4 bitmaps / group desc / extents (__getblk_slow)', r'__getblk_slow.*(ext4_read_block_bitmap|ext4_read_inode_bitmap|ext4_read_bh|ext4_mb_|ext4_ext_|ext4_group_desc|__ext4_sb_bread|ext4_sb_bread|ext4_fill_super|ext4_xattr)'),
 ('bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk)', r'__getblk_slow|bdev_getblk|__find_get_block|__bread|block_read_full_folio|blkdev_|bdev_'),
 ('ext4 buddy cache (ext4_mb_init_group)', r'ext4_mb_init_group|ext4_mb_load_buddy'),
 ('vmalloc page tables (kernel PTEs for vmap areas, permanent)', r'__pte_alloc_kernel|pmd_alloc.*vmap|vmap_small_pages_range_noflush|__vmap_pages_range_noflush'),
 ('vmap_area slab (vmalloc bookkeeping)', r'alloc_vmap_area|__get_vm_area_node'),
 ('nsfs / pidfs stashed inodes and dentries', r'path_from_stashed|ns_get_path|pidfs_'),
 ('task: kernel stack pages (vmalloc, incl. the per-cpu stack cache)', r'alloc_thread_stack|(copy_process|dup_task_struct).*(__vmalloc_node_range|vm_area_alloc_pages)|^copy_process kernel_clone|^copy_process'),
 ('task: SVE state', r'sve_alloc|do_sve_acc|el0_sve_acc|sme_alloc'),
 ('task: page tables', r'pte_alloc|pmd_alloc|pud_alloc|pgd_alloc|pgtable_alloc|__pte_alloc|copy_page_range|alloc_new_pud|p4d_alloc'),
 ('task: vma / maple tree slab', r'mas_preallocate|mas_alloc_nodes|mas_store|mas_node|vm_area_dup|vm_area_alloc|mt_alloc|maple'),
 ('task: task_struct/mm/signal/files/cred slab (copy_process)', r'copy_process|dup_mm|dup_task_struct|kernel_clone|kernel_thread|create_worker|copy_files|copy_fs|copy_sighand|alloc_fd|expand_files|prepare_creds|copy_creds|alloc_pid|__alloc_fdtable'),
 ('exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs)', r'do_execveat|bprm|__handle_mm_fault|handle_mm_fault|do_page_fault|mmap_region|do_brk|ksys_mmap|setup_arg_pages|get_arg_page'),
 ('block I/O (bio, request, mempool)', r'bio_alloc|bio_kmalloc|biovec|blk_mq|__bh_submit|submit_bh|mpage_|mempool_alloc|sg_pool'),
 ('jbd2 journal structures', r'jbd2|journal_'),
 ('network (sk, skb, sockets, page_pool, netlink)', r'sk_prot_alloc|skb|sock_|tcp_|udp_|netlink|page_pool|net_|inet_|__alloc_skb|netdev|rtnl|neigh|fib_|dst_alloc|unix_'),
 ('percpu chunks', r'pcpu_'),
 ('workqueue / RCU / kthread', r'alloc_workqueue|rcu_|kthread|kworker|process_one_work|worker_thread'),
 ('ext4 other (extent status, mballoc prealloc, jinode, xattr)', r'ext4_|jbd2|__ext4'),
 ('vfs other (files, mounts, names, pipes, epoll)', r'alloc_empty_file|__alloc_file|getname|alloc_vfsmnt|alloc_pipe_info|ep_|do_sys_open|vfs_|path_|filename|__fdget|alloc_fs|init_file'),
 ('tracing / ftrace / tracefs', r'trace_|tracing_|ftrace|ring_buffer|tracefs|event_'),
 ('vmalloc other', r'vmalloc|__vmalloc|vmap|alloc_vmap_area|vm_area_alloc_pages'),
 ('kmalloc other (unknown caller)', r'kmalloc|kmem_cache_alloc|slab|kzalloc|krealloc|kvmalloc|___slab_alloc|allocate_slab|new_slab|sheaf'),
]
CRE = [(c, re.compile(r)) for c, r in CATS]
SKIP = re.compile(r'^(get_page_from_freelist|__alloc_frozen_pages|__alloc_pages|alloc_pages|alloc_frozen_pages|folio_alloc|__folio_alloc|vma_alloc_folio|alloc_pages_mpol|folio_alloc_mpol|__get_free_pages|___slab_alloc|__slab_alloc|allocate_slab|new_slab|__kmalloc|kmalloc|kmem_cache_alloc|slab_alloc|kvmalloc|__vmalloc|vmalloc|vm_area_alloc_pages|alloc_pages_bulk|alloc_slab_page|refill_objects|refill_sheaf|__pcs_replace_empty_main|alloc_from_pcs|__refill_objects|kmalloc_sheaf|__kmalloc_node|__kmalloc_large_node|___kmalloc_large_node|__kvmalloc_node|kmalloc_large|slab_alloc_node|__do_kmalloc_node|kmem_cache_alloc_noprof|kmem_cache_alloc_node_noprof|kmalloc_node_track_caller|__kmalloc_cache_noprof|__kmalloc_noprof|kmalloc_noprof|kvmalloc_node_noprof|__vmalloc_node_range_noprof|__vmalloc_node_noprof|vmalloc_noprof|vzalloc_noprof|__vmalloc_area_node|get_free_pages_noprof|__get_free_pages_noprof)')
HDR = re.compile(r'Page allocated via order (\d+), mask (\S+), pid (\d+), tgid (\d+) \(([^)]*)\), ts (\d+) ns')
HDR0 = re.compile(r'Page allocated via order (\d+)')
PFN = re.compile(r'PFN 0x([0-9a-f]+) type (\w+) Block (\d+) type (\w+)')
def parse(path):
    """-> dict block -> list of (pfn, npages, cat, comm, ts_s, site_key) for non-movable, non-migrated records"""
    blocks = collections.defaultdict(list); rec = []
    def flush(rec):
        if len(rec) < 2: return
        m = HDR.match(rec[0]) or HDR0.match(rec[0]); m2 = PFN.match(rec[1])
        if not (m and m2): return
        if m2.group(2) not in ('Unmovable', 'Reclaimable', 'HighAtomic'): return
        if any(l.startswith('Page has been migrated') for l in rec[2:]): return
        order = int(m.group(1)); n = 1 << order
        comm = m.group(5) if m.lastindex and m.lastindex >= 5 else '?'; ts = int(m.group(6)) / 1e9 if m.lastindex and m.lastindex >= 6 else 0.0
        frames = [l.strip().split('+')[0] for l in rec[2:] if l.startswith(' ') and '+' in l]
        joined = ' '.join(frames)
        cat = 'other'
        for c, r in CRE:
            if r.search(joined): cat = c; break
        key = ' <- '.join([f for f in frames if not SKIP.match(f)][:3])
        blk = int(m2.group(3)); pfn = int(m2.group(1), 16)
        blocks[blk].append((pfn, n, m2.group(2), cat, comm, ts, key, m2.group(4)))
    with gzip.open(path, 'rt', errors='replace') as f:
        for line in f:
            if line.strip() == '': flush(rec); rec = []
            else: rec.append(line.rstrip('\n'))
    flush(rec)
    return blocks
def reg(blk): return blk >> (REG - PB)
def summarize(blocks):
    per_cat = collections.defaultdict(lambda: [0, set(), set()])   # cat -> pages, blocks, regions
    per_reg = collections.defaultdict(lambda: [0, set()])
    for b, recs in blocks.items():
        for pfn, n, t, cat, comm, ts, key, bt in recs:
            per_cat[cat][0] += n; per_cat[cat][1].add(b); per_cat[cat][2].add(reg(b))
            per_reg[reg(b)][0] += n; per_reg[reg(b)][1].add(b)
    return per_cat, per_reg
def tot(blocks):
    p = sum(n for recs in blocks.values() for _, n, *_ in recs); return p, len(blocks), len({reg(b) for b in blocks})
def md(rows, hdr):
    print('| ' + ' | '.join(hdr) + ' |'); print('|' + '---|' * len(hdr))
    for r in rows: print('| ' + ' | '.join(str(x) for x in r) + ' |')
    print()
ref = parse(args[0]); dumps = [(a, parse(a)) for a in args[1:]]
names = [re.sub(r'\.po\.dump\.gz$', '', a.split('/')[-1]) for a in args]
rp, rb, rr = tot(ref)
print(f'## Reference `{names[0]}`: {rp} non-movable pages in {rb} blocks, {rr} regions\n')
prev = ref; prevname = names[0]
for (path, d), name in zip(dumps, names[1:]):
    p, b, r = tot(d)
    print(f'## `{name}`: {p} non-movable pages in {b} blocks, {r} regions (Δ vs `{prevname}`: {p-tot(prev)[0]:+d} pages, {b-tot(prev)[1]:+d} blocks)\n')
    pc, pr = summarize(d); ppc, _ = summarize(prev); rpc, rpr = summarize(ref)
    new = {blk for blk in d if blk not in ref}; gone = {blk for blk in ref if blk not in d}
    print(f'Per region (pages / blocks; new blocks = non-movable here, clean in `{names[0]}`):\n')
    rows = []
    for rg in sorted(set(pr) | set(rpr)):
        nb = sum(1 for blk in new if reg(blk) == rg)
        rows.append((rg, f'{rpr[rg][0]} / {len(rpr[rg][1])}' if rg in rpr else '0 / 0', f'{pr[rg][0]} / {len(pr[rg][1])}' if rg in pr else '0 / 0', nb))
    md(rows, ['region', f'`{names[0]}` pages / blocks', f'`{name}` pages / blocks', 'new blocks'])
    print(f'{len(new)} new blocks in regions {dict(sorted(collections.Counter(reg(b) for b in new).items()))}; {len(gone)} reference blocks now clean.\n')
    # categories: all pages, and pages in new blocks
    npc = collections.defaultdict(lambda: [0, set(), set(), collections.Counter()])
    for blk in new:
        for pfn, n, t, cat, comm, ts, key, bt in d[blk]:
            npc[cat][0] += n; npc[cat][1].add(blk); npc[cat][2].add(reg(blk)); npc[cat][3][comm] += n
    rows = []
    for cat in sorted(set(pc) | set(rpc), key=lambda c: -(npc[c][0] if c in npc else 0) * 10**6 - pc.get(c, [0])[0]):
        rows.append((cat, rpc[cat][0] if cat in rpc else 0, pc[cat][0] if cat in pc else 0, f'{(pc[cat][0] if cat in pc else 0) - (ppc[cat][0] if cat in ppc else 0):+d}',
                     npc[cat][0] if cat in npc else 0, len(npc[cat][1]) if cat in npc else 0, len(npc[cat][2]) if cat in npc else 0,
                     ', '.join(f'{c}:{n}' for c, n in npc[cat][3].most_common(3)) if cat in npc else ''))
    md(rows, ['site category', f'pages `{names[0]}`', f'pages `{name}`', f'Δ vs `{prevname}`', 'pages in new blocks', 'new blocks touched', 'regions', 'top comms in new blocks (pages)'])
    # which categories pin the new blocks: sole occupant, and greedy removal
    sole = collections.Counter(); 
    for blk in new:
        cats = {c for _, _, _, c, *_ in d[blk]}
        if len(cats) == 1: sole[next(iter(cats))] += 1
    print('New blocks whose only non-movable content is one category: ' + ', '.join(f'{c}: {n}' for c, n in sole.most_common()) + '\n')
    remaining = {blk: {c for _, _, _, c, *_ in d[blk]} for blk in new}; order = []
    zn_regions = lambda blks: len({reg(b) for b in blks if reg(b) >= ZN})
    print(f'Greedy: categories whose removal cleans the most remaining new blocks (ZONE_NORMAL = regions ≥ {ZN}):\n')
    rows = []; removed = set()
    while remaining:
        best = None
        for c in {c for cs in remaining.values() for c in cs}:
            cleaned = [blk for blk, cs in remaining.items() if cs <= removed | {c}]
            if best is None or len(cleaned) > len(best[1]): best = (c, cleaned)
        c, cleaned = best
        if not cleaned:   # no single category finishes a block; report the two-category combos that would
            break
        removed.add(c)
        for blk in cleaned: del remaining[blk]
        still = set(remaining)
        rows.append((len(rows) + 1, c, len(cleaned), len(still), zn_regions(still), ','.join(f'{r}:{n}' for r, n in sorted(collections.Counter(reg(b) for b in still).items()))))
    md(rows, ['step', 'remove category', 'new blocks cleaned', 'new blocks left', 'ZONE_NORMAL regions still tainted by new blocks', 'left per region'])
    if remaining:
        combos = collections.Counter(frozenset(cs - removed) for cs in remaining.values())
        print('Blocks left need several categories at once: ' + '; '.join(f'{{{", ".join(sorted(k))}}} ×{n}' for k, n in combos.most_common(6)) + '\n')
    # blocks per region with the full category list, for ZONE_NORMAL new blocks, compact
    print(f'New blocks in ZONE_NORMAL (block: pages, categories):\n')
    for blk in sorted(new):
        if reg(blk) < ZN: continue
        cs = collections.Counter(); comms = collections.Counter(); tsmin = min(ts for *_, ts, _, _ in [(r[5], r[5], r[6], r[7]) for r in d[blk]]) if d[blk] else 0
        for pfn, n, t, cat, comm, ts, key, bt in d[blk]: cs[cat] += n; comms[comm] += n
        label = d[blk][0][7]
        print(f'- region {reg(blk)} block {blk} ({label}): {sum(cs.values())} pages; ' + '; '.join(f'{c} {n}' for c, n in cs.most_common()) + f' — comms {", ".join(f"{c}:{n}" for c, n in comms.most_common(3))}')
    print()
    # top exact sites in new blocks
    sites = collections.Counter(); sblk = collections.defaultdict(set)
    for blk in new:
        for pfn, n, t, cat, comm, ts, key, bt in d[blk]: sites[(cat, key)] += n; sblk[(cat, key)].add(blk)
    rows = [(k[0], f'`{k[1]}`', n, len(sblk[k])) for k, n in sites.most_common(30)]
    md(rows, ['category', 'site (first 3 frames)', 'pages in new blocks', 'blocks'])
    prev = d; prevname = name
