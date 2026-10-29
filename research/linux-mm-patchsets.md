# linux-mm patchsets on pageblock anti-fragmentation, pcp lists and 1GB allocation

Research notes for a Lean 4 specification of the Linux page allocator's
anti-fragmentation machinery. Compiled 2026-10-29 against the local
kernel tree `/home/ziy/workspace1/repos/linux` at tag **v7.3** (released
2026-10-18; v7.3-rc1 was 2026-08-30).

All mailing-list content below is quoted as *data*. Anything I could not
confirm from a primary source is marked **UNVERIFIED**.

## 0. Sources and method

### 0.1 Primary source: local semcode linux-mm archive

`/home/ziy/workspace1/semcode_db` (full linux-mm archive, 604,163 mails,
1997..2026-10-28). Every thread discussed here was dumped in full
(`--thread -v`) to `research/mail/<name>.txt`; the exact query is the first
line of each dump. Enumeration queries that produced the series list:

```
semcode -d /home/ziy/workspace1/semcode_db -q "lore -f hannes -s 'pcp|pageblock|page_alloc' --since 2023-06-01 --limit 200"
semcode -d /home/ziy/workspace1/semcode_db -q "lore -f hannes -s '^\[(RFC|PATCH)[^]]*\b0+/' --since 2023-01-01 --limit 500"
semcode -d /home/ziy/workspace1/semcode_db -q "lore -f hannes -s '^\[(RFC |)PATCH[^]]*\] ' --since 2024-06-01 --limit 1000"   # top-level postings only
semcode -d /home/ziy/workspace1/semcode_db -q "lore -f riel -s '^\[(RFC|PATCH)[^]]*\b0+/' --since 2024-01-01 --limit 500"
semcode -d /home/ziy/workspace1/semcode_db -q "lore -f riel -s '^\[(RFC |)PATCH[^]]*\] ' --since 2024-06-01 --limit 1000"
semcode -d /home/ziy/workspace1/semcode_db -q "lore -s 'freelist migratetype hygiene' --limit 300"
semcode -d /home/ziy/workspace1/semcode_db -q "lore -s 'superpageblock' --limit 300"
semcode -d /home/ziy/workspace1/semcode_db -q "lore -s 'TAO|THP allocator optimizations' --since 2024-01-01 --limit 300"
semcode -d /home/ziy/workspace1/semcode_db -q "lore -f 'ziy@nvidia.com|zi.yan@sent.com' -s '^\[(RFC |)PATCH[^]]*\] ' -s 'pageblock|MAX_PAGE_ORDER|MAX_ORDER|1GB|migratetype|isolat|compaction' --since 2023-01-01 --limit 500"
semcode -d /home/ziy/workspace1/semcode_db -q "lore -s 'pageblocks migrate type on coalescing' --limit 50"
semcode -d /home/ziy/workspace1/semcode_db -q "lore -s 'Clarify some migratetype fallback' --limit 50"
semcode -d /home/ziy/workspace1/semcode_db -q "lore -f yuzhao -s 'highatomic' --limit 50"
semcode -d /home/ziy/workspace1/semcode_db -q "lore -f hannes -s 'pcp|pageblock|buddy' --since 2026-08-01 --limit 100"      # -> no newer pcp-buddy posting through 2026-10-28
semcode -d /home/ziy/workspace1/semcode_db -q "lore -s 'gigablock|superpageblock|non-movable|movable pageblock' --since 2026-09-01 --limit 100"
```

Merge status comes from the v7.3 git tree (`git log --author=... -- mm/page_alloc.c`,
`git merge-base --is-ancestor <sha> <tag>`).

### 0.2 Web fallback

`lore.kernel.org` answered **HTTP 403** to every request from this host
(search, thread and mbox URLs; both curl and the WebFetch tool), so lore
was not usable. Substitutes:

* patchwork.kernel.org REST API (`/api/1.2/covers/?project=linux-mm&q=...`)
  for cover-letter enumeration cross-checks, and
  `.../project/linux-mm/cover/<msgid>/mbox/` for raw cover letters
  (saved in `research/mail/patchwork-raw/`; used for the 00/45 cover whose
  semcode body is truncated at the top).
