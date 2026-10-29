# The 2026 linux-mm patchsets: what they change and what we formalised

Primary source: semcode queries over the local linux-mm archive; see
`research/linux-mm-patchsets.md` for the full per-patch and per-review account
and `research/mail/` for the raw threads. Lean: `specs/MMSpecs/MMSpecs/Patchsets.lean`.

## 1. Johannes Weiner — per-cpu pageblock buddy allocator

Posted standalone as "[RFC 0/2] mm: page_alloc: pcp buddy allocator" on
2026-04-03 (`research/mail/A8-hannes-2026-04-pcp-buddy-allocator-rfc.txt`;
unmerged as of 2026-10-28), carried as patches 01–02 of van Riel's April/May
series (`<20260520150018.2491267-3-riel@surriel.com>`, with Rik's fix tag), and
dropped as a dependency by Rik's October prototype. Johannes described an
unposted v2 on 2026-09-21 (zone llist for remote frees, per-block "buddy_loans"
list instead of a PFN scan, Phase 2 removed, separate owned/unowned pcp lists,
merge on free). Yafang Shao reported a production hard-lockup and Redis results
with a backport. Review details: research report §A.8.

* Problem: `zone->lock` contention from affinity violations (alloc on one CPU, free
  on another) and concurrent exits; pcp batching is defeated.
* Change: a pcp **owns whole pageblocks**. Pages are tagged with the owning CPU;
  frees route to the owner's pcp whatever CPU frees (patch 03 adds a lockless
  remote-free llist). Merging happens at pcp level inside owned blocks; drains hand
  back large chunks. Refill is four-phase: (0) recover owned fragments previously
  drained, (1) claim whole free blocks, (2) sub-block chunks of the own type
  without stealing, (3) classic `__rmqueue` with fallbacks.
* Anti-fragmentation relevance: phases 0–2 never change a block label
  (`PcpOwnership.owned_block_label_stable`), and phase 0 packs new allocations next
  to existing ones in already-committed blocks "rather than consuming fresh
  pageblocks". It is the natural fast path for a packing policy (R7 in
  `04-proposed-algorithm.md`).
* **Unanalysed interaction** (research report §D.14): a block owned by a CPU
  cannot normally be converted while its pages are cached on that pcp, except by
  paths that do not look at pcp contents (HIGHATOMIC reservation, isolation after
  `drain_all_pages`, and the October "convert any movable block" claims of partly
  used blocks). After such a conversion, PCPBuddy pages of type `t` sit in a block
  of type `t'` until drained; the drain re-reads the type so zone lists stay
  hygienic, but the pcp merge pass merges under the stale list index. Candidate
  for the next formal pass (extend `Zone.pcp` entries with an owner).

Related Weiner work used as background: freelist migratetype hygiene (v6.10; the
`Zone.Hygiene` invariant), `defrag_mode` (v6.15; `AllocFlags.defragMode`), and
"fix reclaim storms in defrag_mode" (v1 2026-06-26, v2 2026-07-22,
`<20260722150006.3848560-1-hannes@cmpxchg.org>`): non-movable requests under
defrag_mode now reclaim/compact at `pageblock_order` to *produce blocks* instead of
spinning on movable free space they may not use.

## 2. Rik van Riel — 1 GB superpageblocks / GigaBlocks

Versions: RFC 00/45 2026-04-30 (`<20260430202233.111010-1-riel@surriel.com>`),
RFC 00/40 "mm: reliable 1GB page allocation" 2026-05-20
(`<20260520150018.2491267-1-riel@surriel.com>`; Lorenzo Stoakes NAKed the size and
AI-generated form, Vlastimil objected to per-gigablock free lists as a second
universe to search, Usama and Rik discussed a bitmap counter-proposal), "[RFC
PROTOTYPE] mm: reliable 1GB page allocation" 2026-10-04
(`<20261004013657.03a63c4c@fangorn>`, design doc linux-mm.org/GigaBlocks rev 6,
5.5k-line page_alloc.c diff). Nothing from the series is in v7.3 except a btrfs
patch (v7.2). The October prototype abandons per-gigablock free lists (patch 14 of
the May series) and goes back to the single zone free lists in the fast path.

Design (patch numbers from the 40-series):

* 01 `struct pageblock_data` replaces the flags bitmap; 07 **content bits**
  `PB_has_unmovable/reclaimable/movable` set at claim/steal time, cleared when the
  block is fully free or a migration scan finds no movable page
  (`SPB.ContentBits`, soundness `ContentBits.Sound`).
* 08–10 **superpageblock metadata**: per-1 GB counts by type, fullness buckets
  (FULL/75/50/25/ALMOST_EMPTY), CLEAN vs TAINTED lists, `spb_empty` list; tainted
  fullness measured over non-movable blocks (`SPB.Fullness`, `SPB.tainted/clean`).
* 11 steer non-movable claims to tainted SPBs (bounded scan of 8); 12 steer movable
  pcp refills to the fullest clean SPB; 14 per-SPB free lists so
  `__rmqueue_smallest` can target an SPB; 17 SPB-aware contiguous allocation for
  1 GB/THP.
* 15 background per-SPB **defragmentation worker**: evacuate movable pages from a
  tainted SPB when its free space drops below 1 block / 2 blocks' worth; stop at
  2–3 blocks free (keeps the usable capacity K high; R5).
