# 12 — Region index (patch 4): full tables

Generated from `experiments/quick-suite/results` with `host/summarize.py results "run[12]"` (arms `baseagecap`, `steeragecap`, `steerpackagecap` from `08`, and the patch-4 arms `steer4agecap`, `steer4packagecap`), `host/taint_table.py`, `host/age_series.py` and `host/claim_regions.py`. Interpretation: `12-region-index.md`.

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

### arm `steer4agecap` — 2 run(s): run1, run2

kernel: `arm=steer4agecap mem=8G kernel=/raid/ziy/build/linux-steer4/arch/arm64/boot/Image`

| phase | U_2M (unmovable-block frac) | A_2M now | A_2M after perfect compaction | unmovable pages | scatter | 1G regions UNM / MOV / FREE | free 2M blocks (pagetypeinfo) | nr_free_pages_blocks |
|---|---|---|---|---|---|---|---|---|
| p0-boot | 0.078 | 0.893 | 0.922 | 132835 | 1.2 | 4 / 0 / 4 | 3659 | 1873408 |
| p0-after-probe | 0.080 | 0.894 | 0.920 | 131356 | 1.3 | 4 / 0 / 4 | 3663 | 1875456 |
| pA-aged | 0.117 | 0.820 | 0.883 | 133798 | 1.8 | 7 / 0 / 1 | 3354 | 1716992 |
| p1-slab | 0.193 | 0.764 | 0.807 | 232413 | 1.7 | 7 / 0 / 1 | 3129 | 1602048 |
| p2-proc | 0.178 | 0.764 | 0.822 | 162652 | 2.3 | 7 / 0 / 1 | 3129 | 1602048 |
| p3-net | 0.181 | 0.764 | 0.819 | 163080 | 2.3 | 7 / 0 / 1 | 3128 | 1601280 |
| p4-cache | 0.208 | 0.722 | 0.792 | 163862 | 2.7 | 7 / 0 / 1 | 2950 | 1510656 |
| p5-before | 0.208 | 0.729 | 0.792 | 163756 | 2.6 | 6 / 0 / 2 | 2984 | 1527808 |
| p5-after-compact | 0.186 | 0.787 | 0.814 | 163730 | 2.4 | 6 / 0 / 2 | 3215 | 1646080 |

| phase | U_po (blocks with allocated non-movable pages / all) | allocated non-movable pages | 1G regions with allocated non-movable | of those blocks: labelled Movable / Unmovable / Reclaimable |
|---|---|---|---|---|
| p0-boot | 0.036 | 59305 | 2 | 0 / 134 / 12 |
| p0-after-probe | 0.036 | 59212 | 2 | 0 / 134 / 12 |
| pA-aged | 0.054 | 61234 | 5 | 0 / 187 / 34 |
| p1-slab | 0.110 | 164358 | 5 | 0 / 191 / 260 |
| p2-proc | 0.110 | 117502 | 5 | 0 / 191 / 260 |
| p3-net | 0.111 | 117878 | 5 | 0 / 192 / 260 |
| p4-cache | 0.111 | 118037 | 5 | 0 / 192 / 260 |
| p5-before | 0.111 | 118036 | 5 | 0 / 192 / 260 |
| p5-after-compact | 0.120 | 118029 | 5 | 38 / 192 / 260 |

| phase | pageblocks labelled Unmovable | Reclaimable | Movable | HighAtomic | CMA |
|---|---|---|---|---|---|
| p0-boot | 135 | 13 | 3933 | 0 | 16 |
| p0-after-probe | 135 | 13 | 3933 | 0 | 16 |
| pA-aged | 189 | 34 | 3858 | 0 | 16 |
| p1-slab | 192 | 262 | 3628 | 0 | 16 |
| p2-proc | 192 | 262 | 3628 | 0 | 16 |
| p3-net | 269 | 262 | 3550 | 0 | 16 |
| p4-cache | 269 | 262 | 3550 | 0 | 16 |
| p5-before | 269 | 262 | 3550 | 0 | 16 |
| p5-after-compact | 269 | 262 | 3588 | 0 | 16 |

| phase | label-tainted 1G regions (steer counters) / all | non-movable claims into tainted / fresh regions (cumulative) | steals into tainted / fresh / refused | non-movable-labelled blocks full / partly free / empty | non-movable blocks per region (first run) |
|---|---|---|---|---|---|
| p0-boot | 3 / 8 | 74 / 0 | 0 / 0 / 0 | 80 / 66 / 2 | 37 0 48 0 0 0 0 230 |
| p0-after-probe | 3 / 8 | 74 / 0 | 0 / 0 / 0 | 78 / 68 / 2 | 37 0 48 0 0 0 0 230 |
| pA-aged | 6 / 8 | 426 / 10 | 0 / 0 / 0 | 72 / 149 / 2 | 37 0 49 2 10 1 2 289 |
| p1-slab | 6 / 8 | 542 / 10 | 0 / 0 / 0 | 74 / 377 / 3 | 37 0 49 2 208 1 2 327 |
| p2-proc | 6 / 8 | 542 / 10 | 0 / 0 / 0 | 72 / 378 / 3 | 37 0 49 2 208 1 2 327 |
| p3-net | 6 / 8 | 580 / 10 | 0 / 0 / 0 | 73 / 379 / 78 | 37 0 49 2 284 1 2 327 |
| p4-cache | 6 / 8 | 580 / 10 | 0 / 0 / 0 | 74 / 378 / 78 | 37 0 49 2 284 1 2 327 |
| p5-before | 6 / 8 | 580 / 10 | 0 / 0 / 0 | 74 / 378 / 78 | 37 0 49 2 284 1 2 327 |
| p5-after-compact | 6 / 8 | 580 / 10 | 0 / 0 / 0 | 74 / 378 / 78 | 37 0 49 2 284 1 2 327 |

| phase | fresh claims forced by an empty index (cumulative) | claims deferred to a lower order | steered picks | free-list walk: misses / mean steps | index check (first run) |
|---|---|---|---|---|---|
| p0-boot | 0 | 0 | 74 | 0 / 2.0 | DMA:ok Normal:ok |
| p0-after-probe | 0 | 0 | 74 | 0 / 2.0 | DMA:ok Normal:ok |
| pA-aged | 10 | 5 | 440 | 0 / 28.3 | DMA:ok Normal:ok |
| p1-slab | 10 | 5 | 556 | 0 / 58.6 | DMA:ok Normal:ok |
| p2-proc | 10 | 5 | 556 | 0 / 58.6 | DMA:ok Normal:ok |
| p3-net | 10 | 5 | 595 | 0 / 80.0 | DMA:ok Normal:ok |
| p4-cache | 10 | 5 | 595 | 0 / 80.0 | DMA:ok Normal:ok |
| p5-before | 10 | 5 | 595 | 0 / 80.0 | DMA:ok Normal:ok |
| p5-after-compact | 10 | 5 | 595 | 0 / 80.0 | DMA:ok Normal:ok |

| probe | **clean 1G regions (page_owner) / all** | clean ZONE_NORMAL regions / 5 | THP success (madvise probe) | fault p50 µs | fault p99 µs | thp_fault_alloc Δ | thp_fault_fallback Δ | hugetlb 2M got/asked | hugetlb 1G got/asked (old metric, content view) |
|---|---|---|---|---|---|---|---|---|---|
| p0-boot | **6 / 8** | 4 | 1.000 | 103.9 | 139.1 | 513 | 0 | 448/448 | 3/3 |
| p5-before | **3 / 8** | 1 | 1.000 | 79.0 | 126.5 | 513 | 0 | 448/448 | 2/3 |
| p5-after-compact | **3 / 8** | 1 | 1.000 | 70.1 | 116.0 | 513 | 0 | 448/448 | 2/3 |

