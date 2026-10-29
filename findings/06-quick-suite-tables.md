
### arm `base` — 6 run(s): run1, run2, run3, run4, run5, run6

| phase | U_2M (unmovable-block frac) | A_2M now | A_2M after perfect compaction | unmovable pages | scatter | 1G regions UNM / MOV / FREE | free 2M blocks (pagetypeinfo) | nr_free_pages_blocks |
|---|---|---|---|---|---|---|---|---|
| p0-boot | 0.079 | 0.894 | 0.921 | 133543 | 1.2 | 4 / 0 / 4 | 3660 | 1873664 |
| p0-after-probe | 0.080 | 0.892 | 0.920 | 131384 | 1.3 | 5 / 0 / 3 | 3656 | 1871616 |
| p1-slab | 0.223 | 0.745 | 0.777 | 243180 | 1.9 | 7 / 0 / 1 | 3046 | 1559552 |
| p2-proc | 0.214 | 0.749 | 0.786 | 167372 | 2.7 | 7 / 0 / 1 | 3068 | 1571072 |
| p3-net | 0.215 | 0.749 | 0.784 | 168385 | 2.7 | 7 / 0 / 1 | 3069 | 1571328 |
| p4-cache | 0.230 | 0.716 | 0.770 | 169054 | 2.9 | 7 / 0 / 1 | 2929 | 1499136 |
| p5-before | 0.216 | 0.720 | 0.784 | 168140 | 2.7 | 7 / 0 / 1 | 2948 | 1509376 |
| p5-after-compact | 0.218 | 0.736 | 0.782 | 168118 | 2.7 | 7 / 0 / 1 | 3016 | 1544192 |

| phase | U_po (blocks with allocated non-movable pages / all) | allocated non-movable pages | 1G regions with allocated non-movable | of those blocks: labelled Movable / Unmovable / Reclaimable |
|---|---|---|---|---|
| p0-boot | 0.036 | 60023 | 2 | 0 / 134 / 12 |
| p0-after-probe | 0.036 | 59197 | 2 | 0 / 134 / 12 |
| p1-slab | 0.159 | 113732 | 6 | 0 / 247 / 403 |
| p2-proc | 0.154 | 113160 | 6 | 0 / 247 / 384 |
| p3-net | 0.154 | 114453 | 6 | 0 / 247 / 384 |
| p4-cache | 0.150 | 114398 | 6 | 0 / 247 / 368 |
| p5-before | 0.150 | 114397 | 6 | 0 / 247 / 368 |
| p5-after-compact | 0.158 | 114398 | 6 | 31 / 247 / 368 |

| phase | pageblocks labelled Unmovable | Reclaimable | Movable | HighAtomic | CMA |
|---|---|---|---|---|---|
| p0-boot | 134 | 12 | 3935 | 0 | 16 |
| p0-after-probe | 134 | 12 | 3935 | 0 | 16 |
| p1-slab | 247 | 1785 | 2052 | 0 | 16 |
| p2-proc | 247 | 1785 | 2052 | 0 | 16 |
| p3-net | 247 | 1785 | 2052 | 0 | 16 |
| p4-cache | 247 | 492 | 3343 | 0 | 16 |
| p5-before | 247 | 494 | 3340 | 0 | 16 |
| p5-after-compact | 247 | 494 | 3374 | 0 | 16 |

| probe | THP success (madvise probe) | fault p50 µs | fault p99 µs | thp_fault_alloc Δ | thp_fault_fallback Δ | hugetlb 2M got/asked | hugetlb 1G got/asked |
|---|---|---|---|---|---|---|---|
| p0-boot | 1.000 | 88.7 | 113.4 | 769 | 0 | 480/480 | 4/4 |
| p5-before | 1.000 | 51.1 | 77.4 | 769 | 0 | 480/480 | 1/4 |
| p5-after-compact | 1.000 | 50.4 | 74.0 | 769 | 0 | 480/480 | 1/4 |

| extfrag event (median count per run) | count |
|---|---|
| claim-wholeblock[2<-1] order0 | 713 |
| claim-wholeblock[1<-2] order0 | 650 |
| claim-wholeblock[2<-1] order3 | 127 |
| claim-wholeblock[0<-1] order0 | 48 |
| claim-wholeblock[2<-1] order2 | 20 |
| claim-wholeblock[0<-1] order3 | 6 |
| claim-wholeblock[2<-0] order0 | 3 |
| claim-wholeblock[0<-1] order1 | 3 |
| claim-wholeblock[2<-0] order3 | 2 |
| claim-wholeblock[0<-1] order2 | 2 |
| claim-wholeblock[1<-2] order6 | 1 |
| claim-wholeblock[1<-0] order0 | 1 |

| activity (boot → p5-after-compact unless noted; median per run) | value |
|---|---|
| Δ compact_stall | 0 |
| Δ compact_success | 0 |
| Δ compact_fail | 0 |
| Δ compact_daemon_wake | 0 |
| Δ pgmigrate_success | 56865 |
| Δ pgmigrate_fail | 500 |
| Δ allocstall_normal | 0 |
| Δ allocstall_movable | 0 |
| Δ pgsteal_kswapd | 0 |
| Δ pgsteal_direct | 2264103 |
| Δ pgsteal_khugepaged | 0 |
| Δ thp_fault_alloc | 2307 |
| Δ thp_fault_fallback | 0 |
| Δ compact_success p5-before → p5-after-compact (explicit compact_memory) | 0 |
| Δ pgmigrate_success p5-before → p5-after-compact | 56865 |
| nr_slab_unreclaimable @ p1-slab (pages) | 14790 |
| nr_slab_reclaimable @ p1-slab (pages) | 115668 |
| nr_slab_unreclaimable @ p4-cache (pages) | 9868 |
| nr_slab_reclaimable @ p4-cache (pages) | 37688 |
| nr_slab_unreclaimable @ p5-before (pages) | 9868 |
| nr_slab_reclaimable @ p5-before (pages) | 37491 |
| PSI memory full total @ p5-before (µs) | 556668 |
| PSI memory full accrued during p4 (µs) | 554090 |
| fragcg memory.events max / oom_kill | 59940 / 2 |

| run | U_2M p0 | U_2M p1 | U_2M p4 | U_2M p5-before | U_2M p5-after | 1G UNM p5-before | THP success p5-before | 1G hugetlb p5-before | 1G hugetlb p5-after |
|---|---|---|---|---|---|---|---|---|---|
| run1 | 0.078 | 0.226 | 0.225 | 0.212 | 0.208 | 7 | 1.000 | 1 | 1 |
| run2 | 0.077 | 0.221 | 0.212 | 0.204 | 0.206 | 7 | 1.000 | 1 | 1 |
| run3 | 0.081 | 0.236 | 0.236 | 0.220 | 0.227 | 7 | 1.000 | 1 | 1 |
| run4 | 0.079 | 0.216 | 0.222 | 0.218 | 0.224 | 7 | 1.000 | 1 | 1 |
| run5 | 0.079 | 0.221 | 0.256 | 0.246 | 0.240 | 7 | 1.000 | 1 | 1 |
| run6 | 0.078 | 0.227 | 0.264 | 0.214 | 0.212 | 7 | 1.000 | 1 | 1 |

| page_owner @ end of run: page type in block type | pages (median) |
|---|---|
| Movable in Movable block | 118833 |
| Unmovable in Unmovable block | 64299 |
| Reclaimable in Reclaimable block | 37083 |
| Unmovable in Movable block | 11667 |
| Unmovable in CMA block | 512 |

| top non-movable allocation sites (first run) | pages | allocs |
|---|---|---|
| `Unmovable | register_early_stack <- init_page_owner <- page_ext_init` | 36940 | 36940 |
| `Unmovable | filemap_alloc_folio_noprof.part.0 <- __filemap_get_folio_mpol <- __getblk_slow` | 18915 | 18915 |
| `Reclaimable | ext4_alloc_inode <- alloc_inode <- new_inode` | 17376 | 2172 |
| `Reclaimable | ext4_alloc_inode <- alloc_inode <- iget_locked` | 5800 | 725 |
| `Unmovable | __rb_allocate_pages <- ring_buffer_resize <- __tracing_resize_ring_buffer.part.0` | 4169 | 4169 |
| `Reclaimable | proc_alloc_inode <- alloc_inode <- new_inode` | 3972 | 993 |
| `Reclaimable | __d_alloc <- d_alloc_parallel <- __lookup_slow` | 1943 | 1943 |
| `Reclaimable | __d_alloc <- d_alloc_parallel <- lookup_open` | 1528 | 1528 |
| `Reclaimable | alloc_buffer_head <- __getblk_slow <- bdev_getblk` | 1457 | 1457 |
| `Reclaimable | alloc_inode <- iget_locked <- kernfs_get_inode` | 1428 | 357 |
| `Unmovable | skb_page_frag_refill <- sk_page_frag_refill <- tcp_sendmsg_locked` | 1328 | 166 |
| `Reclaimable | __d_alloc <- d_alloc_parallel <- proc_fill_cache` | 1106 | 1106 |
| `Unmovable | mempool_alloc_pages <- mempool_init_node <- mempool_init_noprof` | 1024 | 2 |
| `Unmovable | alloc_slab_obj_exts <- __d_alloc <- d_alloc_parallel` | 851 | 851 |
| `Reclaimable | xas_alloc <- xas_create <- xas_store` | 808 | 202 |

| extfrag events per phase (median per run) | claim by movable | claim by non-movable |
|---|---|---|
| p1 | 0 | 942 |
| p4 | 651 | 0 |

workload sanity: compiles in phase 2 median 10970

### arm `base-3g` — 3 run(s): run1, run2, run3

| phase | U_2M (unmovable-block frac) | A_2M now | A_2M after perfect compaction | unmovable pages | scatter | 1G regions UNM / MOV / FREE | free 2M blocks (pagetypeinfo) | nr_free_pages_blocks |
|---|---|---|---|---|---|---|---|---|
| p0-boot | 0.113 | 0.815 | 0.887 | 67829 | 1.3 | 2 / 0 / 1 | 1251 | 640512 |
| p0-after-probe | 0.118 | 0.811 | 0.881 | 66089 | 1.4 | 2 / 0 / 1 | 1246 | 637952 |
| p1-slab | 0.697 | 0.270 | 0.303 | 186364 | 3.0 | 3 / 0 / 0 | 413 | 211456 |
| p2-proc | 0.678 | 0.253 | 0.322 | 105644 | 5.0 | 3 / 0 / 0 | 389 | 199168 |
| p3-net | 0.677 | 0.253 | 0.323 | 106370 | 5.0 | 3 / 0 / 0 | 389 | 199168 |
| p4-cache | 0.685 | 0.195 | 0.315 | 106575 | 5.1 | 3 / 0 / 0 | 298 | 152576 |
| p5-before | 0.638 | 0.299 | 0.362 | 105852 | 4.7 | 3 / 0 / 0 | 459 | 235008 |
| p5-after-compact | 0.630 | 0.330 | 0.370 | 106103 | 4.6 | 3 / 0 / 0 | 507 | 259584 |

