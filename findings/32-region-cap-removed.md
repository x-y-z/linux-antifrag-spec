# 32 — The region cap removed: the steering tables sized by the zone (steer-rd patch 19), and production form v2 at 128 GiB next to Rik van Riel's tree

Date: 2026-12-08, results 2026-12-09. Two host batches: C19 (four 8 GiB guests, 17:16 → 20:35 UTC) and G19 (two 128 GiB / 32 vCPU
guests, the whole host, 22:07 → 01:33 UTC). Tables: `32-region-cap-removed-tables.md` (`host/cap32_tables.sh`).
Kernel: `kernels/steer-rd/0019-*.patch` on the production form v2 tip (patches 1–12 + 15), branch `steer-rd19`, commit
`8b5474f02cb2`, build stem `steer19` (`kernels/steer-rd/SERIES.md`). Closes the `TODO.md` item of 2026-11-19 (`29` §5.4).

## 1. The question

The study's object is a bounded anti-fragmentation mechanism for the page allocator (`AGENTS.md`): a contract between the allocator
and the placement policy, and the proved bound tainted ≤ boot + ⌈peak/r⌉ + misses + breaches. The 1 GiB region is the unit of
measurement. The bound has no N (regions per zone) in it — and `29` §5.4 found that the kernel which enforces it did: the series
sized four per-region arrays in `struct zone` by `STEER_MAX_REGIONS` = 64 and set `steer_nregions = 0` for a larger zone, so on the
128 GiB guest (`ZONE_NORMAL`, 125 regions) production form v2 ran with no index, reserve, watermark or refusal and the row measured
nothing about the form. Two questions:

1. Does removing the cap change anything where the cap did not bind (8 GiB: containment and cost against v2 in one batch)?
2. What does v2 do at 125 regions, against Rik van Riel's GigaBlocks tree in the same batch — regions opened, clean regions by
   page_owner, the two error terms, the requester's bill?

Lineage as everywhere: the freelist hygiene and `defrag_mode` are Johannes Weiner's; the region as the unit, fill-tainted-first and
the tree we compare against are Rik van Riel's; the inverted density invariant is Farach-Colton's; this study adds the contract and
its proof — and, here, a kernel that enforces the contract at any zone size.

## 2. Patch 19

`steer_nm`, `steer_free_pages`, `steer_free_blocks` and `steer_wm_region_next` become pointers allocated in
`init_currently_empty_zone()` exactly as `block_free` and the exact index `steer_free` already were (memblock at boot, an atomic slab
allocation on hot-add into an empty zone); `STEER_MAX_REGIONS` and the `steer_nregions = 0` branch are gone. Either all five
per-region tables exist or `steer_nregions` is 0 (a failed hot-add allocation), the state every user already tests. 2 files, +48 −15.

**Audit of the users.** `STEER_MAX_REGIONS` appeared only in `mmzone.h` and `mm_init.c`. Every region loop in `page_alloc.c` and
`compaction.c` is `for (r = 0; r < zone->steer_nregions; r++)` with an `int` index; there is no region bitmap, no `1UL << r`, no
on-stack per-region array. `steer_region_of()` returns −1 outside the zone's boot-time extent as before. Not covered by this patch
(they are not part of the form and still carry the cap): `steer-rd16` (patch 16's `steer_boot_nm[]`), `steer-evac17` (patch 17's
`steer_evac_rsv[]`, `steer_evac_epoch[]`), `steer-bpf` (its own copy of patches 1–10, and the hook context of `21` with five
`[STEER_MAX_REGIONS]` arrays, which is ABI) and `steer-hier` (`33`, on the `steer-rd` tip).

**How the cost scales with N.**

| path | when | cost in N |
|---|---|---|
| `steer_free_adjust()` (every free-list add / delete) | fast path, `zone->lock` held | O(1): one region's slots; one extra pointer load from `struct zone` |
| `steer_mov_pick()` head check, `steer_count_breach()`, `steer_account()` | every whole-block movable pick / label change | O(1) |
| `steer_choose_region()`, `steer_tainted_has()`, `steer_mov_pick()` below the reserve, `steer_mov_fallback_pick()` | non-movable fallback; movable pick whose head region is below r | O(N) under `zone->lock`: `steer_nm[]`, `steer_free_blocks[]` (4 bytes per region each) and one index slot per region (the higher-order probe of `steer_mov_pick`: up to N × remaining orders) |
| `steer_reserved_free()` in `__zone_watermark_unusable_free()`, `steer_avail_blocks()`, `steer_order_avail()` | every watermark check with the reserve on; lockless | O(N) reads of the same two arrays: 2 cache lines at N = 5, 16 at N = 125 |
| `steer_wm_pick_region()` | once per kcompactd watermark pass | O(N) under `zone->lock` |
| debugfs `steer` | on read | O(N × types × orders) |

