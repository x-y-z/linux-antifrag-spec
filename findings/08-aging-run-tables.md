# 08 — Aging run: full tables

Generated from `experiments/quick-suite/results` with `host/summarize.py results "run[12]"` (arms `baseagecap`, `steeragecap`, `steerpackagecap`), `host/taint_table.py` and `host/age_series.py`. Interpretation: `08-aging-run.md`.

## summarize.py
### arm `baseagecap` — 2 run(s): run1, run2

kernel: `arm=baseagecap mem=8G kernel=default(kdev.env)`

| phase | U_2M (unmovable-block frac) | A_2M now | A_2M after perfect compaction | unmovable pages | scatter | 1G regions UNM / MOV / FREE | free 2M blocks (pagetypeinfo) | nr_free_pages_blocks |
|---|---|---|---|---|---|---|---|---|
| p0-boot | 0.079 | 0.893 | 0.921 | 132992 | 1.2 | 4 / 0 / 4 | 3658 | 1872640 |
| p0-after-probe | 0.082 | 0.892 | 0.918 | 131488 | 1.3 | 4 / 0 / 4 | 3654 | 1870848 |
| pA-aged | 0.113 | 0.839 | 0.887 | 133863 | 1.8 | 7 / 0 / 1 | 3428 | 1755392 |
| p1-slab | 0.185 | 0.781 | 0.815 | 232839 | 1.7 | 7 / 0 / 1 | 3201 | 1638912 |
| p2-proc | 0.179 | 0.781 | 0.821 | 168628 | 2.3 | 7 / 0 / 1 | 3201 | 1638912 |
| p3-net | 0.180 | 0.778 | 0.820 | 169126 | 2.3 | 7 / 0 / 1 | 3188 | 1632256 |
| p4-cache | 0.183 | 0.767 | 0.817 | 169715 | 2.3 | 7 / 0 / 1 | 3132 | 1603584 |
| p5-before | 0.178 | 0.770 | 0.822 | 168926 | 2.2 | 7 / 0 / 1 | 3154 | 1615104 |
| p5-after-compact | 0.175 | 0.801 | 0.825 | 169024 | 2.2 | 7 / 0 / 1 | 3262 | 1670400 |

| phase | U_po (blocks with allocated non-movable pages / all) | allocated non-movable pages | 1G regions with allocated non-movable | of those blocks: labelled Movable / Unmovable / Reclaimable |
|---|---|---|---|---|
| p0-boot | 0.036 | 60060 | 2 | 0 / 134 / 12 |
| p0-after-probe | 0.036 | 59192 | 2 | 0 / 134 / 12 |
| pA-aged | 0.053 | 61590 | 6 | 0 / 182 / 34 |
| p1-slab | 0.111 | 124521 | 6 | 0 / 192 / 260 |
| p2-proc | 0.111 | 124241 | 6 | 0 / 192 / 260 |
| p3-net | 0.114 | 124978 | 6 | 0 / 206 / 260 |
| p4-cache | 0.111 | 124764 | 6 | 0 / 194 / 260 |
| p5-before | 0.111 | 124758 | 6 | 0 / 194 / 260 |
| p5-after-compact | 0.138 | 124753 | 6 | 111 / 194 / 260 |

| phase | pageblocks labelled Unmovable | Reclaimable | Movable | HighAtomic | CMA |
|---|---|---|---|---|---|
| p0-boot | 136 | 14 | 3931 | 0 | 16 |
| p0-after-probe | 136 | 14 | 3931 | 0 | 16 |
| pA-aged | 186 | 34 | 3862 | 0 | 16 |
| p1-slab | 194 | 260 | 3626 | 0 | 16 |
| p2-proc | 196 | 260 | 3626 | 0 | 16 |
| p3-net | 240 | 260 | 3580 | 0 | 16 |
| p4-cache | 240 | 260 | 3580 | 0 | 16 |
| p5-before | 240 | 260 | 3580 | 0 | 16 |
| p5-after-compact | 240 | 260 | 3692 | 0 | 16 |

| probe | **clean 1G regions (page_owner) / all** | clean ZONE_NORMAL regions / 5 | THP success (madvise probe) | fault p50 µs | fault p99 µs | thp_fault_alloc Δ | thp_fault_fallback Δ | hugetlb 2M got/asked | hugetlb 1G got/asked (old metric, content view) |
|---|---|---|---|---|---|---|---|---|---|
| p0-boot | **6 / 8** | 4 | 1.000 | 92.0 | 114.7 | 513 | 0 | 448/448 | 3/3 |
| p5-before | **2 / 8** | 0 | 1.000 | 52.8 | 81.4 | 513 | 0 | 448/448 | 1/3 |
| p5-after-compact | **2 / 8** | 0 | 1.000 | 50.8 | 75.6 | 513 | 0 | 448/448 | 1/3 |

| extfrag event (median count per run) | count |
|---|---|
| claim-wholeblock[1<-0] order9 | 408 |
| claim-wholeblock[0<-1] order9 | 162 |
| claim-wholeblock[2<-1] order3 | 104 |
| claim-wholeblock[0<-1] order2 | 94 |
| claim-wholeblock[1<-2] order9 | 66 |
| claim-wholeblock[0<-1] order0 | 64 |
| claim-wholeblock[2<-1] order0 | 60 |
| claim-wholeblock[1<-0] order0 | 53 |
| claim-wholeblock[0<-1] order3 | 32 |
| claim-wholeblock[2<-1] order2 | 6 |
| claim-wholeblock[2<-0] order3 | 6 |
| claim-wholeblock[2<-0] order0 | 6 |

| activity (boot → p5-after-compact unless noted; median per run) | value |
|---|---|
| Δ compact_stall | 58324 |
| Δ compact_success | 44016 |
| Δ compact_fail | 14308 |
| Δ compact_daemon_wake | 498 |
| Δ pgmigrate_success | 3614539 |
| Δ pgmigrate_fail | 90664 |
| Δ allocstall_normal | 0 |
| Δ allocstall_movable | 7668 |
| Δ pgsteal_kswapd | 17144804 |
| Δ pgsteal_direct | 2594451 |
| Δ pgsteal_khugepaged | 1342 |
| Δ thp_fault_alloc | 5280162 |
| Δ thp_fault_fallback | 2860 |
| Δ compact_success p5-before → p5-after-compact (explicit compact_memory) | 0 |
| Δ pgmigrate_success p5-before → p5-after-compact | 38459 |
| nr_slab_unreclaimable @ p1-slab (pages) | 12496 |
| nr_slab_reclaimable @ p1-slab (pages) | 99106 |
| nr_slab_unreclaimable @ p4-cache (pages) | 12542 |
| nr_slab_reclaimable @ p4-cache (pages) | 35710 |
| nr_slab_unreclaimable @ p5-before (pages) | 12514 |
| nr_slab_reclaimable @ p5-before (pages) | 35490 |
| PSI memory full total @ p5-before (µs) | 13747886 |
| PSI memory full accrued during p4 (µs) | 27053 |
| fragcg memory.events max / oom_kill | 3174 / 17 |

| run | U_2M p0 | U_2M p1 | U_2M p4 | U_2M p5-before | U_2M p5-after | 1G UNM p5-before | THP success p5-before | clean 1G regions p5-before | clean p5-after | 1G hugetlb p5-before (old) | 1G hugetlb p5-after (old) |
|---|---|---|---|---|---|---|---|---|---|---|---|
| run1 | 0.080 | 0.181 | 0.180 | 0.177 | 0.173 | 7 | 1.000 | 2 / 8 | 2 / 8 | 1 | 1 |
| run2 | 0.079 | 0.189 | 0.185 | 0.178 | 0.176 | 7 | 1.000 | 1 / 8 | 1 / 8 | 1 | 1 |