* patchew.org `/linux/<msgid>/mbox` for the patch-only mboxes of the two
  2026 series (`research/mail/*.mbox`).
* https://linux-mm.org/GigaBlocks (rev 6, 2026-10-04) saved as
  `patchwork-raw/gigablocks.{html,txt}`; this is Rik van Riel's design
  document for the October 2026 prototype and is quoted extensively in B.3.
* One WebSearch confirmed the two 2026 message-ids before semcode was
  available; everything else is from semcode.

Lore URLs are given in the canonical form
`https://lore.kernel.org/linux-mm/<message-id>/` even though they were not
fetchable from here.

### 0.3 Archive index (research/mail/)

| file | thread |
|---|---|
| A0-hannes-2023-07-consume-cma-space-first.txt | 20230726145304.1319046-1-hannes@cmpxchg.org |
| A1-hannes-2023-04-reliable-huge-page-allocator-rfc-v1.txt | 20230418191313.268131-1-hannes@cmpxchg.org (76 msgs) |
| A2-hannes-2023-08-freelist-migratetype-hygiene-v1.txt | 20230821183733.106619-1-hannes@cmpxchg.org |
| A2-hannes-2023-09-freelist-migratetype-hygiene-v2.txt | 20230911195023.247694-1-hannes@cmpxchg.org (83 msgs) |
| A2-hannes-2024-03-freelist-migratetype-hygiene-v3.txt | 20240306041526.892167-1-hannes@cmpxchg.org |
| A2-hannes-2024-03-freelist-migratetype-hygiene-v4.txt | 20240320180429.678181-1-hannes@cmpxchg.org (59 msgs) |
| A3-hannes-2025-02-freelist-hygiene-follow-up.txt | 20250225001023.1494422-1-hannes@cmpxchg.org |
| A4-hannes-2025-03-reliable-huge-page-allocator-defrag_mode.txt | 20250313210647.1314586-1-hannes@cmpxchg.org |
| A5-hannes-2025-04-speed-up-fallbacks-rmqueue_bulk.txt | 20250407180154.63348-1-hannes@cmpxchg.org |
| A6-hannes-2025-04-two-allocator-fixes-6.15.txt | 20250416135142.778933-1-hannes@cmpxchg.org |
| A7-hannes-2025-09-kswapd-thrashing-numa.txt | 20250919162134.1098208-1-hannes@cmpxchg.org |
| A8-hannes-2026-04-pcp-buddy-allocator-rfc.txt | 20260403194526.477775-1-hannes@cmpxchg.org (18 msgs) |
| A9-hannes-2026-06-defrag_mode-reclaim-storms-v1.txt | 20260626182215.1107966-1-hannes@cmpxchg.org |
| A9-hannes-2026-07-defrag_mode-reclaim-storms-v2.txt | 20260722150006.3848560-1-hannes@cmpxchg.org |
| B1-riel-2025-09-cma-balancing-from-reclaim-rfc.txt | 20250915195153.462039-1-fvdl@google.com + 20250925181109.11dd36e5@fangorn |
| B2-riel-2026-04-1GB-superpageblock-allocation-rfc-45.txt | 20260430202233.111010-1-riel@surriel.com (48 msgs) |
| B3-riel-2026-05-reliable-1GB-page-allocation-rfc-40.txt | 20260520150018.2491267-1-riel@surriel.com (57 msgs) |
| B4-riel-2026-10-keep-nonmovable-out-of-movable-pageblocks-rfc.txt | 20261007021250.1665929-1-riel@surriel.com (18 msgs) |
| B5-riel-2026-08-cma-dont-release-pages-in-use-rfc-v3.txt | 20260811132045.5f114772@fangorn |
| B6-usama-2026-02-PUD-1GB-THP-implementation-rfc.txt | 20260202005451.774496-1-usamaarif642@gmail.com (49 msgs) |
| B7-riel-2026-10-reliable-1GB-page-allocation-rfc-prototype.txt | 20261004013657.03a63c4c@fangorn |
| C1-yuzhao-2024-02-TAO-lsfmm-topic.txt | 20240229183436.4110845-1-yuzhao@google.com (32 msgs) |
| C2-kaiyang-2024-03-confining-unmovable-allocations-rfc.txt | 20240320024218.203491-1-kaiyang2@cs.cmu.edu |
| C3-ziyan-2024-08-MIGRATE_ISOLATE-standalone-bit-rfc.txt / ...-v10.txt | 20240828202240.2809740-1-ziy@nvidia.com / 20250617021115.2331563-1-ziy@nvidia.com |
| C4-david-2024-12-rework-splitting-pageblock_order-v2.txt | 20241210102953.218122-1-david@redhat.com |
| C5-vbabka-2026-02-pcp-locking-cleanup.txt | 20260227-b4-pcp-locking-cleanup-v1-0-f7e22e603447@kernel.org |
| C6-joshua-2025-10-batch-free_pcppages_bulk-v5.txt | 20251014145011.3427205-1-joshua.hahnjy@gmail.com |
| C7-yuzhao-2024-10-keep-track-of-free-highatomic-v3.txt | 20241028182653.3420139-1-yuzhao@google.com |
| C8-gordeev-2025-12-change-all-pageblocks-migratetype-on-coalescing.txt | 20251212151457.3898073Add-agordeev@linux.ibm.com |
| C9-jackman-2025-02-clarify-migratetype-fallback-code.txt | 20250214-clarify-steal-v1-1-79dc5adf1b79@google.com |
| C11-jackman-2025-02-lockdep-assertion-pageblock-type-change.txt | 20250227-pageblock-lockdep-v1-1-3701efb331bb@google.com |