Memory: 20 bytes per region for the four tables plus the index (N × `MIGRATE_TYPES` × `NR_PAGE_ORDERS` × 4 bytes ≈ 264 bytes per
region): 35 KiB for 125 regions. The index walks are linear; nothing is quadratic. The walk that is on a hot path is the watermark
term; if it ever shows up, the sum can be kept incrementally under `zone->lock` (it changes only when a tainted region's whole-block
count crosses r, or a region's taint goes 0 ↔ 1). §4 measures the whole at N = 125 and finds no requester-side cost.

**Smoke** (`results/smoke19/`): 8 GiB boots show `nregions 3` (DMA) / `5` (Normal) on both kernels with identical `nm_blocks` and the
same counter pattern after a short memory-full load (`mov_breach` 0, strict refusals, watermark passes, `index_check ok`); the
128 GiB boot shows `zone Normal … nregions 125`, `index_check ok` (30 M free pages matched), where v2 printed `nregions 0`.

## 3. 8 GiB: no regression (batch C19, v2 `steer10rd` against patch 19 `steer19`)

Four guests launched within a minute; another session's 8 GiB guests (up to six) joined the host during the batch, the same
load for both arms.

| run | regions opened (`claim_fresh`, forced): churn → end | regions label / page_owner, end | clean regions by page_owner | breaches ; walk misses | strict refusals (M) | THP fallback share, churn | pgsteal direct / kswapd (M) | allocation stalls, run | kswapd / kcompactd CPU s | compiles in the churn |
|---|---|---|---|---|---|---|---|---|---|---|
| v2, production mix 3 h (`steer10rd…/run3`) | 0 → 1 (1) | 4 / 3 | 5 of 8 | 0 ; 0 | 227.2 | 0.00 % | 0.2 / 12.3 | 505 | 1.3 / 182.3 | 140 823 |
| patch 19, production mix 3 h (`steer19…/run1`) | 0 → 1 (1) | 4 / 3 | 5 of 8 | 0 ; 0 | 220.2 | 0.00 % | 0.6 / 19.1 | 1 393 | 2.2 / 178.9 | 140 610 |
| v2, earlier batches (`run1`, `run2`; containment and range only) | 0 → 1 (1) | 4 / 3 | 5 of 8 | 0 ; 0 | 240.0, 210.8 | 0.01 %, 0.00 % | 0.6 / 17.8, 0.5 / 19.5 | 1 300, 1 207 | 2.2 / 184.3, 2.6 / 183.5 | 141 517, 127 456 |
| v2, memory-full pilot (`steer10rd…/run4`) | 0 → 1 (1) | 4 / 3 | 5 of 8 | 0 ; 0 | 168.1 | 1.78 % | 46.6 / 451.8 | 252 385 | 64.9 / 35.7 | 22 441 |
| patch 19, memory-full pilot (`steer19…/run1`) | 0 → 1 (1) | 4 / 3 | 5 of 8 | 0 ; 0 | 167.2 | 1.87 % | 47.8 / 433.0 | 264 099 | 67.7 / 37.1 | 22 627 |

Containment is identical in every column (one region opened beyond boot, by the storm, forced, on both; 5 clean regions; both error
terms 0; `index_check ok`). On cost the memory-full pilot pair agrees within 5 % everywhere. On the production mix the patch-19 guest
shows more stalls and kswapd reclaim than its same-batch v2 partner (1 393 against 505 stalls in 3 h; 19.1 M against 12.3 M pages)
but sits inside v2's own earlier runs (1 207–1 300; 17.8–19.5 M): it is the v2 partner of this batch that is low, and the work done
is the same (140.6 k against 140.8 k compiles). One pair, so this is "no regression visible", not an equivalence proof; the patch
changes no decision at N ≤ 64 and the counters that record decisions (picks, head clean / tainted, redirects, refusals) agree
to 3 % (`--pick` table).

## 4. 128 GiB: v2 with the zone covered, next to Rik van Riel's tree (batch G19)

Two guests, 128 GiB / 32 vCPU each, the whole host and nothing else on it (`host-start.txt` / `host-end.txt`), production mix
(3 h churn at ≈ 25 % headroom, then the capped storm), `guest/suite_big29.sh` as in `29` §5. `ZONE_NORMAL` has 125 regions, DMA 3.

| | Rik's tree (`gigaagecap-128g/run2`) | v2 + patch 19 (`steer19agecaprsv32wmstrictacct-128g/run1`) | for reference, batch G of `29`: his tree ; v2 with the cap (unsteered) |
|---|---|---|---|
| regions tainted at boot: label / page_owner | 5 / 6 | 9 / 6 (label: 2 DMA + 7 Normal, regions 122–128) | 5 / 6 ; 2 / 6 |
| **regions opened beyond boot**, churn → end | **51 → 51** (label view; 588 claims of a free block) | **1 → 1** (region 121; `claim_fresh` 4 → 5, forced, `fresh_reserve_ok` 1) | 50 → 50 ; `claim_fresh` 1 340 unforced, 57 regions with non-movable pages |
| regions tainted at the end: label / page_owner | 48 / 49 | 10 / 7 | 41 / 42 ; 2 / 58 |
| **clean regions by page_owner at the end**: all / `ZONE_NORMAL` | **79 / 77** of 128 / 125 | **121 / 119** of 128 / 125 | 86 / 84 ; 70 / 68 |
| error term 1 — **misses** (`walk_miss` ; `fresh_reserve_miss`) | not defined on his tree; his 4-walk budget hit 296 times, full sweeps 0 | **0 ; 0** | 292, 0 ; — |
| error term 2 — **breaches** (`mov_breach`) ; breach proxy (Movable-gfp pages in non-movable blocks), end | — ; 1 | **0** ; 0 | — ; 0 ; 0 |
| strict refusals ; guard refusals ; watermark denials ; kswapd wakes from refusals | — | 20 770 ; 17 769 ; 166 038 ; 1 095 | — |
| THP fault fallback share in the churn (fallback / allocated, k) | 0.000 % (0.1 / 44 367) | 0.000 % (0.1 / 44 281) | 0.000 % ; 0.001 % |
| allocation stalls, run (movable) | 453 | 528 | 598 ; 1 501 |
| pgsteal direct / kswapd in the churn (M pages) ; pgscan direct (M) | 0.02 / 0.14 ; 0.08 | 0.07 / 3.75 ; 0.11 | 0.03 / 0.39 ; 0.12 / 1.28 |
| direct compaction in the churn: stalls / success / fail (k) | 10.3 / 8.3 / 2.0 | 19.9 / 17.3 / 2.6 | 14.4 / 11.7 / 2.7 ; 13.9 / 10.7 / 3.1 |
| kswapd / kcompactd CPU s, run ; kcompactd share of the guest | 0.2 / 40.1 ; 0.012 % | 5.1 / 27.5 ; 0.008 % | 0.7 / 34.6 ; 0.6 / 58.0 |
| pages migrated, run (M) | 5.63 | 3.55 | 4.87 ; 6.43 |
| watermark passes ; whole blocks produced in tainted / clean regions | — | 132 ; 1 701 / 254 | — |
| churn work: compiles / cache passes / tree cycles | 185 154 / 2 077 / 295 | 183 993 / 2 064 / 299 | 184 378 / 2 082 / 298 ; 182 962 / 2 079 / 294 |
| THP probe p99 µs at the end | 63 | 64 | 61 ; 64 |
| 1 GiB at the end: hugetlb got of 62 ; three-pass probe ; failed candidates' stop classes | 62 ; 62 / 62 / 62 ; 2 454 compound non-LRU + 248 pinned, in 48 Normal regions | 62 ; 62 / 62 / 62 ; **none** | 62 ; 61–62 |
| content-free regions, before → after compaction | 69 → 73 | 73 → 110 | 72 → 79 ; 66 → 66 |
| memcg OOM kills in phase 4 (the capped page-cache churn, by design) | 1 | 5 | 1 ; 1 |

**4.1 Containment.** With the zone covered the form does at 125 regions what it does at 5 and at 61: **one region opened beyond
boot in the whole run**, in the first two minutes of the churn, by a forced claim that found r whole free blocks (`fresh_reserve_ok`
1) when the one boot-tainted region with room (122) had no buddy left for it; after that every one of the 293 non-movable claims of
the churn and all of the storm's went to regions 121 and 122 (`claim_tainted` 1 046 → 1 339, `claim_deferred` 3). Both error terms
are zero — no walk miss, no reserve miss, no breach — so the run instantiates the bound with misses = breaches = 0:
`ZONE_NORMAL` tainted = 8 = boot 7 + 1. Rik's tree in the same batch opens 51 regions, all in the first two minutes as in `29` §5
(50 there), and ends with 48 tainted by label and 49 by page_owner. Headline capability, **clean regions by page_owner: 121 of 128
against 79** (his run of `29`: 86; v2 with the cap: 70). The capped row of `29` is hereby replaced: 70 was the unsteered kernel.

**4.2 The boot term grows with the zone on this setup.** Seven `ZONE_NORMAL` regions are tainted at boot by label and six of them
(123–128) hold memblock-reserved pages in every pageblock (512 of 512, no whole free block: the `T` regions of the reserve table are
these, not regions a movable request drained) — the memmap and, with `page_owner=on`, the page_ext tables of a 128 GiB guest, which
memblock allocates top-down. At 8 GiB the same content fits in one region. This is `boot` in the bound, not an error term, and by
page_owner (which sees allocated pages, not reserved ones) 6 regions are non-clean at boot on both trees; but a production kernel
without `page_owner` would show a smaller boot term, and the suite's label view of his tree (5 at boot) does not count reserved
pages the same way. The comparison above therefore uses opened-beyond-boot and the page_owner clean count, not the label totals.

**4.3 Requester cost.** Within the batch the requester pays nothing visible on either tree: THP fault fallback 0.000 % on both
(≈ 100 fallbacks in 44 M THP allocations), 528 against 453 allocation stalls in three hours on 32 vCPUs, the THP probe's p99 64
against 63 µs, and the churn's work within 0.6 % (183 993 against 185 154 compiles). The form's own machinery is visible and
small: 20.8 k strict refusals and 166 k watermark denials turn into kswapd work (3.75 M pages reclaimed by kswapd against 0.14 M,
5.1 against 0.2 CPU s) and twice the direct-compaction stalls (19.9 k against 10.3 k, 87 % successful); kcompactd costs less than his
(27.5 against 40.1 CPU s, 0.008 % of the guest) and migrates fewer pages (3.55 M against 5.63 M). The O(N) walks of §2 are inside
these numbers at N = 125 and do not surface. Five memcg OOM kills against one in phase 4 are kills of `stress-ng-vm` workers inside
the 512 MiB-capped cgroup (`constraint=CONSTRAINT_MEMCG`), which that phase provokes by design on every kernel; the count varies with
timing and is not a global allocation failure (there is none in either dmesg).

**4.4 Capability at the end.** Both trees produce all 62 gigantic pages the probe asks for (128 GiB at ≈ 25 % headroom leaves room on
both), so the got / asked column does not separate them at this fill; the placement does. On v2 the three-pass probe has **no failed
candidate at all** and compaction raises the content-free regions from 73 to 110; on his tree 2 702 candidates fail on non-LRU
compound and pinned pages spread over 48 regions and compaction reaches 73. That is the bound's content: non-movable memory in 7 + 1
regions rather than 49.

## 5. Reading

* The gap `29` found was an implementation limit, not a limit of the contract: with patch 19 the kernel enforces the same rules on
  a zone of any size, and the 128 GiB run instantiates the theorem with both error terms zero, as the 8 GiB and 64 GiB runs did.
* What scales with the zone on Rik's tree is the first-seconds opening (4 → 15 → 50–51 regions at 8 → 61 → 125); on v2 it does not
  (1 → 0 → 1, `14` / `27` / here). This is the difference `16` and `29` attribute to his budgeted scan and missing reserve — the two error terms.
* Nothing in the model changes. `Refinement.lean` and the bound quantify over an arbitrary finite set of regions; no statement
  assumed a region count, so the Lean sources are untouched (`lake build` not affected).
* Production form v2 is unchanged in rules and sysctls. Patch 19 should be folded into the form for any machine above 64 GiB per
  zone; `AGENTS.md`'s description of the form (patches 1–12 + 15) is left for the owner to amend.

## 6. What is not covered

* One run per arm at 128 GiB and one pair at 8 GiB; cost differences of a few percent are not resolved.
* The memory-full pilot was not run at 128 GiB (the refusal path under pressure at N = 125 was exercised only by the production
  mix's 20.8 k refusals).
* Hot-add growing an initialised zone is still unsupported (tables keep their boot-time extent), as before the patch.
* The other branches still carry the cap (§2): `steer-rd16`, `steer-evac17`, `steer-bpf` (hook ABI), `steer-hier`.
* The watermark term's O(N) walk is unmeasured above 125 regions; the incremental form of §2 is the answer if it shows.

## 7. Reproduce

    git worktree add /raid/ziy/src/linux-steer-rd19 -b steer-rd19 steer-rd && cd /raid/ziy/src/linux-steer-rd19
    git am experiments/quick-suite/kernels/steer-rd/0019-*.patch
    KSRC=/raid/ziy/src/linux-steer-rd19 KBUILD=/raid/ziy/build/linux-steer19 qemu-img/build-kernel.sh   # .config from linux-steer10rd
    cd experiments/quick-suite
    ./host/rd26_batch.sh C19 steer10rdagecaprsv32wmstrictacct:3:2601:16200:steer10rd steer19agecaprsv32wmstrictacct:1:2602:16200:steer19 \
        steer10rdpilotcaprsv32wmstrictacct:4:2603:7200:steer10rd steer19pilotcaprsv32wmstrictacct:1:2604:7200:steer19
    ./host/big29_batch.sh G19 gigaagecap-128g:2:2491:21600:giga steer19agecaprsv32wmstrictacct-128g:1:2492:21600:steer19
    ./host/cap32_tables.sh