| phase | U_po (blocks with allocated non-movable pages / all) | allocated non-movable pages | 1G regions with allocated non-movable | of those blocks: labelled Movable / Unmovable / Reclaimable |
|---|---|---|---|---|
| p0-boot | 0.052 | 35544 | 2 | 0 / 67 / 12 |
| p0-after-probe | 0.052 | 34960 | 2 | 0 / 67 / 12 |
| p1-slab | 0.600 | 93985 | 3 | 25 / 164 / 732 |
| p2-proc | 0.599 | 92785 | 3 | 25 / 164 / 730 |
| p3-net | 0.599 | 93622 | 3 | 25 / 164 / 730 |
| p4-cache | 0.596 | 93113 | 3 | 667 / 159 / 104 |
| p5-before | 0.607 | 93121 | 3 | 683 / 159 / 104 |
| p5-after-compact | 0.603 | 93126 | 3 | 677 / 159 / 104 |

| phase | pageblocks labelled Unmovable | Reclaimable | Movable | HighAtomic | CMA |
|---|---|---|---|---|---|
| p0-boot | 70 | 14 | 1437 | 0 | 16 |
| p0-after-probe | 70 | 14 | 1437 | 0 | 16 |
| p1-slab | 193 | 1174 | 229 | 0 | 16 |
| p2-proc | 173 | 1148 | 262 | 0 | 16 |
| p3-net | 198 | 1134 | 262 | 0 | 16 |
| p4-cache | 277 | 207 | 1953 | 0 | 16 |
| p5-before | 190 | 144 | 1969 | 0 | 16 |
| p5-after-compact | 173 | 115 | 1963 | 0 | 16 |

| probe | THP success (madvise probe) | fault p50 µs | fault p99 µs | thp_fault_alloc Δ | thp_fault_fallback Δ | hugetlb 2M got/asked | hugetlb 1G got/asked |
|---|---|---|---|---|---|---|---|
| p0-boot | 1.000 | 89.4 | 114.8 | 513 | 0 | 128/128 | 1/1 |
| p5-before | 0.895 | 52.0 | 2465.4 | 459 | 54 | 128/128 | 0/1 |
| p5-after-compact | 0.984 | 51.5 | 589.4 | 505 | 8 | 128/128 | 0/1 |

| extfrag event (median count per run) | count |
|---|---|
| steal-partial[1<-2] order0 | 165167 |
| steal-partial[1<-0] order0 | 122978 |
| steal-partial[2<-1] order0 | 4486 |
| steal-partial[2<-0] order0 | 3326 |
| steal-partial[0<-1] order0 | 702 |
| claim-partial[1<-2] order0 | 639 |
| steal-partial[2<-0] order2 | 592 |
| claim-wholeblock[2<-1] order0 | 409 |
| steal-partial[0<-2] order0 | 344 |
| claim-wholeblock[1<-2] order0 | 241 |
| claim-wholeblock[2<-1] order3 | 123 |
| steal-partial[2<-1] order2 | 88 |

| activity (boot → p5-after-compact unless noted; median per run) | value |
|---|---|
| Δ compact_stall | 168 |
| Δ compact_success | 128 |
| Δ compact_fail | 17 |
| Δ compact_daemon_wake | 462 |
| Δ pgmigrate_success | 127091 |
| Δ pgmigrate_fail | 3883 |
| Δ allocstall_normal | 47 |
| Δ allocstall_movable | 66 |
| Δ pgsteal_kswapd | 17414 |
| Δ pgsteal_direct | 42112 |
| Δ pgsteal_khugepaged | 0 |
| Δ thp_fault_alloc | 1477 |
| Δ thp_fault_fallback | 62 |
| Δ compact_success p5-before → p5-after-compact (explicit compact_memory) | 1 |
| Δ pgmigrate_success p5-before → p5-after-compact | 42053 |
| nr_slab_unreclaimable @ p1-slab (pages) | 16203 |
| nr_slab_reclaimable @ p1-slab (pages) | 118528 |
| nr_slab_unreclaimable @ p4-cache (pages) | 11423 |
| nr_slab_reclaimable @ p4-cache (pages) | 38902 |
| nr_slab_unreclaimable @ p5-before (pages) | 11423 |
| nr_slab_reclaimable @ p5-before (pages) | 38916 |
| PSI memory full total @ p5-before (µs) | 530827 |
| PSI memory full accrued during p4 (µs) | 32184 |
| fragcg memory.events max / oom_kill | 2980 / 23 |

| run | U_2M p0 | U_2M p1 | U_2M p4 | U_2M p5-before | U_2M p5-after | 1G UNM p5-before | THP success p5-before | 1G hugetlb p5-before | 1G hugetlb p5-after |
|---|---|---|---|---|---|---|---|---|---|
| run1 | 0.111 | 0.638 | 0.631 | 0.609 | 0.587 | 3 | 0.924 | 0 | 0 |
| run2 | 0.113 | 0.697 | 0.714 | 0.638 | 0.630 | 3 | 0.895 | 0 | 0 |
| run3 | 0.114 | 0.742 | 0.685 | 0.648 | 0.638 | 3 | 0.866 | 0 | 0 |

| page_owner @ end of run: page type in block type | pages (median) |
|---|---|
| Movable in Movable block | 103583 |
| Unmovable in Unmovable block | 35150 |
| Reclaimable in Reclaimable block | 21796 |
| Unmovable in Movable block | 19179 |
| Reclaimable in Movable block | 17167 |
| Movable in CMA block | 7758 |
| Movable in Reclaimable block | 434 |
| Unmovable in CMA block | 210 |
| Reclaimable in Unmovable block | 58 |
| Unmovable in Reclaimable block | 6 |

| top non-movable allocation sites (first run) | pages | allocs |
|---|---|---|
| `Unmovable | filemap_alloc_folio_noprof.part.0 <- __filemap_get_folio_mpol <- __getblk_slow` | 19166 | 19166 |
| `Reclaimable | ext4_alloc_inode <- alloc_inode <- new_inode` | 16736 | 2092 |
| `Unmovable | register_early_stack <- init_page_owner <- page_ext_init` | 13900 | 13900 |
| `Reclaimable | ext4_alloc_inode <- alloc_inode <- iget_locked` | 5744 | 718 |
| `Unmovable | __rb_allocate_pages <- ring_buffer_resize <- __tracing_resize_ring_buffer.part.0` | 4168 | 4168 |
| `Reclaimable | proc_alloc_inode <- alloc_inode <- new_inode` | 4098 | 1026 |
| `Reclaimable | __d_alloc <- d_alloc_parallel <- __lookup_slow` | 3869 | 3869 |
| `Reclaimable | __d_alloc <- d_alloc_parallel <- lookup_open` | 2063 | 2063 |
| `Unmovable | alloc_slab_obj_exts <- __d_alloc <- d_alloc_parallel` | 2036 | 2036 |
| `Reclaimable | alloc_buffer_head <- __getblk_slow <- bdev_getblk` | 1431 | 1431 |
| `Unmovable | mempool_alloc_pages <- mempool_init_node <- mempool_init_noprof` | 1024 | 2 |
| `Reclaimable | alloc_inode <- iget_locked <- kernfs_get_inode` | 916 | 229 |
| `Reclaimable | xas_alloc <- xas_create <- xas_store` | 840 | 210 |
| `Reclaimable | __d_alloc <- d_alloc_parallel <- proc_fill_cache` | 824 | 824 |
| `Unmovable | __kernfs_new_node <- kernfs_new_node <- __kernfs_create_file` | 693 | 693 |

| extfrag events per phase (median per run) | claim by movable | claim by non-movable | claim-partial by movable | claim-partial by non-movable | steal by movable | steal-partial by movable | steal-partial by non-movable |
|---|---|---|---|---|---|---|---|
| p1 | 0 | 603 | 0 | 48 | 0 | 0 | 10518 |
| p2 | 11 | 0 | 0 | 0 | 0 | 0 | 0 |
| p3 | 0 | 10 | 0 | 0 | 0 | 0 | 0 |
| p4 | 245 | 0 | 660 | 0 | 0 | 283465 | 0 |

workload sanity: compiles in phase 2 median 10971

### arm `base-v2` — 3 run(s): run1, run2, run3

kernel: `arm=base mem=8G kernel=default(kdev.env)`

| phase | U_2M (unmovable-block frac) | A_2M now | A_2M after perfect compaction | unmovable pages | scatter | 1G regions UNM / MOV / FREE | free 2M blocks (pagetypeinfo) | nr_free_pages_blocks |
|---|---|---|---|---|---|---|---|---|
| p0-boot | 0.078 | 0.894 | 0.922 | 133172 | 1.2 | 4 / 0 / 4 | 3661 | 1874432 |
| p0-after-probe | 0.081 | 0.892 | 0.919 | 131418 | 1.3 | 4 / 0 / 4 | 3654 | 1870848 |
| p1-slab | 0.227 | 0.746 | 0.773 | 243701 | 1.9 | 7 / 0 / 1 | 3053 | 1561088 |
| p2-proc | 0.215 | 0.748 | 0.785 | 168116 | 2.7 | 7 / 0 / 1 | 3065 | 1569280 |
| p3-net | 0.217 | 0.749 | 0.783 | 168636 | 2.7 | 7 / 0 / 1 | 3066 | 1569792 |
| p4-cache | 0.237 | 0.699 | 0.763 | 169817 | 2.9 | 7 / 0 / 1 | 2853 | 1460736 |
| p5-before | 0.243 | 0.704 | 0.757 | 169013 | 3.0 | 7 / 0 / 1 | 2879 | 1474048 |
| p5-after-compact | 0.240 | 0.729 | 0.760 | 168989 | 3.0 | 7 / 0 / 1 | 2984 | 1527808 |

| phase | U_po (blocks with allocated non-movable pages / all) | allocated non-movable pages | 1G regions with allocated non-movable | of those blocks: labelled Movable / Unmovable / Reclaimable |
|---|---|---|---|---|
| p0-boot | 0.036 | 59901 | 2 | 0 / 134 / 12 |
| p0-after-probe | 0.036 | 59116 | 2 | 0 / 134 / 12 |
| p1-slab | 0.164 | 114512 | 6 | 0 / 249 / 425 |
| p2-proc | 0.162 | 113922 | 6 | 0 / 249 / 416 |
| p3-net | 0.162 | 114724 | 6 | 0 / 249 / 416 |
| p4-cache | 0.156 | 114790 | 6 | 0 / 249 / 393 |
| p5-before | 0.156 | 114786 | 6 | 0 / 249 / 393 |
| p5-after-compact | 0.164 | 114795 | 6 | 32 / 249 / 393 |

