### Per region, `p0-boot` → `pA-aged` (page_owner non-movable pages / blocks; content view blocks)

| run | region | po pages boot → aged (Δ) | po blocks boot → aged (Δ) | content blocks boot → aged (Δ) | aged block labels |
|---|---|---|---|---|---|
| `baseagecap/run1` | 3 | 512 → 516 (+4) | 1 → 2 (+1) | 33 → 34 (+1) | C1 U1 |
| `baseagecap/run1` | 4 | 58694 → 58074 (-620) | 147 → 154 (+7) | 203 → 182 (-21) | R13 U141 |
| `baseagecap/run1` | 5 | 0 → 1147 (+1147) | 0 → 19 (+19) | 0 → 49 (+49) | R4 U15 |
| `baseagecap/run1` | 6 | 0 → 630 (+630) | 0 → 14 (+14) | 0 → 58 (+58) | R6 U8 |
| `baseagecap/run1` | 7 | 0 → 997 (+997) | 0 → 23 (+23) | 0 → 64 (+64) | R8 U15 |
| `baseagecap/run1` | 8 | 0 → 286 (+286) | 0 → 6 (+6) | 84 → 253 (+169) | R3 U3 |
| `baseagecap/run1` | **ZONE_NORMAL total** | Δ +2440 pages | Δ +69 blocks | Δ +319 content blocks | regions with po pages: 2 → 6 (ZONE_NORMAL 1 → 5) |
| `baseagecap/run2` | 1 | 0 → 8 (+8) | 0 → 1 (+1) | 29 → 30 (+1) | U1 |
| `baseagecap/run2` | 4 | 58644 → 58420 (-224) | 145 → 161 (+16) | 198 → 176 (-22) | R15 U146 |
| `baseagecap/run2` | 5 | 0 → 807 (+807) | 0 → 14 (+14) | 0 → 45 (+45) | R4 U10 |
| `baseagecap/run2` | 6 | 0 → 969 (+969) | 0 → 20 (+20) | 0 → 47 (+47) | R7 U13 |
| `baseagecap/run2` | 7 | 0 → 689 (+689) | 0 → 17 (+17) | 0 → 57 (+57) | R8 U9 |
| `baseagecap/run2` | 8 | 0 → 139 (+139) | 0 → 3 (+3) | 84 → 240 (+156) | R1 U2 |
| `baseagecap/run2` | **ZONE_NORMAL total** | Δ +2380 pages | Δ +70 blocks | Δ +283 content blocks | regions with po pages: 2 → 7 (ZONE_NORMAL 1 → 5) |
| `steeragecap/run1` | 3 | 512 → 517 (+5) | 1 → 3 (+2) | 33 → 35 (+2) | C1 R1 U1 |
| `steeragecap/run1` | 4 | 0 → 238 (+238) | 0 → 5 (+5) | 59 → 21 (-38) | U5 |
| `steeragecap/run1` | 5 | 0 → 28 (+28) | 0 → 1 (+1) | 0 → 17 (+17) | U1 |
| `steeragecap/run1` | 6 | 0 → 1490 (+1490) | 0 → 29 (+29) | 0 → 50 (+50) | R10 U19 |
| `steeragecap/run1` | 7 | 0 → 441 (+441) | 0 → 9 (+9) | 0 → 57 (+57) | R7 U2 |
| `steeragecap/run1` | 8 | 58772 → 58935 (+163) | 146 → 172 (+26) | 230 → 375 (+145) | R16 U156 |
| `steeragecap/run1` | **ZONE_NORMAL total** | Δ +2360 pages | Δ +70 blocks | Δ +231 content blocks | regions with po pages: 2 → 6 (ZONE_NORMAL 1 → 5) |
| `steeragecap/run2` | 3 | 512 → 516 (+4) | 1 → 2 (+1) | 33 → 34 (+1) | C1 U1 |
| `steeragecap/run2` | 4 | 0 → 724 (+724) | 0 → 12 (+12) | 58 → 48 (-10) | R1 U11 |
| `steeragecap/run2` | 5 | 0 → 207 (+207) | 0 → 6 (+6) | 0 → 46 (+46) | R4 U2 |
| `steeragecap/run2` | 6 | 0 → 473 (+473) | 0 → 10 (+10) | 0 → 46 (+46) | R5 U5 |
| `steeragecap/run2` | 7 | 0 → 744 (+744) | 0 → 19 (+19) | 0 → 45 (+45) | R9 U10 |
| `steeragecap/run2` | 8 | 58802 → 59028 (+226) | 147 → 175 (+28) | 231 → 380 (+149) | R20 U155 |
| `steeragecap/run2` | **ZONE_NORMAL total** | Δ +2374 pages | Δ +75 blocks | Δ +276 content blocks | regions with po pages: 2 → 6 (ZONE_NORMAL 1 → 5) |
| `steerpackagecap/run1` | 3 | 512 → 517 (+5) | 1 → 3 (+2) | 33 → 35 (+2) | C1 U2 |
| `steerpackagecap/run1` | 4 | 0 → 31 (+31) | 0 → 1 (+1) | 58 → 45 (-13) | U1 |
| `steerpackagecap/run1` | 5 | 0 → 288 (+288) | 0 → 7 (+7) | 0 → 58 (+58) | R6 U1 |
| `steerpackagecap/run1` | 6 | 0 → 838 (+838) | 0 → 12 (+12) | 0 → 48 (+48) | R2 U10 |
| `steerpackagecap/run1` | 7 | 0 → 1117 (+1117) | 0 → 23 (+23) | 0 → 64 (+64) | R9 U14 |
| `steerpackagecap/run1` | 8 | 58752 → 59119 (+367) | 147 → 162 (+15) | 231 → 356 (+125) | R15 U147 |
| `steerpackagecap/run1` | **ZONE_NORMAL total** | Δ +2641 pages | Δ +58 blocks | Δ +282 content blocks | regions with po pages: 2 → 6 (ZONE_NORMAL 1 → 5) |
| `steerpackagecap/run2` | 3 | 512 → 515 (+3) | 1 → 3 (+2) | 33 → 35 (+2) | C1 U2 |
| `steerpackagecap/run2` | 4 | 0 → 366 (+366) | 0 → 8 (+8) | 55 → 41 (-14) | U8 |
| `steerpackagecap/run2` | 5 | 0 → 799 (+799) | 0 → 10 (+10) | 0 → 38 (+38) | R1 U9 |
| `steerpackagecap/run2` | 6 | 0 → 351 (+351) | 0 → 6 (+6) | 0 → 43 (+43) | R4 U2 |
| `steerpackagecap/run2` | 7 | 0 → 888 (+888) | 0 → 23 (+23) | 0 → 64 (+64) | R15 U8 |
| `steerpackagecap/run2` | 8 | 58763 → 58988 (+225) | 145 → 160 (+15) | 229 → 378 (+149) | R12 U148 |
| `steerpackagecap/run2` | **ZONE_NORMAL total** | Δ +2629 pages | Δ +62 blocks | Δ +280 content blocks | regions with po pages: 2 → 6 (ZONE_NORMAL 1 → 5) |