`README-thread-index-tool.py` in that directory lists/prints messages of a dump.

## 1. Baseline: the v7.3 allocator rules that the series modify

Needed to state "old rule vs new rule" precisely. Line numbers refer to
`mm/page_alloc.c` in v7.3. v7.3 already contains everything in A.2-A.7, so
for those series the "old rule" is the pre-series kernel (described in each
section) and the "new rule" is what v7.3 does.

### 1.1 State

* `enum migratetype { MIGRATE_UNMOVABLE=0, MIGRATE_MOVABLE=1, MIGRATE_RECLAIMABLE=2,
  MIGRATE_PCPTYPES=3, MIGRATE_HIGHATOMIC=3, [MIGRATE_CMA], [MIGRATE_ISOLATE], MIGRATE_TYPES }`
  (`include/linux/mmzone.h:118`). Since v6.17 (Zi Yan, C.3) MIGRATE_ISOLATE
  is a *standalone pageblock bit* (`PB_migrate_isolate`) layered over the
  3-bit migratetype; `get_pfnblock_migratetype()` returns MIGRATE_ISOLATE when
  the bit is set, otherwise the stored type.
* Per pageblock (`pageblock_order` = 9 on x86-64, 512 pages): a packed
  `pageblock_flags` bitmap word holding `migratetype` (3 bits),
  `PB_compact_skip`, `PB_migrate_isolate`.
* Per zone: `free_area[NR_PAGE_ORDERS].free_list[MIGRATE_TYPES]` (doubly
  linked buddy lists, `nr_free` per order), `zone->lock`, vmstat counters
  `NR_FREE_PAGES`, `NR_FREE_CMA_PAGES`, `NR_FREE_PAGES_BLOCKS` (free pages
  sitting in buddies of order >= pageblock_order; added by defrag_mode),
  `zone->nr_reserved_highatomic`, `zone->nr_free_highatomic`.
* Per CPU per zone: `struct per_cpu_pages` with `lists[NR_PCP_LISTS]` where
  `NR_PCP_LISTS = MIGRATE_PCPTYPES * (PAGE_ALLOC_COSTLY_ORDER+1) + NR_PCP_THP`
  (orders 0..3 x {UNMOVABLE, MOVABLE, RECLAIMABLE} plus two THP lists,
  movable / non-movable), `count`, `high`, `batch`, `free_count`,
  `alloc_factor`, `flags`, protected by `pcp->lock` (spinlock + trylock on
  the free path).
