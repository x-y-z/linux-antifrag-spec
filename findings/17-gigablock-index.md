# 17 — The exact index inside Rik van Riel's claim path, and his gate with our strict refusal

Date: 2026-11-04. Kernel `gigaidx` = `kernels/gigablock-index/` (five patches on the 36 of `kernels/gigablock-2026-10-03/`, branch
`giga-index`, head 3c6d1c0b05cf); the stem `gigastrict` is the same build with `vm.gigablock_movable_strict=1`. Controls in every
batch: `giga` (his tree as run in `16`) and `steer10` (patches 1–10 in the production form of `14` §5.1 / `15` §6, `…rsv32wmstrict`).
Guest as in every note since `06`: arm64 QEMU, 8 GiB / 8 vCPU, `page_owner=on`, `ZONE_DMA` = 1 GiB regions 1–3, `ZONE_NORMAL` =
regions 4–8. Full tables: `17-gigablock-index-tables.md` (`experiments/quick-suite/host/gigaidx_tables.sh`). This note answers the
three items `16` left in `TODO.md`: the index in his claim path, the watermark-less strict hybrid, and his release path.

The goal this note serves is the project's (`AGENTS.md`): a formalized, specified and bounded anti-fragmentation mechanism for
the page allocator, measured in 1 GiB regions because they are the contiguity unit that can be counted exactly — not a 1 GiB page
feature. In that frame Rik van Riel's tree supplies the region accounting, the evacuation worker and the refusal on the
non-movable side; the exact index and the strict reserve are the two mechanisms the proved bound of `15` §3 requires
(tainted regions ≤ boot + ⌈peak/r⌉ + misses + breaches, both error terms zero under the strict rules); and the comparison below
measures those two error terms on his tree, one at a time, not the yield of gigantic pages. Headline capability is the
clean-region count by page_owner; regions opened are counted, not residue pages; cost is compared within a host batch only.

## 1. The question

`16` §5.1 attributed his region count to the *misses* term of the bound of `15` §3 — the claim's 256-pageblock scan budget gives
up on a mixed gigablock that still holds free movable blocks, and the slow path then opens an unmixed one — and §5.2 attributed
the rest to the *breach* term, movable requests falling back onto the non-movable lists. Both attributions were made from his
counters and from the model; neither was tested by changing his kernel. This note changes it, one term at a time, on the same two
mixes and in the same batch as the unchanged tree and ours:

* **`gigaidx`**: his claim path with the budgeted scan replaced by a lookup in an exact per-gigablock, per-type, per-order count
  of free buddies (our patch 4 carried over), everything else his. Expectation from `16` §5.1: `gigablock_claim_partial_scan` → 0,
  the fresh opens of the first seconds gone, and the gigablock count on the production mix down from 4–5 of 8 towards boot + 1 —
  unless seeding keeps spreading the pool, which is why the same kernel also runs with seeding off (`noseed`).
* **`gigastrict`**: `gigaidx` plus our strict refusal of movable fallback onto the non-movable lists, his evacuation gate kept, no
  kcompactd watermark added. Expectation from `16` §5.2: the breach proxy (movable LRU adds into non-movable blocks) falls from
  millions to the arrivals that claims of partly used blocks leave behind; the price is paid by the movable side as THP fallbacks,
  reclaim and allocation stalls, since nothing in his tree keeps whole free blocks for it.
* **`relgate`**: `gigaidx` with his release pass reachable from the kcompactd poll, to see whether the pool above the high
  watermark that `16` found idle is returned when the one condition that blocks it is removed (§2.4).

## 2. The series (`kernels/gigablock-index/`, README there)

**2.1 The index (patch 1).** `zone->gigablock_free[gigablock][migratetype][order]`, kept by the three free-list helpers under
`zone->lock` (the sites that keep `NR_FREE_PAGES_BLOCKS`), allocated in `gigablock_init()` before `memblock_free_all()`, so it is
exact from the first page that reaches the buddy lists. A buddy never straddles a gigablock. debugfs `extfrag/gigablock_index`
prints it; `guest/suite_gigaidx.sh` captures it at every snapshot and sample next to `/proc/pagetypeinfo`, which walks the lists,
so the two can be compared at every snapshot (table "Index against /proc/pagetypeinfo"). On a quiet guest the two agree in every
zone, type and order; on a busy one they differ at the low orders by what the free lists did between the two reads.

**2.2 The claim (patch 2).** `gigablock_try()` asks `gigablock_find_block_indexed()` before his `gigablock_find_block()`: if the
gigablock's movable counts from the request's order up are all zero, the gigablock is ruled out for certain and unscanned
(`gigablock_claim_index_empty`); otherwise the largest order with a buddy is taken, as the size-ordered fallback would take it,
the buddy is found by walking that free list from both ends (cap 4096 entries, `gigablock_index_walk_steps`), and one content
scan of its block fills his `claim_scan` as the cursor scan did, so `gigablock_claim_block()`, the mixed mark, the evacuation
request and the seeding call are untouched. A capped walk (`gigablock_claim_index_walk_miss`) hands over to his scan; a list
walked to its end without the promised buddy is counted as stale (`gigablock_claim_index_stale`, 0 in every run). His target
and zone cursors, his gigablock-visit and content-scan budgets and the last-resort claim remain; only the 256-block step budget
stops mattering, because an indexed gigablock costs one array read when it has nothing and one list walk plus one block scan
when it has something. `vm.gigablock_index=0` restores his scan exactly.

**2.3 The switches (patches 3–5).** `vm.gigablock_claim_ahead` (token `noseed`) returns at the top of
`gigablock_claim_ahead_blocks()`, through which both the first-mix seed and the periodic refill go. `vm.gigablock_movable_strict`
(stem `gigastrict`) makes `__rmqueue()` return NULL for a movable request once its own lists and CMA are empty, before the claim
and steal fallbacks — steer-wm patch 9 on his tree, counted as `gigablock_movable_refused`; the request then fails in the zone and
goes to the next zone, kswapd, direct reclaim or compaction. `vm.gigablock_release_gate` (token `relgate`) is §2.4.

