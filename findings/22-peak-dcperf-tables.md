# 22 — tables: `peak` under datacenter-like workloads

Generated 2026-11-06 by `python3 -I host/peak_table.py results basepeakweb basepeakkv basepeakbuild basepeakmix basepeakbuild-32g
steer10peakwebrsv32wmstrict steer10peakbuildrsv32wmstrict --all` (§1–§6) and `python3 -I host/peak_extrap.py results basepeakweb
basepeakkv basepeakbuild basepeakmix basepeakbuild-32g` (§7) from `experiments/quick-suite/results/`. Reading: `22-peak-dcperf.md`.
Pages are 4 KiB; "excl." = without the page_owner observer (the instrument's own stack depot and page_ext, ≈ 37 k pages on an
8 GiB guest, 148 k on 32 GiB). Sections: §1 per-run summary, §2 composition by class and top sites at the peak, §3 the bound at the
peak, §4 census vs kernel accounting, §5 census series, §6 regions and steer counters per census, §7 the bound per machine size.

### §1 Live non-movable pages per run (page_owner census; pages of 4 KiB; "excl." = without the page_owner stack depot)

| run | RAM pages | boot nm | boot excl. | steady excl. (all) | peak excl. (all) | peak census | peak / RAM | peak MB | recl. slab / + bdev cache share of peak | end (idle) excl. | after drop_caches excl. | kernel sum at peak | regions at peak | blocks at peak |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| `basepeakweb`/run1 | 2,024,352 | 54,897 | 17,885 | 88,767 (125,800) | 92,873 (129,906) | load n=23 up=3889 | 4.59 % | 363 MB | 58 % / 58 % | 31,996 | 24,729 | 85,493 | 8 | 376 |
| `basepeakkv`/run1 | 2,024,352 | 54,990 | 17,976 | 25,507 (62,529) | 25,705 (62,727) | load n=17 up=2754 | 1.27 % | 100 MB | 17 % / 23 % | 21,127 | 18,016 | 19,703 | 2 | 192 |
| `basepeakbuild`/run1 | 2,024,352 | 54,869 | 17,851 | 164,211 (201,445) | 183,845 (221,024) | load n=12 up=1796 | 9.08 % | 718 MB | 69 % / 87 % | 84,810 | 22,114 | 146,136 | 8 | 630 |
| `basepeakmix`/run1 | 2,024,352 | 54,999 | 17,979 | 29,969 (67,342) | 31,593 (68,926) | load n=22 up=2858 | 1.56 % | 123 MB | 20 % / 25 % | 21,282 | 18,711 | 21,911 | 6 | 209 |
| `basepeakbuild-32g`/run1 | 8,193,922 | 167,735 | 20,126 | 235,728 (383,538) | 259,996 (407,806) | load n=13 up=4210 | 3.17 % | 1016 MB | 55 % / 89 % | 158,160 | 24,055 | 165,389 | 11 | 1,532 |
| `steer10peakwebrsv32wmstrict`/run1 | 2,024,348 | 54,834 | 17,822 | 85,128 (122,161) | 94,048 (131,077) | load n=11 up=1848 | 4.65 % | 367 MB | 56 % / 57 % | 35,534 | 24,684 | 84,389 | 2 | 310 |
| `steer10peakbuildrsv32wmstrict`/run1 | 2,024,348 | 55,066 | 18,053 | 211,802 (249,028) | 221,290 (258,524) | load n=27 up=4111 | 10.93 % | 864 MB | 58 % / 89 % | 136,848 | 22,698 | 147,082 | 6 | 755 |

### §2 Composition by class at the peak census and at the steady level (pages; % of the non-movable total excl. observer)

**`basepeakweb`/run1** (peak census load n=23, up 3889 s; total excl. observer 92,873, by type {'Unmovable': 76377, 'Reclaimable': 53529})

| class | boot | steady (median) | peak | % of peak | peak MB |
|---|---|---|---|---|---|
| slab-reclaimable | 2,983 | 50,685 | 53,465 | 57.6 % | 208.8 |
| page_owner-observer | 37,012 | 37,033 | 37,033 | 28.5 % | 144.7 |
| slab-unreclaimable | 4,911 | 23,351 | 23,405 | 25.2 % | 91.4 |
| boot-static | 6,171 | 6,171 | 6,171 | 6.6 % | 24.1 |
| net-pagefrag | 145 | 2,993 | 3,937 | 4.2 % | 15.4 |
| pagetable | 700 | 2,796 | 2,823 | 3.0 % | 11.0 |
| kernel-stack | 748 | 2,076 | 2,156 | 2.3 % | 8.4 |
| other | 382 | 413 | 415 | 0.4 % | 1.6 |
| percpu | 272 | 272 | 272 | 0.3 % | 1.1 |
| vmalloc | 107 | 112 | 112 | 0.1 % | 0.4 |
| pagetable-kernel | 8 | 111 | 111 | 0.1 % | 0.4 |
| bdev-cache | 1,209 | 4 | 4 | 0.0 % | 0.0 |
| pipe | 3 | 4 | 2 | 0.0 % | 0.0 |
| filemap-unmovable | 246 | 0 | 0 | 0.0 % | 0.0 |

Top sites at the peak:

| site | pages | records |
|---|---|---|
| page_owner-observer \| register_early_stack <- init_page_owner <- page_ext_init | 36,940 | 36,940 |
| slab-reclaimable \| alloc_buffer_head <- create_empty_buffers <- ext4_block_write_begin | 24,843 | 24,843 |
| slab-reclaimable \| ext4_alloc_inode <- alloc_inode <- new_inode | 12,928 | 1,616 |
| slab-reclaimable \| xas_alloc <- xas_create <- xas_store | 8,108 | 2,027 |
| slab-unreclaimable \| alloc_empty_file <- path_openat <- do_file_open | 6,670 | 6,670 |
| net-pagefrag \| skb_page_frag_refill <- sk_page_frag_refill <- tcp_sendmsg_locked | 3,808 | 476 |
| pagetable \| __handle_mm_fault <- handle_mm_fault <- do_page_fault | 2,444 | 2,444 |
| slab-reclaimable \| __d_alloc <- d_alloc_parallel <- lookup_open | 2,434 | 2,434 |
| slab-unreclaimable \| sk_prot_alloc.isra.0 <- sk_clone <- inet_csk_clone_lock | 1,656 | 207 |
| slab-unreclaimable \| alloc_slab_obj_exts <- __memcg_slab_post_alloc_hook <- alloc_buffer_head | 1,616 | 404 |
| slab-unreclaimable \| inet_twsk_alloc <- tcp_time_wait <- __tcp_close | 1,570 | 785 |
| kernel-stack \| copy_process <- kernel_clone <- __do_sys_clone3 | 1,516 | 1,516 |
| slab-reclaimable \| sock_alloc_inode <- alloc_inode <- sock_alloc | 1,208 | 151 |
| slab-unreclaimable \| alloc_empty_file <- alloc_file_pseudo <- sock_alloc_file | 1,153 | 1,153 |
| boot-static \| mempool_alloc_pages <- mempool_init_node <- mempool_init_noprof | 1,024 | 2 |

**`basepeakkv`/run1** (peak census load n=17, up 2754 s; total excl. observer 25,705, by type {'Unmovable': 58202, 'Reclaimable': 4525})

| class | boot | steady (median) | peak | % of peak | peak MB |
|---|---|---|---|---|---|
| page_owner-observer | 37,014 | 37,022 | 37,022 | 59.0 % | 144.6 |
| slab-unreclaimable | 4,975 | 7,934 | 7,934 | 30.9 % | 31.0 |
| boot-static | 6,165 | 6,165 | 6,165 | 24.0 % | 24.1 |
| slab-reclaimable | 2,993 | 4,491 | 4,469 | 17.4 % | 17.5 |
| pagetable | 727 | 3,163 | 3,162 | 12.3 % | 12.4 |
| bdev-cache | 1,209 | 1,431 | 1,431 | 5.6 % | 5.6 |
| net-pagefrag | 146 | 722 | 898 | 3.5 % | 3.5 |
| kernel-stack | 752 | 728 | 732 | 2.8 % | 2.9 |
| other | 381 | 273 | 273 | 1.1 % | 1.1 |
| percpu | 264 | 264 | 264 | 1.0 % | 1.0 |
| filemap-unmovable | 246 | 246 | 246 | 1.0 % | 1.0 |
| vmalloc | 107 | 112 | 112 | 0.4 % | 0.4 |
| pagetable-kernel | 8 | 12 | 12 | 0.0 % | 0.0 |
| pipe | 3 | 5 | 7 | 0.0 % | 0.0 |

Top sites at the peak:

| site | pages | records |
|---|---|---|
| page_owner-observer \| register_early_stack <- init_page_owner <- page_ext_init | 36,940 | 36,940 |
| pagetable \| __handle_mm_fault <- handle_mm_fault <- do_page_fault | 2,982 | 2,982 |
| bdev-cache \| filemap_alloc_folio_noprof.part.0 <- __filemap_get_folio_mpol <- __getblk_slow | 1,271 | 1,271 |
| slab-unreclaimable \| sk_prot_alloc.isra.0 <- sk_alloc <- inet_create | 1,104 | 138 |
| slab-reclaimable \| alloc_inode <- iget_locked <- kernfs_get_inode | 1,060 | 265 |
| boot-static \| mempool_alloc_pages <- mempool_init_node <- mempool_init_noprof | 1,024 | 2 |
| net-pagefrag \| skb_page_frag_refill <- sk_page_frag_refill <- tcp_sendmsg_locked | 768 | 96 |
| slab-unreclaimable \| sk_prot_alloc.isra.0 <- sk_clone <- inet_csk_clone_lock | 712 | 89 |
| slab-unreclaimable \| __kernfs_new_node <- kernfs_new_node <- __kernfs_create_file | 653 | 653 |
| slab-reclaimable \| alloc_buffer_head <- create_empty_buffers <- ext4_block_write_begin | 652 | 652 |
| boot-static \| alloc_large_system_hash <- tcp_init <- inet_init | 640 | 640 |
| slab-reclaimable \| sock_alloc_inode <- alloc_inode <- sock_alloc | 632 | 79 |
| boot-static \| btf_check_all_metas <- btf_parse_base <- btf_parse_vmlinux | 520 | 2 |
| boot-static \| alloc_contig_frozen_range_noprof <- __cma_alloc_frozen <- cma_alloc | 512 | 512 |
| boot-static \| execmem_alloc <- bpf_prog_pack_alloc <- bpf_jit_binary_pack_alloc | 512 | 512 |

**`basepeakbuild`/run1** (peak census load n=12, up 1796 s; total excl. observer 183,845, by type {'Reclaimable': 126942, 'Unmovable': 94082})

| class | boot | steady (median) | peak | % of peak | peak MB |
|---|---|---|---|---|---|
| slab-reclaimable | 2,981 | 118,101 | 126,882 | 69.0 % | 495.6 |
| page_owner-observer | 37,018 | 37,228 | 37,179 | 16.8 % | 145.2 |
| bdev-cache | 1,209 | 20,341 | 32,539 | 17.7 % | 127.1 |
| slab-unreclaimable | 4,927 | 15,041 | 15,160 | 8.2 % | 59.2 |
| boot-static | 6,142 | 6,142 | 6,142 | 3.3 % | 24.0 |
| pagetable | 692 | 1,009 | 999 | 0.5 % | 3.9 |
| kernel-stack | 748 | 824 | 816 | 0.4 % | 3.2 |
| other | 378 | 658 | 651 | 0.4 % | 2.5 |
| percpu | 264 | 264 | 264 | 0.1 % | 1.0 |
| net-pagefrag | 146 | 146 | 146 | 0.1 % | 0.6 |
| pagetable-kernel | 8 | 130 | 124 | 0.1 % | 0.5 |
| vmalloc | 107 | 112 | 112 | 0.1 % | 0.4 |
| pipe | 3 | 12 | 10 | 0.0 % | 0.0 |
| filemap-unmovable | 246 | 0 | 0 | 0.0 % | 0.0 |

Top sites at the peak:

| site | pages | records |
|---|---|---|
| slab-reclaimable \| ext4_alloc_inode <- alloc_inode <- new_inode | 60,064 | 7,508 |
| page_owner-observer \| register_early_stack <- init_page_owner <- page_ext_init | 36,940 | 36,940 |
| bdev-cache \| filemap_alloc_folio_noprof.part.0 <- __filemap_get_folio_mpol <- __getblk_slow | 32,539 | 32,539 |
| slab-reclaimable \| alloc_buffer_head <- create_empty_buffers <- ext4_block_write_begin | 29,097 | 29,097 |
| slab-reclaimable \| xas_alloc <- xas_create <- xas_store | 16,228 | 4,057 |
| slab-reclaimable \| __d_alloc <- d_alloc_parallel <- lookup_open | 8,486 | 8,486 |
| slab-unreclaimable \| ext4_inode_attach_jinode <- ext4_file_open <- do_dentry_open | 3,453 | 3,453 |
| slab-unreclaimable \| alloc_slab_obj_exts <- __memcg_slab_post_alloc_hook <- alloc_buffer_head | 2,796 | 699 |
| slab-reclaimable \| alloc_buffer_head <- jbd2_journal_write_metadata_buffer <- jbd2_journal_commit_transaction | 2,221 | 2,221 |
| slab-reclaimable \| __es_insert_extent <- ext4_es_insert_delayed_extent <- ext4_da_get_block_prep | 2,162 | 2,162 |
| slab-reclaimable \| __es_insert_extent <- ext4_es_cache_extent <- ext4_ext_map_blocks | 1,910 | 1,910 |
| slab-reclaimable \| __d_alloc <- d_alloc_parallel <- __lookup_slow | 1,767 | 1,767 |
| slab-reclaimable \| alloc_buffer_head <- __getblk_slow <- bdev_getblk | 1,132 | 1,132 |
| boot-static \| mempool_alloc_pages <- mempool_init_node <- mempool_init_noprof | 1,024 | 2 |
| slab-reclaimable \| __d_alloc <- d_alloc <- lookup_one_qstr_excl | 668 | 668 |

**`basepeakmix`/run1** (peak census load n=22, up 2858 s; total excl. observer 31,593, by type {'Unmovable': 62437, 'Reclaimable': 6489})

| class | boot | steady (median) | peak | % of peak | peak MB |
|---|---|---|---|---|---|
| page_owner-observer | 37,020 | 37,341 | 37,333 | 54.2 % | 145.8 |
| slab-unreclaimable | 5,021 | 8,773 | 8,705 | 27.6 % | 34.0 |
| slab-reclaimable | 2,969 | 4,275 | 6,441 | 20.4 % | 25.2 |
| boot-static | 6,106 | 6,106 | 6,106 | 19.3 % | 23.9 |
| pagetable | 695 | 3,792 | 4,051 | 12.8 % | 15.8 |
| kernel-stack | 740 | 3,240 | 3,200 | 10.1 % | 12.5 |
| bdev-cache | 1,209 | 1,531 | 1,548 | 4.9 % | 6.0 |
| other | 463 | 744 | 770 | 2.4 % | 3.0 |
| percpu | 264 | 264 | 264 | 0.8 % | 1.0 |
| pagetable-kernel | 8 | 231 | 231 | 0.7 % | 0.9 |
| net-pagefrag | 146 | 146 | 146 | 0.5 % | 0.6 |
| vmalloc | 109 | 112 | 112 | 0.4 % | 0.4 |
| pipe | 3 | 11 | 11 | 0.0 % | 0.0 |
| filemap-unmovable | 246 | 7 | 8 | 0.0 % | 0.0 |

Top sites at the peak:

| site | pages | records |
|---|---|---|
| page_owner-observer \| register_early_stack <- init_page_owner <- page_ext_init | 36,940 | 36,940 |
| slab-reclaimable \| ext4_alloc_inode <- alloc_inode <- new_inode | 2,768 | 346 |
| kernel-stack \| copy_process <- kernel_clone <- __do_sys_clone3 | 2,608 | 2,608 |
| pagetable \| do_huge_pmd_anonymous_page <- __handle_mm_fault <- handle_mm_fault | 1,720 | 1,720 |
| bdev-cache \| filemap_alloc_folio_noprof.part.0 <- __filemap_get_folio_mpol <- __getblk_slow | 1,548 | 1,548 |
| slab-unreclaimable \| copy_process <- kernel_clone <- __do_sys_clone3 | 1,439 | 193 |
| pagetable \| __handle_mm_fault <- handle_mm_fault <- do_page_fault | 1,305 | 1,305 |
| boot-static \| mempool_alloc_pages <- mempool_init_node <- mempool_init_noprof | 1,024 | 2 |
| slab-reclaimable \| ext4_alloc_inode <- alloc_inode <- iget_locked | 888 | 111 |
| pagetable \| copy_page_range <- dup_mmap <- copy_process | 777 | 777 |
| slab-unreclaimable \| __kernfs_new_node <- kernfs_new_node <- __kernfs_create_file | 656 | 656 |
| boot-static \| alloc_large_system_hash <- tcp_init <- inet_init | 640 | 640 |
| boot-static \| btf_check_all_metas <- btf_parse_base <- btf_parse_vmlinux | 520 | 2 |
| boot-static \| alloc_contig_frozen_range_noprof <- __cma_alloc_frozen <- cma_alloc | 512 | 512 |
| boot-static \| execmem_alloc <- bpf_prog_pack_alloc <- bpf_jit_binary_pack_alloc | 512 | 512 |

**`basepeakbuild-32g`/run1** (peak census load n=13, up 4210 s; total excl. observer 259,996, by type {'Unmovable': 263511, 'Reclaimable': 144295})

| class | boot | steady (median) | peak | % of peak | peak MB |
|---|---|---|---|---|---|
| page_owner-observer | 147,609 | 147,789 | 147,810 | 36.2 % | 577.4 |
| slab-reclaimable | 3,156 | 126,614 | 144,247 | 55.5 % | 563.5 |
| bdev-cache | 1,212 | 87,582 | 87,836 | 33.8 % | 343.1 |
| slab-unreclaimable | 5,013 | 16,447 | 16,762 | 6.4 % | 65.5 |
| boot-static | 8,827 | 8,827 | 8,827 | 3.4 % | 34.5 |
| kernel-stack | 648 | 820 | 660 | 0.3 % | 2.6 |
| other | 305 | 670 | 367 | 0.1 % | 1.4 |
| pagetable | 186 | 1,036 | 363 | 0.1 % | 1.4 |
| percpu | 264 | 288 | 288 | 0.1 % | 1.1 |
| filemap-unmovable | 246 | 250 | 250 | 0.1 % | 1.0 |
| net-pagefrag | 146 | 146 | 146 | 0.1 % | 0.6 |
| pagetable-kernel | 8 | 132 | 132 | 0.1 % | 0.5 |
| vmalloc | 112 | 112 | 112 | 0.0 % | 0.4 |
| pipe | 3 | 11 | 6 | 0.0 % | 0.0 |

Top sites at the peak:

| site | pages | records |
|---|---|---|
| page_owner-observer \| register_early_stack <- init_page_owner <- page_ext_init | 147,532 | 147,532 |
| bdev-cache \| filemap_alloc_folio_noprof.part.0 <- __filemap_get_folio_mpol <- __getblk_slow | 87,676 | 87,676 |
| slab-reclaimable \| ext4_alloc_inode <- alloc_inode <- new_inode | 62,496 | 7,812 |
| slab-reclaimable \| alloc_buffer_head <- create_empty_buffers <- ext4_block_write_begin | 36,080 | 36,080 |
| slab-reclaimable \| xas_alloc <- xas_create <- xas_store | 18,020 | 4,505 |
| slab-reclaimable \| __d_alloc <- d_alloc_parallel <- lookup_open | 9,512 | 9,512 |
| slab-reclaimable \| alloc_buffer_head <- jbd2_journal_write_metadata_buffer <- jbd2_journal_commit_transaction | 3,685 | 3,685 |
| slab-unreclaimable \| ext4_inode_attach_jinode <- ext4_file_open <- do_dentry_open | 3,580 | 3,580 |
| slab-unreclaimable \| alloc_slab_obj_exts <- __memcg_slab_post_alloc_hook <- alloc_buffer_head | 3,528 | 882 |
| slab-reclaimable \| __d_alloc <- d_alloc_parallel <- __lookup_slow | 3,453 | 3,453 |
| slab-reclaimable \| __es_insert_extent <- ext4_es_insert_delayed_extent <- ext4_da_get_block_prep | 2,232 | 2,232 |
| slab-reclaimable \| __es_insert_extent <- ext4_es_cache_extent <- ext4_ext_map_blocks | 2,135 | 2,135 |
| boot-static \| alloc_contig_frozen_range_noprof <- __cma_alloc_frozen <- cma_alloc | 2,048 | 2,048 |
| slab-reclaimable \| alloc_buffer_head <- __getblk_slow <- bdev_getblk | 1,321 | 1,321 |
| slab-reclaimable \| ext4_alloc_inode <- alloc_inode <- iget_locked | 1,296 | 162 |

**`steer10peakwebrsv32wmstrict`/run1** (peak census load n=11, up 1848 s; total excl. observer 94,048, by type {'Reclaimable': 52291, 'Unmovable': 78786})

| class | boot | steady (median) | peak | % of peak | peak MB |
|---|---|---|---|---|---|
| slab-reclaimable | 2,941 | 45,265 | 52,239 | 55.5 % | 204.1 |
| page_owner-observer | 37,012 | 37,033 | 37,029 | 28.2 % | 144.6 |
| slab-unreclaimable | 4,924 | 23,276 | 23,172 | 24.6 % | 90.5 |
| boot-static | 6,118 | 6,118 | 6,118 | 6.5 % | 23.9 |
| net-pagefrag | 145 | 2,989 | 4,161 | 4.4 % | 16.3 |
| pagetable | 723 | 2,804 | 2,932 | 3.1 % | 11.5 |
| kernel-stack | 756 | 2,064 | 2,620 | 2.8 % | 10.2 |
| bdev-cache | 1,209 | 1,744 | 1,704 | 1.8 % | 6.7 |
| other | 373 | 400 | 400 | 0.4 % | 1.6 |
| percpu | 264 | 264 | 264 | 0.3 % | 1.0 |
| filemap-unmovable | 246 | 246 | 246 | 0.3 % | 1.0 |
| vmalloc | 112 | 112 | 112 | 0.1 % | 0.4 |
| pagetable-kernel | 8 | 111 | 78 | 0.1 % | 0.3 |
| pipe | 3 | 4 | 2 | 0.0 % | 0.0 |

Top sites at the peak:

| site | pages | records |
|---|---|---|
| page_owner-observer \| register_early_stack <- init_page_owner <- page_ext_init | 36,940 | 36,940 |
| slab-reclaimable \| alloc_buffer_head <- create_empty_buffers <- ext4_block_write_begin | 24,441 | 24,441 |
| slab-reclaimable \| ext4_alloc_inode <- alloc_inode <- new_inode | 12,936 | 1,617 |
| slab-reclaimable \| xas_alloc <- xas_create <- xas_store | 7,548 | 1,887 |
| slab-unreclaimable \| alloc_empty_file <- path_openat <- do_file_open | 6,711 | 6,711 |
| net-pagefrag \| skb_page_frag_refill <- sk_page_frag_refill <- tcp_sendmsg_locked | 4,032 | 504 |
| pagetable \| __handle_mm_fault <- handle_mm_fault <- do_page_fault | 2,546 | 2,546 |
| slab-reclaimable \| __d_alloc <- d_alloc_parallel <- lookup_open | 2,442 | 2,442 |
| kernel-stack \| copy_process <- kernel_clone <- __do_sys_clone3 | 1,976 | 1,976 |
| bdev-cache \| filemap_alloc_folio_noprof.part.0 <- __filemap_get_folio_mpol <- __getblk_slow | 1,667 | 1,667 |
| slab-unreclaimable \| inet_twsk_alloc <- tcp_time_wait <- __tcp_close | 1,576 | 788 |
| slab-unreclaimable \| alloc_slab_obj_exts <- __memcg_slab_post_alloc_hook <- alloc_buffer_head | 1,568 | 392 |
| slab-unreclaimable \| sk_prot_alloc.isra.0 <- sk_clone <- inet_csk_clone_lock | 1,504 | 188 |
| slab-reclaimable \| sock_alloc_inode <- alloc_inode <- sock_alloc | 1,208 | 151 |
| slab-unreclaimable \| alloc_empty_file <- alloc_file_pseudo <- sock_alloc_file | 1,109 | 1,109 |