### Sites whose page count changed in the same direction in every run (`top_nonmovable_sites`, top 40 only — a site that leaves the top 40 reads as 0)

| site (page type \| first frames) | boot pages (median) | aged pages (median) | Δ median | runs |
|---|---|---|---|---|
| `Reclaimable | alloc_inode <- iget_locked <- kernfs_get_inode` | 1056 | 0 | -1052 | 6 |
| `Reclaimable | alloc_buffer_head <- __getblk_slow <- bdev_getblk` | 1039 | 0 | -1039 | 6 |
| `Unmovable | filemap_alloc_folio_noprof.part.0 <- __filemap_get_folio_mpol <- __getblk_slow` | 897 | 1757 | +863 | 6 |
| `Unmovable | copy_process <- kernel_clone <- __do_sys_clone3` | 0 | 622 | +622 | 6 |
| `Unmovable | register_dummy_stack <- init_page_owner <- page_ext_init` | 0 | 521 | +521 | 6 |
| `Unmovable | alloc_vmap_area <- __get_vm_area_node <- copy_process` | 0 | 454 | +454 | 6 |
| `Unmovable | sve_alloc <- do_sve_acc <- el0_sve_acc` | 0 | 448 | +448 | 6 |
| `Reclaimable | __d_alloc <- d_alloc_parallel <- __lookup_slow` | 447 | 147 | -304 | 6 |
| `Unmovable | vmap_small_pages_range_noflush <- __vmap_pages_range_noflush <- copy_process` | 0 | 267 | +267 | 6 |
| `Reclaimable | alloc_buffer_head <- create_empty_buffers <- ext4_block_write_begin` | 0 | 239 | +239 | 6 |
| `Unmovable | filemap_alloc_folio_noprof.part.0 <- __filemap_get_folio_mpol <- ext4_mb_init_group` | 236 | 0 | -236 | 6 |
| `Reclaimable | __d_alloc <- d_alloc_parallel <- lookup_open` | 235 | 0 | -235 | 6 |
| `Reclaimable | alloc_buffer_head <- jbd2_journal_write_metadata_buffer <- jbd2_journal_commit_transaction` | 0 | 235 | +235 | 6 |
| `Unmovable | alloc_slab_obj_exts <- __memcg_slab_post_alloc_hook <- alloc_buffer_head` | 0 | 228 | +228 | 6 |
| `Unmovable | bio_alloc_bioset <- __bh_submit <- __block_write_full_folio` | 0 | 198 | +198 | 6 |
| `Unmovable | __prefill_sheaf_pfmemalloc <- kmem_cache_prefill_sheaf <- mas_preallocate` | 0 | 172 | +172 | 6 |
| `Unmovable | mempool_alloc_slab <- mempool_alloc_noprof <- sg_pool_alloc` | 172 | 0 | -166 | 6 |
| `Unmovable | filemap_alloc_folio_noprof.part.0 <- filemap_alloc_folio_noprof <- page_cache_ra_unbounded` | 160 | 0 | -160 | 6 |
| `Unmovable | bio_alloc_bioset <- ext4_bio_write_folio <- mpage_submit_folio` | 0 | 144 | +144 | 6 |
| `Unmovable | its_alloc_pages_node <- its_allocate_pending_table <- its_init` | 128 | 0 | -128 | 6 |

### Phase-A claims by non-movable requests (`extfrag.raw.gz`, change_ownership=1), by task and 1 GiB region

| run | claims | by region | stress-ng (vm/fork/pthread workers) | bash (the tree loop) | dd / cat / compile tools / other |
|---|---|---|---|---|---|
| `baseagecap/run1` | 401 | 1:59 2:52 3:43 4:34 5:71 6:67 7:52 8:23 | 319 | 43 | 39 |
| `baseagecap/run2` | 399 | 1:43 2:45 3:61 4:42 5:64 6:68 7:53 8:23 | 338 | 35 | 26 |
| `steeragecap/run1` | 382 | 3:137 4:7 5:5 6:80 7:10 8:143 | 319 | 33 | 30 |
| `steeragecap/run2` | 398 | 3:159 4:16 5:6 6:9 7:78 8:130 | 351 | 19 | 28 |
| `steerpackagecap/run1` | 784 | 1:2 3:329 4:22 5:20 6:27 7:137 8:247 | 683 | 48 | 53 |
| `steerpackagecap/run2` | 842 | 1:1 3:330 4:24 5:40 6:26 7:159 8:262 | 736 | 52 | 54 |