**2.4 His release path (TODO item 3).** `nonmovable_release_excess()` returns whole free non-movable blocks of one non-target
mixed gigablock to the movable lists, at most 32 per pass, when `nr_free_nonmovable` exceeds the zone's high watermark; its
comment says it exists because "frees stay on non-movable lists and evacuation raises their free count, so an idle kernel-side
pool needs explicit release". It has exactly one caller, `gigablock_refill_target()`, which runs on every 64th crossing claim
that found smaller non-movable buddies free (`crossing && smaller_only` in `__rmqueue_claim`) and calls the release only when
`claim_ahead_limit()` is zero, i.e. when the pool is already at high or at a third of the free pages. So the release needs claims,
and a pool above high makes none as long as it serves demand: the kernel-side fast path takes from the typed lists and never
reaches `__rmqueue_claim`. The state the comment describes — an idle pool above high — is therefore the one state that cannot
reach the code, and it is also the state that closes the evacuation gate (`GIGABLOCK_EVAC_GATE_WMARK`, 59–77 verdicts per run in
`16`) that the comment says the release is meant to reopen. The two conditions together make the path reachable only through a
fragmented pool: above high in pages but without a buddy of the requested order, which the production churn produced twice in
3 h (`gigablock_release_block` 2) and the pilot never. That reads as an oversight rather than a design choice: the refill
interval was chosen so that "scanning on every claim would hold zone->lock" less often, and the release was attached to it as
the other arm of the same headroom check, without a caller on the side where claims do not happen. The one-line change is to
run the pass from the place that already observes the condition without a claim, the kcompactd poll
(`gigablock_evacuation_useful()`, every 0.5–32 s per node): with `vm.gigablock_release_gate=1` a verdict of
`GIGABLOCK_EVAC_GATE_WMARK` there runs one pass under `zone->lock` (`gigablock_release_gate` counts the passes). His pass is
unchanged, so it still skips the target gigablock and returns only whole free blocks; it un-mixes the gigablocks his misses
seeded and leaves the target as the pool.

**2.5 Smoke test** (8 GiB guest, 2026-11-04): index equal to `/proc/pagetypeinfo` at boot and on a quiet guest (12 rows); after a
short slab and anon churn 40 index hits, 39 exact empties, 0 walk misses, 0 stale, 44 list entries walked in all, 0 partial
scans; strict refused 1.37 M movable requests during a 40 s anon burst; the release pass ran 174 times from the poll and returned
23 blocks. No warnings.

**2.6 Runs.** Four batches of four guests (host rule of 2026-11-04: at most 4 guests per batch, launch only when the host has at
most 8 with them, cost compared within a batch only), all through `host/gigaidx_driver.sh` → `host/gigaidx_batch.sh` →
`host/run-arm-gigaidx.sh` → `guest/suite_gigaidx.sh`:

| batch | mix | arms (run) |
|---|---|---|
| A | production, 3 h churn then the capped storm | `gigaagecap` (3), `gigaidxagecap` (1), `gigastrictagecap` (1), `steer10agecaprsv32wmstrict` (11) |
| B | pilot, memory-full 25 min | `gigapilotcap` (3), `gigaidxpilotcap` (1), `gigastrictpilotcap` (1), `steer10pilotcaprsv32wmstrict` (11) |
| C | production | `gigaagecap` (4), `gigaidxagecapnoseed` (1), `gigaidxagecaprelgate` (1), `steer10agecaprsv32wmstrict` (12) |
| D | pilot | `gigapilotcap` (4), `gigaidxpilotcapnoseed` (1), `gigaidxpilotcaprelgate` (1), `steer10pilotcaprsv32wmstrict` (12) |

(Control run numbers start at 11 so that they cannot collide with the watermark sweep another session runs on the same arms.)

## 3. Results on the production mix

### 3.1 Batch A: his tree, the index, the index with strict refusal, ours (3 h churn at ≈ 25 % headroom, then the capped storm)

| | `gigaagecap/run3` (his) | `gigaidxagecap/run1` (index) | `gigastrictagecap/run1` (index + strict) | `steer10agecaprsv32wmstrict/run11` (ours) |
|---|---|---|---|---|
| regions tainted, label / page_owner: boot → after churn → end (of 8) | 1 / 2 → 6 / 6 → 6 / 6 | 1 / 2 → 4 / 5 → 4 / 5 | 1 / 2 → 3 / 2 → 3 / 3 | 3 / 2 → 3 / 2 → 4 / 3 |
| clean regions by page_owner at the end: all / `ZONE_NORMAL` | 2 / 0 | 3 / 2 | 5 / 3 | 5 / 3 |
| regions opened beyond boot (label view), whole run | 7 | 3 (1, 7, 8) | 2 (1, 5) | 1 (7) |
| his scan: partial sweeps / target tried → served | 106 / 249 → 176 | 0 / 360 → 359 | 0 / 212 → 211 | — |
| index: hits / exact empties / walk misses / stale ; entries walked | — | 359 / 1 / 0 / 0 ; 49 k | 211 / 1 / 0 / 0 ; 50 k | — |
| claims of movable memory by non-movable requests (his census), by request order | 440: o0 88 · o1 3 · o2 78 · o3 106 · **o9 165** | 558: o0 163 · o1 3 · o2 74 · o3 121 · **o9 197** | 213: o0 60 · o1 2 · o2 34 · o3 116 · **o9 1** | 167: o0 56 · o2 17 · o3 94 · o9 0 |
| huge zero folio allocations (`thp_zero_page_alloc`, order 9, non-movable) | 163 | 171 | 151 | 159 |
| movable requests taking whole free non-movable blocks (`gigablock_movable_claim_free`) ; blocks converted → movable | 923 ; 974 | 739 ; 814 | 0 ; 16 | strict: 0 |
| seeded + refilled blocks | 439 | 47 | 10 | — |
| evacuation: requests ; blocks cleared ; pages migrated | 57 ; 65 ; 9 250 | 16 ; 54 ; 7 374 | 8 ; 42 ; 3 738 | — (wm passes 21 915, 53.6 M pages migrated) |
| Movable-gfp pages in non-movable blocks at the end (page_owner) ; his `movable_added_marked` | 118 ; 9.21 M | 0 ; 9.02 M | 231 ; 8.42 M | 0 ; — |
| THP fault fallback share in the churn | 0.05 % | 0.05 % | **9.67 %** | 0.04 % |
| pgsteal direct / kswapd in the churn (M pages) | 1.96 / 18.96 | 1.47 / 16.52 | **187.1 / 0.17** | 0.89 / 4.35 |
| allocstall (movable), run | 8 788 | 7 618 | **880 670** | 4 318 |
| compaction stalls / successes in the churn (k) | 61.7 / 45.0 | 57.6 / 43.5 | **2 184.8 / 1.6** | 21.9 / 17.2 |
| kswapd / kcompactd CPU s, run | 2.7 / 1.5 | 2.3 / 1.3 | 0.0 / 1.1 | 0.5 / 178.3 |
| churn work: compiles / cache passes / tree cycles | 156 405 / 33 539 / 3 464 | 155 246 / 33 167 / 3 488 | 157 431 / 29 553 / 3 585 | 156 661 / 33 725 / 3 440 |
| 1 GiB at the end: hugetlb got of 3, before / after compaction ; three-pass probe after compaction | 1 / 1 ; 1 / 1 / 1 | 1 / 1 ; 2 / 2 / 2 | 1 / 1 ; 1 / 1 / 1 | 1 / 3 ; 3 / 3 / 3 |

(Run deltas are boot → `p5-before`; churn deltas boot → `pA-aged`. The index arms carry no stale slot and no capped walk; the
whole run walked 49–50 k list entries for 359 / 211 placements, his scan read 106 × 256 blocks for its misses alone.)

