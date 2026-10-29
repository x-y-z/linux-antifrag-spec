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

## A. Johannes Weiner: pageblock hygiene, defrag_mode, pcp buddy allocator

Chronology of all of Johannes' allocator series found in the archive
(semcode `lore -f hannes` queries above):

| date | posting | status in v7.3 |
|---|---|---|
| 2023-04-18 | [RFC PATCH 00/26] mm: reliable huge page allocator, `<20230418191313.268131-1-hannes@cmpxchg.org>` | not merged as such; split into A.2 and A.4 |
| 2023-07-26 | [PATCH v2] mm: page_alloc: consume available CMA space first, `<20230726150705.GA1365610@cmpxchg.org>` | dropped after review (Roman Gushchin, Vlastimil) |
| 2023-08-21 / 09-11 / 2024-03-05 / 03-20 | freelist migratetype hygiene v1/v2/v3/v4 | merged **v6.10** |
| 2025-02-24 | [PATCH 0/3] freelist hygiene follow-up `<20250225001023.1494422-1-hannes@cmpxchg.org>` | merged **v6.15** |
| 2025-03-13 | [PATCH 0/5] mm: reliable huge page allocator (defrag_mode) `<20250313210647.1314586-1-hannes@cmpxchg.org>` | merged **v6.15** |
| 2025-04-07 | [PATCH 1/2] speed up fallbacks in rmqueue_bulk(), 2/2 tighten up find_suitable_fallback() `<20250407180154.63348-1-hannes@cmpxchg.org>` | 1/2 **v6.15**, 2/2 **v6.16** |
| 2025-04-16 | [PATCH 0/2] two allocator fixes for 6.15 `<20250416135142.778933-1-hannes@cmpxchg.org>` | **v6.15-rc3** |
| 2025-09-19 | [PATCH] avoid kswapd thrashing due to NUMA restrictions `<20250919162134.1098208-1-hannes@cmpxchg.org>` | **v6.18** |
| 2026-04-03 | [RFC 0/2] mm: page_alloc: pcp buddy allocator `<20260403194526.477775-1-hannes@cmpxchg.org>` | **under development**, no v2 posted as of 2026-10-28 |
| 2026-06-26 / 07-22 | [PATCH 0/4] fix reclaim storms in defrag_mode v1/v2 | merged **v7.3** |

### A.1 (predecessor) [RFC PATCH 00/26] mm: reliable huge page allocator (2023-04-18)

Cover `<20230418191313.268131-1-hannes@cmpxchg.org>`, based on v6.2.
76-message thread (A1-*.txt). Reviewers: Kirill Shutemov, Vlastimil Babka,
Mel Gorman, Matthew Wilcox, David Hildenbrand, Huang Ying.

Problem statement (cover): "In a broad sample of Meta servers, we find that
unmovable allocations make up less than 7% of total memory on average, yet
occupy 34% of the 2M blocks in the system. We also found that this effect
isn't correlated with high uptimes, and that servers can get heavily
fragmented within the first hour of running a workload." Root causes named:
(1) "requests of one migratetype are allowed to fall back into blocks of
another type before reclaim and compaction occur"; (2) reclaim/compaction
are driven with the request order, "most requests are smaller than a
pageblock, this results in partial block freeing and subsequent fallbacks
and type mixing"; these are "self-reinforcing".

Proposal: a neutral `MIGRATE_FREE` block type; "The first allocation to be
placed into such a block claims it exclusively for the allocation's
migratetype. Fallbacks from a different type are no longer allowed ... A
pageblock becomes neutral again only once all its pages have been freed."
Reclaim/compaction produce whole neutral blocks; watermarks apply to neutral
blocks; highatomic and watermark boosting are removed (patches 22-25); only
with CONFIG_COMPACTION. Patch 03 made pageblock_order 2M by default; patch 05
added per-migratetype pcp lists for THPs; patches 06-08 (consolidate free
accounting, claim blocks during compaction capture) later became the hygiene
series.

Review highlights:
* Kirill `<20230418235402.lq7mxrrre2kl6vsf@box.shutemov.name>`: "Sounds like
  this will cause earlier OOM, no? ... how about smaller machines?" and asked
  about the +92% direct compact stalls. Johannes: tradeoff; tested in 2G
  without premature OOM.
* Vlastimil `<7a52f404-175b-5f64-10ec-4b757b1cc3ed@suse.cz>`: suggested a
  runtime tunable "with defaults based on how large the system is", and to
  watch latencies of order-0 allocations "forced to clean up new
  MIGRATE_FREE pageblocks ... that would previously just fallback".
* Mel Gorman `<20230421161156.5jnipnfs4svwwzee@techsingularity.net>`: the
  "sticky pageblock bit" idea was considered before; risks: "all of the
  available MOVABLE pageblocks have at least one pinned page that cannot
  migrate from the allocating context ... the majority of memory is
  UNMOVABLE pageblocks, each of which has a single pagetable page that
  cannot be freed without an OOM kill ... OOM kill with plenty of memory
  free"; asked to split into low-risk and high-risk parts with the absolute
  protection breakable "in OOM situations, kernel command line or sysctl".
* Willy asked whether MOVABLE allocations could be served from UNMOVABLE
  blocks with later migration back out; David Hildenbrand
  `<34138d9a-5439-5875-ea1b-6584b0c87a67@redhat.com>`: with hotunplug in mind,
  "such fragmentation must be allowed to happen to guarantee that memory
  (esp. ZONE_MOVABLE) can be properly evacuated".

Outcome: exactly Mel's split: the bug-fix subset became A.2 (v6.10), the
opt-in policy became A.4 defrag_mode (v6.15, sysctl, fallbacks still allowed
as last resort); MIGRATE_FREE and per-type counters were replaced by the
single `NR_FREE_PAGES_BLOCKS` counter.

### A.2 mm: page_alloc: freelist migratetype hygiene (v1 2023-08-21 ... v4 2024-03-20) — merged v6.10

Versions:
* v1 [PATCH 0/8] 2023-08-21 `<20230821183733.106619-1-hannes@cmpxchg.org>` (based v6.5-rc7)
* v2 [PATCH V2 0/6] 2023-09-11 `<20230911195023.247694-1-hannes@cmpxchg.org>` (v6.6-rc1; dropped the get_pfnblock_migratetype patchlet, pcp-bypass fix broken out as `<20230911181108.GA104295@cmpxchg.org>` = commit 7b086755fb8c, v6.6)
* v3 [PATCH V3 01/10] 2024-03-05 `<20240306041526.892167-1-hannes@cmpxchg.org>` (cover was mis-numbered "01/10")
* v4 [PATCH V4 00/10] 2024-03-20 `<20240320180429.678181-1-hannes@cmpxchg.org>` (mm-everything-2024-03-19)

Commits in v7.3 (all authored 2024-03-20 unless noted, first in v6.10-rc1):
`17edeb5d3f76` remove pcppage migratetype caching; `9cbe97bad5cd` optimize
free_unref_folios(); `e6cf9e1c4cde` fix up block types when merging
compatible blocks; `b54ccd3c6bac` move free pages when converting block
during isolation; `2dd482ba627d` fix move_freepages_block() range error;
`c0cd6f557b90` fix freelist movement during block conversion;
`55612e80e722` close migratetype race between freeing and stealing;
`f37c0f6876a8` set migratetype inside move_freepages() (Zi Yan);
`fd919a85cd55` page_isolation: prepare for hygienic freelists;
`e0932b6c1f94` consolidate free page accounting; plus fixups
`883dd161e9a8` batch vmstat updates in expand() (v6.10-rc1) and
`7cc5a5d65011` fix highatomic typing in multi-block buddies (v6.10-rc3).
Related earlier fix: `7b086755fb8c` fix CMA and HIGHATOMIC landing on the
wrong buddy list (v6.6).

Problem statement (v4 cover): "The page allocator's mobility grouping is
intended to keep unmovable pages separate from reclaimable/compactable ones
to allow on-demand defragmentation for higher-order allocations and huge
pages. Currently, there are several places where accidental type mixing
occurs: an allocation asks for a page of a certain migratetype and receives
another. This ruins pageblocks for compaction, which in turn makes
allocating huge pages more expensive and less reliable. The series addresses
those causes. The last patch adds type checks on all freelist movements to
prevent new violations being introduced." (v1 cover: "Those violations occur
when pages of one migratetype end up on the freelists of another type.")

Per-patch (v4 numbering):
1. remove pcppage migratetype caching: the pcp no longer stores a per-page
   migratetype at free time; bulk free re-reads the block type under
   zone->lock. Side effect stated: "pages whose pageblock gets stolen while
   on the pcplist end up on the right freelist and we don't perform
   potentially type-incompatible buddy merges". Microbenchmark: 10k
   alloc/free batches, 0.0869s -> 0.0847s.
2. optimize free_unref_folios(): move isolated-page direct freeing into the
   lock-breaking block (Vlastimil's suggestion).
3. fix up block types when merging compatible blocks: on a merge at
   >= pageblock_order, `set_pageblock_migratetype(buddy, migratetype)` so a
   later `expand()` keeps hygiene. (Later generalised to all pageblocks of
   the buddy by 7838a4eb8a1d, C.8.)
4. move free pages when converting block during isolation
   (`__isolate_free_page()` -> MIGRATE_MOVABLE conversion also moves the
   remaining free pages).
5. fix move_freepages_block() range error: when a block is partially outside
   the zone the old code cut the range at the pivot page; reliably hit on
   the first DMA block (start_pfn 1).
6. fix freelist movement during block conversion (`c0cd6f557b90`): the core
   change, see below.
7. close migratetype race between freeing and stealing: seven freeing paths
   read the migratetype before taking zone->lock; move all lookups under
   the lock (`free_one_page()` now takes no migratetype argument).
8. set migratetype inside move_freepages() (Zi Yan).
9. page_isolation: prepare for hygienic freelists: `move_freepages_block_isolate()`
   does move + retype + splitting of straddling (> pageblock_order) buddies
   atomically under zone->lock; `split_large_buddy()` splits a
   MAX_ORDER buddy into pageblock-order pieces and frees each with its own
   block type. Race fixed (from the changelog):
   ```
   start_isolate_page_range()
     isolate_single_pageblock()
       set_migratetype_isolate(tail)
         lock zone->lock
         move_freepages_block(tail) // nop
         set_pageblock_migratetype(tail)
         unlock zone->lock
                                              __rmqueue_smallest()
                                                del_page_from_freelist(head)
                                                expand(head, head_mt)
                                                  WARN(head_mt != tail_mt)
   ```
10. consolidate free page accounting: `account_freepages()` at list
    entry/exit; `VM_WARN_ONCE(get_pageblock_migratetype(page) != migratetype)`
    on add/move/del (the runtime check of the invariant).

Algorithmic change (old -> new):

*Old block conversion (`steal_suitable_fallback`, pre-v6.10):*
```
if order >= pageblock_order: change_pageblock_range(); take single page
if !whole_block: take single page (move_to_free_list(page, start_type))   # page placed on start_type list although block keeps old type!
free_pages = move_freepages_block(block -> start_type, &movable_pages)    # moves free pages FIRST
if move failed (straddling zone): take single page                         # but block type may already be changed elsewhere
if free_pages + alike >= half block: set_pageblock_migratetype(start_type) # else: free pages are now stranded on start_type lists in a block of old type
```
*New (`c0cd6f557b90`, now `try_to_claim_block`):* a transaction
"check first if conversion will happen, then try to move the free pages,
and only if that was successful convert the block to the new type":
```
prep_move_freepages_block(): reject if block straddles zone; count free_pages/movable_pages WITHOUT moving
if free_pages + alike >= half: move_freepages(block, start_type); set_pageblock_migratetype(start_type); return __rmqueue_smallest(order, start_type)
else: single_page: del_page_from_free_list(page); expand(zone, page, order, current_order, block_type)   # remainder stays on the BLOCK's type lists
```
Same transactional order applied to `reserve_highatomic_pageblock()`
(move first, then set type, then `nr_reserved_highatomic +=`),
`unreserve_highatomic_pageblock()`, `__isolate_free_page()`, and
`set_migratetype_isolate()`/`unset_migratetype_isolate()` (-EBUSY if the
move fails on a zone boundary).

Invariant established (and enforced by the VM_WARN_ONCE checks): **every
page on `free_area[o].free_list[t]` lies in a pageblock whose stored type is
`t`** (with MIGRATE_ISOLATE taking precedence). Corollaries: a buddy of
order > pageblock_order is only ever on a list if all of its pageblocks have
the same type (patch 3/9, plus C.8); the migratetype of a block is only
changed under zone->lock (patch 7; later codified by Brendan Jackman's lockdep
assert, C.9/C.11); `expand()` of a buddy puts all remainders on the buddy's
block type list.

Evaluation (v4 cover; 50 defconfig kernel builds + memcache workload + THP
bursts): Hugealloc time mean -31.85%, THP fault alloc +33.57%, THP fault
fallback -28%, "Pagealloc fallback" 1328 -> 1, "Pagealloc type mismatch"
181009 -> 0, direct compact stalls -40%, compact free scanned -30%, kswapd
scanned -99% (the vanilla reclaim had been driven by watermark boosting on
fallbacks), alloc stalls +490% (THP requests "fend for themselves"). Steal
counts per run: vanilla 140..10211, patched mostly 0..3 after a warm-up.
Metrics used: custom tracepoint counters for fallbacks/type mismatches,
/proc/vmstat thp_fault_alloc/fallback, compact_* and pgscan_* counters,
"Hugealloc Time" from a THP-faulting test program.

Review discussion:
* Vlastimil (v2 1/6, `<a389d846-c19a-42d3-6206-0a1c80e40b37@suse.cz>`)
  Reviewed-by; noted the NR_FREE_CMA_PAGES per-page block lookup in
  rmqueue_bulk (removed by 6/6) and suggested the free_unref_page_list
  restructuring that became patch 2.
* Mike Kravetz `<20230914235238.GB129171@monkey>`: BUG in -next with
  `hugetlb_cma=4G` + 1G/2M hugepage churn: `VM_BUG_ON_PAGE(is_migrate_isolate(mt))`
  in free_pcppages_bulk. Johannes: the assert was only ever valid for the
  cached pcpmigratetype; pages can legitimately be isolated while on the pcp;
  removed (`<20230915141610.GA104956@cmpxchg.org>`). Mike then reported
  type warnings from alloc_contig_range (v2 msgs 39-48) which led to the
  long Zi Yan / Johannes / Vlastimil / David thread (msgs 44-78) on
  pageblock-granularity isolation; Johannes traced the race quoted above
  (`<20230920134811.GB124289@cmpxchg.org>`); Zi Yan found that
  alloc_contig_range "relies on racy migratetype changes" and that "the
  hardest case is when a in-use page sits across two pageblocks"
  (`<4466F447-43D3-43CD-8930-FBE9A49028BA@nvidia.com>`); David suggested
  making MIGRATE_ISOLATE a flag preserving the original type
  (`<505e7f55-f63a-b33d-aa10-44de16d2d3cc@redhat.com>`, done in C.3, v6.17);
  Zi Yan supplied three patches (`<92AE29D4-E715-447C-AF99-ECF42383C74D@nvidia.com>`)
  that Johannes folded into v3 patches 8-9.
* Huang Ying tested v2/v3 (Tested-by on most patches).
* Baolin Wang (v4, `<a97697e0-45b0-4f71-b087-fdc7a1d43c0e@linux.alibaba.com>`,
  `<7b3b7f2e-7109-4e72-b1cf-259cb56f3629@linux.alibaba.com>`): reported CMA
  accounting/fallback regressions in mm-unstable; produced "consolidate free
  page accounting fix 3"; Johannes' fixes 1-3 (`<20240327185736.GA7597@cmpxchg.org>`
  etc.) and `883dd161e9a8`.
* Vlastimil (v4 cover, `<81b1d642-2ec0-49f5-89fc-19a3828419ff@suse.cz>`):
  rename move_freepages() -> __move_freepages_block() (merged as part of the
  series).
* Yu Zhao `<CAOUHufbOP-RLmxmG_7Dp1vWAz8TTHvbmyfuR_mtceg0KgZoSnA@mail.gmail.com>`
  (2024-05-10): "This series significantly regresses Android and ChromeOS
  under memory pressure" (app launch +7%, tab switch +8%, PSI +20%); asked
  for a runtime/build-time switch. Johannes: not expected for these 10
  patches, asked whether the CMA-fallback and compaction-capture follow-up
  fixes were included and for vmstat/pagetypeinfo/zoneinfo snapshots
  (`<20240513160331.GA320190@cmpxchg.org>`). The thread continued to June
  2024 (msgs 4-9); **UNVERIFIED** whether a root cause was agreed; no
  switch was added and the series shipped in v6.10.
