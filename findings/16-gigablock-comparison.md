# 16 — Rik van Riel's GigaBlocks prototype on our guest, against the production form of the steering series

Date: 2026-11-03. Kernel `giga` = `kernels/gigablock-2026-10-03/` (36 patches, branch `riel/gigablock-2026-10-03`, head
3848a6e73a44, cherry-picked onto v7.3 without conflicts); comparison kernel `steer10` = patches 1–10 in the production form of
`findings/14` §5.1 / `15` §6 (`…rsv32wmstrict`). Guest as in every note since `06`: arm64 QEMU, 8 GiB / 8 vCPU, `page_owner=on`,
`ZONE_DMA` = 1 GiB regions 1–3, `ZONE_NORMAL` = regions 4–8. Design reference: `research/linux-mm-patchsets.md` §B.3 (the
prototype) and §B.4 (its first five patches as posted); full tables: `16-gigablock-comparison-tables.md`
(`experiments/quick-suite/host/giga_tables.sh`).

## 1. The question

`15` §3 says the number of tainted 1 GiB regions is bounded by boot + ⌈peak/r⌉ + misses + breaches, where *misses* are
fallback claims that opened a clean region although a tainted region still had a buddy (the policy acted on an incomplete view
of the free state) and *breaches* are movable allocations that took a tainted region below its reserve. Our series makes both
terms zero with an exact per-region index of free buddies and a strict refusal; Rik's prototype shares the per-region
accounting and the fill-tainted-first intent, but finds the tainted region by a *budgeted scan* under the zone lock and lets
movable allocations fall back onto the kernel free lists, relying on background *evacuation* to move them out again. His
counters name both choices: the scan misses (`gigablock_claim_full_scan`, `_partial_scan`, `_scan_limit`) are the misses term,
the movable arrivals in non-movable blocks (`gigablock_movable_added_*`, `gigablock_movable_claim_*`) are the breach term. The
question is what each term costs on the same guest and the same two mixes, measured with the same instruments, and what that
says about the two design decisions where the trees differ: budgeted scan versus exact index, and evacuation gate versus
strict refusal.

## 2. His tree on this guest

**Base and build.** The branch is on v7.3-rc1; all 36 patches cherry-pick onto v7.3 cleanly (`git range-diff`: 36 × `=`), so the
`giga` kernel differs from every other suite kernel only by his series. Same `.config` as `steer10` (`CONFIG_CONTIG_ALLOC`,
`CONFIG_HUGETLB_PAGE`, `CONFIG_ARCH_HAS_GIGANTIC_PAGE`, `CONFIG_PAGE_OWNER`); the series adds no Kconfig symbol and builds without a
warning. Tracking is on by default; `gigablocks=off` is the only switch, so the arms carry no sysctl tokens: `gigaagecap`
and `gigapilotcap` are `steer10agecaprsv32wmstrict` and `steer10pilotcaprsv32wmstrict` minus our sysctls.

**Geometry.** A zone is tracked only if its 1 GiB-aligned span covers at least two gigablocks (`GIGABLOCK_MIN_PER_ZONE = 2`,
`mm/mm_init.c`). On the 8 GiB guest `ZONE_DMA` (pfn 0x40000–0x100000) spans three and `ZONE_NORMAL` (0x100000–0x240000) five, and
`extfrag/gigablocks` lists all eight at boot (`DMA gigablock 0–2`, `Normal gigablock 0–4`, 512 blocks each; zone-relative
numbering as in our `steer` file: DMA i = region 1 + i, Normal i = region 4 + i). So both zones are compared; nothing is
restricted to `ZONE_NORMAL`.

**Boot layout.** Both kernels start with two regions holding non-movable allocations in the page_owner view: region 3 (the one
CMA block) and the region that received the kernel's boot-time allocations — region 8 on v7.3 / `steer10` (memblock's top-down
placement, 145 blocks), region 4 on his tree (the same 145 blocks: his claim path takes the first gigablock of `ZONE_NORMAL`
and keeps claiming there). Regions 1 and 3 also hold boot-reserved pages (29 and 32 blocks, kpageflags `RESERVED`) on both
kernels; our label view counts those blocks as non-movable (`nm_blocks` 37 / 48), his does not (`nonmovable_blocks` 0, the
blocks are `reserved` in `gigablock_contig`). The label views are therefore not comparable at boot; the page_owner view is, and
it is the headline view throughout (`13` §5.2). `probe_1g.sh` at boot gets 3 of 3 on both kernels.