| extfrag event (median count per run) | count |
|---|---|
| claim-wholeblock[1<-0] order9 | 402 |
| claim-wholeblock[0<-1] order9 | 144 |
| claim-wholeblock[0<-1] order2 | 107 |
| claim-wholeblock[2<-1] order3 | 89 |
| claim-wholeblock[2<-1] order0 | 54 |
| claim-wholeblock[0<-1] order3 | 53 |
| claim-wholeblock[0<-1] order0 | 48 |
| claim-wholeblock[1<-2] order9 | 40 |
| claim-wholeblock[1<-0] order0 | 35 |
| claim-wholeblock[2<-1] order2 | 9 |
| claim-wholeblock[0<-1] order1 | 4 |
| claim-wholeblock[2<-0] order0 | 3 |

| activity (boot → p5-after-compact unless noted; median per run) | value |
|---|---|
| Δ compact_stall | 46306 |
| Δ compact_success | 34867 |
| Δ compact_fail | 11439 |
| Δ compact_daemon_wake | 392 |
| Δ pgmigrate_success | 2636090 |
| Δ pgmigrate_fail | 29108 |
| Δ allocstall_normal | 0 |
| Δ allocstall_movable | 6609 |
| Δ pgsteal_kswapd | 17919402 |
| Δ pgsteal_direct | 2389930 |
| Δ pgsteal_khugepaged | 638 |
| Δ thp_fault_alloc | 4100708 |
| Δ thp_fault_fallback | 2326 |
| Δ compact_success p5-before → p5-after-compact (explicit compact_memory) | 0 |
| Δ pgmigrate_success p5-before → p5-after-compact | 29691 |
| nr_slab_unreclaimable @ p1-slab (pages) | 12108 |
| nr_slab_reclaimable @ p1-slab (pages) | 100326 |
| nr_slab_unreclaimable @ p4-cache (pages) | 12127 |
| nr_slab_reclaimable @ p4-cache (pages) | 30502 |
| nr_slab_unreclaimable @ p5-before (pages) | 12094 |
| nr_slab_reclaimable @ p5-before (pages) | 30110 |
| PSI memory full total @ p5-before (µs) | 22270536 |
| PSI memory full accrued during p4 (µs) | 24881 |
| fragcg memory.events max / oom_kill | 2148 / 6 |

| run | U_2M p0 | U_2M p1 | U_2M p4 | U_2M p5-before | U_2M p5-after | 1G UNM p5-before | THP success p5-before | clean 1G regions p5-before | clean p5-after | 1G hugetlb p5-before (old) | 1G hugetlb p5-after (old) |
|---|---|---|---|---|---|---|---|---|---|---|---|
| run1 | 0.079 | 0.197 | 0.234 | 0.240 | 0.203 | 7 | 1.000 | 2 / 8 | 2 / 8 | 1 | 1 |
| run2 | 0.078 | 0.189 | 0.183 | 0.176 | 0.169 | 6 | 1.000 | 4 / 8 | 4 / 8 | 2 | 2 |

| page_owner @ end of run: page type in block type | pages (median) |
|---|---|
| Unmovable in Unmovable block | 78446 |
| Movable in Movable block | 67222 |
| Reclaimable in Reclaimable block | 30176 |
| Unmovable in Movable block | 8936 |
| Unmovable in CMA block | 512 |

| top non-movable allocation sites (first run) | pages | allocs |
|---|---|---|
| `Unmovable | register_early_stack <- init_page_owner <- page_ext_init` | 36940 | 36940 |
| `Reclaimable | ext4_alloc_inode <- alloc_inode <- new_inode` | 25776 | 3222 |
| `Unmovable | filemap_alloc_folio_noprof.part.0 <- __filemap_get_folio_mpol <- __getblk_slow` | 25279 | 25279 |
| `Reclaimable | ext4_alloc_inode <- alloc_inode <- iget_locked` | 11248 | 1406 |
| `Unmovable | __rb_allocate_pages <- ring_buffer_resize <- __tracing_resize_ring_buffer.part.0` | 4167 | 4167 |
| `Reclaimable | proc_alloc_inode <- alloc_inode <- new_inode` | 1260 | 315 |
| `Unmovable | alloc_slab_obj_exts <- __d_alloc <- d_alloc_parallel` | 1195 | 1195 |
| `Unmovable | mempool_alloc_pages <- mempool_init_node <- mempool_init_noprof` | 1024 | 2 |
| `Reclaimable | alloc_buffer_head <- jbd2_journal_write_metadata_buffer <- jbd2_journal_commit_transaction` | 993 | 993 |
| `Reclaimable | __d_alloc <- d_alloc_parallel <- __lookup_slow` | 967 | 967 |
| `Unmovable | __kernfs_new_node <- kernfs_new_node <- __kernfs_create_file` | 732 | 732 |
| `Reclaimable | xas_alloc <- xas_create <- xas_store` | 724 | 181 |
| `Unmovable | copy_process <- kernel_clone <- __do_sys_clone3` | 666 | 183 |
| `Unmovable | alloc_large_system_hash <- tcp_init <- inet_init` | 640 | 640 |
| `Reclaimable | alloc_inode <- iget_locked <- kernfs_get_inode` | 572 | 143 |

| extfrag events per phase (median per run) | claim by movable | claim by non-movable | steal by movable |
|---|---|---|---|
| p1 | 0 | 116 | 0 |
| p3 | 0 | 38 | 0 |

workload sanity: compiles in phase 2 median 7701

### arm `steer4packagecap` — 2 run(s): run1, run2

kernel: `arm=steer4packagecap mem=8G kernel=/raid/ziy/build/linux-steer4/arch/arm64/boot/Image`

| phase | U_2M (unmovable-block frac) | A_2M now | A_2M after perfect compaction | unmovable pages | scatter | 1G regions UNM / MOV / FREE | free 2M blocks (pagetypeinfo) | nr_free_pages_blocks |
|---|---|---|---|---|---|---|---|---|
| p0-boot | 0.078 | 0.894 | 0.922 | 132765 | 1.2 | 4 / 0 / 4 | 3660 | 1873920 |
| p0-after-probe | 0.080 | 0.895 | 0.920 | 131350 | 1.3 | 4 / 0 / 4 | 3664 | 1875968 |
| pA-aged | 0.102 | 0.850 | 0.898 | 133286 | 1.6 | 7 / 0 / 1 | 3473 | 1778176 |
| p1-slab | 0.182 | 0.793 | 0.818 | 226922 | 1.7 | 7 / 0 / 1 | 3246 | 1662208 |
| p2-proc | 0.181 | 0.793 | 0.819 | 178582 | 2.1 | 7 / 0 / 1 | 3246 | 1662208 |
| p3-net | 0.174 | 0.791 | 0.826 | 179098 | 2.0 | 7 / 0 / 1 | 3239 | 1658368 |
| p4-cache | 0.189 | 0.771 | 0.811 | 179435 | 2.2 | 7 / 0 / 1 | 3156 | 1616128 |
| p5-before | 0.172 | 0.781 | 0.828 | 178796 | 2.0 | 7 / 0 / 1 | 3197 | 1636864 |
| p5-after-compact | 0.173 | 0.817 | 0.827 | 179102 | 2.0 | 7 / 0 / 1 | 3346 | 1713408 |