* Later regressions attributed to `c0cd6f557b90`: Carlos Song's worst-case
  zone->lock+irqoff hold time on i.MX7 (1ms -> 90ms; thread
  `<VI2PR04MB11147E11724F867F4FCB6677DE8AF2@VI2PR04MB11147.eurprd04.prod.outlook.com>`,
  2025-04-02) and the lkp 56.4% vm-scalability regression after A.3, both
  fixed by A.5.

### A.3 [PATCH 0/3] mm: page_alloc: freelist hygiene follow-up (2025-02-24) — merged v6.15

Cover `<20250225001023.1494422-1-hannes@cmpxchg.org>`. Commits:
`c2f6ea38fc1b` don't steal single pages from biggest buddy;
`020396a581dc` remove remnants of unlocked migratetype updates;
`a4138a2702a4` group fallback functions together (all v6.15-rc1).

Patch 1 changelog: before hygiene, "Non-movable requests will split the
largest buddy and steal the remainder ... Movable requests go and look for
the smallest buddy instead." After c0cd6f557b90 only whole-block claims or
exact-size takes are possible, and the code "may steal the exact request
size, but from the biggest buddy. This causes fracturing for no good
reason." New rule: "either steal the whole block, or fall back to the
smallest buddy." `steal_suitable_fallback()` -> `try_to_steal_block()`
returns NULL instead of taking a single page; `__rmqueue_fallback()` becomes
two sequential loops: top-down claim loop, then (unless ALLOC_NOFRAGMENT)
bottom-up smallest-buddy loop with `page_del_and_expand(..., fallback_mt)`.
Numbers (4 runs of mmtests thpchallenge): "pollute[movable from unmovable]"
4841 -> 868, "steal[unmovable from movable]" 113 -> 49; polluting from the
least-preferred (movable) fallback is down across the board, polluting into
the first-preference fallback (e.g. movable from reclaimable 5278 -> 12568)
is up by design.

Review: Vlastimil Reviewed-by (he had suggested it); Brendan Jackman asked
whether the explicit `if (alloc_flags & ALLOC_NOFRAGMENT) return NULL;` was a
behavior change — Johannes and Vlastimil explained it only makes the
previously implicit control flow explicit (`<20250225150441.GA1499716@cmpxchg.org>`,
`<f44b7e1a-02d1-4cda-8b0e-e748f96e92bd@suse.cz>`).

### A.4 [PATCH 0/5] mm: reliable huge page allocator = defrag_mode (2025-03-13) — merged v6.15

Cover `<20250313210647.1314586-1-hannes@cmpxchg.org>`. Commits (v6.15-rc1):
`f46012c0ec9f` trace type pollution from compaction capturing (2/5);
`e3aa7df331bc` defrag_mode (3/5, `<20250313210647.1314586-4-hannes@cmpxchg.org>`);
`101f9d666e4d` defrag_mode kswapd/kcompactd assistance (4/5);
`a211c6550efc` defrag_mode kswapd/kcompactd watermarks (5/5); 1/5 is the
compaction_suitable() cleanup. Follow-up fixes: `7a95a05f15d5` fix
defrag_mode's retry & OOM path (v6.15-rc1), `38448181459e` restore high-cpu
watermark safety in kswapd + "fix kswapd exit condition in defrag_mode"
(A.6, v6.15-rc3), `4c0ed883e051` fix defrag_mode for non-reclaimable
allocations (v7.2), A.7 (v7.3).

Problem (3/5 changelog): "The page allocator groups requests by migratetype
to stave off fragmentation. However, in practice this is routinely defeated
by the fact that it gives up *before* invoking reclaim and compaction ...
In a kernel build test with supplemental THP pressure, the THP allocation
rate steadily declines over 15 runs: 61988 ... 33215." Cover: the RFC
"would prohibit fallbacks entirely ... This version uses only kswapd &
kcompactd to pre-produce pageblocks, while still allowing last-ditch
fallbacks to avoid memory deadlocks ... This series simply uses a new vmstat
counter to track the number of free pages in whole blocks ... The behavior
is opt-in and can be toggled at runtime."

Rules introduced (3/5, quoted diff):
```c
alloc_flags_nofragment(): if (defrag_mode) { alloc_flags |= ALLOC_NOFRAGMENT; return alloc_flags; }
get_page_from_freelist(): if (no_fallback && !defrag_mode && nr_online_nodes > 1 && zone != preferred) ... /* remote-node escape disabled */
                          if (no_fallback && !defrag_mode) { alloc_flags &= ~ALLOC_NOFRAGMENT; goto retry; }  /* UMA escape disabled */
gfp_to_alloc_flags():     if (defrag_mode) alloc_flags |= ALLOC_NOFRAGMENT;   /* slowpath too */
__alloc_pages_slowpath(): after should_compact_retry fails: if (defrag_mode) { alloc_flags &= ~ALLOC_NOFRAGMENT; goto retry; }
```
(The original posted hunk had `alloc_flags &= ALLOC_NOFRAGMENT;` — a typo
fixed before merge by 7a95a05f15d5, "fix defrag_mode's retry & OOM path".)
So with defrag_mode: fast path and slow path may only `__rmqueue_smallest`,
CMA-fallback, or **claim whole blocks** (`__rmqueue_claim` with
min_order = pageblock_order); `__rmqueue_steal` is reached only after direct
reclaim and compaction have been retried to exhaustion, or when the caller
cannot reclaim (`!can_direct_reclaim` + __GFP_KSWAPD_RECLAIM, 7a95a05f15d5).

4/5: kswapd is always woken with pageblock_order under defrag_mode and
chain-wakes kcompactd with the block order. 5/5: new zone stat
`NR_FREE_PAGES_BLOCKS` (pages in free buddies of order >= pageblock_order,
excluding isolated); `pgdat_balanced()` and `__compact_finished()` (kcompactd
only) require the *high* watermark to be met in NR_FREE_PAGES_BLOCKS;
`compaction_suit_allocation_order()` likewise for kcompactd. After
Vlastimil's review the kswapd check became `if (defrag_mode && order)`
so that kswapd can hand off to kcompactd once it has dropped to order 0
(v7.3 vmscan.c:6993, with the percpu_drift_mark snapshot restored by A.6).

Benchmark (cover, 15 runs kernel build + THP bursts): Hugealloc time mean
-45%, THP fault alloc +35%, THP fault fallback -75%, alloc stall -73%,
compact total free scanned -55%, direct compact scanned -70/-75%, but
kswapd scanned +85%, swap out +130%, swap in +236%, file refaults +36%.
Per-type counters: all six "pollute" categories 0 with defrag_mode=1 (vs.
e.g. 147136 movable-from-reclaimable), all "steal" categories 0, whole-block
"claimer" conversions also reduced (189/92/207 -> 103/103/61). thp_fault_alloc
holds steady over 15 runs instead of declining.