**What the index changed.** Every miss of his scan is gone: `gigablock_claim_partial_scan` 106 → 0, the target gigablock served
359 of 360 claims instead of 176 of 249, and the four Normal regions his tree opens in the first two seconds of the churn
(regions 5–8 at +24–26 s, all order-0 requests whose block the scan did not reach) became one: region 8 at +25 s, in the same seconds as the one
exact-empty verdict of the run (the target had no free movable buddy of any order at the start of the storm). The seeding that follows a fresh mix shrank with it (439 →
47 blocks), and so did evacuation (57 → 16 requests), because fewer gigablocks were ever mixed. The gigablock count at the end is
4 by label against his 6 / 5 / 4 in three runs, the page_owner count 5 against 6 / 5 / 5, and clean Normal regions 2 against
0 / 1 / 1 — better, and not boot + 1.

**What it could not change.** The remaining openings — regions 7 (+102 s), 6 (+189 s), 5 (+1 406 s) in trace seconds, and the re-openings of 5
and 6 after evacuation had cleared them, 23 fresh claims in all — are **order-9 non-movable requests**, 197 of the 558 claims of
the run, 165 of 440 on his unchanged tree, 0 of 167 on ours. They are the huge zero folio: `alloc_huge_zero_folio()` asks for
`HPAGE_PMD_ORDER` with `__GFP_MOVABLE` cleared, the shrinker drops the folio whenever reclaim runs and it is unused, and the next
read fault of a `stress-ng-vm` task allocates it again (`thp_zero_page_alloc` 151–171 per run on every kernel, our control
included). His gigablock path refuses such requests before any lookup — "large requests need a free run; leave them to the
size-ordered search" (`__rmqueue_gigablock`, `order >= pageblock_order`) — so the index is never consulted, and the size-ordered
search takes the first order-10 movable block in list order, wherever it lies. On our kernel the same request finds an order-9
or order-10 buddy on the non-movable lists of the tainted region (the trace has no order-9 claim at all), and his strict variant
found one too (1 claim of order 9 in 3 h): what empties his kernel-side lists of whole blocks is the other term, the movable
requests that take whole free non-movable blocks back (`gigablock_movable_claim_free` 739–923 blocks per run, 0 under strict).
So the two terms of `15` §3 interact in his tree: the breaches strip the pool of its large buddies, and a request his placement
does not cover then opens a region per zero-folio reallocation. The expectation of `16` §5.1 was right about the misses term and
wrong about what it would buy: the regions it attributed to the scan budget were only the first-seconds ones; the count stays
above boot + 1 for a reason the index cannot reach, and the exact `claim_fresh == claim_fresh_forced` of our kernel comes as
much from covering every order and from refusing the breaches as from the index.