| phase | pageblocks labelled Unmovable | Reclaimable | Movable | HighAtomic | CMA |
|---|---|---|---|---|---|
| p0-boot | 134 | 16 | 3931 | 0 | 16 |
| p0-after-probe | 134 | 16 | 3931 | 0 | 16 |
| p1-slab | 252 | 1850 | 1977 | 0 | 16 |
| p2-proc | 252 | 1850 | 1977 | 0 | 16 |
| p3-net | 252 | 1850 | 1977 | 0 | 16 |
| p4-cache | 250 | 489 | 3340 | 0 | 16 |
| p5-before | 250 | 489 | 3340 | 0 | 16 |
| p5-after-compact | 250 | 491 | 3375 | 0 | 16 |

| probe | THP success (madvise probe) | fault p50 µs | fault p99 µs | thp_fault_alloc Δ | thp_fault_fallback Δ | hugetlb 2M got/asked | hugetlb 1G got/asked |
|---|---|---|---|---|---|---|---|
| p0-boot | 1.000 | 90.0 | 120.1 | 513 | 0 | 448/448 | 3/3 |
| p5-before | 1.000 | 49.8 | 74.5 | 513 | 0 | 448/448 | 1/3 |
| p5-after-compact | 1.000 | 49.0 | 75.0 | 513 | 0 | 448/448 | 1/3 |

| extfrag event (median count per run) | count |
|---|---|
| claim-wholeblock[2<-1] order0 | 730 |
| claim-wholeblock[1<-2] order0 | 703 |
| claim-wholeblock[2<-1] order3 | 143 |
| claim-wholeblock[0<-1] order0 | 52 |
| claim-wholeblock[2<-1] order2 | 38 |
| claim-wholeblock[0<-1] order3 | 5 |
| claim-wholeblock[0<-1] order1 | 4 |
| claim-wholeblock[2<-0] order0 | 4 |
| claim-wholeblock[0<-1] order2 | 3 |
| claim-wholeblock[1<-0] order0 | 2 |
| claim-wholeblock[1<-2] order4 | 1 |
| claim-wholeblock[1<-2] order2 | 1 |

| activity (boot → p5-after-compact unless noted; median per run) | value |
|---|---|
| Δ compact_stall | 0 |
| Δ compact_success | 0 |
| Δ compact_fail | 0 |
| Δ compact_daemon_wake | 0 |
| Δ pgmigrate_success | 79447 |
| Δ pgmigrate_fail | 529 |
| Δ allocstall_normal | 0 |
| Δ allocstall_movable | 0 |
| Δ pgsteal_kswapd | 0 |
| Δ pgsteal_direct | 45596 |
| Δ pgsteal_khugepaged | 0 |
| Δ thp_fault_alloc | 1539 |
| Δ thp_fault_fallback | 0 |
| Δ compact_success p5-before → p5-after-compact (explicit compact_memory) | 0 |
| Δ pgmigrate_success p5-before → p5-after-compact | 79447 |
| nr_slab_unreclaimable @ p1-slab (pages) | 14683 |
| nr_slab_reclaimable @ p1-slab (pages) | 116402 |
| nr_slab_unreclaimable @ p4-cache (pages) | 9872 |
| nr_slab_reclaimable @ p4-cache (pages) | 37837 |
| nr_slab_unreclaimable @ p5-before (pages) | 9760 |
| nr_slab_reclaimable @ p5-before (pages) | 37812 |
| PSI memory full total @ p5-before (µs) | 34559 |
| PSI memory full accrued during p4 (µs) | 27347 |
| fragcg memory.events max / oom_kill | 3201 / 15 |

| run | U_2M p0 | U_2M p1 | U_2M p4 | U_2M p5-before | U_2M p5-after | 1G UNM p5-before | THP success p5-before | 1G hugetlb p5-before | 1G hugetlb p5-after |
|---|---|---|---|---|---|---|---|---|---|
| run1 | 0.079 | 0.230 | 0.249 | 0.246 | 0.244 | 7 | 1.000 | 1 | 1 |
| run2 | 0.078 | 0.227 | 0.217 | 0.207 | 0.206 | 7 | 1.000 | 1 | 1 |
| run3 | 0.078 | 0.223 | 0.237 | 0.243 | 0.240 | 7 | 1.000 | 1 | 1 |

| page_owner @ end of run: page type in block type | pages (median) |
|---|---|
| Movable in Movable block | 121813 |
| Unmovable in Unmovable block | 65131 |
| Reclaimable in Reclaimable block | 38140 |
| Unmovable in Movable block | 11138 |
| Unmovable in CMA block | 512 |

| top non-movable allocation sites (first run) | pages | allocs |
|---|---|---|
| `Unmovable | register_early_stack <- init_page_owner <- page_ext_init` | 36940 | 36940 |
| `Unmovable | filemap_alloc_folio_noprof.part.0 <- __filemap_get_folio_mpol <- __getblk_slow` | 19095 | 19095 |
| `Reclaimable | ext4_alloc_inode <- alloc_inode <- new_inode` | 17152 | 2144 |
| `Reclaimable | ext4_alloc_inode <- alloc_inode <- iget_locked` | 6240 | 780 |
| `Unmovable | __rb_allocate_pages <- ring_buffer_resize <- __tracing_resize_ring_buffer.part.0` | 4168 | 4168 |
| `Reclaimable | proc_alloc_inode <- alloc_inode <- new_inode` | 3904 | 976 |
| `Reclaimable | __d_alloc <- d_alloc_parallel <- __lookup_slow` | 1966 | 1966 |
| `Reclaimable | __d_alloc <- d_alloc_parallel <- lookup_open` | 1597 | 1597 |
| `Reclaimable | alloc_buffer_head <- __getblk_slow <- bdev_getblk` | 1469 | 1469 |
| `Reclaimable | alloc_inode <- iget_locked <- kernfs_get_inode` | 1424 | 356 |
| `Reclaimable | __d_alloc <- d_alloc_parallel <- proc_fill_cache` | 1053 | 1053 |
| `Unmovable | mempool_alloc_pages <- mempool_init_node <- mempool_init_noprof` | 1024 | 2 |
| `Reclaimable | xas_alloc <- xas_create <- xas_store` | 792 | 198 |
| `Unmovable | alloc_slab_obj_exts <- __d_alloc <- d_alloc_parallel` | 785 | 785 |
| `Unmovable | __kernfs_new_node <- kernfs_new_node <- __kernfs_create_file` | 696 | 696 |

| extfrag events per phase (median per run) | claim by movable | claim by non-movable |
|---|---|---|
| p1 | 0 | 979 |
| p4 | 704 | 0 |

workload sanity: compiles in phase 2 median 12126

### arm `defrag` — 6 run(s): run1, run2, run3, run4, run5, run6

| phase | U_2M (unmovable-block frac) | A_2M now | A_2M after perfect compaction | unmovable pages | scatter | 1G regions UNM / MOV / FREE | free 2M blocks (pagetypeinfo) | nr_free_pages_blocks |
|---|---|---|---|---|---|---|---|---|
| p0-boot | 0.078 | 0.894 | 0.922 | 132733 | 1.2 | 4 / 0 / 4 | 3661 | 1874432 |
| p0-after-probe | 0.080 | 0.893 | 0.920 | 131244 | 1.3 | 4 / 0 / 4 | 3656 | 1872128 |
| p1-slab | 0.227 | 0.743 | 0.773 | 243435 | 1.9 | 7 / 0 / 1 | 3038 | 1555200 |
| p2-proc | 0.217 | 0.746 | 0.783 | 167414 | 2.7 | 7 / 0 / 1 | 3056 | 1564672 |
| p3-net | 0.216 | 0.746 | 0.784 | 167694 | 2.7 | 7 / 0 / 1 | 3057 | 1565184 |
| p4-cache | 0.227 | 0.726 | 0.773 | 168218 | 2.8 | 7 / 0 / 1 | 2971 | 1521152 |
| p5-before | 0.212 | 0.730 | 0.788 | 167491 | 2.6 | 7 / 0 / 1 | 2991 | 1531392 |
| p5-after-compact | 0.213 | 0.743 | 0.787 | 167551 | 2.7 | 7 / 0 / 1 | 3042 | 1557504 |

| phase | U_po (blocks with allocated non-movable pages / all) | allocated non-movable pages | 1G regions with allocated non-movable | of those blocks: labelled Movable / Unmovable / Reclaimable |
|---|---|---|---|---|
| p0-boot | 0.036 | 59824 | 2 | 0 / 134 / 11 |
| p0-after-probe | 0.036 | 58966 | 2 | 0 / 134 / 11 |
| p1-slab | 0.164 | 114408 | 6 | 0 / 245 / 425 |
| p2-proc | 0.162 | 113723 | 6 | 0 / 245 / 417 |
| p3-net | 0.162 | 114039 | 6 | 0 / 245 / 416 |
| p4-cache | 0.157 | 113921 | 6 | 0 / 245 / 394 |
| p5-before | 0.157 | 113926 | 6 | 0 / 245 / 394 |
| p5-after-compact | 0.164 | 113927 | 6 | 30 / 245 / 394 |

| phase | pageblocks labelled Unmovable | Reclaimable | Movable | HighAtomic | CMA |
|---|---|---|---|---|---|
| p0-boot | 134 | 12 | 3935 | 0 | 16 |
| p0-after-probe | 134 | 12 | 3935 | 0 | 16 |
| p1-slab | 248 | 1784 | 2045 | 0 | 16 |
| p2-proc | 248 | 1784 | 2045 | 0 | 16 |
| p3-net | 248 | 1784 | 2045 | 0 | 16 |
| p4-cache | 246 | 490 | 3346 | 0 | 16 |
| p5-before | 246 | 492 | 3343 | 0 | 16 |
| p5-after-compact | 246 | 492 | 3378 | 0 | 16 |

| probe | THP success (madvise probe) | fault p50 µs | fault p99 µs | thp_fault_alloc Δ | thp_fault_fallback Δ | hugetlb 2M got/asked | hugetlb 1G got/asked |
|---|---|---|---|---|---|---|---|
| p0-boot | 1.000 | 90.1 | 116.2 | 769 | 0 | 480/480 | 4/4 |
| p5-before | 1.000 | 49.6 | 74.0 | 769 | 0 | 480/480 | 1/4 |
| p5-after-compact | 1.000 | 49.9 | 75.2 | 769 | 0 | 480/480 | 1/4 |

| extfrag event (median count per run) | count |
|---|---|
| claim-wholeblock[2<-1] order0 | 700 |
| claim-wholeblock[1<-2] order0 | 669 |
| claim-wholeblock[2<-1] order3 | 156 |
| claim-wholeblock[0<-1] order0 | 52 |
| claim-wholeblock[2<-1] order2 | 29 |
| claim-wholeblock[0<-1] order1 | 5 |
| claim-wholeblock[2<-0] order0 | 5 |
| claim-wholeblock[0<-1] order3 | 3 |
| claim-wholeblock[0<-1] order2 | 2 |
| claim-wholeblock[1<-0] order0 | 2 |
| claim-wholeblock[2<-0] order2 | 1 |
| claim-wholeblock[2<-0] order3 | 1 |