| phase | U_po (blocks with allocated non-movable pages / all) | allocated non-movable pages | 1G regions with allocated non-movable | of those blocks: labelled Movable / Unmovable / Reclaimable |
|---|---|---|---|---|
| p0-boot | 0.036 | 59256 | 2 | 0 / 134 / 11 |
| p0-after-probe | 0.036 | 59176 | 2 | 0 / 134 / 11 |
| pA-aged | 0.051 | 61552 | 4 | 0 / 180 / 30 |
| p1-slab | 0.109 | 162984 | 4 | 0 / 189 / 256 |
| p2-proc | 0.109 | 136024 | 4 | 0 / 189 / 256 |
| p3-net | 0.111 | 136795 | 4 | 0 / 196 / 256 |
| p4-cache | 0.110 | 136442 | 4 | 0 / 196 / 256 |
| p5-before | 0.110 | 136442 | 4 | 0 / 196 / 256 |
| p5-after-compact | 0.120 | 136444 | 4 | 38 / 196 / 256 |

| phase | pageblocks labelled Unmovable | Reclaimable | Movable | HighAtomic | CMA |
|---|---|---|---|---|---|
| p0-boot | 136 | 11 | 3934 | 0 | 16 |
| p0-after-probe | 136 | 11 | 3934 | 0 | 16 |
| pA-aged | 184 | 30 | 3870 | 0 | 16 |
| p1-slab | 194 | 256 | 3633 | 0 | 16 |
| p2-proc | 199 | 256 | 3628 | 0 | 16 |
| p3-net | 267 | 256 | 3560 | 0 | 16 |
| p4-cache | 267 | 256 | 3560 | 0 | 16 |
| p5-before | 267 | 256 | 3560 | 0 | 16 |
| p5-after-compact | 267 | 256 | 3598 | 0 | 16 |

| phase | label-tainted 1G regions (steer counters) / all | non-movable claims into tainted / fresh regions (cumulative) | steals into tainted / fresh / refused | non-movable-labelled blocks full / partly free / empty | non-movable blocks per region (first run) |
|---|---|---|---|---|---|
| p0-boot | 3 / 8 | 74 / 0 | 0 / 0 / 0 | 80 / 65 / 2 | 37 0 48 0 0 0 0 230 |
| p0-after-probe | 3 / 8 | 74 / 0 | 0 / 0 / 0 | 78 / 68 / 2 | 37 0 48 0 0 0 0 230 |
| pA-aged | 5 / 8 | 678 / 12 | 0 / 0 / 0 | 72 / 138 / 3 | 37 0 51 10 0 1 0 283 |
| p1-slab | 5 / 8 | 798 / 12 | 0 / 0 / 0 | 80 / 364 / 4 | 37 0 51 204 0 1 0 325 |
| p2-proc | 5 / 8 | 801 / 12 | 0 / 0 / 0 | 78 / 367 / 8 | 37 0 51 210 0 1 0 325 |
| p3-net | 5 / 8 | 835 / 12 | 0 / 0 / 0 | 76 / 376 / 69 | 37 0 51 274 0 1 0 325 |
| p4-cache | 5 / 8 | 835 / 12 | 0 / 0 / 0 | 75 / 376 / 70 | 37 0 51 274 0 1 0 325 |
| p5-before | 5 / 8 | 835 / 12 | 0 / 0 / 0 | 77 / 374 / 70 | 37 0 51 274 0 1 0 325 |
| p5-after-compact | 5 / 8 | 835 / 12 | 0 / 0 / 0 | 78 / 373 / 70 | 37 0 51 274 0 1 0 325 |

| phase | fresh claims forced by an empty index (cumulative) | claims deferred to a lower order | steered picks | free-list walk: misses / mean steps | index check (first run) |
|---|---|---|---|---|---|
| p0-boot | 0 | 0 | 74 | 0 / 2.0 | DMA:ok Normal:ok |
| p0-after-probe | 0 | 0 | 74 | 0 / 2.0 | DMA:ok Normal:ok |
| pA-aged | 12 | 4 | 694 | 0 / 23.6 | DMA:ok Normal:ok |
| p1-slab | 12 | 4 | 814 | 0 / 44.3 | DMA:ok Normal:ok |
| p2-proc | 12 | 4 | 817 | 0 / 45.1 | DMA:ok Normal:ok |
| p3-net | 12 | 4 | 851 | 0 / 56.7 | DMA:ok Normal:ok |
| p4-cache | 12 | 4 | 851 | 0 / 56.7 | DMA:ok Normal:ok |
| p5-before | 12 | 4 | 851 | 0 / 56.7 | DMA:ok Normal:ok |
| p5-after-compact | 12 | 4 | 851 | 0 / 56.7 | DMA:ok Normal:ok |

| probe | **clean 1G regions (page_owner) / all** | clean ZONE_NORMAL regions / 5 | THP success (madvise probe) | fault p50 µs | fault p99 µs | thp_fault_alloc Δ | thp_fault_fallback Δ | hugetlb 2M got/asked | hugetlb 1G got/asked (old metric, content view) |
|---|---|---|---|---|---|---|---|---|---|
| p0-boot | **6 / 8** | 4 | 1.000 | 139.9 | 193.9 | 513 | 0 | 448/448 | 3/3 |
| p5-before | **4 / 8** | 2 | 1.000 | 91.6 | 134.6 | 513 | 0 | 448/448 | 1/3 |
| p5-after-compact | **4 / 8** | 2 | 1.000 | 74.5 | 116.8 | 513 | 0 | 448/448 | 1/3 |

| extfrag event (median count per run) | count |
|---|---|
| claim-wholeblock[1<-0] order9 | 740 |
| claim-wholeblock[0<-1] order2 | 266 |
| claim-wholeblock[0<-1] order9 | 139 |
| claim-wholeblock[0<-1] order0 | 113 |
| claim-wholeblock[2<-1] order3 | 90 |
| claim-wholeblock[0<-1] order3 | 74 |
| claim-wholeblock[1<-0] order0 | 64 |
| claim-wholeblock[2<-1] order0 | 60 |
| claim-wholeblock[1<-2] order9 | 44 |
| claim-wholeblock[1<-2] order0 | 6 |
| claim-wholeblock[2<-0] order0 | 6 |
| claim-wholeblock[2<-0] order3 | 6 |

| activity (boot → p5-after-compact unless noted; median per run) | value |
|---|---|
| Δ compact_stall | 45137 |
| Δ compact_success | 34356 |
| Δ compact_fail | 10782 |
| Δ compact_daemon_wake | 444 |
| Δ pgmigrate_success | 2631114 |
| Δ pgmigrate_fail | 22098 |
| Δ allocstall_normal | 0 |
| Δ allocstall_movable | 5968 |
| Δ pgsteal_kswapd | 18234173 |
| Δ pgsteal_direct | 2250660 |
| Δ pgsteal_khugepaged | 448 |
| Δ thp_fault_alloc | 4093026 |
| Δ thp_fault_fallback | 2056 |
| Δ compact_success p5-before → p5-after-compact (explicit compact_memory) | 0 |
| Δ pgmigrate_success p5-before → p5-after-compact | 22915 |
| nr_slab_unreclaimable @ p1-slab (pages) | 12028 |
| nr_slab_reclaimable @ p1-slab (pages) | 93954 |
| nr_slab_unreclaimable @ p4-cache (pages) | 11934 |
| nr_slab_reclaimable @ p4-cache (pages) | 46063 |
| nr_slab_unreclaimable @ p5-before (pages) | 11894 |
| nr_slab_reclaimable @ p5-before (pages) | 45968 |
| PSI memory full total @ p5-before (µs) | 21644066 |
| PSI memory full accrued during p4 (µs) | 34491 |
| fragcg memory.events max / oom_kill | 3231 / 15 |