**What strict refusal changed.** `gigastrict` ends at 3 regions by label and 5 clean regions by page_owner, 3 of them in
`ZONE_NORMAL` — the numbers of our `steer10` control in the same batch — with 2 regions opened beyond boot, one of them the DMA
zone's first, and his seeding and evacuation almost idle (10 blocks, 8 requests). The order-9 claims fell to 1 because the
non-movable lists kept their whole blocks. The price is the one `16` §5.2 predicted, and it is not small: with no watermark
holding whole free blocks for the movable side, every movable request that found its own lists empty failed in the zone
(57.3 M refusals) while the zone's watermarks were met by the non-movable free pages, so kswapd never ran (0.17 M pages) and
the requests went to direct reclaim (187 M pages, 96× his tree), direct compaction (2.18 M stalls, 1.6 k successes) and THP
fallback (9.67 % of the churn's THP faults against 0.05 %). The churn's throughput did not fall (compiles, cache passes and
tree cycles within 2 %), because the direct reclaim was cheap per call and the guest had CPU to spare; the THP population did
(4.55 M THP faults served against 5.44 M). The strict hybrid without a watermark is therefore the fragmentation of ours with
a reclaim profile no production system would accept, which is the case for `steer_wm_blocks` made from his side.

**The breach proxy of `16` is not one.** His `gigablock_movable_added_marked` is 9.2 M on his tree, 9.0 M with the index and
8.4 M under strict refusal, which moves no movable request onto a non-movable list. The counter is taken at LRU add for every
movable folio whose pageblock is non-movable-typed at that moment, so it counts per-cpu-list pages of blocks claimed after they
were handed out, pages freed and reallocated inside partly used claimed blocks, and compaction targets, not fallbacks. The
page_owner count of Movable-gfp pages inside non-movable blocks at the end (118 / 0 / 231 / 0) is the measure to use; `16` §5.2's
reading of the millions stands corrected here, its conclusion (that evacuation is not a bound) does not depend on it.

**Index against `/proc/pagetypeinfo`.** The snapshot table in the full tables compares the two at every snapshot and they
differ in 17–44 of 156 cells by up to 4 701 buddies, at the high orders too — but the snapshot reads them 4–6 s apart with a
`page_owner` dump in between, so that table measures list activity. The dedicated test (`host/gigaidx_index_check.sh`, one
`gigaidx` guest, 20 back-to-back read pairs alternating which file is read first, quiet / under an anon + slab + page-cache
load / quiet again; `results/gigaidx-index-check/summary.md`) separates the two: every pair that read the index first and then
`/proc/pagetypeinfo` agreed in every one of 132 cells on the quiet guest (3 of 3), in 3 of 5 pairs under load (the other two
differ in 7 low-order cells, both signs) and in 1 of 3 after it (1–2 order-0 cells); every pair that read `/proc/pagetypeinfo`
first differs (3–39 cells, mostly the index higher), because that file's free counts are taken at the start of a read that
then walks every pageblock's type before it returns, so the index is read tens of milliseconds later. The stale counter and
the walk-miss counter stayed 0 through the test and through every run. A missed accounting site would show in the index-first
pairs and would grow over a 3 h run; neither happens.

### 3.2 Batch C: seeding off, release from the poll (production mix, same schedule as batch A)

| | `gigaagecap/run4` (his) | `gigaidxagecapnoseed/run1` (index, no seeding) | `gigaidxagecaprelgate/run1` (index, release on gate) | `steer10agecaprsv32wmstrict/run12` (ours) |
|---|---|---|---|---|
| regions tainted, label / page_owner: boot → after churn → end (of 8) | 1 / 2 → 5 / 6 → 5 / 6 | 1 / 2 → 3 / 4 → 3 / 4 | 1 / 2 → 3 / 4 → 3 / 4 | 3 / 2 → 3 / 2 → 4 / 3 |
| clean regions by page_owner at the end: all / `ZONE_NORMAL` (which) | 2 / 0 (1, 2) | 4 / 3 (2, 5, 6, 7) | 4 / 3 (2, 5, 6, 7) | 5 / 3 (1, 2, 4, 5, 6) |
| regions opened beyond boot and still open at a snapshot (label view), run | 6 (1, 2, 5, 6, 7, 8) | 3 (1, 2, 8) | 3 (1, 3, 8) | 1 (7) |
| regions beyond boot that took at least one claim in the trace, run | 7 | 7 | 7 | 1 |
| his scan: partial sweeps / target tried → served | 105 / 318 → 240 | 0 / 320 → 316 | 0 / 318 → 310 | — |
| index: hits / exact empties / walk misses / stale ; entries walked | — | 318 / 4 / 0 / 0 ; 62 k | 316 / 8 / 0 / 0 ; 64 k | — |
| claims of movable memory by non-movable requests (trace), by request order | 512: o0 85 · o1 1 · o2 108 · o3 156 · **o9 162** | 502: o0 96 · o1 1 · o2 54 · o3 169 · **o9 182** | 500: o0 84 · o2 59 · o3 175 · **o9 182** | 196: o0 57 · o2 29 · o3 110 · o9 0 |
| huge zero folio allocations (`thp_zero_page_alloc`) | 161 | 159 | 158 | 165 |
| movable requests taking whole free non-movable blocks ; blocks converted → movable | 988 ; 1 051 | 519 ; 572 | 392 ; 671 | strict: 0 |
| seeded + refilled blocks ; released blocks ; release passes (churn → run) | 461 ; 2 ; (refill only) | 0 ; 0 ; 0 | 65 ; 240 ; 21 607 → 23 556 | — |
| evacuation: requests ; blocks cleared ; pages migrated | 58 ; 65 ; 15 673 | 2 ; 38 ; 10 265 | 6 ; 51 ; 12 928 | — (wm passes 21 835) |
| his gate: open / closed by watermark ; empty cycles | 56 / 90 ; 20 | 2 / 54 ; 14 | 6 / 37 ; 8 | — |
| Movable-gfp pages in non-movable blocks at the end (page_owner) ; his `movable_added_marked` | 419 ; 7.05 M | 2 209 ; 7.01 M | 2 672 ; 7.08 M | 0 ; — |
| THP fault fallback share in the churn | 0.05 % | 0.06 % | 0.06 % | 0.05 % |
| pgsteal direct / kswapd in the churn (M pages) | 1.52 / 19.74 | 1.90 / 20.31 | 1.75 / 23.09 | 1.60 / 5.16 |
| allocstall (movable), run | 7 180 | 8 013 | 8 199 | 5 785 |
| compaction stalls / successes in the churn (k) | 57.6 / 44.1 | 58.3 / 43.4 | 60.3 / 45.1 | 23.7 / 16.4 |
| kswapd / kcompactd CPU s, run | 2.6 / 2.0 | 2.9 / 1.4 | 3.4 / 2.1 | 0.8 / 194.0 |
| churn work: compiles / cache passes / tree cycles | 135 154 / 27 264 / 3 258 | 133 838 / 27 217 / 3 223 | 134 995 / 27 279 / 3 250 | 134 541 / 27 069 / 3 172 |
| 1 GiB at the end: hugetlb got of 3, before / after compaction ; three-pass probe after compaction | 1 / 1 ; 1 / 1 / 1 | 1 / 1 ; 1 / 1 / 1 | 2 / 3 ; 3 / 3 / 3 | 1 / 1 ; 1 / 1 / 1 |

(The host carried 6–8 guests through this batch against 4–6 in batch A, hence the lower churn work in every column; the four
runs are comparable with each other only. "Still open at a snapshot" is the label view at boot, after the churn and at the end;
the trace row counts every region a claim touched in between.)

**The same openings, in the same seconds, in every index run.** The three index runs so far (batch A seeded, here unseeded
and with the release) agree on where regions open: region 8 and the DMA zone's region 1 in the first seconds of the churn
(+25–27 s, order-0/2 requests, the exact-empty verdicts of the run — 1 / 4 / 8 over the three runs), then **order-9
openings at the same points of the workload** — region 7 or 6 at +102 / +109 / +109 s, the next at +189 / +284 / +197 s, the
third at +1 406 / +468 / +285 s, then the DMA regions 2 and 3 (+613–2 694 s) — every one of them a `stress-ng-vm` huge zero
folio reallocation (182 / 182 order-9 claims against 197 seeded; `thp_zero_page_alloc` 158–165 on all four kernels). Seeding
did not serve them: the blocks it converts ahead are the orders his scan is going to want, not whole blocks held for a request
his placement path does not see. What differs at the end is what his evacuation worker had cleared by then: in batch A region
7 was still open after the churn (4 / 5 by label / page_owner, 2 clean Normal regions); here both arms end at 3 / 4 with
regions 5, 6, 7 clean again and `ZONE_NORMAL` at boot + 1 (region 8 of the first seconds) — the better end state of the two
is the worker's timing, not a property of seeding or of the release, and the three runs are one run each. By page_owner the
movable pages left inside non-movable blocks are higher without seeding (2 209 / 2 672 against 0 in batch A): the seeded
blocks were whole and typed, the unseeded claims are single blocks that the movable side refills page by page once the
non-movable owner frees them.

> **Addendum 2026-11-19 (`29` §2 and §4, patch 6 of `kernels/gigablock-index/`, `vm.gigablock_index_whole`).** The order-9
> openings were a request class the placement path never saw; one condition routes `order >= pageblock_order` through the index
> when it is on. In six production runs (runs 2–3 of the three index arms, a `giga` control in each batch) the index placed
> 150–173 of the ~165 zero-folio reallocations per run in the target gigablock; the fresh order-9 claims fell from ~20 per run to
> 3–12, the first at +11 s to +9 129 s instead of +102 s, and those are the lookups that found the target without any order-9 or
> order-10 movable buddy (the ⌈peak/r⌉ term with his r = 0, §5.2) — not misses. `ZONE_NORMAL` ends at boot + 0 by page_owner on
> the index and unseeded arms (4 of 4), boot + 1 on the release arm (2 of 2, region 8 from an order-10 `dd` claim at +2 s), 5–6
> clean regions of 8 and 3 of 3 gigantic pages after compaction on `gigaidxagecap`; the breaches remain (838–1 089 whole blocks
> per run). The end states of this section were the worker's timing behind the order-9 re-openings.

**Seeding off.** `vm.gigablock_claim_ahead=0` removed the seeding (0 blocks, his tree 461) and the refills with it; the index
served 316 of 320 target lookups (the four exact empties are the first-seconds openings), the breaches fell to 519 whole
blocks (739 seeded, 988 on his tree) because fewer typed whole blocks were lying free, evacuation had 2 requests (16 seeded,
58 his), and the cost columns are his tree's within noise (THP fallback 0.06 %, kswapd 20.3 M against 19.7 M, kcompactd
1.4 s). On this mix seeding buys the index nothing and costs it the 47–65 extra blocks per run that then have to be
evacuated or breached back; it stays in the series as the switch it is.