| activity (boot → p5-after-compact unless noted; median per run) | value |
|---|---|
| Δ compact_stall | 0 |
| Δ compact_success | 0 |
| Δ compact_fail | 0 |
| Δ compact_daemon_wake | 0 |
| Δ pgmigrate_success | 39920 |
| Δ pgmigrate_fail | 464 |
| Δ allocstall_normal | 0 |
| Δ allocstall_movable | 0 |
| Δ pgsteal_kswapd | 0 |
| Δ pgsteal_direct | 2457209 |
| Δ pgsteal_khugepaged | 0 |
| Δ thp_fault_alloc | 2307 |
| Δ thp_fault_fallback | 0 |
| Δ compact_success p5-before → p5-after-compact (explicit compact_memory) | 0 |
| Δ pgmigrate_success p5-before → p5-after-compact | 39920 |
| nr_slab_unreclaimable @ p1-slab (pages) | 14760 |
| nr_slab_reclaimable @ p1-slab (pages) | 114930 |
| nr_slab_unreclaimable @ p4-cache (pages) | 9773 |
| nr_slab_reclaimable @ p4-cache (pages) | 37260 |
| nr_slab_unreclaimable @ p5-before (pages) | 9754 |
| nr_slab_reclaimable @ p5-before (pages) | 37246 |
| PSI memory full total @ p5-before (µs) | 594375 |
| PSI memory full accrued during p4 (µs) | 590358 |
| fragcg memory.events max / oom_kill | 49583 / 3 |

| run | U_2M p0 | U_2M p1 | U_2M p4 | U_2M p5-before | U_2M p5-after | 1G UNM p5-before | THP success p5-before | 1G hugetlb p5-before | 1G hugetlb p5-after |
|---|---|---|---|---|---|---|---|---|---|
| run1 | 0.078 | 0.219 | 0.218 | 0.206 | 0.207 | 7 | 1.000 | 1 | 1 |
| run2 | 0.078 | 0.232 | 0.232 | 0.231 | 0.232 | 7 | 1.000 | 1 | 1 |
| run3 | 0.078 | 0.231 | 0.220 | 0.217 | 0.214 | 7 | 1.000 | 1 | 1 |
| run4 | 0.078 | 0.224 | 0.239 | 0.209 | 0.211 | 7 | 1.000 | 1 | 1 |
| run5 | 0.080 | 0.218 | 0.234 | 0.208 | 0.206 | 7 | 1.000 | 1 | 1 |
| run6 | 0.078 | 0.231 | 0.223 | 0.215 | 0.215 | 7 | 1.000 | 1 | 1 |

| page_owner @ end of run: page type in block type | pages (median) |
|---|---|
| Movable in Movable block | 129162 |
| Unmovable in Unmovable block | 65096 |
| Reclaimable in Reclaimable block | 37680 |
| Unmovable in Movable block | 10893 |
| Unmovable in CMA block | 512 |

| top non-movable allocation sites (first run) | pages | allocs |
|---|---|---|
| `Unmovable | register_early_stack <- init_page_owner <- page_ext_init` | 36940 | 36940 |
| `Unmovable | filemap_alloc_folio_noprof.part.0 <- __filemap_get_folio_mpol <- __getblk_slow` | 19314 | 19314 |
| `Reclaimable | ext4_alloc_inode <- alloc_inode <- new_inode` | 16736 | 2092 |
| `Reclaimable | ext4_alloc_inode <- alloc_inode <- iget_locked` | 5872 | 734 |
| `Unmovable | __rb_allocate_pages <- ring_buffer_resize <- __tracing_resize_ring_buffer.part.0` | 4168 | 4168 |
| `Reclaimable | proc_alloc_inode <- alloc_inode <- new_inode` | 3984 | 996 |
| `Reclaimable | __d_alloc <- d_alloc_parallel <- __lookup_slow` | 1950 | 1950 |
| `Reclaimable | __d_alloc <- d_alloc_parallel <- lookup_open` | 1593 | 1593 |
| `Reclaimable | alloc_buffer_head <- __getblk_slow <- bdev_getblk` | 1450 | 1450 |
| `Reclaimable | alloc_inode <- iget_locked <- kernfs_get_inode` | 1436 | 359 |
| `Reclaimable | __d_alloc <- d_alloc_parallel <- proc_fill_cache` | 1034 | 1034 |
| `Unmovable | mempool_alloc_pages <- mempool_init_node <- mempool_init_noprof` | 1024 | 2 |
| `Unmovable | alloc_slab_obj_exts <- __d_alloc <- d_alloc_parallel` | 930 | 930 |
| `Reclaimable | xas_alloc <- xas_create <- xas_store` | 776 | 194 |
| `Unmovable | __kernfs_new_node <- kernfs_new_node <- __kernfs_create_file` | 714 | 714 |

| extfrag events per phase (median per run) | claim by movable | claim by non-movable |
|---|---|---|
| p1 | 0 | 944 |
| p4 | 671 | 0 |

workload sanity: compiles in phase 2 median 10984

### arm `defrag-3g` — 3 run(s): run1, run2, run3

| phase | U_2M (unmovable-block frac) | A_2M now | A_2M after perfect compaction | unmovable pages | scatter | 1G regions UNM / MOV / FREE | free 2M blocks (pagetypeinfo) | nr_free_pages_blocks |
|---|---|---|---|---|---|---|---|---|
| p0-boot | 0.109 | 0.815 | 0.891 | 67126 | 1.3 | 2 / 0 / 1 | 1253 | 641536 |
| p0-after-probe | 0.118 | 0.812 | 0.881 | 66139 | 1.4 | 2 / 0 / 1 | 1246 | 637952 |
| p1-slab | 0.568 | 0.389 | 0.432 | 183451 | 2.4 | 3 / 0 / 0 | 591 | 301568 |
| p2-proc | 0.520 | 0.425 | 0.480 | 104555 | 3.9 | 3 / 0 / 0 | 653 | 334336 |
| p3-net | 0.514 | 0.426 | 0.486 | 105824 | 3.8 | 3 / 0 / 0 | 655 | 335360 |
| p4-cache | 0.419 | 0.489 | 0.581 | 70523 | 4.6 | 3 / 0 / 0 | 749 | 383488 |
| p5-before | 0.385 | 0.490 | 0.615 | 69404 | 4.3 | 3 / 0 / 0 | 752 | 385024 |
| p5-after-compact | 0.367 | 0.611 | 0.633 | 69439 | 4.2 | 3 / 0 / 0 | 915 | 468480 |

| phase | U_po (blocks with allocated non-movable pages / all) | allocated non-movable pages | 1G regions with allocated non-movable | of those blocks: labelled Movable / Unmovable / Reclaimable |
|---|---|---|---|---|
| p0-boot | 0.053 | 35661 | 2 | 0 / 67 / 12 |
| p0-after-probe | 0.053 | 35032 | 2 | 0 / 67 / 12 |
| p1-slab | 0.466 | 92811 | 3 | 56 / 170 / 475 |
| p2-proc | 0.464 | 91267 | 3 | 56 / 170 / 471 |
| p3-net | 0.462 | 92586 | 3 | 56 / 170 / 469 |
| p4-cache | 0.276 | 38453 | 3 | 8 / 170 / 246 |
| p5-before | 0.276 | 38457 | 3 | 8 / 170 / 246 |
| p5-after-compact | 0.287 | 38466 | 3 | 25 / 170 / 246 |

| phase | pageblocks labelled Unmovable | Reclaimable | Movable | HighAtomic | CMA |
|---|---|---|---|---|---|
| p0-boot | 74 | 14 | 1431 | 0 | 16 |
| p0-after-probe | 74 | 14 | 1431 | 0 | 16 |
| p1-slab | 170 | 1138 | 265 | 0 | 16 |
| p2-proc | 170 | 1122 | 304 | 0 | 16 |
| p3-net | 174 | 1115 | 304 | 0 | 16 |
| p4-cache | 170 | 252 | 1110 | 0 | 16 |
| p5-before | 170 | 257 | 1110 | 0 | 16 |
| p5-after-compact | 170 | 258 | 1126 | 0 | 16 |

| probe | THP success (madvise probe) | fault p50 µs | fault p99 µs | thp_fault_alloc Δ | thp_fault_fallback Δ | hugetlb 2M got/asked | hugetlb 1G got/asked |
|---|---|---|---|---|---|---|---|
| p0-boot | 1.000 | 90.5 | 122.0 | 513 | 0 | 128/128 | 1/1 |
| p5-before | 1.000 | 49.6 | 73.5 | 513 | 0 | 128/128 | 0/1 |
| p5-after-compact | 1.000 | 49.2 | 77.4 | 513 | 0 | 128/128 | 0/1 |

| extfrag event (median count per run) | count |
|---|---|
| claim-wholeblock[1<-2] order0 | 570 |
| claim-wholeblock[2<-1] order0 | 427 |
| claim-wholeblock[1<-2] order9 | 241 |
| claim-wholeblock[2<-1] order3 | 120 |
| claim-wholeblock[0<-1] order0 | 47 |
| claim-wholeblock[2<-1] order2 | 19 |
| claim-wholeblock[1<-2] order4 | 14 |
| claim-partial[1<-2] order0 | 13 |
| claim-wholeblock[0<-1] order3 | 4 |
| claim-wholeblock[2<-0] order0 | 3 |
| claim-wholeblock[0<-1] order1 | 3 |
| claim-wholeblock[2<-0] order3 | 3 |

| activity (boot → p5-after-compact unless noted; median per run) | value |
|---|---|
| Δ compact_stall | 238 |
| Δ compact_success | 5 |
| Δ compact_fail | 233 |
| Δ compact_daemon_wake | 532 |
| Δ pgmigrate_success | 58404 |
| Δ pgmigrate_fail | 6765 |
| Δ allocstall_normal | 377 |
| Δ allocstall_movable | 1856 |
| Δ pgsteal_kswapd | 105430 |
| Δ pgsteal_direct | 80622 |
| Δ pgsteal_khugepaged | 0 |
| Δ thp_fault_alloc | 1539 |
| Δ thp_fault_fallback | 0 |
| Δ compact_success p5-before → p5-after-compact (explicit compact_memory) | 0 |
| Δ pgmigrate_success p5-before → p5-after-compact | 17829 |
| nr_slab_unreclaimable @ p1-slab (pages) | 15104 |
| nr_slab_reclaimable @ p1-slab (pages) | 116547 |
| nr_slab_unreclaimable @ p4-cache (pages) | 9361 |
| nr_slab_reclaimable @ p4-cache (pages) | 5259 |
| nr_slab_unreclaimable @ p5-before (pages) | 9062 |
| nr_slab_reclaimable @ p5-before (pages) | 4440 |
| PSI memory full total @ p5-before (µs) | 540467 |
| PSI memory full accrued during p4 (µs) | 158895 |
| fragcg memory.events max / oom_kill | 3537 / 1 |