* Fallback preference table (`page_alloc.c:1933`):
  ```c
  static int fallbacks[MIGRATE_PCPTYPES][MIGRATE_PCPTYPES - 1] = {
      [MIGRATE_UNMOVABLE]   = { MIGRATE_RECLAIMABLE, MIGRATE_MOVABLE   },
      [MIGRATE_MOVABLE]     = { MIGRATE_RECLAIMABLE, MIGRATE_UNMOVABLE },
      [MIGRATE_RECLAIMABLE] = { MIGRATE_UNMOVABLE,   MIGRATE_MOVABLE   },
  };
  ```

### 1.2 Free-list type invariant (hygiene series, v6.10) and accounting

Every free-list mutation asserts that the list type equals the pageblock
type of the page (`__add_to_free_list`, `move_to_free_list`,
`__del_page_from_free_list`, page_alloc.c:801-855):

```c
VM_WARN_ONCE(get_pageblock_migratetype(page) != migratetype,
             "page type is %d, passed migratetype is %d (nr=%d)\n", ...);
```

Accounting is done exactly where pages enter/leave a free list
(`account_freepages()`, page_alloc.c:776):
```c
if (is_migrate_isolate(mt)) return;            /* isolated pages are not "free" */
__mod_zone_page_state(zone, NR_FREE_PAGES, nr_pages);
if (is_migrate_cma(mt)) __mod_zone_page_state(zone, NR_FREE_CMA_PAGES, nr_pages);
else if (mt == MIGRATE_HIGHATOMIC) zone->nr_free_highatomic += nr_pages;
```
and `NR_FREE_PAGES_BLOCKS` is adjusted whenever a buddy of
`order >= pageblock_order` that is not isolated enters or leaves a list.

### 1.3 Free (`__free_frozen_pages`, page_alloc.c:2949; `__free_one_page`, :940)

```
free(page, order):
  if order not pcp-allowed (order > 3 and order != HPAGE_PMD_ORDER): __free_pages_ok -> free_one_page (zone->lock, type read under lock)
  mt = get_pfnblock_migratetype(page)            # read WITHOUT zone->lock
  if mt == ISOLATE: free_one_page()               # straight to buddy, type re-read under lock
  if mt is HIGHATOMIC or CMA: mt = MOVABLE        # pcp list index only
  pcp = trylock(local pcp); if fail: free_one_page()
  enqueue on pcp->lists[order_to_pindex(mt, order)]; pcp->count += 1<<order
  if pcp->count >= high: free_pcppages_bulk(to_free)   # under zone->lock, re-reads block type per page
```
Note: the pcp list is keyed by the *current* block type at free time; the
page may sit on a MOVABLE pcp list while the block is later converted. Since
v6.10 the pcp no longer caches a per-page migratetype; `free_pcppages_bulk`
re-reads `get_pfnblock_migratetype()` under `zone->lock` before
`__free_one_page()`, so the zone free list always receives the up-to-date type.

`__free_one_page(page, pfn, zone, order, mt)` under zone->lock:
```
account_freepages(+1<<order, mt)
loop while order < MAX_PAGE_ORDER:
  if compaction_capture(capc, page, order, mt): account(-); return
  buddy = find_buddy_page_pfn(...); if none: break
  if order >= pageblock_order:
      buddy_mt = type(buddy block)
      if mt != buddy_mt and (!mergeable(mt) or !mergeable(buddy_mt)): break   # never merge across CMA/ISOLATE/HIGHATOMIC
  if guard(buddy): clear_page_guard() else __del_page_from_free_list(buddy, order, buddy_mt)
  if buddy_mt != mt: change_pageblock_range(buddy, order, mt)   # all pageblocks of the buddy take mt (fix 7838a4eb8a1d, v7.0)
  page = combined; order++
set_buddy_order; __add_to_free_list(page, order, mt, tail?)
```
Rule: *a merge at or above pageblock_order between two mergeable types
retypes the buddy's pageblocks to the freed page's type*, so the whole
free buddy is homogeneous and a later `expand()` puts remainders on the
right lists.