**Release from the poll.** With `vm.gigablock_release_gate=1` the path of §2.4 ran 23 556 passes from `gigablock_evacuation_useful()`,
one per watermark-closed verdict at the kcompactd poll, and returned **240 whole blocks** (226 during the churn, 2 on his
unchanged tree in the same batch); 23 310 passes found no whole free non-movable block outside the target and 46 no candidate
gigablock. The blocks it returned are the ones the zero folio leaves behind: the breaches fell from 519 to 392 and the
evacuation worker cleared 51 blocks instead of 38, so the three paths — breach, evacuation, release — share the same supply of
freed whole blocks and the release takes its part first. It did not reopen the gate in any useful way (6 openings against 2,
37 watermark verdicts against 54) and did not move the region count (3 / 4 either way, DMA region 3 instead of 2 still open at
the end), and the one cost it has is 23 k `zone->lock` sections that mostly find nothing. The verdict of §2.4 stands and is
now measured: the path was unreachable by oversight, and reaching it is harmless and pointless on this mix, because the pool
it exists to drain is the one his tree keeps the zero folio out of anyway.

**Against the control.** Ours opened one region in 3 h again (region 7 at +10 876 s, `claim_fresh` 1 = `claim_fresh_forced`
1), ends at 4 / 3 with 5 clean regions, served every order-9 zero-folio allocation from the tainted region's non-movable
lists (0 order-9 claims in the trace) and kept kswapd at a quarter of his (5.2 M pages) at the price of kcompactd's watermark
passes (194 s CPU, 21 835 passes). The index arms' Normal zone is at boot + 1 at the end of this batch as well, with the DMA
openings and the transient order-9 openings on the other side of the ledger.

## 4. Results on the pilot mix

### 4.1 Batch B: the same four kernels on the memory-full pilot (25 min churn, then the capped storm)

| | `gigapilotcap/run3` (his) | `gigaidxpilotcap/run1` (index) | `gigastrictpilotcap/run1` (index + strict) | `steer10pilotcaprsv32wmstrict/run11` (ours) |
|---|---|---|---|---|
| regions tainted, label / page_owner: boot → after churn → end (of 8) | 1 / 2 → 7 / 8 → 7 / 8 | 1 / 2 → 4 / 5 → 4 / 5 | 1 / 2 → 5 / 5 → 5 / 5 | 3 / 2 → 3 / 2 → 4 / 3 |
| clean regions by page_owner at the end: all / `ZONE_NORMAL` (which) | 0 / 0 | 3 / 2 (2, 6, 7) | 3 / 3 (5, 6, 7) | 5 / 3 (1, 2, 4, 5, 6) |
| regions opened beyond boot (label view), whole run | 6 (1, 2, 5, 6, 7, 8) | 5 (1, 3, 5, 6, 8) | 4 (1, 2, 3, 8) | 1 (7) |
| his scan: partial sweeps / target tried → served | 246 / 380 → 239 | 0 / 330 → 290 | 0 / 222 → 213 | — |
| index: hits / exact empties / walk misses / stale ; entries walked | — | 320 / **48** / 0 / 0 ; 49 k | 215 / 12 / 0 / 0 ; 52 k | — |
| claims of movable memory by non-movable requests (census), by request order | 381: o0 158 · o2 77 · o3 142 · o9 4 | 330: o0 108 · o2 44 · o3 174 · o9 4 | 219: o0 49 · o2 15 · o3 155 | 208: o0 66 · o2 21 · o3 120 · o7 1 |
| blocks converted back to movable by movable requests ; seeded + refilled blocks | 156 ; 58 | 109 ; 31 | 4 ; 49 | — |
| evacuation: requests ; blocks cleared ; pages migrated | 88 ; 197 ; 106 230 | 5 ; 71 ; 6 452 | 7 ; 39 ; 23 969 | — (wm passes 3 410, 45.9 M pages scanned by migration) |
| Movable-gfp pages in non-movable blocks at the end (page_owner) ; his claims of partly used blocks | 455 ; 139 | 2 644 ; 61 | 1 100 ; 30 | 0 ; — |
| THP fault fallback share in the churn | 3.79 % | 3.17 % | **36.0 %** | 1.66 % |
| pgsteal direct / kswapd in the churn (M pages) | 4.7 / 276.3 | 8.4 / 276.9 | **106.1 / 0.0** | 53.5 / 270.3 |
| allocstall (movable), run | 62 877 | 58 626 | **1 711 629** | 262 108 |
| compaction stalls / successes in the churn (k) | 90.6 / 43.0 | 95.6 / 43.1 | **702.8 / 8.5** | 149.5 / 41.0 |
| kswapd / kcompactd CPU s, run | 82.9 / 20.3 | 75.4 / 18.5 | 0.0 / 6.1 | 52.3 / 40.0 |
| churn work: compiles / cache passes / tree cycles | 15 311 / 1 854 / 271 | 15 101 / 1 846 / 272 | 14 324 / 1 468 / 300 | 14 862 / 1 774 / 273 |
| THP probe p99 µs (`p5-before`) | 268 | 184 | 170 | 164 |
| 1 GiB at the end: hugetlb got of 3, before / after compaction ; three-pass probe after compaction | 0 / 0 ; 0 / 0 / 0 | 1 / 1 ; 1 / 1 / 1 | 0 / 0 ; 0 / 0 / 0 | 1 / 1 ; 2 / 2 / 2 |

**The index on a full guest.** The misses are gone here too (246 partial sweeps → 0) and the count moved more than on the
production mix: 4 regions by label and 5 by page_owner against his 7 / 8 (run3) and 6 / 7 (run1), 3 clean regions against 0
and 1, and the first gigantic page his tree never produced on this mix (1 of 3 before and after compaction). What remains is a
different term from §3.1: 48 of the 368 lookups found the target gigablock **exactly empty** — no free movable buddy of the
requested order or above anywhere in it — and the four Normal and DMA regions that opened in the first three seconds of the
storm (regions 5 and 8 at +24.7–24.9 s, regions 1 and 3 in the DMA zone at +24.8 and +27.7 s, all order-0 and order-2 requests)
are those empties, served by the size-ordered search once the target and the mixed set had nothing. Order-9 requests played no
part (4 claims in 25 min). On a memory-full guest the target gigablock is used up by the movable side before the storm, and
his tree has no second place to put non-movable memory until it has opened one: that is the ⌈peak/r⌉ term with his *r* set by
whatever free movable blocks the target happens to hold, not by a reserve. Our kernel opened one region in the same batch
(`claim_fresh` 1, forced 1, at +1 541 s when the reserve of the tainted regions was spent), because the reserve of 32 whole
blocks per tainted region, refilled by the kcompactd watermark passes, kept a buddy available for every claim until then.