| run | U_2M p0 | U_2M p1 | U_2M p4 | U_2M p5-before | U_2M p5-after | 1G UNM p5-before | THP success p5-before | 1G hugetlb p5-before | 1G hugetlb p5-after |
|---|---|---|---|---|---|---|---|---|---|
| run1 | 0.107 | 0.568 | 0.376 | 0.385 | 0.371 | 3 | 1.000 | 0 | 0 |
| run2 | 0.109 | 0.533 | 0.419 | 0.404 | 0.367 | 3 | 1.000 | 0 | 0 |
| run3 | 0.113 | 0.576 | 0.419 | 0.376 | 0.357 | 3 | 1.000 | 0 | 0 |

| page_owner @ end of run: page type in block type | pages (median) |
|---|---|
| Unmovable in Unmovable block | 33291 |
| Movable in Movable block | 32573 |
| Reclaimable in Reclaimable block | 4501 |
| Movable in CMA block | 1313 |
| Unmovable in Movable block | 459 |
| Unmovable in CMA block | 228 |
| Reclaimable in Movable block | 0 |

| top non-movable allocation sites (first run) | pages | allocs |
|---|---|---|
| `Unmovable | register_early_stack <- init_page_owner <- page_ext_init` | 13900 | 13900 |
| `Unmovable | __rb_allocate_pages <- ring_buffer_resize <- __tracing_resize_ring_buffer.part.0` | 4169 | 4169 |
| `Unmovable | filemap_alloc_folio_noprof.part.0 <- __filemap_get_folio_mpol <- __getblk_slow` | 1125 | 1125 |
| `Unmovable | skb_page_frag_refill <- sk_page_frag_refill <- tcp_sendmsg_locked` | 1064 | 133 |
| `Unmovable | mempool_alloc_pages <- mempool_init_node <- mempool_init_noprof` | 1024 | 2 |
| `Reclaimable | ext4_alloc_inode <- alloc_inode <- iget_locked` | 912 | 114 |
| `Unmovable | __kernfs_new_node <- kernfs_new_node <- __kernfs_create_file` | 678 | 678 |
| `Unmovable | copy_process <- kernel_clone <- kernel_thread` | 601 | 426 |
| `Reclaimable | ext4_alloc_inode <- alloc_inode <- new_inode` | 536 | 67 |
| `Reclaimable | proc_alloc_inode <- alloc_inode <- new_inode` | 534 | 138 |
| `Unmovable | btf_check_all_metas <- btf_parse_base <- btf_parse_vmlinux` | 520 | 2 |
| `Unmovable | execmem_alloc <- bpf_prog_pack_alloc <- bpf_jit_binary_pack_alloc` | 512 | 512 |
| `Unmovable | alloc_slab_obj_exts <- __d_alloc <- d_alloc_parallel` | 386 | 386 |
| `Unmovable | virtqueue_add_split <- virtqueue_add_sgs <- virtblk_add_req` | 373 | 90 |
| `Unmovable | mempool_alloc_slab <- mempool_alloc_noprof <- sg_pool_alloc` | 338 | 64 |

| extfrag events per phase (median per run) | claim by movable | claim by non-movable | claim-partial by movable | steal-partial by non-movable |
|---|---|---|---|---|
| p1 | 0 | 629 | 0 | 0 |
| p2 | 12 | 0 | 0 | 0 |
| p3 | 0 | 2 | 0 | 0 |
| p4 | 579 | 0 | 0 | 0 |

workload sanity: compiles in phase 2 median 10967

### arm `steer` — 3 run(s): run1, run2, run3

kernel: `arm=steer mem=8G kernel=/raid/ziy/build/linux-steer/arch/arm64/boot/Image`

| phase | U_2M (unmovable-block frac) | A_2M now | A_2M after perfect compaction | unmovable pages | scatter | 1G regions UNM / MOV / FREE | free 2M blocks (pagetypeinfo) | nr_free_pages_blocks |
|---|---|---|---|---|---|---|---|---|
| p0-boot | 0.078 | 0.894 | 0.922 | 132607 | 1.2 | 4 / 0 / 4 | 3660 | 1873920 |
| p0-after-probe | 0.080 | 0.894 | 0.920 | 131452 | 1.3 | 4 / 0 / 4 | 3664 | 1875968 |
| p1-slab | 0.232 | 0.742 | 0.768 | 243623 | 2.0 | 7 / 0 / 1 | 3037 | 1554432 |
| p2-proc | 0.225 | 0.742 | 0.775 | 168402 | 2.8 | 7 / 0 / 1 | 3038 | 1555456 |
| p3-net | 0.226 | 0.742 | 0.774 | 168978 | 2.8 | 7 / 0 / 1 | 3038 | 1555456 |
| p4-cache | 0.244 | 0.715 | 0.756 | 169935 | 3.0 | 7 / 0 / 1 | 2920 | 1495040 |
| p5-before | 0.235 | 0.716 | 0.765 | 168956 | 2.9 | 7 / 0 / 1 | 2933 | 1501696 |
| p5-after-compact | 0.237 | 0.738 | 0.762 | 169358 | 3.0 | 7 / 0 / 1 | 3022 | 1547264 |

| phase | U_po (blocks with allocated non-movable pages / all) | allocated non-movable pages | 1G regions with allocated non-movable | of those blocks: labelled Movable / Unmovable / Reclaimable |
|---|---|---|---|---|
| p0-boot | 0.036 | 59083 | 2 | 0 / 134 / 11 |
| p0-after-probe | 0.036 | 59027 | 2 | 0 / 134 / 11 |
| p1-slab | 0.175 | 115190 | 6 | 0 / 252 / 463 |
| p2-proc | 0.171 | 115033 | 6 | 0 / 252 / 446 |
| p3-net | 0.171 | 115426 | 6 | 0 / 252 / 446 |
| p4-cache | 0.162 | 115560 | 6 | 0 / 252 / 409 |
| p5-before | 0.162 | 115558 | 6 | 0 / 252 / 409 |
| p5-after-compact | 0.162 | 115557 | 6 | 0 / 252 / 409 |

| phase | pageblocks labelled Unmovable | Reclaimable | Movable | HighAtomic | CMA |
|---|---|---|---|---|---|
| p0-boot | 134 | 12 | 3935 | 0 | 16 |
| p0-after-probe | 134 | 12 | 3935 | 0 | 16 |
| p1-slab | 254 | 1804 | 2023 | 0 | 16 |
| p2-proc | 254 | 1804 | 2023 | 0 | 16 |
| p3-net | 254 | 1804 | 2023 | 0 | 16 |
| p4-cache | 254 | 486 | 3341 | 0 | 16 |
| p5-before | 254 | 490 | 3339 | 0 | 16 |
| p5-after-compact | 254 | 490 | 3340 | 0 | 16 |

| phase | label-tainted 1G regions (steer counters) / all | non-movable claims into tainted / fresh regions (cumulative) | steals into tainted / fresh / refused | non-movable blocks per region (first run) |
|---|---|---|---|---|
| p0-boot | 3 / 8 | 73 / 0 | 0 / 0 / 0 | 37 0 48 0 0 0 0 232 |
| p0-after-probe | 3 / 8 | 73 / 0 | 0 / 0 / 0 | 37 0 48 0 0 0 0 232 |
| p1-slab | 7 / 8 | 1029 / 4 | 0 / 0 / 0 | 37 0 48 134 492 492 504 512 |
| p2-proc | 7 / 8 | 1029 / 4 | 0 / 0 / 0 | 37 0 48 134 492 492 504 512 |
| p3-net | 7 / 8 | 1029 / 4 | 0 / 0 / 0 | 37 0 48 134 492 492 504 512 |
| p4-cache | 7 / 8 | 1029 / 4 | 0 / 0 / 0 | 37 0 48 30 337 121 61 276 |
| p5-before | 7 / 8 | 1029 / 4 | 0 / 0 / 0 | 37 0 48 30 337 122 61 276 |
| p5-after-compact | 7 / 8 | 1029 / 4 | 0 / 0 / 0 | 37 0 48 30 337 122 61 276 |

| probe | THP success (madvise probe) | fault p50 µs | fault p99 µs | thp_fault_alloc Δ | thp_fault_fallback Δ | hugetlb 2M got/asked | hugetlb 1G got/asked |
|---|---|---|---|---|---|---|---|
| p0-boot | 1.000 | 89.9 | 115.1 | 513 | 0 | 448/448 | 3/3 |
| p5-before | 1.000 | 52.5 | 78.0 | 513 | 0 | 448/448 | 1/3 |
| p5-after-compact | 1.000 | 50.3 | 78.3 | 513 | 0 | 448/448 | 1/3 |

| extfrag event (median count per run) | count |
|---|---|
| claim-wholeblock[2<-1] order0 | 728 |
| claim-wholeblock[1<-2] order0 | 708 |
| claim-wholeblock[1<-2] order9 | 261 |
| claim-wholeblock[2<-1] order3 | 133 |
| claim-wholeblock[0<-1] order0 | 52 |
| claim-wholeblock[2<-1] order2 | 31 |
| claim-wholeblock[0<-1] order3 | 6 |
| claim-wholeblock[0<-1] order1 | 3 |
| claim-wholeblock[0<-1] order2 | 3 |
| claim-wholeblock[2<-0] order3 | 2 |
| claim-wholeblock[2<-0] order0 | 1 |
| claim-wholeblock[1<-2] order8 | 1 |

| activity (boot → p5-after-compact unless noted; median per run) | value |
|---|---|
| Δ compact_stall | 0 |
| Δ compact_success | 0 |
| Δ compact_fail | 0 |
| Δ compact_daemon_wake | 0 |
| Δ pgmigrate_success | 53003 |
| Δ pgmigrate_fail | 455 |
| Δ allocstall_normal | 0 |
| Δ allocstall_movable | 0 |
| Δ pgsteal_kswapd | 0 |
| Δ pgsteal_direct | 41871 |
| Δ pgsteal_khugepaged | 0 |
| Δ thp_fault_alloc | 1539 |
| Δ thp_fault_fallback | 0 |
| Δ compact_success p5-before → p5-after-compact (explicit compact_memory) | 0 |
| Δ pgmigrate_success p5-before → p5-after-compact | 53003 |
| nr_slab_unreclaimable @ p1-slab (pages) | 14753 |
| nr_slab_reclaimable @ p1-slab (pages) | 115744 |
| nr_slab_unreclaimable @ p4-cache (pages) | 9947 |
| nr_slab_reclaimable @ p4-cache (pages) | 38300 |
| nr_slab_unreclaimable @ p5-before (pages) | 9949 |
| nr_slab_reclaimable @ p5-before (pages) | 38011 |
| PSI memory full total @ p5-before (µs) | 29528 |
| PSI memory full accrued during p4 (µs) | 25914 |
| fragcg memory.events max / oom_kill | 2847 / 16 |