**What is captured.** `guest/suite_giga.sh` adds to every snapshot and sampler record the 46 `gigablock_*` /
`contig_frozen_range_*` vmstat counters, `free_nonmovable` per zone and `extfrag/gigablocks`, and per snapshot the per-gigablock
`extfrag/gigablock_contig` report (what stops each gigablock from supplying a gigantic page, by page class); the three-pass 1 GiB
probe runs at p0 and both p5 tags on every kernel of the batch. `extfrag/gigablock_evacuate` is write-only (a manual evacuation
trigger) and was not used. The breach proxy is page_owner's count of pages allocated with a Movable gfp type that sit in a block
labelled Unmovable or Reclaimable (`snap/<tag>.po.json`, `pages_by_pagetype_blocktype`), the same census `12` §3 uses for content
with the roles inverted; his own flow counters stand next to it.

## 3. Results on the production mix (3 h churn at ≈ 25 % headroom, then the capped storm)

Two `gigaagecap` runs and the fresh `steer10agecaprsv32wmstrict/run3`, all in the 18:18 batch; runs 1–2 of the steer10 arm
(`14`) are shown for containment. The three batch guests did the same churn work to within 0.1 % (190.7 k / 190.8 k / 191.2 k
compiles, 42.8 k / 42.7 k / 42.8 k page-cache passes, 3787 / 3798 / 3751 tree cycles, 239 anon rounds each), so the cost
columns are directly comparable.

| run | regions label / page_owner: boot → after churn → end (of 8) | clean at end, all / Normal (which) | regions opened in churn, label view (which) | fresh opens of Normal regions, trace | breach proxy after churn / end | his LRU adds into non-movable blocks, run | 1 GiB pages at end: as is / drain / flush ; after compaction |
|---|---|---|---|---|---|---|---|
| `gigaagecap/run1` | 1 / 2 → 5 / 6 → 5 / 6 | 2 / 1 (1, 7) | 5 (1,2,5,6,8) | 21: region 8 +1.7 s, 6 +14.5 s, 7 five times from +2524 s (released and re-opened), 5 at the boot probe | 0 / 252 | 12.0 M | **0 / 0 / 0 ; 0** of 3 |
| `gigaagecap/run2` | 1 / 2 → 4 / 5 → 4 / 5 | 3 / 1 (1, 2, 6) | 6 (1,2,3,5,7,8) | 17: region 8 +1.2 s, 7 +18.6 s, 6 five times from +1296 s, 5 at the boot probe | 0 / 105 | 12.0 M | **1 / 1 / 1 ; 1** of 3 |
| `steer10agecaprsv32wmstrict/run3` | 3 / 2 → 3 / 2 → 4 / 3 | 5 / 3 (1,2,4,5,6) | 0 | 1 (region 7, at the storm, +10 824 s) | 0 / 0 | — | 1 / 1 / 2 ; 2 / 2 / 3 of 3 |
| `steer10agecaprsv32wmstrict/run1`, `run2` (14) | 3 / 2 → 3 / 2 → 4 / 3 | 5 / 3 (1,2,4,5,6) | 0 | 1 (region 7, at the storm) | 0 / 0 | — | old probe 1 of 3 |