| page_owner @ end of run: page type in block type | pages (median) |
|---|---|
| Movable in Movable block | 66131 |
| Unmovable in Unmovable block | 62972 |
| Reclaimable in Reclaimable block | 35548 |
| Unmovable in Movable block | 25760 |
| Unmovable in CMA block | 512 |
| Reclaimable in Unmovable block | 44 |

| top non-movable allocation sites (first run) | pages | allocs |
|---|---|---|
| `Unmovable | register_early_stack <- init_page_owner <- page_ext_init` | 36940 | 36940 |
| `Unmovable | filemap_alloc_folio_noprof.part.0 <- __filemap_get_folio_mpol <- __getblk_slow` | 29939 | 29939 |
| `Reclaimable | ext4_alloc_inode <- alloc_inode <- new_inode` | 25856 | 3232 |
| `Reclaimable | ext4_alloc_inode <- alloc_inode <- iget_locked` | 14112 | 1764 |
| `Reclaimable | __d_alloc <- d_alloc_parallel <- __lookup_slow` | 5288 | 5288 |
| `Reclaimable | proc_alloc_inode <- alloc_inode <- new_inode` | 4300 | 1075 |
| `Unmovable | __rb_allocate_pages <- ring_buffer_resize <- __tracing_resize_ring_buffer.part.0` | 4168 | 4168 |
| `Unmovable | alloc_slab_obj_exts <- __d_alloc <- d_alloc_parallel` | 1546 | 1546 |
| `Reclaimable | __d_alloc <- d_alloc_parallel <- lookup_open` | 1401 | 1401 |
| `Reclaimable | alloc_buffer_head <- jbd2_journal_write_metadata_buffer <- jbd2_journal_commit_transaction` | 1092 | 1092 |
| `Unmovable | mempool_alloc_pages <- mempool_init_node <- mempool_init_noprof` | 1024 | 2 |
| `Reclaimable | alloc_inode <- iget_locked <- kernfs_get_inode` | 868 | 217 |
| `Unmovable | ext4_inode_attach_jinode <- ext4_file_open <- do_dentry_open` | 778 | 778 |
| `Unmovable | __kernfs_new_node <- kernfs_new_node <- __kernfs_create_file` | 702 | 702 |
| `Reclaimable | xas_alloc <- xas_create <- xas_store` | 676 | 169 |

| extfrag events per phase (median per run) | claim by movable | claim by non-movable | claim-partial by non-movable |
|---|---|---|---|
| p1 | 0 | 120 | 0 |
| p3 | 0 | 22 | 0 |

workload sanity: compiles in phase 2 median 10745

### arm `steeragecap` — 2 run(s): run1, run2

kernel: `arm=steeragecap mem=8G kernel=/raid/ziy/build/linux-steer/arch/arm64/boot/Image`

| phase | U_2M (unmovable-block frac) | A_2M now | A_2M after perfect compaction | unmovable pages | scatter | 1G regions UNM / MOV / FREE | free 2M blocks (pagetypeinfo) | nr_free_pages_blocks |
|---|---|---|---|---|---|---|---|---|
| p0-boot | 0.080 | 0.893 | 0.920 | 134113 | 1.2 | 4 / 0 / 4 | 3658 | 1872640 |
| p0-after-probe | 0.080 | 0.894 | 0.920 | 131382 | 1.3 | 4 / 0 / 4 | 3660 | 1873664 |
| pA-aged | 0.110 | 0.846 | 0.891 | 133867 | 1.7 | 7 / 0 / 1 | 3460 | 1771520 |
| p1-slab | 0.181 | 0.789 | 0.819 | 205886 | 1.9 | 7 / 0 / 1 | 3232 | 1655040 |
| p2-proc | 0.178 | 0.789 | 0.822 | 143438 | 2.6 | 7 / 0 / 1 | 3234 | 1655552 |
| p3-net | 0.175 | 0.789 | 0.825 | 143556 | 2.6 | 7 / 0 / 1 | 3232 | 1655040 |
| p4-cache | 0.216 | 0.753 | 0.784 | 145984 | 3.1 | 7 / 0 / 1 | 3080 | 1577216 |
| p5-before | 0.205 | 0.756 | 0.795 | 145110 | 3.0 | 7 / 0 / 1 | 3094 | 1583872 |
| p5-after-compact | 0.188 | 0.787 | 0.812 | 145164 | 2.7 | 7 / 0 / 1 | 3209 | 1643008 |

| phase | U_po (blocks with allocated non-movable pages / all) | allocated non-movable pages | 1G regions with allocated non-movable | of those blocks: labelled Movable / Unmovable / Reclaimable |
|---|---|---|---|---|
| p0-boot | 0.036 | 59296 | 2 | 0 / 134 / 12 |
| p0-after-probe | 0.036 | 59214 | 2 | 0 / 134 / 12 |
| pA-aged | 0.054 | 61672 | 6 | 0 / 184 / 36 |
| p1-slab | 0.110 | 122954 | 6 | 0 / 193 / 258 |
| p2-proc | 0.110 | 99550 | 6 | 0 / 193 / 258 |
| p3-net | 0.110 | 99766 | 6 | 0 / 194 / 258 |
| p4-cache | 0.110 | 100857 | 6 | 0 / 194 / 258 |
| p5-before | 0.110 | 100864 | 6 | 0 / 194 / 258 |
| p5-after-compact | 0.123 | 100848 | 6 | 50 / 194 / 258 |

| phase | pageblocks labelled Unmovable | Reclaimable | Movable | HighAtomic | CMA |
|---|---|---|---|---|---|
| p0-boot | 134 | 16 | 3931 | 0 | 16 |
| p0-after-probe | 134 | 16 | 3931 | 0 | 16 |
| pA-aged | 192 | 36 | 3852 | 0 | 16 |
| p1-slab | 202 | 260 | 3620 | 0 | 16 |
| p2-proc | 202 | 260 | 3620 | 0 | 16 |
| p3-net | 250 | 258 | 3572 | 0 | 16 |
| p4-cache | 250 | 258 | 3572 | 0 | 16 |
| p5-before | 250 | 258 | 3572 | 0 | 16 |
| p5-after-compact | 250 | 258 | 3623 | 0 | 16 |

| phase | label-tainted 1G regions (steer counters) / all | non-movable claims into tainted / fresh regions (cumulative) | steals into tainted / fresh / refused | non-movable-labelled blocks full / partly free / empty | non-movable blocks per region (first run) |
|---|---|---|---|---|---|
| p0-boot | 3 / 8 | 75 / 0 | 0 / 0 / 0 | 78 / 68 / 4 | 37 0 48 0 0 0 0 234 |
| p0-after-probe | 3 / 8 | 75 / 0 | 0 / 0 / 0 | 76 / 71 / 4 | 37 0 48 0 0 0 0 234 |
| pA-aged | 7 / 8 | 460 / 4 | 0 / 0 / 0 | 72 / 149 / 8 | 37 0 54 5 1 29 9 256 |
| p1-slab | 7 / 8 | 577 / 4 | 0 / 0 / 0 | 74 / 378 / 10 | 37 0 54 55 1 109 85 286 |
| p2-proc | 7 / 8 | 577 / 4 | 0 / 0 / 0 | 74 / 377 / 11 | 37 0 54 55 1 109 85 286 |
| p3-net | 7 / 8 | 601 / 4 | 0 / 0 / 0 | 74 / 378 / 57 | 37 0 54 63 1 119 107 292 |
| p4-cache | 7 / 8 | 601 / 4 | 0 / 0 / 0 | 74 / 378 / 57 | 37 0 54 63 1 119 107 292 |
| p5-before | 7 / 8 | 601 / 4 | 0 / 0 / 0 | 74 / 378 / 57 | 37 0 54 63 1 119 107 292 |
| p5-after-compact | 7 / 8 | 601 / 4 | 0 / 0 / 0 | 74 / 377 / 58 | 37 0 54 63 1 119 107 292 |