**`steer10peakbuildrsv32wmstrict`/run1** (peak census load n=27, up 4111 s; total excl. observer 221,290, by type {'Unmovable': 131097, 'Reclaimable': 127427})

| class | boot | steady (median) | peak | % of peak | peak MB |
|---|---|---|---|---|---|
| slab-reclaimable | 2,955 | 120,486 | 127,367 | 57.6 % | 497.5 |
| bdev-cache | 1,212 | 66,931 | 69,489 | 31.4 % | 271.4 |
| page_owner-observer | 37,013 | 37,226 | 37,234 | 14.4 % | 145.4 |
| slab-unreclaimable | 5,064 | 15,016 | 15,249 | 6.9 % | 59.6 |
| boot-static | 6,127 | 6,127 | 6,127 | 2.8 % | 23.9 |
| pagetable | 765 | 1,000 | 835 | 0.4 % | 3.3 |
| kernel-stack | 752 | 820 | 752 | 0.3 % | 2.9 |
| other | 399 | 667 | 554 | 0.3 % | 2.2 |
| percpu | 264 | 264 | 264 | 0.1 % | 1.0 |
| filemap-unmovable | 246 | 250 | 250 | 0.1 % | 1.0 |
| net-pagefrag | 146 | 146 | 146 | 0.1 % | 0.6 |
| pagetable-kernel | 8 | 128 | 129 | 0.1 % | 0.5 |
| vmalloc | 112 | 112 | 112 | 0.1 % | 0.4 |
| pipe | 3 | 14 | 16 | 0.0 % | 0.1 |

Top sites at the peak:

| site | pages | records |
|---|---|---|
| bdev-cache \| filemap_alloc_folio_noprof.part.0 <- __filemap_get_folio_mpol <- __getblk_slow | 69,455 | 69,455 |
| slab-reclaimable \| ext4_alloc_inode <- alloc_inode <- new_inode | 61,240 | 7,655 |
| page_owner-observer \| register_early_stack <- init_page_owner <- page_ext_init | 36,940 | 36,940 |
| slab-reclaimable \| alloc_buffer_head <- create_empty_buffers <- ext4_block_write_begin | 26,437 | 26,437 |
| slab-reclaimable \| xas_alloc <- xas_create <- xas_store | 16,336 | 4,084 |
| slab-reclaimable \| __d_alloc <- d_alloc_parallel <- lookup_open | 7,333 | 7,333 |
| slab-unreclaimable \| ext4_inode_attach_jinode <- ext4_file_open <- do_dentry_open | 3,485 | 3,485 |
| slab-reclaimable \| __d_alloc <- d_alloc_parallel <- __lookup_slow | 3,332 | 3,332 |
| slab-reclaimable \| alloc_buffer_head <- jbd2_journal_write_metadata_buffer <- jbd2_journal_commit_transaction | 3,114 | 3,114 |
| slab-unreclaimable \| alloc_slab_obj_exts <- __memcg_slab_post_alloc_hook <- alloc_buffer_head | 2,808 | 702 |
| slab-reclaimable \| __es_insert_extent <- ext4_es_insert_delayed_extent <- ext4_da_get_block_prep | 2,091 | 2,091 |
| slab-reclaimable \| __es_insert_extent <- ext4_es_cache_extent <- ext4_ext_map_blocks | 2,064 | 2,064 |
| slab-reclaimable \| alloc_buffer_head <- __getblk_slow <- bdev_getblk | 1,173 | 1,173 |
| boot-static \| mempool_alloc_pages <- mempool_init_node <- mempool_init_noprof | 1,024 | 2 |
| slab-reclaimable \| radix_tree_node_alloc.constprop.0 <- idr_get_free <- idr_alloc_u32 | 720 | 180 |

### §3 The bound at the peak: ⌈peak/K⌉ with K = 512 whole pageblocks per 1 GiB region, ⌈peak/r⌉ with r = 32 (peak in whole pageblocks, excl. observer; "+boot" adds the regions tainted at the boot census of that run)

| run | peak pages | peak blocks (excl.) | peak blocks (all) | ⌈peak/K⌉ | ⌈peak/r⌉ | bound +boot (K / r) | measured regions at peak | measured blocks at peak | scatter |
|---|---|---|---|---|---|---|---|---|---|
| `basepeakweb`/run1 | 92,873 | 182 | 254 | 1 | 6 | 2 + 1 = 3 / 2 + 6 = 8 of 8 | 8 | 376 | 1.5× |
| `basepeakkv`/run1 | 25,705 | 51 | 123 | 1 | 2 | 2 + 1 = 3 / 2 + 2 = 4 of 8 | 2 | 192 | 1.6× |
| `basepeakbuild`/run1 | 183,845 | 360 | 432 | 1 | 12 | 2 + 1 = 3 / 2 + 12 = 14 of 8 | 8 | 630 | 1.5× |
| `basepeakmix`/run1 | 31,593 | 62 | 135 | 1 | 2 | 2 + 1 = 3 / 2 + 2 = 4 of 8 | 6 | 209 | 1.5× |
| `basepeakbuild-32g`/run1 | 259,996 | 508 | 797 | 1 | 16 | 3 + 1 = 4 / 3 + 16 = 19 of 31 | 11 | 1,532 | 1.9× |
| `steer10peakwebrsv32wmstrict`/run1 | 94,048 | 184 | 257 | 1 | 6 | 2 + 1 = 3 / 2 + 6 = 8 of 8 | 2 | 310 | 1.2× |
| `steer10peakbuildrsv32wmstrict`/run1 | 221,290 | 433 | 505 | 1 | 14 | 2 + 1 = 3 / 2 + 14 = 16 of 8 | 6 | 755 | 1.5× |

### §4 Cross-check: the census against the kernel's own accounting at the same moment (pages). Census classes that /proc/meminfo has no counter for: net-pagefrag, pipe, bdev-cache (page cache allocated without __GFP_MOVABLE), boot-static, observer, other.

**`basepeakweb`/run1** (census / kernel)

| tag | n | up s | Δt s | census excl. | kernel sum | slab | recl. slab | page tables | kernel stacks | percpu | vmalloc other | census outside kernel classes | net / pipe / bdev / boot / other |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| boot | 0 | 5 | 4 | 17,885 | 12,751 | 7,894 / 9,777 | 2,983 / 2,992 | 708 / 976 | 748 / 660 | 272 / 560 | 107 / 778 | 8,156 | 145 / 3 / 1,209 / 6,171 / 382 |
| load | 1 | 150 | 4 | 83,852 | 79,542 | 66,595 / 73,142 | 45,129 / 49,155 | 2,770 / 3,052 | 2,016 / 2,032 | 272 / 560 | 112 / 756 | 12,087 | 3,513 / 12 / 1,726 / 6,171 / 419 |
| load | 2 | 322 | 3 | 88,550 | 64,210 | 73,768 / 57,909 | 51,006 / 33,983 | 2,761 / 3,053 | 2,124 / 1,912 | 272 / 560 | 112 / 776 | 9,513 | 2,929 / 4 / 4 / 6,171 / 405 |
| load | 3 | 502 | 1 | 83,702 | 81,959 | 69,188 / 75,548 | 47,091 / 51,282 | 2,758 / 3,087 | 1,996 / 2,008 | 272 / 560 | 112 / 756 | 9,376 | 2,793 / 2 / 4 / 6,171 / 406 |
| load | 4 | 676 | 5 | 84,507 | 65,818 | 69,884 / 59,359 | 47,165 / 35,144 | 2,768 / 3,095 | 2,108 / 2,048 | 272 / 560 | 112 / 756 | 9,363 | 2,777 / 3 / 4 / 6,171 / 408 |
| load | 5 | 849 | 2 | 85,534 | 83,729 | 70,821 / 77,277 | 48,391 / 52,685 | 2,767 / 3,100 | 2,036 / 2,051 | 272 / 560 | 112 / 741 | 9,526 | 2,929 / 2 / 15 / 6,171 / 409 |
| load | 6 | 1027 | 3 | 77,523 | 68,200 | 62,557 / 61,639 | 39,386 / 36,788 | 2,850 / 3,169 | 2,112 / 2,048 | 272 / 560 | 112 / 784 | 9,620 | 3,017 / 6 / 23 / 6,171 / 403 |
| load | 7 | 1183 | 3 | 86,295 | 84,436 | 71,822 / 78,006 | 48,854 / 52,955 | 2,843 / 3,158 | 1,964 / 1,952 | 272 / 560 | 112 / 760 | 9,282 | 2,697 / 2 / 5 / 6,171 / 407 |
| load | 8 | 1359 | 0 | 76,420 | 67,933 | 61,667 / 61,467 | 38,602 / 36,710 | 2,872 / 3,182 | 2,052 / 1,968 | 272 / 560 | 112 / 756 | 9,445 | 2,857 / 3 / 5 / 6,171 / 409 |
| load | 9 | 1516 | 2 | 86,622 | 84,442 | 71,991 / 77,964 | 49,115 / 52,912 | 2,865 / 3,174 | 2,004 / 1,968 | 272 / 560 | 112 / 776 | 9,378 | 2,793 / 2 / 5 / 6,171 / 407 |
| load | 10 | 1693 | 4 | 75,476 | 68,087 | 60,375 / 61,565 | 37,346 / 36,748 | 2,902 / 3,202 | 2,148 / 1,996 | 272 / 560 | 112 / 764 | 9,667 | 3,073 / 5 / 4 / 6,171 / 414 |
| load | 11 | 1849 | 3 | 89,593 | 84,987 | 73,526 / 77,913 | 50,674 / 52,834 | 2,868 / 3,298 | 2,372 / 2,428 | 272 / 560 | 112 / 788 | 10,443 | 3,849 / 8 / 4 / 6,171 / 411 |
| load | 12 | 2030 | 1 | 75,775 | 70,026 | 60,826 / 63,483 | 37,703 / 38,474 | 2,910 / 3,235 | 2,096 / 1,992 | 272 / 560 | 112 / 756 | 9,559 | 2,969 / 5 / 4 / 6,171 / 410 |
| load | 13 | 2186 | 2 | 89,221 | 84,337 | 74,155 / 77,765 | 51,078 / 52,708 | 2,927 / 3,216 | 2,072 / 2,028 | 272 / 560 | 112 / 768 | 9,683 | 3,089 / 6 / 4 / 6,171 / 413 |
| load | 14 | 2363 | 4 | 75,638 | 69,684 | 60,738 / 63,115 | 37,626 / 38,113 | 2,911 / 3,241 | 2,076 / 2,008 | 272 / 560 | 112 / 760 | 9,529 | 2,937 / 7 / 4 / 6,171 / 410 |
| load | 15 | 2520 | 2 | 88,767 | 84,389 | 73,867 / 77,848 | 50,685 / 52,725 | 2,920 / 3,245 | 2,012 / 1,968 | 272 / 560 | 112 / 768 | 9,584 | 2,993 / 1 / 4 / 6,171 / 415 |
| load | 16 | 2698 | 1 | 75,780 | 70,346 | 60,998 / 63,828 | 37,777 / 38,733 | 2,917 / 3,238 | 2,076 / 1,956 | 272 / 560 | 112 / 764 | 9,405 | 2,817 / 2 / 4 / 6,171 / 411 |
| load | 17 | 2855 | 3 | 92,007 | 84,888 | 75,954 / 78,364 | 52,608 / 53,070 | 2,875 / 3,192 | 2,256 / 1,992 | 272 / 560 | 112 / 780 | 10,538 | 3,937 / 6 / 4 / 6,171 / 420 |
| load | 18 | 3039 | 4 | 78,483 | 72,416 | 63,384 / 65,847 | 39,981 / 40,564 | 2,869 / 3,197 | 2,168 / 2,044 | 272 / 560 | 112 / 768 | 9,678 | 3,089 / 3 / 4 / 6,171 / 411 |
| load | 19 | 3199 | 4 | 91,910 | 84,972 | 76,228 / 78,526 | 52,785 / 53,179 | 2,888 / 3,166 | 2,084 / 1,964 | 272 / 560 | 112 / 756 | 10,326 | 3,729 / 6 / 4 / 6,171 / 416 |
| load | 20 | 3382 | 2 | 78,211 | 73,787 | 63,395 / 67,222 | 40,044 / 41,991 | 2,874 / 3,241 | 2,096 / 1,984 | 272 / 560 | 112 / 780 | 9,462 | 2,873 / 4 / 4 / 6,171 / 410 |
| load | 21 | 3544 | 0 | 92,772 | 85,137 | 76,553 / 78,562 | 53,202 / 53,331 | 2,884 / 3,203 | 2,236 / 2,044 | 272 / 560 | 112 / 768 | 10,715 | 4,121 / 5 / 4 / 6,171 / 414 |
| load | 22 | 3726 | 3 | 79,117 | 75,072 | 64,277 / 68,434 | 40,884 / 43,113 | 2,933 / 3,266 | 2,068 / 2,044 | 272 / 560 | 112 / 768 | 9,455 | 2,865 / 2 / 4 / 6,171 / 413 |
| load | 23 | 3889 | 5 | 92,873 | 85,493 | 76,870 / 78,958 | 53,465 / 53,673 | 2,934 / 3,255 | 2,156 / 1,972 | 272 / 560 | 112 / 748 | 10,529 | 3,937 / 2 / 4 / 6,171 / 415 |
| load | 24 | 4071 | 1 | 78,410 | 76,159 | 64,184 / 69,593 | 40,823 / 44,344 | 2,907 / 3,238 | 2,016 / 1,996 | 272 / 560 | 112 / 772 | 8,919 | 2,337 / 1 / 4 / 6,171 / 406 |
| load | 25 | 4208 | 3 | 90,676 | 73,018 | 76,575 / 70,700 | 53,174 / 53,246 | 2,770 / 442 | 1,832 / 516 | 272 / 560 | 112 / 800 | 9,115 | 2,561 / 8 / 4 / 6,171 / 371 |
| stopped | 26 | 4246 | 4 | 32,598 | 73,018 | 24,720 / 70,700 | 10,286 / 53,246 | 307 / 442 | 612 / 516 | 272 / 560 | 112 / 800 | 6,575 | 145 / 3 / 4 / 6,171 / 252 |
| idle | 27 | 4369 | 3 | 32,066 | 28,445 | 24,188 / 26,132 | 10,186 / 10,250 | 307 / 445 | 612 / 516 | 272 / 560 | 112 / 792 | 6,575 | 145 / 2 / 4 / 6,171 / 253 |
| idle | 28 | 4492 | 0 | 32,059 | 28,473 | 24,180 / 26,132 | 10,186 / 10,250 | 307 / 473 | 612 / 524 | 272 / 560 | 112 / 784 | 6,576 | 145 / 3 / 4 / 6,171 / 253 |
| idle | 29 | 4549 | 3 | 31,990 | 28,410 | 24,110 / 26,070 | 10,120 / 10,184 | 308 / 472 | 612 / 524 | 272 / 560 | 112 / 784 | 6,576 | 145 / 3 / 4 / 6,171 / 253 |
| end | 30 | 4552 | 0 | 31,996 | 28,410 | 24,118 / 26,070 | 10,120 / 10,184 | 306 / 472 | 612 / 524 | 272 / 560 | 112 / 784 | 6,576 | 145 / 3 / 4 / 6,171 / 253 |
| dropped | 31 | 4558 | 6 | 24,729 | 28,410 | 16,281 / 26,070 | 4,122 / 10,184 | 308 / 472 | 612 / 524 | 272 / 560 | 112 / 784 | 7,144 | 145 / 2 / 575 / 6,171 / 247 |

**`basepeakkv`/run1** (census / kernel)

| tag | n | up s | Δt s | census excl. | kernel sum | slab | recl. slab | page tables | kernel stacks | percpu | vmalloc other | census outside kernel classes | net / pipe / bdev / boot / other |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| boot | 0 | 5 | 4 | 17,976 | 12,827 | 7,968 / 9,826 | 2,993 / 2,992 | 735 / 1,007 | 752 / 668 | 264 / 552 | 107 / 774 | 8,150 | 146 / 3 / 1,209 / 6,165 / 381 |
| load | 1 | 129 | 3 | 24,245 | 18,585 | 11,193 / 13,222 | 3,647 / 3,781 | 3,175 / 3,367 | 748 / 680 | 264 / 552 | 112 / 764 | 8,753 | 786 / 3 / 1,279 / 6,165 / 274 |
| load | 2 | 289 | 4 | 24,343 | 18,632 | 11,274 / 13,316 | 3,703 / 3,850 | 3,176 / 3,336 | 764 / 644 | 264 / 552 | 112 / 784 | 8,753 | 786 / 3 / 1,279 / 6,165 / 274 |
| load | 3 | 451 | 3 | 24,322 | 18,676 | 11,313 / 13,323 | 3,737 / 3,851 | 3,174 / 3,365 | 736 / 652 | 264 / 552 | 112 / 784 | 8,723 | 754 / 5 / 1,279 / 6,165 / 274 |
| load | 4 | 618 | 2 | 24,615 | 18,889 | 11,576 / 13,577 | 3,745 / 3,855 | 3,172 / 3,348 | 720 / 640 | 264 / 552 | 112 / 772 | 8,771 | 802 / 6 / 1,279 / 6,165 / 273 |
| load | 5 | 784 | 0 | 24,441 | 18,907 | 11,603 / 13,588 | 3,769 / 3,868 | 3,174 / 3,355 | 724 / 644 | 264 / 552 | 112 / 768 | 8,564 | 594 / 8 / 1,279 / 6,165 / 272 |
| load | 6 | 945 | 3 | 24,829 | 18,986 | 11,674 / 13,646 | 3,845 / 3,922 | 3,174 / 3,364 | 724 / 652 | 264 / 552 | 112 / 772 | 8,881 | 770 / 7 / 1,421 / 6,165 / 272 |
| load | 7 | 1109 | 1 | 24,850 | 18,995 | 11,688 / 13,664 | 3,849 / 3,931 | 3,174 / 3,351 | 732 / 644 | 264 / 552 | 112 / 784 | 8,880 | 770 / 5 / 1,421 / 6,165 / 273 |
| load | 8 | 1274 | 1 | 24,826 | 19,010 | 11,697 / 13,661 | 3,851 / 3,924 | 3,174 / 3,365 | 736 / 648 | 264 / 552 | 112 / 784 | 8,843 | 730 / 8 / 1,421 / 6,165 / 273 |
| load | 9 | 1436 | 3 | 24,771 | 18,983 | 11,710 / 13,670 | 3,858 / 3,933 | 3,178 / 3,337 | 736 / 640 | 264 / 552 | 112 / 784 | 8,771 | 658 / 8 / 1,421 / 6,165 / 273 |
| load | 10 | 1603 | 1 | 24,895 | 19,049 | 11,708 / 13,674 | 3,862 / 3,933 | 3,176 / 3,387 | 728 / 648 | 264 / 552 | 112 / 788 | 8,907 | 794 / 6 / 1,421 / 6,165 / 275 |
| load | 11 | 1766 | 1 | 24,654 | 19,008 | 11,707 / 13,668 | 3,862 / 3,932 | 3,176 / 3,368 | 724 / 648 | 264 / 552 | 112 / 772 | 8,671 | 562 / 3 / 1,421 / 6,165 / 274 |
| load | 12 | 1927 | 1 | 24,722 | 19,011 | 11,710 / 13,668 | 3,869 / 3,935 | 3,179 / 3,367 | 728 / 648 | 264 / 552 | 112 / 776 | 8,729 | 618 / 6 / 1,421 / 6,165 / 273 |
| load | 13 | 2088 | 3 | 24,816 | 18,984 | 11,716 / 13,673 | 3,873 / 3,941 | 3,175 / 3,339 | 724 / 644 | 264 / 552 | 112 / 776 | 8,825 | 714 / 6 / 1,421 / 6,165 / 273 |
| load | 14 | 2253 | 3 | 24,877 | 19,010 | 11,723 / 13,670 | 3,880 / 3,936 | 3,177 / 3,368 | 720 / 652 | 264 / 552 | 112 / 768 | 8,881 | 770 / 7 / 1,421 / 6,165 / 272 |
| load | 15 | 2419 | 3 | 24,849 | 19,027 | 11,734 / 13,681 | 3,881 / 3,937 | 3,172 / 3,362 | 736 / 652 | 264 / 552 | 112 / 780 | 8,831 | 722 / 5 / 1,421 / 6,165 / 272 |
| load | 16 | 2589 | 3 | 25,044 | 19,000 | 11,734 / 13,685 | 3,883 / 3,943 | 3,175 / 3,335 | 744 / 644 | 264 / 552 | 112 / 784 | 9,015 | 906 / 4 / 1,421 / 6,165 / 273 |
| load | 17 | 2754 | 2 | 25,705 | 19,703 | 12,403 / 14,349 | 4,469 / 4,526 | 3,174 / 3,366 | 732 / 656 | 264 / 552 | 112 / 780 | 9,020 | 898 / 7 / 1,431 / 6,165 / 273 |
| load | 18 | 2919 | 4 | 25,507 | 19,717 | 12,419 / 14,367 | 4,487 / 4,544 | 3,175 / 3,366 | 736 / 656 | 264 / 552 | 112 / 776 | 8,801 | 682 / 4 / 1,431 / 6,165 / 273 |
| load | 19 | 3081 | 3 | 25,507 | 19,693 | 12,407 / 14,354 | 4,487 / 4,543 | 3,176 / 3,367 | 724 / 652 | 264 / 552 | 112 / 768 | 8,824 | 706 / 3 / 1,431 / 6,165 / 273 |
| load | 20 | 3239 | 4 | 25,558 | 19,686 | 12,429 / 14,380 | 4,493 / 4,553 | 3,175 / 3,338 | 724 / 644 | 264 / 552 | 112 / 772 | 8,854 | 738 / 2 / 1,431 / 6,165 / 272 |
| load | 21 | 3403 | 0 | 25,682 | 19,718 | 12,430 / 14,377 | 4,496 / 4,552 | 3,175 / 3,365 | 724 / 652 | 264 / 552 | 112 / 772 | 8,977 | 858 / 4 / 1,431 / 6,165 / 273 |
| load | 22 | 3566 | 4 | 25,426 | 19,718 | 12,429 / 14,376 | 4,494 / 4,550 | 3,176 / 3,366 | 728 / 652 | 264 / 552 | 112 / 772 | 8,717 | 594 / 9 / 1,431 / 6,165 / 272 |
| load | 23 | 3730 | 3 | 25,569 | 19,761 | 12,450 / 14,397 | 4,491 / 4,547 | 3,183 / 3,368 | 748 / 652 | 264 / 552 | 112 / 792 | 8,812 | 690 / 7 / 1,431 / 6,165 / 273 |
| load | 24 | 3889 | 4 | 25,615 | 19,749 | 12,458 / 14,403 | 4,493 / 4,549 | 3,176 / 3,366 | 728 / 652 | 264 / 552 | 112 / 776 | 8,877 | 754 / 8 / 1,431 / 6,165 / 273 |
| load | 25 | 4051 | 3 | 25,521 | 19,706 | 12,453 / 14,400 | 4,494 / 4,550 | 3,177 / 3,338 | 728 / 644 | 264 / 552 | 112 / 772 | 8,787 | 666 / 6 / 1,431 / 6,165 / 273 |
| load | 26 | 4208 | 5 | 23,661 | 17,936 | 11,716 / 13,585 | 4,493 / 4,549 | 2,467 / 2,427 | 704 / 580 | 264 / 552 | 112 / 792 | 8,398 | 282 / 4 / 1,431 / 6,165 / 270 |
| stopped | 27 | 4230 | 2 | 22,230 | 15,840 | 11,692 / 13,638 | 4,548 / 4,604 | 1,250 / 342 | 640 / 516 | 264 / 552 | 112 / 792 | 8,272 | 178 / 3 / 1,431 / 6,165 / 249 |
| idle | 28 | 4353 | 1 | 21,122 | 15,852 | 11,678 / 13,625 | 4,548 / 4,604 | 205 / 367 | 612 / 524 | 264 / 552 | 112 / 784 | 8,251 | 162 / 3 / 1,431 / 6,165 / 244 |
| idle | 29 | 4475 | 3 | 21,122 | 15,823 | 11,678 / 13,625 | 4,548 / 4,604 | 205 / 338 | 612 / 516 | 264 / 552 | 112 / 792 | 8,251 | 162 / 3 / 1,431 / 6,165 / 244 |
| idle | 30 | 4533 | 1 | 21,124 | 15,828 | 11,679 / 13,626 | 4,548 / 4,604 | 206 / 342 | 612 / 516 | 264 / 552 | 112 / 792 | 8,251 | 162 / 3 / 1,431 / 6,165 / 244 |
| end | 31 | 4535 | 3 | 21,127 | 15,828 | 11,683 / 13,626 | 4,548 / 4,604 | 204 / 342 | 612 / 516 | 264 / 552 | 112 / 792 | 8,252 | 162 / 4 / 1,431 / 6,165 / 244 |
| dropped | 32 | 4541 | 8 | 18,016 | 15,828 | 9,678 / 13,626 | 2,557 / 4,604 | 204 / 342 | 604 / 516 | 264 / 552 | 112 / 792 | 7,154 | 162 / 3 / 576 / 6,165 / 244 |