The page_owner view at the end: his region 4 (the target) holds 82–95 k non-movable pages in 400–403 blocks, region 5 7.5 k
pages in 35–38 blocks, regions 6, 7, 8 and 2 between 12 and 5.8 k pages in 2–17 blocks each; our region 8 holds 97 k pages in
386 blocks and region 7 (opened by the storm's one forced claim) 3.8 k in 73 blocks, regions 4–6 nothing. Both kernels put the
bulk where they intend to; the difference is the 2–38-block residue his misses leave in every other region, which is exactly
the residue `09` found impossible to remove.

His counters, churn → run (run1 / run2): claims of a free block 493 → 736 / 500 → 736, of a partly used block 65 → 85 / 41 → 64,
found by the mixed search 130 → 284 / 72 → 224; target tried 325 / 254, served 248 / 200; **partial scans 97 / 73**, full sweeps 0,
step budget 1; "nothing free" 116 / 126, "smaller only" 394 / 347; served after skipping an unmixed gigablock 67 / 47, skipped
for a fallback 0 / 7; blocks seeded into newly mixed gigablocks **93 / 571**, released 0 / 2, converted to non-movable 1005 / 1470,
to movable 658 / 1136. Evacuation: 44 / 35 requests over the run, 1000 / 1537 blocks scanned, 63 / 58 cleared, 15.3 k / 22.2 k
pages migrated (3.0 k / 3.4 k of them during the 3 h churn); gate verdicts open 39 / 33, closed by the watermark 77 / 59, by the
epoch 6 / 7, probes 5 / 49. Free pages on the Normal zone's non-movable lists at the end: 156 k / 135 k (305 / 264 whole blocks).
Ours (run3): 266 claims into the tainted region, 1 fresh claim (forced, the storm), 12 deferrals, 0 breaches, 318 k strict
refusals, 22.5 k watermark passes producing 16.1 k blocks in the tainted region and 117 k in clean ones, 290 M pages scanned by
the watermark's migration scanner.

The trace has 983 / 1230 events on his kernel against 193 on ours: 362 / 536 are movable requests converting a whole free
Unmovable block back to Movable (`claim-wholeblock[1<-0] order9`, his checked conversion), 189 / 179 non-movable claims of a
whole Movable block, and only a few hundred order-0 steals — at 25 % headroom the movable side rarely needs the kernel lists,
which is why the production mix shows his misses term and the pilot his breach term.

Where the churn's claims went (extfrag trace): his 374 / 379 non-movable claims over all eight regions (run1:
3 · 67 · 4 · 88 · 85 · 68 · 14 · 45), ours 54, all in region 8; his storm 130–137 of 132–138 into region 4, ours 83 into region 8
and 40 into the freshly opened region 7 (the capped storm's peak is ≈ 0.45 region and region 8 had 199 free blocks left).

Cost over the churn (run1 / run2 vs run3): THP fault fallbacks 2.8 k / 2.9 k of 5.89 M / 5.86 M (0.05 %) vs 2.4 k of 5.85 M
(0.04 %); direct reclaim 1.33 M / 1.96 M pages vs 0.93 M; **kswapd reclaim 17.6 M / 19.6 M vs 4.3 M**; compaction stalls
59.1 k / 61.9 k (45.4 k / 45.8 k successes) vs 22.1 k (17.3 k); kcompactd wakes 607 / 514 vs 59; **CPU seconds kswapd 2.2 / 2.4
vs 0.4, kcompactd 1.2 / 1.2 vs 156.4**; pages migrated 3.5 M / 3.5 M vs 54.3 M; allocation stalls over the run 7.2 k / 8.6 k
Movable vs 4.4 k; memcg OOM kills in phase 4 17 / 1 vs 17 (by design of that phase). THP fault p99 at the end 71 µs / — vs 74 µs.
His kernel runs the churn with a quarter of our kcompactd's wall-clock share (0.004 % of the guest against 0.2 %) and the
same THP success; it pays with 4× the kswapd reclaim and 2.7× the direct compaction stalls, because the free blocks it holds on
the non-movable lists (264–305 at the end) are not available to the movable side until compaction or release returns them.

The end-of-run probe on his kernel: 0 of 3 (run1) and 1 of 3 (run2) in every pass, with and without compaction; the failed
candidates are refused in `pfn_range_valid_contig` by slab compound pages in regions 4 and 5 (his target and its neighbour)
and by file or anon pages off the LRU in 6, 7, 8 and 2. Ours: 1 of 3 as is, 2 after the journal flush, 3 of 3 after compaction
and flush (the class-B buffer of `13` in region 4 and the class-A pages of regions 7–8). His `contig_frozen_range_skipped`
59 → 106 over the probes, `taken` 12–20 (the boot probes plus run2's one page), `failed` 0–9. hugetlb's own count — the number
he reports — is 0–1 of 3 for his kernel and 1 (2 after compaction) of 3 for ours at the end of the same 3 h.

## 4. Results on the memory-full pilot (25 min churn, 0.3–0.7 GB free)

Two `gigapilotcap` runs and the fresh `steer10pilotcaprsv32wmstrict/run2`, all in the 18:18 batch; `steer10…/run1` (14) is
shown for the containment numbers only. Regions are of 8, label / page_owner view; "opened" = label-tainted at some sample or
snapshot beyond the boot set; the breach proxy is Movable-gfp pages in non-movable-labelled blocks at the snapshot.

| run | regions boot → after churn → end | clean at end, all / Normal | regions opened in churn (which) | first fresh opens (trace, s after churn start) | breach proxy after churn / end | his LRU adds into non-movable blocks, run | 1 GiB pages at end: as is / drain / flush ; after compaction |
|---|---|---|---|---|---|---|---|
| `gigapilotcap/run1` | 1 / 2 → 6 / 7 → 6 / 7 | 1 / 0 | 7 (1,2,3,5,6,7,8) | region 5 −12 (boot probe), 8 +0.6, 7 +35, 6 +102 | 51 / 138 | 15.3 M | **0 / 0 / 0 ; 0** of 3 |
| `gigapilotcap/run2` | 1 / 2 → 7 / 8 → 7 / 8 | 0 / 0 | 7 (1,2,3,5,6,7,8) | region 5 −12, 8 +0.6, 6 +1.5, 7 +101 | 1 / 708 | 17.0 M | **0 / 0 / 0 ; 0** of 3 |
| `steer10pilotcaprsv32wmstrict/run2` | 3 / 2 → 3 / 2 → 4 / 3 | 5 / 3 | 0 (region 7 at the storm, +1527 s) | — | 0 / 0 | — | 1 / 1 / 3 ; 3 of 3 |
| `steer10pilotcaprsv32wmstrict/run1` (14) | 3 / 2 → 3 / 2 → 4 / 3 | 5 / 3 | 0 (region 7 at the storm) | — | 0 / 0 | — | old probe 1 of 3 |

His counters over the churn (run1 / run2): claims of a free block 229 / 199, of a partly used block 71 / 55, of which found by
the mixed search 103 / 79; target tried 359 / 345, served 188 / 209; scan misses: full sweeps 0 / 0, **partial scans (the
256-block check budget ran out) 259 / 221**, step budget 1 / 1; "nothing free" 155 / 124, "smaller only" 213 / 228; unmixed
gigablock skipped for a request with a fallback 5 / 5, served after skipping 18 / 9; steals refused 476 / 1667; blocks seeded
into newly mixed gigablocks 89 / 73, refills 0, **released back to movable 0 / 0**, converted to non-movable 658 / 623 and to
movable 283 / 223 (compaction's checked conversions). Evacuation: 122 / 97 requests, 1406 / 1429 blocks scanned, 159 / 197
cleared, 42.9 k / 56.2 k pages migrated; gate verdicts open 122 / 97, watermark 30 / 30, share 30 / 36, epoch 17 / 7. At the end
the Normal zone's non-movable free lists held 115 k / 159 k free pages (225–310 whole blocks, 2.3–3.2× the zone's high
watermark), the DMA zone's 6.6 k / 8.1 k. Our kernel (run2): 303 claims into the tainted region, 1 fresh claim (forced, at the
storm), 31 deferrals, 0 breaches, 132 k strict refusals, 3528 watermark passes.

Where the claims went (extfrag trace, churn phase): his 245 / 224 non-movable claims are spread over **all eight regions**
(run1: 24 · 39 · 13 · 48 · 38 · 17 · 37 · 29), including the three `ZONE_DMA` regions; ours are 62 / 67, all but two in region 8.
His storm (123 claims) lands 122 in region 4 — once region 4 is the target and has free blocks the mixed search works; it
is the churn, when the target has none, that opens the rest. The per-region table at the end of his churn: region 4 holds
172 / 165 labelled blocks and 57.6 k / 58.3 k page_owner pages, the opened regions 4–38 blocks and 81–1586 pages each — small
residue, but residue that no userspace knob removes (`09`).

The whole-run `mm_page_alloc_extfrag` trace makes the escape visible in the raw: **23.4 M / 28.0 M events on his kernel** against
241 on ours, 18.5 M / 21.2 M of them movable order-0 requests taking pages from Unmovable blocks and 4.7 M / 6.6 M from
Reclaimable blocks (`steal-partial[1<-0]`, `[1<-2]`), i.e. the movable side living on the kernel free lists for most of the
memory-full churn (the gzipped traces are 286 and 342 MB and are kept under `results/gigapilotcap/run*/` but not in git; the
per-key summary `extfrag_events.txt` is).

Cost (same batch, churn deltas; giga run1 / run2 vs steer10 run2): THP fault fallbacks 14.5 k / 16.0 k of 594 k / 603 k
(2.4 % / 2.6 %) vs 15.9 k of 597 k (2.6 %); direct reclaim 25.2 M / 23.2 M pages vs 59.3 M; kswapd reclaim 319 M / 338 M vs
299 M; allocation stalls over the run 2656 / 2696 Normal + 78 k Movable vs 34 Normal + 278 k Movable; compaction stalls
131 k / 129 k vs 176 k; kcompactd wakes 42.5 k / 52.4 k vs 7.5 k; CPU seconds kswapd 83 / 81 vs 79, kcompactd 19.8 / 18.2 vs
53.3; migrated pages 13.2 M / 13.2 M vs 18.7 M; OOM kills 15 / 13 vs 15 (the pilot mix kills by design); churn work compiles
18.3 k / 18.1 k vs 17.3 k, cache passes 2366 / 2329 vs 2209, tree cycles 478 / 478 vs 447. His kernel does 5–7 % more churn
work for half the direct reclaim and a third of the kcompactd time; it pays with 2.6 k Normal allocation stalls (ours 34) and
with every region.

The end-of-run 1 GiB probe on his kernel is refused for all eight candidates in all three passes, by a slab compound page in
regions 2, 4, 5 and 8 (`gigablock_contig` at the same moment: 13 / 427 / 38 / 24 non-movable blocks there, 39–57 k slab pages
in region 4) and by anon pages held off the LRU in regions 6 and 7 (class A of `13`; they survive the drain pass because the
pilot's stressors are still faulting). `contig_frozen_range_skipped` 59 → 91 over the probes, `taken` 12 (the boot probes),
`failed` 0: his own scan rejects every range before isolation, as ours does.

## 5. Reading

### 5.1 The misses term is where his counters say it is

`15` §3 names the misses term as the price of a policy that acts on a sample of the free state. His mixed search is such a
sample: per claim it visits the target gigablock and then at most 64 eligible mixed gigablocks, checking at most 256 pageblocks
in all, and it accepts only a block that holds a buddy of the requested order. On this guest the gigablock-visit budget never
binds (one zone has at most five), the content-scan budget binds once per run (`gigablock_claim_scan_limit` 1), and the
**256-pageblock budget binds on every claim that fails**: `gigablock_claim_partial_scan` 73–97 per 3 h churn and 221–259 per
25 min pilot, `gigablock_claim_full_scan` 0. A 512-block gigablock is never swept whole by one claim; the cursor resumes at the
next claim, so a claim that arrives while the target's free blocks sit in the unscanned half misses, and the slow path falls
through to the last-resort claim of an unmixed gigablock (`claim_unmixed.skipped` → `__rmqueue_claim(…, last_resort = true)`).
That is the sampled oracle of `ModelGaps.Sampled` with a different sample: the first `08` kernel sampled 64 list entries and
opened four regions in the first seconds of load; his tree samples 256 pageblocks of one target and opens region 8 at +0.6 s,
region 7 at +35 s and region 6 at +100 s of the pilot, and two to four Normal regions in the first minutes of the production
churn. The regions he opens are not the ones a complete view would open: our exact index on the same mixes reports
`claim_fresh == claim_fresh_forced` (0 in 3 h at 25 % headroom, 0 in the memory-full pilot), i.e. every time a tainted region
had a buddy the claim found it. Replacing the scan by the per-region, per-type, per-order count of free buddies (`zone->steer_free`,
`12`) is therefore not an optimisation of his search but the removal of its error term: `sampledAdmissible_iff_admissible`
says that with a `Complete` observation the bound loses the misses term, and the kernel data of `12` and of this batch say the
same. The cost of the index is one counter update per buddy insertion and removal and one per-order array per region
(`12` §1); his scan costs up to 256 block reads under the zone lock per failing claim.

Two of his mechanisms widen the damage of a miss beyond one block. **Seeding**: a claim that mixes an unmixed gigablock
converts whole free movable runs of it to the claiming type up to a headroom limit (`gigablock_claim_ahead_blocks` 89 / 73 on
the pilot, 93 / 571 on the production churn), so the first non-movable page in a clean region is followed by dozens to
hundreds of non-movable-typed free blocks there. **Typed free lists without placement**: once those blocks exist, every later
kernel allocation is served from `__rmqueue_smallest(order, UNMOVABLE)` in list order, with no region preference at all — the
fast path he keeps unchanged is exactly v7.3's placement (`base_can_scatter`), and the claim trace shows it: his churn claims
fall into all eight regions (`gigapilotcap/run1`: 24 · 39 · 13 · 48 · 38 · 17 · 37 · 29), while ours fall into one. The
release path that should return the excess (`nonmovable_release_excess`, "when the non-movable pool is above the high
watermark") ran zero times in four runs although the Normal zone ended the pilot with 2.3–3.2× its high watermark on the
non-movable lists: it is reached only through the refill interval when `claim_ahead_limit()` is zero, and every 64th qualifying
claim did not happen often enough.

### 5.2 The breach term is where he puts it, and evacuation is not a bound

His movable side is `Rules.escape` of `ModelGaps.Combined`: a movable request whose own list is empty takes from the
non-movable lists ("that content can always be moved later"), and `taint_bound_escape` / `escape_bound_fails` say the breach
term then stays and is tight. The counters agree: 23–28 M movable fallbacks onto the kernel lists in the pilot's trace, `gigablock_movable_added_marked` 15–17 M pages on the pilot and 12 M on
the production run are movable pages that reached the LRU inside non-movable blocks — the same crossings our `mov_breach`
counts (0 in every strict run). The *stock* of such pages at a snapshot is small (51–708 in the pilot, 0 after the production churn and 105–252 at its end) because evacuation and the churn's own frees remove them; the *flow* is what opens regions, because a movable
page in a non-movable block takes the block's capacity away from the non-movable side at the moment the next kernel claim
arrives, which is `clean_full_movable_demand` in kernel terms. Evacuation is a liveness mechanism: it moved 43–59 k pages and
cleared 159–197 blocks in 25 min of the pilot (3.0–3.4 k pages and 40–48 blocks in 3 h of the production churn, 15–22 k pages and 58–63 blocks over the whole run, where the gate
verdicts were open 39 / 33 against closed-by-watermark 77 / 59 — the non-movable free lists sat above the zone's high watermark
for most of the run), which restores capacity *after* the
breach; it cannot prevent the claim that happened while the capacity was gone. The strict refusal does: it is the only rule
under which `taint_bound_general` has no breach term, and its measured price on this guest is in `14` — nothing visible to the
requesters once kcompactd keeps the watermark. His gate (watermark, one-third share, epoch) is a cost control on the daemon,
and it works as one: kcompactd 18–20 s per pilot and 1.2 s per 3 h churn against our 40–53 s and 156–191 s; his price is 4× the kswapd reclaim and 2.7× the compaction stalls in the same churn. The two trees
therefore sit at opposite corners of the same trade: ours spends daemon CPU to keep the bound exact, his spends regions to keep
the daemon idle.

### 5.3 What the numbers say for a joint series

* The per-gigablock accounting (`nr_nonmovable_blocks`, `nr_free_nonmovable`, the type-change discipline of his patches 3–11)
  is common ground and is what our patches 1–2 do too; his is the more complete version (`compaction_capture`, steals,
  highatomic, the checked movable conversion).
* The claim should pick its block from an exact per-region index of free buddies, not from a budgeted scan; the index removes
  the misses term and the IRQ-off scan he lists as a measurement concern (§B.3.5). The interface his `gigablock_target` /
  `gigablock_scan` cursors need is a lookup "a tainted region with a free buddy of order ≥ o exists, which", which is what
  `steer_pick` answers in O(regions).
* Seeding and refill convert whole free blocks ahead of demand; with an exact claim they are unnecessary and they are what
  spreads a single miss over a region. Non-movable requests should take the reserve of a tainted region instead (10 §3b (iii)).
* The movable side needs a rule the bound can see. The reserve of r whole free blocks per tainted region, refused strictly and
  kept by kcompactd (patches 7–10), is one; it costs daemon CPU his gate avoids, and the right value of r on a 256 GiB node is
  open (`15` §8 item 7). Evacuation stays useful as the recovery path for blocks that were mixed anyway (hotplug, boot,
  `page_group_by_mobility_disabled`), and `MStep.evacuate` says it keeps the invariants.
* Both trees agree on what the headline number is not: hugetlb's "1 GiB pages obtained" at the end of a run reads 0–1 of 3 on his
  kernel and 1 of 3 on ours before the journal flush — his `contig_frozen_range_skipped` and our `probe_1g.sh` stop at the same
  pages (`13`); the clean-region count by page_owner is the comparable quantity.

## 6. What could not be compared

* **Scale.** 8 GiB arm64 with 4 KiB pages and 1 GiB regions, two zones of 3 and 5 gigablocks; his measurements are 256 GiB
  x86 hosts with 254 gigablocks over 22 h. His budgets (64 gigablock visits, 256 block checks) were set for the large machine;
  here the visit budget never binds and the block budget always does, so the miss rate measured here is an upper bound on a
  node where the target gigablock is one of hundreds — and a lower bound on the scatter once a miss has happened, since his
  typed free lists spread later allocations over however many gigablocks were seeded. "Mixed gigablocks 33 of 254 after 22 h"
  and "7–8 of 8 after 25 min" are not the same experiment.
* **Mixes.** Our two mixes are 25 min and 3 h, his soak is 22 h; neither has his tmpfs, socket and page-table components in his
  proportions, and the memory-full pilot OOM-kills by design (13–15 kills per run on both kernels).
* **Patches.** All 36 applied identically onto v7.3 (range-diff clean); nothing was dropped or adapted. The build uses our
  `.config` (`page_owner`, PSI, kprobes on; `debug_pagealloc` off), not his.
* **Counters.** His `scan_missed` is a per-gigablock field folded into `gigablock_claim_full_scan` when a cursor passes every
  block; it reports 0 here because the 256-block budget always ends a scan first, so "misses" are read from `_partial_scan`.
  He has no counter for "claim that opened an unmixed gigablock"; that number is read from the label series and the extfrag
  trace (`host/claim_regions.py`), which reports it for `ZONE_NORMAL` regions only — the `ZONE_DMA` openings appear in the label
  view and the per-region tables.
* **`extfrag/gigablock_evacuate`** is a write-only trigger and was not exercised; evacuation ran only as his kcompactd pass.
* **Our kernels' label view** counts the boot-reserved blocks of regions 1 and 3 as non-movable, his does not; the label views
  are compared after the churn and at the end, never at boot, and the page_owner view is the headline in every table.
* **One batch, two runs per arm.** The containment numbers repeat exactly between his two runs of each mix and between our
  three production runs; the cost numbers have the usual 2× spread between batches and are compared within this batch only.

## 7. Reproduce

```bash
cd ~/workspace1/repos/linux && git fetch https://github.com/rikvanriel/linux riel/gigablock-2026-10-03 && \
  git worktree add -b gigablock-v7.3 /raid/ziy/src/linux-giga v7.3 && cd /raid/ziy/src/linux-giga && git cherry-pick v7.3-rc1..FETCH_HEAD
cp /raid/ziy/build/linux-steer-wm/.config /raid/ziy/build/linux-giga/.config
KSRC=/raid/ziy/src/linux-giga KBUILD=/raid/ziy/build/linux-giga ~/workspace1/qemu-img/build-kernel.sh        # -> /raid/ziy/build/linux-giga/arch/arm64/boot/Image
cd ~/workspace1/repos/MM-specs/experiments/quick-suite
sg kvm -c './host/giga_batch.sh' > results/logs/giga-batch.log 2>&1 &     # gigaagecap ×2, gigapilotcap ×2, steer10agecaprsv32wmstrict run3, steer10pilotcaprsv32wmstrict run2; ports 2361–2366
./host/giga_tables.sh                                                     # -> findings/16-gigablock-comparison-tables.md
```
