# 31 — Evacuation's scanner and gate driven by the index, and a liveness statement for `MStep.evacuate` (steer-wm patch 17, `Liveness.lean`)

Date: 2026-11-18, results 2026-11-19 (batch R3, 15:11–18:29). One host batch of four 8 GiB guests on the production mix. Tables: `31-evacuation-opens-tables.md`.
Kernel: `kernels/steer-evac/` = `steer-wm` patches 1–14 + patch 15 cherry-picked onto the patch-14 tip + patch 17, build stem `steer17`
(`kernels/steer-evac/SERIES.md`). Lean: `specs/MMSpecs/MMSpecs/Liveness.lean`. Two open items of `TODO.md` (2026-11-18): the scanner and
gate of `23` §3.5 and §5, and the liveness statement of `23` §5–§6.

## 1. The question

The study's object is a bounded anti-fragmentation mechanism for the page allocator (`AGENTS.md`): a contract between the allocator and
the placement policy, and the proved bound tainted ≤ boot + ⌈peak/r⌉ + misses + breaches (`10`, `15` §3, `20`). Evacuation — the
background worker of `04` §3.4, Rik van Riel's GigaBlocks worker under this study's contract — is the step `MStep.evacuate` of
`ModelGaps.lean`: it moves a movable page out of a tainted region into a clean region with room. The model proves it *safe* (it keeps
`ReserveInv` and `GInv`, so it cannot break the bound, and it changes no tainted count); `23` built it as kernel patch 14 and measured
it: it keeps a tainted region's Movable-labelled blocks wholly free at the quiet points and packs 50 more blocks of the storm into the
region, at +35 % kcompactd CPU and without changing the region count (boot + 1 on both mixes). It is not part of production form v2;
`vm.steer_evacuate` defaults to 0. `23` left three things open, which this note takes up:

1. **The scanner's cost** (`23` §3.5): every sweep walked the source region's 512 blocks — 6 778 sweeps, 1.67 G pfns scanned on the
   migrate side for 15.3 M pages moved, ≈ 90 per page — and the budget went to the non-movable-labelled blocks' slab pages, which
   the scanner steps through one pfn at a time. Patch 3's per-block free counts and the labels already say which blocks can hold
   movable content the pass may move.
2. **The gate's blind spot** (`23` §5): the movable estimate counts the used pages of the region's Movable- and CMA-labelled blocks
   only; movable pages that order-0 fallbacks placed inside non-movable-labelled blocks are invisible to it — and at the end of
   every run that is *all* of the tainted region's movable residue (1.8 k pages at the quiet point, 25–30 k after phase 4). Harmless
   for the bound; decisive for the question `23` §5 left: **can a tainted region's movable content be removed, or does a class of
   pages stay behind whatever the worker does?**
3. **Liveness in the model** (`23` §5–§6): `MStep.evacuate` was proved safe, not live. What was asked for is a `Live` predicate —
   progress under the gate's preconditions (a source with movable content, a clean target with room) in bounded sweeps unless pinned
   — the theorem that the step makes progress under it, with the pinned pages as an explicit hypothesis, and, in the kernel, a record
   of *which* pages never move, by class (the page_owner migration trace of `13`, or a resistance record as Rik's worker keeps).

What came from where: the worker is Rik's (GigaBlocks' evacuation, `16` §5); the gate, the split guard and the strict target rule
are this study's contract (`10` §3b, `23` §1.4); the per-block index the scanner now uses is patch 3's (R3 packing, `07`); the
"some migration per update is unavoidable" reading that makes a budgeted worker the right form is Farach-Colton's reallocation
bound (`03`). What this note adds is the index-driven walk, the residue term of the gate, the failure census by class, and the
liveness theorems.

## 2. What was built (patch 17), and the Lean file

### 2.1 Patch 17: `vm.steer_evac_index`

One sysctl (default 0 = patch 14 as `23` ran it), so that the same binary runs both forms:

* **Scanner.** In `isolate_migratepages()` an evacuation sweep enters a block of the source region only if the index says it can hold
  movable content the pass may move: never a block that is wholly free by `block_free[]`; a Movable- or CMA-labelled block that is
  not; a non-movable-labelled block only if it has a *recorded residue* (below) or the sweep is a **deep** one. Every 4th sweep of a
  region (`STEER_EVAC_DEEP_EVERY`, read from the region's sweep epoch) is deep: it walks the non-movable-labelled blocks too.
* **The residue record and the gate.** While the scanner is in a block it counts the LRU folios it meets (the test the kernel already
  makes before isolating; pinned pages of class A — a per-CPU LRU batch's reference, no `PG_lru` — are not LRU and are not counted);
  when the block was scanned from its first pfn the count is written to `zone->steer_evac_seen[]` (one `unsigned short` per
  pageblock). The region's movable estimate (`steer_region_mov_est()`, the gate and the pick) adds that record over its non-movable-
  labelled blocks, so the residue counts once a deep sweep has seen it, the worker returns for it on every sweep (a block with a
  record is always walked), and the record decays as the pages move (the walk re-counts). Debugfs: `mixed_pages:` per region on the
  `evac:` line.
* **Failures by class.** At the point where `compact_zone()` puts back the folios a migration round could not move, an evacuation pass
  counts them by the classes of `13` §4: a `pageblock_order` folio (`evac_fail_thp`), anonymous (`evac_fail_anon`), file-backed with
  buffers attached (`PG_private`: the journal-held metadata pages of class B, `evac_fail_filepriv`), other file-backed
  (`evac_fail_file`), neither (non-LRU movable-ops pages, `evac_fail_other`). Per attempt, not per distinct page: a page that resists
  every round is counted every round, which is what a resistance record is for; with the per-block marks of patch 14 (a block whose
  round moved nothing is skipped for 4 sweeps) a resisting page is retried at most once per 4 sweeps.
* **The walk, counted.** `evac_blocks_walked`, `evac_blocks_skipped_free`, `evac_blocks_skipped_nm`, `evac_deep_sweeps`.

Everything else of patch 14 — the inverted scanner pair, the split guard, the target rule, the clean-first pick, the budgets — is as
`23` §1 describes it. Patch 15 is underneath (the accounting on in every arm: the arms are v2 ± evacuation), cherry-picked onto the
patch-14 tip with three both-added conflicts resolved (`kernels/steer-evac/SERIES.md`).

### 2.2 `Liveness.lean`

`specs/MMSpecs/MMSpecs/Liveness.lean` (namespace `MMSpecs.ModelGaps.Liveness`, imported by `MMSpecs.lean`; `lake build` clean,
standard axioms — `propext`, `Classical.choice`, `Quot.sound` — no new `sorry`):

| name | statement |
|---|---|
| `EvacGate s i j` | the gate's preconditions as `MStep.evacuate` carries them: `0 < live i`, `0 < mov i`, `live j = 0`, `mov j < K` |
| `Live p s i j` | the liveness hypothesis with the pinned pages explicit: `i ≠ j`, `0 < live i`, `live j = 0`, `p < mov i` (the source holds more than its `p` pinned pages), `mov j + (mov i − p) ≤ K` (the target has room for all the rest); `Live.gate`: it implies `EvacGate` |
| `evacuate_progress` | under `Live`, `MStep R s (evacStep s i j)` is enabled, and the step lowers `mov i` by one, raises `mov j` by one, leaves `live` and `peak` as they were — for any rules `R` (the step needs no `R.mov`) |
| `evacuate_drains` | under `Live` there is a run of **exactly `mov i − p`** steps (`MStepsN`, `MSteps` with a length) to a state `s'` with `s'.mov i = p`, `s'.mov j = mov j + (mov i − p)`, `live`, `peak` and every other region unchanged |
| `evacuate_drains_reserveInv` | that run under `Rules.reserve r` keeps `ReserveInv r b` and the tainted count: liveness and the bound's safety compose |
| `evacuate_drains_gtrace` | the same run in §3's tagged relation: `GTrace F R obs π r s s' 0 0 0` — no miss, no breach, no fresh claim — under any free gate, rules, oracle and policy |
| `Sweeps`, `sweeps_le`, `sweeps_bounded` | a sweep is a run of steps that lowers `mov i` by at least one (a sweep that moves nothing is stuck and is not a sweep here); while at least the `p` pinned pages remain, at most `mov i − p` sweeps have moved anything — **progress in bounded sweeps unless pinned** |
| `evacuate_drains_sweep` | the drained run is itself one sweep |

The pinned pages `p` are a hypothesis, not a theorem: nothing in the model says which pages are pinned (`23` §1.6 called this the
fairness assumption the kernel's class structure supplies). What the kernel supplies for the other hypotheses: the source and target
of `steer_evac_pick()` (`0 < live i`, `live j = 0`), the gate's estimate as a lower bound on `mov i` — with patch 17's residue term it
is a lower bound on the *whole* region's movable content, which `23`'s estimate was not — and the target's room (a pageblock's worth,
under the split guard). The kernel's measure of `p` is §4's: the pages a round puts back, by class, and the census residue at the
quiet points.

## 3. Method

One batch (R3 of `host/f30_plan.sh`, `host/f30_batch.sh`, guest script `guest/suite_wm30.sh` with `suite_wm23.sh`'s census), the 3 h
production mix then the capped storm and the suite, four 8 GiB guests on the same `steer17` binary:

| arm | sysctls | role |
|---|---|---|
| `steer17agecaprsv32wmstrictacct` | v2 (65545, r 32, wm 32, strict, accounting on) | production form v2 |
| `steer17agecaprsv32wmstrictacctevac` | v2 + `vm.steer_evacuate = 8` | v2 + evacuation as `23` ran it |
| `steer17agecaprsv32wmstrictacctevacevidx` | v2 + `vm.steer_evacuate = 8` + `vm.steer_evac_index = 1` | v2 + evacuation with the index scanner and gate |
| `steer17agecaprsv32wmstrict` | the first form (accounting off, evacuation off) | `23`'s control |

The gate threshold stays at 8 pageblocks' worth (4 096 pages) in both evacuation arms so that the scanner comparison is like for like;
§4 says what that means for the residue below it. Measured: pfns scanned per page moved (`evac_migrate_scanned / evac_migrated`),
sweeps and stuck sweeps, blocks walked and skipped, pages moved and put back by class, the gate's `mov_blocks` and `mixed_pages`
of the tainted `ZONE_NORMAL` region over the sampler, the census residue of that region by class (THP / anon / file with buffers /
file) at the quiet points and at the end, and the usual containment (`claim_fresh`, regions by label and page_owner, clean regions,
breaches) and cost (strict refusals, THP fallback, reclaim, stalls, kcompactd CPU). Tables: `host/f30_table.py --evac` and
`--series`, `host/evac_table.py`, `host/wm_table.py --cost`. Cost figures compare within the batch only.

## 4. Results (batch R3, four 8 GiB guests, 2026-11-19)

### 4.1 Containment is the same in all four arms — the worker neither helps nor costs the bound

| arm | `claim_fresh` churn → end | regions label / page_owner, after churn → end | clean regions (page_owner), end | breaches ; `nm_walk_refused` | strict refusals, end (M) | whole free blocks of the tainted `ZONE_NORMAL` region at the quiet point (pA-aged) | the same at the last churn sample |
|---|---|---|---|---|---|---|---|
| v2 | 0 → 1 | 3 / 2 → 4 / 3 | 5 | 0 ; 0 | 205 | 164 | `33t[132]` |
| v2 + evacuation (`23`) | 0 → 1 | 3 / 2 → 4 / 3 | 5 | 0 ; 0 | 211 | 204 | `32T[139]` |
| v2 + evacuation + index | 0 → 1 | 3 / 2 → 4 / 3 | 5 | 0 ; 0 | 203 | 201 | `32T[220]` |
| first form | 0 → 1 | 3 / 2 → 4 / 3 | 5 | 0 ; 0 | 217 | 154 | `34t[99]` |

As in `23`: no region opened in the 3 h churn in any arm, one at the storm (region 7, the bound's ⌈peak/r⌉ term paid once), 5 clean
regions and 0 breaches everywhere, the 1 GiB probe 1 / 3 in all four. Evacuation keeps 40 more whole free blocks in the tainted
Normal region at the quiet point (201–204 against 154–164; `23` had 211 against 161) and changes nothing the bound counts. The
tainted Normal region of this guest is the boot region (42 552 reserved pages and 60–66 k other non-movable pages at every census).

### 4.2 Item 3a, the scanner: a third of the pfns per page moved, the same CPU

| arm | pfns scanned (migrate side) churn (M) | pages moved churn (M) | **pfns per page moved** | passes ; sweeps (stuck) ; deep sweeps | block visits (k): walked / skipped wholly free / skipped non-movable-labelled | blocks freed (inventory) ; target split ; no target | kcompactd CPU s churn (v2 181.4, first form 197.1) ; µs per page moved ; µs per page moved above v2 |
|---|---|---|---|---|---|---|---|
| v2 + evacuation (`23`) | 1 357.0 | 14.90 | **91.0** | 14 915 ; 6 438 (773 = 12 %) ; — | not counted on that path | 33 261 ; 6 719 ; 627 | 253.9 ; 17.0 ; 4.9 |
| v2 + evacuation + index | 472.5 | 15.08 | **31.3** | 14 344 ; 6 337 (766 = 12 %) ; 1 586 (25 %) | 2 953 = 1 549 (52 %) / 787 (27 %) / 617 (21 %) | 33 650 ; 7 127 ; 550 | 254.3 ; 16.9 ; 4.8 |

The index-driven walk skips 48 % of the block visits — 27 % wholly free by `block_free[]`, 21 % non-movable-labelled without a
recorded residue on a non-deep sweep — and scans 0.35× the pfns for 1.2 % more pages moved and 1.2 % more blocks of inventory
(the deep sweeps are the expected quarter). Sweeps, stuck sweeps (12 % in both arms; `23` saw 11 %), passes, resistance marks
(91 k against 98 k) and target events are the same worker. **kcompactd CPU does not move**: 253.9 against 254.3 s in the batch, 17 µs
per page moved in both, 4.8–4.9 µs per page moved above v2's watermark passes. So `23` §3.5's "budget went to the slab pages" was a
pfn count, not a CPU cost: 884 M fewer pfn visits with no measurable CPU change puts the scanner's step through a non-movable-labelled
block below the batch's resolution (< 1 s of 254); the compaction scanner already steps over a compound slab folio at a time. The
worker's cost is migration, ≈ 15 M pages per 3 h on this mix at 4.9 µs each above v2 (`23`: +35 %, here +40 %). The fix is right —
it is what the index is for, and it is the walk the eBPF `pick_compact` hook (`21`) would be handed — but the item's premise that
the walk was the cost was wrong.

### 4.3 Item 3b, the gate: the residue is counted; it sits under the threshold; what it is

The tainted Normal region's movable content at the quiet point after the churn (pA-aged), census by class and the gate's view:

| arm | census movable pages = THP / anon / file | gate: `mov_blocks` (Movable-labelled blocks' used pages, in blocks) ; `mixed_pages` (the residue record) | the gate's estimate against its threshold (8 blocks = 4 096 pages) |
|---|---|---|---|
| v2 | 12 575 = 76 / 5 223 / 7 276 | 18 ; — | (off) |
| first form | 15 452 = 132 / 5 967 / 9 353 | 22 ; — | (off) |
| v2 + evacuation (`23`) | 1 815 = 0 / 88 / 1 727 | 0 ; (1 013 recorded, not used) | 0 blocks: the gate sees nothing |
| v2 + evacuation + index | 1 780 = 0 / 12 / 1 768 | 2 ; 1 161 | 2 blocks + 1 161 pages ≈ 2.3 blocks < 8: the gate sees 65 % of it and, correctly, does not fire |

And at the end of the run (p5-after-compact, after the storm and the cache fill), the two tainted Normal regions:

| arm | boot region: movable = THP / anon / file ; non-movable other | region 7 (opened at the storm): movable = THP / anon / file ; non-movable other | `mixed_pages` at the end (boot region, region 7) |
|---|---|---|---|
| v2 | 46 608 = 2 206 / 5 653 / 38 749 ; 75 208 | 24 114 = 2 074 / 3 137 / 18 903 ; 5 490 | — |
| first form | 54 640 = 1 546 / 5 563 / 47 531 ; 96 159 | 16 066 = 1 452 / 2 430 / 12 184 ; 15 570 | — |
| v2 + evacuation (`23`) | 29 746 = 104 / 930 / 28 712 ; 68 866 | 2 101 = 208 / 1 893 / 0 ; 2 750 | 51 593 (stale: written by the last phase-4 walk, never consumed), — |
| v2 + evacuation + index | 24 206 = 0 / 0 / 24 206 ; 66 765 | **101** = 16 / 42 / 43 ; 346 | 3 490, 3 643 |

Three readings:

* **The blind spot is closed.** `23`'s gate counted 0 for a region holding 1.8 k movable pages; the index gate counts 1 161 of 1 780
  (the rest sit in blocks whose walk the pass budget cut short — the record is written only for a block scanned from its first
  pfn — or were not on an LRU when walked). The estimate is now a lower bound on the *whole* region's movable content, which is the
  hypothesis `Live` needs from the kernel (§2.2) and which `23`'s estimate did not give.
* **The residue under the threshold is file pages, and the gate is right not to chase it.** At the quiet point both evacuation arms
  leave 1.8 k pages (0.7 % of the region), 95–99 % file-backed, 0 THP; v2 and the first form leave 12.6–15.5 k with THP and anon in
  them. After the cache fill the index arm's boot region holds 24 k pages that are *all* file and no THP or anon at all (v2: 2.2 k THP,
  5.7 k anon), and region 7 — the region the storm opened — is down to **101 movable pages** (v2: 24 k): the worker emptied it of
  movable content. The census cannot tell a file page with buffers from plain page cache (kpageflags' PRIVATE bit reads 0 on this
  kernel, `TODO.md`); the kernel-side put-back counter of §4.4 can.
* **The `mixed_pages` record late in the run undercounts** (3 490 against a census of 24 206) because it is refreshed only when the
  worker walks, and after the churn the index arm's worker made 450 more passes and then met its resistance marks (`resist_blocks` 69)
  and the gate's backoff; the record is the gate's input, not a census, and it errs on the side of not firing. The non-index arm's
  51 593 is the same record written by its last walk in the middle of the cache fill and never read.

### 4.4 Item 4's kernel half: which pages a migration round puts back, by class

`evac_fail_*` counts the folios an evacuation round could not move, per attempt (a page that resists every round is counted every
round, at most once per 4 sweeps through patch 14's per-block marks):

| arm | put back, churn (k) ; share of isolated | THP (`pageblock_order` folio) | anon | **file with buffers** (`PG_private`: the jbd2-held class B of `13`) | file, plain | other (non-LRU movable ops) | put back, whole run (k): anon / file with buffers / file |
|---|---|---|---|---|---|---|---|
| v2 + evacuation (`23`) | 1 546.9 ; 9.4 % | 0 | 314.8 (20 %) | **1 135.4 (73 %)** | 96.8 (6 %) | 0 | 320.4 / 1 154.1 / 97.0 |
| v2 + evacuation + index | 1 540.4 ; 9.3 % | 0 | 261.0 (17 %) | **1 198.0 (78 %)** | 81.4 (5 %) | 0 | 267.1 / 1 704.3 / 82.3 |

* **THP never resists**: 0 put-backs in 15 M moves per arm, and 0 THP left in the index arm's tainted regions at the end. `23` §5's
  "THP moves when a clean whole block exists" holds with no exception on this mix; the split guard and the clean-first pick supply
  the block.
* **Three quarters of what resists is file pages with buffer heads attached** — ext4 metadata under a running jbd2 transaction, the
  class B that `13` §4 found pinned in the residue probe and that `09` could not remove from userspace. They are per-attempt counts:
  the class B pages are pinned for the life of a transaction (seconds), not for the run, and the quiet-point census (95–99 % file,
  which may include them, since the census cannot see the buffers) shows no class holding tens of thousands of pages over the long
  term. The index arm's run total is 550 k higher than its churn total in this class alone: the phase-4 cache fill is a stream of
  metadata writes, and the worker walked 450 passes into it.
* **Anon is a fifth** (261–315 k put-backs): pages in a per-CPU LRU batch, under writeback or locked at the moment of the round; none of
  it survives the run in the index arm (0 anon in both tainted regions at the end).
* **Nothing non-LRU-movable (balloon, zsmalloc, z3fold) is in this mix**; `other` stays 0.

For the liveness statement this is the kernel's measure of `p`: on this mix the pinned set at any moment is ≈ 190 pages per sweep
(1.5 M put-backs over 6.3 k sweeps), it is a transient set (class B and anon in flight), and no class of page stays behind for the run
except plain page cache under the gate's threshold. A per-page record of *distinct* resisting pages (the page_owner migration trace of
`13`) was not added: the per-attempt census by class answers the item's question — which class never moves: none for the run; which
class resists a round: file-with-buffers, then anon — and the distinct count would cost a trace buffer on every migration failure for
a number this note can bound from above by the class counts.

### 4.5 The rest of the bill (same batch, whole run)

| arm | THP fault fallback / alloc | pgsteal kswapd / direct (M) | allocstall | compact stall / success / fail (k) | kswapd / kcompactd CPU s | kcompactd wakes |
|---|---|---|---|---|---|---|
| v2 | 0.2 k / 4 638 k (0.00 %) | 15.0 / 1.3 | 908 | 15.9 / 14.4 / 1.5 | 1.9 / 181.5 | 1 082 |
| v2 + evacuation (`23`) | 0.2 k / 4 679 k (0.00 %) | 11.9 / 1.3 | 762 | 13.3 / 11.9 / 1.3 | 1.4 / 254.8 | 1 037 |
| v2 + evacuation + index | 0.2 k / 4 693 k (0.00 %) | 16.1 / 1.4 | 1 101 | 16.7 / 14.7 / 2.0 | 2.2 / 262.6 | 1 106 |
| first form | 2.0 k / 4 616 k (0.04 %) | 3.5 / 1.8 | 3 617 | 17.8 / 13.7 / 4.1 | 0.5 / 197.1 | 84 |

The production mix has no THP pressure to speak of (`27` §4: v2's accounting moved the reclaim from the requester to kswapd — 15 M
kswapd pages against the first form's 3.5 M, stalls 908 against 3 617 — and that is what all three v2 arms show). Evacuation adds
≈ 73 s of kcompactd per 3 h (1.40×) in both forms and nothing else outside the run-to-run spread; the index form's slightly higher
reclaim and stalls (16.1 M, 1 101) against the `23` form (11.9 M, 762) are within the spread `28` measured for v2 itself.

## 5. Can a tainted region be made clean?

The question `23` §5 left, answered in two parts:

1. **Its movable content can be removed.** With the index scanner and gate the worker took the storm-opened region 7 down to 101
   movable pages (0.04 % of the region) by the end of the run and the boot region to 1.8 k at the quiet point (0.7 %), all file
   pages, under the gate's threshold where the gate, by design, lets them be. Lowering the threshold to one block would send the
   worker after the last 1.8 k; §4.4 says they would move (they are not a resisting class over the run) at the price of a worker that
   never rests on a region with any page cache in it. No page class stays behind for the run: THP 0, anon 0 at the end of the index
   arm, the class B pages transient.
2. **Its label cannot be cleared, and that is not the worker's job.** What keeps region 7 tainted at the end is 346 non-movable pages
   (the storm's slab and page tables that outlived it), and what keeps the boot region tainted is its 42.5 k reserved and 60–66 k
   other non-movable pages. Evacuation is the movable side of the contract (`10` §3b: it never touches non-movable content and never
   opens a clean region); turning a region whose non-movable content has died back into a clean one is the relabel gate of `25`
   §6.2, which is open and is the non-movable side's step. Until it exists the right statement is the one the bound makes: a
   tainted region stays tainted; evacuation keeps its *movable* content near zero so that its whole free blocks (201–204 against
   154–164 at the quiet point) serve the non-movable side instead of a fresh region.

So the two fixes make evacuation's gate truthful and its scanner proportionate, and together with §4.4 they turn `23` §5's "a class of
pages may stay behind" into "none does on this mix, and the gate now knows what is there". They do not change the recommendation of
`23`: evacuation stays off in production form v2 (boot + 1 with or without it on both mixes, +40 % kcompactd CPU for 40 whole free
blocks the bound does not need). If it is ever turned on, it should be with `vm.steer_evac_index = 1`.

## 6. The Lean side, closed

`Liveness.lean` (§2.2) states and proves what the item asked: `Live p s i j` — the gate's preconditions with the pinned pages `p` as
an explicit hypothesis — implies that `MStep.evacuate` is enabled and makes progress (`evacuate_progress`), that exactly `mov i − p`
steps drain the source to its pinned pages (`evacuate_drains`), that the run keeps `ReserveInv` and the tainted count under
`Rules.reserve` (`evacuate_drains_reserveInv`) and is a tagged trace with no miss, breach or fresh claim (`evacuate_drains_gtrace`),
and that at most `mov i − p` sweeps move anything while the pinned pages remain (`sweeps_bounded`): progress in bounded sweeps
unless pinned. `lake build` clean, `#print axioms` standard, no new `sorry`. The kernel supplies the hypotheses as §2.2 lists them,
with one of them — the estimate as a lower bound on `mov i` — made true by patch 17's residue term (§4.3), and measures `p` as §4.4's
per-attempt put-backs by class (transient on this mix).

## 7. What came from where, and what closes

Rik van Riel's GigaBlocks supplied the worker and the idea of a resistance record; Johannes Weiner's `defrag_mode` work the
kcompactd-driven, budgeted shape of it; Farach-Colton's reallocation bound the reason a budgeted worker rather than avoidance is the
right form (`03`). This study's contract (`10` §3b) is what the worker runs under, its exact per-region index (patch 3) is what now
drives the scanner and the gate, and the liveness theorems are its proof that the movable side's step is live under stated
hypotheses, composable with the bound's safety. **Items 3 and 4 of `TODO.md` close**: the scanner walks only what the index says can
hold movable content (0.35× the pfns; the CPU was never there), the gate counts the residue inside non-movable-labelled blocks (a
lower bound on the region's movable content, as `Live` needs), the put-backs are classed (file-with-buffers 73–78 %, anon 17–20 %,
plain file 5–6 %, THP and non-LRU 0), and `Liveness.lean` builds. Filed, not opened here: a *distinct*-page resistance record (not
needed to answer the class question), and the relabel path for a region whose non-movable content died (`25` §6.2, already in
`TODO.md`), which is the only way a tainted region becomes clean.

Patch: `kernels/steer-evac/0017-*.patch` (recipe in `kernels/steer-evac/SERIES.md`); arms and tokens in `experiments/quick-suite/README.md`
(`evac`, `evidx`; kernel stem `steer17`); tables regenerated by `host/f30_tables.sh`.