| run | U_2M p0 | U_2M p1 | U_2M p4 | U_2M p5-before | U_2M p5-after | 1G UNM p5-before | THP success p5-before | clean 1G regions p5-before | clean p5-after | 1G hugetlb p5-before (old) | 1G hugetlb p5-after (old) |
|---|---|---|---|---|---|---|---|---|---|---|---|
| run1 | 0.077 | 0.188 | 0.208 | 0.175 | 0.171 | 7 | 1.000 | 4 / 8 | 4 / 8 | 1 | 1 |
| run2 | 0.079 | 0.176 | 0.169 | 0.170 | 0.175 | 7 | 1.000 | 4 / 8 | 4 / 8 | 1 | 1 |

| page_owner @ end of run: page type in block type | pages (median) |
|---|---|
| Unmovable in Unmovable block | 82941 |
| Movable in Movable block | 59927 |
| Reclaimable in Reclaimable block | 46010 |
| Unmovable in Movable block | 7013 |
| Unmovable in CMA block | 512 |
| Reclaimable in Unmovable block | 39 |

| top non-movable allocation sites (first run) | pages | allocs |
|---|---|---|
| `Unmovable | register_early_stack <- init_page_owner <- page_ext_init` | 36940 | 36940 |
| `Unmovable | filemap_alloc_folio_noprof.part.0 <- __filemap_get_folio_mpol <- __getblk_slow` | 31345 | 31345 |
| `Reclaimable | ext4_alloc_inode <- alloc_inode <- new_inode` | 26344 | 3293 |
| `Reclaimable | ext4_alloc_inode <- alloc_inode <- iget_locked` | 8584 | 1073 |
| `Unmovable | __rb_allocate_pages <- ring_buffer_resize <- __tracing_resize_ring_buffer.part.0` | 4168 | 4168 |
| `Reclaimable | __d_alloc <- d_alloc_parallel <- __lookup_slow` | 1923 | 1923 |
| `Reclaimable | alloc_buffer_head <- jbd2_journal_write_metadata_buffer <- jbd2_journal_commit_transaction` | 1110 | 1110 |
| `Unmovable | mempool_alloc_pages <- mempool_init_node <- mempool_init_noprof` | 1024 | 2 |
| `Unmovable | alloc_slab_obj_exts <- __d_alloc <- d_alloc_parallel` | 989 | 989 |
| `Reclaimable | __d_alloc <- d_alloc_parallel <- lookup_open` | 899 | 899 |
| `Unmovable | __kernfs_new_node <- kernfs_new_node <- __kernfs_create_file` | 764 | 764 |
| `Unmovable | copy_process <- kernel_clone <- __do_sys_clone3` | 727 | 195 |
| `Reclaimable | xas_alloc <- xas_create <- xas_store` | 644 | 161 |
| `Unmovable | alloc_large_system_hash <- tcp_init <- inet_init` | 640 | 640 |
| `Reclaimable | proc_alloc_inode <- alloc_inode <- new_inode` | 564 | 141 |

| extfrag events per phase (median per run) | claim by movable | claim by non-movable | claim-partial by non-movable | steal by movable |
|---|---|---|---|---|
| p1 | 0 | 121 | 0 | 0 |
| p2 | 0 | 2 | 0 | 0 |
| p3 | 0 | 34 | 0 | 0 |

workload sanity: compiles in phase 2 median 7749


## Per-region taint (taint_table.py)

#### `steer4agecap/run1`

| region | p0-boot | pA-aged | p1-slab | p5-before | p5-after-compact |
|---|---|---|---|---|---|
| *(content blocks / po nm pages / po nm blocks {labels})* | | | | | |
| 1 | 29 / 0 / 0 | 29 / 0 / 0 | 29 / 0 / 0 | 29 / 0 / 0 | 29 / 0 / 0 |
| 3 | 33 / 512 / 1 {C1} | 34 / 513 / 2 {C1 R1} | 34 / 513 / 2 {C1 R1} | 34 / 513 / 2 {C1 R1} | 34 / 513 / 2 {C1 R1} |
| 4 | 56 / 0 / 0 | 77 / 36 / 2 {U2} | 71 / 672 / 2 {U2} | 130 / 679 / 2 {U2} | 54 / 124 / 2 {U2} |
| 5 | — | 101 / 251 / 10 {U10} | 284 / 34370 / 203 {R190 U13} | 313 / 34249 / 205 {R190 U15} | 250 / 31089 / 205 {R190 U15} |
| 6 | — | 100 / 11 / 1 {U1} | 100 / 365 / 1 {U1} | 154 / 370 / 1 {U1} | 67 / 50 / 1 {U1} |
| 7 | — | 55 / 21 / 2 {U2} | 53 / 651 / 2 {U2} | 121 / 671 / 2 {U2} | 63 / 95 / 2 {U2} |
| 8 | 230 / 58829 / 146 {R12 U134} | 434 / 60411 / 203 {R32 U171} | 466 / 92589 / 243 {R72 U171} | 472 / 92995 / 243 {R72 U171} | 477 / 88944 / 243 {R72 U171} |
| **regions tainted** | content 4, page_owner 2 | content 7, page_owner 6 | content 7, page_owner 6 | content 7, page_owner 6 | content 7, page_owner 6 |
- p0-boot: steer: nm blocks/region `37 0 48 0 0 0 0 230` (3 tainted); claims tainted/fresh 73/0; steals tainted/fresh/refused 0/0/0; fresh forced 0, deferred 0, picks 73, walk miss/steps 0/146, index DMA:ok Normal:ok
- pA-aged: steer: nm blocks/region `37 0 49 2 10 1 2 289` (7 tainted); claims tainted/fresh 447/11; steals tainted/fresh/refused 0/0/0; fresh forced 11, deferred 3, picks 461, walk miss/steps 0/13855, index DMA:ok Normal:ok
- p1-slab: steer: nm blocks/region `37 0 49 2 208 1 2 327` (7 tainted); claims tainted/fresh 566/11; steals tainted/fresh/refused 0/0/0; fresh forced 11, deferred 3, picks 580, walk miss/steps 0/34010, index DMA:ok Normal:ok
- p5-before: steer: nm blocks/region `37 0 49 2 284 1 2 327` (7 tainted); claims tainted/fresh 604/11; steals tainted/fresh/refused 0/0/0; fresh forced 11, deferred 3, picks 618, walk miss/steps 0/48336, index DMA:ok Normal:ok
- p5-after-compact: steer: nm blocks/region `37 0 49 2 284 1 2 327` (7 tainted); claims tainted/fresh 604/11; steals tainted/fresh/refused 0/0/0; fresh forced 11, deferred 3, picks 618, walk miss/steps 0/48336, index DMA:ok Normal:ok

#### `steer4agecap/run2`