**`basepeakbuild`/run1** (census / kernel)

| tag | n | up s | Δt s | census excl. | kernel sum | slab | recl. slab | page tables | kernel stacks | percpu | vmalloc other | census outside kernel classes | net / pipe / bdev / boot / other |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| boot | 0 | 5 | 4 | 17,851 | 12,729 | 7,908 / 9,769 | 2,981 / 2,995 | 700 / 970 | 748 / 656 | 264 / 552 | 107 / 782 | 8,124 | 146 / 3 / 1,209 / 6,142 / 378 |
| load | 1 | 128 | 0 | 149,087 | 131,085 | 114,889 / 127,194 | 101,979 / 112,157 | 1,173 / 1,779 | 888 / 754 | 264 / 552 | 112 / 806 | 31,761 | 146 / 18 / 24,514 / 6,142 / 695 |
| load | 2 | 275 | 3 | 162,118 | 125,937 | 122,249 / 122,028 | 108,876 / 106,819 | 1,134 / 1,829 | 812 / 756 | 264 / 552 | 112 / 772 | 37,547 | 146 / 13 / 30,322 / 6,142 / 678 |
| load | 3 | 428 | 1 | 168,724 | 133,990 | 126,220 / 130,371 | 112,491 / 114,744 | 1,076 / 1,559 | 816 / 724 | 264 / 552 | 112 / 784 | 40,236 | 146 / 14 / 33,029 / 6,142 / 659 |
| load | 4 | 576 | 3 | 169,307 | 138,299 | 131,979 / 134,236 | 117,825 / 118,189 | 1,216 / 1,975 | 828 / 753 | 264 / 552 | 112 / 783 | 34,908 | 146 / 14 / 27,844 / 6,142 / 730 |
| load | 5 | 732 | 2 | 174,453 | 148,970 | 137,043 / 145,124 | 122,561 / 128,656 | 1,147 / 1,746 | 856 / 712 | 264 / 552 | 112 / 836 | 35,031 | 146 / 14 / 28,076 / 6,142 / 627 |
| load | 6 | 883 | 3 | 174,271 | 138,280 | 137,621 / 134,897 | 122,518 / 117,939 | 1,034 / 1,379 | 808 / 646 | 264 / 552 | 112 / 806 | 34,432 | 146 / 12 / 27,513 / 6,142 / 619 |
| load | 7 | 1037 | 3 | 145,579 | 119,047 | 116,058 / 115,313 | 101,547 / 98,949 | 1,104 / 1,678 | 836 / 747 | 264 / 552 | 112 / 757 | 27,205 | 146 / 12 / 20,242 / 6,142 / 663 |
| load | 8 | 1188 | 0 | 152,553 | 135,445 | 120,746 / 131,546 | 106,094 / 114,868 | 1,135 / 1,779 | 824 / 751 | 264 / 552 | 112 / 817 | 29,472 | 146 / 17 / 22,465 / 6,142 / 702 |
| load | 9 | 1334 | 3 | 160,974 | 130,487 | 126,044 / 126,868 | 111,193 / 110,211 | 1,145 / 1,608 | 840 / 740 | 264 / 552 | 112 / 719 | 32,569 | 146 / 21 / 25,591 / 6,142 / 669 |
| load | 10 | 1487 | 1 | 164,835 | 139,390 | 131,715 / 135,485 | 116,904 / 118,734 | 1,280 / 1,809 | 828 / 749 | 264 / 552 | 112 / 795 | 30,636 | 146 / 13 / 23,641 / 6,142 / 694 |
| load | 11 | 1637 | 0 | 177,360 | 143,434 | 137,990 / 139,573 | 122,970 / 122,680 | 1,205 / 1,761 | 816 / 753 | 264 / 552 | 112 / 795 | 36,973 | 146 / 17 / 30,000 / 6,142 / 668 |
| load | 12 | 1796 | 0 | 183,845 | 146,136 | 142,042 / 142,650 | 126,882 / 125,640 | 1,123 / 1,459 | 816 / 677 | 264 / 552 | 112 / 798 | 39,488 | 146 / 10 / 32,539 / 6,142 / 651 |
| load | 13 | 1956 | 1 | 151,949 | 137,041 | 119,207 / 133,379 | 104,587 / 116,579 | 1,117 / 1,594 | 832 / 694 | 264 / 552 | 112 / 822 | 30,417 | 146 / 11 / 23,495 / 6,142 / 623 |
| load | 14 | 2104 | 2 | 160,501 | 126,933 | 124,416 / 123,125 | 109,561 / 106,533 | 1,228 / 1,745 | 800 / 729 | 264 / 552 | 112 / 782 | 33,681 | 146 / 13 / 26,693 / 6,142 / 687 |
| load | 15 | 2257 | 2 | 169,691 | 141,899 | 130,232 / 138,029 | 115,394 / 121,167 | 1,083 / 1,798 | 808 / 734 | 264 / 552 | 112 / 786 | 37,192 | 146 / 11 / 30,223 / 6,142 / 670 |
| load | 16 | 2408 | 3 | 172,741 | 144,295 | 131,824 / 140,643 | 116,878 / 123,666 | 1,112 / 1,632 | 848 / 721 | 264 / 552 | 112 / 747 | 38,581 | 146 / 15 / 31,658 / 6,142 / 620 |
| load | 17 | 2562 | 5 | 173,504 | 141,206 | 135,864 / 137,239 | 120,748 / 120,277 | 1,231 / 1,879 | 856 / 776 | 264 / 552 | 112 / 760 | 35,177 | 146 / 9 / 28,189 / 6,142 / 691 |
| load | 18 | 2720 | 0 | 173,163 | 144,677 | 139,519 / 140,836 | 124,313 / 123,789 | 1,376 / 1,765 | 836 / 752 | 264 / 552 | 112 / 772 | 31,056 | 146 / 15 / 23,966 / 6,142 / 787 |
| load | 19 | 2876 | 0 | 164,019 | 144,041 | 138,782 / 140,699 | 123,549 / 123,586 | 877 / 1,310 | 764 / 660 | 264 / 552 | 112 / 820 | 23,220 | 146 / 9 / 16,332 / 6,142 / 591 |
| load | 20 | 3025 | 1 | 152,472 | 136,756 | 121,921 / 133,134 | 107,156 / 116,385 | 1,196 / 1,542 | 840 / 708 | 264 / 552 | 112 / 820 | 28,139 | 146 / 20 / 21,188 / 6,142 / 643 |
| load | 21 | 3175 | 4 | 158,670 | 131,091 | 127,097 / 127,433 | 112,110 / 110,662 | 1,162 / 1,594 | 860 / 732 | 264 / 552 | 112 / 780 | 29,175 | 146 / 10 / 22,203 / 6,142 / 674 |
| load | 22 | 3329 | 4 | 163,623 | 135,794 | 131,686 / 132,045 | 116,671 / 115,218 | 1,098 / 1,685 | 800 / 716 | 264 / 552 | 112 / 796 | 29,663 | 146 / 14 / 22,715 / 6,142 / 646 |
| load | 23 | 3479 | 1 | 161,560 | 139,473 | 134,481 / 135,635 | 119,325 / 118,646 | 1,206 / 1,730 | 848 / 767 | 264 / 552 | 112 / 789 | 24,649 | 146 / 11 / 17,655 / 6,142 / 695 |
| load | 24 | 3637 | 2 | 167,122 | 143,877 | 139,250 / 139,994 | 123,960 / 122,898 | 1,272 / 1,799 | 812 / 728 | 264 / 552 | 112 / 804 | 25,412 | 146 / 14 / 18,407 / 6,142 / 703 |
| load | 25 | 3793 | 1 | 171,680 | 150,206 | 143,221 / 146,961 | 128,004 / 129,754 | 968 / 1,245 | 760 / 676 | 264 / 552 | 112 / 772 | 26,355 | 146 / 11 / 19,494 / 6,142 / 562 |
| load | 26 | 3946 | 1 | 153,069 | 139,036 | 127,035 / 134,997 | 112,279 / 118,051 | 1,097 / 1,999 | 764 / 720 | 264 / 552 | 112 / 768 | 23,797 | 146 / 13 / 16,872 / 6,142 / 624 |
| load | 27 | 4095 | 3 | 153,259 | 131,092 | 126,517 / 127,509 | 111,674 / 110,777 | 1,218 / 1,515 | 840 / 751 | 264 / 552 | 112 / 765 | 24,308 | 146 / 18 / 17,332 / 6,142 / 670 |
| load | 28 | 4208 | 3 | 164,403 | 142,168 | 137,811 / 139,810 | 122,743 / 122,863 | 826 / 478 | 756 / 532 | 264 / 552 | 112 / 796 | 24,634 | 146 / 8 / 17,821 / 6,142 / 513 |
| stopped | 29 | 4244 | 3 | 85,258 | 63,743 | 59,585 / 61,426 | 47,494 / 47,457 | 318 / 453 | 620 / 520 | 264 / 552 | 112 / 792 | 24,359 | 146 / 3 / 17,821 / 6,142 / 243 |
| idle | 30 | 4372 | 4 | 85,150 | 63,764 | 59,479 / 61,419 | 47,394 / 47,456 | 319 / 481 | 616 / 528 | 264 / 552 | 112 / 784 | 24,360 | 146 / 3 / 17,821 / 6,142 / 244 |
| idle | 31 | 4499 | 1 | 84,810 | 63,420 | 59,146 / 61,084 | 47,065 / 47,125 | 319 / 480 | 608 / 524 | 264 / 552 | 112 / 780 | 24,361 | 146 / 5 / 17,821 / 6,142 / 243 |
| idle | 32 | 4552 | 5 | 84,804 | 63,417 | 59,145 / 61,083 | 47,064 / 47,124 | 316 / 478 | 608 / 524 | 264 / 552 | 112 / 780 | 24,359 | 146 / 3 / 17,821 / 6,142 / 243 |
| end | 33 | 4559 | 2 | 84,810 | 63,421 | 59,143 / 61,081 | 47,062 / 47,122 | 319 / 480 | 612 / 524 | 264 / 552 | 112 / 784 | 24,360 | 146 / 4 / 17,821 / 6,142 / 243 |
| dropped | 34 | 4570 | 8 | 22,114 | 63,421 | 13,694 / 61,081 | 3,984 / 47,122 | 319 / 480 | 612 / 524 | 264 / 552 | 112 / 784 | 7,113 | 146 / 3 / 575 / 6,142 / 243 |

**`basepeakmix`/run1** (census / kernel)

| tag | n | up s | Δt s | census excl. | kernel sum | slab | recl. slab | page tables | kernel stacks | percpu | vmalloc other | census outside kernel classes | net / pipe / bdev / boot / other |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| boot | 0 | 5 | 4 | 17,979 | 12,853 | 7,990 / 9,825 | 2,969 / 2,962 | 703 / 1,046 | 740 / 656 | 264 / 552 | 109 / 774 | 8,173 | 146 / 3 / 1,209 / 6,106 / 463 |
| load | 1 | 129 | 1 | 29,009 | 26,861 | 12,887 / 16,241 | 4,154 / 5,294 | 4,032 / 4,347 | 3,188 / 3,258 | 264 / 552 | 112 / 2,463 | 8,526 | 146 / 12 / 1,350 / 6,106 / 906 |
| load | 2 | 265 | 2 | 30,614 | 30,937 | 13,495 / 20,274 | 4,641 / 8,406 | 4,890 / 4,322 | 3,287 / 2,591 | 264 / 552 | 112 / 3,198 | 8,566 | 146 / 12 / 1,558 / 6,106 / 738 |
| load | 3 | 393 | 4 | 28,147 | 27,971 | 12,360 / 17,715 | 3,536 / 6,689 | 3,455 / 4,009 | 3,308 / 3,734 | 264 / 552 | 112 / 1,961 | 8,648 | 146 / 10 / 1,693 / 6,106 / 682 |
| load | 4 | 528 | 1 | 27,600 | 22,300 | 11,529 / 14,118 | 3,084 / 3,540 | 4,257 / 4,259 | 3,124 / 2,301 | 264 / 552 | 112 / 1,070 | 8,314 | 146 / 14 / 1,387 / 6,106 / 657 |
| load | 5 | 653 | 3 | 28,680 | 24,668 | 12,659 / 18,113 | 4,137 / 7,169 | 3,734 / 4,139 | 3,257 / 673 | 264 / 552 | 112 / 1,191 | 8,654 | 146 / 8 / 1,620 / 6,106 / 764 |
| load | 6 | 791 | 1 | 31,274 | 21,473 | 15,460 / 13,904 | 6,820 / 3,150 | 3,852 / 4,688 | 2,905 / 637 | 264 / 552 | 112 / 1,692 | 8,681 | 146 / 15 / 1,585 / 6,106 / 824 |
| load | 7 | 916 | 1 | 29,237 | 23,457 | 13,449 / 13,458 | 4,553 / 2,845 | 3,809 / 4,437 | 3,363 / 2,147 | 264 / 552 | 112 / 2,863 | 8,240 | 146 / 11 / 1,177 / 6,106 / 797 |
| load | 8 | 1053 | 4 | 30,517 | 24,041 | 14,814 / 13,271 | 6,275 / 2,943 | 3,896 / 4,512 | 3,119 / 3,852 | 264 / 552 | 112 / 1,854 | 8,312 | 146 / 11 / 1,364 / 6,106 / 679 |
| load | 9 | 1178 | 3 | 31,437 | 23,683 | 14,710 / 17,128 | 5,828 / 6,199 | 4,639 / 2,974 | 3,276 / 1,176 | 264 / 552 | 112 / 1,853 | 8,436 | 146 / 8 / 1,406 / 6,106 / 761 |
| load | 10 | 1307 | 4 | 29,850 | 20,593 | 14,673 / 13,324 | 5,805 / 2,635 | 3,613 / 3,141 | 2,827 / 663 | 264 / 552 | 112 / 2,913 | 8,361 | 146 / 13 / 1,304 / 6,106 / 784 |
| load | 11 | 1439 | 1 | 28,722 | 24,760 | 12,503 / 14,419 | 3,987 / 4,058 | 4,705 / 4,118 | 2,959 / 3,219 | 264 / 552 | 112 / 2,452 | 8,179 | 146 / 13 / 1,086 / 6,106 / 823 |
| load | 12 | 1564 | 4 | 29,759 | 24,681 | 13,875 / 17,827 | 5,018 / 7,170 | 4,224 / 3,956 | 2,916 / 1,270 | 264 / 552 | 112 / 1,076 | 8,368 | 146 / 7 / 1,320 / 6,106 / 786 |
| load | 13 | 1698 | 1 | 29,999 | 28,468 | 13,488 / 18,791 | 4,832 / 7,756 | 4,359 / 3,441 | 3,437 / 2,848 | 264 / 552 | 112 / 2,836 | 8,339 | 146 / 16 / 1,336 / 6,106 / 729 |
| load | 14 | 1823 | 3 | 29,191 | 22,690 | 13,091 / 13,740 | 4,471 / 3,354 | 3,523 / 3,359 | 3,614 / 1,300 | 264 / 552 | 112 / 3,739 | 8,587 | 146 / 13 / 1,522 / 6,106 / 793 |
| load | 15 | 1957 | 3 | 30,290 | 23,780 | 14,167 / 13,350 | 5,536 / 2,906 | 4,328 / 4,876 | 2,943 / 2,227 | 264 / 552 | 112 / 2,775 | 8,476 | 146 / 11 / 1,425 / 6,106 / 779 |
| load | 16 | 2082 | 4 | 28,004 | 24,446 | 12,083 / 17,977 | 3,143 / 6,663 | 3,387 / 3,302 | 3,312 / 688 | 264 / 552 | 112 / 1,927 | 8,846 | 146 / 21 / 1,671 / 6,106 / 897 |
| load | 17 | 2209 | 5 | 30,083 | 23,594 | 14,339 / 14,294 | 5,615 / 4,088 | 3,369 / 3,695 | 3,340 / 2,620 | 264 / 552 | 112 / 2,433 | 8,659 | 146 / 9 / 1,579 / 6,106 / 813 |
| load | 18 | 2340 | 1 | 28,387 | 24,670 | 11,610 / 15,956 | 3,263 / 5,542 | 4,629 / 4,118 | 3,381 / 1,379 | 264 / 552 | 112 / 2,665 | 8,391 | 146 / 16 / 1,403 / 6,106 / 716 |
| load | 19 | 2465 | 3 | 30,837 | 23,768 | 14,477 / 13,637 | 5,488 / 2,796 | 4,040 / 3,978 | 3,213 / 3,260 | 264 / 552 | 112 / 2,341 | 8,731 | 146 / 7 / 1,658 / 6,106 / 806 |
| load | 20 | 2599 | 2 | 29,515 | 26,011 | 13,269 / 19,919 | 4,640 / 8,437 | 3,966 / 3,248 | 3,526 / 1,298 | 264 / 552 | 112 / 994 | 8,378 | 146 / 5 / 1,393 / 6,106 / 722 |
| load | 21 | 2723 | 3 | 28,072 | 23,374 | 12,564 / 14,098 | 3,787 / 3,019 | 3,296 / 3,192 | 3,451 / 4,691 | 264 / 552 | 112 / 841 | 8,385 | 146 / 16 / 1,419 / 6,106 / 691 |
| load | 22 | 2858 | 2 | 31,593 | 21,911 | 15,146 / 14,275 | 6,441 / 3,518 | 4,282 / 5,065 | 3,200 / 656 | 264 / 552 | 112 / 1,363 | 8,589 | 146 / 11 / 1,548 / 6,106 / 770 |
| load | 23 | 2983 | 3 | 30,132 | 23,345 | 14,596 / 13,799 | 5,836 / 2,989 | 3,374 / 3,406 | 3,488 / 2,847 | 264 / 552 | 112 / 2,741 | 8,298 | 146 / 13 / 1,338 / 6,106 / 691 |
| load | 24 | 3108 | 0 | 30,792 | 23,049 | 14,853 / 13,186 | 5,882 / 2,867 | 3,950 / 3,753 | 3,240 / 3,011 | 264 / 552 | 112 / 2,547 | 8,373 | 146 / 13 / 1,420 / 6,106 / 681 |
| load | 25 | 3245 | 3 | 30,105 | 21,482 | 12,994 / 14,619 | 3,994 / 3,758 | 4,849 / 4,126 | 3,215 / 840 | 264 / 552 | 112 / 1,345 | 8,671 | 146 / 7 / 1,629 / 6,106 / 775 |
| load | 26 | 3372 | 3 | 28,561 | 28,155 | 12,481 / 18,280 | 3,745 / 7,509 | 3,819 / 3,785 | 3,346 / 2,281 | 264 / 552 | 112 / 3,257 | 8,539 | 146 / 3 / 1,531 / 6,106 / 744 |
| load | 27 | 3509 | 2 | 28,153 | 24,871 | 12,206 / 14,788 | 3,544 / 4,545 | 4,412 / 5,061 | 2,650 / 765 | 264 / 552 | 112 / 3,705 | 8,509 | 146 / 19 / 1,523 / 6,106 / 709 |
| load | 28 | 3633 | 4 | 29,239 | 27,118 | 13,055 / 18,386 | 4,275 / 7,286 | 3,981 / 4,404 | 3,092 / 2,798 | 264 / 552 | 112 / 978 | 8,735 | 146 / 11 / 1,602 / 6,106 / 865 |
| load | 29 | 3771 | 1 | 31,315 | 23,476 | 15,451 / 14,909 | 6,726 / 4,284 | 3,828 / 3,858 | 3,172 / 687 | 264 / 552 | 112 / 3,470 | 8,488 | 146 / 9 / 1,457 / 6,106 / 764 |
| load | 30 | 3896 | 1 | 29,125 | 28,463 | 12,903 / 19,740 | 4,130 / 8,217 | 4,087 / 3,593 | 3,145 / 1,699 | 264 / 552 | 112 / 2,879 | 8,614 | 146 / 21 / 1,689 / 6,105 / 648 |
| load | 31 | 4034 | 4 | 28,844 | 27,244 | 12,766 / 16,600 | 3,843 / 5,577 | 4,023 / 4,419 | 3,208 / 4,576 | 264 / 552 | 112 / 1,097 | 8,471 | 146 / 14 / 1,421 / 6,105 / 778 |
| load | 32 | 4159 | 2 | 31,217 | 26,916 | 14,149 / 16,701 | 4,850 / 6,006 | 4,341 / 4,203 | 3,712 / 4,527 | 264 / 552 | 112 / 933 | 8,639 | 146 / 7 / 1,635 / 6,105 / 738 |
| load | 33 | 4207 | 3 | 29,969 | 17,298 | 12,348 / 12,803 | 2,826 / 2,856 | 4,537 / 2,583 | 3,677 / 560 | 264 / 552 | 112 / 800 | 9,031 | 146 / 4 / 2,017 / 6,105 / 749 |
| stopped | 34 | 4252 | 1 | 21,343 | 15,140 | 10,800 / 12,682 | 2,808 / 2,856 | 947 / 590 | 620 / 524 | 264 / 552 | 112 / 792 | 8,600 | 146 / 3 / 2,045 / 6,105 / 253 |
| idle | 35 | 4374 | 2 | 21,330 | 15,125 | 10,788 / 12,682 | 2,808 / 2,856 | 946 / 575 | 620 / 524 | 264 / 552 | 112 / 792 | 8,600 | 146 / 3 / 2,045 / 6,105 / 253 |
| idle | 36 | 4497 | 4 | 21,324 | 15,122 | 10,785 / 12,681 | 2,807 / 2,855 | 947 / 577 | 616 / 520 | 264 / 552 | 112 / 792 | 8,600 | 146 / 2 / 2,045 / 6,105 / 254 |
| idle | 37 | 4554 | 2 | 21,289 | 15,094 | 10,753 / 12,655 | 2,807 / 2,855 | 947 / 579 | 612 / 516 | 264 / 552 | 112 / 792 | 8,601 | 146 / 3 / 2,045 / 6,105 / 254 |
| end | 38 | 4556 | 4 | 21,282 | 15,094 | 10,747 / 12,655 | 2,807 / 2,855 | 946 / 579 | 612 / 516 | 264 / 552 | 112 / 792 | 8,601 | 146 / 3 / 2,045 / 6,105 / 254 |
| dropped | 39 | 4562 | 1 | 18,711 | 14,610 | 10,235 / 12,127 | 2,523 / 2,571 | 435 / 615 | 612 / 528 | 264 / 552 | 112 / 788 | 7,053 | 146 / 3 / 544 / 6,105 / 253 |

**`basepeakbuild-32g`/run1** (census / kernel)