| probe | **clean 1G regions (page_owner) / all** | clean ZONE_NORMAL regions / 5 | THP success (madvise probe) | fault p50 µs | fault p99 µs | thp_fault_alloc Δ | thp_fault_fallback Δ | hugetlb 2M got/asked | hugetlb 1G got/asked (old metric, content view) |
|---|---|---|---|---|---|---|---|---|---|
| p0-boot | **6 / 8** | 4 | 1.000 | 120.5 | 157.3 | 513 | 0 | 448/448 | 3/3 |
| p5-before | **2 / 8** | 0 | 1.000 | 51.6 | 79.6 | 513 | 0 | 448/448 | 1/3 |
| p5-after-compact | **2 / 8** | 0 | 1.000 | 50.8 | 77.3 | 513 | 0 | 448/448 | 1/3 |

| extfrag event (median count per run) | count |
|---|---|
| claim-wholeblock[1<-0] order9 | 415 |
| claim-wholeblock[0<-1] order9 | 162 |
| claim-wholeblock[0<-1] order2 | 100 |
| claim-wholeblock[2<-1] order3 | 84 |
| claim-wholeblock[0<-1] order0 | 66 |
| claim-wholeblock[2<-1] order0 | 63 |
| claim-wholeblock[1<-2] order9 | 46 |
| claim-wholeblock[1<-0] order0 | 45 |
| claim-wholeblock[0<-1] order3 | 32 |
| claim-wholeblock[2<-1] order2 | 9 |
| claim-wholeblock[2<-0] order0 | 5 |
| claim-wholeblock[0<-2] order2 | 4 |

| activity (boot → p5-after-compact unless noted; median per run) | value |
|---|---|
| Δ compact_stall | 59077 |
| Δ compact_success | 43590 |
| Δ compact_fail | 15487 |
| Δ compact_daemon_wake | 405 |
| Δ pgmigrate_success | 3384971 |
| Δ pgmigrate_fail | 55765 |
| Δ allocstall_normal | 0 |
| Δ allocstall_movable | 7944 |
| Δ pgsteal_kswapd | 18099072 |
| Δ pgsteal_direct | 2836565 |
| Δ pgsteal_khugepaged | 268 |
| Δ thp_fault_alloc | 5170002 |
| Δ thp_fault_fallback | 2680 |
| Δ compact_success p5-before → p5-after-compact (explicit compact_memory) | 0 |
| Δ pgmigrate_success p5-before → p5-after-compact | 30092 |
| nr_slab_unreclaimable @ p1-slab (pages) | 11858 |
| nr_slab_reclaimable @ p1-slab (pages) | 77336 |
| nr_slab_unreclaimable @ p4-cache (pages) | 11914 |
| nr_slab_reclaimable @ p4-cache (pages) | 11642 |
| nr_slab_unreclaimable @ p5-before (pages) | 11908 |
| nr_slab_reclaimable @ p5-before (pages) | 11548 |
| PSI memory full total @ p5-before (µs) | 14296206 |
| PSI memory full accrued during p4 (µs) | 28522 |
| fragcg memory.events max / oom_kill | 3240 / 15 |

| run | U_2M p0 | U_2M p1 | U_2M p4 | U_2M p5-before | U_2M p5-after | 1G UNM p5-before | THP success p5-before | clean 1G regions p5-before | clean p5-after | 1G hugetlb p5-before (old) | 1G hugetlb p5-after (old) |
|---|---|---|---|---|---|---|---|---|---|---|---|
| run1 | 0.080 | 0.183 | 0.196 | 0.175 | 0.171 | 7 | 1.000 | 2 / 8 | 2 / 8 | 1 | 1 |
| run2 | 0.080 | 0.178 | 0.235 | 0.236 | 0.204 | 7 | 1.000 | 2 / 8 | 2 / 8 | 1 | 1 |

| page_owner @ end of run: page type in block type | pages (median) |
|---|---|
| Unmovable in Unmovable block | 78300 |
| Movable in Movable block | 64090 |
| Reclaimable in Reclaimable block | 11591 |
| Unmovable in Movable block | 10482 |
| Unmovable in CMA block | 512 |

| top non-movable allocation sites (first run) | pages | allocs |
|---|---|---|
| `Unmovable | register_early_stack <- init_page_owner <- page_ext_init` | 36940 | 36940 |
| `Unmovable | filemap_alloc_folio_noprof.part.0 <- __filemap_get_folio_mpol <- __getblk_slow` | 29587 | 29587 |
| `Unmovable | __rb_allocate_pages <- ring_buffer_resize <- __tracing_resize_ring_buffer.part.0` | 4168 | 4168 |
| `Reclaimable | alloc_buffer_head <- jbd2_journal_write_metadata_buffer <- jbd2_journal_commit_transaction` | 1091 | 1091 |
| `Unmovable | mempool_alloc_pages <- mempool_init_node <- mempool_init_noprof` | 1024 | 2 |
| `Unmovable | alloc_slab_obj_exts <- __d_alloc <- d_alloc_parallel` | 987 | 987 |
| `Reclaimable | proc_alloc_inode <- alloc_inode <- new_inode` | 948 | 237 |
| `Reclaimable | __d_alloc <- d_alloc_parallel <- __lookup_slow` | 916 | 916 |
| `Reclaimable | xas_alloc <- xas_create <- xas_store` | 716 | 179 |
| `Unmovable | __kernfs_new_node <- kernfs_new_node <- __kernfs_create_file` | 706 | 706 |
| `Unmovable | alloc_large_system_hash <- tcp_init <- inet_init` | 640 | 640 |
| `Reclaimable | ext4_alloc_inode <- alloc_inode <- iget_locked` | 600 | 75 |
| `Unmovable | copy_process <- kernel_clone <- kernel_thread` | 581 | 392 |
| `Unmovable | copy_process <- kernel_clone <- __do_sys_clone3` | 566 | 146 |
| `Unmovable | register_dummy_stack <- init_page_owner <- page_ext_init` | 560 | 149 |

| extfrag events per phase (median per run) | claim by movable | claim by non-movable |
|---|---|---|
| p1 | 0 | 116 |
| p3 | 0 | 24 |

workload sanity: compiles in phase 2 median 10846

### arm `steerpackagecap` — 2 run(s): run1, run2

kernel: `arm=steerpackagecap mem=8G kernel=/raid/ziy/build/linux-steer/arch/arm64/boot/Image`

| phase | U_2M (unmovable-block frac) | A_2M now | A_2M after perfect compaction | unmovable pages | scatter | 1G regions UNM / MOV / FREE | free 2M blocks (pagetypeinfo) | nr_free_pages_blocks |
|---|---|---|---|---|---|---|---|---|
| p0-boot | 0.079 | 0.893 | 0.921 | 134189 | 1.2 | 4 / 0 / 4 | 3659 | 1873408 |
| p0-after-probe | 0.079 | 0.895 | 0.921 | 131250 | 1.3 | 4 / 0 / 4 | 3664 | 1876224 |
| pA-aged | 0.109 | 0.839 | 0.891 | 134366 | 1.7 | 7 / 0 / 1 | 3432 | 1756928 |
| p1-slab | 0.186 | 0.780 | 0.814 | 212186 | 1.8 | 7 / 0 / 1 | 3194 | 1635584 |
| p2-proc | 0.184 | 0.780 | 0.816 | 145276 | 2.7 | 7 / 0 / 1 | 3196 | 1636608 |
| p3-net | 0.186 | 0.780 | 0.814 | 145402 | 2.7 | 7 / 0 / 1 | 3195 | 1635840 |
| p4-cache | 0.188 | 0.713 | 0.812 | 146130 | 2.7 | 7 / 0 / 1 | 2904 | 1485568 |
| p5-before | 0.179 | 0.715 | 0.821 | 146082 | 2.6 | 7 / 0 / 1 | 2928 | 1499392 |
| p5-after-compact | 0.174 | 0.801 | 0.826 | 146078 | 2.5 | 7 / 0 / 1 | 3267 | 1672704 |