| region | p0-boot | pA-aged | p1-slab | p5-before | p5-after-compact |
|---|---|---|---|---|---|
| *(content blocks / po nm pages / po nm blocks {labels})* | | | | | |
| 1 | 29 / 0 / 0 | 29 / 0 / 0 | 29 / 0 / 0 | 29 / 0 / 0 | 29 / 0 / 0 |
| 3 | 33 / 512 / 1 {C1} | 33 / 512 / 1 {C1} | 33 / 512 / 1 {C1} | 33 / 512 / 1 {C1} | 33 / 512 / 1 {C1} |
| 4 | 57 / 0 / 0 | 47 / 868 / 26 {R2 U24} | 234 / 20259 / 213 {R184 U29} | 235 / 20557 / 214 {R184 U30} | 220 / 11621 / 214 {R184 U30} |
| 5 | — | 9 / 0 / 0 | 10 / 0 / 0 | — | — |
| 6 | — | 15 / 1 / 1 {U1} | 16 / 323 / 1 {U1} | 29 / 331 / 1 {U1} | 4 / 40 / 1 {U1} |
| 7 | — | 45 / 0 / 0 | 51 / 0 / 0 | 47 / 0 / 0 | 12 / 0 / 0 |
| 8 | 231 / 58768 / 147 {R13 U134} | 419 / 59859 / 195 {R32 U163} | 462 / 85199 / 235 {R72 U163} | 453 / 85209 / 235 {R72 U163} | 455 / 85210 / 235 {R72 U163} |
| **regions tainted** | content 4, page_owner 2 | content 7, page_owner 4 | content 7, page_owner 4 | content 6, page_owner 4 | content 6, page_owner 4 |
- p0-boot: steer: nm blocks/region `37 0 48 0 0 0 0 234` (3 tainted); claims tainted/fresh 75/0; steals tainted/fresh/refused 0/0/0; fresh forced 0, deferred 0, picks 75, walk miss/steps 0/150, index DMA:ok Normal:ok
- pA-aged: steer: nm blocks/region `37 0 48 26 0 1 0 281` (5 tainted); claims tainted/fresh 404/8; steals tainted/fresh/refused 0/0/0; fresh forced 8, deferred 7, picks 419, walk miss/steps 0/10861, index DMA:ok Normal:ok
- p1-slab: steer: nm blocks/region `37 0 48 214 0 1 0 319` (5 tainted); claims tainted/fresh 518/8; steals tainted/fresh/refused 0/0/0; fresh forced 8, deferred 7, picks 533, walk miss/steps 0/30669, index DMA:ok Normal:ok
- p5-before: steer: nm blocks/region `37 0 48 292 0 1 0 319` (5 tainted); claims tainted/fresh 557/8; steals tainted/fresh/refused 0/0/0; fresh forced 8, deferred 7, picks 572, walk miss/steps 0/45968, index DMA:ok Normal:ok
- p5-after-compact: steer: nm blocks/region `37 0 48 292 0 1 0 319` (5 tainted); claims tainted/fresh 557/8; steals tainted/fresh/refused 0/0/0; fresh forced 8, deferred 7, picks 572, walk miss/steps 0/45968, index DMA:ok Normal:ok

#### `steer4packagecap/run1`

| region | p0-boot | pA-aged | p1-slab | p5-before | p5-after-compact |
|---|---|---|---|---|---|
| *(content blocks / po nm pages / po nm blocks {labels})* | | | | | |
| 1 | 29 / 0 / 0 | 29 / 0 / 0 | 29 / 0 / 0 | 29 / 0 / 0 | 29 / 0 / 0 |
| 3 | 33 / 512 / 1 {C1} | 34 / 513 / 2 {C1 R1} | 34 / 513 / 2 {C1 R1} | 34 / 513 / 2 {C1 R1} | 34 / 513 / 2 {C1 R1} |
| 4 | 53 / 0 / 0 | 34 / 296 / 10 {U10} | 227 / 37100 / 202 {R183 U19} | 247 / 37205 / 215 {R183 U32} | 220 / 30999 / 215 {R183 U32} |
| 5 | — | 28 / 0 / 0 | 29 / 0 / 0 | 20 / 0 / 0 | 2 / 0 / 0 |
| 6 | — | 26 / 8 / 1 {U1} | 29 / 153 / 1 {U1} | 39 / 155 / 1 {U1} | 4 / 20 / 1 {U1} |
| 7 | — | 42 / 0 / 0 | 56 / 0 / 0 | 50 / 0 / 0 | 4 / 0 / 0 |
| 8 | 228 / 58764 / 144 {R10 U134} | 411 / 60902 / 197 {R29 U168} | 467 / 95681 / 241 {R73 U168} | 452 / 95626 / 241 {R73 U168} | 453 / 95445 / 241 {R73 U168} |
| **regions tainted** | content 4, page_owner 2 | content 7, page_owner 4 | content 7, page_owner 4 | content 7, page_owner 4 | content 7, page_owner 4 |
- p0-boot: steer: nm blocks/region `37 0 48 0 0 0 0 230` (3 tainted); claims tainted/fresh 73/0; steals tainted/fresh/refused 0/0/0; fresh forced 0, deferred 0, picks 73, walk miss/steps 0/146, index DMA:ok Normal:ok
- pA-aged: steer: nm blocks/region `37 0 51 10 0 1 0 283` (5 tainted); claims tainted/fresh 672/17; steals tainted/fresh/refused 0/0/0; fresh forced 17, deferred 7, picks 696, walk miss/steps 0/14858, index DMA:ok Normal:ok
- p1-slab: steer: nm blocks/region `37 0 51 204 0 1 0 325` (5 tainted); claims tainted/fresh 795/17; steals tainted/fresh/refused 0/0/0; fresh forced 17, deferred 7, picks 819, walk miss/steps 0/33586, index DMA:ok Normal:ok
- p5-before: steer: nm blocks/region `37 0 51 274 0 1 0 325` (5 tainted); claims tainted/fresh 830/17; steals tainted/fresh/refused 0/0/0; fresh forced 17, deferred 7, picks 854, walk miss/steps 0/45979, index DMA:ok Normal:ok
- p5-after-compact: steer: nm blocks/region `37 0 51 274 0 1 0 325` (5 tainted); claims tainted/fresh 830/17; steals tainted/fresh/refused 0/0/0; fresh forced 17, deferred 7, picks 854, walk miss/steps 0/45979, index DMA:ok Normal:ok

#### `steer4packagecap/run2`

| region | p0-boot | pA-aged | p1-slab | p5-before | p5-after-compact |
|---|---|---|---|---|---|
| *(content blocks / po nm pages / po nm blocks {labels})* | | | | | |
| 1 | 29 / 0 / 0 | 29 / 0 / 0 | 29 / 0 / 0 | 29 / 0 / 0 | 29 / 0 / 0 |
| 3 | 33 / 512 / 1 {C1} | 35 / 517 / 3 {C1 R1 U1} | 35 / 517 / 3 {C1 R1 U1} | 35 / 517 / 3 {C1 R1 U1} | 35 / 517 / 3 {C1 R1 U1} |
| 4 | 55 / 0 / 0 | 32 / 373 / 12 {U12} | 198 / 37245 / 177 {R155 U22} | 204 / 37412 / 178 {R155 U23} | 181 / 30291 / 178 {R155 U23} |
| 5 | — | 21 / 60 / 1 {U1} | 22 / 436 / 1 {U1} | 38 / 445 / 1 {U1} | 3 / 91 / 1 {U1} |
| 6 | — | 19 / 0 / 0 | 20 / 0 / 0 | 29 / 0 / 0 | 1 / 0 / 0 |
| 7 | — | 46 / 0 / 0 | 51 / 0 / 0 | 39 / 0 / 0 | 15 / 0 / 0 |
| 8 | 230 / 58738 / 146 {R12 U134} | 393 / 60448 / 194 {R28 U166} | 473 / 100991 / 264 {R98 U166} | 473 / 101026 / 264 {R98 U166} | 470 / 101031 / 264 {R98 U166} |
| **regions tainted** | content 4, page_owner 2 | content 7, page_owner 4 | content 7, page_owner 4 | content 7, page_owner 4 | content 7, page_owner 4 |
- p0-boot: steer: nm blocks/region `37 0 48 0 0 0 0 232` (3 tainted); claims tainted/fresh 74/0; steals tainted/fresh/refused 0/0/0; fresh forced 0, deferred 0, picks 74, walk miss/steps 0/148, index DMA:ok Normal:ok
- pA-aged: steer: nm blocks/region `37 0 50 12 1 0 0 280` (5 tainted); claims tainted/fresh 683/6; steals tainted/fresh/refused 0/0/0; fresh forced 6, deferred 2, picks 691, walk miss/steps 0/17679, index DMA:ok Normal:ok
- p1-slab: steer: nm blocks/region `37 0 50 180 1 0 0 348` (5 tainted); claims tainted/fresh 802/6; steals tainted/fresh/refused 0/0/0; fresh forced 6, deferred 2, picks 810, walk miss/steps 0/38182, index DMA:ok Normal:ok
- p5-before: steer: nm blocks/region `37 0 50 256 1 0 0 348` (5 tainted); claims tainted/fresh 840/6; steals tainted/fresh/refused 0/0/0; fresh forced 6, deferred 2, picks 848, walk miss/steps 0/49934, index DMA:ok Normal:ok
- p5-after-compact: steer: nm blocks/region `37 0 50 256 1 0 0 348` (5 tainted); claims tainted/fresh 840/6; steals tainted/fresh/refused 0/0/0; fresh forced 6, deferred 2, picks 848, walk miss/steps 0/49934, index DMA:ok Normal:ok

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