* 18/19/20 **relaxation ladder**: atomic requests retry with
  `ALLOC_NOFRAG_TAINTED_OK` (steal only inside tainted SPBs) before dropping
  NOFRAGMENT; large systems consume tainted-SPB space at any granularity; reclaim
  and compaction are tried *before* tainting a clean SPB (pass order: preferred
  tainted SPB whole block → sub-block → tainted inline claim → empty SPB → others).
* 24 forbid UNMOVABLE↔RECLAIMABLE mixing inside blocks (cross-type relabel only
  for fully free blocks; steals skip the cross-type fallback).
* 26 `ALLOC_HIGHORDER_OPTIONAL`: NORETRY-without-RETRY_MAYFAIL and atomic-shape
  callers get `NULL` rather than tainting a clean SPB when a tainted SPB could
  absorb them after evacuation (`SPB.Gfp.highorderOptional`,
  `taint_only_when_unavoidable`).
* Oct-2026 prototype: fast path uses only `zone->free_area[]` by migratetype;
  gigablock tracking and evacuation are slow-path; kernel free lists are restocked
  by claiming blocks in *mixed* gigablocks and by kcompactd evacuation; movable
  requests may fall back to kernel free lists; region size fixed at 1 GB, geometry
  frozen at boot.

Reported effect (00/45 cover): on a 256 GB box under a syzkaller+AI workload, fewer
than 20 of 238 superpageblocks carry unmovable/reclaimable content and 50 × 1 GB
pages can be allocated under load.

What we proved about this design: the packing discipline bounds tainted regions by
⌈peak/K⌉ (`BinModel.taint_bound`), the unsteered baseline does not
(`base_can_scatter`), sound content bits make "clean ⇒ 1 GB-capable" true
(`clean_gigaCapable`), and clean SPBs are only tainted when unavoidable
(`taint_only_when_unavoidable`).

## 3. Rik van Riel — "keep non-movable pages out of movable pageblocks for THP"

RFC 0/5, 2026-10-06 (`<20261007021250.1665929-1-riel@surriel.com>`), broken out of
the gigablock work after Zi Yan noticed the first patches help THP on their own.

* Patches 1–2: accounting fixes (guard pages on merge; merged buddy counted under
  the merged type).
* Patch 3: `should_claim_used_block()` replaces the `free + alike ≥ half` rule:
  MOVABLE → non-movable *always*; non-movable → MOVABLE only if
  `free + movable == pageblock_nr_pages` (no pinned page left); UNMOVABLE ↔
  RECLAIMABLE at half free; zone-straddling blocks never change —
  `TypeFollowsContent.claimThresholdMet'`, `claim_to_movable_strict` (proved).
* Patch 4: non-movable steals skip MOVABLE blocks — `stealFallbacks`,
  `firstStealFallback_not_movable` (proved).
* Patch 5: blocks captured by compaction for non-movable use are claimed.
* Zone-straddling blocks are left alone.

Measured (64 GB 8-vCPU guests, 8 rounds of type pressure, 4 runs): rounds with
<50 % THP success 7/31 vs 16/31; success at round 4 74 % vs 42 %; blocks with
unmovable pages at round 8 **43–154 vs 1674–2131**; compaction at round 2 succeeds
690/697 at 92.6 % THP vs 47/376 at 4.7 %.

Review (2026-10-14/15): Zi Yan R-b on 1/5, which was re-sent standalone on
2026-10-16 and is in -mm as 1503710b3b0c (not in v7.3). Patch 2 deferred after Dev
Jain (arm64 64K / `pageblock_order` 5 accounting churn) and Johannes (use the
accounting variants directly). On patch 3 **Johannes**: "The block is claimed, but
the movable constituents aren't proactively kicked out. The next unmovable request
might well claim another mostly movable block, and so forth. With a flurry of
short-lived unmovable allocations, this might explode the unmovable blocks, which
will be hard to recover especially when you raise the bar on *that* direction."
**Dev Jain**: applied as-is it "would regress stuff: we may have lots of UNMOVABLE
pageblocks with lots of movable allocations, unable to be rescued, hurting mTHP
allocations." Rik proposed resending as a three-part series (claiming; per-type
free lists; evacuation when kernel free lists fall below a watermark). Open as of
the archive date.

These objections are exactly the gap between *label correctness* (R2) and
*packing* (R3/R5): converting blocks on demand without choosing *which* block and
without evacuating the movable remainder lets the number of non-movable blocks
grow with the number of claim events rather than with live non-movable volume —
the label-level analogue of `BinModel.base_can_scatter`. The steering discipline
plus evacuation is what turns it into `BinModel.taint_bound`.

Formal target: `nonmovable_alloc_not_in_movable_block` — with these rules the
property that v7.3 only has under `defrag_mode` holds unconditionally for the buddy
paths (proof in progress).

## 4. Reading across the three

* Weiner gives the **fast path** that makes packing cheap; van Riel's October RFC
  gives **block-level correctness** (label follows content); the superpageblock
  series gives **region-level packing** and the **refusal** semantics. The proposal
  in `04-proposed-algorithm.md` is their composition with the placement rule turned
  into a contract and exposed to policy.
* The remaining gaps the community itself names: pcp-list staleness (pages cached
  under a list type whose block was since relabelled), zone-straddling blocks,
  compaction capture, and the cost of 1 GB evacuation under memory pressure
  (Weiner's reclaim storms as a warning).