| phase | U_po (blocks with allocated non-movable pages / all) | allocated non-movable pages | 1G regions with allocated non-movable | of those blocks: labelled Movable / Unmovable / Reclaimable |
|---|---|---|---|---|
| p0-boot | 0.036 | 59266 | 2 | 0 / 134 / 12 |
| p0-after-probe | 0.036 | 59189 | 2 | 0 / 134 / 12 |
| pA-aged | 0.051 | 61903 | 6 | 0 / 176 / 32 |
| p1-slab | 0.110 | 144656 | 6 | 0 / 190 / 260 |
| p2-proc | 0.110 | 98343 | 6 | 0 / 190 / 258 |
| p3-net | 0.110 | 98542 | 6 | 0 / 192 / 258 |
| p4-cache | 0.110 | 99212 | 6 | 0 / 192 / 258 |
| p5-before | 0.110 | 99197 | 6 | 0 / 192 / 258 |
| p5-after-compact | 0.121 | 99198 | 6 | 46 / 191 / 258 |

| phase | pageblocks labelled Unmovable | Reclaimable | Movable | HighAtomic | CMA |
|---|---|---|---|---|---|
| p0-boot | 134 | 15 | 3932 | 0 | 16 |
| p0-after-probe | 134 | 15 | 3932 | 0 | 16 |
| pA-aged | 184 | 34 | 3866 | 0 | 16 |
| p1-slab | 198 | 263 | 3622 | 0 | 16 |
| p2-proc | 199 | 263 | 3621 | 0 | 16 |
| p3-net | 245 | 261 | 3577 | 0 | 16 |
| p4-cache | 245 | 261 | 3577 | 0 | 16 |
| p5-before | 245 | 261 | 3577 | 0 | 16 |
| p5-after-compact | 245 | 261 | 3622 | 0 | 16 |

| phase | label-tainted 1G regions (steer counters) / all | non-movable claims into tainted / fresh regions (cumulative) | steals into tainted / fresh / refused | non-movable-labelled blocks full / partly free / empty | non-movable blocks per region (first run) |
|---|---|---|---|---|---|
| p0-boot | 3 / 8 | 74 / 0 | 0 / 0 / 0 | 80 / 66 / 3 | 37 0 48 0 0 0 0 234 |
| p0-after-probe | 3 / 8 | 74 / 0 | 0 / 0 / 0 | 77 / 69 / 3 | 37 0 48 0 0 0 0 234 |
| pA-aged | 7 / 8 | 884 / 4 | 0 / 0 / 0 | 70 / 138 / 8 | 37 0 55 1 7 12 23 246 |
| p1-slab | 7 / 8 | 1006 / 4 | 0 / 0 / 0 | 70 / 380 / 10 | 37 0 55 1 37 116 103 274 |
| p2-proc | 7 / 8 | 1006 / 4 | 0 / 0 / 0 | 72 / 376 / 12 | 37 0 55 1 37 116 103 274 |
| p3-net | 7 / 8 | 1028 / 4 | 0 / 0 / 0 | 71 / 378 / 54 | 37 0 55 1 63 122 107 274 |
| p4-cache | 7 / 8 | 1028 / 4 | 0 / 0 / 0 | 72 / 378 / 54 | 37 0 55 1 63 122 107 274 |
| p5-before | 7 / 8 | 1028 / 4 | 0 / 0 / 0 | 72 / 378 / 54 | 37 0 55 1 63 122 107 274 |
| p5-after-compact | 7 / 8 | 1028 / 4 | 0 / 0 / 0 | 72 / 378 / 55 | 37 0 55 1 63 122 107 274 |

| probe | **clean 1G regions (page_owner) / all** | clean ZONE_NORMAL regions / 5 | THP success (madvise probe) | fault p50 µs | fault p99 µs | thp_fault_alloc Δ | thp_fault_fallback Δ | hugetlb 2M got/asked | hugetlb 1G got/asked (old metric, content view) |
|---|---|---|---|---|---|---|---|---|---|
| p0-boot | **6 / 8** | 4 | 1.000 | 144.9 | 197.2 | 513 | 0 | 448/448 | 3/3 |
| p5-before | **2 / 8** | 0 | 1.000 | 49.1 | 67.8 | 513 | 0 | 448/448 | 1/3 |
| p5-after-compact | **2 / 8** | 0 | 1.000 | 49.4 | 70.7 | 513 | 0 | 448/448 | 1/3 |

| extfrag event (median count per run) | count |
|---|---|
| claim-wholeblock[1<-0] order9 | 846 |
| claim-wholeblock[0<-1] order2 | 322 |
| claim-wholeblock[0<-1] order0 | 163 |
| claim-wholeblock[0<-1] order9 | 156 |
| claim-wholeblock[1<-2] order9 | 101 |
| claim-wholeblock[2<-1] order3 | 96 |
| claim-wholeblock[2<-1] order0 | 94 |
| claim-wholeblock[1<-0] order0 | 88 |
| claim-wholeblock[0<-1] order3 | 64 |
| claim-wholeblock[2<-0] order0 | 20 |
| claim-wholeblock[0<-2] order2 | 10 |
| claim-wholeblock[2<-1] order2 | 8 |

| activity (boot → p5-after-compact unless noted; median per run) | value |
|---|---|
| Δ compact_stall | 57748 |
| Δ compact_success | 43008 |
| Δ compact_fail | 14739 |
| Δ compact_daemon_wake | 433 |
| Δ pgmigrate_success | 3336543 |
| Δ pgmigrate_fail | 48144 |
| Δ allocstall_normal | 0 |
| Δ allocstall_movable | 7502 |
| Δ pgsteal_kswapd | 18408116 |
| Δ pgsteal_direct | 2641402 |
| Δ pgsteal_khugepaged | 2048 |
| Δ thp_fault_alloc | 5214050 |
| Δ thp_fault_fallback | 2556 |
| Δ compact_success p5-before → p5-after-compact (explicit compact_memory) | 0 |
| Δ pgmigrate_success p5-before → p5-after-compact | 38114 |
| nr_slab_unreclaimable @ p1-slab (pages) | 12156 |
| nr_slab_reclaimable @ p1-slab (pages) | 78952 |
| nr_slab_unreclaimable @ p4-cache (pages) | 12119 |
| nr_slab_reclaimable @ p4-cache (pages) | 13783 |
| nr_slab_unreclaimable @ p5-before (pages) | 12062 |
| nr_slab_reclaimable @ p5-before (pages) | 12854 |
| PSI memory full total @ p5-before (µs) | 13824712 |
| PSI memory full accrued during p4 (µs) | 22828 |
| fragcg memory.events max / oom_kill | 2282 / 6 |

| run | U_2M p0 | U_2M p1 | U_2M p4 | U_2M p5-before | U_2M p5-after | 1G UNM p5-before | THP success p5-before | clean 1G regions p5-before | clean p5-after | 1G hugetlb p5-before (old) | 1G hugetlb p5-after (old) |
|---|---|---|---|---|---|---|---|---|---|---|---|
| run1 | 0.078 | 0.185 | 0.198 | 0.176 | 0.172 | 7 | 1.000 | 2 / 8 | 2 / 8 | 1 | 1 |
| run2 | 0.079 | 0.186 | 0.178 | 0.181 | 0.177 | 7 | 1.000 | 2 / 8 | 2 / 8 | 1 | 1 |

| page_owner @ end of run: page type in block type | pages (median) |
|---|---|
| Unmovable in Unmovable block | 74362 |
| Movable in Movable block | 69032 |
| Reclaimable in Reclaimable block | 12874 |
| Unmovable in Movable block | 11458 |
| Unmovable in CMA block | 512 |
| Reclaimable in Unmovable block | 30 |