## Phase-A sampler series (age_series.py)

#### `steer4agecap/run1` — 12 samples

| t (min) | regions: page_owner / content | po nm pages per region | Normal free o9 / o10 | steer claims tainted / fresh (forced) | steals tainted / fresh | free Movable o9+o10 per Normal region (index, patch 4) |
|---|---|---|---|---|---|---|
| 0 | 3 / 7 | 3:512 5:164 8:70664 | 3 / 48 | 111 / 1 (1) | 0 / 0 | 4:9 5:12 6:9 7:10 8:8 |
| 15 | 3 / 8 | 3:512 5:361 8:72188 | 0 / 0 | 161 / 1 (1) | 0 / 0 | 4:0 5:0 6:0 7:0 8:0 |
| 30 | 4 / 8 | 3:512 4:46 5:502 8:63122 | 28 / 8 | 195 / 4 (4) | 0 / 0 | 4:22 5:7 6:4 7:2 8:1 |
| 45 | 4 / 8 | 3:512 4:9 5:340 8:64802 | 2 / 0 | 228 / 5 (5) | 0 / 0 | 4:1 5:0 6:0 7:1 8:0 |
| 60 | 4 / 7 | 3:514 4:48 5:390 8:66442 | 0 / 0 | 252 / 5 (5) | 0 / 0 | 4:0 5:0 6:0 7:0 8:0 |
| 75 | 4 / 8 | 3:513 4:61 5:305 8:64094 | 0 / 0 | 281 / 5 (5) | 0 / 0 | 4:0 5:0 6:0 7:0 8:0 |
| 91 | 4 / 8 | 3:513 4:12 5:457 8:63265 | 32 / 67 | 320 / 6 (6) | 0 / 0 | 4:34 5:24 6:25 7:13 8:3 |
| 106 | 3 / 8 | 3:513 5:468 8:65541 | 1 / 212 | 329 / 6 (6) | 0 / 0 | 4:66 5:54 6:56 7:32 8:1 |
| 121 | 3 / 8 | 3:513 5:1515 8:66214 | 416 / 160 | 351 / 7 (7) | 0 / 0 | 4:149 5:140 6:138 7:119 8:30 |
| 136 | 3 / 7 | 3:513 5:939 8:66610 | 0 / 0 | 376 / 7 (7) | 0 / 0 | 4:0 5:0 6:0 7:0 8:0 |
| 151 | 3 / 8 | 3:514 5:865 8:64973 | 110 / 17 | 396 / 8 (8) | 0 / 0 | 4:27 5:27 6:36 7:28 8:9 |
| 166 | 6 / 7 | 3:513 4:91 5:970 6:62 7:87 8:66183 | 0 / 0 | 427 / 11 (11) | 0 / 0 | 4:0 5:0 6:0 7:0 8:0 |

#### `steer4agecap/run2` — 12 samples

| t (min) | regions: page_owner / content | po nm pages per region | Normal free o9 / o10 | steer claims tainted / fresh (forced) | steals tainted / fresh | free Movable o9+o10 per Normal region (index, patch 4) |
|---|---|---|---|---|---|---|
| 0 | 3 / 7 | 3:512 4:2343 8:66319 | 0 / 0 | 116 / 1 (1) | 0 / 0 | 4:0 5:0 6:0 7:0 8:0 |
| 15 | 3 / 8 | 3:512 4:2411 8:68183 | 67 / 7 | 152 / 1 (1) | 0 / 0 | 4:17 5:18 6:24 7:12 8:3 |
| 30 | 3 / 8 | 3:513 4:1895 8:68480 | 2 / 17 | 194 / 2 (2) | 0 / 0 | 4:5 5:3 6:4 7:7 8:0 |
| 45 | 4 / 8 | 3:512 4:1947 6:17 8:62184 | 168 / 83 | 238 / 4 (4) | 0 / 0 | 4:67 5:64 6:55 7:52 8:16 |
| 60 | 3 / 8 | 3:512 4:1941 8:69444 | 0 / 0 | 253 / 4 (4) | 0 / 0 | 4:0 5:0 6:0 7:0 8:0 |
| 75 | 3 / 8 | 3:512 4:2422 8:62674 | 0 / 0 | 269 / 4 (4) | 0 / 0 | 4:0 5:0 6:0 7:0 8:0 |
| 91 | 3 / 7 | 3:512 4:1332 8:65927 | 1 / 13 | 282 / 4 (4) | 0 / 0 | 4:3 5:3 6:5 7:3 8:0 |
| 106 | 3 / 8 | 3:512 4:1391 8:61527 | 59 / 274 | 291 / 4 (4) | 0 / 0 | 4:80 5:76 6:77 7:58 8:10 |
| 121 | 3 / 8 | 3:512 4:2881 8:69809 | 2 / 19 | 313 / 4 (4) | 0 / 0 | 4:4 5:4 6:3 7:5 8:0 |
| 136 | 4 / 8 | 3:512 4:2120 6:48 8:64175 | 0 / 0 | 336 / 6 (6) | 0 / 0 | 4:0 5:0 6:0 7:0 8:0 |
| 151 | 4 / 8 | 3:512 4:2144 6:15 8:68847 | 0 / 0 | 356 / 6 (6) | 0 / 0 | 4:0 5:0 6:0 7:0 8:0 |
| 166 | 4 / 8 | 3:512 4:2021 6:42 8:70086 | 0 / 0 | 383 / 6 (6) | 0 / 0 | 4:0 5:0 6:0 7:0 8:0 |

#### `steer4packagecap/run1` — 12 samples