**Strict refusal on a full guest.** `gigastrict` kept `ZONE_NORMAL` at the boot region plus region 8 (opened at +24.9 s by
the one order-0 claim the empty target could not serve) and ended with 3 clean Normal regions, the same as ours; but it opened
all three DMA regions in the first four seconds (+26.1, +26.3, +28.1 s). The movable requests the Normal zone refused went to
the next zone in the zonelist and filled the DMA zone's gigablocks, whose own target was then exactly empty for the DMA zone's
first kernel-side claims — refusal without a reserve moves the breach to the neighbouring zone instead of holding memory for
the refused side. The cost is the §3.1 profile at pilot intensity: 36 % of the churn's THP faults fell back (3.2 % with the
index alone, 1.7 % on ours), 1.7 M movable allocation stalls, 106 M pages reclaimed directly with kswapd idle, 703 k direct
compaction stalls for 8.5 k successes, 78 M refusals. Both hybrids keep his cheap kcompactd (6–19 s against our 40 s per
25 min) because his evacuation ran 5–7 times; what our kcompactd spends is the watermark work that gives the reserve.

> **Addendum 2026-11-18 (`29` §3, patch 7 of `kernels/gigablock-index/`).** Answered. The spill and the cost have one cause,
> and it is the one `26` found on our tree: the refused request fails a zone whose watermarks are met by free pages it may not
> take (his non-movable pool), so the zonelist moves on to `ZONE_DMA` and the slow path finds the zone balanced. With
> `vm.gigablock_strict_account=1` (the port of our patch 15's accounting half: a movable caller's watermark view excludes
> `nr_free_nonmovable` at order 0 and counts Movable buddies only at high orders, compaction's finish test follows, a refusal
> wakes kswapd) the same memory-full pilot in one batch with `giga`, `gigastrict` and our v2 gave: **all three DMA regions
> label-clean at the end, DMA `free_nonmovable` 0**, `ZONE_NORMAL` at boot + 1 (region 8, the storm's first order-0 claim),
> 5 clean regions (our v2's count), refusals 83.3 M → 65 k, THP fallback 40.0 % → 1.19 % (his tree 2.56 %, ours 1.72 %),
> direct reclaim 114 → 23 M pages with kswapd at 380 M, allocation stalls 1.93 M → 63 k, 2 of 3 gigantic pages after
> compaction. The accounting is not a reserve — the one region opened at the storm is still the missing r of §5.2 — it is the
> balance loop told what the refusal denies.

### 4.2 Batch D: seeding off, release from the poll (pilot mix, same schedule as batch B)

| | `gigapilotcap/run4` (his) | `gigaidxpilotcapnoseed/run1` (index, no seeding) | `gigaidxpilotcaprelgate/run1` (index, release on gate) | `steer10pilotcaprsv32wmstrict/run12` (ours) |
|---|---|---|---|---|
| regions tainted, label / page_owner: boot → after churn → end (of 8) | 1 / 2 → 6 / 7 → 6 / 7 | 1 / 2 → 5 / 6 → 5 / 6 | 1 / 2 → 7 / 8 → 7 / 8 | 3 / 2 → 3 / 2 → 4 / 3 |
| clean regions by page_owner at the end: all / `ZONE_NORMAL` (which) | 1 / 0 (1) | 2 / 2 (6, 7) | 0 / 0 | 5 / 3 (1, 2, 4, 5, 6) |
| regions opened beyond boot and still open at a snapshot (label view), run | 6 (1, 2, 5, 6, 7, 8) | 4 (1, 2, 5, 8) | 6 (1, 2, 5, 6, 7, 8) | 1 (7) |
| regions beyond boot that took at least one claim in the trace, run | 7 | 7 | 7 | 1 |
| his scan: partial sweeps / target tried → served | 140 / 272 → 182 | 0 / 393 → 344 | 0 / 370 → 312 | — |
| index: hits / exact empties / walk misses / stale ; entries walked | — | 386 / **56** / 0 / 0 ; 59 k | 364 / **77** / 0 / 0 ; 50 k | — |
| claims of movable memory by non-movable requests (trace), by request order | 278: o0 101 · o1 1 · o2 35 · o3 132 · o9 9 | 402: o0 142 · o1 2 · o2 112 · o3 134 · o7 1 · o9 11 | 380: o0 142 · o1 2 · o2 68 · o3 158 · o9 10 | 194: o0 64 · o1 1 · o2 15 · o3 114 · o9 0 |
| movable requests taking whole free non-movable blocks ; blocks converted → movable | 128 ; 133 | 154 ; 167 | 147 ; 193 | strict: 0 |
| seeded + refilled blocks ; released blocks ; release passes (churn → run) | 56 ; 0 ; (refill only) | 0 ; 0 ; 0 | 37 ; 35 ; 137 022 → 140 926 | — |
| evacuation: requests ; blocks cleared ; pages migrated | 47 ; 110 ; 29 007 | 10 ; 175 ; 76 913 | 18 ; 109 ; 23 622 | — (wm passes 3 687) |
| his gate: open / closed by watermark ; empty cycles | 47 / 35 ; 11 | 10 / 15 ; 2 | 18 / 42 ; 1 | — |
| Movable-gfp pages in non-movable blocks at the end (page_owner) ; his `movable_added_marked` | 714 ; 10.3 M | 54 ; 14.5 M | 2 100 ; 18.0 M | 0 ; — |
| THP fault fallback share in the churn | 2.55 % | 4.21 % | 3.51 % | 2.31 % |
| pgsteal direct / kswapd in the churn (M pages) | 26.5 / 313.0 | 5.0 / 317.5 | 12.0 / 309.5 | 61.4 / 337.4 |
| allocstall (movable), run | 79 319 | 75 312 | 75 747 | 258 770 |
| compaction stalls / successes in the churn (k) | 140.7 / 51.8 | 110.5 / 48.0 | 117.2 / 48.7 | 182.9 / 48.7 |
| kswapd / kcompactd CPU s, run | 71.1 / 16.9 | 101.9 / 20.0 | 98.2 / 23.2 | 65.8 / 39.7 |
| churn work: compiles / cache passes / tree cycles | 17 678 / 2 337 / 473 | 17 187 / 2 184 / 473 | 17 354 / 2 199 / 458 | 17 740 / 2 299 / 457 |
| THP probe p99 µs (`p5-before`) | 100 | 107 | 130 | 114 |
| 1 GiB at the end: hugetlb got of 3, before / after compaction ; three-pass probe after compaction | 0 / 0 ; 0 / 0 / 0 | 0 / 0 ; 0 / 0 / 0 | 0 / 0 ; 0 / 0 / 0 | 1 / 3 ; 3 / 3 / 3 |

(The batch ran next to two other guests, 07:27–08:13 UTC on 2026-11-05; the four runs are comparable with each other only.)

**Seeding is the reserve his tree has, and memory-full it shows.** With seeding off the index arm ended one region worse than
the seeded index arm of batch B (5 / 6 against 4 / 5 by label / page_owner, 2 clean regions against 3) and the exact empties
rose from 48 to 56; with the release path draining the seeded blocks (35 of 37 returned) they rose to 77, every region opened
and none was clean at the end — his unchanged tree in the same batch ended 6 / 7 with one clean region. The mechanism is the
one §4.1 named: on a full guest the target gigablock holds no free movable buddy when the storm starts, so every claim that
reaches the lookup finds it empty and the size-ordered search opens a region; what decides how many claims reach the lookup is
how many whole blocks lie typed non-movable on the kernel-side lists, and the only source of those in his tree is the seeding
(`gigablock_claim_ahead_blocks` 31 in batch B, 0 here, 37 − 35 with the release). The trace shows it as a first wave at the
storm start in all three index runs (+24.7–29.1 s: regions 1, 2, 3, 5, 8 here, 1, 3, 5, 8 in batch B) and, with the release
on, a second wave at +70.9–71.0 s that opened regions 5, 6 and 7 within 100 ms (order-0 `stress-ng-vm` and `stress-ng-fork`
requests, target and mixed set both empty). Order-9 requests are a side term on this mix (9–11 claims, `thp_zero_page_alloc`
7–12). In the bound's terms the index arm of batch B ran with r ≈ the seeded blocks, this batch with r ≈ 0: ⌈peak/r⌉ with the
target's own leftovers as the only reserve, exactly as §4.1 read it, and ours forced one fresh claim with r = 32 again
(`claim_fresh` 1 at +1 543 s, five clean regions, three gigantic pages after compaction).

**The release path memory-full.** The watermark-closed verdict that triggers the pass is true at nearly every poll of a full
zone, so the pass ran 140 926 times in 45 min (52 per second, each a `zone->lock` section) and returned 35 blocks — the seeded
ones — after which 140 891 passes found nothing. It did more harm than the 240 blocks of §3.2: on the production mix the
blocks it took were the zero folio's leftovers, here they were the reserve. A release that runs from the poll needs at least
the rate limit his refill interval gave it and must leave the target's seeded blocks alone; as a mechanism it is the wrong
direction for a full zone, where the bound asks for blocks to be held, not returned.

**Cost.** The index arms' churn cost memory-full is his tree's within the spread of this mix (THP fallback 4.2 % / 3.5 % against
his 2.6 % and ours 2.3 %, kswapd 310–318 M pages on all three of his, kcompactd 17–23 s), with the difference §4.1 showed again
on the control: ours reclaims directly (61 M pages) and stalls more (259 k) to hold the reserve, and is the only kernel in the
batch that produced a gigantic page.

## 5. Reading

The goal is the project's: a formalised, specified, bounded anti-fragmentation mechanism for the page allocator, with the
1 GiB region as the unit of measurement, not a 1 GiB page feature. Rik van Riel's tree supplies the region accounting (his
gigablock counters), the evacuation worker and the refusal on the non-movable side; the exact index and the strict reserve
are the two mechanisms the bound of `15` §3 requires, one per error term; this note put each into his tree and measured the
term it addresses, with his tree and the production form in the same batch. Read in that order:

**5.1 The misses term is the scan, and the index removes it.** With the lookup in place his claim path never gave up on a
gigablock that held what it wanted: `gigablock_claim_partial_scan` 106 / 246 / 105 → 0 in every index run on both mixes, the
target gigablock served 359 of 360, 316 of 320 and 310 of 318 claims instead of 176 of 249 and 239 of 380, and the four
`ZONE_NORMAL` regions his tree opens in the first two seconds of load became one. The index is exact (0 stale, 0 walk misses
in every run and in 20 back-to-back read pairs against `/proc/pagetypeinfo`, §3.1), costs 50–64 k list entries walked per 3 h
against his 256-block sweeps, and is the same structure as our patch 4 at the same accounting sites — the piece of his tree
that `16` §5.1 named as the misses term was that, and nothing else.

**5.2 What the index then exposes is the ⌈peak/r⌉ term without an r.** Memory-full (§4.1) the index opened regions through 48
exact-empty verdicts in the storm's first seconds: the target gigablock held no free movable buddy of any order, the lookup
said so at once, and the size-ordered search opened a new one. That is not a miss — the view was complete — it is the bound's
⌈peak/r⌉ term with r set by whatever the target happened to have free, because his tree keeps no reserve of whole free blocks
inside the tainted region. Ours forced one fresh claim in the same storm (`claim_fresh_forced` 1 = `claim_fresh` 1) because r = 32
blocks were held back for exactly that moment. The index arm still ended 4 / 3 clean regions against his 7 / 0 and produced
the first gigantic page his tree never produced on that mix; the gap to boot + 1 is the reserve, not the index. Batch D (§4.2)
made the missing reserve visible from the other side: the only whole blocks his tree holds typed on the kernel side are the
ones his seeding converts ahead, and memory-full every block taken out of that supply is one more claim that finds the target
empty — 48 exact empties and 4 / 5 regions with seeding, 56 and 5 / 6 with seeding off, 77 and 7 / 8 with the release path
handing the seeded blocks back. His seeding is an r of a few dozen blocks, chosen by the scan's needs rather than by the bound;
it is what the index arm's result of §4.1 rested on.

**5.3 The breaches term is the movable fallback, and strict refusal removes it — at a price the gate cannot pay.** With
`vm.gigablock_movable_strict=1` no movable request took a non-movable free page (`gigablock_movable_claim_free` 923 → 0,
page_owner's Movable-gfp pages in non-movable blocks 231 against 118 at the end, from claims of partly used blocks, not from
fallback), his region count became ours on the production mix (3 by label, 5 clean regions, 3 of them Normal, the same batch's
`steer10` numbers), and his seeding and evacuation went idle. The price is `16` §5.2's prediction made concrete: nothing in
his tree keeps whole free blocks for the movable side once the non-movable lists may not be touched, the zone's watermarks are
met by pages the movable side cannot have, kswapd never wakes, and the demand goes to direct reclaim (187 M pages, 96× his
tree), direct compaction (2.18 M stalls) and THP fallback (9.67 %; memory-full 36 %, with 78 M refusals and the refused
requests opening all three `ZONE_DMA` regions through the zonelist). His evacuation gate is closed by the same watermarks,
so it cannot supply what the refusal denies. The strict reserve holds on his tree as it does on ours; what makes it
affordable is the third piece, the whole-free-block watermark of `14` that kswapd and kcompactd keep for the movable side,
and `16` §5.2's guess that the gate might stand in for it is answered: it cannot.

**5.4 The term neither attribution named: requests his placement path does not see.** His gigablock path refuses
`order >= pageblock_order` before any lookup. The only such non-movable request in these mixes is the huge zero folio
(order 9, `__GFP_MOVABLE` cleared, dropped by the shrinker under reclaim and reallocated 151–171 times per run on every kernel,
ours included), and on his tree each reallocation goes to the size-ordered search, which takes the first order-10 movable block
in list order, wherever it lies. Because his breaches and his release return the block the previous folio left to the
movable side, the next reallocation needs a whole block again, and one order-9 request tours the zone: regions 5, 6, 7 and the
DMA regions open at the same points of the workload in all three production index runs (+102–109 s, +189–284 s, +285–1 406 s,
§3.2), 162–197 order-9 claims per run, re-opening regions his worker had just cleared. In the bound's terms it is a miss by
construction — a claim on a view that excludes two orders — not by budget, and it is why the index alone does not reach
boot + 1 on his tree while our kernel, whose index covers every order and whose reserve keeps whole blocks typed, has no
order-9 claim at all. The fix is one condition in `__rmqueue_gigablock` (route whole-block requests through the index, which
knows the target's order-9 and order-10 movable buddies); it is filed, not run. Under strict refusal the term shrinks on its
own (1 order-9 claim in 3 h), because the kernel-side lists keep their whole blocks.

**5.5 Seeding and the release path.** With headroom, seeding off changed nothing but the breach count (519 against 739, fewer
typed whole blocks lying free); `16` §5.1's worry that seeding would keep spreading the pool was not borne out, since with the
index the seeding converts 31–65 blocks a run instead of 439–461. Memory-full it is the reserve (5.2): off, the index arm lost
one region and one clean region to it. The release path (§2.4) was unreachable by oversight — its only caller runs on claims,
which a pool above high does not make — and when run from the kcompactd poll it returned 240 blocks in 23 556 passes on the
production mix, took its share of the freed whole blocks from the breaches and the worker, and moved neither the region count
nor the gate; memory-full it ran 141 k passes for 35 blocks, the verdict that triggers it being true at every poll of a full
zone, and the 35 blocks it returned were the seeded reserve — 77 exact empties, every region opened, no clean region left. The
pool it was written to drain does not form on these mixes: with headroom the zero folio and the breaches keep it empty, and
memory-full what it drains is the one thing holding his count down.

**5.6 Against the expectation of `16` §5.1.** Right: the scan budget is the misses term, the index removes it, the first-seconds
openings go with it, and the strict hybrid's cost falls on the movable side. Wrong or incomplete: the count does not come down
towards boot + 1 by the index alone (an order-9 request his path does not place keeps opening regions, and memory-full the
missing reserve does), the end state of his tree after the index is set by his evacuation worker's timing (two of three
production index runs end with `ZONE_NORMAL` at boot + 1, one with a region still open), seeding did not spread the pool (memory-full it is his only reserve, and
dropping it costs regions), and `16` §5.2's breach proxy was the wrong counter (its conclusion stands on page_owner's count). The reply to his series can
therefore say, with these runs behind it: the index is a drop-in replacement for the scan and costs nothing; the strict reserve
needs a watermark on the movable side, which his gate is not; whole-block requests must go through the placement path; the
release path needs a caller — and not one that drains the only reserve the tree has on a full zone.