| top non-movable allocation sites (first run) | pages | allocs |
|---|---|---|
| `Unmovable | register_early_stack <- init_page_owner <- page_ext_init` | 36940 | 36940 |
| `Unmovable | filemap_alloc_folio_noprof.part.0 <- __filemap_get_folio_mpol <- __getblk_slow` | 26705 | 26705 |
| `Unmovable | __rb_allocate_pages <- ring_buffer_resize <- __tracing_resize_ring_buffer.part.0` | 4169 | 4169 |
| `Reclaimable | __d_alloc <- d_alloc_parallel <- __lookup_slow` | 2363 | 2363 |
| `Reclaimable | proc_alloc_inode <- alloc_inode <- new_inode` | 2352 | 588 |
| `Unmovable | alloc_slab_obj_exts <- __d_alloc <- d_alloc_parallel` | 1451 | 1451 |
| `Reclaimable | alloc_buffer_head <- jbd2_journal_write_metadata_buffer <- jbd2_journal_commit_transaction` | 1120 | 1120 |
| `Unmovable | mempool_alloc_pages <- mempool_init_node <- mempool_init_noprof` | 1024 | 2 |
| `Unmovable | __kernfs_new_node <- kernfs_new_node <- __kernfs_create_file` | 721 | 721 |
| `Reclaimable | __d_alloc <- d_alloc_parallel <- lookup_open` | 715 | 715 |
| `Reclaimable | ext4_alloc_inode <- alloc_inode <- new_inode` | 712 | 89 |
| `Reclaimable | xas_alloc <- xas_create <- xas_store` | 684 | 171 |
| `Unmovable | alloc_large_system_hash <- tcp_init <- inet_init` | 640 | 640 |
| `Reclaimable | alloc_inode <- iget_locked <- kernfs_get_inode` | 636 | 159 |
| `Unmovable | copy_process <- kernel_clone <- kernel_thread` | 569 | 401 |

| extfrag events per phase (median per run) | claim by movable | claim by non-movable | claim-partial by non-movable | steal by movable |
|---|---|---|---|---|
| p1 | 0 | 122 | 0 | 0 |
| p3 | 0 | 23 | 0 | 0 |

workload sanity: compiles in phase 2 median 10729



## Per-region taint (taint_table.py)

Cells: blocks with non-movable content (kpageflags, includes pcp-held pages) / page_owner non-movable pages / distinct blocks with such pages {labels of those blocks: U Unmovable, R Reclaimable, M Movable, C CMA}.

#### `baseagecap/run1`

| region | p0-boot | pA-aged | p1-slab | p5-before | p5-after-compact |
|---|---|---|---|---|---|
| *(content blocks / po nm pages / po nm blocks {labels})* | | | | | |
| 1 | 29 / 0 / 0 | 29 / 0 / 0 | 29 / 0 / 0 | 29 / 0 / 0 | 29 / 0 / 0 |
| 3 | 33 / 512 / 1 {C1} | 34 / 516 / 2 {C1 U1} | 34 / 516 / 2 {C1 U1} | 34 / 516 / 2 {C1 U1} | 34 / 516 / 2 {C1 U1} |
| 4 | 203 / 58694 / 147 {R13 U134} | 182 / 58074 / 154 {R13 U141} | 210 / 79487 / 182 {R41 U141} | 222 / 79365 / 183 {R41 U142} | 190 / 66148 / 183 {R41 U142} |
| 5 | — | 49 / 1147 / 19 {R4 U15} | 105 / 19720 / 75 {R56 U19} | 105 / 19721 / 75 {R56 U19} | 88 / 13732 / 75 {R56 U19} |
| 6 | — | 58 / 630 / 14 {R6 U8} | 120 / 18321 / 74 {R64 U10} | 123 / 18415 / 74 {R64 U10} | 90 / 14984 / 74 {R64 U10} |
| 7 | — | 64 / 997 / 23 {R8 U15} | 111 / 18888 / 71 {R54 U17} | 113 / 19003 / 71 {R54 U17} | 96 / 16017 / 71 {R54 U17} |
| 8 | 84 / 0 / 0 | 253 / 286 / 6 {R3 U3} | 289 / 9907 / 43 {R38 U5} | 258 / 9991 / 43 {R38 U5} | 268 / 9995 / 43 {R38 U5} |
| **regions tainted** | content 4, page_owner 2 | content 7, page_owner 6 | content 7, page_owner 6 | content 7, page_owner 6 | content 7, page_owner 6 |

#### `baseagecap/run2`

| region | p0-boot | pA-aged | p1-slab | p5-before | p5-after-compact |
|---|---|---|---|---|---|
| *(content blocks / po nm pages / po nm blocks {labels})* | | | | | |
| 1 | 29 / 0 / 0 | 30 / 8 / 1 {U1} | 30 / 8 / 1 {U1} | 30 / 8 / 1 {U1} | 30 / 8 / 1 {U1} |
| 3 | 33 / 512 / 1 {C1} | 33 / 512 / 1 {C1} | 33 / 512 / 1 {C1} | 33 / 512 / 1 {C1} | 33 / 512 / 1 {C1} |
| 4 | 198 / 58644 / 145 {R11 U134} | 176 / 58420 / 161 {R15 U146} | 188 / 73436 / 175 {R29 U146} | 197 / 73435 / 177 {R29 U148} | 179 / 59692 / 177 {R29 U148} |
| 5 | — | 45 / 807 / 14 {R4 U10} | 95 / 7185 / 64 {R52 U12} | 101 / 7215 / 64 {R52 U12} | 74 / 3524 / 64 {R52 U12} |
| 6 | — | 47 / 969 / 20 {R7 U13} | 92 / 8559 / 65 {R49 U16} | 98 / 8665 / 65 {R49 U16} | 70 / 3668 / 64 {R49 U15} |
| 7 | — | 57 / 689 / 17 {R8 U9} | 108 / 7556 / 67 {R54 U13} | 116 / 7650 / 68 {R54 U14} | 89 / 4169 / 68 {R54 U14} |
| 8 | 84 / 0 / 0 | 240 / 139 / 3 {R1 U2} | 327 / 5007 / 87 {R83 U4} | 319 / 5036 / 87 {R83 U4} | 325 / 5035 / 87 {R83 U4} |
| **regions tainted** | content 4, page_owner 2 | content 7, page_owner 7 | content 7, page_owner 7 | content 7, page_owner 7 | content 7, page_owner 7 |

#### `steeragecap/run1`