| t (min) | regions: page_owner / content | po nm pages per region | Normal free o9 / o10 | steer claims tainted / fresh (forced) | steals tainted / fresh | free Movable o9+o10 per Normal region (index, patch 4) |
|---|---|---|---|---|---|---|
| 0 | 2 / 7 | 3:512 8:65418 | 5 / 29 | 110 / 1 (1) | 0 / 0 | 4:22 5:0 6:2 7:3 8:2 |
| 15 | 4 / 8 | 3:513 4:651 6:39 8:68670 | 225 / 177 | 192 / 3 (3) | 0 / 0 | 4:106 5:93 6:89 7:95 8:17 |
| 30 | 4 / 8 | 3:513 4:1033 6:170 8:63351 | 0 / 0 | 267 / 4 (4) | 0 / 0 | 4:0 5:0 6:0 7:0 8:0 |
| 45 | 3 / 8 | 3:513 4:540 8:63951 | 0 / 0 | 319 / 5 (5) | 0 / 0 | 4:0 5:0 6:0 7:0 8:0 |
| 60 | 3 / 8 | 3:513 4:940 8:64436 | 0 / 55 | 372 / 8 (8) | 0 / 0 | 4:13 5:13 6:13 7:11 8:1 |
| 75 | 3 / 8 | 3:523 4:1178 8:70348 | 0 / 0 | 415 / 9 (9) | 0 / 0 | 4:0 5:0 6:0 7:0 8:0 |
| 90 | 3 / 8 | 3:513 4:418 8:68763 | 1 / 32 | 439 / 9 (9) | 0 / 0 | 4:6 5:8 6:12 7:6 8:1 |
| 106 | 3 / 8 | 3:513 4:507 8:63618 | 2 / 65 | 450 / 9 (9) | 0 / 0 | 4:22 5:19 6:17 7:8 8:0 |
| 121 | 5 / 8 | 3:513 4:732 6:31 7:25 8:66405 | 169 / 136 | 488 / 12 (12) | 0 / 0 | 4:56 5:58 6:47 7:40 8:4 |
| 136 | 4 / 8 | 3:513 4:911 6:17 8:65950 | 17 / 3 | 538 / 13 (13) | 0 / 0 | 4:4 5:5 6:2 7:2 8:0 |
| 151 | 4 / 8 | 3:513 4:659 6:15 8:67255 | 1 / 0 | 585 / 15 (15) | 0 / 0 | 4:0 5:0 6:0 7:1 8:0 |
| 166 | 4 / 8 | 3:515 4:997 6:25 8:67187 | 0 / 0 | 639 / 16 (16) | 0 / 0 | 4:0 5:0 6:0 7:0 8:0 |

#### `steer4packagecap/run2` — 12 samples

| t (min) | regions: page_owner / content | po nm pages per region | Normal free o9 / o10 | steer claims tainted / fresh (forced) | steals tainted / fresh | free Movable o9+o10 per Normal region (index, patch 4) |
|---|---|---|---|---|---|---|
| 0 | 3 / 7 | 3:512 4:1033 8:66069 | 2 / 51 | 109 / 1 (1) | 0 / 0 | 4:39 5:0 6:1 7:4 8:0 |
| 15 | 4 / 8 | 3:513 4:1006 5:31 8:68637 | 0 / 0 | 180 / 4 (4) | 0 / 0 | — |
| 30 | 4 / 8 | 3:513 4:961 5:7 8:62847 | 2 / 0 | 248 / 6 (6) | 0 / 0 | 4:1 5:0 6:0 7:0 8:1 |
| 45 | 4 / 8 | 3:514 4:1074 5:27 8:63744 | 1 / 321 | 303 / 6 (6) | 0 / 0 | 4:116 5:106 6:42 7:49 8:3 |
| 60 | 4 / 7 | 3:514 4:1224 5:82 8:64231 | 1 / 129 | 346 / 6 (6) | 0 / 0 | 4:24 5:21 6:26 7:26 8:9 |
| 75 | 4 / 8 | 3:522 4:1345 5:101 8:66640 | 0 / 0 | 378 / 6 (6) | 0 / 0 | 4:0 5:0 6:0 7:0 8:0 |
| 90 | 4 / 8 | 3:521 4:754 5:82 8:62601 | 1 / 56 | 413 / 6 (6) | 0 / 0 | 4:11 5:12 6:11 7:20 8:2 |
| 106 | 4 / 8 | 3:514 4:546 5:76 8:62529 | 0 / 223 | 433 / 6 (6) | 0 / 0 | 4:58 5:54 6:54 7:41 8:7 |
| 121 | 4 / 8 | 3:513 4:1320 5:123 8:63883 | 335 / 118 | 472 / 6 (6) | 0 / 0 | 4:117 5:98 6:107 7:101 8:30 |
| 136 | 4 / 8 | 3:513 4:1257 5:147 8:66592 | 0 / 0 | 550 / 6 (6) | 0 / 0 | 4:0 5:0 6:0 7:0 8:0 |
| 151 | 4 / 8 | 3:517 4:920 5:79 8:64839 | 65 / 45 | 607 / 6 (6) | 0 / 0 | 4:32 5:23 6:12 7:9 8:6 |
| 166 | 4 / 8 | 3:518 4:1210 5:43 8:67776 | 0 / 0 | 655 / 6 (6) | 0 / 0 | 4:0 5:0 6:0 7:0 8:0 |

## Non-movable claims per region and the fresh claims that opened each region (claim_regions.py)

#### `baseagecap/run1`

- non-movable claims, churn: 1:59 2:52 3:43 4:34 5:71 6:67 7:52 8:23 (401)
- non-movable claims, storm: 4:14 5:29 6:30 7:24 8:19 (116)
- non-movable claims, rest: 4:5 5:6 6:3 7:3 8:5 (22)
- fresh claims (region label-clean at that moment) by fallback order: o10:6
- region 5: 106 claims, first at churn +0.4 s (order 10, stress-ng-pthre-740); fresh: +0s o10 stress-ng-pthre-740
- region 6: 100 claims, first at churn +0.5 s (order 10, dd-444); fresh: +0s o10 dd-444
- region 7: 79 claims, first at churn +0.6 s (order 10, dd-444); fresh: +1s o10 dd-444
- region 8: 47 claims, first at churn +1.1 s (order 10, stress-ng-pthre-460); fresh: +1s o10 stress-ng-pthre-460

#### `baseagecap/run2`

- non-movable claims, churn: 1:43 2:45 3:61 4:42 5:64 6:68 7:53 8:23 (399)
- non-movable claims, storm: 4:7 5:25 6:24 7:26 8:43 (125)
- non-movable claims, rest: 4:3 5:4 6:2 7:12 8:3 (24)
- fresh claims (region label-clean at that moment) by fallback order: o10:6
- region 5: 93 claims, first at churn +0.5 s (order 10, bash-442); fresh: +1s o10 bash-442
- region 6: 94 claims, first at churn +0.6 s (order 10, stress-ng-fork-458); fresh: +1s o10 stress-ng-fork-458
- region 7: 91 claims, first at churn +0.7 s (order 10, bash-442); fresh: +1s o10 bash-442
- region 8: 69 claims, first at churn +1.3 s (order 10, dd-445); fresh: +1s o10 dd-445

#### `steeragecap/run1`

- non-movable claims, churn: 3:137 4:7 5:5 6:80 7:10 8:143 (382)
- non-movable claims, storm: 4:25 6:40 7:38 8:15 (118)
- non-movable claims, rest: 4:4 6:5 7:11 8:3 (23)
- fresh claims (region label-clean at that moment) by fallback order: o9:2 o10:3
- region 4: 36 claims, first at churn +2.9 s (order 10, stress-ng-pthre-457); fresh: +3s o10 stress-ng-pthre-457
- region 5: 5 claims, first at churn +2570.2 s (order 9, stress-ng-vm-3324137); fresh: +2570s o9 stress-ng-vm-3324137, +3331s o9 stress-ng-pthre-910097
- region 6: 125 claims, first at churn +0.6 s (order 10, bash-441); fresh: +1s o10 bash-441
- region 7: 59 claims, first at churn +0.7 s (order 10, stress-ng-pthre-457); fresh: +1s o10 stress-ng-pthre-457