Review: Zi Yan asked about the name and about NUMA (`<E0358860-624D-4C9F-84E8-4887EE4DD8D4@nvidia.com>`);
Johannes pointed at the `!defrag_mode` hunk that keeps NOFRAGMENT when
spilling to a remote node. Vlastimil (`<46f1b2ab-2903-4cde-9e68-e334a0d0df22@suse.cz>`)
doubted the block-watermark could ever be met ("Is high_wmark_pages() even
aligned to pageblock size?") and found the kswapd->kcompactd handover bug
(`<efa6eb69-cff3-421d-94c7-e37a9a1e26f8@suse.cz>`); Johannes showed
kcompactd tracing (6955 CONTINUE / 17 SUCCESS / 3 wakeups) and the
`defrag_mode && order` fix with new numbers (kbuild real -9%, swap out
-53%, but direct reclaim +234%). Brendan Jackman, Hugh Dickins and lkp
reported build/behavior issues with 1/5 and 3/5 (fixed in -mm).

### A.5 speed up fallbacks in rmqueue_bulk() / tighten up find_suitable_fallback() (2025-04-07)

`<20250407180154.63348-1-hannes@cmpxchg.org>` = `90abee6d7895` (v6.15-rc1,
Cc stable 6.10+) and `<20250407180154.63348-2-hannes@cmpxchg.org>` =
`ee414bd97b3f` (v6.16). Motivation: lkp 56.4% regression in
vm-scalability lru-file-mmap-read after c2f6ea38fc1b, and Carlos Song's
irqoff regression after c0cd6f557b90. Changelog: "once the native freelists
are exhausted, the fallback code first scans orders top-down for whole
blocks to claim, then falls back to a bottom-up search for the smallest
buddy to steal. For the next batch page, it goes through the same thing
again." Fix: `enum rmqueue_mode {NORMAL, CMA, CLAIM, STEAL}` remembered
across an `rmqueue_bulk()` batch (zone->lock held throughout, so the lists
cannot change underneath): after a successful claim mode resets to NORMAL
("Replenished preferred freelist"); after a steal it stays in STEAL, so the
rest of the batch steals single pages without re-scanning. Numbers: Carlos:
1ms (before hygiene) / 90ms (after) / 280ms (after A.3) / 8ms (this patch);
lkp throughput +31.6% over the pre-regression base. 2/2 moves
`should_try_claim_block()` out of the per-order loop and distinguishes
"no blocks" (-1) from "order+type not claimable" (-2) so `__rmqueue_claim`
stops descending early (later renamed `enum fallback_result`
FALLBACK_EMPTY/FALLBACK_NOCLAIM by 23378be820a3, v7.2). Acked by Zi Yan,
Vlastimil, Brendan Jackman (who supplied the comment/terminology rewrite).

A consequence relevant to B.4: within one bulk refill, **once the mode is
STEAL, later pages are taken by `__rmqueue_steal()` even if a claim would
now be possible** — Rik's 4/5 (B.4) cites exactly this ("rmqueue_bulk()
remembers the mode across its batch").

### A.6 / A.7 smaller merged items

* `<20250416135142.778933-1-hannes@cmpxchg.org>` two fixes for 6.15:
  restore `zone_page_state_snapshot()` use in pgdat_balanced() and the
  `defrag_mode && order` kswapd exit condition.
* `<20250919162134.1098208-1-hannes@cmpxchg.org>` = `19c5fb83f2a4` (v6.18):
  on NUMA, first pass of get_page_from_freelist() skips nodes whose kswapd is
  active so unrestricted allocations do not pile onto a node being reclaimed
  for node-restricted ones; Zi Yan raised tiering concerns, Acked.
* [PATCH 0/4] mm: fix reclaim storms in defrag_mode, v1 2026-06-26
  `<20260626182215.1107966-1-hannes@cmpxchg.org>`, v2 2026-07-22
  `<20260722150006.3848560-1-hannes@cmpxchg.org>`; commits (v7.3):
  `37864d0bf5a4` __GFP_FS lockdep annotation for direct compaction,
  `1b4b697a5743` compaction: support non-movable compaction for pageblock
  requests, `aee220f565cc` move capture_control to the page allocator
  (Vlastimil's version in v2), `7e8756d7ad22` fix non-movable reclaim storm
  in defrag_mode (Fixes: e3aa7df331bc, Cc stable).
  Problem (cover): "As we deployed vm.defrag_mode=1 into Meta production,
  some workloads regressed with recurring pressure spikes and swap storms
  ... non-movable requests spinning and reclaiming unproductively when
  kswapd/kcompactd are overwhelmed. Direct reclaim predominantly frees up
  pages in movable blocks, but those requests cannot use that space under
  defrag_mode rules". New rule (4/4):
  ```c
  if ((alloc_flags & ALLOC_NOFRAGMENT) && ac->migratetype != MIGRATE_MOVABLE)
          compact_order = reclaim_order = max(order, pageblock_order);
  ```
  i.e. non-movable requests under NOFRAGMENT direct-reclaim and
  direct-compact for a whole pageblock so `__rmqueue_claim()` can convert it;
  `capture_control.order` keeps the original order so capture still matches
  the request. 2/4 changes `suitable_migration_source()` /
  `fast_find_migrateblock()`: direct async compaction for a request of
  `order >= pageblock_order` may scan blocks of any type (not CMA unless
  ALLOC_CMA), because "whole-block requests ... are essentially type neutral:
  __rmqueue_claim() will convert them wholesale on alloc". Review: Vlastimil
  (restructured 3/4, Reviewed-by on 4/4, noted capture of a <pageblock_order
  movable buddy by a non-movable request is still refused so capture rarely
  fires), Zi Yan (Fixes tag), Shakeel (asked what "block production" means),
  Gregory Price, Brendan Jackman, Andrew Morton/Greg KH on stable. "The
  longer-term plan is still to have all requests, including the movable
  ones, help make blocks".

### A.8 [RFC 0/2] mm: page_alloc: pcp buddy allocator (2026-04-03) — the pageblock-aware PCP

**Status: RFC v1 only.** Cover `<20260403194526.477775-1-hannes@cmpxchg.org>`
(2026-04-03, based on 0257f64bdac7), patches
`<20260403194526.477775-2-hannes@cmpxchg.org>` ([RFC 1/2] replace
pageblock_flags bitmap with struct pageblock_data) and
`<20260403194526.477775-3-hannes@cmpxchg.org>` ([RFC 2/2] per-cpu pageblock
buddy allocator). Not merged; nothing of it is in v7.3. semcode shows no v2
through 2026-10-28; Johannes wrote on 2026-09-21
(`<arGNfQQAVRZpEoPl@cmpxchg.org>`) "I'm still testing and polishing right
now, and hoping to send a new version soon." The same two patches, with
fixes, were carried as patches 01-02 of both Rik van Riel RFCs (B.1 00/45
on 2026-04-30 with `[riel@surriel.com: fix ownership clearing on direct
block frees]`; B.2 02/40 on 2026-05-20, `From: Johannes Weiner`, plus Rik's
own 03/40 "split-path PCP free with local-trylock + remote-llist"). Rik's
October 2026 prototype (B.3) dropped the PCP-buddy dependency entirely.
CC list of the RFC: Vlastimil Babka, Zi Yan, David Hildenbrand, Lorenzo
Stoakes, Liam Howlett, Rik van Riel.

Thread: 18 messages (A8-*.txt): Zi Yan (2), Rik van Riel (2), Frank van der
Linden, Vlastimil Babka, Yafang Shao (2, production backport), Dev Jain,
and Johannes' replies.

#### A.8.1 Problem statement (cover letter, verbatim)

"In Meta production, we're seeing increasing zone->lock contention that
was traced back to a few different paths. A prominent one is the
userspace allocator, jemalloc. Allocations happen from page faults on
all CPUs running the workload. Frees are cached for reuse, but the
caches are periodically purged back to the kernel from a handful of
purger threads. This breaks affinity between allocations and frees:
Both sides use their own PCPs - one side depletes them, the other one
overfills them. Both sides routinely hit the zone->locked slowpath.
[...] Another contributor to contention is process exits, where large
numbers of pages are freed at once. [...] Every time the PCP overflows,
the drain acquires the zone->lock and frees pages one by one, trying to
merge buddies together.

The idea proposed here is this: instead of single pages, make the PCP
grab entire pageblocks, split them outside the zone->lock. That CPU
then takes ownership of the block, and all frees route back to that
PCP instead of the freeing CPU's local one. [...]

The big concern is fragmentation. Movable allocations tend to be a mix
of short-lived anon and long-lived file cache pages. By the time the
PCP needs to drain due to thresholds or pressure, the blocks might not
be fully re-assembled yet. To prevent gobbling up and fragmenting ever
more blocks, partial blocks are remembered on drain and their pages
queued last on the zone freelist. When a PCP refills, it first tries
to recover any such fragment blocks.

On small or pressured machines, the PCP degrades to its previous
behavior. If a whole block doesn't fit the pcp->high limit, or a whole
block isn't available, the refill grabs smaller chunks that aren't
marked for ownership. The free side will use the local PCP as before."

Numbers in the cover: "3-4% reduction in %sys time for simple kernel
builds on my 32-way, 32G RAM test machine"; synthetic alloc-on-many /
free-on-few test +1% throughput. Diffstat 7 files, +622/-255.

#### A.8.2 Per-patch summary

1. **replace pageblock_flags bitmap with struct pageblock_data**: one
   `unsigned long flags` per pageblock instead of NR_PAGEBLOCK_BITS packed
   bits; "The free path looks up migratetype (from pageblock flags)
   immediately followed by looking up pageblock ownership. Colocating them
   in a struct means this hot path touches one cache line instead of two."
   8 bytes/pageblock (4KB per GB). No functional change. Rik: Reviewed-by.
   Zi Yan asked for a u32 flags word when !CONFIG_MEMORY_ISOLATION and a
   `BUILD_BUG_ON(NR_PAGEBLOCK_BITS > sizeof(struct pageblock_data))`, and said
   it "can be sent and merged separately".
2. **per-cpu pageblock buddy allocator**: everything below.

#### A.8.3 Data structures (patch 2/2, quoted)

```c
/* mmzone.h */
#define NR_PCP_ORDERS (PAGE_BLOCK_MAX_ORDER + 1)
#define NR_PCP_LISTS (MIGRATE_PCPTYPES * NR_PCP_ORDERS)      /* was: orders 0..3 + 2 THP lists */
#define PCPF_CPU_DEAD BIT(2)        /* CPU is offline. Don't enqueue freed pages; fall back to zone buddy instead. */
struct per_cpu_pages {
    ...
    struct list_head owned_blocks;  /* Pageblocks owned by this CPU, for fragment recovery */
    struct list_head lists[NR_PCP_LISTS];
};
struct pageblock_data {
    unsigned long flags;
    int cpu;                        /* PCP ownership: owning cpu + 1, or 0 for zone-owned */
    unsigned long block_pfn;        /* first PFN of pageblock */
    struct list_head cpu_node;      /* per-CPU owned-blocks list */
};                                  /* 32 bytes per pageblock, ~16KB per GB with 2MB pageblocks */
/* page-flags.h */
PGTY_pcp_buddy = 0xf9;  PAGE_TYPE_OPS(PCPBuddy, pcp_buddy, pcp_buddy)
/* "PagePCPBuddy() indicates that the page is free and in a per-cpu buddy allocator.
    Unlike PageBuddy() pages, these are not on zone free lists and must not be
    isolated by compaction or other zone-level code." */
```
Per-pcp-page order is kept in `page->private` (`set_pcp_order` /
`pcp_buddy_order`); `pcp_allowed_order(order)` becomes
`order <= pageblock_order` and `order_to_pindex(mt, order) = MIGRATE_PCPTYPES*order + mt`.

Ownership rules (comment block in the patch, verbatim):
```
 * - Whole pageblocks acquired by rmqueue_bulk() Phase 1 are owned, meaning
 *   all frees will be routed to that PCP.
 * - Draining a whole pageblock back to the zone clears PCP ownership.
 * - Draining a partial block (due to PCP thresholds or memory pressure) puts
 *   the block on the pcp->owned_blocks list. A later refill will attempt to
 *   recover it in Phase 0.
 * - Whole pageblocks can assemble on the zone buddy due to PCP bypasses,
 *   e.g. during lock contention. __free_one_page() clears stale ownership.
 * - Phases 2/3 refill with fragments for pure caching - if there are not
 *   enough blocks or pcp->high restrictions. They do not participate
 *   in ownership, affinity enforcement, or on-PCP merging.
 *
 * PagePCPBuddy means "mergeable buddy on home PCP":
 * - Set when Phase 0/1 restore or acquire whole pageblocks.
 * - Propagated to split remainders in pcp_rmqueue_smallest().
 * - Set on freed pages from owned blocks routed to the owner PCP.
 * - NOT set for Phase 2/3 fragments or zone-owned frees.
 * - The merge pass in free_pcppages_bulk() only processes
 *   PagePCPBuddy pages, ensuring it never touches pages on
 *   another CPU's PCP list.
```

#### A.8.4 Algorithm, pseudocode precision

State per zone: unchanged buddy lists + `pbd[block].cpu` (0 = zone-owned,
c+1 = owned by CPU c), `pbd[block].cpu_node` (membership in exactly one
`pcp->owned_blocks` list, or detached). State per CPU: `pcp->lists[mt][o]`
for o in 0..pageblock_order, where each page carries (order, PagePCPBuddy
bit). Locks: `pcp->lock` (now a real spinlock that remote CPUs may take),
`zone->lock`.

**Refill** (`rmqueue_bulk(zone, order, count, mt, flags, pcp)`, zone->lock
held for the whole call; `pages_needed = count << order`):
```
if !pcp or count <= 1: goto phase3                       # boot pagesets
Phase 0 (recover):  for each pbd in pcp->owned_blocks with pbd_migratetype(pbd) == mt:
     walk pfn over the whole pageblock; for every PageBuddy page at order o:
         del_page_from_free_list(page, o, mt); __SetPagePCPBuddy(page); pcp_enqueue_tail(page, mt, o); refilled += 1<<o
     list_del_init(&pbd->cpu_node)                         # block leaves the recovery list; drain re-adds it
     if refilled >= pages_needed: goto out
Phase 1 (claim whole blocks): while refilled + pageblock_nr_pages <= pages_needed:
     page = __rmqueue(zone, pageblock_order, mt, flags, &rmqm)   # may itself CLAIM/STEAL a whole block of another type
     if !page: break
     set_pcpblock_owner(page, this cpu); __SetPagePCPBuddy(page); pcp_enqueue_tail(page, mt, pageblock_order); refilled += pageblock_nr_pages
Phase 2 (same-type chunks, no ownership): for o from pageblock_order-1 down to order+1:
     while refilled + (1<<o) <= pages_needed and (page = get_page_from_free_area(&free_area[o], mt)):
         del_page_from_free_list(page, o, mt); pcp_enqueue_tail(page, mt, o)  # no PCPBuddy, no owner
Phase 3 (legacy): while refilled < pages_needed: page = __rmqueue(zone, order, mt, flags, &rmqm); pcp_enqueue_tail(page, mt, order)
```
Migratetype note: Phase 1 pages were obtained through `__rmqueue()`, so a
whole block of a *fallback* type may be claimed and converted (hygiene
rules apply: `try_to_claim_block` at `current_order >= pageblock_order`
retypes the block to `mt`). Phases 0 and 2 only take pages whose block
type is exactly `mt` (Frank van der Linden pointed out this breaks the CMA
balancing heuristic; Johannes agreed Phase 0 should also recover CMA
blocks for movable requests and Phase 2 should apply the ALLOC_CMA logic).

**PCP allocation** (`__rmqueue_pcplist` -> `pcp_rmqueue_smallest(pcp, mt, order)`):
```
for high = order .. pageblock_order:
    list = pcp->lists[pindex(mt, high)]; if empty continue
    page = first; owned = PagePCPBuddy(page); pcp_dequeue(page, high)  # clears PCPBuddy + private
    while high > order: high--; tail = page + (1<<high); if owned: __SetPagePCPBuddy(tail); pcp_enqueue(tail, mt, high)
    return page
if nothing: rmqueue_bulk(...); retry once
```
i.e. splitting now happens on the PCP under `pcp->lock`, and the ownership
bit is inherited by the split remainders only (not by the allocated page).

**Free** (`__free_frozen_pages` / `free_unref_folios`):
```
pbd = pfn_to_pageblock(page); mt = pbd_migratetype(pbd)
if mt == ISOLATE: free_one_page(); return        # zone buddy, as before
if mt >= MIGRATE_PCPTYPES (HIGHATOMIC/CMA): mt = MOVABLE   # list index only
if FPI_TRYLOCK and cannot spin: add_page_to_zone_llist(); return
owner_cpu = pbd->cpu - 1; cache_cpu = owner_cpu >= 0 ? owner_cpu : this cpu
pcp = per_cpu_ptr(zone->per_cpu_pageset, cache_cpu)            # <-- may be a REMOTE pcp
if FPI_TRYLOCK or !in_task(): if !spin_trylock_irqsave(&pcp->lock): free_one_page(); return
else: spin_lock_irqsave(&pcp->lock)                             # blocking lock in task context
if pcp->flags & PCPF_CPU_DEAD: unlock; free_one_page(); return
free_frozen_page_commit(zone, pcp, page, mt, order, owned = (cache_cpu == owner_cpu)):
    if owned: __SetPagePCPBuddy(page)
    pcp_enqueue(page, mt, order); pcp->count += 1<<order
    if pcp->count >= nr_pcp_high(): free_pcppages_bulk(zone, nr_pcp_free(...), pcp)
unlock
```
Justification in code comment: "Ownership is stable here: it can only
change when the pageblock is complete -- either fully free in zone buddy
(Phase 1 claims) or fully merged on PCP (drain disowns). Since we hold this
page, neither can happen." (This is the key ownership invariant: `pbd->cpu`
changes only while the block is wholly free, so any in-use page's block has
a fixed owner for the page's lifetime.) `free_unref_folios` re-locks when
the target `cache_cpu` changes between folios. The pcp lock no longer
needs to be local; on remote contention it spins (Vlastimil asked why not
trylock; Johannes: a zone-buddy fallback "means a zone->lock cycle now AND
for a single page AND increases the odds of a zone->locked refill later
(since that page leaves the PCP economy)"; an llist was floated as an
alternative — which Rik implemented in 03/40 and Johannes adopted in Sept).

**Drain** (`free_pcppages_bulk(zone, count, pcp)`, pcp->lock held):
```
Merge pass (no zone->lock): for order 0 .. pageblock_order-1, for mt in PCP types:
    for each page on pcp->lists[mt][order]: if PagePCPBuddy(page) and PagePCPBuddy(buddy) and pcp_buddy_order(buddy) == order:
        dequeue both; __SetPagePCPBuddy(combined); pcp_enqueue_tail(combined, mt, order+1)
take zone->lock; drain starting at pageblock_order lists (round-robin over types, then lower orders):
    page = list_last_entry(); mt = get_pfnblock_migratetype(page) (re-read under zone->lock, as before)
    fpi = FPI_NONE
    if PagePCPBuddy(page) and order < pageblock_order:        # owned fragment goes back to zone
        if list_empty(&pbd->cpu_node): list_add(&pbd->cpu_node, &pcp->owned_blocks)   # remember for Phase 0
        fpi = FPI_TO_TAIL                                      # "keep it away from other CPUs"
    pcp_dequeue(page, order); __free_one_page(page, pfn, zone, order, mt, fpi)
```
In `__free_one_page()`: `if (order == pageblock_order) clear_pcpblock_owner(page);`
both on entry and after each merge step, so **a wholly free pageblock on the
zone free lists is always zone-owned** (pbd->cpu == 0, cpu_node detached).
Note the author's own caveat in `page_alloc_cpu_dead()`: stale
`owned_blocks` entries can exist because `__free_one_page` does
`list_del_init` without `pcp->lock`; the dead CPU's list is reinitialised
under both locks.

CPU hotplug: `PCPF_CPU_DEAD` set under pcp->lock before draining; remote
frees to a dead CPU's pcp fall back to the zone; `page_alloc_cpu_online`
clears the flag.

New vs old rule summary:

| | before (v7.3) | pcp buddy RFC |
|---|---|---|
| pcp list orders | 0..3 and HPAGE_PMD_ORDER | 0..pageblock_order, per migratetype |
| refill unit | `count` pages of exactly `order`, each via `__rmqueue()` | whole pageblocks first, then same-type chunks, then legacy |
| free destination | local CPU's pcp (trylock) else zone | **owning CPU's** pcp for pages from owned blocks, else local |
| merging | only in `__free_one_page()` under zone->lock | pre-merge on pcp under pcp->lock; zone merge afterwards |
| partial drained blocks | forgotten | remembered on `pcp->owned_blocks`; recovered first on next refill; freed with FPI_TO_TAIL |
| block ownership | none | `pageblock_data.cpu`; cleared only when the whole block is on zone lists |

Fragmentation policy consequences: Phase 1 pins a whole block to one CPU
until it is reassembled; Phase 0 "allows the allocator to pack new
allocations next to existing ones in already-committed blocks rather than
consuming fresh pageblocks, keeping fragmentation contained". Phase 2
(later found to be harmful, see below) split higher-order unowned buddies
on the PCP, violating the smallest-first policy.

#### A.8.5 Review discussion

* **Zi Yan** `<1C961B84-522F-43AB-ADCB-014B3A4ACD21@nvidia.com>`: could the
  PCP just merge before draining, without ownership? Johannes
  (`<adPQJfmbpYr3-uzX@cmpxchg.org>`): with pcp->high_min = 988 pages (1.5
  blocks) on his 32G box "every other block is shared" under concurrency,
  and "How do you know you can safely merge with a buddy pfn? You need to
  establish that it's on that same PCP's list. Short of *scanning* the list,
  it seems something like PagePCPBuddy() and page->pcp_cpu is inevitably
  needed." Zi Yan accepted; also asked about `alloc_contig_range()` across
  many pcp locks — Johannes: unchanged, "it's not a purely distributed buddy
  allocator ... still just a per-cpu cache of limited size"; PCP pages are
  still skipped by isolation. Zi Yan floated moving the buddy entirely under
  pcp locks with CPU-to-CPU stealing; Johannes: would need a stealing order,
  per-cpu NR_FREE_PAGES, and compaction/isolation awareness; noted today's
  `drain_all_pages()` "ask EVERY CPU in the system to drain their cache into
  the shared pool - simultaneously".
* **Rik van Riel** `<984aee1a7af2ea4b576a0114a367402537d3deca.camel@surriel.com>`:
  suggested per-migratetype `owned_blocks` list heads; Johannes: list is
  small (<= pcp->high / avg free per block), will watch. Rik: "making the
  buddy allocator more of a slow path is pretty much a prerequisite for the
  1GB allocation stuff I'm working on".
* **Vlastimil Babka** `<45f3a5ba-9f61-4ee7-bc9a-af50057c0865@kernel.org>`:
  parallel with SLUB cpu slabs, "SLUB moved into the direction of today's
  pcplists with replacing that with sheaves, and this is moving in the
  opposite direction"; Phase 0 is "pfn scanning under zone lock. Is there a
  risk of defeating the short lock hold time goal?" with possibly many
  owned blocks each holding a few free pages; Phase 2's chunky refill
  "could be possible to do even today without the other changes. Should we
  try it first?"; why replace the pcp trylock with spin_lock_irqsave.
  Johannes (`<adlLlARgYNL_T5hq@cmpxchg.org>`): worst-case PFN walk is
  `(pcp->high_max - pcp->batch) * pageblock_nr_pages`; ideas: cycle the
  zone lock per block, a per-block free counter, or a hard scan budget of
  2-4x pages_needed (but "We shouldn't get new blocks while there are
  unrecovered partial blocks, or it would defeat the point of recovery").
* **Frank van der Linden** `<CAPTztWYXT0jHKfMqmUJR7Cu1vU8YPXLkkVY2dPpiEtRQEvdY5A@mail.gmail.com>`:
  CMA 50% balancing is bypassed because rmqueue_bulk is called with the pcp
  type (never MIGRATE_CMA) and Phases 0/2 never take CMA blocks. Johannes
  confirmed the bug in Phases 0 and 2.
* **Yafang Shao** `<20260918022222.22955-1-laoar.shao@gmail.com>` (2026-09-18):
  backported to a 6.18.y production kernel on "a few dozen production
  servers"; hard lockups about once a day in `free_unref_folios ->
  _raw_spin_lock_irqsave` (remote pcp lock, task exit path); fixed locally by
  reverting to trylock everywhere; two weeks lockup-free. Production effect
  reported (`<CALOAHbAQm-Ev25DvL=SUM24mjUQojq20mqpFC_hBwepaurCz1A@mail.gmail.com>`):
  on Kubernetes hosts "Redis's TCPTimeouts could reach tens or even hundreds
  whenever other Pods exited simultaneously ... With your improvement
  applied, TCPTimeouts has stayed below 10 and Redis's P99 has remained
  acceptable."
* **Johannes' status update** `<arGNfQQAVRZpEoPl@cmpxchg.org>` (2026-09-21),
  describing the unposted next version:
  1. the remote-lock bug ("Rik had also run into this during stress
     testing"); a zone-buddy fallback "brought back some of the original
     zone->lock contention. So instead I'm using the zone llist introduced
     for lockless allocations" (i.e. remote frees are pushed on a lockless
     list and absorbed by the owner, as in Rik's 03/40);
  2. Phase 0 PFN scan replaced: "having the zone buddy itself maintain free
     pages of owned blocks on a per-block loaner list (in addition to the
     regular zone freelists) ... Recovery is then: pcp->owned_blocks ->
     pbd->buddy_loans -> page. Every page visited gets recovered. For the
     loaner list_head, I'm reusing mapping/index space that's unused in a
     freed page";
  3. Phase 2 removed: "It violates the rmqueue_smallest policy and causes
     runaway fragmentation - just like the new block claiming did before I
     added the block recovery step beforehand. So now refilling is just
     block recovery -> new blocks -> unowned singles of the requested order";
     this also fixes Frank's CMA issue;
  4. owned and unowned pages no longer share pcp lists: "Only owned
     fragments, which route back to and reassemble on that PCP, must be
     split. Unowned singles must be consumed at their native order to
     preserve smallest-first policy ... I retained the legacy/unowned pcp
     freelists (up to costly order and THP), and added a second set of
     buddy freelists up to pageblock order to the PCP";
  5. merging moved from drain time into the pcp free path "so every page
     is tried for merging exactly once".
* **Dev Jain** `<62b4c932-4717-4366-906b-21aceae0c24b@arm.com>` (2026-09-21):
  independent arrival at a "per-cpu, per-pageblock buddy" from an
  anti-fragmentation angle: lifetimes of physically adjacent pages are not
  tied together because "just as you drop the [zone] lock you let the other
  guy enter, which breaks contiguity"; a CPU as proxy for a process would
  cluster same-lifetime pages; reported +2% order-2 THP allocations without
  compaction just by disabling pcp lists (so order-0 free pages are not
  hidden from order-0 requests); proposed per-cpu advertising bitmasks for
  stealing.

#### A.8.6 Rik's variant: 03/40 "split-path PCP free with local-trylock + remote-llist"

`<20260520150018.2491267-4-riel@surriel.com>`: `per_cpu_pages.free_llist`
(`struct llist_head`); local frees keep the trylock path (no irqsave,
"lockdep analysis showed no IRQ-context caller of the local PCP free path
that is also a holder of pcp->lock"); remote frees `llist_add()` to the
owner's `free_llist`; `absorb_remote_frees(pcp)` drains it into the owner's
pcp buddy lists from `pcp_rmqueue_smallest()`, `free_pcppages_bulk()` and
`drain_pages_zone()`; `page_alloc_cpu_online` absorbs pages stranded on a
dead CPU's llist; `page_alloc_cpu_dead` must `list_del_init` each
owned-block entry (an `INIT_LIST_HEAD`-only reset left stale prev/next that
later `clear_pcpblock_owner()` corrupted — found by a stress reproducer).
Rationale: "A coarse fix is to use spin_trylock and fall back to
free_one_page() ... [that] defeats the per-CPU pageset benefits on a busy
multi-CPU system ... and the per-CPU pcp->count visible to allocators
understates real free-page availability for the remote CPU's pageset."

#### A.8.7 Evaluation methodology

Kernel build %sys on 32-way/32G; synthetic alloc-many/free-few throughput;
microbenchmarks provoking the one-allocator/many-freers worst case ("looks
mostly neutral over baseline"); Yafang's production TCPTimeouts / Redis P99;
Rik's QEMU stress (234K worker iterations + hotplug cycles + hugepages) and
~14h bare-metal production-style load for 03/40. No fragmentation metrics
(pagetypeinfo / extfrag / THP rates) were posted for the pcp buddy RFC
itself — **gap worth noting**: the fragmentation impact of block ownership is
argued (Phase 0 recovery, FPI_TO_TAIL) but not measured in the thread.

## B. Rik van Riel: 1GB "superpageblocks" / gigablocks and pageblock preparation

Chronology (semcode `lore -f riel` queries; Rik's 2024-2025 mm postings are
otherwise TLB-flush work — AMD INVLPGB v1-v14, Intel RAR — plus small
memcg/vmscan/gup fixes, listed in the enumeration output but not relevant):

| date | posting | status |
|---|---|---|
| 2025-09-15 | Frank van der Linden [RFC PATCH 00/12] CMA balancing `<20250915195153.462039-1-fvdl@google.com>`; Rik's add-on [RFC PATCH 13/12] / "[RFC PATCH 00/12] mm,cma: call CMA balancing from page reclaim code" 2025-09-25 `<20250925181109.11dd36e5@fangorn>` | not merged (UNVERIFIED beyond 2026-10-28) |
| 2026-02-01 | Rik's reply to Usama Arif's [RFC 00/12] PUD (1GB) THP `<a0c6c8d86ea05dcf5ff96a9d48d6ec79948c88ee.camel@surriel.com>`: plans to pick up CMA balancing to allow dynamic 1GB pages | context |
| 2026-04-30 | [00/45 RFC PATCH] 1GB superpageblock memory allocation `<20260430202233.111010-1-riel@surriel.com>` | RFC, superseded |
| 2026-05-20 | [RFC PATCH 00/40] mm: reliable 1GB page allocation `<20260520150018.2491267-1-riel@surriel.com>` | RFC, NAKed on code quality (Lorenzo), superseded |
| 2026-05-20 | 34/40 btrfs: allocate eb-attached btree pages as movable | merged separately, `23fd95663b07` **v7.2** |
| 2026-08-11 | [RFC PATCH v3] mm/cma: don't release CMA pages still in use `<20260811132045.5f114772@fangorn>` | RFC (David Hildenbrand reply) |
| 2026-10-04 | [RFC PROTOTYPE] mm: reliable 1GB page allocation `<20261004013657.03a63c4c@fangorn>` + design doc https://linux-mm.org/GigaBlocks + branch riel/gigablock-2026-10-03 | prototype, under discussion |
| 2026-10-06 | [RFC PATCH 0/5] mm/page_alloc: keep non-movable pages out of movable pageblocks for THP `<20261007021250.1665929-1-riel@surriel.com>` | under review (Zi Yan, Dev Jain, Johannes) |
| 2026-10-16 | [PATCH] mm/page_alloc: count guard pages as free again when their buddy merges `<20261016122304.5b1eba8e@fangorn>` (1/5 re-sent standalone) | in -mm/next as `1503710b3b0c`; **not in v7.3** |

### B.0 Context: CMA balancing and PUD THP

Frank van der Linden's "CMA balancing" (`<20250915195153.462039-1-fvdl@google.com>`)
addresses OOMs for unmovable allocations when `hugetlb_cma` is large: make
the 50% "use CMA first" threshold a sysctl (`vm.cma_first_limit`), allocate
balance-enabled CMA areas at the *top* of the zone (compaction otherwise
migrates movable pages out of CMA into the non-CMA area), add
`balance_cma_zonelist()`/`balance_node_cma()` that migrate movable pages from
non-CMA to CMA pageblocks, and call it when hugetlb frees a CMA page. Rik
reviewed every patch and added 13/12: reclaim counts "unsuitable" reclaimed
folios (`gfp_migratetype(sc->gfp_mask) != MIGRATE_MOVABLE && folio_migratetype(folio) == MIGRATE_CMA`);
kswapd balances CMA whenever `sc.nr_unsuitable`, direct reclaim only when
`nr_unsuitable >= nr_reclaimed - 2`. Roman Gushchin reviewed the cover
(`<7ia4ecs59a2b.fsf@castle.c.googlers.com>`, `<7ia4qzw3z9y1.fsf@castle.c.googlers.com>`; not read in detail).

Usama Arif's [RFC 00/12] PUD THP (2026-02-01) is the consumer: 1GB
anonymous THP, page fault 2.7x slower than PMD THP, 34% faster random
access; Zi Yan (`<3561FD10-664D-42AA-8351-DE7D8D49D42E@nvidia.com>`) asked
"But you are using CMA, the same allocation mechanism as hugetlb_cma. What
is the difference?" and suggested 1GB folios without split first; David
Hildenbrand (`<5de4d58d-649f-4eb3-81dd-8313d17a9725@kernel.org>`): "We
really have to avoid short-term hacks ... Controlling who gets to allocate
them, Having a reasonable swap/migration mechanism, Reliably allocating
them without hacks, while being future-proof, Long-term pinning them when
they are actually on ZONE_MOVABLE or CMA". Rik's reply: with CMA balancing
"have half (or even more) of system memory for movable allocations only,
which would make it possible to allocate 1GB huge pages dynamically" — the
superpageblock series is the alternative that does not need CMA.

### B.1 [00/45 RFC PATCH] 1GB superpageblock memory allocation (2026-04-30)

Cover `<20260430202233.111010-1-riel@surriel.com>` (semcode body truncated;
first paragraph recovered from the patchwork raw copy and from Rik's reply
`<40661a7095b2b28b2476fbb9656e3d5478914779.camel@surriel.com>` to David
Hildenbrand, who noticed the missing text). Based on 1c9982b49613. Posted
"ahead of LSF/MM".

Problem statement: "Some workloads see real performance benefits from using
1GB pages, but allocating 1GB pages has often been limited to hugetlb pages
that were set aside at boot time, or using CMA to keep a fixed amount of
system memory off limits to the kernel. Neither of those are great
solutions, given that modern servers tend to be large, often run multiple
workloads simultaneously, and each workload wants something else. To
address that issue, this patch series divides memory not just into 2MB page
blocks, but into PUD sized superpageblocks, and aggressively tries to steer
unmovable, reclaimable, and highatomic allocations into those
superpageblocks that have already been "tainted" by such allocations."
"This code has been largely written by AI, then nitpicked over by me (with
some early feedback from Johannes and Usama)". Result claimed: 256GB
system running syzkaller + AI analysis, "Out of the 238 superpageblocks in
the normal zone, normally less than 20 get used for unmovable and
reclaimable allocations. I can allocate 50 1GB huge pages without driving
the workload out of memory."

Patch list (45): 01-02 Johannes' pcp buddy patches; 03 trylock for PCP lock
in free path (lock inversion); 04 mm_init zone assignment fix; 05 restore
per-migratetype free counts in /proc/pagetypeinfo; 06 remove watermark
boost; 07 async evacuation of stolen movable pageblocks; 08 track actual
page contents in pageblock flags (PB_has_unmovable/reclaimable/movable);
09 superpageblock metadata; 10 SPB resize for hotplug; 11 SPB fullness
lists; 12 steer pageblock stealing to tainted SPBs; 13 steer movable
allocations to fullest clean SPB; 14 extract claim_whole_block; 15
per-superpageblock free lists; 16 background SPB defragmentation worker; 17
within-superpageblock compaction for clean SPBs; 18 SPB-aware contiguous
and higher-order allocation; 19 prevent atomic allocations from tainting
clean SPBs; 20 aggressively pack non-movable allocations in tainted SPBs;
21 prefer reclaim over tainting clean SPBs; 22 adopt partial pageblocks from
tainted SPBs; 23 DEBUG_VM sanity checks; 24 targeted evacuation and dynamic
reserves; 25 skip pageblock compatibility threshold in tainted SPBs; 26
prevent UNMOVABLE/RECLAIMABLE mixing; 27 deferred SPB evacuation when atomic
allocs would taint; 28 keep PCP refill in tainted SPBs across owned
pageblocks; 29 refuse fragmenting fallback for callers with cheap fallback;
30 drive slab shrink from SPB pressure; 31 cross-non-movable buddy borrow;
32 proactive high-water trigger for SPB slab shrink; 33 refuse to taint
clean SPBs for atomic NORETRY callers; 34 page_reporting walks per-SPB
lists; 35 show_mem; 36 alloc_flags for __rmqueue_smallest; 37 slub/kvmalloc
gfp; 38 per-(zone,order,mt) PASS_1 hint cache; 39 dump_page recursion fix;
40 hibernate walks per-SPB lists; 41 btrfs eb pages movable; 42 cross-MOV
borrow; 43 trigger defrag from allocator hot path; 44 tracepoints
[DROP-FOR-UPSTREAM]; 45 enlarge/unify spb_evacuate_for_order. Rik named
08, 15, 16, 17, 18 as "the patches to focus on when reviewing the ideas".
Only David's cover question and Rik's reply are in the thread; the
reworked v2 followed three weeks later.

### B.2 [RFC PATCH 00/40] mm: reliable 1GB page allocation (2026-05-20)

Cover `<20260520150018.2491267-1-riel@surriel.com>`; patch N is
`<20260520150018.2491267-(N+1)-riel@surriel.com>`. Based on e1914add2799.
Diffstat (computed by Lorenzo): 26 files, +6131/-915, of which
`mm/page_alloc.c | 5064 ++++`. 57-message thread (B3-*.txt). Every patch
carries `Assisted-by: Claude:claude-opus-4.7 syzkaller`.

#### B.2.1 Problem statement and strategy (cover, verbatim)

Same first three paragraphs as B.1, then: "Various strategies are used to
accomplish this goal:
- unmovable and reclaimable allocations are preferentially done from 1GB
  blocks that have already been "tainted" by these allocations
- kernel allocations that can be done as one higher order allocation, or a
  number of smaller allocations (eg. kvmalloc) will fall back to small
  pages, rather than taint a new 1GB block
- movable allocations are preferentially done from clean 1GB blocks, which
  have only free and movable memory inside, starting with the fullest of
  these 1GB blocks
- 2MB allocations follow the same strategy
- 1GB allocations start with the emptiest clean 1GB block
- if a 1GB block is mixed, with some movable pageblocks, some free
  pageblocks, and some unmovable/reclaimable pageblocks, the system has a
  free threshold below which only unmovable and reclaimable allocations can
  be done from that 1GB block
- below that threshold, no new movable allocations are allowed in that 1GB
  block, while new unmovable/reclaimable allocations are still allowed
- when a 1GB block is below that threshold, use the migration code to
  evacuate enough movable memory from the 1GB block to bring free memory in
  that 1GB block back to the threshold
[...] The above strategies also make the core page allocator more
complicated, and slower. In order to avoid that issue, the series is built
on top of Johannes's PCPBuddy series [...]
TODO: compaction "always" succeeds, with a success rate of 99.96% seen in
traces; this sounds great, but it also results in compaction never being
throttled, and compaction blowing out everybody's PCP through
lru_add_drain() calls."

#### B.2.2 Per-patch summary (from the commit messages)

01-02 Johannes' pcp buddy (A.8); 03 remote-free llist (A.8.6); 04 mm_init
zone assignment for unavailable ranges (fix); 05 remove watermark boost
(see review: dropped after Usama objected to the sysctl removal — "I'll
just drop this patch for now"; rationale was that the boost fired in
`try_to_claim_block()` before the claim decision, causing ">150
wakeup_kswapd/min, all order-0 ... Free memory at the time was 38x the high
watermark"); 06 async evacuation: when `try_to_claim_block()` converts a
movable block to unmovable/reclaimable, queue a work item migrating the
remaining movable pages out; 07 `PB_has_unmovable/PB_has_reclaimable/
PB_has_movable` pageblock bits "to track the actual types of pages
allocated within a pageblock, independent of its intended migratetype" —
set at claim time, cleared when buddy merging reconstructs a whole block,
`PB_has_movable` cleared when `isolate_migratepages_block()` scans a whole
block and finds nothing movable; 08 `struct superpageblock` per 1GB
(`nr_free, nr_unmovable, nr_reclaimable, nr_movable, nr_reserved`
pageblock counts, list_head, start_pfn, zone), ~48 bytes each, maintained
from `init_pageblock_migratetype()` and type changes; 09 hotplug resize; 10
fullness lists: categories CLEAN (only free+movable pageblocks) vs TAINTED,
five fullness buckets (FULL, 75%, 50%, 25%, ALMOST_EMPTY; for tainted SPBs
fullness = unmovable+reclaimable pageblocks), `sb_empty` list, `PB_all_free`
bit, debugfs `/sys/kernel/debug/superpageblocks`; 11 `__rmqueue_claim`
bounded scan (`SPB_SCAN_LIMIT=8`) of the same free list for a page in a
tainted SPB before claiming from a clean one; 12 movable PCP refills (pcp
buddy Phase 1) prefer the fullest clean SPB (`sb_preferred_for_movable()`,
`__rmqueue_from_sb()` with scan limit 8), plus ALLOC_NOFRAGMENT propagation
fix in `alloc_pages_bulk_noprof()`; 13 extract `claim_whole_block()`; 14
**per-superpageblock free lists**: `sb->free_area[NR_PAGE_ORDERS]` replaces
the zone-level free_area as the home of all free pages ("Sub-pageblock-order
frees route to the containing SPB's free list via __free_one_page;
whole-pageblock and higher orders likewise. PCP refill, buddy coalescing,
and migratetype steering all consult the per-SPB free_area"); 15
per-SPB `work_struct` defrag worker triggered from `sb_update_list()` when a
tainted SPB drops to <= 1 free pageblock or < 2 pageblocks of free pages,
evacuating movable pageblocks until >= 2 free pageblocks or 3 pageblocks of
free pages; 16 compaction's free scanner walks per-SPB lists; 17 SPB-aware
contiguous allocation (`sb_try_alloc_contig()` for movable >= pageblock_order,
`contig_allocated` SPBs on `spb_isolated`), hooked into
`__alloc_pages_direct_compact()`; 18 atomic allocations: Pass 2b
(sub-pageblock claims inside tainted SPBs, bypassing the 50% threshold),
intermediate `ALLOC_NOFRAG_TAINTED_OK` flag, NORETRY callers return NULL
rather than taint; 19 `SPB_AGGRESSIVE_THRESHOLD` (>8 SPBs): drop the
pageblock_order floor for non-movable claims inside tainted SPBs; 20
"prefer reclaim over tainting clean superpageblocks": reorder
`__rmqueue_smallest` passes (preferred SPBs whole-block then sub-block;
inline whole-block claim from tainted SPBs; whole blocks from empty SPBs;
non-preferred), preserve ALLOC_NOFRAGMENT through the slowpath, drop it
only after reclaim and compaction failed; 21 rmqueue_bulk Phase 2 adopts
partial pageblocks from tainted SPBs (pcp ownership interplay: a block with
`pbd->cpu != 0` is followed rather than skipped); 22 DEBUG_VM counters; 23
dynamic `SPB_TAINTED_RESERVE` (~3% of pageblocks, min 4), targeted
evacuation before NOFRAGMENT drop; 24 prevent UNMOVABLE<->RECLAIMABLE
mixing (`noncompatible_cross_type()`; cross-type relabel only of a fully
free block; steal skips the cross non-movable fallback); 25 deferred SPB
evacuation queued when a claim would taint a clean SPB; 26
`ALLOC_HIGHORDER_OPTIONAL` (set for `__GFP_NORETRY && !__GFP_RETRY_MAYFAIL`
and for atomic-shape requests without NOMEMALLOC/NOFAIL): `__rmqueue`
returns NULL instead of claiming/stealing a clean SPB when a tainted SPB
"has free pages or a free pageblock that could absorb this allocation after
evacuation" (`SPB_HIGHORDER_REFUSED` event); 27 Pass 2c/2d transient
cross-type "borrow" inside tainted SPBs only (UNMOV<->RECL; non-movable
from the MOVABLE list) without relabeling; 28 slab shrink driven from SPB
pressure (later dropped, see B.3 §6); 29 page_reporting / 30 show_mem / 33
hibernate walk per-SPB lists; 31 per-(zone, order, mt) PASS_1 hint cache;
32 dump_page recursion fix; 34 btrfs eb pages movable (merged v7.2); 35
refuse best-effort high-order allocations (order>0, __GFP_NOWARN, !NOFAIL,
no direct reclaim) when the tainted pool "can plausibly serve a smaller
order"; 36 ALLOC_NOFRAGMENT on `alloc_frozen_pages_nolock`; 37 move
helpers; 38 compaction skips empty tainted SPBs as source; 39 compaction
respects tainted SPB reserve in destination selection; 40 tracepoints
[DO-NOT-MERGE].

#### B.2.3 Algorithm (as described; code not independently verified beyond the commit messages)

State: pageblock bits {migratetype, PB_has_unmovable, PB_has_reclaimable,
PB_has_movable, PB_all_free}; per SPB {counts by type, category CLEAN/TAINTED/
EMPTY, fullness bucket, `free_area[order].free_list[mt]`, `nr_free`,
defrag work, `contig_allocated`}; zone lists `spb_lists[cat][fullness]`,
`spb_empty`, `spb_isolated`; pcp-buddy ownership from A.8.

Free: `__free_one_page()` as in v7.3 (merge, retype buddy) but the final
`__add_to_free_list` goes to `sb_of(page)->free_area`; a whole free block
clears all `PB_has_*` and sets `PB_all_free`, bumping `sb->nr_free` and
possibly moving the SPB between buckets (`sb_update_list()`), which can
trigger the defrag worker.

Allocate (`__rmqueue_smallest(zone, order, mt, alloc_flags, walk)`, now a
multi-pass search over SPB lists instead of the zone's `free_area[order]`):
```
Pass 1: preferred category for mt (TAINTED for UNMOV/RECL; CLEAN for MOVABLE), fullness FULL -> ALMOST_EMPTY:
        whole-pageblock buddies first (pcp-buddy refill), then sub-pageblock buddies of mt;
        for movable requests skip tainted SPBs whose sb->nr_free <= spb_tainted_reserve(sb)
Pass 2: non-movable only: claim_whole_block() of a whole free MOVABLE pageblock inside a TAINTED SPB (converted to mt)
Pass 2b: non-movable only: try_to_claim_block() on sub-pageblock movable buddies inside TAINTED SPBs, threshold bypassed
Pass 2c/2d: non-movable only: borrow a page from the other non-movable list / the MOVABLE list of a TAINTED SPB, no relabel
Pass 3: whole blocks from EMPTY SPBs (taints a fresh SPB for non-movable)
Pass 4 (movable): fall back to tainted SPBs above the reserve
then __rmqueue_claim()/__rmqueue_steal() as before, both steered to tainted SPBs by a bounded scan
```
Gates: ALLOC_NOFRAGMENT -> ALLOC_NOFRAG_TAINTED_OK -> no flag relaxation
sequence for atomic requests; NORETRY / HIGHORDER_OPTIONAL / best-effort
callers get NULL instead of tainting; slowpath tries reclaim, compaction and
targeted SPB evacuation before dropping NOFRAGMENT. Evacuation: per-SPB
worker migrates movable pageblocks out of tainted SPBs below the reserve;
`spb_evacuate_for_order()` from the slowpath; async per-pageblock evacuation
after a claim (06), superseded by the SPB worker (15).

#### B.2.4 Review discussion

* **Usama Arif** `<20260522110257.1640781-1-usama.arif@linux.dev>`: will
  kvmalloc falling back to small pages hurt kernel performance / 2M THP?
  does "no new movable allocations are allowed" mean OOM? Rik
  (`<424ae0d6da89dcff3ef72711cc2323226e9f6584.camel@surriel.com>`): maybe
  spill earlier but bound the number of partially-kernel SPBs; movable OOM
  only if the zone is below the low watermark anyway ("If the zone has 300MB
  low watermark, and there are 50MB tied up in those reserved-for-unmovable
  memory areas, it should not cause early OOMs. I don't know if we can end
  up in a situation where somehow the reserved-for-unmovable memory would
  add up to more than the zone low watermark"). Usama on 05/40: removing
  `watermark_boost_factor` breaks userspace ABI; Rik dropped the patch.
* **Lorenzo Stoakes** `<aj9yrlB0TrlYCLlf@lucifer>` (2026-06-27, cc Linus and
  all maintainers): "The series is completely unmergeable as it stands";
  Vlastimil (page allocator maintainer) was not cc'd; "+5,000 lines of code
  to page_alloc.c is a complete non-starter"; no tests; LLM-style dense
  comments and commit messages; `__rmqueue_smallest()` "goes from ~20 lines
  to 604 lines"; pass labels (PASS_1/2/2B/2C/2D) are "a clear sign of a
  broken abstraction"; several patches undo earlier ones ("please just
  rebase"); demands a new file, kdocs, tests, splitting into prerequisite
  series; quotes Documentation/process/generated-content.html. Second mail
  `<akIjA_dqh4OHAYo4@lucifer>`: "NEVER submit unfiltered code generated by
  an LLMs to the list in _any_ form ... put it in a remote repo and link to
  it"; suggests a cover letter structure: problem, proposal, "secret
  sauce", explicit questions, [DO NOT MERGE]/[pre-RFC] tag.
* **Rik's design questions** `<528e3a5fbc27c9dc7a098121c32b7679b4c9962a.camel@surriel.com>`:
  "How do people feel about splitting up the free lists, so each gigabyte
  (well, PUD sized) chunk of memory has its own free lists? How can we
  balance the desire for higher-order kernel allocations, against the
  desire to preserve gigabyte sized chunks of memory that can be used for
  user space? ... How do we balance the desire to keep compaction overhead
  low with the desire to do higher order allocations almost everywhere?"
* **Vlastimil Babka** `<361fd2e5-a5f9-42fe-90fc-bc0af109553e@kernel.org>`:
  on per-gigablock free lists: "now we'd need to search multiple sets of
  lists instead of a single one? What about the overhead?"; a POC for
  measuring that would be useful but need not be posted as a series;
  "How can we have a cake and eat it too? :)"; suggests `[POC NOT-FOR-MERGE]`.
* **Rik's follow-up** `<ec4d1acc0d01cd9d9b6f4c9da4033f8591f9436a.camel@surriel.com>`:
  current code "has to try several gigablocks almost blindly, because there
  is no efficient way to find the right gigablock"; proposes per-order
  bitmaps of gigablocks having free pages of that order plus bitmaps of
  gigablocks with unmovable/reclaimable pages, so "finding a good gigablock
  to allocate from can be done with a bitmap_and and a search", and
  splitting "pick a gigablock" from "allocate a page"; pcpbuddy to go in
  separately; btrfs movable already merged; "things like 'making compaction
  scale' may well end up depending on the gigablock stuff, because lack of
  targeting data seems like a likely cause for why compaction has to try so
  hard."
* 34/40 btrfs: Boris Burkov `<20260520174749.GA1458531@zen.localdomain>`
  (Reviewed-by with a nit), David Sterba, Matthew Wilcox, Christoph Hellwig
  (content not read in detail here); merged in v7.2 as 23fd95663b07.
  33/40 hibernate: Rafael Wysocki `<CAJZ5v0gtkPK7+a3pBgiZRSHp7842L8aaZGOPG+SrdnuNebN0aA@mail.gmail.com>`
  (not read in detail). syzbot ci reported build/boot issues
  (`<6a0eb6a4.170a0220.55718.0291.GAE@google.com>`).

#### B.2.5 Evaluation methodology (B.1/B.2)

256GB syzkaller host: SPBs used by unmovable/reclaimable "< 20 of 238",
50 x 1GB hugetlb pages allocatable under load; per-patch observations
(e.g. 26/40: 16GB QEMU "2 tainted Normal SPBs out of 13"; 27/40: 250GB
btrfs host "12 tainted Normal-zone SPBs grew from 4 baseline" before Pass
2c; 18/40: a gfp=0x152820 PCP refill tainting a clean SPB at boot+90min);
tracepoints (`spb_alloc_walk` outcomes), `/sys/kernel/debug/superpageblocks`,
restored per-migratetype counts in `/proc/pagetypeinfo` (05/45). No
latency / IRQ-off numbers were posted for this version.

### B.3 [RFC PROTOTYPE] mm: reliable 1GB page allocation = "gigablocks" (2026-10-04)

Mail `<20261004013657.03a63c4c@fangorn>` (no patches on the list; code in
https://github.com/rikvanriel/linux/tree/riel/gigablock-2026-10-03, 36
patches on v7.3-rc1; design doc https://linux-mm.org/GigaBlocks rev 6,
saved as `patchwork-raw/gigablocks.txt`). Replies: Dev Jain
(`<55adcc67-e545-4bf5-93ba-7e4180f1b523@arm.com>`, asked whether a
`MIGRATE_POLLUTED` migratetype was considered; Rik: "Don't the first half a
dozen or so changes from this prototype do that already?"). This is a
complete redesign relative to B.2: **no per-gigablock free lists, no
PCP-buddy dependency, no superpageblock fullness buckets**; the fast path is
the stock per-migratetype `zone->free_area[]`.

#### B.3.1 Problem statement (mail + doc §1)

"A 1GB page needs a 1GB-aligned range in which every page is free or
movable; one unmovable page disqualifies the range. Over time a small
amount of kernel memory spreads across nearly every range. On a 765GB node
after 53 days of build and filesystem work, none of 754 1GB ranges was free
of non-movable pageblocks. On a 253GB test host the same class of workload
mixed 251 of 254 ranges in 9.2 hours, and a request for eight 1GB pages
returned none." Doc: "the median 1 GiB range was 13.0% non-movable while
the machine as a whole was 13.1% non-movable" — "The problem is placement,
not necessarily the amount of non-movable memory."

Design questions Rik asked for feedback on (mail): "Using only
zone->free_area by migrate type in the fast path; Moving pages around in
the slow path, to keep the kernel free lists stocked; Some amount of
scanning in the page allocation code if the kernel free lists cannot
satisfy an allocation, in order to claim a block in a mixed gigablock;
Using compaction to evacuate movable content from pageblocks claimed for
kernel use; The policy of restricting how much kernel allocations can claim
new pageblocks anywhere; The policy of letting movable allocations fall
back to the kernel free lists once the movable free list is exhausted".
Diffstat: 13 files, +5015/-1437 (page_alloc.c 5553 lines changed) — Rik
himself says this "adds too much code to page_alloc.c".

#### B.3.2 Terms and state (doc §2-3)

| term | meaning |
|---|---|
| pageblock | migratetype unit (512 pages on x86-64) |
| gigablock | physically aligned 1 GiB span (fixed at 1 GiB, *not* PUD_SIZE; 512 pageblocks on x86-64) |
| mixed gigablock | tracked gigablock with >= 1 non-movable (UNMOVABLE or RECLAIMABLE) pageblock (`nr_nonmovable_blocks > 0`) |
| unmixed | tracked gigablock with none |
| borrow | movable content inside a non-movable pageblock (`PB_migrate_mixed`) |
| claim | movable pageblock converted to the allocation's non-movable type (`__rmqueue_claim()`) |
| target | the partly mixed gigablock tried first by claims (`zone->gigablock_target`) |
| seed / refill | whole free movable pageblocks converted ahead of demand |
| release | whole free non-movable pageblocks returned to movable lists (`nonmovable_release_excess()`) |
| evacuation | movable pages migrated out of a non-movable pageblock (`gigablock_evacuate_block()`) |

New pageblock bits: `PB_migrate_mixed` ("non-movable block may contain
movable pages", a conservative hint) and `PB_has_nonmovable` ("last content
scan found non-movable pages", diagnostics only). Per gigablock:
`nr_nonmovable_blocks` (maintained at the type-change site under
zone->lock), `nr_nonmovable_blocks_seen`, `total_blocks`, `scan_block`,
`scan_missed`, `resisted[]` (per-pageblock u32: low 16 bits actionable
movable count, high 16 bits evacuation cycle). Per zone: `nr_free_nonmovable`
("Exact free pages on unmovable and reclaimable buddy lists; shown in
/proc/zoneinfo"), `nr_mixed_gigablocks`, `gigablock_target`,
`gigablock_scan`, `gigablock_release_cursor`, `claims_since_refill`,
`gigablock_evac_credits` (saturating, cap 64), `gigablock_borrow_epoch`,
`gigablock_swept_epoch`, epoch probe fields, evacuation cursor / cycle /
pass / block / lock. `task_struct->in_gigablock_putback`;
`pgdat->kcompactd_evacuate_zones` bitmap.

Activation: `CONFIG_CONTIG_ALLOC && CONFIG_HUGETLB_PAGE && CONFIG_ARCH_HAS_GIGANTIC_PAGE`;
`gigablocks=off`; a zone is tracked only if its boot-time 1 GiB-aligned
span covers >= 2 gigablocks; geometry frozen at boot; any memory hotplug
on a tracked zone sets `ZONE_GIGABLOCK_OFF` permanently; partial pageblocks
at zone boundaries are untracked (up to 512 MiB per boundary on arm64/64K).

Prerequisite accounting fixes (patches 1-2 = B.4 patches 2 and 1): count a
merged buddy's pages under the merged type; count guard pages as free
again when their buddy merges (needed because `nr_free_nonmovable` is a
per-type free count that must stay exact).

#### B.3.3 Allocation policy (doc §4), pseudocode precision

Movable-side state machine for a tracked pageblock (doc §4.1):
```
Movable --(whole-run claim, seed or refill)--> NonmovableWhole
Movable --(partly used claim; set PB_migrate_mixed)--> NonmovableBorrowed
NonmovableWhole --(movable allocation or LRU arrival)--> NonmovableBorrowed
NonmovableBorrowed --(evacuation clears movable content)--> NonmovableWhole   (hint may remain)
NonmovableWhole --(release or checked movable claim)--> Movable
NonmovableBorrowed --x-- Movable   (movable conversion refused while kernel content remains)
Movable --x--> Movable  (non-movable steal or capture of a tracked movable block refused)
```
Three "unaccounted crossings" are closed so that **every non-movable use
of a tracked movable pageblock either changes the block type or is refused**:
1. `__rmqueue_steal()` never gives a non-movable allocation pages from a
   tracked movable block (= B.4 patch 4).
2. A non-movable claim converts every pageblock of the free run it takes;
   a partly used pageblock is converted and marked mixed (= B.4 patch 3
   plus whole-run conversion).
3. `compaction_capture()` refuses a tracked movable block for a non-movable
   request (B.4 patch 5 instead *claims* it — the two postings differ here;
   doc §4.1 says the block "reaches the movable free list and the
   allocation retry goes through the normal claim path").
Movable conversion inspects content first: `__isolate_free_page()` keeps a
block non-movable if it still holds kernel pages (`gigablock_keep_nonmovable`);
highatomic unreserve keeps such a block on the first pass and releases it
as UNMOVABLE on later/forced passes.

Fast path: `__rmqueue_smallest(order, mt)` on the zone lists, unchanged.
"The idea is to satisfy kernel allocations from the unmovable and
reclaimable free lists, while movable allocations come from the movable
free lists." Movable allocations may fall back to the kernel lists
("That content can always be moved later").

Slow path for a non-movable request whose own list is empty (doc §4.2):
```
walk orders MAX_PAGE_ORDER..down; at each order prefer the other non-movable type, then movable
  other non-movable type: claim if compatible (existing try_to_claim_block rules)
  first movable fallback and order < pageblock_order and scans ready:
      MIXED SEARCH: try zone->gigablock_target (half of the budgets), then round-robin from zone->gigablock_scan
         over eligible partly-mixed gigablocks; budgets per claim: 4 content scans, 256 pageblock checks, 64 eligible gigablock visits
         accept a movable pageblock only if it holds a buddy of >= requested order
         buddy >= pageblock_order: take the whole run, retype every pageblock
         else: convert that one pageblock, move its free pages to the requested type, mark PB_migrate_mixed, allocate
         on miss: request evacuation if the gate opens (see below); continue the size-ordered fallback
  movable candidate in an UNMIXED tracked gigablock:
      ALLOC_HAS_FALLBACK (higher-order __GFP_NORETRY with caller fallback): refuse
      otherwise: remember as "skipped candidate", continue
no ALLOC_NOFRAGMENT: __rmqueue_steal() but tracked movable blocks are refused (untracked ones remain eligible)
if a skipped candidate was remembered: LAST RESORT claim of the unmixed block (never fail the allocation for placement);
   newly mixed gigablock may be SEEDED with wholly free movable runs if headroom permits
else return NULL (caller falls back / next zone)
```
Supply (doc §4.4): seed on first mixing; every 64th qualifying claim may
refill the target with whole free runs; both bounded by two headroom
tests: free non-movable pages < zone high watermark AND < one third of all
free pages; at most 512 pageblocks per call. Release: when the non-movable
pool is above the high watermark, `nonmovable_release_excess()` returns
wholly free non-movable blocks to movable lists (<= 16 candidate
gigablocks per call, <= 32 blocks, target excluded). "Whole-run conversion
matters. Moving the free pages of a multi-pageblock buddy without changing
every covered pageblock's type would put movable-typed blocks on a
non-movable free list and break both accounting and fallback behavior."
Measured: "An exact-tip function-graph run under claim load recorded a
6.329-microsecond maximum in gigablock_alloc_flags()", IRQ-off worst case on
very large zones "remains a measurement concern".

#### B.3.4 Evacuation (doc §5)

Requests: a partly used claim by the mixed search, or a mixed-search miss,
each only if the claim-time gate passes; adds a saturating credit (cap 64),
sets the zone bit in `kcompactd_evacuate_zones`, wakes kcompactd after
zone->lock is dropped (only for ALLOC_KSWAPD / __GFP_KSWAPD_RECLAIM
requests; others wait for the 500 ms / 32 s kcompactd poll). Gate, in
order: watermark (stop if `nr_free_nonmovable >= high`), share (stop if
non-movable lists hold >= 1/3 of free pages), epoch (stop if a complete
cycle cleared nothing and no movable arrival advanced `borrow_epoch`
since), with a 32-second probe escape. One pass: walk mixed gigablocks from
a shared cursor; per gigablock scan non-movable pageblocks in two phases
(PB_migrate_mixed-marked first, then unmarked); one pageblock per IRQ-off
section; count kernel/reserved/actionable-movable pages (hugetlb excluded,
no evacuation path for it); skip if the resistance record (count+cycle)
matches and is younger than 4 cycles; isolate+migrate movable folios
(MIGRATE_SYNC_LIGHT, LRU caches disabled from the first attempt to pass
end); recount; "cleared" iff no movable page remains. Bounds per pass: 64
migration attempts, 256 pageblock checks, 64 gigablock visits; resumable
cursors. Liveness: `borrow_epoch` advanced once per cycle by any movable
arrival into a non-movable block; a cycle that clears nothing records its
start epoch into `swept_epoch`; equal epochs close the gate.

Explicitly rejected: an automatic slab shrink (3,120 passes freed 392
objects in 316 ms on a 39.6M-empty-file test and "did not reduce slab,
mixed-gigablock or non-movable-pageblock growth"); "empty and claim movable
pageblocks as an evacuation fallback" (source pages get reused as
destinations while migration runs).

#### B.3.5 Measurements (doc §7) and limits (doc §8)

Earlier prototype, two identical 256 GiB Bergamo hosts, 22.1 h soak (anon,
tmpfs, 64 GiB page cache, dentries/sockets/page tables): mixed gigablocks
33/254 and 32/254; eight 1 GiB pages obtained in 40 ms / 441 ms; 9,076 /
9,053 pageblocks cleared by evacuation; 583M / 570M pages migrated; 0 direct
passes. Stock v7.3-rc1: 251/254 mixed in 9.2 h, 0 of 8 1 GiB pages; a
17-hour run 252/254 and 15 of 100. Bulk-wake test: 4,096 x
`alloc_pages_bulk(GFP_NOWAIT)` of 512 pages, 312 queued evacuation,
first wake <= 143 us. Background evacuation function-graph maximum
45.298 us. Observability: ~45 new vmstat counters (`gigablock_claim_*`,
`gigablock_evac_*`, `gigablock_steal_skipped`, `highatomic_free_to_movable`,
`contig_frozen_range_*`), `free_nonmovable` in /proc/zoneinfo, debugfs
`extfrag/gigablocks`, `extfrag/gigablock_contig`, `extfrag/gigablock_evacuate`.

Accepted limits (doc, verbatim where short): no injected-ENOMEM coverage;
skipping an unmixed gigablock may move the allocation to another
zone/node first; "Movable-typed pageblocks are never evacuation candidates
... a block that is 100% full of page cache never enters that chain until
reclaim frees something in it"; orders >= pageblock_order use the
size-ordered claim path; "Highatomic reservation and cross-type buddy
adoption can still choose a gigablock without placement policy"; a
__GFP_MOVABLE page that never reaches the LRU "can remain non-movable
content in a movable block"; hotplug disables tracking; boundary blocks
untracked; the mixed search still runs "in the allocation hot path under
zone->lock with interrupts off" (moving it to watermark-maintenance paths
is future work); "Block device cache is allocated as UNMOVABLE, but has a
.migrate_folio callback". Tech debt: page_alloc.c too large; planned
`gigablock.c`.

### B.4 [RFC PATCH 0/5] mm/page_alloc: keep non-movable pages out of movable pageblocks for THP (2026-10-06)

Cover `<20261007021250.1665929-1-riel@surriel.com>`, base 67f0943b394d9;
patches `<20261007021250.1665929-{2..6}-riel@surriel.com>`; +88/-42 in
mmzone.h and page_alloc.c; each patch `Assisted-by: LLM`. Reviews by Zi Yan,
Dev Jain, Johannes Weiner on 2026-10-14/15. Patch 1 was re-sent standalone
on 2026-10-16 (`<20261016122304.5b1eba8e@fangorn>`, Fixes: e0932b6c1f94,
Cc stable; R-b Zi Yan, Dev Jain, Johannes) and is in -mm/next as
1503710b3b0c (not in v7.3).

Problem statement (cover): "Zi Yan took a look [at the prototype], and
pointed out that the first patches in the series might help with THP
allocation. Testing showed he is right. Having this code be useful by
itself changes the gigablock merge plan. It can now be done in stages:
1) Pageblock claiming fixes & improvements ... This is the only code in the
fast path. 2) Page compaction, evacuation, and free list threshold changes
... 3) The actual gigablock targeting ... Current page allocation policies
cause the THP allocation success rate to collapse under sustained
non-movable demand. A single non-movable page in a movable-type page block
prevents that page block from being used for a THP, but it does not prevent
kcompactd from spending time on that block. Three paths mix unmovable pages
into movable-typed blocks. try_to_claim_block() converts a movable block for
a non-movable allocation only when half its pages are free or compatible.
__rmqueue_steal() takes pages without converting at all, and a bulk batch
that steals once never reaches the claim path again. compaction_capture()
hands a merged movable block to a non-movable request with no type change."
"The series is preventive: it keeps new placements to their own type and
stops polluting movable block. The next step, for another series, will be
to evacuate movable content from pageblocks stolen by non-movable
allocations".

Per patch, with the rule change:

1. **count guard pages as free again when their buddy merges**: since
   e0932b6c1f94 `clear_page_guard()` no longer touches counters, so every
   merged guard page made `NR_FREE_PAGES` drift below buddyinfo (16GB VM,
   `debug_pagealloc=on debug_guardpage_minorder=1`: drift 79205 -> 45 pages
   after load). Fix in `__free_one_page()`:
   ```c
   if (page_is_guard(buddy)) { clear_page_guard(zone, buddy, order); account_freepages(zone, 1 << order, migratetype); }
   ```
2. **count a merged buddy's pages under the merged type**: when a merge
   retypes the buddy (`buddy_mt != migratetype`), also
   `account_freepages(zone, -(1<<order), buddy_mt); account_freepages(zone, 1<<order, migratetype);`
   — "unobservable today" but required by any per-type free counter
   (gigablocks' `nr_free_nonmovable`). Dev Jain: possible transient
   under/overflow and vmstat pcp threshold churn on arm64 64K/pageblock_order 5
   (MAX_PAGE_ORDER >> pageblock_order); Johannes: simpler to drop the
   "single account_freepages() + __add/__del" optimisation and use the
   accounting variants directly; Rik: "Lets defer this change until later."
3. **convert any movable pageblock on a non-movable allocation**: new
   `zone_spans_pageblock()` and `should_claim_used_block()`:
   ```c
   if (!zone_spans_pageblock(zone, start_pfn)) return false;        /* straddling blocks never change type */
   if (page_group_by_mobility_disabled) return true;
   if (is_migrate_movable(start_type)) return free_pages + movable_pages == pageblock_nr_pages;  /* non-movable -> movable only if NO non-movable page present */
   if (is_migrate_movable(block_type)) return true;                 /* movable -> non-movable: ALWAYS, however few pages are free */
   return free_pages >= (1 << (pageblock_order - 1));               /* UNMOVABLE <-> RECLAIMABLE: half free */
   ```
   replacing the `free_pages + alike_pages >= half` rule for all cases.
   "When other pages in the block are freed later, they end up on the
   non-movable free lists, directing more non-movable allocations to the
   already non-movable page blocks."
4. **skip movable blocks during non-movable steals**: in `__rmqueue_steal()`
   ```c
   if (!is_migrate_movable(start_migratetype) && is_migrate_movable(fallback_mt) &&
       !page_group_by_mobility_disabled && zone_spans_pageblock(zone, page_to_pfn(page)))
           continue;
   ```
   Movable is last in `fallbacks[]` for both non-movable types, so the
   steal returns NULL and "the allocation will loop around to a claim,
   another zone, or reclaim" (the sticky RMQUEUE_STEAL mode from A.5 is the
   reason a bulk batch otherwise never re-tries a claim). Counted 2654 /
   5341 / 5272 such steals per boot on a 3 GB guest; allocstall_normal and
   compact_stall unchanged within noise.
5. **claim blocks captured for non-movable use**: in `compaction_capture()`,
   after the existing refusal of `< pageblock_order` movable buddies,
   `if (capc->migratetype != MIGRATE_MOVABLE && migratetype == MIGRATE_MOVABLE) { change_pageblock_range(page, order, capc->migratetype); migratetype = capc->migratetype; }`
   so a whole movable block captured by a non-movable compactor is
   converted; a movable capture still steals without retyping.

Resulting rule set (B.4 applied on v7.3): a non-movable page is placed in
a MOVABLE-typed block only via (a) the forced last-resort paths that B.4
leaves (none in `__rmqueue`; `page_group_by_mobility_disabled`;
straddling blocks), or (b) sub-pageblock compaction capture is still
refused; therefore **after B.4, `type(block) == MOVABLE` implies no page in
the block was allocated as UNMOVABLE/RECLAIMABLE while the block had that
type** (modulo zone-straddling blocks and pre-existing content); the
converse — a non-movable block may contain movable pages — is explicitly
allowed and left to a later evacuation series.

Evaluation (cover): 64GB 8-vCPU KVM guests, THP=always, defrag=always,
khugepaged off, 8GB swap; fragmented base (10GB mlocked, 36GB aged anon,
background unmovable), 8 rounds of "type-pressure buildup" (NOHUGEPAGE
touch drain shrinking 2.75GB/round, 550 pagetable-heavy processes, 200,000
slab files, then a 2GB 8-thread THP probe); 4 runs:
```
                                   patched        base
rounds with <50% success            7/31         16/31
THP alloc success rate @r4       74% (47-98)  42% (25-67)
blocks with unmovable pages @r8     43-154     1674-2131
```
"a round-2 probe on the series kernel compacts 690 of 697 attempts at 92.6%
THP where the base compacts 47 of 376 at 4.7%". Blocks with unmovable pages
counted from /proc/kpageflags; success from thp_fault_alloc.

Review:
* Zi Yan R-b on 1/5 (`<AD43E3BA-72CF-4066-83C3-9CF554AACEEF@nvidia.com>`).
* Johannes on 3/5 (`<20261014204836.GI371161@cmpxchg.org>`): "I like this
  in theory, but wonder how this behaves in practice. The block is claimed,
  but the movable constituents aren't proactively kicked out. The next
  unmovable request might well claim another mostly movable block, and so
  forth. With a flurry of short-lived unmovable allocations, this might
  explode the unmovable blocks, which will be hard to recover especially
  when you raise the bar on *that* direction." Rik offered to resend as a
  larger series: "1) the pageblock claiming 2) per migrate type free lists
  3) evacuation of movable pages from unmovable pageblocks, when the kernel
  free lists fall below a watermark".
* Dev Jain (`<087678bc-41f8-4250-bde9-e9fe9399e67b@arm.com>`): "applied
  as-is would regress stuff: we may have lots of UNMOVABLE pageblocks with
  lots of movable allocations, unable to be rescued, hurting mTHP
  allocations." Rik asked how to proceed; **open** as of the archive date.

## C. Related threads referenced by the reviewers

### C.1 Yu Zhao, [LSF/MM/BPF TOPIC] TAO: THP Allocator Optimizations (2024-02-29)

`<20240229183436.4110845-1-yuzhao@google.com>`; chapters
`<20240229183436.4110845-{2,3,4,5}-yuzhao@google.com>` (THP zones, THP
shattering, THP HVO, PGHO/fungibility); 32-message thread (C1-*.txt). Chapter
One introduces *policy zones* `ZONE_NOSPLIT` (movable, minimum order) and
`ZONE_NOMERGE` (movable, exact order) after ZONE_MOVABLE: "Since these two
zones only can serve THP allocations (__GFP_MOVABLE | __GFP_COMP) ...
compaction is not needed for these two zones"; "Implementing the same idea
in the pageblock granularity has also been explored but rejected at Google
... mainly due to its inability to be smoothly extended to 1GB THPs". Not
merged (a 2024-05-15 reply pair `<CAOUHufZE87n_rR9EdjHLkyOt7T+Bc3a9g1Kct6cnGHXo26TDcQ@mail.gmail.com>`
carries large attachments; not analysed). Johannes' reply
`<20240306155110.GB891917@cmpxchg.org>` is the clearest statement of the
2M-vs-1G split: Meta/CMU "Contiguitas" (dynamic CMA region, policy by
migratetype not order; https://dl.acm.org/doi/pdf/10.1145/3579371.3589079);
auto-sizing needed ("some form of auto-sizing inside the kernel will make
the difference between this being a general-purpose OS feature and 'this is
useful to hyperscalers'"); "we likely need both - one for 2MB and smaller,
and one for 1GB" because 1GB regions are hard to grow at runtime ("we have
no control over the lifetime of kernel allocations"). Zi Yan
`<E4D51C5E-3CD3-44A2-A37F-1A58FEE1D6DB@nvidia.com>`: 1GB THP implementation
challenges (triple mapping, migration, fault latency) — "more likely to have
1GB large folio without much of the transparent feature". Vlastimil
`<dbb6209a-cf22-4d51-9f67-ba4b4c28ff63@suse.cz>` on Barry Song's OPPO
per-pageblock variant (QUAD_TO_TRIP/TRIP_TO_QUAD migratetypes) and per-zone
LRU. Kaiyang Zhao `<ZfIkDWdEsvQMeBR9@box>`.

### C.2 Kaiyang Zhao, [RFC PATCH 0/7] confining unmovable allocations (2024-03-20)

`<20240320024218.203491-1-kaiyang2@cs.cmu.edu>` (based 6.4). Quotes the
"<7% of memory yet 34% of 2M blocks" finding; confines unmovable
allocations to non-MOVABLE zones and movable ones to ZONE_MOVABLE
("Movable allocations can temporarily reside in the unmovable zones, but
will be proactively moved out by compaction" — patch 5 "proactively move
pages out of unmovable zones in kcompactd", patch 3 "compaction accepts a
destination zone"); resizing via hotplug driven by per-allocation-type
reclaim scan counters (patches 6-7) instead of the earlier PSI extension
("enlarges the scheduler cacheline footprint"). Only Zi Yan replied
(missing references). Not merged.

### C.3 Zi Yan, Make MIGRATE_ISOLATE a standalone bit (RFC 2024-08-28 ... v10 2025-06-16) — merged v6.17

RFC `<20240828202240.2809740-1-ziy@nvidia.com>`, v2 2025-02-14
`<20250214154215.717537-1-ziy@nvidia.com>`, v3..v10 (v10
`<20250617021115.2331563-1-ziy@nvidia.com>`); commits `42f46ed99ac6`
pageblock flags functions clean up, `e904bce2d9d4` make page isolation a
standalone bit, `1bc3587a88d2` initializing pageblock as isolated,
`b1df9c5713dc`/`7a3324eb66f6`/`d1554fb63020` remove migratetype parameters
from isolation functions (all v6.17). Motivation: "setting a pageblock to
MIGRATE_ISOLATE overwrites its original migratetype. This causes pageblock
migratetype loss during alloc_contig_range() and memory offline, especially
when the process fails ... and the code tries to undo the finished pageblock
isolations." Design: 8 pageblock bits per block, `PB_migrate_isolate` set
atomically, `set_pageblock_migratetype()` refuses MIGRATE_ISOLATE,
`{set,clear}_pageblock_isolate()` / `toggle` in page_isolation.c; perf
unchanged (0.12%/0.02% in offline/online of 40GB). This is the fix David
asked for in the hygiene v2 thread. Also by Zi Yan: "Use pageblock_order for
cma and alloc_contig_range alignment" (v11 2022-04-25
`<20220425143118.2850746-1-zi.yan@sent.com>`, merged v5.19 — the origin of
`isolate_single_pageblock()` whose race A.2 patch 9 fixed), the 2020-2021
1GB PUD THP RFCs (`<20200902180628.4052244-1-zi.yan@sent.com>`,
`<20210224223536.803765-1-zi.yan@sent.com>`), "Enable >0 order folio memory
compaction" (v7 2024-02-20, merged v6.9), and "rename CONFIG_PAGE_BLOCK_ORDER
to CONFIG_PAGE_BLOCK_MAX_ORDER" (`<20250604211427.1590859-1-ziy@nvidia.com>`,
the `PAGE_BLOCK_MAX_ORDER` used by A.8's `NR_PCP_ORDERS`). No "make
MAX_PAGE_ORDER ..." series by Zi Yan was found in the archive
(semcode `-s 'MAX_PAGE_ORDER|MAX_ORDER'` returned nothing relevant) — **UNVERIFIED**
whether such a posting exists under another subject.

### C.4 David Hildenbrand, rework conditional splitting >= pageblock_order pages when freeing (v2 2024-12-10)

`<20241210102953.218122-1-david@redhat.com>`: after `e98337d11bbd`
(alloc_contig __GFP_COMP) the free path split every > pageblock_order page
into pageblocks; David proposed checking `pfnblock_migratetype_equal()`
first. Johannes NAKed (`<20241210211613.GC2508492@cmpxchg.org>`): "The
buddy allocator operates on the assumption of MAX_PAGE_ORDER. If we support
folios of a larger size sourced from other allocators, then it should be the
folio layer discriminating" — relevant invariant: a free buddy never exceeds
MAX_PAGE_ORDER and `split_large_buddy()` exists only for isolation/contig.

### C.5 pcp mechanics threads (Vlastimil, Joshua Hahn, Mel)

* Vlastimil [PATCH 0/3] pcp locking cleanup (2026-02-27,
  `<20260227-b4-pcp-locking-cleanup-v1-0-f7e22e603447@kernel.org>`, merged
  v7.1: `a373f371166d`, `0a2c52a9a2f5`, `e9c01915ae2b`): pcp bypassed
  entirely on UP; removes `UP_flags` irqsave; Johannes acked. The pcp buddy
  RFC (A.8) was written against the pre-cleanup locking and would need
  rebasing.
* Joshua Hahn [PATCH v5 0/3] Batch callers of free_pcppages_bulk (2025-10-14,
  `<20251014145011.3427205-1-joshua.hahnjy@gmail.com>`, merged v7.0 as
  `fc4b909c368f` etc.): softlockups on 1TB/316-CPU Meta hosts because
  `free_pcppages_bulk` freed 2k+ pages under zone->lock; batch by
  `pcp->batch`; kbuild sys time -11.9% on the large machine. Also his
  "Occasionally relinquish zone lock in batch freeing" (2025-08-18,
  `<20250818185804.21044-1-joshua.hahnjy@gmail.com>`, not dumped) and
  "pcp->batch cleanups". Mel Gorman's historical pcp series (2021-2022
  high-order pcp caching, local_lock) appear in the patchwork cover listing
  but are outside the 2023+ window.
* Yu Zhao [PATCH mm-unstable v3] keep track of free highatomic (2024-10-28,
  `<20241028182653.3420139-1-yuzhao@google.com>`, merged v6.12 as
  `c928807f6f6b`): `zone->nr_free_highatomic` maintained in
  `account_freepages()` (possible only because of the hygiene series'
  consolidated accounting) to replace the over-estimate
  `nr_reserved_highatomic` in `__zone_watermark_unusable_free()`; OOM with
  1GB of "reserved" highatomic that held no free pages. Acked Vlastimil,
  Johannes.

### C.6 Fallback-code semantics threads (Brendan Jackman, Alexander Gordeev, Carlos Song)

* Brendan Jackman [PATCH] Clarify some migratetype fallback code
  (2025-02-14, `<20250214-clarify-steal-v1-1-79dc5adf1b79@google.com>`):
  rename can_steal -> whole_block / block_claimable. Johannes' reply
  `<20250214212647.GB233399@cmpxchg.org>` is the most explicit pre-A.3
  statement of the effective claim rules: "We always steal the block if at
  least half of it is free. If less than half is free, but more than half
  is compatible (free + alike), we currently do movable -> non-movable
  conversions. We don't do non-movable -> movable (won't get to the
  majority scan) ... However, we do non-movable -> movable conversion if
  more than half is free. This is seemingly in conflict with the previous
  point." and that compaction's `__compact_finished()` uses only the
  `find_suitable_fallback()` subset "Even if the allocator won't convert the
  block due to the majority scan". Vlastimil's long reply
  `<764394d9-592c-4d68-8910-67362dd8810a@suse.cz>` (not excerpted). The
  renames landed as `should_try_claim_block()` / `try_to_claim_block()`
  (v6.15), later `enum fallback_result` (23378be820a3, v7.2).
* Brendan Jackman [PATCH] Add lockdep assertion for pageblock type change
  (2025-02-27, `<20250227-pageblock-lockdep-v1-1-3701efb331bb@google.com>`):
  `lockdep_assert_once(system_state == SYSTEM_BOOTING || in_mem_hotplug() ||
  lockdep_is_held(&page_zone(page)->lock))` in `set_pageblock_migratetype()`;
  "Since the migratetype hygiene patches, the locking here is a bit more
  formalised"; Acked by Vlastimil; Brendan's ASI work also stores state in
  the pageblock type. v7.3 `mm/page_alloc.c` contains no
  `lockdep_assert_once`/`in_mem_hotplug` in `set_pageblock_migratetype()`
  (grep), so this patch was apparently not merged in that form; the
  locking rule itself is documented by `account_freepages()`'s
  `lockdep_assert_held(&zone->lock)`.
* Alexander Gordeev [PATCH] change all pageblocks migrate type on coalescing
  (2025-12-12, `<20251212151457.3898073Add-agordeev@linux.ibm.com>`, v2
  `<20251215081002.3353900A9c-agordeev@linux.ibm.com>`, merged v7.0 as
  `7838a4eb8a1d`): on s390 with MAX_PAGE_ORDER > pageblock_order+1 the merge
  only retyped the buddy's *first* pageblock, tripping the hygiene
  `VM_WARN_ONCE` in `expand()`; fix uses `change_pageblock_range(buddy, order, migratetype)`.
  Vlastimil: "we haven't seen this before because it's common that
  pageblock_order is just one below MAX_ORDER"; Johannes: Fixes should be
  e6cf9e1c4cde. Dev Jain's remark in B.4 ("MAX_PAGE_ORDER > pageblock_order
  confuses things so much") refers to the same class of issue.
* Carlos Song, "Ask help about this patch c0cd6f557b90" (2025-04-02,
  `<VI2PR04MB11147E11724F867F4FCB6677DE8AF2@VI2PR04MB11147.eurprd04.prod.outlook.com>`):
  i.MX7 worst-case zone->lock+irqoff 1 ms -> 90 ms; resolved by A.5
  (Tested-by). (Thread dump failed because of a leading space in the
  message-id; content taken from the A.5 changelog.)

### C.7 Other context

* Mel Gorman's position on sticky anti-mixing (A.1 reply) and David
  Hildenbrand's hotunplug argument (A.1) are the canonical "why fallbacks
  must remain possible" statements; Vlastimil's "How can we have a cake and
  eat it too?" (B.2) restates the tension between high-order kernel
  allocations and 1GB preservation.
* Hygiene follow-ups by others in v7.x: `9f2fd03c9bde` use existing
  highatomic reserves on the buddy fastpath (v7.3), `b480cbb07102` don't
  increase highatomic reserve after pcp alloc (v7.1), `6a204d4b14c9` only
  set ALLOC_HIGHATOMIC for __GFP_HIGH (v6.18), `23378be820a3` don't overload
  migratetype in find_suitable_fallback() (v7.2), `4c0ed883e051` fix
  defrag_mode for non-reclaimable allocations (v7.2), `c544a952ba61`
  increase pcp->free_count threshold to trigger free_high (v6.16).

## D. Invariants and properties to formalize

Notation: `B` ranges over pageblocks, `type(B) ∈ {U, M, R, H, CMA, ISO}`
(ISO = isolate bit set), `free_list[o][t]` the zone buddy lists, `pcp[c]`
the per-CPU cache of CPU c, `owner(B) ∈ {zone} ∪ CPUs`.

### D.1 Established and enforced today (v7.3; hygiene series A.2 + follow-ups)

1. **Free-list type hygiene.** For every free buddy `p` of order `o` on
   `free_list[o][t]`: `type(block(p)) = t`, where `type` returns ISO if the
   isolate bit is set. Enforced by `VM_WARN_ONCE` in `__add_to_free_list`,
   `move_to_free_list`, `__del_page_from_free_list`. (Before v6.10 this was
   violated by pcp caching, partial block moves, zone-straddling blocks,
   unlocked type reads, and isolation races.)
2. **Homogeneous large buddies.** For a free buddy of order `o >
   pageblock_order`, all `2^(o-pageblock_order)` pageblocks it covers have the
   same type (merge retypes the buddy's whole range: e6cf9e1c4cde +
   7838a4eb8a1d; claims of `current_order >= pageblock_order` use
   `change_pageblock_range`; isolation splits straddling buddies under the
   lock: fd919a85cd55). Merging across {CMA, ISO, H} vs others is refused
   (`migratetype_is_mergeable`).
3. **Locking.** `type(B)` for a block inside a zone changes only while
   holding that zone's `zone->lock` (55612e80e722; lockdep assert C.6).
   Blocks that straddle a zone boundary are never retyped or moved
   (`prep_move_freepages_block` / `zone_spans_pageblock`).
4. **Transactional conversion.** A block conversion `t -> t'` is: (check
   feasibility) ; (move all free pages of B from `free_list[*][t]` to
   `free_list[*][t']`) ; (set `type(B) = t'`), all under `zone->lock`; if the
   move cannot be done, the type is not changed (c0cd6f557b90). Highatomic
   reservation adds `nr_reserved_highatomic += pageblock_nr_pages` only after
   the move+retype succeeds.
5. **Free accounting.** `NR_FREE_PAGES = Σ_{t ≠ ISO} Σ_o 2^o · |free_list[o][t]|`
   (pages cached on pcp lists have left the zone free lists and are *not*
   counted as free; isolated free pages are not counted either);
   `NR_FREE_CMA_PAGES`, `nr_free_highatomic` and `NR_FREE_PAGES_BLOCKS`
   (= Σ over `o >= pageblock_order`, `t ≠ ISO`) are exact functions of the
   lists (e0932b6c1f94, c928807f6f6b, a211c6550efc). Known residual bugs:
   guard pages (B.4/1, fix in -mm) and per-type counts on cross-type merges
   (B.4/2, deferred).
6. **Fallback policy (A.3, A.5).** Under ALLOC_NOFRAGMENT a request of type
   `t` obtains pages only from `free_list[*][t]`, CMA (if ALLOC_CMA), or by
   converting a *whole* block (claim at `current_order >= pageblock_order`
   or a claim passing `try_to_claim_block`); single-page stealing from a
   foreign block only happens without ALLOC_NOFRAGMENT, and then from the
   smallest suitable buddy, never by splitting the largest. Within one
   `rmqueue_bulk` batch the mode is monotone NORMAL -> CMA -> CLAIM -> STEAL
   with reset to NORMAL after a successful claim.
7. **defrag_mode liveness/safety (A.4, A.7).** With `defrag_mode=1`, a
   request drops ALLOC_NOFRAGMENT (and may pollute) only after direct
   reclaim and compaction have been retried and failed, or if it cannot
   reclaim (`!can_direct_reclaim`, 7a95a05f15d5); it never fails *only*
   because of NOFRAGMENT (OOM-avoidance: fallbacks remain the last resort).
   Non-movable requests reclaim/compact at pageblock order so that progress
   is possible (7e8756d7ad22). kswapd/kcompactd balance `NR_FREE_PAGES_BLOCKS`
   against the high watermark; kswapd hands over to kcompactd at order 0.
8. **pcp list typing (today).** A page on `pcp[c].lists[pindex(t,o)]` was in
   a block of type `t` (with H/CMA mapped to M) *at free time*; the block
   may since have been converted; correctness is restored by re-reading
   `type(block(p))` under `zone->lock` when the page leaves the pcp
   (17edeb5d3f76). Isolated pages never enter the pcp at free time; a page
   whose block gets isolated while on the pcp stays there until a drain
   (`alloc_contig_range()` calls `drain_all_pages(cc.zone)` after
   isolating, page_alloc.c:7341; memory offline uses `zone_pcp_disable()`,
   memory_hotplug.c:2018; `page_isolation.c:474` notes that
   `drain_all_pages()` "can flush most of them" only) and then goes to the
   ISO list because the drain re-reads the block type under `zone->lock`.

### D.2 Properties the pcp buddy allocator (A.8) aims to add

9. **Ownership stability.** `owner(B) ≠ zone` implies B was claimed whole
   by that CPU's refill (Phase 1 or Phase 0 recovery); `owner(B)` changes
   only when B is *entirely* free: set in Phase 1 under `zone->lock` while
   the whole block is a single buddy; cleared in `__free_one_page()` when a
   pageblock-order buddy is formed on the zone lists. Hence for any in-use
   page `p`, `owner(block(p))` is constant over p's allocated lifetime
   (the "Ownership is stable here" comment).
10. **Zone-list blocks are zone-owned.** A free buddy of
    `order >= pageblock_order` on the zone lists has `owner = zone` and a
    detached `cpu_node`.
11. **PCPBuddy locality.** `PagePCPBuddy(p)` implies p is free, is on
    `pcp[owner(block(p))]`, and is not on any zone list; only such pages are
    merged on the pcp, so the pcp merge pass never touches another CPU's
    list. Pages cached from Phases 2/3 or zone-owned frees are never
    PCPBuddy.
12. **Routing.** A free of page p from an owned block enqueues on
    `pcp[owner(block(p))]` (remote lock or, in the Rik/Sept-2026 variants,
    the owner's lockless `free_llist` absorbed later), never on the local
    pcp, unless the owner CPU is dead (`PCPF_CPU_DEAD`) or FPI_TRYLOCK fails,
    in which case the page goes straight to the zone buddy.
13. **Fragment recovery before new blocks.** A refill for type `t` first
    pulls back every free fragment of each owned, partially drained block of
    type `t` (Phase 0) before claiming a new whole block (Phase 1); drained
    fragments are added with FPI_TO_TAIL so other CPUs' `rmqueue_smallest`
    prefers other buddies. (Johannes' Sept-2026 statement: refilling becomes
    "block recovery -> new blocks -> unowned singles of the requested order",
    and owned fragments are the only pcp entries that may be split, to
    preserve the smallest-first policy.)
14. **Type consistency across the pcp.** Since the pcp now holds up to
    pageblock-order buddies per migratetype and pcp merging combines pages
    from the same list, invariant 1 extends to the pcp: all PCPBuddy pages
    on `pcp[c].lists[pindex(t,o)]` lie in owned blocks of type `t`; because
    `owner(B)` only changes when B is wholly free and conversions require
    all free pages of B to be on zone lists (`__move_freepages_block` only
    moves PageBuddy pages), **a block owned by a CPU cannot be converted
    while any of its pages are cached on that pcp** — unless the block type
    is changed by a path that does not look at pcp contents (highatomic
    reservation, isolation after `drain_all_pages`, B.4-style claims of
    partly used blocks). This interaction (pcp-cached owned pages vs.
    `set_pageblock_migratetype` of a partly used block) is **not discussed
    in the thread** and is a candidate for formal analysis: after such a
    conversion, PCPBuddy pages of type `t` would sit in a block of type `t'`
    until drained (the drain re-reads the type, so zone lists stay hygienic,
    but the pcp merge pass would merge them under the stale list index).
15. **Degradation.** If `pcp->high` < `pageblock_nr_pages` or no whole block
    is available, behaviour reduces to today's (Phase 3 only, local pcp,
    no ownership).

### D.3 Properties the gigablock / superpageblock work aims to add (B.2-B.4)

16. **Placement follows content (B.4).** After any allocation of type
    `t ∈ {U,R}` from a block B with `type(B) = M` that is wholly inside the
    zone and with mobility grouping enabled, `type(B) = t` (claims convert
    unconditionally; steals of M blocks by U/R are refused; whole-block
    captures convert). Contrapositive: `type(B) = M` ⇒ B received no U/R
    page since it became M (except via zone-straddling blocks or disabled
    grouping).
17. **Movable conversion is strict (B.4/3).** `type(B): {U,R} -> M` only if
    every page of B is free or movable (`free + movable == pageblock_nr_pages`);
    `U <-> R` conversion needs `free >= pageblock_nr_pages/2` (B.2/24 even
    required fully free).
18. **Per-type free counts are exact (B.3).** `zone->nr_free_nonmovable =
    Σ_{t∈{U,R}} Σ_o 2^o·|free_list[o][t]|` — requires invariants 1-2 plus the
    B.4/1-2 accounting fixes.
19. **Gigablock accounting (B.3).** `gb.nr_nonmovable_blocks = |{B ⊂ gb : type(B) ∈ {U,R}}|`
    for tracked blocks, updated at every type change under `zone->lock`;
    `zone->nr_mixed_gigablocks = |{gb : nr_nonmovable_blocks > 0}|`.
    "Every non-movable use of a tracked movable pageblock reaches a type
    change or is refused" (doc §4.1) is exactly what makes this counter
    meaningful; untracked (boundary / hotplugged) blocks are excluded.
20. **Bounded hot-path work (B.3).** A mixed-gigablock claim search reads
    <= 4 pageblocks' contents, performs <= 256 pageblock checks and <= 64
    eligible gigablock visits; seed/refill move <= 512 pageblocks (last run
    whole); release inspects <= 16 gigablocks and returns <= 32 blocks; an
    evacuation pass attempts <= 64 migrations, <= 256 checks, <= 64 visits,
    one pageblock per IRQ-off section. (Descriptor-only skips are *not*
    bounded — stated as a measurement gate.)
21. **Supply headroom (B.3).** Seeding/refill happen only while
    `nr_free_nonmovable < high_wmark` and `nr_free_nonmovable < free/3`;
    release happens only when `nr_free_nonmovable > high_wmark`. Together
    these bound the non-movable free pool between the watermark and a third
    of free memory (modulo per-call step sizes).
22. **No placement-induced failure (B.3 §6, B.2 cover).** Skipping an
    unmixed gigablock never fails an allocation by itself: callers with a
    fallback (`ALLOC_HAS_FALLBACK` / `__GFP_NORETRY`) get NULL, every other
    request takes the unmixed block as last resort. B.2 had a stronger
    refusal (`ALLOC_HIGHORDER_OPTIONAL`, best-effort refusals) and an
    explicit TODO that reserved-for-unmovable memory must stay below the
    zone low watermark to avoid early OOM.
23. **Evacuation liveness (B.3 §5.4).** Define `borrow_epoch` incremented at
    most once per cycle by any movable arrival into a non-movable block;
    a full evacuation cycle that clears no block sets
    `swept_epoch := cycle_start_epoch`; the epoch gate closes iff
    `swept_epoch == borrow_epoch`; a 32 s probe re-opens it once. Property:
    kcompactd evacuation work is not performed unboundedly on a stable set
    of unevacuable blocks, yet any new movable arrival re-enables it within
    one traversal; a stuck block is retried at most once per 4 cycles.
24. **Target (B.2/14) — abandoned:** per-gigablock free lists replaced
    `zone->free_area` as the universe of invariant 1; Vlastimil's objection
    (searching multiple list sets) and Rik's own experience ("has to try
    several gigablocks almost blindly") led back to the single zone free
    lists in B.3; the bitmap idea (per-order presence bitmaps and
    non-movable-presence bitmaps per gigablock) was floated but not posted.

### D.4 Compaction interaction properties

25. Direct async compaction for a request of type `t < pageblock_order`
    only isolates from blocks of type `t` (movable requests: any movable
    block); whole-block requests (`order >= pageblock_order`, i.e.
    defrag_mode-promoted non-movable requests) may scan any mergeable block
    (1b4b697a5743); CMA blocks only with ALLOC_CMA; kcompactd scans all.
26. `compaction_capture()` never gives a `< pageblock_order` buddy from an M
    block to a non-movable request (v7.3) and, with B.4/5, converts a whole
    M block it captures for a non-movable request.
27. Under defrag_mode, "compaction success" for kcompactd means the high
    watermark is met in `NR_FREE_PAGES_BLOCKS` (not a single suitable
    page). Vlastimil's concern (does it ever succeed?) was answered with
    tracing: it does, because the counter moves in whole-block steps.

## E. Open problems named by the community about unmovable-page fragmentation

1. **Unmovable pages are few but spread everywhere.** "<7% of total memory
   ... yet occupy 34% of the 2M blocks" (Johannes 2023); after 53 days
   "none of 754 1GB ranges was free of non-movable pageblocks" though the
   machine was only 13% non-movable (Rik 2026). Placement, not volume, is
   the problem (B.3 §1).
2. **Fallback-before-reclaim is the root cause, but prohibiting fallbacks
   risks OOM/latency.** Mel Gorman (A.1): pinned pages in every movable
   block, pagetable pages in every unmovable block -> "OOM kill with plenty
   of memory free"; Kirill: earlier OOM on small machines; David: ZONE_MOVABLE
   evacuation needs fallbacks. Resolution so far: opt-in defrag_mode with
   last-ditch fallbacks; "defrag_mode=2 to prefer OOMs over fragmentation"
   is announced but "requires additional prep work in compaction and the
   reserve management" (A.4). Still open.
3. **Who pays for block production.** Today only kswapd/kcompactd and
   (since v7.3) non-movable direct requests produce whole blocks under
   defrag_mode; "The longer-term plan is still to have all requests,
   including the movable ones, help make blocks ... doing this naively
   unearths scaling and concurrency limitations in compaction" (A.7).
   Rik's B.2 TODO: compaction "never being throttled, and compaction
   blowing out everybody's PCP through lru_add_drain() calls".
4. **Claimed blocks keep their movable content.** Converting a partly used
   movable block to unmovable (B.4/3) leaves movable pages inside; Johannes:
   repeated claims could "explode the unmovable blocks"; Dev Jain: "lots of
   UNMOVABLE pageblocks with lots of movable allocations, unable to be
   rescued, hurting mTHP". Needs evacuation (B.3 §5) — but "Movable-typed
   pageblocks are never evacuation candidates" and a block 100% full of
   page cache is never cleaned (B.3 limits).
5. **Movable allocations into non-movable blocks.** Allowed and relied on
   (David; B.3 "Movable allocations can fall back to the kernel free lists
   ... That content can always be moved later"), but it is what makes
   kernel allocations spread (A.1 "self-reinforcing effect"). Whether to
   track it exactly (`PB_migrate_mixed` is a hint; "There is deliberately no
   aggregate nr_borrowed_blocks" because of races with lockless LRU
   arrivals) is open.
6. **UNMOVABLE vs RECLAIMABLE distinguishability.** The claim heuristic
   cannot tell the two apart in a used block (`alike_pages = 0`), so U<->R
   conversions need half the block free (v7.3) or fully free (B.2/24);
   sticky slab objects cap a block's usable order "at order-1 dust"
   (B.2/24). Johannes' reading of the pre-A.3 rules (C.6) shows the
   movable->non-movable asymmetry is intentional but under-specified.
7. **Kernel allocations that could use smaller pages but take larger ones.**
   B.2/18,26,35 argue that `__GFP_NORETRY` / `kvmalloc` / skb frag refills
   should fail rather than taint a clean 1GB region; Usama asked about the
   performance cost; unresolved. Also `alloc_pages_bulk` losing
   ALLOC_NOFRAGMENT (B.2/12) and `alloc_frozen_pages_nolock` (B.2/36).
8. **Highatomic, CMA and capture bypass placement.** Highatomic reservation
   "can still choose a gigablock without placement policy" (B.3 limits);
   CMA fallback at >50% free CMA interacts badly with pcp refill phases
   (Frank, A.8) and with compaction direction (Frank's CMA balancing: CMA at
   the bottom of the zone, compaction migrates bottom-up). Block device page
   cache is allocated UNMOVABLE despite having `.migrate_folio` (B.3 §8;
   Johannes' 2023 patch 01/26 tried to fix this).
9. **Lock hold times and scanning in the hot path.** c0cd6f557b90 and
   c2f6ea38fc1b caused 90 ms / 280 ms worst-case irq-off times on small ARM
   (Carlos) and a 56% vm-scalability regression (lkp), fixed by caching the
   fallback mode (A.5); Phase 0 PFN scans (Vlastimil, A.8), the mixed
   gigablock search under zone->lock (B.3), and `free_pcppages_bulk` batch
   sizes on 316-CPU hosts (Joshua) all show that anti-fragmentation
   bookkeeping competes with latency. The pcp buddy's remote locking caused
   production hard lockups (Yafang).
10. **Granularity and sizing policy.** Pageblock (2M) vs. 1 GB region vs.
    policy zones (TAO) vs. CMA: Johannes "we likely need both"; Yu Zhao's
    zones need boot-time sizing, Kaiyang's hotplug resizing needs a
    userspace controller, Rik's gigablocks freeze geometry at boot and give
    up on hotplug. MAX_PAGE_ORDER vs pageblock_order mismatches
    (s390, arm64/64K) keep producing bugs (Gordeev; Dev Jain).
11. **Measurement.** No standard metric: series use custom tracepoints
    (`mm_page_alloc_extfrag` extended to capture, bpftrace "pollute/steal/
    claimer" counts), `thp_fault_alloc` over repeated rounds,
    `/proc/kpageflags` scans for blocks with unmovable pages, per-gigablock
    debugfs, `nr_free_pages_blocks`, kcompactd scan counts. Regressions on
    client devices (Yu Zhao's Android/ChromeOS report on A.2) were never
    root-caused in the thread (**UNVERIFIED**).
12. **Process.** Both large Rik RFCs were judged unreviewable (size,
    LLM-generated density); the community asked for concept documents and
    git links first (which B.3 followed), staged prerequisite series (B.4),
    tests, and a new source file.

## F. Message-id quick index (cover letters / key messages)

```
A.1  20230418191313.268131-1-hannes@cmpxchg.org      RFC 00/26 reliable huge page allocator (2023-04-18)
A.2  20230821183733.106619-1-hannes@cmpxchg.org      hygiene v1 (2023-08-21)
     20230911195023.247694-1-hannes@cmpxchg.org      hygiene v2 (2023-09-11)
     20240306041526.892167-1-hannes@cmpxchg.org      hygiene v3 (2024-03-05)
     20240320180429.678181-1-hannes@cmpxchg.org      hygiene v4 (2024-03-20)  -> v6.10
A.3  20250225001023.1494422-1-hannes@cmpxchg.org     hygiene follow-up (2025-02-24) -> v6.15
A.4  20250313210647.1314586-1-hannes@cmpxchg.org     defrag_mode series (2025-03-13) -> v6.15; 3/5 = ...-4-hannes@cmpxchg.org
A.5  20250407180154.63348-1-hannes@cmpxchg.org       speed up fallbacks in rmqueue_bulk (2025-04-07) -> v6.15 / v6.16
A.6  20250416135142.778933-1-hannes@cmpxchg.org      two allocator fixes (2025-04-16) -> v6.15-rc3
     20250919162134.1098208-1-hannes@cmpxchg.org     kswapd NUMA thrashing (2025-09-19) -> v6.18
A.7  20260626182215.1107966-1-hannes@cmpxchg.org     reclaim storms v1 (2026-06-26)
     20260722150006.3848560-1-hannes@cmpxchg.org     reclaim storms v2 (2026-07-22) -> v7.3
A.8  20260403194526.477775-1-hannes@cmpxchg.org      RFC 0/2 pcp buddy allocator (2026-04-03); 2/2 = ...-3-hannes@cmpxchg.org
     arGNfQQAVRZpEoPl@cmpxchg.org                    Johannes' 2026-09-21 status of the unposted v2
B.0  20250915195153.462039-1-fvdl@google.com         CMA balancing (Frank, 2025-09-15); 20250925181109.11dd36e5@fangorn (Rik, 2025-09-25)
     20260202005451.774496-1-usamaarif642@gmail.com  PUD THP RFC (Usama, 2026-02-01)
B.1  20260430202233.111010-1-riel@surriel.com        00/45 superpageblock (2026-04-30)
B.2  20260520150018.2491267-1-riel@surriel.com       00/40 reliable 1GB (2026-05-20); patch N = ...-(N+1)-riel@surriel.com
     aj9yrlB0TrlYCLlf@lucifer                        Lorenzo's review (2026-06-27)
     361fd2e5-a5f9-42fe-90fc-bc0af109553e@kernel.org Vlastimil (2026-06-29)
B.3  20261004013657.03a63c4c@fangorn                 RFC PROTOTYPE gigablocks (2026-10-04); https://linux-mm.org/GigaBlocks
B.4  20261007021250.1665929-1-riel@surriel.com       0/5 keep non-movable out of movable pageblocks (2026-10-06)
     20261016122304.5b1eba8e@fangorn                 guard-page fix standalone (2026-10-16)
C.1  20240229183436.4110845-1-yuzhao@google.com      TAO (2024-02-29)
C.2  20240320024218.203491-1-kaiyang2@cs.cmu.edu     confining unmovable allocations (2024-03-20)
C.3  20240828202240.2809740-1-ziy@nvidia.com / 20250617021115.2331563-1-ziy@nvidia.com   MIGRATE_ISOLATE standalone bit -> v6.17
C.4  20241210102953.218122-1-david@redhat.com        conditional splitting (2024-12-10)
C.5  20260227-b4-pcp-locking-cleanup-v1-0-f7e22e603447@kernel.org ; 20251014145011.3427205-1-joshua.hahnjy@gmail.com ; 20241028182653.3420139-1-yuzhao@google.com
C.6  20250214-clarify-steal-v1-1-79dc5adf1b79@google.com ; 20250227-pageblock-lockdep-v1-1-3701efb331bb@google.com ; 20251212151457.3898073Add-agordeev@linux.ibm.com
```