### 1.4 Allocate (`__rmqueue`, page_alloc.c:2466, under zone->lock)

```
__rmqueue(zone, order, mt, alloc_flags, *mode):
  if CMA and ALLOC_CMA and free_cma > free/2: try __rmqueue_cma_fallback
  switch mode (sticky across an rmqueue_bulk batch):
   NORMAL: page = __rmqueue_smallest(order, mt)  -> return
   CMA:    if ALLOC_CMA: __rmqueue_cma_fallback  -> mode=CMA, return
   CLAIM:  page = __rmqueue_claim(order, mt, flags) -> mode=NORMAL, return
   STEAL:  if !(ALLOC_NOFRAGMENT): page = __rmqueue_steal(order, mt) -> mode=STEAL, return
  return NULL
```
`__rmqueue_claim` scans orders **top-down** from MAX_PAGE_ORDER to
`min_order` (= pageblock_order if ALLOC_NOFRAGMENT and order < pageblock_order,
else order); `find_suitable_fallback(area, order, mt, claimable=true)` walks
`fallbacks[mt]` in preference order and returns FALLBACK_EMPTY / FALLBACK_NOCLAIM
(order no longer claimable -> stop) / a fallback type. Then
`try_to_claim_block()` (page_alloc.c:2298):

```
try_to_claim_block(page, current_order, order, start_type, block_type):
  if current_order >= pageblock_order:
      del from list; change_pageblock_range(page, current_order, start_type); expand; return page   # whole free run claimed
  boost_watermark(zone); wake kswapd if ALLOC_KSWAPD
  if !prep_move_freepages_block(zone, page, &start_pfn, &free_pages, &movable_pages): return NULL  # block straddles zone -> never retype
  alike = (start_type == MOVABLE) ? movable_pages
        : (block_type == MOVABLE) ? pageblock_nr_pages - (free_pages+movable_pages) : 0
  if free_pages + alike >= pageblock_nr_pages/2 or page_group_by_mobility_disabled:
      __move_freepages_block(block_type -> start_type); set_pageblock_migratetype(start_type)
      return __rmqueue_smallest(order, start_type)
  return NULL
```
`should_try_claim_block(order, start_mt)` (page_alloc.c:2217): true if
`order >= pageblock_order/2`, or `start_mt` is UNMOVABLE/RECLAIMABLE, or
mobility grouping is disabled; i.e. **movable requests below
pageblock_order/2 never claim**, non-movable requests always try.

`__rmqueue_steal` scans orders **bottom-up** from `order`, takes the first
page of any fallback type via `page_del_and_expand()` and **leaves the block
type unchanged** (the "pollution" path). It is skipped under ALLOC_NOFRAGMENT.

Highatomic: `reserve_highatomic_pageblock()` converts the block of a
successful `__GFP_HIGH`/ALLOC_HIGHATOMIC allocation to MIGRATE_HIGHATOMIC
(whole-block move, `nr_reserved_highatomic` capped at 1% of managed pages);
`unreserve_highatomic_pageblock()` converts back under pressure;
`compaction_capture()` refuses to hand a `< pageblock_order` buddy from a
MOVABLE block to a non-movable compactor (page_alloc.c:750).

### 1.5 defrag_mode (v6.15+) and the slowpath

`vm.defrag_mode=1` sets ALLOC_NOFRAGMENT on fast and slow paths
(`alloc_flags_nofragment()`, `gfp_to_alloc_flags()`), disables the
"clear NOFRAGMENT when spilling to a remote node / after a fragmented UMA pass"
escapes, and only drops ALLOC_NOFRAGMENT after reclaim+compaction retries
failed (page_alloc.c:5016) or when the caller cannot reclaim at all
(:4922). kswapd/kcompactd target the high watermark in
`NR_FREE_PAGES_BLOCKS` (vmscan.c:6993, compaction.c:2341,2529). Since v7.3
non-movable requests under NOFRAGMENT direct-reclaim/compact at
`max(order, pageblock_order)` (page_alloc.c:4148-4172, A.7).