## 6. What could not be compared

* **One run per new arm.** `gigaidx`, `gigastrict`, `noseed` and `relgate` ran once per mix; his tree and ours have 3–4 and 12
  runs on each. *(2026-11-19: the three production index arms have three runs each — runs 2–3 on the 7-patch build with
  patch 6 on, `29` §4.4 — and `gigastrictpilotcap` two; the rule with the order-9 request placed is `ZONE_NORMAL` at boot + 0 by
  page_owner on the index and unseeded arms, boot + 1 on the release arm.)* The differences that carry the reading (partial scans 0, order-9 openings, strict refusal's reclaim profile,
  the 48 exact empties) are mechanisms with counters behind them, not run-to-run spread; the end-state region counts of the
  index arms (3–4 by label) are within what his worker's timing moves between runs, and are read as such.
* **Cost across batches.** The host carried 4–8 guests and 0–6 large ones through these batches, so churn work and CPU seconds
  differ between batches by up to 15 %; every cost figure is compared inside its own batch only (AGENTS.md).
* **The snapshot view of the index** compares two files read 4–6 s apart with a page_owner dump between them (full tables); it
  measures list activity, not accuracy. The dedicated back-to-back test (§3.1) is the accuracy measurement.
* **The label view undercounts transient openings**: regions his worker clears between two snapshots never appear in it. The
  trace row of §3.2 counts them; the capability headline (clean regions by page_owner at the end) is unaffected.