| region | p0-boot | pA-aged | p1-slab | p5-before | p5-after-compact |
|---|---|---|---|---|---|
| *(content blocks / po nm pages / po nm blocks {labels})* | | | | | |
| 1 | 29 / 0 / 0 | 29 / 0 / 0 | 29 / 0 / 0 | 29 / 0 / 0 | 29 / 0 / 0 |
| 3 | 33 / 512 / 1 {C1} | 35 / 517 / 3 {C1 R1 U1} | 35 / 517 / 3 {C1 R1 U1} | 35 / 517 / 3 {C1 R1 U1} | 35 / 517 / 3 {C1 R1 U1} |
| 4 | 59 / 0 / 0 | 21 / 238 / 5 {U5} | 70 / 3918 / 53 {R43 U10} | 75 / 3933 / 53 {R43 U10} | 57 / 1479 / 52 {R43 U9} |
| 5 | — | 17 / 28 / 1 {U1} | 16 / 403 / 1 {U1} | 30 / 415 / 1 {U1} | 7 / 56 / 1 {U1} |
| 6 | — | 50 / 1490 / 29 {R10 U19} | 129 / 9742 / 109 {R90 U19} | 133 / 9945 / 109 {R90 U19} | 118 / 3545 / 109 {R90 U19} |
| 7 | — | 57 / 441 / 9 {R7 U2} | 137 / 3313 / 84 {R80 U4} | 136 / 3321 / 85 {R80 U5} | 108 / 2086 / 85 {R80 U5} |
| 8 | 230 / 58772 / 146 {R12 U134} | 375 / 58935 / 172 {R16 U156} | 408 / 78465 / 202 {R44 U158} | 407 / 78478 / 203 {R44 U159} | 408 / 78474 / 203 {R44 U159} |
| **regions tainted** | content 4, page_owner 2 | content 7, page_owner 6 | content 7, page_owner 6 | content 7, page_owner 6 | content 7, page_owner 6 |
- p0-boot: steer: nm blocks/region `37 0 48 0 0 0 0 234` (3 tainted); claims tainted/fresh 75/0; steals tainted/fresh/refused 0/0/0
- pA-aged: steer: nm blocks/region `37 0 54 5 1 29 9 256` (7 tainted); claims tainted/fresh 452/5; steals tainted/fresh/refused 0/0/0
- p1-slab: steer: nm blocks/region `37 0 54 55 1 109 85 286` (7 tainted); claims tainted/fresh 570/5; steals tainted/fresh/refused 0/0/0
- p5-before: steer: nm blocks/region `37 0 54 63 1 119 107 292` (7 tainted); claims tainted/fresh 593/5; steals tainted/fresh/refused 0/0/0
- p5-after-compact: steer: nm blocks/region `37 0 54 63 1 119 107 292` (7 tainted); claims tainted/fresh 593/5; steals tainted/fresh/refused 0/0/0

#### `steeragecap/run2`

| region | p0-boot | pA-aged | p1-slab | p5-before | p5-after-compact |
|---|---|---|---|---|---|
| *(content blocks / po nm pages / po nm blocks {labels})* | | | | | |
| 1 | 29 / 0 / 0 | 29 / 0 / 0 | 29 / 0 / 0 | 29 / 0 / 0 | 29 / 0 / 0 |
| 3 | 33 / 512 / 1 {C1} | 34 / 516 / 2 {C1 U1} | 34 / 516 / 2 {C1 U1} | 34 / 516 / 2 {C1 U1} | 34 / 516 / 2 {C1 U1} |
| 4 | 58 / 0 / 0 | 48 / 724 / 12 {R1 U11} | 140 / 9274 / 98 {R85 U13} | 196 / 9827 / 98 {R85 U13} | 165 / 5385 / 98 {R85 U13} |
| 5 | — | 46 / 207 / 6 {R4 U2} | 50 / 1054 / 6 {R4 U2} | 115 / 1090 / 6 {R4 U2} | 73 / 478 / 6 {R4 U2} |
| 6 | — | 46 / 473 / 10 {R5 U5} | 88 / 5974 / 49 {R39 U10} | 134 / 6311 / 49 {R39 U10} | 96 / 3197 / 49 {R39 U10} |
| 7 | — | 45 / 744 / 19 {R9 U10} | 144 / 8754 / 111 {R99 U12} | 182 / 9191 / 111 {R99 U12} | 159 / 6823 / 111 {R99 U12} |
| 8 | 231 / 58802 / 147 {R13 U134} | 380 / 59028 / 175 {R20 U155} | 396 / 77948 / 185 {R30 U155} | 405 / 78200 / 185 {R30 U155} | 404 / 78187 / 185 {R30 U155} |
| **regions tainted** | content 4, page_owner 2 | content 7, page_owner 6 | content 7, page_owner 6 | content 7, page_owner 6 | content 7, page_owner 6 |
- p0-boot: steer: nm blocks/region `37 0 48 0 0 0 0 234` (3 tainted); claims tainted/fresh 75/0; steals tainted/fresh/refused 0/0/0
- pA-aged: steer: nm blocks/region `37 0 61 12 6 10 19 259` (7 tainted); claims tainted/fresh 469/4; steals tainted/fresh/refused 0/0/0
- p1-slab: steer: nm blocks/region `37 0 61 98 6 52 111 269` (7 tainted); claims tainted/fresh 584/4; steals tainted/fresh/refused 0/0/0
- p5-before: steer: nm blocks/region `37 0 61 110 6 78 121 269` (7 tainted); claims tainted/fresh 609/4; steals tainted/fresh/refused 0/0/0
- p5-after-compact: steer: nm blocks/region `37 0 61 110 6 78 121 269` (7 tainted); claims tainted/fresh 609/4; steals tainted/fresh/refused 0/0/0

#### `steerpackagecap/run1`

| region | p0-boot | pA-aged | p1-slab | p5-before | p5-after-compact |
|---|---|---|---|---|---|
| *(content blocks / po nm pages / po nm blocks {labels})* | | | | | |
| 1 | 29 / 0 / 0 | 29 / 0 / 0 | 29 / 0 / 0 | 29 / 0 / 0 | 29 / 0 / 0 |
| 3 | 33 / 512 / 1 {C1} | 35 / 517 / 3 {C1 U2} | 35 / 517 / 3 {C1 U2} | 35 / 517 / 3 {C1 U2} | 35 / 517 / 3 {C1 U2} |
| 4 | 58 / 0 / 0 | 45 / 31 / 1 {U1} | 46 / 396 / 1 {U1} | 64 / 406 / 1 {U1} | 19 / 54 / 1 {U1} |
| 5 | — | 58 / 288 / 7 {R6 U1} | 87 / 2790 / 33 {R28 U5} | 107 / 2805 / 33 {R28 U5} | 41 / 1409 / 33 {R28 U5} |
| 6 | — | 48 / 838 / 12 {R2 U10} | 157 / 8146 / 116 {R106 U10} | 172 / 8135 / 116 {R106 U10} | 126 / 4792 / 116 {R106 U10} |
| 7 | — | 64 / 1117 / 23 {R9 U14} | 148 / 11279 / 102 {R77 U25} | 164 / 11458 / 102 {R77 U25} | 131 / 5355 / 102 {R77 U25} |
| 8 | 231 / 58752 / 147 {R13 U134} | 356 / 59119 / 162 {R15 U147} | 391 / 74797 / 190 {R43 U147} | 395 / 74766 / 190 {R43 U147} | 395 / 74757 / 190 {R43 U147} |
| **regions tainted** | content 4, page_owner 2 | content 7, page_owner 6 | content 7, page_owner 6 | content 7, page_owner 6 | content 7, page_owner 6 |
- p0-boot: steer: nm blocks/region `37 0 48 0 0 0 0 234` (3 tainted); claims tainted/fresh 75/0; steals tainted/fresh/refused 0/0/0
- pA-aged: steer: nm blocks/region `37 0 55 1 7 12 23 246` (7 tainted); claims tainted/fresh 855/4; steals tainted/fresh/refused 0/0/0
- p1-slab: steer: nm blocks/region `37 0 55 1 37 116 103 274` (7 tainted); claims tainted/fresh 976/4; steals tainted/fresh/refused 0/0/0
- p5-before: steer: nm blocks/region `37 0 55 1 63 122 107 274` (7 tainted); claims tainted/fresh 996/4; steals tainted/fresh/refused 0/0/0
- p5-after-compact: steer: nm blocks/region `37 0 55 1 63 122 107 274` (7 tainted); claims tainted/fresh 996/4; steals tainted/fresh/refused 0/0/0

#### `steerpackagecap/run2`