| run | U_2M p0 | U_2M p1 | U_2M p4 | U_2M p5-before | U_2M p5-after | 1G UNM p5-before | THP success p5-before | 1G hugetlb p5-before | 1G hugetlb p5-after |
|---|---|---|---|---|---|---|---|---|---|
| run1 | 0.079 | 0.239 | 0.248 | 0.237 | 0.243 | 7 | 1.000 | 1 | 1 |
| run2 | 0.078 | 0.229 | 0.237 | 0.235 | 0.237 | 7 | 1.000 | 1 | 1 |
| run3 | 0.078 | 0.232 | 0.244 | 0.218 | 0.217 | 7 | 1.000 | 1 | 1 |

| page_owner @ end of run: page type in block type | pages (median) |
|---|---|
| Movable in Movable block | 112049 |
| Unmovable in Unmovable block | 76905 |
| Reclaimable in Reclaimable block | 38322 |
| Unmovable in CMA block | 512 |
| Unmovable in Movable block | 0 |

| top non-movable allocation sites (first run) | pages | allocs |
|---|---|---|
| `Unmovable | register_early_stack <- init_page_owner <- page_ext_init` | 36940 | 36940 |
| `Reclaimable | ext4_alloc_inode <- alloc_inode <- new_inode` | 19800 | 2475 |
| `Unmovable | filemap_alloc_folio_noprof.part.0 <- __filemap_get_folio_mpol <- __getblk_slow` | 19623 | 19623 |
| `Unmovable | __rb_allocate_pages <- ring_buffer_resize <- __tracing_resize_ring_buffer.part.0` | 4168 | 4168 |
| `Reclaimable | proc_alloc_inode <- alloc_inode <- new_inode` | 3884 | 971 |
| `Reclaimable | ext4_alloc_inode <- alloc_inode <- iget_locked` | 3840 | 480 |
| `Reclaimable | __d_alloc <- d_alloc_parallel <- __lookup_slow` | 1996 | 1996 |
| `Reclaimable | __d_alloc <- d_alloc_parallel <- lookup_open` | 1698 | 1698 |
| `Reclaimable | alloc_inode <- iget_locked <- kernfs_get_inode` | 1416 | 354 |
| `Reclaimable | alloc_buffer_head <- __getblk_slow <- bdev_getblk` | 1340 | 1340 |
| `Unmovable | mempool_alloc_pages <- mempool_init_node <- mempool_init_noprof` | 1024 | 2 |
| `Unmovable | alloc_slab_obj_exts <- __d_alloc <- d_alloc_parallel` | 959 | 959 |
| `Reclaimable | __d_alloc <- d_alloc_parallel <- proc_fill_cache` | 945 | 945 |
| `Reclaimable | xas_alloc <- xas_create <- xas_store` | 844 | 211 |
| `Unmovable | __kernfs_new_node <- kernfs_new_node <- __kernfs_create_file` | 707 | 707 |

| extfrag events per phase (median per run) | claim by movable | claim by non-movable |
|---|---|---|
| p1 | 0 | 960 |
| p4 | 708 | 0 |

workload sanity: compiles in phase 2 median 11041

### arm `steer-3g` — 3 run(s): run1, run2, run3

kernel: `arm=steer-3g mem=3G kernel=/raid/ziy/build/linux-steer/arch/arm64/boot/Image`

| phase | U_2M (unmovable-block frac) | A_2M now | A_2M after perfect compaction | unmovable pages | scatter | 1G regions UNM / MOV / FREE | free 2M blocks (pagetypeinfo) | nr_free_pages_blocks |
|---|---|---|---|---|---|---|---|---|
| p0-boot | 0.111 | 0.815 | 0.889 | 66992 | 1.3 | 2 / 0 / 1 | 1251 | 640512 |
| p0-after-probe | 0.118 | 0.811 | 0.881 | 66138 | 1.4 | 2 / 0 / 1 | 1246 | 637952 |
| p1-slab | 0.665 | 0.300 | 0.335 | 183232 | 2.9 | 3 / 0 / 0 | 461 | 235520 |
| p2-proc | 0.649 | 0.286 | 0.351 | 105662 | 4.8 | 3 / 0 / 0 | 440 | 225280 |
| p3-net | 0.650 | 0.286 | 0.350 | 106100 | 4.8 | 3 / 0 / 0 | 440 | 225280 |
| p4-cache | 0.633 | 0.262 | 0.367 | 106187 | 4.7 | 3 / 0 / 0 | 400 | 204800 |
| p5-before | 0.596 | 0.315 | 0.404 | 105495 | 4.5 | 3 / 0 / 0 | 484 | 247808 |
| p5-after-compact | 0.589 | 0.374 | 0.411 | 105457 | 4.4 | 3 / 0 / 0 | 573 | 293376 |

| phase | U_po (blocks with allocated non-movable pages / all) | allocated non-movable pages | 1G regions with allocated non-movable | of those blocks: labelled Movable / Unmovable / Reclaimable |
|---|---|---|---|---|
| p0-boot | 0.052 | 35436 | 1 | 0 / 66 / 12 |
| p0-after-probe | 0.052 | 34994 | 1 | 0 / 66 / 12 |
| p1-slab | 0.564 | 92534 | 3 | 0 / 162 / 700 |
| p2-proc | 0.555 | 92393 | 3 | 0 / 162 / 687 |
| p3-net | 0.555 | 92625 | 3 | 0 / 162 / 687 |
| p4-cache | 0.544 | 92098 | 3 | 547 / 161 / 108 |
| p5-before | 0.544 | 92111 | 3 | 547 / 161 / 108 |
| p5-after-compact | 0.544 | 92113 | 3 | 547 / 161 / 108 |

| phase | pageblocks labelled Unmovable | Reclaimable | Movable | HighAtomic | CMA |
|---|---|---|---|---|---|
| p0-boot | 70 | 14 | 1435 | 0 | 16 |
| p0-after-probe | 70 | 14 | 1435 | 0 | 16 |
| p1-slab | 167 | 1176 | 204 | 0 | 16 |
| p2-proc | 166 | 1146 | 245 | 0 | 16 |
| p3-net | 186 | 1130 | 245 | 0 | 16 |
| p4-cache | 284 | 214 | 1800 | 0 | 16 |
| p5-before | 246 | 150 | 1799 | 0 | 16 |
| p5-after-compact | 236 | 148 | 1799 | 0 | 16 |

| phase | label-tainted 1G regions (steer counters) / all | non-movable claims into tainted / fresh regions (cumulative) | steals into tainted / fresh / refused | non-movable blocks per region (first run) |
|---|---|---|---|---|
| p0-boot | 2 / 3 | 43 / 0 | 0 / 0 / 0 | 37 0 137 |
| p0-after-probe | 2 / 3 | 43 / 0 | 0 / 0 / 0 | 37 0 137 |
| p1-slab | 3 / 3 | 700 / 1 | 1341 / 0 / 0 | 419 478 511 |
| p2-proc | 3 / 3 | 700 / 1 | 1341 / 0 / 0 | 417 450 511 |
| p3-net | 3 / 3 | 709 / 1 | 1341 / 0 / 0 | 417 450 511 |
| p4-cache | 3 / 3 | 709 / 1 | 1341 / 0 / 0 | 87 29 258 |
| p5-before | 3 / 3 | 709 / 1 | 1341 / 0 / 0 | 87 29 258 |
| p5-after-compact | 3 / 3 | 709 / 1 | 1341 / 0 / 0 | 87 29 258 |

| probe | THP success (madvise probe) | fault p50 µs | fault p99 µs | thp_fault_alloc Δ | thp_fault_fallback Δ | hugetlb 2M got/asked | hugetlb 1G got/asked |
|---|---|---|---|---|---|---|---|
| p0-boot | 1.000 | 92.8 | 126.1 | 513 | 0 | 128/128 | 1/1 |
| p5-before | 0.944 | 50.2 | 1646.9 | 484 | 29 | 128/128 | 0/1 |
| p5-after-compact | 1.000 | 49.9 | 78.6 | 513 | 0 | 128/128 | 0/1 |

| extfrag event (median count per run) | count |
|---|---|
| steal-partial[1<-2] order0 | 149721 |
| steal-partial[1<-0] order0 | 109982 |
| steal-partial[2<-1] order0 | 803 |
| claim-partial[1<-2] order0 | 562 |
| steal-partial[2<-0] order0 | 519 |
| claim-wholeblock[2<-1] order0 | 395 |
| steal-partial[0<-1] order0 | 373 |
| claim-wholeblock[1<-2] order0 | 281 |
| steal-partial[2<-0] order2 | 180 |
| claim-wholeblock[2<-1] order3 | 135 |
| steal-partial[0<-1] order1 | 93 |
| steal-partial[2<-0] order3 | 59 |

| activity (boot → p5-after-compact unless noted; median per run) | value |
|---|---|
| Δ compact_stall | 92 |
| Δ compact_success | 90 |
| Δ compact_fail | 2 |
| Δ compact_daemon_wake | 443 |
| Δ pgmigrate_success | 119577 |
| Δ pgmigrate_fail | 5838 |
| Δ allocstall_normal | 62 |
| Δ allocstall_movable | 31 |
| Δ pgsteal_kswapd | 25062 |
| Δ pgsteal_direct | 38438 |
| Δ pgsteal_khugepaged | 0 |
| Δ thp_fault_alloc | 1510 |
| Δ thp_fault_fallback | 29 |
| Δ compact_success p5-before → p5-after-compact (explicit compact_memory) | 0 |
| Δ pgmigrate_success p5-before → p5-after-compact | 59816 |
| nr_slab_unreclaimable @ p1-slab (pages) | 16111 |
| nr_slab_reclaimable @ p1-slab (pages) | 115995 |
| nr_slab_unreclaimable @ p4-cache (pages) | 11357 |
| nr_slab_reclaimable @ p4-cache (pages) | 38708 |
| nr_slab_unreclaimable @ p5-before (pages) | 11344 |
| nr_slab_reclaimable @ p5-before (pages) | 38638 |
| PSI memory full total @ p5-before (µs) | 560999 |
| PSI memory full accrued during p4 (µs) | 27630 |
| fragcg memory.events max / oom_kill | 3029 / 21 |

| run | U_2M p0 | U_2M p1 | U_2M p4 | U_2M p5-before | U_2M p5-after | 1G UNM p5-before | THP success p5-before | 1G hugetlb p5-before | 1G hugetlb p5-after |
|---|---|---|---|---|---|---|---|---|---|
| run1 | 0.111 | 0.665 | 0.633 | 0.596 | 0.589 | 3 | 0.990 | 0 | 0 |
| run2 | 0.114 | 0.648 | 0.579 | 0.593 | 0.564 | 3 | 0.944 | 0 | 0 |
| run3 | 0.107 | 0.766 | 0.785 | 0.677 | 0.677 | 3 | 0.887 | 0 | 0 |

| page_owner @ end of run: page type in block type | pages (median) |
|---|---|
| Movable in Movable block | 86448 |
| Unmovable in Unmovable block | 53090 |
| Reclaimable in Reclaimable block | 21078 |
| Reclaimable in Movable block | 16415 |
| Movable in CMA block | 7780 |
| Movable in Unmovable block | 1509 |
| Movable in Reclaimable block | 1299 |
| Unmovable in Movable block | 553 |
| Unmovable in CMA block | 128 |
| Unmovable in Reclaimable block | 0 |

