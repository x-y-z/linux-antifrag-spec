# Linux v7.3 anti-fragmentation: what the code does, and the model of it

Source read: `mm/page_alloc.c`, `mm/compaction.c`, `mm/vmstat.c`,
`include/linux/mmzone.h`, `include/linux/pageblock-flags.h` at tag v7.3
(`~/workspace1/repos/linux`). Lean model: `specs/MMSpecs/MMSpecs/Linux.lean`.

## 1. Mechanisms (v7.3)

| kernel | behaviour | model |
|---|---|---|
| `enum migratetype` | UNMOVABLE, MOVABLE, RECLAIMABLE are pcp types; HIGHATOMIC, CMA, ISOLATE are not | `MT` (CMA/ISOLATE omitted) |
| pageblock bits `PB_migrate_*` | one label per 2 MB block (`pageblock_order = min(HPAGE_PMD_ORDER, PAGE_BLOCK_MAX_ORDER)`) | `Zone.label` |
| `fallbacks[]` | UNMOVABLE→{RECLAIMABLE, MOVABLE}; MOVABLE→{RECLAIMABLE, UNMOVABLE}; RECLAIMABLE→{UNMOVABLE, MOVABLE} | `MT.fallbacks` |
| `__rmqueue` | NORMAL (`__rmqueue_smallest`) → CMA → CLAIM (`__rmqueue_claim`) → STEAL (`__rmqueue_steal`, skipped under `ALLOC_NOFRAGMENT`) | `Step.smallest/claimBig/claimBlock/steal` |
| `should_try_claim_block` | claim whole block if `order ≥ pageblock_order/2` or request is UNMOVABLE/RECLAIMABLE; movable small requests only steal | `shouldTryClaim` |
| `try_to_claim_block` | `order ≥ pageblock_order`: relabel all covered blocks; else count `free_pages`, `movable_pages` (LRU/movable_ops) and claim if `free + alike ≥ 2^(pageblock_order-1)`, where `alike` = movable pages for a movable request, = non-free non-movable pages when a non-movable request falls back to a MOVABLE block, = 0 between UNMOVABLE and RECLAIMABLE | `claimThresholdMet`, `alikePages` |
| `__rmqueue_claim` min order | under `ALLOC_NOFRAGMENT` a sub-block request may claim only whole blocks | `claimMinOrder` |
| `__rmqueue_steal` | first fallback type with a non-empty list at order ≥ request; split remainder stays on the **block's** list; the handed-out page is foreign to the block | `Step.steal` |
| `alloc_flags_nofragment` | `ALLOC_NOFRAGMENT` for all requests when `vm.defrag_mode=1`; otherwise only for NORMAL→DMA32 spreading, dropped on retry | `AllocFlags.nofragment` |
| `__free_one_page` | merge up to `MAX_PAGE_ORDER`; across a block boundary only if both types are mergeable (pcp types), relabelling the buddy's blocks to the freed type | `freeOne`, `setLabelRange` |
| pcp lists | per (migratetype, order); free puts the page on the list of the block's label at free time (HIGHATOMIC → MOVABLE list); drain re-reads the label; `rmqueue_bulk` fills the **request's** list with whatever `__rmqueue` returned | `Step.pcpPut/pcpBulk/pcpDrain/pcpAlloc` |
| `reserve_highatomic_pageblock` / `unreserve_…` | convert ≤1 % of the zone to HIGHATOMIC for atomic high-order requests; hand it to a failing request under pressure | `Step.reserveHA/unreserveHA` |
| compaction | `suitable_migration_target`: free pages only in MOVABLE/CMA blocks; `suitable_migration_source` (direct, async): same type as request, or movable blocks for movable / whole-block requests; `fragmentation_index`, `extfrag_threshold=500` | `Step.migrate`, `fragmentationIndex`, `unusableFreeIndex` |

Not modelled: zone-straddling blocks, watermark boost, kswapd, CMA balancing,
`compaction_capture`, `page_group_by_mobility_disabled`, shuffling.

## 2. Invariants and properties

* **Freelist hygiene** (`Zone.Hygiene`): every free buddy is on the list of its
  block's label; buddies ≥ `pageblock_order` cover uniformly labelled blocks.
  Established by Weiner's v6.10 series; the model states it as an invariant of
  `Step` (`Linux.hygiene_invariant`, proof open).