| tag | n | up s | Δt s | census excl. | kernel sum | slab | recl. slab | page tables | kernel stacks | percpu | vmalloc other | census outside kernel classes | net / pipe / bdev / boot / other |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| boot | 0 | 5 | 4 | 20,126 | 13,132 | 8,169 / 10,102 | 3,156 / 3,122 | 194 / 1,028 | 648 / 664 | 264 / 552 | 112 / 786 | 10,739 | 146 / 3 / 1,212 / 8,827 / 305 |
| load | 1 | 311 | 3 | 161,203 | 138,666 | 124,489 / 134,996 | 110,714 / 119,177 | 1,140 / 1,614 | 868 / 709 | 264 / 552 | 112 / 795 | 34,330 | 146 / 17 / 24,409 / 8,827 / 685 |
| load | 2 | 645 | 5 | 178,641 | 149,425 | 139,492 / 145,624 | 124,842 / 128,981 | 1,132 / 1,709 | 840 / 729 | 264 / 552 | 112 / 811 | 36,801 | 146 / 15 / 26,917 / 8,827 / 650 |
| load | 3 | 983 | 0 | 171,293 | 124,533 | 122,106 / 120,697 | 106,627 / 103,325 | 1,205 / 1,744 | 856 / 725 | 288 / 576 | 112 / 791 | 46,726 | 146 / 9 / 36,796 / 8,827 / 702 |
| load | 4 | 1317 | 0 | 202,494 | 139,881 | 135,580 / 135,927 | 119,755 / 118,228 | 1,309 / 1,826 | 832 / 748 | 288 / 576 | 112 / 804 | 64,373 | 146 / 16 / 54,374 / 8,827 / 764 |
| load | 5 | 1658 | 3 | 218,574 | 153,353 | 148,706 / 149,979 | 132,510 / 131,516 | 917 / 1,319 | 772 / 617 | 288 / 576 | 112 / 862 | 67,779 | 146 / 10 / 57,887 / 8,827 / 663 |
| load | 6 | 2000 | 0 | 208,784 | 142,026 | 135,302 / 138,275 | 119,331 / 120,428 | 1,119 / 1,675 | 808 / 732 | 288 / 576 | 112 / 768 | 71,155 | 146 / 17 / 61,269 / 8,827 / 646 |
| load | 7 | 2337 | 2 | 218,540 | 146,735 | 142,770 / 143,059 | 126,614 / 124,945 | 1,237 / 1,576 | 808 / 724 | 288 / 576 | 112 / 800 | 73,325 | 146 / 19 / 63,398 / 8,827 / 685 |
| load | 8 | 2679 | 1 | 213,925 | 138,264 | 129,757 / 134,579 | 113,462 / 116,260 | 1,232 / 1,593 | 820 / 701 | 288 / 576 | 112 / 815 | 81,716 | 146 / 11 / 71,761 / 8,827 / 721 |
| load | 9 | 3016 | 0 | 225,155 | 148,186 | 139,903 / 144,146 | 123,456 / 125,451 | 1,175 / 1,932 | 844 / 706 | 288 / 576 | 112 / 826 | 82,833 | 146 / 20 / 72,894 / 8,827 / 696 |
| load | 10 | 3358 | 1 | 250,403 | 117,392 | 150,889 / 114,786 | 134,290 / 97,559 | 900 / 650 | 760 / 557 | 288 / 576 | 112 / 823 | 97,454 | 146 / 11 / 87,582 / 8,827 / 638 |
| load | 11 | 3696 | 2 | 235,728 | 140,612 | 135,800 / 136,742 | 119,562 / 118,596 | 1,134 / 1,718 | 824 / 701 | 288 / 576 | 112 / 875 | 97,570 | 146 / 10 / 87,684 / 8,827 / 653 |
| load | 12 | 4036 | 3 | 244,886 | 149,878 | 144,787 / 146,037 | 128,271 / 127,619 | 1,168 / 1,761 | 840 / 698 | 288 / 576 | 112 / 806 | 97,691 | 146 / 16 / 87,782 / 8,827 / 670 |
| load | 13 | 4210 | 5 | 259,996 | 165,389 | 161,009 / 163,004 | 144,247 / 144,318 | 495 / 489 | 660 / 528 | 288 / 576 | 112 / 792 | 97,432 | 146 / 6 / 87,836 / 8,827 / 367 |
| stopped | 14 | 4260 | 3 | 158,473 | 64,218 | 59,834 / 61,836 | 46,625 / 46,673 | 317 / 498 | 612 / 520 | 288 / 576 | 112 / 788 | 97,310 | 146 / 3 / 87,836 / 8,827 / 248 |
| idle | 15 | 4573 | 0 | 158,300 | 63,965 | 59,661 / 61,595 | 46,450 / 46,430 | 317 / 486 | 612 / 524 | 288 / 576 | 112 / 784 | 97,310 | 146 / 3 / 87,836 / 8,827 / 248 |
| end | 16 | 4587 | 4 | 158,160 | 63,864 | 59,529 / 61,501 | 46,320 / 46,338 | 317 / 487 | 604 / 524 | 288 / 576 | 112 / 776 | 97,310 | 146 / 3 / 87,836 / 8,827 / 248 |
| dropped | 17 | 4603 | 3 | 24,055 | 17,262 | 12,925 / 14,927 | 3,631 / 3,679 | 318 / 459 | 608 / 516 | 288 / 576 | 112 / 784 | 9,804 | 146 / 3 / 576 / 8,827 / 248 |

**`steer10peakwebrsv32wmstrict`/run1** (census / kernel)

| tag | n | up s | Δt s | census excl. | kernel sum | slab | recl. slab | page tables | kernel stacks | percpu | vmalloc other | census outside kernel classes | net / pipe / bdev / boot / other |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| boot | 0 | 5 | 4 | 17,822 | 12,721 | 7,865 / 9,686 | 2,941 / 2,935 | 731 / 1,029 | 756 / 665 | 264 / 552 | 112 / 789 | 8,094 | 145 / 3 / 1,209 / 6,118 / 373 |
| load | 1 | 149 | 3 | 85,488 | 78,514 | 69,374 / 72,121 | 47,424 / 48,211 | 2,741 / 3,065 | 2,036 / 2,020 | 264 / 552 | 112 / 756 | 10,961 | 2,481 / 2 / 1,726 / 6,118 / 388 |
| load | 2 | 319 | 1 | 73,978 | 62,752 | 57,296 / 56,286 | 35,382 / 32,704 | 2,756 / 3,098 | 2,128 / 2,064 | 264 / 552 | 112 / 752 | 11,422 | 3,089 / 5 / 1,566 / 6,118 / 398 |
| load | 3 | 495 | 2 | 87,876 | 79,890 | 71,347 / 73,480 | 48,989 / 49,267 | 2,758 / 3,074 | 2,088 / 1,993 | 264 / 552 | 112 / 791 | 11,307 | 2,977 / 4 / 1,566 / 6,118 / 396 |
| load | 4 | 667 | 1 | 73,367 | 65,251 | 56,783 / 58,858 | 34,436 / 34,696 | 2,772 / 3,081 | 2,072 / 1,992 | 264 / 552 | 112 / 768 | 11,364 | 3,033 / 2 / 1,566 / 6,118 / 399 |
| load | 5 | 845 | 3 | 89,678 | 81,496 | 73,116 / 75,098 | 50,664 / 50,803 | 2,779 / 3,086 | 2,056 / 1,992 | 264 / 552 | 112 / 768 | 11,351 | 3,025 / 2 / 1,566 / 6,118 / 394 |
| load | 6 | 1018 | 1 | 75,305 | 67,188 | 58,316 / 60,633 | 35,441 / 35,910 | 2,865 / 3,171 | 2,148 / 2,056 | 264 / 552 | 112 / 776 | 11,600 | 3,129 / 3 / 1,704 / 6,118 / 400 |
| load | 7 | 1183 | 3 | 91,100 | 82,792 | 74,489 / 76,393 | 51,559 / 51,632 | 2,851 / 3,163 | 2,004 / 1,932 | 264 / 552 | 112 / 752 | 11,380 | 2,905 / 4 / 1,704 / 6,118 / 403 |
| load | 8 | 1359 | 0 | 75,162 | 66,880 | 58,291 / 60,338 | 35,373 / 35,573 | 2,860 / 3,174 | 2,120 / 2,048 | 264 / 552 | 112 / 768 | 11,515 | 3,049 / 2 / 1,704 / 6,118 / 396 |
| load | 9 | 1516 | 5 | 90,907 | 82,318 | 74,071 / 75,824 | 51,152 / 51,062 | 2,862 / 3,178 | 2,076 / 1,992 | 264 / 552 | 112 / 772 | 11,522 | 3,049 / 3 / 1,704 / 6,118 / 402 |
| load | 10 | 1691 | 2 | 75,213 | 66,859 | 58,403 / 60,345 | 35,453 / 35,548 | 2,863 / 3,174 | 2,084 / 2,000 | 264 / 552 | 112 / 788 | 11,487 | 3,017 / 4 / 1,704 / 6,118 / 398 |
| load | 11 | 1848 | 1 | 94,048 | 84,389 | 75,411 / 77,287 | 52,239 / 52,261 | 3,010 / 3,302 | 2,620 / 2,464 | 264 / 552 | 112 / 784 | 12,631 | 4,161 / 2 / 1,704 / 6,118 / 400 |
| load | 12 | 2026 | 0 | 78,259 | 69,981 | 61,467 / 63,441 | 38,304 / 38,430 | 2,935 / 3,244 | 2,024 / 1,972 | 264 / 552 | 112 / 772 | 11,457 | 2,945 / 3 / 1,744 / 6,118 / 401 |
| load | 13 | 2185 | 2 | 91,941 | 83,412 | 74,957 / 76,856 | 51,766 / 51,818 | 2,936 / 3,228 | 2,068 / 1,996 | 264 / 552 | 112 / 780 | 11,604 | 3,089 / 7 / 1,744 / 6,118 / 400 |
| load | 14 | 2363 | 3 | 77,314 | 69,487 | 60,474 / 62,871 | 37,221 / 37,771 | 3,008 / 3,288 | 2,044 / 2,008 | 264 / 552 | 112 / 768 | 11,412 | 2,905 / 2 / 1,744 / 6,118 / 397 |
| load | 15 | 2523 | 4 | 91,189 | 83,321 | 74,286 / 76,749 | 51,007 / 51,623 | 2,997 / 3,276 | 2,056 / 1,984 | 264 / 552 | 112 / 760 | 11,474 | 2,961 / 7 / 1,744 / 6,118 / 398 |
| load | 16 | 2702 | 4 | 71,844 | 67,453 | 60,085 / 63,047 | 36,918 / 38,039 | 1,059 / 2,362 | 984 / 700 | 264 / 552 | 112 / 792 | 9,340 | 905 / 3 / 1,744 / 6,118 / 324 |
| load | 17 | 2861 | 4 | 87,606 | 79,327 | 70,820 / 72,812 | 47,521 / 47,666 | 2,879 / 3,187 | 2,068 / 2,004 | 264 / 552 | 112 / 772 | 11,463 | 2,945 / 5 / 1,744 / 6,118 / 405 |
| load | 18 | 3050 | 2 | 80,131 | 72,013 | 63,253 / 65,499 | 39,978 / 40,377 | 2,882 / 3,182 | 2,088 / 2,008 | 264 / 552 | 112 / 772 | 11,532 | 3,017 / 6 / 1,744 / 6,118 / 401 |
| load | 19 | 3224 | 0 | 90,248 | 81,989 | 73,270 / 75,469 | 49,995 / 50,331 | 2,889 / 3,200 | 2,088 / 2,008 | 264 / 552 | 112 / 760 | 11,625 | 3,105 / 9 / 1,744 / 6,118 / 403 |
| load | 20 | 3416 | 5 | 81,125 | 72,536 | 64,121 / 66,009 | 40,842 / 40,883 | 2,889 / 3,195 | 2,080 / 2,020 | 264 / 552 | 112 / 760 | 11,659 | 3,137 / 5 / 1,744 / 6,118 / 409 |
| load | 21 | 3591 | 1 | 85,564 | 80,168 | 73,673 / 75,725 | 50,434 / 50,639 | 1,889 / 2,399 | 792 / 708 | 264 / 552 | 112 / 784 | 8,834 | 337 / 4 / 1,744 / 6,118 / 385 |
| load | 22 | 3767 | 2 | 84,692 | 76,434 | 67,846 / 69,884 | 44,553 / 44,744 | 2,942 / 3,254 | 2,052 / 1,972 | 264 / 552 | 112 / 772 | 11,476 | 2,961 / 3 / 1,744 / 6,118 / 404 |
| load | 23 | 3948 | 0 | 78,699 | 70,088 | 61,591 / 63,490 | 38,314 / 38,366 | 2,955 / 3,266 | 2,096 / 2,012 | 264 / 552 | 112 / 768 | 11,681 | 3,169 / 4 / 1,744 / 6,118 / 400 |
| load | 24 | 4147 | 2 | 86,243 | 77,910 | 69,304 / 71,354 | 45,978 / 46,180 | 2,948 / 3,256 | 2,060 / 1,984 | 264 / 552 | 112 / 764 | 11,555 | 3,033 / 4 / 1,744 / 6,118 / 410 |
| stopped | 25 | 4213 | 2 | 36,122 | 30,541 | 26,318 / 28,218 | 11,740 / 11,792 | 302 / 459 | 616 / 524 | 264 / 552 | 112 / 788 | 8,510 | 145 / 3 / 1,744 / 6,118 / 254 |
| idle | 26 | 4337 | 5 | 35,586 | 30,007 | 25,783 / 27,707 | 11,626 / 11,702 | 301 / 436 | 616 / 520 | 264 / 552 | 112 / 792 | 8,510 | 145 / 3 / 1,744 / 6,118 / 254 |
| idle | 27 | 4460 | 2 | 35,591 | 29,999 | 25,789 / 27,697 | 11,624 / 11,676 | 300 / 438 | 616 / 520 | 264 / 552 | 112 / 792 | 8,510 | 145 / 3 / 1,744 / 6,118 / 254 |
| idle | 28 | 4517 | 4 | 35,531 | 22,542 | 25,735 / 20,249 | 11,562 / 6,028 | 298 / 461 | 612 / 518 | 264 / 552 | 112 / 762 | 8,510 | 145 / 3 / 1,744 / 6,118 / 254 |
| end | 29 | 4520 | 1 | 35,534 | 22,542 | 25,735 / 20,249 | 11,562 / 6,028 | 301 / 461 | 612 / 518 | 264 / 552 | 112 / 762 | 8,510 | 145 / 3 / 1,744 / 6,118 / 254 |
| dropped | 30 | 4527 | 4 | 24,684 | 22,542 | 16,304 / 20,249 | 4,090 / 6,028 | 300 / 461 | 612 / 518 | 264 / 552 | 112 / 762 | 7,092 | 145 / 3 / 576 / 6,118 / 246 |

**`steer10peakbuildrsv32wmstrict`/run1** (census / kernel)

| tag | n | up s | Δt s | census excl. | kernel sum | slab | recl. slab | page tables | kernel stacks | percpu | vmalloc other | census outside kernel classes | net / pipe / bdev / boot / other |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| boot | 0 | 5 | 4 | 18,053 | 12,866 | 8,019 / 9,886 | 2,955 / 2,985 | 773 / 998 | 752 / 656 | 264 / 552 | 112 / 774 | 8,133 | 146 / 3 / 1,212 / 6,127 / 399 |
| load | 1 | 127 | 1 | 150,027 | 131,125 | 116,471 / 127,250 | 103,487 / 112,271 | 1,206 / 1,772 | 820 / 759 | 264 / 552 | 112 / 792 | 31,154 | 146 / 15 / 23,966 / 6,127 / 654 |
| load | 2 | 274 | 0 | 158,827 | 126,001 | 124,891 / 122,232 | 111,426 / 106,924 | 1,091 / 1,633 | 856 / 763 | 264 / 552 | 112 / 821 | 31,613 | 146 / 11 / 24,442 / 6,127 / 641 |
| load | 3 | 425 | 2 | 162,888 | 137,131 | 128,334 / 133,536 | 114,312 / 117,642 | 1,257 / 1,519 | 828 / 717 | 264 / 552 | 112 / 807 | 32,093 | 146 / 10 / 24,801 / 6,127 / 763 |
| load | 4 | 577 | 2 | 166,001 | 137,124 | 131,234 / 133,492 | 116,969 / 117,335 | 1,139 / 1,548 | 828 / 726 | 264 / 552 | 112 / 806 | 32,424 | 146 / 10 / 25,227 / 6,127 / 668 |
| load | 5 | 727 | 1 | 176,116 | 143,206 | 140,893 / 139,566 | 126,246 / 123,064 | 1,127 / 1,508 | 836 / 732 | 264 / 552 | 112 / 848 | 32,884 | 146 / 11 / 25,681 / 6,127 / 673 |
| load | 6 | 884 | 0 | 167,975 | 113,808 | 133,877 / 111,199 | 118,931 / 95,046 | 513 / 697 | 720 / 568 | 264 / 552 | 112 / 792 | 32,489 | 146 / 8 / 25,540 / 6,127 / 422 |
| load | 7 | 1034 | 1 | 159,106 | 119,461 | 117,336 / 115,546 | 102,781 / 99,069 | 1,117 / 1,839 | 772 / 748 | 264 / 552 | 112 / 776 | 39,505 | 146 / 8 / 32,289 / 6,127 / 689 |
| load | 8 | 1185 | 1 | 175,726 | 138,691 | 126,547 / 135,008 | 111,632 / 118,085 | 1,178 / 1,607 | 836 / 747 | 264 / 552 | 112 / 777 | 46,789 | 146 / 17 / 39,603 / 6,127 / 646 |
| load | 9 | 1335 | 3 | 180,522 | 133,210 | 128,835 / 129,571 | 113,967 / 112,864 | 1,080 / 1,563 | 820 / 715 | 264 / 552 | 112 / 809 | 49,411 | 146 / 13 / 42,235 / 6,127 / 640 |
| load | 10 | 1488 | 1 | 193,108 | 140,057 | 135,444 / 136,195 | 120,465 / 119,335 | 1,182 / 1,823 | 888 / 734 | 264 / 552 | 112 / 753 | 55,218 | 146 / 10 / 47,998 / 6,127 / 687 |
| load | 11 | 1647 | 1 | 200,796 | 144,414 | 139,768 / 140,716 | 124,673 / 123,794 | 1,142 / 1,675 | 836 / 752 | 264 / 552 | 112 / 719 | 58,674 | 146 / 14 / 51,463 / 6,127 / 674 |
| load | 12 | 1806 | 0 | 202,466 | 146,155 | 141,981 / 142,734 | 126,699 / 125,636 | 932 / 1,414 | 768 / 664 | 264 / 552 | 112 / 791 | 58,409 | 146 / 15 / 51,187 / 6,127 / 684 |
| load | 13 | 1956 | 4 | 185,517 | 123,647 | 121,857 / 119,961 | 107,425 / 103,699 | 1,085 / 1,562 | 828 / 706 | 264 / 552 | 112 / 866 | 61,371 | 146 / 13 / 54,170 / 6,127 / 665 |
| load | 14 | 2110 | 3 | 195,541 | 129,825 | 129,995 / 126,167 | 115,198 / 109,632 | 1,228 / 1,578 | 796 / 707 | 264 / 552 | 112 / 821 | 63,146 | 146 / 14 / 55,906 / 6,127 / 703 |
| load | 15 | 2263 | 1 | 199,301 | 134,266 | 133,243 / 130,642 | 118,351 / 113,957 | 1,009 / 1,508 | 776 / 754 | 264 / 552 | 112 / 810 | 63,897 | 146 / 11 / 56,724 / 6,127 / 639 |
| load | 16 | 2416 | 5 | 202,849 | 138,558 | 134,133 / 134,742 | 119,178 / 117,943 | 1,179 / 1,708 | 872 / 733 | 264 / 552 | 112 / 823 | 66,289 | 146 / 10 / 59,083 / 6,127 / 673 |
| load | 17 | 2571 | 2 | 207,876 | 147,394 | 138,100 / 143,490 | 122,933 / 126,405 | 1,202 / 1,804 | 852 / 745 | 264 / 552 | 112 / 803 | 67,346 | 146 / 22 / 60,137 / 6,127 / 664 |
| load | 18 | 2725 | 5 | 213,946 | 150,183 | 141,899 / 146,523 | 126,743 / 129,548 | 1,119 / 1,628 | 780 / 702 | 264 / 552 | 112 / 778 | 69,772 | 146 / 24 / 62,527 / 6,127 / 698 |
| load | 19 | 2882 | 1 | 201,006 | 128,921 | 128,099 / 126,270 | 113,351 / 109,510 | 593 / 751 | 692 / 590 | 264 / 552 | 112 / 758 | 71,246 | 146 / 9 / 64,242 / 6,127 / 472 |
| load | 20 | 3024 | 1 | 203,553 | 138,468 | 129,787 / 134,685 | 114,996 / 117,971 | 1,150 / 1,695 | 836 / 731 | 264 / 552 | 112 / 805 | 71,404 | 146 / 18 / 64,141 / 6,127 / 722 |
| load | 21 | 3177 | 5 | 207,371 | 134,689 | 131,126 / 130,984 | 116,294 / 114,315 | 1,190 / 1,629 | 824 / 744 | 264 / 552 | 112 / 780 | 73,855 | 146 / 14 / 66,667 / 6,127 / 651 |
| load | 22 | 3330 | 2 | 210,418 | 140,769 | 132,571 / 137,110 | 117,664 / 120,288 | 1,118 / 1,607 | 848 / 720 | 264 / 552 | 112 / 780 | 75,505 | 146 / 14 / 68,298 / 6,127 / 670 |
| load | 23 | 3483 | 4 | 213,186 | 144,183 | 134,601 / 140,490 | 119,654 / 123,657 | 1,122 / 1,625 | 808 / 712 | 264 / 552 | 112 / 804 | 76,279 | 146 / 14 / 69,059 / 6,127 / 683 |
| load | 24 | 3642 | 0 | 215,312 | 145,946 | 136,396 / 142,054 | 121,319 / 125,028 | 1,189 / 1,792 | 876 / 760 | 264 / 552 | 112 / 788 | 76,475 | 146 / 13 / 69,300 / 6,127 / 639 |
| load | 25 | 3797 | 1 | 218,367 | 143,313 | 139,385 / 139,617 | 124,276 / 122,669 | 1,135 / 1,636 | 816 / 752 | 264 / 552 | 112 / 756 | 76,655 | 146 / 22 / 69,438 / 6,127 / 672 |
| load | 26 | 3956 | 5 | 219,301 | 145,598 | 140,172 / 141,831 | 125,090 / 124,741 | 1,239 / 1,703 | 832 / 736 | 264 / 552 | 112 / 776 | 76,682 | 146 / 9 / 69,450 / 6,127 / 700 |
| load | 27 | 4111 | 4 | 221,290 | 147,082 | 142,616 / 143,558 | 127,367 / 126,416 | 964 / 1,504 | 752 / 680 | 264 / 552 | 112 / 788 | 76,582 | 146 / 16 / 69,489 / 6,127 / 554 |
| load | 28 | 4208 | 1 | 214,498 | 142,819 | 138,622 / 140,494 | 123,461 / 123,482 | 627 / 461 | 732 / 520 | 264 / 552 | 112 / 792 | 74,141 | 146 / 11 / 67,195 / 6,127 / 412 |
| stopped | 29 | 4241 | 5 | 137,274 | 66,298 | 62,017 / 63,960 | 50,040 / 50,126 | 312 / 474 | 616 / 528 | 264 / 552 | 112 / 784 | 73,953 | 146 / 4 / 67,183 / 6,127 / 243 |
| idle | 30 | 4370 | 5 | 137,230 | 66,233 | 61,973 / 63,894 | 49,976 / 50,040 | 315 / 475 | 616 / 528 | 264 / 552 | 112 / 784 | 73,950 | 146 / 2 / 67,183 / 6,127 / 242 |
| idle | 31 | 4500 | 4 | 137,113 | 66,165 | 61,862 / 63,833 | 49,867 / 49,981 | 312 / 472 | 612 / 524 | 264 / 552 | 112 / 784 | 73,951 | 146 / 3 / 67,183 / 6,127 / 242 |
| idle | 32 | 4550 | 5 | 136,854 | 65,855 | 61,605 / 63,523 | 49,610 / 49,671 | 311 / 472 | 612 / 524 | 264 / 552 | 112 / 784 | 73,950 | 146 / 2 / 67,183 / 6,127 / 242 |
| end | 33 | 4560 | 4 | 136,848 | 65,846 | 61,597 / 63,514 | 49,602 / 49,662 | 312 / 472 | 612 / 524 | 264 / 552 | 112 / 784 | 73,951 | 146 / 3 / 67,183 / 6,127 / 242 |
| dropped | 34 | 4573 | 0 | 22,698 | 18,490 | 14,300 / 16,209 | 4,378 / 4,438 | 312 / 429 | 612 / 512 | 264 / 552 | 112 / 788 | 7,098 | 146 / 3 / 576 / 6,127 / 242 |

### §5 Census series (pages excl. observer; top classes)

**`basepeakweb`/run1**