| region | p0-boot | pA-aged | p1-slab | p5-before | p5-after-compact |
|---|---|---|---|---|---|
| *(content blocks / po nm pages / po nm blocks {labels})* | | | | | |
| 1 | 29 / 0 / 0 | 29 / 0 / 0 | 29 / 0 / 0 | 29 / 0 / 0 | 29 / 0 / 0 |
| 3 | 33 / 512 / 1 {C1} | 35 / 515 / 3 {C1 U2} | 34 / 513 / 2 {C1 U1} | 34 / 513 / 2 {C1 U1} | 34 / 513 / 2 {C1 U1} |
| 4 | 55 / 0 / 0 | 41 / 366 / 8 {U8} | 97 / 6942 / 66 {R54 U12} | 101 / 7095 / 66 {R54 U12} | 75 / 3469 / 65 {R54 U11} |
| 5 | — | 38 / 799 / 10 {R1 U9} | 146 / 9531 / 120 {R105 U15} | 156 / 9758 / 122 {R105 U17} | 130 / 5446 / 122 {R105 U17} |
| 6 | — | 43 / 351 / 6 {R4 U2} | 45 / 1054 / 6 {R4 U2} | 60 / 1093 / 6 {R4 U2} | 28 / 549 / 6 {R4 U2} |
| 7 | — | 64 / 888 / 23 {R15 U8} | 139 / 8239 / 95 {R83 U12} | 137 / 8415 / 96 {R83 U13} | 107 / 5223 / 96 {R83 U13} |
| 8 | 229 / 58763 / 145 {R11 U134} | 378 / 58988 / 160 {R12 U148} | 393 / 73477 / 164 {R16 U148} | 386 / 73442 / 164 {R16 U148} | 389 / 73411 / 164 {R16 U148} |
| **regions tainted** | content 4, page_owner 2 | content 7, page_owner 6 | content 7, page_owner 6 | content 7, page_owner 6 | content 7, page_owner 6 |
- p0-boot: steer: nm blocks/region `37 0 48 0 0 0 0 232` (3 tainted); claims tainted/fresh 74/0; steals tainted/fresh/refused 0/0/0
- pA-aged: steer: nm blocks/region `37 0 59 9 10 6 23 244` (7 tainted); claims tainted/fresh 912/4; steals tainted/fresh/refused 0/0/0
- p1-slab: steer: nm blocks/region `37 0 60 69 120 6 95 248` (7 tainted); claims tainted/fresh 1035/4; steals tainted/fresh/refused 0/0/0
- p5-before: steer: nm blocks/region `37 0 60 91 138 6 107 248` (7 tainted); claims tainted/fresh 1061/4; steals tainted/fresh/refused 0/0/0
- p5-after-compact: steer: nm blocks/region `37 0 60 91 138 6 107 248` (7 tainted); claims tainted/fresh 1061/4; steals tainted/fresh/refused 0/0/0

## Phase-A sampler series (age_series.py)

Samples are taken while the churn runs, so the page_owner counts include live transient pages (kernel stacks, page tables, buffer heads of the running stressors); the `pA-aged` snapshot above is taken after the churn ends and caches are dropped. "Normal free o9 / o10": free Movable+other buddies of order 9 and 10 in ZONE_NORMAL (buddyinfo).

#### `baseagecap/run1` — 12 samples

| t (min) | regions: page_owner / content | po nm pages per region | Normal free o9 / o10 | steer claims tainted / fresh | steals tainted / fresh |
|---|---|---|---|---|---|
| 0 | 7 / 7 | 1:235 3:512 4:63089 5:2494 6:940 7:2905 8:534 | 472 / 247 | — / — | — / — |
| 15 | 6 / 8 | 3:512 4:62593 5:2100 6:1904 7:2812 8:624 | 0 / 0 | — / — | — / — |
| 30 | 6 / 8 | 3:512 4:63080 5:2416 6:960 7:2597 8:542 | 0 / 0 | — / — | — / — |
| 45 | 6 / 8 | 3:512 4:61535 5:2401 6:1075 7:2454 8:771 | 0 / 1 | — / — | — / — |
| 60 | 6 / 8 | 3:512 4:61133 5:2696 6:1890 7:2319 8:871 | 1 / 134 | — / — | — / — |
| 76 | 6 / 8 | 3:512 4:63192 5:2177 6:1877 7:2581 8:941 | 149 / 198 | — / — | — / — |
| 91 | 6 / 8 | 3:516 4:63389 5:2801 6:1064 7:3455 8:481 | 0 / 0 | — / — | — / — |
| 106 | 6 / 8 | 3:516 4:62539 5:2554 6:1007 7:2685 8:584 | 347 / 171 | — / — | — / — |
| 121 | 6 / 8 | 3:516 4:62087 5:2801 6:1910 7:2355 8:720 | 523 / 195 | — / — | — / — |
| 136 | 6 / 8 | 3:516 4:62341 5:2760 6:1108 7:3254 8:722 | 0 / 0 | — / — | — / — |
| 151 | 6 / 8 | 3:516 4:63254 5:2169 6:1628 7:2774 8:640 | 390 / 130 | — / — | — / — |
| 167 | 6 / 8 | 3:516 4:62581 5:2583 6:1499 7:3464 8:790 | 0 / 182 | — / — | — / — |

#### `baseagecap/run2` — 12 samples

| t (min) | regions: page_owner / content | po nm pages per region | Normal free o9 / o10 | steer claims tainted / fresh | steals tainted / fresh |
|---|---|---|---|---|---|
| 0 | 6 / 7 | 3:512 4:64778 5:1649 6:2610 7:931 8:38 | 2 / 12 | — / — | — / — |
| 15 | 6 / 8 | 3:512 4:63011 5:2133 6:2151 7:1682 8:146 | 0 / 0 | — / — | — / — |
| 30 | 7 / 8 | 1:12 3:512 4:62019 5:1774 6:1830 7:1671 8:280 | 1 / 0 | — / — | — / — |
| 45 | 7 / 8 | 1:8 3:512 4:64233 5:1918 6:2070 7:2288 8:255 | 0 / 54 | — / — | — / — |
| 60 | 7 / 8 | 1:8 3:512 4:63519 5:2232 6:2806 7:1819 8:209 | 0 / 0 | — / — | — / — |
| 76 | 7 / 8 | 1:8 3:512 4:63441 5:1369 6:2299 7:1323 8:417 | 0 / 0 | — / — | — / — |
| 91 | 7 / 8 | 1:8 3:512 4:64594 5:1546 6:1983 7:2272 8:327 | 74 / 34 | — / — | — / — |
| 106 | 7 / 8 | 1:8 3:512 4:62296 5:2272 6:2862 7:1575 8:228 | 1 / 0 | — / — | — / — |
| 121 | 7 / 8 | 1:8 3:512 4:63088 5:2292 6:2038 7:1389 8:265 | 194 / 247 | — / — | — / — |
| 136 | 7 / 8 | 1:8 3:512 4:62585 5:1788 6:2502 7:1664 8:195 | 0 / 0 | — / — | — / — |
| 151 | 7 / 8 | 1:8 3:512 4:63532 5:1952 6:2899 7:1744 8:435 | 0 / 0 | — / — | — / — |
| 167 | 8 / 8 | 1:8 2:1 3:512 4:63510 5:1721 6:2386 7:1362 8:262 | 0 / 0 | — / — | — / — |

#### `steeragecap/run1` — 12 samples

