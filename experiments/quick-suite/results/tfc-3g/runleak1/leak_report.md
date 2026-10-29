# Leak analysis: `results/tfc-3g/runleak1`

vmemmap base derived from 1101 paired claim events: `0xfffffdffbf000000` (1808 pairs, 2 distinct candidates). Trace: 6185096 extfrag events, 1865 relabel events, 661 unreserve_highatomic_pageblock calls.

## Relabel events by new label and caller

| new label | caller chain (after set_pageblock_migratetype) | events | phases |
|---|---|---|---|
| Reclaimable | `__rmqueue_pcplist <- get_page_from_freelist <- __alloc_frozen_pages_noprof` | 1162 | {'p1': 1162} |
| Movable | `__rmqueue_pcplist <- get_page_from_freelist <- __alloc_frozen_pages_noprof` | 461 | {'p2': 22, 'p4': 436, 'p5': 3} |
| Unmovable | `__rmqueue_pcplist <- get_page_from_freelist <- __alloc_frozen_pages_noprof` | 162 | {'p1': 120, 'p4': 42} |
| Movable | `__isolate_free_page <- compaction_alloc <- migrate_pages_batch` | 37 | {'p4': 1, 'p5': 36} |
| Movable | `get_page_from_freelist <- __alloc_frozen_pages_noprof <- alloc_pages_mpol` | 23 | {'p2': 10, 'p4': 13} |
| Movable | `__isolate_free_page <- isolate_freepages_block <- compaction_alloc` | 13 | {'p4': 3, 'p5': 10} |
| Reclaimable | `free_pcppages_bulk <- free_frozen_page_commit <- free_unref_folios` | 3 | {'p4': 3} |
| Movable | `free_pcppages_bulk <- free_frozen_page_commit <- free_unref_folios` | 2 | {'p5': 2} |
| Reclaimable | `free_pcppages_bulk <- free_frozen_page_commit <- __free_frozen_pages` | 1 | {'p1': 1} |
| Reclaimable | `free_pcppages_bulk <- drain_pages_zone <- __drain_all_pages` | 1 | {'p1': 1} |

## Dump `p6-end`: 2014 non-movable pages in Movable-labelled blocks (2014 records, 71 blocks)

* migrated into the block by compaction/migration (page_owner keeps the allocation-time type; LRU content, not a label leak): 2014 pages in 71 blocks, reasons {'compaction': 2014}
* allocated in place (label-leak candidates, analysed below): 0 pages in 0 blocks

Allocation call sites of the migrated pages (records):
-  1941  `Unmovable | filemap_alloc_folio_noprof.part.0 <- __filemap_get_folio_mpol <- __getblk_slow`
-    40  `Unmovable | filemap_alloc_folio_noprof.part.0 <- filemap_alloc_folio_noprof <- page_cache_ra_unbounded`
-    32  `Unmovable | filemap_alloc_folio_noprof.part.0 <- __filemap_get_folio_mpol <- ext4_mb_init_group`
-     1  `Unmovable | filemap_alloc_folio_noprof.part.0 <- filemap_alloc_folio_noprof <- page_cache_ra_order`

| block | pfn range | pages | alloc ts range (s) | pid/comm (top) | top sites | label history (ts: label via caller) | traced steals into block by non-movable | verdict |
|---|---|---|---|---|---|---|---|---|

Pages by verdict: {}

Allocation call sites of the leaked (non-migrated) pages (records):

Allocating tasks (records): []

Allocation phase (records): {}