| n | tag | up s | nm pages | nm blocks | regions | movable pages | read s | Anon / Cached / Free MB | top classes |
|---|---|---|---|---|---|---|---|---|---|
| 0 | boot | 5 | 17,885 | 144 | 2 | 29,704 | 1.4 | 31 / 76 / 7535 | boot-static 6,171, slab-unreclaimable 4,911, slab-reclaimable 2,983 |
| 1 | load | 150 | 83,852 | 282 | 7 | 1,544,100 | 49.5 | 2980 / 3618 / 761 | slab-reclaimable 45,129, slab-unreclaimable 21,466, boot-static 6,171 |
| 2 | load | 322 | 88,550 | 297 | 7 | 1,826,794 | 58.1 | 2984 / 1321 / 3116 | slab-reclaimable 51,006, slab-unreclaimable 22,762, boot-static 6,171 |
| 3 | load | 502 | 83,702 | 306 | 7 | 1,642,917 | 52.0 | 2993 / 3985 / 371 | slab-reclaimable 47,091, slab-unreclaimable 22,097, boot-static 6,171 |
| 4 | load | 676 | 84,507 | 308 | 7 | 1,612,082 | 51.7 | 2996 / 1410 / 3007 | slab-reclaimable 47,165, slab-unreclaimable 22,719, boot-static 6,171 |
| 5 | load | 849 | 85,534 | 318 | 7 | 1,688,660 | 55.5 | 2998 / 4235 / 123 | slab-reclaimable 48,391, slab-unreclaimable 22,430, boot-static 6,171 |
| 6 | load | 1027 | 77,523 | 318 | 8 | 1,181,941 | 34.2 | 2986 / 1681 / 2742 | slab-reclaimable 39,386, slab-unreclaimable 23,171, boot-static 6,171 |
| 7 | load | 1183 | 86,295 | 324 | 7 | 1,716,940 | 54.4 | 2998 / 4213 / 148 | slab-reclaimable 48,854, slab-unreclaimable 22,968, boot-static 6,171 |
| 8 | load | 1359 | 76,420 | 329 | 7 | 1,160,748 | 35.1 | 3004 / 1624 / 2787 | slab-reclaimable 38,602, slab-unreclaimable 23,065, boot-static 6,171 |
| 9 | load | 1516 | 86,622 | 340 | 7 | 1,712,693 | 55.6 | 2999 / 4241 / 111 | slab-reclaimable 49,115, slab-unreclaimable 22,876, boot-static 6,171 |
| 10 | load | 1693 | 75,476 | 344 | 7 | 1,120,775 | 34.0 | 3008 / 1595 / 2813 | slab-reclaimable 37,346, slab-unreclaimable 23,029, boot-static 6,171 |
| 11 | load | 1849 | 89,593 | 341 | 7 | 1,748,948 | 58.0 | 2984 / 4253 / 116 | slab-reclaimable 50,674, slab-unreclaimable 22,852, boot-static 6,171 |
| 12 | load | 2030 | 75,775 | 348 | 7 | 1,167,248 | 35.0 | 3000 / 1878 / 2520 | slab-reclaimable 37,703, slab-unreclaimable 23,123, boot-static 6,171 |
| 13 | load | 2186 | 89,221 | 360 | 7 | 1,755,438 | 54.8 | 2997 / 4212 / 145 | slab-reclaimable 51,078, slab-unreclaimable 23,077, boot-static 6,171 |
| 14 | load | 2363 | 75,638 | 354 | 7 | 1,168,085 | 35.0 | 3006 / 1823 / 2577 | slab-reclaimable 37,626, slab-unreclaimable 23,112, boot-static 6,171 |
| 15 | load | 2520 | 88,767 | 358 | 7 | 1,750,140 | 56.2 | 3016 / 4187 / 153 | slab-reclaimable 50,685, slab-unreclaimable 23,182, boot-static 6,171 |
| 16 | load | 2698 | 75,780 | 360 | 7 | 1,172,928 | 35.4 | 3029 / 1916 / 2446 | slab-reclaimable 37,777, slab-unreclaimable 23,221, boot-static 6,171 |
| 17 | load | 2855 | 92,007 | 365 | 7 | 1,822,751 | 61.6 | 2989 / 4266 / 96 | slab-reclaimable 52,608, slab-unreclaimable 23,346, boot-static 6,171 |
| 18 | load | 3039 | 78,483 | 368 | 7 | 1,254,685 | 38.4 | 2993 / 2203 / 2210 | slab-reclaimable 39,981, slab-unreclaimable 23,403, boot-static 6,171 |
| 19 | load | 3199 | 91,910 | 366 | 7 | 1,822,210 | 60.8 | 2990 / 4247 / 112 | slab-reclaimable 52,785, slab-unreclaimable 23,443, boot-static 6,171 |
| 20 | load | 3382 | 78,211 | 369 | 7 | 1,287,872 | 40.1 | 2992 / 2446 / 1914 | slab-reclaimable 40,044, slab-unreclaimable 23,351, boot-static 6,171 |
| 21 | load | 3544 | 92,772 | 372 | 7 | 1,857,181 | 59.7 | 2997 / 4213 / 143 | slab-reclaimable 53,202, slab-unreclaimable 23,351, boot-static 6,171 |
| 22 | load | 3726 | 79,117 | 373 | 8 | 1,320,455 | 41.1 | 2991 / 2561 / 1810 | slab-reclaimable 40,884, slab-unreclaimable 23,393, boot-static 6,171 |
| 23 | load | 3889 | 92,873 | 376 | 8 | 1,861,924 | 59.5 | 2998 / 4231 / 117 | slab-reclaimable 53,465, slab-unreclaimable 23,405, boot-static 6,171 |
| 24 | load | 4071 | 78,410 | 374 | 8 | 1,348,500 | 41.8 | 3014 / 2806 / 1534 | slab-reclaimable 40,823, slab-unreclaimable 23,361, boot-static 6,171 |
| 25 | load | 4208 | 90,676 | 374 | 8 | 1,854,534 | 32.8 | 25 / 4265 / 3050 | slab-reclaimable 53,174, slab-unreclaimable 23,401, boot-static 6,171 |
| 26 | stopped | 4246 | 32,598 | 358 | 8 | 83,133 | 2.0 | 25 / 4265 / 3050 | slab-unreclaimable 14,434, slab-reclaimable 10,286, boot-static 6,171 |
| 27 | idle | 4369 | 32,066 | 357 | 8 | 83,225 | 2.0 | 25 / 274 / 7271 | slab-unreclaimable 14,002, slab-reclaimable 10,186, boot-static 6,171 |
| 28 | idle | 4492 | 32,059 | 357 | 8 | 83,101 | 1.9 | 31 / 274 / 7296 | slab-unreclaimable 13,994, slab-reclaimable 10,186, boot-static 6,171 |
| 29 | idle | 4549 | 31,990 | 357 | 8 | 83,157 | 1.9 | 32 / 274 / 7268 | slab-unreclaimable 13,990, slab-reclaimable 10,120, boot-static 6,171 |
| 30 | end | 4552 | 31,996 | 357 | 8 | 83,118 | 1.9 | 32 / 274 / 7268 | slab-unreclaimable 13,998, slab-reclaimable 10,120, boot-static 6,171 |
| 31 | dropped | 4558 | 24,729 | 303 | 8 | 17,321 | 1.2 | 32 / 274 / 7268 | slab-unreclaimable 12,159, boot-static 6,171, slab-reclaimable 4,122 |

**`basepeakkv`/run1**

| n | tag | up s | nm pages | nm blocks | regions | movable pages | read s | Anon / Cached / Free MB | top classes |
|---|---|---|---|---|---|---|---|---|---|
| 0 | boot | 5 | 17,976 | 144 | 2 | 29,386 | 1.3 | 30 / 76 / 7525 | boot-static 6,165, slab-unreclaimable 4,975, slab-reclaimable 2,993 |
| 1 | load | 129 | 24,245 | 184 | 2 | 1,111,383 | 36.9 | 4243 / 96 / 3305 | slab-unreclaimable 7,546, boot-static 6,165, slab-reclaimable 3,647 |
| 2 | load | 289 | 24,343 | 184 | 2 | 1,111,475 | 39.8 | 4237 / 98 / 3289 | slab-unreclaimable 7,571, boot-static 6,165, slab-reclaimable 3,703 |
| 3 | load | 451 | 24,322 | 184 | 2 | 1,111,513 | 43.8 | 4243 / 97 / 3303 | slab-unreclaimable 7,576, boot-static 6,165, slab-reclaimable 3,737 |
| 4 | load | 618 | 24,615 | 189 | 2 | 1,108,489 | 42.4 | 4256 / 98 / 3275 | slab-unreclaimable 7,831, boot-static 6,165, slab-reclaimable 3,745 |
| 5 | load | 784 | 24,441 | 184 | 2 | 1,109,652 | 38.4 | 4256 / 97 / 3283 | slab-unreclaimable 7,834, boot-static 6,165, slab-reclaimable 3,769 |
| 6 | load | 945 | 24,829 | 184 | 2 | 1,109,473 | 41.5 | 4243 / 96 / 3305 | slab-unreclaimable 7,829, boot-static 6,165, slab-reclaimable 3,845 |
| 7 | load | 1109 | 24,850 | 184 | 2 | 1,109,727 | 43.0 | 4256 / 98 / 3287 | slab-unreclaimable 7,839, boot-static 6,165, slab-reclaimable 3,849 |
| 8 | load | 1274 | 24,826 | 187 | 2 | 1,109,313 | 40.1 | 4243 / 97 / 3301 | slab-unreclaimable 7,846, boot-static 6,165, slab-reclaimable 3,851 |
| 9 | load | 1436 | 24,771 | 187 | 2 | 1,109,703 | 44.6 | 4236 / 98 / 3283 | slab-unreclaimable 7,852, boot-static 6,165, slab-reclaimable 3,858 |
| 10 | load | 1603 | 24,895 | 187 | 2 | 1,109,364 | 39.6 | 4243 / 98 / 3295 | slab-unreclaimable 7,846, boot-static 6,165, slab-reclaimable 3,862 |
| 11 | load | 1766 | 24,654 | 187 | 2 | 1,109,596 | 38.5 | 4243 / 97 / 3302 | slab-unreclaimable 7,845, boot-static 6,165, slab-reclaimable 3,862 |
| 12 | load | 1927 | 24,722 | 185 | 2 | 1,108,428 | 38.2 | 4243 / 97 / 3303 | slab-unreclaimable 7,841, boot-static 6,165, slab-reclaimable 3,869 |
| 13 | load | 2088 | 24,816 | 185 | 2 | 1,108,699 | 43.0 | 4237 / 98 / 3288 | slab-unreclaimable 7,843, boot-static 6,165, slab-reclaimable 3,873 |
| 14 | load | 2253 | 24,877 | 185 | 2 | 1,108,543 | 43.8 | 4243 / 96 / 3295 | slab-unreclaimable 7,843, boot-static 6,165, slab-reclaimable 3,880 |
| 15 | load | 2419 | 24,849 | 194 | 2 | 1,107,655 | 47.6 | 4243 / 96 / 3280 | slab-unreclaimable 7,853, boot-static 6,165, slab-reclaimable 3,881 |
| 16 | load | 2589 | 25,044 | 192 | 2 | 1,108,816 | 41.8 | 4237 / 98 / 3289 | slab-unreclaimable 7,851, boot-static 6,165, slab-reclaimable 3,883 |
| 17 | load | 2754 | 25,705 | 192 | 2 | 1,156,883 | 42.0 | 4243 / 284 / 3113 | slab-unreclaimable 7,934, boot-static 6,165, slab-reclaimable 4,469 |
| 18 | load | 2919 | 25,507 | 192 | 2 | 1,156,799 | 39.1 | 4243 / 283 / 3112 | slab-unreclaimable 7,932, boot-static 6,165, slab-reclaimable 4,487 |
| 19 | load | 3081 | 25,507 | 192 | 3 | 1,156,933 | 35.8 | 4244 / 284 / 3103 | slab-unreclaimable 7,920, boot-static 6,165, slab-reclaimable 4,487 |
| 20 | load | 3239 | 25,558 | 192 | 3 | 1,156,852 | 41.1 | 4237 / 285 / 3115 | slab-unreclaimable 7,936, boot-static 6,165, slab-reclaimable 4,493 |
| 21 | load | 3403 | 25,682 | 192 | 3 | 1,156,931 | 40.5 | 4244 / 285 / 3113 | slab-unreclaimable 7,934, boot-static 6,165, slab-reclaimable 4,496 |
| 22 | load | 3566 | 25,426 | 192 | 3 | 1,156,881 | 41.5 | 4244 / 284 / 3114 | slab-unreclaimable 7,935, boot-static 6,165, slab-reclaimable 4,494 |
| 23 | load | 3730 | 25,569 | 192 | 3 | 1,156,944 | 36.6 | 4243 / 284 / 3111 | slab-unreclaimable 7,959, boot-static 6,165, slab-reclaimable 4,491 |
| 24 | load | 3889 | 25,615 | 192 | 3 | 1,156,878 | 38.3 | 4243 / 284 / 3111 | slab-unreclaimable 7,965, boot-static 6,165, slab-reclaimable 4,493 |
| 25 | load | 4051 | 25,521 | 192 | 3 | 1,156,972 | 39.9 | 4237 / 286 / 3103 | slab-unreclaimable 7,959, boot-static 6,165, slab-reclaimable 4,494 |
| 26 | load | 4208 | 23,661 | 188 | 2 | 1,095,990 | 20.4 | 4005 / 281 / 3382 | slab-unreclaimable 7,223, boot-static 6,165, slab-reclaimable 4,493 |
| 27 | stopped | 4230 | 22,230 | 185 | 2 | 78,010 | 1.5 | 25 / 272 / 7341 | slab-unreclaimable 7,144, boot-static 6,165, slab-reclaimable 4,548 |
| 28 | idle | 4353 | 21,122 | 185 | 2 | 78,077 | 1.4 | 31 / 270 / 7373 | slab-unreclaimable 7,130, boot-static 6,165, slab-reclaimable 4,548 |
| 29 | idle | 4475 | 21,122 | 185 | 2 | 78,090 | 1.4 | 25 / 272 / 7381 | slab-unreclaimable 7,130, boot-static 6,165, slab-reclaimable 4,548 |
| 30 | idle | 4533 | 21,124 | 185 | 2 | 78,061 | 1.4 | 31 / 270 / 7373 | slab-unreclaimable 7,131, boot-static 6,165, slab-reclaimable 4,548 |
| 31 | end | 4535 | 21,127 | 185 | 2 | 78,088 | 1.4 | 31 / 270 / 7373 | slab-unreclaimable 7,135, boot-static 6,165, slab-reclaimable 4,548 |
| 32 | dropped | 4541 | 18,016 | 185 | 2 | 17,500 | 1.1 | 31 / 270 / 7373 | slab-unreclaimable 7,121, boot-static 6,165, slab-reclaimable 2,557 |

**`basepeakbuild`/run1**

| n | tag | up s | nm pages | nm blocks | regions | movable pages | read s | Anon / Cached / Free MB | top classes |
|---|---|---|---|---|---|---|---|---|---|
| 0 | boot | 5 | 17,851 | 146 | 2 | 29,582 | 1.3 | 30 / 76 / 7524 | boot-static 6,142, slab-unreclaimable 4,927, slab-reclaimable 2,981 |
| 1 | load | 128 | 149,087 | 577 | 8 | 971,528 | 25.2 | 578 / 4286 / 1876 | slab-reclaimable 101,979, bdev-cache 24,514, slab-unreclaimable 12,910 |
| 2 | load | 275 | 162,118 | 579 | 8 | 1,250,491 | 30.8 | 1040 / 2998 / 2734 | slab-reclaimable 108,876, bdev-cache 30,322, slab-unreclaimable 13,373 |
| 3 | load | 428 | 168,724 | 592 | 8 | 1,021,281 | 25.7 | 453 / 4624 / 1586 | slab-reclaimable 112,491, bdev-cache 33,029, slab-unreclaimable 13,729 |
| 4 | load | 576 | 169,307 | 596 | 8 | 1,370,574 | 34.0 | 477 / 4639 / 1510 | slab-reclaimable 117,825, bdev-cache 27,844, slab-unreclaimable 14,154 |
| 5 | load | 732 | 174,453 | 602 | 8 | 1,170,445 | 29.0 | 695 / 5388 / 554 | slab-reclaimable 122,561, bdev-cache 28,076, slab-unreclaimable 14,482 |
| 6 | load | 883 | 174,271 | 610 | 8 | 1,305,870 | 31.9 | 348 / 3426 / 2967 | slab-reclaimable 122,518, bdev-cache 27,513, slab-unreclaimable 15,103 |
| 7 | load | 1037 | 145,579 | 634 | 8 | 1,155,773 | 29.1 | 653 / 2820 / 3294 | slab-reclaimable 101,547, bdev-cache 20,242, slab-unreclaimable 14,511 |
| 8 | load | 1188 | 152,553 | 632 | 8 | 978,644 | 25.0 | 845 / 4462 / 1443 | slab-reclaimable 106,094, bdev-cache 22,465, slab-unreclaimable 14,652 |
| 9 | load | 1334 | 160,974 | 630 | 8 | 1,252,762 | 31.0 | 582 / 3282 / 2777 | slab-reclaimable 111,193, bdev-cache 25,591, slab-unreclaimable 14,851 |
| 10 | load | 1487 | 164,835 | 629 | 8 | 1,136,527 | 28.0 | 798 / 5049 / 730 | slab-reclaimable 116,904, bdev-cache 23,641, slab-unreclaimable 14,811 |
| 11 | load | 1637 | 177,360 | 628 | 8 | 1,484,118 | 36.4 | 793 / 5298 / 516 | slab-reclaimable 122,970, bdev-cache 30,000, slab-unreclaimable 15,020 |
| 12 | load | 1796 | 183,845 | 630 | 8 | 1,509,652 | 37.5 | 613 / 5403 / 656 | slab-reclaimable 126,882, bdev-cache 32,539, slab-unreclaimable 15,160 |
| 13 | load | 1956 | 151,949 | 653 | 8 | 995,720 | 26.5 | 628 / 4303 / 1581 | slab-reclaimable 104,587, bdev-cache 23,495, slab-unreclaimable 14,620 |
| 14 | load | 2104 | 160,501 | 648 | 8 | 1,230,125 | 31.6 | 410 / 3440 / 2682 | slab-reclaimable 109,561, bdev-cache 26,693, slab-unreclaimable 14,855 |
| 15 | load | 2257 | 169,691 | 647 | 8 | 1,081,226 | 28.7 | 514 / 4824 / 1035 | slab-reclaimable 115,394, bdev-cache 30,223, slab-unreclaimable 14,838 |
| 16 | load | 2408 | 172,741 | 646 | 8 | 1,325,534 | 33.1 | 664 / 5127 / 794 | slab-reclaimable 116,878, bdev-cache 31,658, slab-unreclaimable 14,946 |
| 17 | load | 2562 | 173,504 | 645 | 8 | 1,457,418 | 36.2 | 603 / 3983 / 1749 | slab-reclaimable 120,748, bdev-cache 28,189, slab-unreclaimable 15,116 |
| 18 | load | 2720 | 173,163 | 645 | 8 | 1,346,707 | 33.5 | 751 / 3928 / 1758 | slab-reclaimable 124,313, bdev-cache 23,966, slab-unreclaimable 15,206 |
| 19 | load | 2876 | 164,019 | 646 | 8 | 1,136,757 | 28.0 | 362 / 4944 / 1168 | slab-reclaimable 123,549, bdev-cache 16,332, slab-unreclaimable 15,233 |
| 20 | load | 3025 | 152,472 | 676 | 8 | 1,030,385 | 28.0 | 375 / 4435 / 1625 | slab-reclaimable 107,156, bdev-cache 21,188, slab-unreclaimable 14,765 |
| 21 | load | 3175 | 158,670 | 676 | 8 | 1,279,475 | 32.5 | 557 / 3165 / 2717 | slab-reclaimable 112,110, bdev-cache 22,203, slab-unreclaimable 14,987 |
| 22 | load | 3329 | 163,623 | 676 | 8 | 1,079,097 | 28.1 | 730 / 4713 / 1162 | slab-reclaimable 116,671, bdev-cache 22,715, slab-unreclaimable 15,015 |
| 23 | load | 3479 | 161,560 | 675 | 8 | 1,449,913 | 35.4 | 468 / 4684 / 1287 | slab-reclaimable 119,325, bdev-cache 17,655, slab-unreclaimable 15,156 |
| 24 | load | 3637 | 167,122 | 675 | 8 | 1,436,774 | 34.9 | 605 / 5052 / 733 | slab-reclaimable 123,960, bdev-cache 18,407, slab-unreclaimable 15,290 |
| 25 | load | 3793 | 171,680 | 674 | 8 | 1,231,928 | 30.9 | 352 / 5243 / 821 | slab-reclaimable 128,004, bdev-cache 19,494, slab-unreclaimable 15,217 |
| 26 | load | 3946 | 153,069 | 691 | 8 | 1,034,926 | 26.7 | 566 / 4365 / 1469 | slab-reclaimable 112,279, bdev-cache 16,872, slab-unreclaimable 14,756 |
| 27 | load | 4095 | 153,259 | 687 | 8 | 1,275,468 | 31.8 | 650 / 3870 / 1938 | slab-reclaimable 111,674, bdev-cache 17,332, slab-unreclaimable 14,843 |
| 28 | load | 4208 | 164,403 | 686 | 8 | 1,366,137 | 28.2 | 31 / 4808 / 1867 | slab-reclaimable 122,743, bdev-cache 17,821, slab-unreclaimable 15,068 |
| 29 | stopped | 4244 | 85,258 | 672 | 8 | 210,382 | 6.2 | 25 / 666 / 6297 | slab-reclaimable 47,494, bdev-cache 17,821, slab-unreclaimable 12,091 |
| 30 | idle | 4372 | 85,150 | 672 | 8 | 210,471 | 6.2 | 32 / 658 / 6328 | slab-reclaimable 47,394, bdev-cache 17,821, slab-unreclaimable 12,085 |
| 31 | idle | 4499 | 84,810 | 671 | 8 | 210,326 | 6.2 | 32 / 662 / 6329 | slab-reclaimable 47,065, bdev-cache 17,821, slab-unreclaimable 12,081 |
| 32 | idle | 4552 | 84,804 | 671 | 8 | 210,446 | 6.2 | 32 / 657 / 6336 | slab-reclaimable 47,064, bdev-cache 17,821, slab-unreclaimable 12,081 |
| 33 | end | 4559 | 84,810 | 671 | 8 | 210,346 | 6.2 | 32 / 661 / 6303 | slab-reclaimable 47,062, bdev-cache 17,821, slab-unreclaimable 12,081 |
| 34 | dropped | 4570 | 22,114 | 620 | 8 | 17,094 | 1.2 | 32 / 661 / 6303 | slab-unreclaimable 9,710, boot-static 6,142, slab-reclaimable 3,984 |

**`basepeakmix`/run1**