* **The DMA zone is 3 of this guest's 8 regions.** His tree tracks both zones, so the spill of refused movable requests into
  `ZONE_DMA` under strict refusal shows at a third of the machine; on his 256 GiB hosts the same spill would reach a small
  `ZONE_DMA32`. The mechanism is the zonelist, not the guest size; its weight is. *(2026-11-18: closed by the accounting of `29` §3 — with
  `vm.gigablock_strict_account=1` no refused request reached `ZONE_DMA`, all three DMA regions label-clean at the end.)*
* **Nothing at scale.** `19` ran his unchanged tree on the 64 GiB guest; the index arms did not run there, so the claim that the
  misses term scales with his visit budget (`19`) is not re-tested with the budget removed. *(2026-11-19: `29` §5 runs his tree and our v2 on a
  128 GiB / 32 vCPU guest, where his visit budget of 64 gigablocks can bind for the first time; the index arms still have not run
  at scale.)*
* **His pass unchanged.** `relgate` runs `nonmovable_release_excess()` as written (skips the target, at most 32 blocks per pass);
  a pass that also drains the target would be a different mechanism and was not tried. Strict refusal fails the request in the
  zone, as our patch 9 does; a refusal that redirects (TODO) was not tried on either tree.
* **The raw traces of the pilot runs** (`extfrag.raw.gz`, 217–537 MB for the batch D runs, `gigaidxpilotcap/run1` and
  `gigapilotcap/run3`) are not committed; the claim-order histograms and first-open times derived from them are in §4.

## 7. Reproduce

```bash
cd /raid/ziy/src/linux-giga && git checkout giga-index            # or: git am ~/workspace1/repos/MM-specs/experiments/quick-suite/kernels/gigablock-index/*.patch on gigablock-v7.3
cp /raid/ziy/build/linux-giga/.config /raid/ziy/build/linux-gigaidx/.config
KSRC=/raid/ziy/src/linux-giga KBUILD=/raid/ziy/build/linux-gigaidx ~/workspace1/qemu-img/build-kernel.sh   # -> /raid/ziy/build/linux-gigaidx/arch/arm64/boot/Image
cd ~/workspace1/repos/MM-specs/experiments/quick-suite
nohup ./host/gigaidx_driver.sh > results/logs/gigaidx-driver.log 2>&1 &    # batches A–D, each waits for host room
./host/gigaidx_tables.sh                                                   # -> findings/17-gigablock-index-tables.md
sg kvm -c './host/gigaidx_index_check.sh'                                  # one gigaidx guest, 20 back-to-back index / pagetypeinfo pairs -> results/gigaidx-index-check/summary.md
python3 -I host/claim_regions.py results gigaidxagecap/run1               # non-movable claims per region from the extfrag trace (slow)
```