| top non-movable allocation sites (first run) | pages | allocs |
|---|---|---|
| `Unmovable | filemap_alloc_folio_noprof.part.0 <- __filemap_get_folio_mpol <- __getblk_slow` | 18701 | 18701 |
| `Reclaimable | ext4_alloc_inode <- alloc_inode <- new_inode` | 17128 | 2141 |
| `Unmovable | register_early_stack <- init_page_owner <- page_ext_init` | 13900 | 13900 |
| `Reclaimable | ext4_alloc_inode <- alloc_inode <- iget_locked` | 5648 | 706 |
| `Unmovable | __rb_allocate_pages <- ring_buffer_resize <- __tracing_resize_ring_buffer.part.0` | 4169 | 4169 |
| `Reclaimable | proc_alloc_inode <- alloc_inode <- new_inode` | 3748 | 937 |
| `Reclaimable | __d_alloc <- d_alloc_parallel <- __lookup_slow` | 3516 | 3516 |
| `Unmovable | alloc_slab_obj_exts <- __d_alloc <- d_alloc_parallel` | 2113 | 2113 |
| `Reclaimable | __d_alloc <- d_alloc_parallel <- lookup_open` | 2078 | 2078 |
| `Reclaimable | alloc_buffer_head <- __getblk_slow <- bdev_getblk` | 1377 | 1377 |
| `Reclaimable | alloc_inode <- iget_locked <- kernfs_get_inode` | 1084 | 271 |
| `Unmovable | mempool_alloc_pages <- mempool_init_node <- mempool_init_noprof` | 1024 | 2 |
| `Reclaimable | __d_alloc <- d_alloc_parallel <- proc_fill_cache` | 874 | 874 |
| `Reclaimable | xas_alloc <- xas_create <- xas_store` | 768 | 192 |
| `Unmovable | __kernfs_new_node <- kernfs_new_node <- __kernfs_create_file` | 716 | 716 |

| extfrag events per phase (median per run) | claim by movable | claim by non-movable | claim-partial by movable | claim-partial by non-movable | steal-partial by movable | steal-partial by non-movable |
|---|---|---|---|---|---|---|
| p1 | 0 | 623 | 0 | 36 | 0 | 1341 |
| p2 | 15 | 0 | 0 | 0 | 0 | 0 |
| p3 | 0 | 10 | 0 | 0 | 0 | 0 |
| p4 | 280 | 0 | 567 | 0 | 255447 | 0 |

workload sanity: compiles in phase 2 median 10958

### arm `tfc-3g` — 3 run(s): run1, run2, run3

kernel: `arm=tfc-3g mem=3G kernel=/raid/ziy/build/linux-tfc/arch/arm64/boot/Image`

| phase | U_2M (unmovable-block frac) | A_2M now | A_2M after perfect compaction | unmovable pages | scatter | 1G regions UNM / MOV / FREE | free 2M blocks (pagetypeinfo) | nr_free_pages_blocks |
|---|---|---|---|---|---|---|---|---|
| p0-boot | 0.111 | 0.815 | 0.889 | 69511 | 1.3 | 2 / 0 / 1 | 1254 | 642048 |
| p0-after-probe | 0.117 | 0.812 | 0.883 | 66011 | 1.4 | 2 / 0 / 1 | 1247 | 638464 |
| p1-slab | 0.682 | 0.257 | 0.318 | 188087 | 2.8 | 3 / 0 / 0 | 394 | 201728 |
| p2-proc | 0.661 | 0.253 | 0.339 | 105736 | 4.9 | 3 / 0 / 0 | 389 | 199168 |
| p3-net | 0.661 | 0.253 | 0.339 | 105991 | 4.9 | 3 / 0 / 0 | 389 | 199168 |
| p4-cache | 0.594 | 0.264 | 0.406 | 75180 | 6.2 | 3 / 0 / 0 | 406 | 207872 |
| p5-before | 0.591 | 0.322 | 0.409 | 75034 | 6.2 | 3 / 0 / 0 | 495 | 253440 |
| p5-after-compact | 0.549 | 0.347 | 0.451 | 75264 | 5.8 | 3 / 0 / 0 | 527 | 269824 |

| phase | U_po (blocks with allocated non-movable pages / all) | allocated non-movable pages | 1G regions with allocated non-movable | of those blocks: labelled Movable / Unmovable / Reclaimable |
|---|---|---|---|---|
| p0-boot | 0.052 | 35498 | 2 | 0 / 66 / 12 |
| p0-after-probe | 0.052 | 34964 | 2 | 0 / 66 / 12 |
| p1-slab | 0.590 | 93967 | 3 | 4 / 164 / 738 |
| p2-proc | 0.581 | 92598 | 3 | 4 / 164 / 725 |
| p3-net | 0.581 | 92843 | 3 | 4 / 164 / 725 |
| p4-cache | 0.487 | 61840 | 3 | 4 / 197 / 529 |
| p5-before | 0.497 | 61836 | 3 | 5 / 197 / 529 |
| p5-after-compact | 0.505 | 61840 | 3 | 35 / 197 / 529 |

| phase | pageblocks labelled Unmovable | Reclaimable | Movable | HighAtomic | CMA |
|---|---|---|---|---|---|
| p0-boot | 70 | 14 | 1437 | 0 | 16 |
| p0-after-probe | 70 | 14 | 1437 | 0 | 16 |
| p1-slab | 168 | 1171 | 222 | 0 | 16 |
| p2-proc | 168 | 1135 | 265 | 0 | 16 |
| p3-net | 190 | 1113 | 265 | 0 | 16 |
| p4-cache | 361 | 1095 | 811 | 0 | 16 |
| p5-before | 361 | 1095 | 827 | 0 | 16 |
| p5-after-compact | 328 | 1046 | 838 | 0 | 16 |

| probe | THP success (madvise probe) | fault p50 µs | fault p99 µs | thp_fault_alloc Δ | thp_fault_fallback Δ | hugetlb 2M got/asked | hugetlb 1G got/asked |
|---|---|---|---|---|---|---|---|
| p0-boot | 1.000 | 88.4 | 114.8 | 513 | 0 | 128/128 | 1/1 |
| p5-before | 0.965 | 51.3 | 1089.2 | 495 | 18 | 128/128 | 0/1 |
| p5-after-compact | 0.988 | 51.4 | 226.3 | 507 | 6 | 128/128 | 0/1 |

| extfrag event (median count per run) | count |
|---|---|
| steal-partial[1<-2] order0 | 5695944 |
| steal-partial[1<-0] order0 | 1018778 |
| steal-partial[2<-0] order0 | 659 |
| claim-wholeblock[2<-1] order0 | 388 |
| claim-wholeblock[1<-2] order0 | 267 |
| claim-wholeblock[1<-2] order9 | 237 |
| steal-partial[2<-0] order3 | 134 |
| claim-wholeblock[2<-1] order3 | 113 |
| steal-partial[1<-2] order4 | 100 |
| steal-partial[1<-2] order2 | 65 |
| claim-partial[1<-2] order0 | 62 |
| claim-wholeblock[0<-1] order0 | 46 |

| activity (boot → p5-after-compact unless noted; median per run) | value |
|---|---|
| Δ compact_stall | 82 |
| Δ compact_success | 62 |
| Δ compact_fail | 20 |
| Δ compact_daemon_wake | 53661 |
| Δ pgmigrate_success | 50926 |
| Δ pgmigrate_fail | 2336 |
| Δ allocstall_normal | 44 |
| Δ allocstall_movable | 1280 |
| Δ pgsteal_kswapd | 261798 |
| Δ pgsteal_direct | 103378 |
| Δ pgsteal_khugepaged | 0 |
| Δ thp_fault_alloc | 1515 |
| Δ thp_fault_fallback | 48 |
| Δ compact_success p5-before → p5-after-compact (explicit compact_memory) | 1 |
| Δ pgmigrate_success p5-before → p5-after-compact | 25871 |
| nr_slab_unreclaimable @ p1-slab (pages) | 16307 |
| nr_slab_reclaimable @ p1-slab (pages) | 119685 |
| nr_slab_unreclaimable @ p4-cache (pages) | 9811 |
| nr_slab_reclaimable @ p4-cache (pages) | 10704 |
| nr_slab_unreclaimable @ p5-before (pages) | 9746 |
| nr_slab_reclaimable @ p5-before (pages) | 9623 |
| PSI memory full total @ p5-before (µs) | 776622 |
| PSI memory full accrued during p4 (µs) | 304780 |
| fragcg memory.events max / oom_kill | 2920 / 23 |

| run | U_2M p0 | U_2M p1 | U_2M p4 | U_2M p5-before | U_2M p5-after | 1G UNM p5-before | THP success p5-before | 1G hugetlb p5-before | 1G hugetlb p5-after |
|---|---|---|---|---|---|---|---|---|---|
| run1 | 0.109 | 0.622 | 0.505 | 0.493 | 0.503 | 3 | 1.000 | 0 | 0 |
| run2 | 0.111 | 0.703 | 0.594 | 0.591 | 0.549 | 3 | 0.965 | 0 | 0 |
| run3 | 0.112 | 0.682 | 0.603 | 0.607 | 0.583 | 3 | 0.947 | 0 | 0 |

| page_owner @ end of run: page type in block type | pages (median) |
|---|---|
| Movable in Movable block | 93337 |
| Movable in Reclaimable block | 58472 |
| Unmovable in Unmovable block | 48311 |
| Movable in Unmovable block | 14762 |
| Reclaimable in Reclaimable block | 9824 |
| Movable in CMA block | 6516 |
| Unmovable in Movable block | 3685 |
| Reclaimable in Unmovable block | 133 |
| Unmovable in CMA block | 128 |
| Unmovable in Reclaimable block | 59 |

| top non-movable allocation sites (first run) | pages | allocs |
|---|---|---|
| `Unmovable | filemap_alloc_folio_noprof.part.0 <- __filemap_get_folio_mpol <- __getblk_slow` | 19251 | 19251 |
| `Unmovable | register_early_stack <- init_page_owner <- page_ext_init` | 13900 | 13900 |
| `Unmovable | __rb_allocate_pages <- ring_buffer_resize <- __tracing_resize_ring_buffer.part.0` | 4167 | 4167 |
| `Reclaimable | alloc_buffer_head <- create_empty_buffers <- ext4_block_write_begin` | 1788 | 1788 |
| `Reclaimable | ext4_alloc_inode <- alloc_inode <- new_inode` | 1720 | 215 |
| `Reclaimable | alloc_buffer_head <- __getblk_slow <- bdev_getblk` | 1424 | 1424 |
| `Unmovable | mempool_alloc_pages <- mempool_init_node <- mempool_init_noprof` | 1024 | 2 |
| `Reclaimable | alloc_inode <- iget_locked <- kernfs_get_inode` | 828 | 207 |
| `Unmovable | __kernfs_new_node <- kernfs_new_node <- __kernfs_create_file` | 743 | 743 |
| `Reclaimable | proc_alloc_inode <- alloc_inode <- new_inode` | 684 | 171 |
| `Reclaimable | alloc_buffer_head <- jbd2_journal_write_metadata_buffer <- jbd2_journal_commit_transaction` | 684 | 684 |
| `Unmovable | alloc_slab_obj_exts <- __d_alloc <- d_alloc_parallel` | 679 | 679 |
| `Reclaimable | xas_alloc <- xas_create <- xas_store` | 620 | 155 |
| `Unmovable | copy_process <- kernel_clone <- kernel_thread` | 590 | 415 |
| `Unmovable | btf_check_all_metas <- btf_parse_base <- btf_parse_vmlinux` | 520 | 2 |