* **Movable allocations never pin** (`Linux.movable_alloc_preserves_thpCapable`,
  proved): through any path, a MOVABLE request does not reduce any block's
  THP-capability. This is the asymmetry grouping-by-mobility relies on.
* **Claim threshold bounds the mess** (`Linux.claim_leaves_at_most_half_movable`,
  proved): when a non-movable request converts a MOVABLE block, at most half a
  block of movable content is left to evacuate.
* **With `ALLOC_NOFRAGMENT`, labels follow new placements**
  (`Linux.nofragment_alloc_label`, proof open): non-movable requests served by
  the buddy paths land in blocks labelled with their type.
* **Without it, stealing pollutes** (`Linux.steal_can_pollute`, witness open):
  a single order-0 UNMOVABLE request can turn a clean MOVABLE block into a
  polluted one. Van Riel's Oct-2026 measurements show the effect at scale:
  1674–2131 blocks with unmovable pages vs 43–154 with the fix.

## 3. The three pollution paths (as the RFC of 2026-10-06 lists them)

1. `try_to_claim_block` converts a MOVABLE block for a non-movable request only
   when ≥ 50 % of it is free or compatible; otherwise the request still takes a
   page there (via steal) and the block keeps its MOVABLE label.
2. `__rmqueue_steal` takes pages without converting; `rmqueue_bulk` then caches
   a whole batch of such pages on the request-type pcp list, so later requests of
   that type never reach the claim path (`Step.pcpBulk` + `Step.pcpAlloc` in the
   model: the pcp list type and the block label diverge).
3. `compaction_capture` hands a merged MOVABLE block to a non-movable request
   without relabelling (not modelled).

## 4. Metrics (vmstat.c) reproduced in the model

* `unusable_free_index(order) = (free_pages − free_blocks_suitable·2^order)·1000/free_pages`
* `fragmentation_index(order) = −1000` if a suitable block exists, else
  `1000 − (1000 + free_pages·1000/2^order)/free_blocks_total`
* model-only: `nrPolluted` (MOVABLE-labelled blocks with pinned content) and
  `nrThpCapable` (blocks with no pinned content), the quantities van Riel
  measures via `/proc/kpageflags`.

## 5. Model refinements made for the hygiene proof (done)

Two `Step` rules originally admitted transitions the kernel cannot perform, and
those extra transitions would break `Hygiene.big_buddy_uniform`; they were
tightened as follows and `hygiene_invariant` is now proved
(`specs/MMSpecs/MMSpecs/LinuxHygiene.lean`):

1. `Step.reserveHA` / `Step.unreserveHA` relabel *any* mergeable / HIGHATOMIC block.
   The kernel only reserves the block that contains a page it has just allocated
   (so the block cannot lie inside a free buddy larger than a block), and only
   unreserves starting from a buddy it found on the HIGHATOMIC list, relabelling a
   whole big buddy with `change_pageblock_range` when that buddy is ≥ a block.
2. `Step.freeDirect` / `Step.pcpDrain` free any fully `used` range. The kernel frees
   a range that was handed out as one buddy; for orders ≥ `pageblock_order` its
   blocks were relabelled only as a whole, so they are uniformly labelled at free
   time. The model's frame state (`used mt`) does not record allocation
   boundaries, so this must be added as a precondition (or the state extended with
   allocation ids).

With these refinements the proof is: `expand`/`allocate` keep hygiene (new heads
inherit the list of the buddy they were split from, whose blocks are uniform —
`alloc_hygiene`), `relabelBlock` keeps it when no big buddy covers the block (true
whenever the block contains a used frame or a sub-block head — `WF.tails`), and
`freeOne` keeps it because every cross-block merge relabels the buddy's range to
the freed type and refuses to merge non-mergeable types (`freeOne_hygiene_gen`).
The arithmetic ingredient is `dyadic_nested_or_disjoint`: aligned power-of-two
ranges are nested or disjoint. `buddyOf` is stated as "right sibling if aligned to
the next order, else left sibling", which coincides with the kernel's
`pfn ^ (1 << order)` on aligned frames.