| n | tag | up s | nm pages | nm blocks | regions | movable pages | read s | Anon / Cached / Free MB | top classes |
|---|---|---|---|---|---|---|---|---|---|
| 0 | boot | 5 | 17,979 | 146 | 2 | 28,685 | 1.3 | 31 / 76 / 7508 | boot-static 6,106, slab-unreclaimable 5,021, slab-reclaimable 2,969 |
| 1 | load | 129 | 29,009 | 207 | 6 | 886,286 | 15.0 | 2152 / 2102 / 3208 | slab-unreclaimable 8,733, boot-static 6,106, slab-reclaimable 4,154 |
| 2 | load | 265 | 30,614 | 208 | 6 | 1,263,837 | 5.9 | 2400 / 2144 / 2978 | slab-unreclaimable 8,854, boot-static 6,106, pagetable 4,659 |
| 3 | load | 393 | 28,147 | 206 | 6 | 874,471 | 14.2 | 857 / 84 / 6521 | slab-unreclaimable 8,824, boot-static 6,106, slab-reclaimable 3,536 |
| 4 | load | 528 | 27,600 | 210 | 6 | 1,349,404 | 3.2 | 3332 / 2081 / 2157 | slab-unreclaimable 8,445, boot-static 6,106, pagetable 4,026 |
| 5 | load | 653 | 28,680 | 212 | 7 | 1,037,644 | 16.1 | 1183 / 2120 / 4143 | slab-unreclaimable 8,522, boot-static 6,106, slab-reclaimable 4,137 |
| 6 | load | 791 | 31,274 | 210 | 6 | 1,309,986 | 3.3 | 3325 / 1183 / 3047 | slab-unreclaimable 8,640, slab-reclaimable 6,820, boot-static 6,106 |
| 7 | load | 916 | 29,237 | 210 | 6 | 1,086,055 | 15.7 | 754 / 523 / 6136 | slab-unreclaimable 8,896, boot-static 6,106, slab-reclaimable 4,553 |
| 8 | load | 1053 | 30,517 | 209 | 6 | 1,294,186 | 3.5 | 3345 / 1117 / 3098 | slab-unreclaimable 8,539, slab-reclaimable 6,275, boot-static 6,106 |
| 9 | load | 1178 | 31,437 | 208 | 6 | 1,506,397 | 7.5 | 909 / 2095 / 4392 | slab-unreclaimable 8,882, boot-static 6,106, slab-reclaimable 5,828 |
| 10 | load | 1307 | 29,850 | 208 | 6 | 942,612 | 10.0 | 1664 / 1390 / 4433 | slab-unreclaimable 8,868, boot-static 6,106, slab-reclaimable 5,805 |
| 11 | load | 1439 | 28,722 | 209 | 6 | 1,431,138 | 3.4 | 3309 / 2086 / 2172 | slab-unreclaimable 8,516, boot-static 6,106, pagetable 4,474 |
| 12 | load | 1564 | 29,759 | 209 | 6 | 1,014,703 | 12.8 | 1645 / 2121 / 3684 | slab-unreclaimable 8,857, boot-static 6,106, slab-reclaimable 5,018 |
| 13 | load | 1698 | 29,999 | 211 | 6 | 1,435,630 | 3.4 | 1007 / 2128 / 4318 | slab-unreclaimable 8,656, boot-static 6,106, slab-reclaimable 4,832 |
| 14 | load | 1823 | 29,191 | 210 | 6 | 883,660 | 13.1 | 551 / 2075 / 4923 | slab-unreclaimable 8,620, boot-static 6,106, slab-reclaimable 4,471 |
| 15 | load | 1957 | 30,290 | 210 | 6 | 1,295,913 | 3.6 | 4129 / 925 / 2542 | slab-unreclaimable 8,631, boot-static 6,106, slab-reclaimable 5,536 |
| 16 | load | 2082 | 28,004 | 210 | 6 | 1,448,775 | 5.3 | 1311 / 2073 / 4152 | slab-unreclaimable 8,940, boot-static 6,106, kernel-stack 3,312 |
| 17 | load | 2209 | 30,083 | 209 | 6 | 730,671 | 9.1 | 1542 / 57 / 5909 | slab-unreclaimable 8,724, boot-static 6,106, slab-reclaimable 5,615 |
| 18 | load | 2340 | 28,387 | 210 | 6 | 1,367,955 | 3.3 | 3028 / 2107 / 2418 | slab-unreclaimable 8,347, boot-static 6,106, pagetable 4,398 |
| 19 | load | 2465 | 30,837 | 210 | 6 | 914,486 | 12.5 | 2326 / 958 / 4281 | slab-unreclaimable 8,989, boot-static 6,106, slab-reclaimable 5,488 |
| 20 | load | 2599 | 29,515 | 209 | 6 | 1,446,896 | 3.4 | 561 / 2137 / 4787 | slab-unreclaimable 8,629, boot-static 6,106, slab-reclaimable 4,640 |
| 21 | load | 2723 | 28,072 | 209 | 6 | 881,552 | 13.0 | 1348 / 315 / 5872 | slab-unreclaimable 8,777, boot-static 6,106, slab-reclaimable 3,787 |
| 22 | load | 2858 | 31,593 | 209 | 6 | 1,311,546 | 3.6 | 3721 / 2071 / 1725 | slab-unreclaimable 8,705, slab-reclaimable 6,441, boot-static 6,106 |
| 23 | load | 2983 | 30,132 | 209 | 6 | 1,006,382 | 3.3 | 1426 / 483 / 5606 | slab-unreclaimable 8,760, boot-static 6,106, slab-reclaimable 5,836 |
| 24 | load | 3108 | 30,792 | 207 | 6 | 991,037 | 15.8 | 1642 / 1312 / 4621 | slab-unreclaimable 8,971, boot-static 6,106, slab-reclaimable 5,882 |
| 25 | load | 3245 | 30,105 | 208 | 6 | 1,454,704 | 5.9 | 1824 / 2079 / 3701 | slab-unreclaimable 9,000, boot-static 6,106, pagetable 4,618 |
| 26 | load | 3372 | 28,561 | 207 | 6 | 990,289 | 14.8 | 1232 / 2123 / 4055 | slab-unreclaimable 8,736, boot-static 6,106, slab-reclaimable 3,745 |
| 27 | load | 3509 | 28,153 | 208 | 6 | 1,346,551 | 3.3 | 3329 / 262 / 3991 | slab-unreclaimable 8,662, boot-static 6,106, pagetable 4,181 |
| 28 | load | 3633 | 29,239 | 207 | 6 | 1,055,763 | 16.0 | 1947 / 2114 / 3449 | slab-unreclaimable 8,780, boot-static 6,106, slab-reclaimable 4,275 |
| 29 | load | 3771 | 31,315 | 207 | 6 | 771,176 | 3.3 | 2601 / 2088 / 2844 | slab-unreclaimable 8,725, slab-reclaimable 6,726, boot-static 6,106 |
| 30 | load | 3896 | 29,125 | 211 | 8 | 1,062,747 | 16.9 | 1207 / 2103 / 4139 | slab-unreclaimable 8,773, boot-static 6,105, slab-reclaimable 4,130 |
| 31 | load | 4034 | 28,844 | 210 | 7 | 1,353,134 | 3.6 | 3333 / 2104 / 2107 | slab-unreclaimable 8,923, boot-static 6,105, slab-reclaimable 3,843 |
| 32 | load | 4159 | 31,217 | 210 | 7 | 1,558,223 | 12.9 | 2918 / 2091 / 2455 | slab-unreclaimable 9,299, boot-static 6,105, slab-reclaimable 4,850 |
| 33 | load | 4207 | 29,969 | 210 | 6 | 1,470,522 | 3.1 | 3585 / 2065 / 1989 | slab-unreclaimable 9,522, boot-static 6,105, pagetable 4,306 |
| 34 | stopped | 4252 | 21,343 | 211 | 6 | 30,099 | 1.4 | 45 / 86 / 7410 | slab-unreclaimable 7,992, boot-static 6,105, slab-reclaimable 2,808 |
| 35 | idle | 4374 | 21,330 | 211 | 6 | 30,158 | 1.3 | 25 / 86 / 7566 | slab-unreclaimable 7,980, boot-static 6,105, slab-reclaimable 2,808 |
| 36 | idle | 4497 | 21,324 | 211 | 6 | 30,104 | 1.4 | 25 / 86 / 7566 | slab-unreclaimable 7,978, boot-static 6,105, slab-reclaimable 2,807 |
| 37 | idle | 4554 | 21,289 | 211 | 6 | 30,180 | 1.4 | 25 / 86 / 7566 | slab-unreclaimable 7,946, boot-static 6,105, slab-reclaimable 2,807 |
| 38 | end | 4556 | 21,282 | 211 | 6 | 30,112 | 1.4 | 25 / 86 / 7566 | slab-unreclaimable 7,940, boot-static 6,105, slab-reclaimable 2,807 |
| 39 | dropped | 4562 | 18,711 | 209 | 6 | 17,875 | 1.1 | 45 / 39 / 7575 | slab-unreclaimable 7,712, boot-static 6,105, slab-reclaimable 2,523 |

**`basepeakbuild-32g`/run1**

| n | tag | up s | nm pages | nm blocks | regions | movable pages | read s | Anon / Cached / Free MB | top classes |
|---|---|---|---|---|---|---|---|---|---|
| 0 | boot | 5 | 20,126 | 534 | 3 | 28,357 | 2.5 | 30 / 76 / 31182 | boot-static 8,827, slab-unreclaimable 5,013, slab-reclaimable 3,156 |
| 1 | load | 311 | 161,203 | 1,356 | 8 | 1,183,362 | 28.9 | 681 / 4908 / 24251 | slab-reclaimable 110,714, bdev-cache 24,409, slab-unreclaimable 13,775 |
| 2 | load | 645 | 178,641 | 1,378 | 9 | 1,397,182 | 33.3 | 516 / 5577 / 23753 | slab-reclaimable 124,842, bdev-cache 26,917, slab-unreclaimable 14,650 |
| 3 | load | 983 | 171,293 | 1,458 | 11 | 1,169,036 | 29.4 | 593 / 2981 / 26635 | slab-reclaimable 106,627, bdev-cache 36,796, slab-unreclaimable 15,479 |
| 4 | load | 1317 | 202,494 | 1,458 | 11 | 1,363,427 | 35.6 | 770 / 3571 / 25739 | slab-reclaimable 119,755, bdev-cache 54,374, slab-unreclaimable 15,825 |
| 5 | load | 1658 | 218,574 | 1,462 | 11 | 1,609,318 | 37.8 | 52 / 5604 / 24346 | slab-reclaimable 132,510, bdev-cache 57,887, slab-unreclaimable 16,196 |
| 6 | load | 2000 | 208,784 | 1,461 | 11 | 1,203,307 | 32.4 | 601 / 4818 / 24318 | slab-reclaimable 119,331, bdev-cache 61,269, slab-unreclaimable 15,971 |
| 7 | load | 2337 | 218,540 | 1,461 | 11 | 1,435,570 | 37.7 | 639 / 4982 / 24060 | slab-reclaimable 126,614, bdev-cache 63,398, slab-unreclaimable 16,156 |
| 8 | load | 2679 | 213,925 | 1,533 | 11 | 1,156,741 | 32.0 | 592 / 4167 / 25440 | slab-reclaimable 113,462, bdev-cache 71,761, slab-unreclaimable 16,295 |
| 9 | load | 3016 | 225,155 | 1,533 | 11 | 1,365,976 | 36.7 | 649 / 4995 / 24219 | slab-reclaimable 123,456, bdev-cache 72,894, slab-unreclaimable 16,447 |
| 10 | load | 3358 | 250,403 | 1,532 | 11 | 1,296,303 | 33.2 | 99 / 2056 / 27611 | slab-reclaimable 134,290, bdev-cache 87,582, slab-unreclaimable 16,599 |
| 11 | load | 3696 | 235,728 | 1,532 | 11 | 1,253,568 | 35.7 | 642 / 4261 / 24774 | slab-reclaimable 119,562, bdev-cache 87,684, slab-unreclaimable 16,238 |
| 12 | load | 4036 | 244,886 | 1,532 | 11 | 1,436,648 | 39.1 | 544 / 4765 / 24254 | slab-reclaimable 128,271, bdev-cache 87,782, slab-unreclaimable 16,516 |
| 13 | load | 4210 | 259,996 | 1,532 | 11 | 1,810,530 | 37.6 | 31 / 6863 / 23372 | slab-reclaimable 144,247, bdev-cache 87,836, slab-unreclaimable 16,762 |
| 14 | stopped | 4260 | 158,473 | 1,532 | 11 | 211,863 | 9.9 | 93 / 665 / 29899 | bdev-cache 87,836, slab-reclaimable 46,625, slab-unreclaimable 13,209 |
| 15 | idle | 4573 | 158,300 | 1,532 | 11 | 212,168 | 9.9 | 32 / 665 / 29972 | bdev-cache 87,836, slab-reclaimable 46,450, slab-unreclaimable 13,211 |
| 16 | end | 4587 | 158,160 | 1,532 | 11 | 211,963 | 9.8 | 32 / 662 / 29939 | bdev-cache 87,836, slab-reclaimable 46,320, slab-unreclaimable 13,209 |
| 17 | dropped | 4603 | 24,055 | 1,334 | 11 | 17,706 | 2.4 | 25 / 32 / 31222 | slab-unreclaimable 9,294, boot-static 8,827, slab-reclaimable 3,631 |

**`steer10peakwebrsv32wmstrict`/run1**

| n | tag | up s | nm pages | nm blocks | regions | movable pages | read s | Anon / Cached / Free MB | top classes |
|---|---|---|---|---|---|---|---|---|---|
| 0 | boot | 5 | 17,822 | 144 | 2 | 29,611 | 1.3 | 31 / 76 / 7532 | boot-static 6,118, slab-unreclaimable 4,924, slab-reclaimable 2,941 |
| 1 | load | 149 | 85,488 | 252 | 2 | 1,546,214 | 46.6 | 2986 / 3491 / 887 | slab-reclaimable 47,424, slab-unreclaimable 21,950, boot-static 6,118 |
| 2 | load | 319 | 73,978 | 286 | 2 | 1,767,876 | 54.8 | 2992 / 1117 / 3322 | slab-reclaimable 35,382, slab-unreclaimable 21,914, boot-static 6,118 |
| 3 | load | 495 | 87,876 | 293 | 2 | 1,572,146 | 49.1 | 2993 / 3697 / 681 | slab-reclaimable 48,989, slab-unreclaimable 22,358, boot-static 6,118 |
| 4 | load | 667 | 73,367 | 295 | 2 | 1,800,453 | 56.6 | 2994 / 1377 / 3071 | slab-reclaimable 34,436, slab-unreclaimable 22,347, boot-static 6,118 |
| 5 | load | 845 | 89,678 | 293 | 2 | 1,644,847 | 50.4 | 2996 / 3934 / 432 | slab-reclaimable 50,664, slab-unreclaimable 22,452, boot-static 6,118 |
| 6 | load | 1018 | 75,305 | 296 | 2 | 1,421,516 | 43.6 | 2988 / 1492 / 2881 | slab-reclaimable 35,441, slab-unreclaimable 22,875, boot-static 6,118 |
| 7 | load | 1183 | 91,100 | 298 | 2 | 1,664,466 | 53.1 | 2994 / 4023 / 334 | slab-reclaimable 51,559, slab-unreclaimable 22,930, boot-static 6,118 |
| 8 | load | 1359 | 75,162 | 307 | 2 | 1,164,622 | 35.2 | 2998 / 1426 / 2978 | slab-reclaimable 35,373, slab-unreclaimable 22,918, boot-static 6,118 |
| 9 | load | 1516 | 90,907 | 308 | 2 | 1,640,247 | 53.4 | 3000 / 3947 / 400 | slab-reclaimable 51,152, slab-unreclaimable 22,919, boot-static 6,118 |
| 10 | load | 1691 | 75,213 | 312 | 2 | 1,157,041 | 35.0 | 3001 / 1396 / 2984 | slab-reclaimable 35,453, slab-unreclaimable 22,950, boot-static 6,118 |
| 11 | load | 1848 | 94,048 | 310 | 2 | 1,721,019 | 55.4 | 2978 / 4083 / 291 | slab-reclaimable 52,239, slab-unreclaimable 23,172, boot-static 6,118 |
| 12 | load | 2026 | 78,259 | 312 | 2 | 1,238,990 | 38.1 | 3001 / 1893 / 2477 | slab-reclaimable 38,304, slab-unreclaimable 23,163, boot-static 6,118 |
| 13 | load | 2185 | 91,941 | 312 | 2 | 1,762,808 | 56.1 | 2998 / 4064 / 281 | slab-reclaimable 51,766, slab-unreclaimable 23,191, boot-static 6,118 |
| 14 | load | 2363 | 77,314 | 313 | 2 | 1,123,689 | 37.7 | 3024 / 1785 / 2535 | slab-reclaimable 37,221, slab-unreclaimable 23,253, boot-static 6,118 |
| 15 | load | 2523 | 91,189 | 315 | 2 | 1,665,865 | 56.3 | 3021 / 4000 / 309 | slab-reclaimable 51,007, slab-unreclaimable 23,279, boot-static 6,118 |
| 16 | load | 2702 | 71,844 | 314 | 2 | 1,104,044 | 37.7 | 2876 / 1838 / 2685 | slab-reclaimable 36,918, slab-unreclaimable 23,167, boot-static 6,118 |
| 17 | load | 2861 | 87,606 | 320 | 2 | 1,532,191 | 66.5 | 2990 / 3418 / 958 | slab-reclaimable 47,521, slab-unreclaimable 23,299, boot-static 6,118 |
| 18 | load | 3050 | 80,131 | 320 | 2 | 1,244,013 | 51.6 | 3011 / 2255 / 2089 | slab-reclaimable 39,978, slab-unreclaimable 23,275, boot-static 6,118 |
| 19 | load | 3224 | 90,248 | 319 | 2 | 1,646,463 | 69.6 | 3001 / 3888 / 438 | slab-reclaimable 49,995, slab-unreclaimable 23,275, boot-static 6,118 |
| 20 | load | 3416 | 81,125 | 321 | 2 | 1,285,926 | 52.4 | 3002 / 2366 / 2010 | slab-reclaimable 40,842, slab-unreclaimable 23,279, boot-static 6,118 |
| 21 | load | 3591 | 85,564 | 315 | 2 | 1,341,685 | 54.0 | 2880 / 3978 / 474 | slab-reclaimable 50,434, slab-unreclaimable 23,239, boot-static 6,118 |
| 22 | load | 3767 | 84,692 | 320 | 2 | 1,432,723 | 59.0 | 2992 / 3012 / 1331 | slab-reclaimable 44,553, slab-unreclaimable 23,293, boot-static 6,118 |
| 23 | load | 3948 | 78,699 | 320 | 2 | 1,798,510 | 75.8 | 2999 / 1678 / 2739 | slab-reclaimable 38,314, slab-unreclaimable 23,277, boot-static 6,118 |
| 24 | load | 4147 | 86,243 | 320 | 2 | 1,492,361 | 59.3 | 3001 / 3249 / 1080 | slab-reclaimable 45,978, slab-unreclaimable 23,326, boot-static 6,118 |
| 25 | stopped | 4213 | 36,122 | 314 | 2 | 83,364 | 2.2 | 31 / 272 / 7232 | slab-unreclaimable 14,578, slab-reclaimable 11,740, boot-static 6,118 |
| 26 | idle | 4337 | 35,586 | 314 | 2 | 83,036 | 2.1 | 25 / 275 / 7304 | slab-unreclaimable 14,157, slab-reclaimable 11,626, boot-static 6,118 |
| 27 | idle | 4460 | 35,591 | 314 | 2 | 83,167 | 2.1 | 25 / 275 / 7264 | slab-unreclaimable 14,165, slab-reclaimable 11,624, boot-static 6,118 |
| 28 | idle | 4517 | 35,531 | 314 | 2 | 83,011 | 2.2 | 25 / 184 / 7415 | slab-unreclaimable 14,173, slab-reclaimable 11,562, boot-static 6,118 |
| 29 | end | 4520 | 35,534 | 314 | 2 | 83,142 | 2.2 | 25 / 184 / 7415 | slab-unreclaimable 14,173, slab-reclaimable 11,562, boot-static 6,118 |
| 30 | dropped | 4527 | 24,684 | 278 | 2 | 18,010 | 1.2 | 25 / 184 / 7415 | slab-unreclaimable 12,214, boot-static 6,118, slab-reclaimable 4,090 |

**`steer10peakbuildrsv32wmstrict`/run1**

| n | tag | up s | nm pages | nm blocks | regions | movable pages | read s | Anon / Cached / Free MB | top classes |
|---|---|---|---|---|---|---|---|---|---|
| 0 | boot | 5 | 18,053 | 144 | 2 | 29,491 | 1.3 | 31 / 76 / 7531 | boot-static 6,127, slab-unreclaimable 5,064, slab-reclaimable 2,955 |
| 1 | load | 127 | 150,027 | 593 | 3 | 992,919 | 24.4 | 737 / 4297 / 1714 | slab-reclaimable 103,487, bdev-cache 23,966, slab-unreclaimable 12,984 |
| 2 | load | 274 | 158,827 | 603 | 3 | 1,238,722 | 28.9 | 424 / 3923 / 2356 | slab-reclaimable 111,426, bdev-cache 24,442, slab-unreclaimable 13,465 |
| 3 | load | 425 | 162,888 | 609 | 3 | 1,216,143 | 30.0 | 527 / 3471 / 2780 | slab-reclaimable 114,312, bdev-cache 24,801, slab-unreclaimable 14,022 |
| 4 | load | 577 | 166,001 | 616 | 3 | 1,124,486 | 27.5 | 728 / 4649 / 1405 | slab-reclaimable 116,969, bdev-cache 25,227, slab-unreclaimable 14,265 |
| 5 | load | 727 | 176,116 | 621 | 3 | 1,486,390 | 34.7 | 677 / 5108 / 1003 | slab-reclaimable 126,246, bdev-cache 25,681, slab-unreclaimable 14,647 |
| 6 | load | 884 | 167,975 | 627 | 3 | 1,303,977 | 28.5 | 29 / 1994 / 5013 | slab-reclaimable 118,931, bdev-cache 25,540, slab-unreclaimable 14,946 |
| 7 | load | 1034 | 159,106 | 656 | 6 | 1,186,144 | 29.1 | 648 / 3507 / 2608 | slab-reclaimable 102,781, bdev-cache 32,289, slab-unreclaimable 14,555 |
| 8 | load | 1185 | 175,726 | 655 | 6 | 1,095,214 | 28.3 | 545 / 4595 / 1521 | slab-reclaimable 111,632, bdev-cache 39,603, slab-unreclaimable 14,915 |
| 9 | load | 1335 | 180,522 | 659 | 6 | 1,164,222 | 30.4 | 659 / 4373 / 1724 | slab-reclaimable 113,967, bdev-cache 42,235, slab-unreclaimable 14,868 |
| 10 | load | 1488 | 193,108 | 661 | 6 | 1,419,672 | 35.8 | 533 / 4844 / 1316 | slab-reclaimable 120,465, bdev-cache 47,998, slab-unreclaimable 14,979 |
| 11 | load | 1647 | 200,796 | 669 | 6 | 1,460,387 | 37.2 | 605 / 5046 / 967 | slab-reclaimable 124,673, bdev-cache 51,463, slab-unreclaimable 15,095 |
| 12 | load | 1806 | 202,466 | 669 | 6 | 1,125,523 | 28.0 | 342 / 3519 / 2800 | slab-reclaimable 126,699, bdev-cache 51,187, slab-unreclaimable 15,282 |
| 13 | load | 1956 | 185,517 | 711 | 6 | 1,211,319 | 31.3 | 561 / 3064 / 2889 | slab-reclaimable 107,425, bdev-cache 54,170, slab-unreclaimable 14,432 |
| 14 | load | 2110 | 195,541 | 710 | 6 | 1,203,776 | 31.4 | 574 / 3852 / 2217 | slab-reclaimable 115,198, bdev-cache 55,906, slab-unreclaimable 14,797 |
| 15 | load | 2263 | 199,301 | 709 | 6 | 1,055,692 | 31.4 | 505 / 3523 / 2564 | slab-reclaimable 118,351, bdev-cache 56,724, slab-unreclaimable 14,892 |
| 16 | load | 2416 | 202,849 | 708 | 6 | 1,248,331 | 31.8 | 708 / 4059 / 1727 | slab-reclaimable 119,178, bdev-cache 59,083, slab-unreclaimable 14,955 |
| 17 | load | 2571 | 207,876 | 709 | 6 | 1,161,791 | 30.7 | 796 / 4887 / 1004 | slab-reclaimable 122,933, bdev-cache 60,137, slab-unreclaimable 15,167 |
| 18 | load | 2725 | 213,946 | 712 | 6 | 1,291,916 | 33.9 | 872 / 5227 / 644 | slab-reclaimable 126,743, bdev-cache 62,527, slab-unreclaimable 15,156 |
| 19 | load | 2882 | 201,006 | 727 | 6 | 992,540 | 20.9 | 71 / 3517 / 3202 | slab-reclaimable 113,351, bdev-cache 64,242, slab-unreclaimable 14,748 |
| 20 | load | 3024 | 203,553 | 759 | 6 | 1,164,831 | 31.3 | 516 / 4246 / 1797 | slab-reclaimable 114,996, bdev-cache 64,141, slab-unreclaimable 14,791 |
| 21 | load | 3177 | 207,371 | 752 | 6 | 1,157,069 | 31.8 | 557 / 3258 / 2623 | slab-reclaimable 116,294, bdev-cache 66,667, slab-unreclaimable 14,832 |
| 22 | load | 3330 | 210,418 | 751 | 6 | 1,160,627 | 31.1 | 735 / 4022 / 1778 | slab-reclaimable 117,664, bdev-cache 68,298, slab-unreclaimable 14,907 |
| 23 | load | 3483 | 213,186 | 750 | 6 | 1,363,678 | 36.2 | 580 / 5051 / 807 | slab-reclaimable 119,654, bdev-cache 69,059, slab-unreclaimable 14,947 |
| 24 | load | 3642 | 215,312 | 751 | 6 | 1,169,763 | 31.8 | 945 / 4860 / 727 | slab-reclaimable 121,319, bdev-cache 69,300, slab-unreclaimable 15,077 |
| 25 | load | 3797 | 218,367 | 751 | 6 | 1,378,455 | 36.4 | 731 / 4560 / 1272 | slab-reclaimable 124,276, bdev-cache 69,438, slab-unreclaimable 15,109 |
| 26 | load | 3956 | 219,301 | 754 | 6 | 1,132,709 | 32.3 | 645 / 4641 / 1149 | slab-reclaimable 125,090, bdev-cache 69,450, slab-unreclaimable 15,082 |
| 27 | load | 4111 | 221,290 | 755 | 6 | 1,407,273 | 36.6 | 738 / 4586 / 1207 | slab-reclaimable 127,367, bdev-cache 69,489, slab-unreclaimable 15,249 |
| 28 | load | 4208 | 214,498 | 755 | 6 | 1,094,811 | 25.1 | 44 / 4445 / 2180 | slab-reclaimable 123,461, bdev-cache 67,195, slab-unreclaimable 15,161 |
| 29 | stopped | 4241 | 137,274 | 735 | 6 | 210,003 | 8.3 | 31 / 661 / 6294 | bdev-cache 67,183, slab-reclaimable 50,040, slab-unreclaimable 11,977 |
| 30 | idle | 4370 | 137,230 | 734 | 6 | 209,924 | 8.2 | 31 / 661 / 6299 | bdev-cache 67,183, slab-reclaimable 49,976, slab-unreclaimable 11,997 |
| 31 | idle | 4500 | 137,113 | 734 | 6 | 209,909 | 8.4 | 31 / 662 / 6303 | bdev-cache 67,183, slab-reclaimable 49,867, slab-unreclaimable 11,995 |
| 32 | idle | 4550 | 136,854 | 734 | 6 | 209,901 | 8.4 | 31 / 661 / 6301 | bdev-cache 67,183, slab-reclaimable 49,610, slab-unreclaimable 11,995 |
| 33 | end | 4560 | 136,848 | 734 | 6 | 209,927 | 8.3 | 31 / 662 / 6282 | bdev-cache 67,183, slab-reclaimable 49,602, slab-unreclaimable 11,995 |
| 34 | dropped | 4573 | 22,698 | 707 | 6 | 17,081 | 1.2 | 31 / 35 / 7571 | slab-unreclaimable 9,922, boot-static 6,127, slab-reclaimable 4,378 |