| t (min) | regions: page_owner / content | po nm pages per region | Normal free o9 / o10 | steer claims tainted / fresh | steals tainted / fresh |
|---|---|---|---|---|---|
| 0 | 5 / 7 | 3:512 4:135 6:3333 7:723 8:67329 | 2 / 221 | 106 / 3 | 0 / 0 |
| 15 | 5 / 8 | 3:512 4:984 6:2548 7:651 8:63776 | 0 / 0 | 150 / 3 | 0 / 0 |
| 30 | 5 / 8 | 3:516 4:651 6:3284 7:1090 8:66493 | 84 / 222 | 181 / 3 | 0 / 0 |
| 45 | 5 / 8 | 3:516 4:723 6:2911 7:645 8:65695 | 1 / 50 | 205 / 4 | 0 / 0 |
| 60 | 6 / 8 | 3:516 4:698 5:119 6:2423 7:1292 8:63248 | 0 / 0 | 235 / 5 | 0 / 0 |
| 76 | 6 / 8 | 3:516 4:700 5:38 6:3138 7:1299 8:63746 | 0 / 0 | 259 / 5 | 0 / 0 |
| 91 | 6 / 8 | 3:517 4:621 5:79 6:3608 7:1468 8:63779 | 1 / 7 | 295 / 5 | 0 / 0 |
| 106 | 6 / 8 | 3:525 4:708 5:31 6:3541 7:696 8:63780 | 1 / 0 | 326 / 5 | 0 / 0 |
| 121 | 6 / 8 | 3:517 4:709 5:111 6:3507 7:813 8:64569 | 0 / 0 | 353 / 5 | 0 / 0 |
| 136 | 6 / 7 | 3:517 4:478 5:81 6:3307 7:758 8:66168 | 473 / 295 | 379 / 5 | 0 / 0 |
| 151 | 6 / 8 | 3:1029 4:677 5:89 6:3094 7:1671 8:63585 | 0 / 0 | 409 / 5 | 0 / 0 |
| 167 | 6 / 8 | 3:517 4:610 5:42 6:3229 7:1318 8:63760 | 0 / 0 | 430 / 5 | 0 / 0 |

#### `steeragecap/run2` — 12 samples

| t (min) | regions: page_owner / content | po nm pages per region | Normal free o9 / o10 | steer claims tainted / fresh | steals tainted / fresh |
|---|---|---|---|---|---|
| 0 | 6 / 7 | 3:512 4:951 5:573 6:1400 7:1296 8:62846 | 78 / 248 | 107 / 4 | 0 / 0 |
| 15 | 6 / 8 | 3:512 4:1332 5:321 6:880 7:1432 8:63413 | 0 / 0 | 150 / 4 | 0 / 0 |
| 30 | 6 / 8 | 3:512 4:1459 5:488 6:1241 7:1618 8:63419 | 439 / 218 | 182 / 4 | 0 / 0 |
| 45 | 6 / 7 | 3:516 4:1424 5:515 6:1026 7:1460 8:64861 | 0 / 0 | 206 / 4 | 0 / 0 |
| 60 | 6 / 8 | 3:516 4:1486 5:494 6:1080 7:1609 8:64078 | 7 / 0 | 228 / 4 | 0 / 0 |
| 76 | 6 / 8 | 3:516 4:1291 5:497 6:1060 7:2372 8:62615 | 0 / 0 | 254 / 4 | 0 / 0 |
| 91 | 6 / 8 | 3:516 4:987 5:533 6:1454 7:1937 8:64362 | 1 / 1 | 289 / 4 | 0 / 0 |
| 106 | 6 / 8 | 3:517 4:1146 5:414 6:1017 7:2182 8:65006 | 1 / 1 | 326 / 4 | 0 / 0 |
| 121 | 6 / 8 | 3:516 4:1260 5:588 6:1029 7:1551 8:66497 | 0 / 44 | 349 / 4 | 0 / 0 |
| 136 | 6 / 8 | 3:516 4:1349 5:524 6:976 7:2300 8:64653 | 150 / 270 | 377 / 4 | 0 / 0 |
| 151 | 6 / 8 | 3:516 4:1654 5:326 6:1148 7:1764 8:65799 | 97 / 216 | 399 / 4 | 0 / 0 |
| 167 | 6 / 8 | 3:516 4:1488 5:573 6:1551 7:2486 8:64132 | 0 / 0 | 432 / 4 | 0 / 0 |

#### `steerpackagecap/run1` — 12 samples

| t (min) | regions: page_owner / content | po nm pages per region | Normal free o9 / o10 | steer claims tainted / fresh | steals tainted / fresh |
|---|---|---|---|---|---|
| 0 | 6 / 7 | 3:512 4:72 5:402 6:1739 7:3073 8:63680 | 1 / 22 | 104 / 4 | 0 / 0 |
| 15 | 6 / 8 | 3:526 4:20 5:561 6:1624 7:2508 8:62529 | 17 / 97 | 195 / 4 | 0 / 0 |
| 30 | 6 / 8 | 3:528 4:108 5:503 6:2053 7:2277 8:62570 | 0 / 0 | 266 / 4 | 0 / 0 |
| 45 | 6 / 8 | 3:524 4:222 5:614 6:1766 7:3044 8:63339 | 1 / 166 | 310 / 4 | 0 / 0 |
| 60 | 6 / 8 | 3:524 4:143 5:946 6:1565 7:2272 8:66448 | 320 / 262 | 365 / 4 | 0 / 0 |
| 76 | 6 / 8 | 3:516 4:10 5:933 6:1916 7:2428 8:63558 | 0 / 0 | 445 / 4 | 0 / 0 |
| 91 | 6 / 8 | 3:516 4:43 5:1489 6:1362 7:2345 8:64477 | 0 / 205 | 526 / 4 | 0 / 0 |
| 106 | 6 / 8 | 3:516 4:48 5:649 6:1725 7:2403 8:63645 | 0 / 0 | 572 / 4 | 0 / 0 |
| 121 | 6 / 8 | 3:516 4:60 5:559 6:1625 7:3777 8:65762 | 1 / 0 | 612 / 4 | 0 / 0 |
| 136 | 6 / 8 | 3:516 4:30 5:673 6:1938 7:2641 8:66170 | 4 / 5 | 681 / 4 | 0 / 0 |
| 151 | 6 / 8 | 3:517 4:94 5:823 6:1963 7:3240 8:63340 | 114 / 31 | 752 / 4 | 0 / 0 |
| 167 | 6 / 8 | 3:516 4:103 5:863 6:1739 7:1902 8:63958 | 0 / 0 | 807 / 4 | 0 / 0 |

#### `steerpackagecap/run2` — 12 samples

| t (min) | regions: page_owner / content | po nm pages per region | Normal free o9 / o10 | steer claims tainted / fresh | steals tainted / fresh |
|---|---|---|---|---|---|
| 0 | 6 / 7 | 3:512 4:632 5:1583 6:1016 7:2172 8:62540 | 1 / 0 | 102 / 4 | 0 / 0 |
| 15 | 6 / 8 | 3:520 4:742 5:1555 6:1127 7:1865 8:65142 | 0 / 0 | 168 / 4 | 0 / 0 |
| 30 | 6 / 8 | 3:516 4:999 5:1454 6:672 7:1358 8:62888 | 0 / 0 | 232 / 4 | 0 / 0 |
| 45 | 6 / 8 | 3:514 4:737 5:1435 6:980 7:2483 8:63506 | 501 / 302 | 312 / 4 | 0 / 0 |
| 60 | 6 / 8 | 3:551 4:958 5:1446 6:1081 7:2316 8:63606 | 120 / 244 | 384 / 4 | 0 / 0 |
| 76 | 6 / 8 | 3:522 4:1065 5:1554 6:467 7:1858 8:65191 | 1 / 156 | 452 / 4 | 0 / 0 |
| 91 | 6 / 8 | 3:514 4:814 5:1321 6:797 7:1628 8:64455 | 152 / 253 | 527 / 4 | 0 / 0 |
| 106 | 6 / 8 | 3:514 4:893 5:2144 6:533 7:2321 8:65823 | 1 / 182 | 593 / 4 | 0 / 0 |
| 121 | 6 / 8 | 3:514 4:1006 5:1538 6:432 7:1649 8:65928 | 529 / 213 | 653 / 4 | 0 / 0 |
| 136 | 6 / 7 | 3:514 4:1013 5:1637 6:761 7:2097 8:65989 | 484 / 152 | 737 / 4 | 0 / 0 |
| 151 | 6 / 8 | 3:514 4:1225 5:1639 6:930 7:3762 8:63013 | 0 / 0 | 809 / 4 | 0 / 0 |
| 166 | 6 / 8 | 3:514 4:623 5:1882 6:726 7:2972 8:63221 | 2 / 0 | 856 / 4 | 0 / 0 |