| extfrag events per phase (median per run) | claim by movable | claim by non-movable | claim-partial by movable | claim-partial by non-movable | steal by movable | steal-partial by movable | steal-partial by non-movable |
|---|---|---|---|---|---|---|---|
| p1 | 0 | 606 | 0 | 51 | 0 | 0 | 668 |
| p2 | 18 | 0 | 0 | 0 | 0 | 0 | 0 |
| p3 | 0 | 11 | 0 | 0 | 0 | 0 | 0 |
| p4 | 289 | 0 | 64 | 44 | 0 | 6748177 | 0 |
| p5 | 0 | 0 | 0 | 0 | 1 | 0 | 0 |

workload sanity: compiles in phase 2 median 11022

### arm `tfcdefrag-3g` — 3 run(s): run1, run2, run3

kernel: `arm=tfcdefrag-3g mem=3G kernel=/raid/ziy/build/linux-tfc/arch/arm64/boot/Image`

| phase | U_2M (unmovable-block frac) | A_2M now | A_2M after perfect compaction | unmovable pages | scatter | 1G regions UNM / MOV / FREE | free 2M blocks (pagetypeinfo) | nr_free_pages_blocks |
|---|---|---|---|---|---|---|---|---|
| p0-boot | 0.113 | 0.816 | 0.887 | 67292 | 1.3 | 2 / 0 / 1 | 1253 | 641536 |
| p0-after-probe | 0.119 | 0.812 | 0.881 | 66180 | 1.4 | 2 / 0 / 1 | 1246 | 637952 |
| p1-slab | 0.554 | 0.416 | 0.446 | 184045 | 2.4 | 3 / 0 / 0 | 637 | 326144 |
| p2-proc | 0.526 | 0.414 | 0.474 | 104751 | 3.9 | 3 / 0 / 0 | 636 | 325632 |
| p3-net | 0.523 | 0.415 | 0.477 | 104984 | 3.9 | 3 / 0 / 0 | 637 | 326144 |
| p4-cache | 0.440 | 0.419 | 0.560 | 69841 | 5.0 | 3 / 0 / 0 | 637 | 326144 |
| p5-before | 0.384 | 0.427 | 0.616 | 68901 | 4.4 | 3 / 0 / 0 | 655 | 335360 |
| p5-after-compact | 0.363 | 0.584 | 0.637 | 68707 | 4.1 | 3 / 0 / 0 | 891 | 456192 |

| phase | U_po (blocks with allocated non-movable pages / all) | allocated non-movable pages | 1G regions with allocated non-movable | of those blocks: labelled Movable / Unmovable / Reclaimable |
|---|---|---|---|---|
| p0-boot | 0.053 | 35559 | 2 | 0 / 67 / 12 |
| p0-after-probe | 0.052 | 34976 | 2 | 0 / 66 / 12 |
| p1-slab | 0.476 | 92933 | 3 | 21 / 169 / 500 |
| p2-proc | 0.467 | 91755 | 3 | 21 / 169 / 487 |
| p3-net | 0.467 | 92016 | 3 | 21 / 169 / 487 |
| p4-cache | 0.281 | 37815 | 3 | 1 / 169 / 253 |
| p5-before | 0.281 | 37816 | 3 | 1 / 169 / 253 |
| p5-after-compact | 0.294 | 37818 | 3 | 18 / 169 / 253 |

| phase | pageblocks labelled Unmovable | Reclaimable | Movable | HighAtomic | CMA |
|---|---|---|---|---|---|
| p0-boot | 72 | 14 | 1435 | 0 | 16 |
| p0-after-probe | 72 | 14 | 1435 | 0 | 16 |
| p1-slab | 170 | 1145 | 235 | 0 | 16 |
| p2-proc | 170 | 1122 | 266 | 0 | 16 |
| p3-net | 170 | 1121 | 266 | 0 | 16 |
| p4-cache | 169 | 256 | 1107 | 0 | 16 |
| p5-before | 169 | 257 | 1107 | 0 | 16 |
| p5-after-compact | 169 | 257 | 1123 | 0 | 16 |

| probe | THP success (madvise probe) | fault p50 µs | fault p99 µs | thp_fault_alloc Δ | thp_fault_fallback Δ | hugetlb 2M got/asked | hugetlb 1G got/asked |
|---|---|---|---|---|---|---|---|
| p0-boot | 1.000 | 92.4 | 112.2 | 513 | 0 | 128/128 | 1/1 |
| p5-before | 1.000 | 49.3 | 70.8 | 513 | 0 | 128/128 | 0/1 |
| p5-after-compact | 1.000 | 49.5 | 78.9 | 513 | 0 | 128/128 | 0/1 |

| extfrag event (median count per run) | count |
|---|---|
| steal-partial[1<-0] order0 | 175001 |
| steal-partial[1<-2] order0 | 71223 |
| claim-wholeblock[1<-2] order0 | 595 |
| claim-wholeblock[2<-1] order0 | 413 |
| claim-wholeblock[2<-1] order3 | 132 |
| claim-wholeblock[0<-1] order0 | 46 |
| claim-wholeblock[2<-1] order2 | 29 |
| claim-wholeblock[1<-2] order4 | 12 |
| steal-partial[2<-0] order0 | 6 |
| claim-wholeblock[0<-1] order3 | 4 |
| claim-wholeblock[1<-0] order0 | 4 |
| claim-wholeblock[0<-2] order3 | 4 |

| activity (boot → p5-after-compact unless noted; median per run) | value |
|---|---|
| Δ compact_stall | 296 |
| Δ compact_success | 11 |
| Δ compact_fail | 286 |
| Δ compact_daemon_wake | 493 |
| Δ pgmigrate_success | 83643 |
| Δ pgmigrate_fail | 7313 |
| Δ allocstall_normal | 295 |
| Δ allocstall_movable | 1929 |
| Δ pgsteal_kswapd | 99152 |
| Δ pgsteal_direct | 2650719 |
| Δ pgsteal_khugepaged | 0 |
| Δ thp_fault_alloc | 1539 |
| Δ thp_fault_fallback | 0 |
| Δ compact_success p5-before → p5-after-compact (explicit compact_memory) | 0 |
| Δ pgmigrate_success p5-before → p5-after-compact | 23821 |
| nr_slab_unreclaimable @ p1-slab (pages) | 15121 |
| nr_slab_reclaimable @ p1-slab (pages) | 117044 |
| nr_slab_unreclaimable @ p4-cache (pages) | 9222 |
| nr_slab_reclaimable @ p4-cache (pages) | 5513 |
| nr_slab_unreclaimable @ p5-before (pages) | 9215 |
| nr_slab_reclaimable @ p5-before (pages) | 4364 |
| PSI memory full total @ p5-before (µs) | 11348869 |
| PSI memory full accrued during p4 (µs) | 10982670 |
| fragcg memory.events max / oom_kill | 1007 / 3 |

| run | U_2M p0 | U_2M p1 | U_2M p4 | U_2M p5-before | U_2M p5-after | 1G UNM p5-before | THP success p5-before | 1G hugetlb p5-before | 1G hugetlb p5-after |
|---|---|---|---|---|---|---|---|---|---|
| run1 | 0.111 | 0.538 | 0.440 | 0.384 | 0.357 | 3 | 1.000 | 0 | 0 |
| run2 | 0.114 | 0.592 | 0.479 | 0.413 | 0.366 | 3 | 1.000 | 0 | 0 |
| run3 | 0.113 | 0.554 | 0.391 | 0.372 | 0.363 | 3 | 1.000 | 0 | 0 |

| page_owner @ end of run: page type in block type | pages (median) |
|---|---|
| Unmovable in Unmovable block | 32717 |
| Movable in Movable block | 28017 |
| Reclaimable in Reclaimable block | 4373 |
| Movable in CMA block | 1867 |
| Unmovable in Movable block | 625 |
| Unmovable in CMA block | 266 |

| top non-movable allocation sites (first run) | pages | allocs |
|---|---|---|
| `Unmovable | register_early_stack <- init_page_owner <- page_ext_init` | 13900 | 13900 |
| `Unmovable | __rb_allocate_pages <- ring_buffer_resize <- __tracing_resize_ring_buffer.part.0` | 4168 | 4168 |
| `Unmovable | filemap_alloc_folio_noprof.part.0 <- __filemap_get_folio_mpol <- __getblk_slow` | 1201 | 1201 |
| `Unmovable | mempool_alloc_pages <- mempool_init_node <- mempool_init_noprof` | 1024 | 2 |
| `Unmovable | __kernfs_new_node <- kernfs_new_node <- __kernfs_create_file` | 682 | 682 |
| `Reclaimable | ext4_alloc_inode <- alloc_inode <- new_inode` | 592 | 74 |
| `Reclaimable | proc_alloc_inode <- alloc_inode <- new_inode` | 575 | 158 |
| `Unmovable | copy_process <- kernel_clone <- kernel_thread` | 561 | 393 |
| `Reclaimable | ext4_alloc_inode <- alloc_inode <- iget_locked` | 560 | 70 |
| `Unmovable | btf_check_all_metas <- btf_parse_base <- btf_parse_vmlinux` | 520 | 2 |
| `Unmovable | execmem_alloc <- bpf_prog_pack_alloc <- bpf_jit_binary_pack_alloc` | 512 | 512 |
| `Unmovable | alloc_slab_obj_exts <- __d_alloc <- d_alloc_parallel` | 391 | 391 |
| `Reclaimable | xas_alloc <- xas_create <- xas_store` | 384 | 96 |
| `Unmovable | virtqueue_add_split <- virtqueue_add_sgs <- virtblk_add_req` | 363 | 84 |
| `Unmovable | alloc_vmap_area <- __get_vm_area_node <- copy_process` | 359 | 359 |

| extfrag events per phase (median per run) | claim by movable | claim by non-movable | steal-partial by movable | steal-partial by non-movable |
|---|---|---|---|---|
| p1 | 0 | 638 | 0 | 4 |
| p2 | 10 | 0 | 0 | 0 |
| p4 | 596 | 0 | 0 | 0 |

workload sanity: compiles in phase 2 median 10984