### §6 Regions with non-movable pages per census, and the steer counters when the kernel has them

**`basepeakweb`/run1**

| n | tag | up s | regions | nm pages per region | steer |
|---|---|---|---|---|---|
| 0 | boot | 5 | 2 | 3:512 4:54385 |  |
| 1 | load | 150 | 7 | 1:11957 2:3261 3:512 4:85964 5:9216 7:4641 8:5325 |  |
| 2 | load | 322 | 7 | 1:10023 2:6379 3:5727 4:85637 5:9099 7:3990 8:4719 |  |
| 3 | load | 502 | 7 | 1:8458 2:4726 3:4338 4:83956 5:9237 7:4456 8:5555 |  |
| 4 | load | 676 | 7 | 1:9507 2:5878 3:1762 4:85853 5:9165 7:4135 8:5236 |  |
| 5 | load | 849 | 7 | 1:9025 2:4482 3:4479 4:84837 5:9213 7:4539 8:5988 |  |
| 6 | load | 1027 | 8 | 1:6353 2:930 3:1027 4:86949 5:9181 6:72 7:4560 8:5480 |  |
| 7 | load | 1183 | 7 | 1:9433 2:4695 3:4036 4:85437 5:9225 7:4964 8:5534 |  |
| 8 | load | 1359 | 7 | 1:6023 2:792 3:1065 4:86625 5:9127 7:4528 8:5289 |  |
| 9 | load | 1516 | 7 | 1:10289 2:4354 3:4275 4:85220 5:9232 7:4971 8:5310 |  |
| 10 | load | 1693 | 7 | 1:4530 2:786 3:1069 4:86837 5:9336 7:4583 8:5368 |  |
| 11 | load | 1849 | 7 | 1:12940 2:4417 3:4531 4:84478 5:9268 7:5073 8:5919 |  |
| 12 | load | 2030 | 7 | 1:5158 2:1303 3:1713 4:86108 5:9262 7:4225 8:5039 |  |
| 13 | load | 2186 | 7 | 1:11341 2:4589 3:4576 4:85362 5:9613 7:4992 8:5781 |  |
| 14 | load | 2363 | 7 | 1:4880 2:1327 3:1716 4:86236 5:9205 7:4294 8:5013 |  |
| 15 | load | 2520 | 7 | 1:11479 2:4667 3:4646 4:85003 5:9535 7:4891 8:5579 |  |
| 16 | load | 2698 | 7 | 1:4924 2:1342 3:1725 4:86140 5:9214 7:4295 8:5173 |  |
| 17 | load | 2855 | 7 | 1:12331 2:5747 3:5130 4:85190 5:9582 7:4858 8:6202 |  |
| 18 | load | 3039 | 7 | 1:5452 2:1841 3:2156 4:86688 5:9271 7:4466 8:5642 |  |
| 19 | load | 3199 | 7 | 1:12233 2:5916 3:5256 4:85374 5:9466 7:4740 8:5958 |  |
| 20 | load | 3382 | 7 | 1:5340 2:1818 3:2130 4:86629 5:9266 7:4501 8:5560 |  |
| 21 | load | 3544 | 7 | 1:12202 2:5807 3:5162 4:85884 5:9482 7:4911 8:6357 |  |
| 22 | load | 3726 | 8 | 1:4505 2:1789 3:2192 4:87504 5:9421 6:337 7:4608 8:5794 |  |
| 23 | load | 3889 | 8 | 1:11530 2:5600 3:5329 4:86461 5:9530 6:66 7:4978 8:6412 |  |
| 24 | load | 4071 | 8 | 1:4730 2:1831 3:2256 4:87168 5:9373 6:105 7:4417 8:5563 |  |
| 25 | load | 4208 | 8 | 1:12036 2:5636 3:5454 4:85041 5:9430 6:37 7:4599 8:5476 |  |
| 26 | stopped | 4246 | 8 | 1:2582 2:703 3:1007 4:60277 5:1449 6:16 7:1752 8:1849 |  |
| 27 | idle | 4369 | 8 | 1:2554 2:700 3:1004 4:60013 5:1417 6:16 7:1627 8:1772 |  |
| 28 | idle | 4492 | 8 | 1:2542 2:700 3:1004 4:60009 5:1417 6:16 7:1636 8:1772 |  |
| 29 | idle | 4549 | 8 | 1:2538 2:700 3:1004 4:59972 5:1397 6:16 7:1625 8:1775 |  |
| 30 | end | 4552 | 8 | 1:2538 2:700 3:1004 4:59970 5:1397 6:16 7:1625 8:1783 |  |
| 31 | dropped | 4558 | 8 | 1:1269 2:155 3:638 4:56338 5:535 6:16 7:1481 8:1334 |  |

**`basepeakkv`/run1**

| n | tag | up s | regions | nm pages per region | steer |
|---|---|---|---|---|---|
| 0 | boot | 5 | 2 | 3:512 4:54478 |  |
| 1 | load | 129 | 2 | 3:512 4:60751 |  |
| 2 | load | 289 | 2 | 3:512 4:60849 |  |
| 3 | load | 451 | 2 | 3:512 4:60828 |  |
| 4 | load | 618 | 2 | 3:512 4:61121 |  |
| 5 | load | 784 | 2 | 3:512 4:60947 |  |
| 6 | load | 945 | 2 | 3:512 4:61339 |  |
| 7 | load | 1109 | 2 | 3:512 4:61360 |  |
| 8 | load | 1274 | 2 | 3:512 4:61336 |  |
| 9 | load | 1436 | 2 | 3:512 4:61281 |  |
| 10 | load | 1603 | 2 | 3:512 4:61405 |  |
| 11 | load | 1766 | 2 | 3:512 4:61164 |  |
| 12 | load | 1927 | 2 | 3:512 4:61232 |  |
| 13 | load | 2088 | 2 | 3:512 4:61326 |  |
| 14 | load | 2253 | 2 | 3:512 4:61387 |  |
| 15 | load | 2419 | 2 | 3:512 4:61359 |  |
| 16 | load | 2589 | 2 | 3:512 4:61554 |  |
| 17 | load | 2754 | 2 | 3:512 4:62215 |  |
| 18 | load | 2919 | 2 | 3:512 4:62017 |  |
| 19 | load | 3081 | 3 | 3:512 4:62009 8:8 |  |
| 20 | load | 3239 | 3 | 3:512 4:62060 8:8 |  |
| 21 | load | 3403 | 3 | 3:512 4:62184 8:8 |  |
| 22 | load | 3566 | 3 | 3:512 4:61928 8:8 |  |
| 23 | load | 3730 | 3 | 3:512 4:62063 8:16 |  |
| 24 | load | 3889 | 3 | 3:512 4:62109 8:16 |  |
| 25 | load | 4051 | 3 | 3:512 4:62015 8:16 |  |
| 26 | load | 4208 | 2 | 3:512 4:60171 |  |
| 27 | stopped | 4230 | 2 | 3:512 4:58740 |  |
| 28 | idle | 4353 | 2 | 3:512 4:57632 |  |
| 29 | idle | 4475 | 2 | 3:512 4:57632 |  |
| 30 | idle | 4533 | 2 | 3:512 4:57634 |  |
| 31 | end | 4535 | 2 | 3:512 4:57637 |  |
| 32 | dropped | 4541 | 2 | 3:512 4:54530 |  |

**`basepeakbuild`/run1**

| n | tag | up s | regions | nm pages per region | steer |
|---|---|---|---|---|---|
| 0 | boot | 5 | 2 | 3:512 4:54357 |  |
| 1 | load | 128 | 8 | 1:9763 2:686 3:512 4:88142 5:33864 6:8938 7:22214 8:22019 |  |
| 2 | load | 275 | 8 | 1:12762 2:2937 3:512 4:91478 5:35398 6:10098 7:24250 8:21754 |  |
| 3 | load | 428 | 8 | 1:14640 2:3887 3:547 4:93130 5:37526 6:10241 7:23405 8:22431 |  |
| 4 | load | 576 | 8 | 1:15702 2:6595 3:851 4:87609 5:38343 6:10671 7:24013 8:22618 |  |
| 5 | load | 732 | 8 | 1:17672 2:8241 3:1426 4:87491 5:39057 6:10846 7:23910 8:22925 |  |
| 6 | load | 883 | 8 | 1:17055 2:9946 3:3626 4:85969 5:38443 6:10638 7:23210 8:22511 |  |
| 7 | load | 1037 | 8 | 1:8612 2:5293 3:2460 4:84856 5:28892 6:10840 7:22301 8:19464 |  |
| 8 | load | 1188 | 8 | 1:8950 2:5552 3:2591 4:86566 5:32340 6:11096 7:21594 8:21015 |  |
| 9 | load | 1334 | 8 | 1:9800 2:6254 3:3465 4:89435 5:32871 6:11660 7:23192 8:21454 |  |
| 10 | load | 1487 | 8 | 1:11180 2:7214 3:3458 4:86608 5:35369 6:12177 7:23251 8:22741 |  |
| 11 | load | 1637 | 8 | 1:12406 2:9592 3:4875 4:90946 5:37070 6:13117 7:23734 8:22791 |  |
| 12 | load | 1796 | 8 | 1:14081 2:10134 3:5970 4:92151 5:38245 6:13601 7:23980 8:22862 |  |
| 13 | load | 1956 | 8 | 1:11897 2:7829 3:4383 4:78699 5:34862 6:12526 7:18967 8:19973 |  |
| 14 | load | 2104 | 8 | 1:11880 2:7889 3:4394 4:83835 5:34736 6:13259 7:21898 8:19805 |  |
| 15 | load | 2257 | 8 | 1:12194 2:8158 3:4498 4:86560 5:38190 6:13239 7:21563 8:22484 |  |
| 16 | load | 2408 | 8 | 1:12738 2:8804 3:4807 4:88402 5:37470 6:13815 7:22260 8:21645 |  |
| 17 | load | 2562 | 8 | 1:13442 2:9092 3:5479 4:85944 5:37712 6:14055 7:22991 8:21993 |  |
| 18 | load | 2720 | 8 | 1:14404 2:9652 3:5684 4:86234 5:34697 6:13846 7:23500 8:22350 |  |
| 19 | load | 2876 | 8 | 1:14915 2:9886 3:6366 4:82098 5:32957 6:10119 7:22881 8:22009 |  |
| 20 | load | 3025 | 8 | 1:11646 2:7409 3:4467 4:83048 5:32104 6:10649 7:20354 8:20015 |  |
| 21 | load | 3175 | 8 | 1:11844 2:7576 3:4793 4:85189 5:32323 6:11035 7:22584 8:20554 |  |
| 22 | load | 3329 | 8 | 1:12243 2:8035 3:4898 4:85809 5:34273 6:11045 7:22183 8:22365 |  |
| 23 | load | 3479 | 8 | 1:12803 2:8805 3:5475 4:82713 5:33253 6:10981 7:22882 8:21880 |  |
| 24 | load | 3637 | 8 | 1:13741 2:9002 3:6738 4:83871 5:33744 6:11133 7:23870 8:22255 |  |
| 25 | load | 3793 | 8 | 1:15482 2:9851 3:6463 4:84449 5:34965 6:11026 7:23592 8:23092 |  |
| 26 | load | 3946 | 8 | 1:12571 2:8177 3:5311 4:79868 5:32943 6:9869 7:20112 8:21466 |  |
| 27 | load | 4095 | 8 | 1:12574 2:8189 3:5310 4:80548 5:31473 6:10774 7:21479 8:20160 |  |
| 28 | load | 4208 | 8 | 1:13177 2:8709 3:5642 4:83467 5:33785 6:10778 7:23539 8:22562 |  |
| 29 | stopped | 4244 | 8 | 1:7516 2:4348 3:1984 4:66959 5:19332 6:6797 7:7949 8:7633 |  |
| 30 | idle | 4372 | 8 | 1:7509 2:4348 3:1984 4:66921 5:19291 6:6786 7:7942 8:7629 |  |
| 31 | idle | 4499 | 8 | 1:7471 2:4344 3:1976 4:66853 5:19193 6:6762 7:7871 8:7600 |  |
| 32 | idle | 4552 | 8 | 1:7470 2:4344 3:1976 4:66850 5:19188 6:6765 7:7871 8:7600 |  |
| 33 | end | 4559 | 8 | 1:7470 2:4344 3:1976 4:66862 5:19183 6:6766 7:7871 8:7598 |  |
| 34 | dropped | 4570 | 8 | 1:332 2:153 3:573 4:54201 5:2298 6:891 7:440 8:486 |  |

**`basepeakmix`/run1**

| n | tag | up s | regions | nm pages per region | steer |
|---|---|---|---|---|---|
| 0 | boot | 5 | 2 | 3:512 4:54487 |  |
| 1 | load | 129 | 6 | 3:512 4:59242 5:813 6:765 7:2234 8:2536 |  |
| 2 | load | 265 | 6 | 3:512 4:60685 5:1592 6:803 7:1613 8:2546 |  |
| 3 | load | 393 | 6 | 3:512 4:58826 5:792 6:914 7:1761 8:2511 |  |
| 4 | load | 528 | 6 | 3:512 4:58827 5:1002 6:802 7:1335 8:2303 |  |
| 5 | load | 653 | 7 | 1:1 3:512 4:59390 5:1035 6:824 7:1934 8:2173 |  |
| 6 | load | 791 | 6 | 3:512 4:61269 5:1295 6:985 7:2219 8:2195 |  |
| 7 | load | 916 | 6 | 3:512 4:59306 5:1152 6:880 7:2521 8:2091 |  |
| 8 | load | 1053 | 6 | 3:512 4:61318 5:1617 6:761 7:1325 8:2213 |  |
| 9 | load | 1178 | 6 | 3:512 4:61194 5:1506 6:796 7:2065 8:2593 |  |
| 10 | load | 1307 | 6 | 3:512 4:60574 5:1335 6:597 7:1975 8:2106 |  |
| 11 | load | 1439 | 6 | 3:512 4:59585 5:1460 6:789 7:1562 8:2075 |  |
| 12 | load | 1564 | 6 | 3:512 4:60195 5:980 6:717 7:2567 8:2061 |  |
| 13 | load | 1698 | 6 | 3:512 4:59208 5:836 6:1092 7:2929 8:2695 |  |
| 14 | load | 1823 | 6 | 3:512 4:58931 5:1330 6:792 7:2458 8:2453 |  |
| 15 | load | 1957 | 6 | 3:512 4:61603 5:1327 6:770 7:1583 8:1788 |  |
| 16 | load | 2082 | 6 | 3:512 4:59188 5:955 6:763 7:1626 8:2261 |  |
| 17 | load | 2209 | 6 | 3:512 4:60456 5:1040 6:810 7:2323 8:2255 |  |
| 18 | load | 2340 | 6 | 3:512 4:59153 5:1399 6:733 7:1847 8:2056 |  |
| 19 | load | 2465 | 6 | 3:512 4:61589 5:1086 6:762 7:1784 8:2417 |  |
| 20 | load | 2599 | 6 | 3:512 4:59368 5:1175 6:873 7:2552 8:2364 |  |
| 21 | load | 2723 | 6 | 3:512 4:59067 5:1059 6:832 7:1796 8:2135 |  |
| 22 | load | 2858 | 6 | 3:512 4:62400 5:1600 6:880 7:1599 8:1935 |  |
| 23 | load | 2983 | 6 | 3:512 4:60371 5:1781 6:917 7:1677 8:2207 |  |
| 24 | load | 3108 | 6 | 3:512 4:61460 5:955 6:912 7:2179 8:2115 |  |
| 25 | load | 3245 | 6 | 3:512 4:60317 5:926 6:1286 7:2572 8:1833 |  |
| 26 | load | 3372 | 6 | 3:512 4:58964 5:1332 6:913 7:1783 8:2406 |  |
| 27 | load | 3509 | 6 | 3:512 4:59079 5:967 6:716 7:2525 8:1703 |  |
| 28 | load | 3633 | 6 | 3:512 4:59724 5:858 6:821 7:2199 8:2478 |  |
| 29 | load | 3771 | 6 | 3:512 4:61843 5:1877 6:828 7:1801 8:1807 |  |
| 30 | load | 3896 | 8 | 1:5 2:8 3:528 4:59488 5:1233 6:847 7:1902 8:2479 |  |
| 31 | load | 4034 | 7 | 1:1 3:513 4:59485 5:849 6:843 7:1938 8:2584 |  |
| 32 | load | 4159 | 7 | 1:1 3:512 4:61598 5:1087 6:1023 7:2226 8:2143 |  |
| 33 | load | 4207 | 6 | 3:512 4:60237 5:1091 6:881 7:2151 8:2470 |  |
| 34 | stopped | 4252 | 6 | 3:512 4:54750 5:583 6:407 7:1499 8:969 |  |
| 35 | idle | 4374 | 6 | 3:512 4:54745 5:582 6:406 7:1499 8:963 |  |
| 36 | idle | 4497 | 6 | 3:512 4:54745 5:581 6:407 7:1494 8:962 |  |
| 37 | idle | 4554 | 6 | 3:512 4:54718 5:579 6:404 7:1496 8:957 |  |
| 38 | end | 4556 | 6 | 3:512 4:54724 5:580 6:404 7:1486 8:953 |  |
| 39 | dropped | 4562 | 6 | 3:512 4:53501 5:457 6:285 7:651 8:682 |  |

**`basepeakbuild-32g`/run1**

| n | tag | up s | regions | nm pages per region | steer |
|---|---|---|---|---|---|
| 0 | boot | 5 | 3 | 3:2048 4:158835 5:6852 |  |
| 1 | load | 311 | 8 | 3:2048 4:170135 5:37665 6:18930 7:13864 8:21413 9:23693 10:21124 |  |
| 2 | load | 645 | 9 | 3:2048 4:171326 5:38200 6:22912 7:20688 8:22093 9:24202 10:23140 13:1737 |  |
| 3 | load | 983 | 11 | 3:2048 4:174123 5:31575 6:20360 7:19319 8:20510 9:22365 10:19654 13:6560 14:2503 15:1 |  |
| 4 | load | 1317 | 11 | 3:2048 4:180132 5:34087 6:22657 7:21704 8:25646 9:28250 10:23683 13:8605 14:3419 15:4 |  |
| 5 | load | 1658 | 11 | 3:2048 4:181087 5:36604 6:25138 7:24330 8:28228 9:29790 10:25575 13:8910 14:4617 15:4 |  |
| 6 | load | 2000 | 11 | 3:2048 4:182024 5:34933 6:22649 7:22169 8:26181 9:29076 10:24770 13:8168 14:4535 15:4 |  |
| 7 | load | 2337 | 11 | 3:2048 4:182733 5:35375 6:25108 7:23808 8:27568 9:30090 10:25493 13:9007 14:5083 15:4 |  |
| 8 | load | 2679 | 11 | 3:2048 4:184912 5:30562 6:22194 7:22182 8:28032 9:30970 10:23346 13:9753 14:7384 15:323 |  |
| 9 | load | 3016 | 11 | 3:2048 4:185149 5:34473 6:23483 7:23435 8:28411 9:32088 10:25257 13:10443 14:7821 15:336 |  |
| 10 | load | 3358 | 11 | 3:2048 4:189243 5:36442 6:27070 7:27251 8:34124 9:35888 10:27561 13:10388 14:7700 15:477 |  |
| 11 | load | 3696 | 11 | 3:2048 4:189066 5:32322 6:25109 7:26305 8:31662 9:33250 10:25146 13:10075 14:8073 15:482 |  |
| 12 | load | 4036 | 11 | 3:2048 4:189196 5:34424 6:26062 7:27014 8:32754 9:34665 10:26435 13:10926 14:8682 15:490 |  |
| 13 | load | 4210 | 11 | 3:2048 4:189205 5:38225 6:28342 7:27853 8:33954 9:36520 10:28465 13:12703 14:10021 15:470 |  |
| 14 | stopped | 4260 | 11 | 3:2048 4:187886 5:15217 6:15568 7:16237 8:22980 9:23012 10:15149 13:4318 14:3469 15:407 |  |
| 15 | idle | 4573 | 11 | 3:2048 4:187883 5:15217 6:15540 7:16202 8:22959 9:22995 10:15126 13:4290 14:3451 15:407 |  |
| 16 | end | 4587 | 11 | 3:2048 4:187873 5:15166 6:15517 7:16197 8:22948 9:22983 10:15112 13:4281 14:3446 15:407 |  |
| 17 | dropped | 4603 | 11 | 3:2048 4:158645 5:5701 6:850 7:795 8:1139 9:1272 10:930 13:257 14:204 15:32 |  |

**`steer10peakwebrsv32wmstrict`/run1**