#### `steeragecap/run2`

- non-movable claims, churn: 3:159 4:16 5:6 6:9 7:78 8:130 (398)
- non-movable claims, storm: 4:43 6:21 7:46 8:5 (115)
- non-movable claims, rest: 4:6 6:14 7:5 (25)
- fresh claims (region label-clean at that moment) by fallback order: o10:4
- region 4: 65 claims, first at churn +1.3 s (order 10, stress-ng-pthre-457); fresh: +1s o10 stress-ng-pthre-457
- region 5: 6 claims, first at churn +0.6 s (order 10, stress-ng-pthre-1005); fresh: +1s o10 stress-ng-pthre-1005
- region 6: 44 claims, first at churn +0.6 s (order 10, bash-438); fresh: +1s o10 bash-438
- region 7: 129 claims, first at churn +0.8 s (order 10, bash-438); fresh: +1s o10 bash-438

#### `steerpackagecap/run1`

- non-movable claims, churn: 1:2 3:329 4:22 5:20 6:27 7:137 8:247 (784)
- non-movable claims, storm: 5:15 6:52 7:40 8:14 (121)
- non-movable claims, rest: 5:15 6:3 7:2 (20)
- fresh claims (region label-clean at that moment) by fallback order: o10:4
- region 4: 22 claims, first at churn +2.0 s (order 10, stress-ng-fork-457); fresh: +2s o10 stress-ng-fork-457
- region 5: 50 claims, first at churn +0.7 s (order 10, stress-ng-pthre-592); fresh: +1s o10 stress-ng-pthre-592
- region 6: 82 claims, first at churn +0.8 s (order 10, dd-442); fresh: +1s o10 dd-442
- region 7: 179 claims, first at churn +0.9 s (order 10, stress-ng-pthre-458); fresh: +1s o10 stress-ng-pthre-458

#### `steerpackagecap/run2`

- non-movable claims, churn: 1:1 3:330 4:24 5:40 6:26 7:159 8:262 (842)
- non-movable claims, storm: 4:30 5:55 7:36 8:2 (123)
- non-movable claims, rest: 4:11 5:9 7:6 (26)
- fresh claims (region label-clean at that moment) by fallback order: o10:4
- region 4: 65 claims, first at churn +2.1 s (order 10, stress-ng-pthre-456); fresh: +2s o10 stress-ng-pthre-456
- region 5: 104 claims, first at churn +0.8 s (order 10, ld-1279); fresh: +1s o10 ld-1279
- region 6: 26 claims, first at churn +0.8 s (order 10, bash-442); fresh: +1s o10 bash-442
- region 7: 201 claims, first at churn +1.0 s (order 10, bash-442); fresh: +1s o10 bash-442

#### `steer4agecap/run1`

- non-movable claims, churn: 3:103 4:11 5:101 6:5 7:4 8:161 (385)
- non-movable claims, storm: 5:99 8:20 (119)
- non-movable claims, rest: 5:38 (38)
- fresh claims (region label-clean at that moment) by fallback order: o9:7 o10:9
- region 4: 11 claims, first at churn +1221.3 s (order 9, stress-ng-vm-1777516); fresh: +1221s o9 stress-ng-vm-1777516, +1571s o10 stress-ng-pthre-37021, +1811s o10 <...>-905822, +1860s o9 stress-ng-fork-1014128, +2740s o10 stress-ng-vm-3791007, +4548s o10 stress-ng-vm-116908, +7133s o9 stress-ng-vm-1483934, +9323s o10 stress-ng-pthre-820491
- region 5: 238 claims, first at churn +3.4 s (order 9, stress-ng-pthre-458); fresh: +3s o9 stress-ng-pthre-458
- region 6: 5 claims, first at churn +1221.3 s (order 9, stress-ng-vm-1777516); fresh: +1221s o9 stress-ng-vm-1777516, +2419s o10 stress-ng-pthre-2874312, +4918s o9 bash-440, +9323s o10 stress-ng-pthre-820491
- region 7: 4 claims, first at churn +8767.5 s (order 9, stress-ng-vm-1695623); fresh: +8768s o9 stress-ng-vm-1695623, +9323s o10 stress-ng-pthre-820491, +9594s o10 stress-ng-pthre-2251723

#### `steer4agecap/run2`

- non-movable claims, churn: 3:96 4:83 5:1 6:5 7:4 8:148 (337)
- non-movable claims, storm: 4:94 8:20 (114)
- non-movable claims, rest: 4:39 (39)
- fresh claims (region label-clean at that moment) by fallback order: o9:6 o10:1
- region 4: 216 claims, first at churn +1.3 s (order 10, dd-440); fresh: +1s o10 dd-440
- region 5: 1 claims, first at churn +935.0 s (order 9, stress-ng-vm-3689383); fresh: +935s o9 stress-ng-vm-3689383
- region 6: 5 claims, first at churn +1942.4 s (order 9, stress-ng-pthre-1418465); fresh: +1942s o9 stress-ng-pthre-1418465
- region 7: 4 claims, first at churn +2134.0 s (order 9, stress-ng-vm-2007266); fresh: +2134s o9 stress-ng-vm-2007266, +7950s o9 stress-ng-vm-844249, +10307s o9 bash-437, +10680s o9 stress-ng-vm-967103

#### `steer4packagecap/run1`

- non-movable claims, churn: 3:182 4:155 5:9 6:20 7:8 8:242 (616)
- non-movable claims, storm: 4:101 8:22 (123)
- non-movable claims, rest: 4:35 (35)
- fresh claims (region label-clean at that moment) by fallback order: o9:4 o10:4
- region 4: 291 claims, first at churn +5.4 s (order 10, stress-ng-pthre-459); fresh: +5s o10 stress-ng-pthre-459
- region 5: 9 claims, first at churn +207.8 s (order 10, stress-ng-pthre-1474639); fresh: +208s o10 stress-ng-pthre-1474639, +2130s o10 stress-ng-pthre-2002376
- region 6: 20 claims, first at churn +207.8 s (order 10, stress-ng-fork-1474637); fresh: +208s o10 stress-ng-fork-1474637, +3428s o9 stress-ng-pthre-764754, +3496s o9 stress-ng-pthre-1013809, +7039s o9 stress-ng-pthre-1181569
- region 7: 8 claims, first at churn +947.7 s (order 9, stress-ng-vm-3630729); fresh: +948s o9 stress-ng-vm-3630729

#### `steer4packagecap/run2`

- non-movable claims, churn: 3:177 4:162 5:15 6:4 7:1 8:256 (615)
- non-movable claims, storm: 4:84 8:35 (119)
- non-movable claims, rest: 4:38 (38)
- fresh claims (region label-clean at that moment) by fallback order: o9:1 o10:3
- region 4: 284 claims, first at churn +2.7 s (order 10, stress-ng-pthre-454); fresh: +3s o10 stress-ng-pthre-454
- region 5: 15 claims, first at churn +197.2 s (order 10, stress-ng-pthre-1456951); fresh: +197s o10 stress-ng-pthre-1456951
- region 6: 4 claims, first at churn +197.3 s (order 9, stress-ng-pthre-1456951); fresh: +197s o9 stress-ng-pthre-1456951
- region 7: 1 claims, first at churn +79.1 s (order 10, stress-ng-pthre-498548); fresh: +79s o10 stress-ng-pthre-498548