| n | tag | up s | regions | nm pages per region | steer |
|---|---|---|---|---|---|
| 0 | boot | 5 | 2 | 3:512 8:54322 | fresh 0 forced 0 tainted 73 refused None breach 0 |
| 1 | load | 149 | 2 | 3:512 8:121997 | fresh 0 forced 0 tainted 135 refused None breach 0 |
| 2 | load | 319 | 2 | 3:3997 8:107006 | fresh 0 forced 0 tainted 148 refused None breach 0 |
| 3 | load | 495 | 2 | 3:812 8:124089 | fresh 0 forced 0 tainted 154 refused None breach 0 |
| 4 | load | 667 | 2 | 3:757 8:109635 | fresh 0 forced 0 tainted 154 refused None breach 0 |
| 5 | load | 845 | 2 | 3:700 8:126003 | fresh 0 forced 0 tainted 154 refused None breach 0 |
| 6 | load | 1018 | 2 | 3:672 8:111658 | fresh 0 forced 0 tainted 155 refused None breach 0 |
| 7 | load | 1183 | 2 | 3:672 8:127457 | fresh 0 forced 0 tainted 157 refused None breach 0 |
| 8 | load | 1359 | 2 | 3:658 8:111533 | fresh 0 forced 0 tainted 163 refused None breach 0 |
| 9 | load | 1516 | 2 | 3:658 8:127278 | fresh 0 forced 0 tainted 165 refused None breach 0 |
| 10 | load | 1691 | 2 | 3:650 8:111592 | fresh 0 forced 0 tainted 170 refused None breach 0 |
| 11 | load | 1848 | 2 | 3:650 8:130427 | fresh 0 forced 0 tainted 170 refused None breach 0 |
| 12 | load | 2026 | 2 | 3:649 8:114643 | fresh 0 forced 0 tainted 171 refused None breach 0 |
| 13 | load | 2185 | 2 | 3:649 8:128325 | fresh 0 forced 0 tainted 171 refused None breach 0 |
| 14 | load | 2363 | 2 | 3:649 8:113698 | fresh 0 forced 0 tainted 171 refused None breach 0 |
| 15 | load | 2523 | 2 | 3:649 8:127573 | fresh 0 forced 0 tainted 172 refused None breach 0 |
| 16 | load | 2702 | 2 | 3:649 8:108228 | fresh 0 forced 0 tainted 172 refused None breach 0 |
| 17 | load | 2861 | 2 | 3:649 8:123990 | fresh 0 forced 0 tainted 176 refused None breach 0 |
| 18 | load | 3050 | 2 | 3:649 8:116515 | fresh 0 forced 0 tainted 176 refused None breach 0 |
| 19 | load | 3224 | 2 | 3:649 8:126632 | fresh 0 forced 0 tainted 176 refused None breach 0 |
| 20 | load | 3416 | 2 | 3:649 8:117509 | fresh 0 forced 0 tainted 177 refused None breach 0 |
| 21 | load | 3591 | 2 | 3:649 8:121948 | fresh 0 forced 0 tainted 177 refused None breach 0 |
| 22 | load | 3767 | 2 | 3:649 8:121076 | fresh 0 forced 0 tainted 177 refused None breach 0 |
| 23 | load | 3948 | 2 | 3:649 8:115083 | fresh 0 forced 0 tainted 177 refused None breach 0 |
| 24 | load | 4147 | 2 | 3:649 8:122628 | fresh 0 forced 0 tainted 177 refused None breach 0 |
| 25 | stopped | 4213 | 2 | 3:649 8:72511 | fresh 0 forced 0 tainted 177 refused None breach 0 |
| 26 | idle | 4337 | 2 | 3:649 8:71975 | fresh 0 forced 0 tainted 177 refused None breach 0 |
| 27 | idle | 4460 | 2 | 3:649 8:71980 | fresh 0 forced 0 tainted 177 refused None breach 0 |
| 28 | idle | 4517 | 2 | 3:649 8:71920 | fresh 0 forced 0 tainted 177 refused None breach 0 |
| 29 | end | 4520 | 2 | 3:649 8:71923 | fresh 0 forced 0 tainted 177 refused None breach 0 |
| 30 | dropped | 4527 | 2 | 3:588 8:61134 | fresh 0 forced 0 tainted 177 refused None breach 0 |

**`steer10peakbuildrsv32wmstrict`/run1**

| n | tag | up s | regions | nm pages per region | steer |
|---|---|---|---|---|---|
| 0 | boot | 5 | 2 | 3:512 8:54554 | fresh 0 forced 0 tainted 72 refused None breach 0 |
| 1 | load | 127 | 3 | 3:1903 7:56676 8:128501 | fresh 1 forced 1 tainted 306 refused None breach 0 |
| 2 | load | 274 | 3 | 3:5236 7:61964 8:128696 | fresh 1 forced 1 tainted 313 refused None breach 0 |
| 3 | load | 425 | 3 | 3:4442 7:64022 8:131513 | fresh 1 forced 1 tainted 322 refused None breach 0 |
| 4 | load | 577 | 3 | 3:6324 7:64784 8:131990 | fresh 1 forced 1 tainted 325 refused None breach 0 |
| 5 | load | 727 | 3 | 3:11889 7:68147 8:133189 | fresh 1 forced 1 tainted 326 refused None breach 0 |
| 6 | load | 884 | 3 | 3:11393 7:66647 8:127065 | fresh 3 forced 3 tainted 343 refused None breach 0 |
| 7 | load | 1034 | 6 | 3:9518 4:401 5:35 6:1173 7:59012 8:126101 | fresh 4 forced 4 tainted 370 refused None breach 0 |
| 8 | load | 1185 | 6 | 3:9507 4:549 5:87 6:943 7:60811 8:140971 | fresh 4 forced 4 tainted 370 refused None breach 0 |
| 9 | load | 1335 | 6 | 3:9505 4:633 5:98 6:1049 7:64794 8:141593 | fresh 4 forced 4 tainted 376 refused None breach 0 |
| 10 | load | 1488 | 6 | 3:9505 4:881 5:145 6:1658 7:68518 8:149567 | fresh 4 forced 4 tainted 376 refused None breach 0 |
| 11 | load | 1647 | 6 | 3:9503 4:1013 5:165 6:3105 7:70334 8:153850 | fresh 4 forced 4 tainted 379 refused None breach 0 |
| 12 | load | 1806 | 6 | 3:9421 4:172 5:41 6:3137 7:70593 8:156280 | fresh 4 forced 4 tainted 396 refused None breach 0 |
| 13 | load | 1956 | 6 | 3:7104 4:497 5:194 6:3095 7:62023 8:149790 | fresh 4 forced 4 tainted 433 refused None breach 0 |
| 14 | load | 2110 | 6 | 3:7103 4:635 5:336 6:3583 7:65848 8:155222 | fresh 4 forced 4 tainted 433 refused None breach 0 |
| 15 | load | 2263 | 6 | 3:7102 4:644 5:265 6:4177 7:67980 8:156327 | fresh 4 forced 4 tainted 433 refused None breach 0 |
| 16 | load | 2416 | 6 | 3:7098 4:984 5:480 6:4765 7:68006 8:158718 | fresh 4 forced 4 tainted 433 refused None breach 0 |
| 17 | load | 2571 | 6 | 3:7097 4:1265 5:766 6:6251 7:68737 8:160970 | fresh 4 forced 4 tainted 434 refused None breach 0 |
| 18 | load | 2725 | 6 | 3:7096 4:1550 5:969 6:6648 7:70847 8:164046 | fresh 4 forced 4 tainted 435 refused None breach 0 |
| 19 | load | 2882 | 6 | 3:6975 4:1325 5:644 6:7314 7:64253 8:157709 | fresh 4 forced 4 tainted 467 refused None breach 0 |
| 20 | load | 3024 | 6 | 3:6286 4:1660 5:801 6:5620 7:64610 8:161798 | fresh 4 forced 4 tainted 472 refused None breach 0 |
| 21 | load | 3177 | 6 | 3:6286 4:2424 5:1027 6:6506 7:67218 8:161136 | fresh 4 forced 4 tainted 472 refused None breach 0 |
| 22 | load | 3330 | 6 | 3:6286 4:2896 5:1055 6:7170 7:66920 8:163317 | fresh 4 forced 4 tainted 472 refused None breach 0 |
| 23 | load | 3483 | 6 | 3:6286 4:3000 5:993 6:7279 7:69747 8:163107 | fresh 4 forced 4 tainted 472 refused None breach 0 |
| 24 | load | 3642 | 6 | 3:6286 4:3130 5:1207 6:7962 7:69460 8:164501 | fresh 4 forced 4 tainted 474 refused None breach 0 |
| 25 | load | 3797 | 6 | 3:6286 4:3208 5:1089 6:7886 7:72500 8:164632 | fresh 4 forced 4 tainted 474 refused None breach 0 |
| 26 | load | 3956 | 6 | 3:6285 4:3208 5:1165 6:8524 7:71963 8:165390 | fresh 4 forced 4 tainted 476 refused None breach 0 |
| 27 | load | 4111 | 6 | 3:6284 4:3189 5:1256 6:8337 7:73799 8:165659 | fresh 4 forced 4 tainted 476 refused None breach 0 |
| 28 | load | 4208 | 6 | 3:6245 4:1027 5:831 6:7592 7:71344 8:164701 | fresh 4 forced 4 tainted 476 refused None breach 0 |
| 29 | stopped | 4241 | 6 | 3:3652 4:546 5:326 6:2227 7:30390 8:137379 | fresh 4 forced 4 tainted 476 refused None breach 0 |
| 30 | idle | 4370 | 6 | 3:3652 4:543 5:319 6:2222 7:30345 8:137395 | fresh 4 forced 4 tainted 476 refused None breach 0 |
| 31 | idle | 4500 | 6 | 3:3647 4:541 5:319 6:2224 7:30324 8:137304 | fresh 4 forced 4 tainted 476 refused None breach 0 |
| 32 | idle | 4550 | 6 | 3:3627 4:542 5:315 6:2217 7:30179 8:137220 | fresh 4 forced 4 tainted 476 refused None breach 0 |
| 33 | end | 4560 | 6 | 3:3627 4:541 5:315 6:2216 7:30170 8:137225 | fresh 4 forced 4 tainted 476 refused None breach 0 |
| 34 | dropped | 4573 | 6 | 3:647 4:308 5:278 6:356 7:1953 8:56394 | fresh 4 forced 4 tainted 476 refused None breach 0 |


### §7 The bound per machine size (K = 512 whole pageblocks per 1 GiB region, r = 32; boot taint kept at 3 regions; peak excl. the page_owner observer)

Scenario *working-set*: slab, bdev metadata cache, pipe and "other" stay at the measured size; user page tables and boot-static tables scale with RAM; kernel stacks, percpu, vmalloc, kernel page tables and network page frags scale with cpus (connections taken ∝ cpus). Scenario *ram-filling*: additionally the reclaimable caches (reclaimable slab, bdev metadata cache, unmovable file pages) scale with RAM.

**Reference: Rik van Riel's observed level** — 13.1 % of the machine non-movable after 53 days (B.3.1), evaluated as `peak` directly:

| machine | input | peak pages | peak blocks | tainted ≤ boot + ⌈peak/K⌉ | 1 GiB-capable (K) | tainted ≤ boot + ⌈peak/r⌉, r = 32 | 1 GiB-capable (r = 32) | r* for M/8 free regions |
|---|---|---|---|---|---|---|---|---|
| 8 GiB | 13.1 % of RAM | 274,726 | 537 | 3 + 2 = 5 | 3 of 8 | 3 + 17 = 20 (vacuous) | 0 of 8 | 135 blocks (270 MiB, 26 % of a region) |
| 256 GiB | 13.1 % of RAM | 8,791,261 | 17,171 | 3 + 34 = 37 | 219 of 256 | 3 + 537 = 540 (vacuous) | 0 of 256 | 78 blocks (156 MiB, 15 % of a region) |
| 765 GiB | 13.1 % of RAM | 26,270,760 | 51,311 | 3 + 101 = 104 | 661 of 765 | 3 + 1604 = 1607 (vacuous) | 0 of 765 | 77 blocks (154 MiB, 15 % of a region) |

**`basepeakweb`/run1** — guest 7908 MB / 8 cpus; measured peak 92,873 pages (363 MB, 4.59 % of RAM) at census load n=23; reclaimable share (recl. slab + bdev cache) 58 %

| machine | scenario | peak pages | % of RAM | peak blocks | tainted ≤ boot + ⌈peak/K⌉ | 1 GiB-capable (K) | tainted ≤ boot + ⌈peak/r⌉, r = 32 | 1 GiB-capable (r = 32) | r* for M/8 free regions |
|---|---|---|---|---|---|---|---|---|---|
| 8 GiB / 8 cpu | working-set | 93,196 | 4.44 % | 183 | 3 + 1 = 4 | 4 of 8 | 3 + 6 = 9 (vacuous) | 0 of 8 | 46 blocks (92 MiB, 9 % of a region) |
| 8 GiB / 8 cpu | ram-filling | 95,119 | 4.54 % | 186 | 3 + 1 = 4 | 4 of 8 | 3 + 6 = 9 (vacuous) | 0 of 8 | 47 blocks (94 MiB, 9 % of a region) |
| 256 GiB / 64 cpu | working-set | 428,153 | 0.64 % | 837 | 3 + 2 = 5 | 251 of 256 | 3 + 27 = 30 | 226 of 256 | 4 blocks (8 MiB, 1 % of a region) |
| 256 GiB / 64 cpu | ram-filling | 2,147,224 | 3.20 % | 4,194 | 3 + 9 = 12 | 244 of 256 | 3 + 132 = 135 | 121 of 256 | 19 blocks (38 MiB, 4 % of a region) |
| 765 GiB / 128 cpu | working-set | 1,073,680 | 0.54 % | 2,098 | 3 + 5 = 8 | 757 of 765 | 3 + 66 = 69 | 696 of 765 | 4 blocks (8 MiB, 1 % of a region) |
| 765 GiB / 128 cpu | ram-filling | 6,317,057 | 3.15 % | 12,339 | 3 + 25 = 28 | 737 of 765 | 3 + 386 = 389 | 376 of 765 | 19 blocks (38 MiB, 4 % of a region) |

- 765 GiB, *working-set*: boot-static 2.3 GiB (57 %), pagetable 1.1 GiB (26 %), net-pagefrag 0.2 GiB (6 %), slab-reclaimable 0.2 GiB (5 %), kernel-stack 0.1 GiB (3 %), slab-unreclaimable 0.1 GiB (2 %)

- 765 GiB, *ram-filling*: slab-reclaimable 20.2 GiB (84 %), boot-static 2.3 GiB (10 %), pagetable 1.1 GiB (4 %), net-pagefrag 0.2 GiB (1 %), kernel-stack 0.1 GiB (1 %), slab-unreclaimable 0.1 GiB (0 %)

**`basepeakkv`/run1** — guest 7908 MB / 8 cpus; measured peak 25,705 pages (100 MB, 1.27 % of RAM) at census load n=17; reclaimable share (recl. slab + bdev cache) 23 %

| machine | scenario | peak pages | % of RAM | peak blocks | tainted ≤ boot + ⌈peak/K⌉ | 1 GiB-capable (K) | tainted ≤ boot + ⌈peak/r⌉, r = 32 | 1 GiB-capable (r = 32) | r* for M/8 free regions |
|---|---|---|---|---|---|---|---|---|---|
| 8 GiB / 8 cpu | working-set | 26,040 | 1.24 % | 51 | 3 + 1 = 4 | 4 of 8 | 3 + 2 = 5 | 3 of 8 | 13 blocks (26 MiB, 3 % of a region) |
| 8 GiB / 8 cpu | ram-filling | 26,261 | 1.25 % | 52 | 3 + 1 = 4 | 4 of 8 | 3 + 2 = 5 | 3 of 8 | 13 blocks (26 MiB, 3 % of a region) |
| 256 GiB / 64 cpu | working-set | 339,701 | 0.51 % | 664 | 3 + 2 = 5 | 251 of 256 | 3 + 21 = 24 | 232 of 256 | 4 blocks (8 MiB, 1 % of a region) |
| 256 GiB / 64 cpu | ram-filling | 537,300 | 0.80 % | 1,050 | 3 + 3 = 6 | 250 of 256 | 3 + 33 = 36 | 220 of 256 | 5 blocks (10 MiB, 1 % of a region) |
| 765 GiB / 128 cpu | working-set | 970,617 | 0.48 % | 1,896 | 3 + 4 = 7 | 758 of 765 | 3 + 60 = 63 | 702 of 765 | 3 blocks (6 MiB, 1 % of a region) |
| 765 GiB / 128 cpu | ram-filling | 1,573,317 | 0.78 % | 3,073 | 3 + 7 = 10 | 755 of 765 | 3 + 97 = 100 | 665 of 765 | 5 blocks (10 MiB, 1 % of a region) |

- 765 GiB, *working-set*: boot-static 2.3 GiB (63 %), pagetable 1.2 GiB (32 %), net-pagefrag 0.1 GiB (1 %), kernel-stack 0.0 GiB (1 %), slab-unreclaimable 0.0 GiB (1 %), slab-reclaimable 0.0 GiB (0 %)

- 765 GiB, *ram-filling*: boot-static 2.3 GiB (39 %), slab-reclaimable 1.7 GiB (28 %), pagetable 1.2 GiB (20 %), bdev-cache 0.5 GiB (9 %), filemap-unmovable 0.1 GiB (2 %), net-pagefrag 0.1 GiB (1 %)

**`basepeakbuild`/run1** — guest 7908 MB / 8 cpus; measured peak 183,845 pages (718 MB, 9.08 % of RAM) at census load n=12; reclaimable share (recl. slab + bdev cache) 87 %

| machine | scenario | peak pages | % of RAM | peak blocks | tainted ≤ boot + ⌈peak/K⌉ | 1 GiB-capable (K) | tainted ≤ boot + ⌈peak/r⌉, r = 32 | 1 GiB-capable (r = 32) | r* for M/8 free regions |
|---|---|---|---|---|---|---|---|---|---|
| 8 GiB / 8 cpu | working-set | 184,102 | 8.78 % | 360 | 3 + 1 = 4 | 4 of 8 | 3 + 12 = 15 (vacuous) | 0 of 8 | 90 blocks (180 MiB, 18 % of a region) |
| 8 GiB / 8 cpu | ram-filling | 189,835 | 9.05 % | 371 | 3 + 1 = 4 | 4 of 8 | 3 + 12 = 15 (vacuous) | 0 of 8 | 93 blocks (186 MiB, 18 % of a region) |
| 256 GiB / 64 cpu | working-set | 423,668 | 0.63 % | 828 | 3 + 2 = 5 | 251 of 256 | 3 + 26 = 29 | 227 of 256 | 4 blocks (8 MiB, 1 % of a region) |
| 256 GiB / 64 cpu | ram-filling | 5,549,179 | 8.27 % | 10,839 | 3 + 22 = 25 | 231 of 256 | 3 + 339 = 342 (vacuous) | 0 of 256 | 50 blocks (100 MiB, 10 % of a region) |
| 765 GiB / 128 cpu | working-set | 906,049 | 0.45 % | 1,770 | 3 + 4 = 7 | 758 of 765 | 3 + 56 = 59 | 706 of 765 | 3 blocks (6 MiB, 1 % of a region) |
| 765 GiB / 128 cpu | ram-filling | 16,539,491 | 8.25 % | 32,304 | 3 + 64 = 67 | 698 of 765 | 3 + 1010 = 1013 (vacuous) | 0 of 765 | 49 blocks (98 MiB, 10 % of a region) |

- 765 GiB, *working-set*: boot-static 2.3 GiB (67 %), slab-reclaimable 0.5 GiB (14 %), pagetable 0.4 GiB (11 %), bdev-cache 0.1 GiB (4 %), slab-unreclaimable 0.1 GiB (2 %), kernel-stack 0.0 GiB (1 %)

- 765 GiB, *ram-filling*: slab-reclaimable 47.9 GiB (76 %), bdev-cache 12.3 GiB (19 %), boot-static 2.3 GiB (4 %), pagetable 0.4 GiB (1 %), slab-unreclaimable 0.1 GiB (0 %), kernel-stack 0.0 GiB (0 %)

**`basepeakmix`/run1** — guest 7908 MB / 8 cpus; measured peak 31,593 pages (123 MB, 1.56 % of RAM) at census load n=22; reclaimable share (recl. slab + bdev cache) 25 %

| machine | scenario | peak pages | % of RAM | peak blocks | tainted ≤ boot + ⌈peak/K⌉ | 1 GiB-capable (K) | tainted ≤ boot + ⌈peak/r⌉, r = 32 | 1 GiB-capable (r = 32) | r* for M/8 free regions |
|---|---|---|---|---|---|---|---|---|---|
| 8 GiB / 8 cpu | working-set | 31,958 | 1.52 % | 63 | 3 + 1 = 4 | 4 of 8 | 3 + 2 = 5 | 3 of 8 | 16 blocks (32 MiB, 3 % of a region) |
| 8 GiB / 8 cpu | ram-filling | 32,246 | 1.54 % | 63 | 3 + 1 = 4 | 4 of 8 | 3 + 2 = 5 | 3 of 8 | 16 blocks (32 MiB, 3 % of a region) |
| 256 GiB / 64 cpu | working-set | 385,820 | 0.57 % | 754 | 3 + 2 = 5 | 251 of 256 | 3 + 24 = 27 | 229 of 256 | 4 blocks (8 MiB, 1 % of a region) |
| 256 GiB / 64 cpu | ram-filling | 642,929 | 0.96 % | 1,256 | 3 + 3 = 6 | 250 of 256 | 3 + 40 = 43 | 213 of 256 | 6 blocks (12 MiB, 1 % of a region) |
| 765 GiB / 128 cpu | working-set | 1,086,923 | 0.54 % | 2,123 | 3 + 5 = 8 | 757 of 765 | 3 + 67 = 70 | 695 of 765 | 4 blocks (8 MiB, 1 % of a region) |
| 765 GiB / 128 cpu | ram-filling | 1,871,140 | 0.93 % | 3,655 | 3 + 8 = 11 | 754 of 765 | 3 + 115 = 118 | 647 of 765 | 6 blocks (12 MiB, 1 % of a region) |

- 765 GiB, *working-set*: boot-static 2.3 GiB (56 %), pagetable 1.5 GiB (37 %), kernel-stack 0.2 GiB (5 %), slab-unreclaimable 0.0 GiB (1 %), slab-reclaimable 0.0 GiB (1 %), percpu 0.0 GiB (0 %)

- 765 GiB, *ram-filling*: slab-reclaimable 2.4 GiB (34 %), boot-static 2.3 GiB (32 %), pagetable 1.5 GiB (21 %), bdev-cache 0.6 GiB (8 %), kernel-stack 0.2 GiB (3 %), slab-unreclaimable 0.0 GiB (0 %)

**`basepeakbuild-32g`/run1** — guest 32008 MB / 8 cpus; measured peak 259,996 pages (1016 MB, 3.17 % of RAM) at census load n=13; reclaimable share (recl. slab + bdev cache) 89 %

| machine | scenario | peak pages | % of RAM | peak blocks | tainted ≤ boot + ⌈peak/K⌉ | 1 GiB-capable (K) | tainted ≤ boot + ⌈peak/r⌉, r = 32 | 1 GiB-capable (r = 32) | r* for M/8 free regions |
|---|---|---|---|---|---|---|---|---|---|
| 8 GiB / 8 cpu | working-set | 253,158 | 12.07 % | 495 | 3 + 1 = 4 | 4 of 8 | 3 + 16 = 19 (vacuous) | 0 of 8 | 124 blocks (248 MiB, 24 % of a region) |
| 8 GiB / 8 cpu | ram-filling | 80,288 | 3.83 % | 157 | 3 + 1 = 4 | 4 of 8 | 3 + 5 = 8 (vacuous) | 0 of 8 | 40 blocks (80 MiB, 8 % of a region) |
| 256 GiB / 64 cpu | working-set | 335,439 | 0.50 % | 656 | 3 + 2 = 5 | 251 of 256 | 3 + 21 = 24 | 232 of 256 | 3 blocks (6 MiB, 1 % of a region) |
| 256 GiB / 64 cpu | ram-filling | 2,005,931 | 2.99 % | 3,918 | 3 + 8 = 11 | 245 of 256 | 3 + 123 = 126 | 130 of 256 | 18 blocks (36 MiB, 4 % of a region) |
| 765 GiB / 128 cpu | working-set | 495,794 | 0.25 % | 969 | 3 + 2 = 5 | 760 of 765 | 3 + 31 = 34 | 731 of 765 | 2 blocks (4 MiB, 0 % of a region) |
| 765 GiB / 128 cpu | ram-filling | 5,949,639 | 2.97 % | 11,621 | 3 + 23 = 26 | 739 of 765 | 3 + 364 = 367 | 398 of 765 | 18 blocks (36 MiB, 4 % of a region) |

- 765 GiB, *working-set*: boot-static 0.8 GiB (44 %), slab-reclaimable 0.6 GiB (29 %), bdev-cache 0.3 GiB (18 %), slab-unreclaimable 0.1 GiB (3 %), kernel-stack 0.0 GiB (2 %), pagetable 0.0 GiB (2 %)

- 765 GiB, *ram-filling*: slab-reclaimable 13.5 GiB (59 %), bdev-cache 8.2 GiB (36 %), boot-static 0.8 GiB (4 %), slab-unreclaimable 0.1 GiB (0 %), kernel-stack 0.0 GiB (0 %), pagetable 0.0 GiB (0 %)

