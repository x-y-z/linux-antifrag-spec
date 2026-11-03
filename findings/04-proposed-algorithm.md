# A general anti-fragmentation algorithm for unmovable pages, with eBPF hooks

Status: design draft, 2026-10-29; §9 (added 2026-10-31) records what the prototype series built and tested of it. Formal counterpart: `specs/MMSpecs/MMSpecs/Proposal.lean`
(theorem `taint_bound_policy`) building on `Patchsets.lean` (`BinModel.taint_bound`,
`BinModel.base_can_scatter`, `SPB.taint_only_when_unavoidable`).

## 1. Problem statement

A 2 MB pageblock (or a 1 GB range) is usable for a huge page iff every frame in it
is free or migratable. One pinned page — slab, page table, skb, driver buffer —
disqualifies the whole range for as long as it lives (`FarachColton.Realloc.impure_persists`).
Compaction cannot help: for unmovable content the reallocation cost of the
Farach-Colton–Kuszmaul–Sheffield–Westover model is infinite, so **placement is the only lever**.

Measured consequences (van Riel, GigaBlocks cover letter, 2026-10-04): after 53 days
on a 765 GB node, 0 of 754 1 GB ranges were free of non-movable pageblocks; on a
253 GB host the same happened to 251 of 254 ranges in 9.2 hours. The v7.3 allocator
has no bound at all on how many ranges a given amount of unmovable memory can taint
(`BinModel.base_can_scatter`: n pages can taint n ranges).

## 2. What the formalisation tells us the algorithm must do

| requirement | why | formal handle |
|---|---|---|
| R1 Track *content*, not just the block label | the label is an intent; THP-capability is a fact about content | `SPB.ContentBits.Sound`, `SPB.clean_gigaCapable` |
| R2 Never let a non-movable allocation land in a block whose label stays MOVABLE | that is the pollution path (`__rmqueue_steal`, pcp batches, compaction capture) | `Linux.steal_can_pollute` (negative), `TypeFollowsContent.nonmovable_alloc_not_in_movable_block` (positive) |
| R3 Pack non-movable content: fill regions that are already tainted before touching a clean one | yields `tainted ≤ ⌈peak/K⌉` instead of `≤ min(n, regions)` | `BinModel.taint_bound` vs `base_can_scatter` |
| R4 Let callers with a cheap fallback fail instead of tainting | a taint outlives the request | `SPB.taint_only_when_unavoidable`, `Proposal.refuse_admissible` |
| R5 Keep usable capacity inside tainted regions high | the bound is in units of K = usable pages per tainted region; movable content inside tainted regions shrinks K | background evacuation worker (Patchsets Part C), Farach-Colton "rewrite in batches" rule |
| R6 Separate UNMOVABLE from RECLAIMABLE inside tainted regions | sticky unmovable pinholes cap reclaimable blocks at order-1 dust | patch 24/40 (`noncompatible_cross_type`) |
| R7 Keep the fast path lock-free and local | packing must not reintroduce `zone->lock` contention | Weiner per-cpu pageblock ownership, Phase-0 recovery |

## 3. The algorithm

Terminology: *block* = pageblock (2 MB); *region* = PUD-sized group of blocks (1 GB);
a region is *clean* if all its blocks hold only free or movable content, *tainted*
otherwise, *empty* if entirely free.

### 3.1 State (per zone)

* per block: migratetype label; content bits `has_unmovable`, `has_reclaimable`,
  `has_movable`; `all_free`; owner CPU (if a pcp owns the whole block).
* per region: counts of blocks by content class; fullness bucket (FULL/75/50/25/
  ALMOST_EMPTY, computed over non-movable blocks for tainted regions); list
  membership (`clean[bucket]`, `tainted[bucket]`, `empty`); per-region free
  areas so that `__rmqueue_smallest` can target a region without scanning the zone.
* per cpu: owned blocks, cached fragments, recovery list, remote-free llist.

### 3.2 Placement of non-movable requests (fast path)

```
alloc_nonmovable(order, mt, gfp):
  1. pcp of this CPU, list mt              (Weiner: owned blocks, recover fragments)
  2. region candidates := policy.pick_tainted(zone, order, mt, gfp)
       — admissible candidates: tainted regions with a free buddy ≥ order of type mt,
         or a block claimable without pollution (all-free block, or block where
         content already matches)
     if a candidate exists: take from it (whole block for pcp refill when possible)
  3. else if policy.may_open_region(gfp):   # false for NORETRY / atomic-shape callers
       region := policy.pick_fresh(zone)   # admissible: an *empty* region;
                                           # a clean-but-used region only after
                                           # reclaim+compaction were tried
       claim a whole block there, relabel it mt, set content bits
  4. else fail (caller's fallback runs)     # taint_only_when_unavoidable
  5. never: single-page steal from a MOVABLE block for mt ∉ {MOVABLE}
```

### 3.3 Placement of movable requests

Movable content never pins (`Linux.movable_alloc_preserves_thpCapable`), so it may go
anywhere; the policy packs it into the fullest *clean* region (preserving empty
regions for 1 GB) and may fall back to kernel-typed free lists (GigaBlocks design)
since it can be evacuated later.

### 3.4 Slow path and background work

* `kcompactd`/worker per tainted region: when a tainted region's free space drops
  below a threshold, evacuate movable content *out of* it (keeps K high, R5);
  conversely evacuate non-movable-free blocks' movable remainder when a block was
  claimed for non-movable use (van Riel Oct-2026 "next series").
* `defrag_mode`-style slowpath for non-movable requests: direct reclaim/compaction
  at `pageblock_order` to *produce a block inside a tainted region*, not anywhere
  (Weiner reclaim-storm fix, generalised to regions).
* Regions become clean again only when their last non-movable page is freed and
  the block is fully free (content bits cleared), matching the bin model's `free`.

### 3.5 Frees

* Route to the owning CPU's pcp (ownership), merge locally; on drain, re-read the
  block label (hygiene) — unchanged from v7.3/Weiner.
* When buddy merging reconstitutes a full block, clear content bits and update the
  region's counters; when it reconstitutes a full region, move it to `empty`.

## 4. The eBPF hook surface

A `struct_ops`-style policy object with four callbacks, each **restricted to
admissible candidates** supplied by the kernel (the policy orders/filters, it cannot
invent):

| hook | input | output | typical use |
|---|---|---|---|
| `pick_tainted(zone, order, mt, gfp, cands[])` | list of admissible tainted regions with capacity, their fullness, NUMA node | index or `-1` | prefer fullest; prefer the region that already holds the caller's cgroup/slab cache; lifetime-class clustering (TAO "Tetris") |
| `pick_fresh(zone, gfp, cands[])` | empty regions (and, after reclaim, clean regions) | index or `-1` | choose by NUMA distance, by hotplug boundary, keep a reserve of empty regions |
| `may_open_region(gfp, caller)` | gfp shape, caller id, pressure signals | bool | refuse for NORETRY/atomic; allow for `__GFP_NOFAIL`; workload-specific budgets ("at most N tainted regions") |
| `evacuate_priority(region)` | region stats | priority | drive the background worker |

**Why the theorem survives the hooks.** `Proposal.Admissible` is exactly "pick a
tainted-with-space region when one exists, otherwise only an empty one, or refuse";
`Proposal.taint_bound_policy` shows every such policy keeps
`tainted ≤ ⌈peak_nonmovable / K⌉`, and `admissible_choice` shows admissibility is
closed under arbitrary tie-breaking. The kernel enforces admissibility by only
passing admissible candidates to the hook and ignoring out-of-range answers. Hooks
cannot cause unbounded taint; they can only trade *which* regions are tainted and
*when* a request fails.

**What the kernel owes the theorem (added 2026-10-30, `10-model-gaps.md`).** The candidate
list `cands[]` of `pick_tainted` must be *complete* for "exists a tainted region with a free
buddy of the requested order" (`ModelGaps.Sampled.Complete`); a bounded sample of a free
list is only sound, and with it the provable bound degrades to
tainted ≤ boot + ⌈peak/K⌉ + misses (`taint_bound_misses`), which the aging run exhausted
in its first three seconds. A per-region index of free buddies meets the obligation
(`indexOracle_exact`; `steer-oct2026` patch 4). And K is the capacity *reserved* for
non-movable content: without the movable-side rule R5 one movable page can fill the only
tainted region and force a fresh open even with an exact candidate list
(`MovableSide.movable_bound_fails`); with a reserve of `r` slots per tainted region the
bound is tainted ≤ boot + ⌈peak/r⌉ (`taint_bound_reserve`), and with both a sampled pick
and the reserve, boot + ⌈peak/r⌉ + misses (`Combined.taint_bound_reserve_sampled`). The
§3.3 wording "keep movable allocations out of tainted regions *while a clean region has
room*" is `Rules.escape`: it keeps the bound only up to one extra region per tainted region
whose free space a movable allocation pushed below `r`, which can happen only once live
movable content reaches (regions − tainted)·K (`taint_bound_escape`, `escape_bound_fails`,
`clean_full_movable_demand`; `10-model-gaps.md` §3b lists what `vm.steer_reserve` must enforce).

## 5. What the bound does and does not say

* `K` is the usable non-movable capacity of a tainted region. If movable pages are
  left inside tainted regions, K shrinks and the bound loosens — hence R5 and the
  evacuation worker are part of the algorithm, not an optimisation.
* `peak` is the historical peak of simultaneously live non-movable pages; a region
  tainted at the peak stays tainted until its last non-movable page dies (no
  migration). This is inherent (`impure_persists`); the only remedy is lifetime-aware
  placement (hook `pick_tainted`) so that short-lived and long-lived unmovable
  content do not share regions — the Farach-Colton aging lesson ("it's usage, not
  fullness": the *pattern* of allocations, not the amount, ages a layout).
* Zone-straddling blocks, CMA and MIGRATE_ISOLATE are outside the model.

## 6. Relationship to the existing patchsets

* The proposal is the superpageblock series with (i) the placement rule stated as a
  contract rather than a fixed heuristic, (ii) the pcp ownership layer as its fast
  path, (iii) van Riel's Oct-2026 "type follows content" fixes as the correctness
  baseline for blocks, and (iv) the hook surface for policy.
* Compared with `defrag_mode` alone: defrag_mode achieves R2 but not R3 (it does not
  choose *which* clean block to convert), hence no bound on tainted regions.

## 7. Why R3/R5 are not optional: the reviewers' objection, formalised

Johannes Weiner's objection to the October "convert any movable block" patch
("the next unmovable request might well claim another mostly movable block … a
flurry of short-lived unmovable allocations might explode the unmovable blocks")
and Dev Jain's ("lots of UNMOVABLE pageblocks with lots of movable allocations,
unable to be rescued") describe an allocator that satisfies R2 but not R3/R5. In
the bin model that allocator is `BaseStep` at block granularity: each claim event
may open a new block, so the number of non-movable blocks tracks the number of
*events*, not the live volume (`base_can_scatter`). The contract of §4 forbids it:
a claim may open a fresh block/region only when no tainted one has capacity, and
evacuation keeps that capacity available. That is the precise sense in which the
proposal answers the review thread rather than restating the patch.

## 8. Open items

1. Prove `TypeFollowsContent.nonmovable_alloc_not_in_movable_block` and
   `Linux.hygiene_invariant` in Lean (block-level correctness of R2).
2. Extend the bin model with movable content inside tainted regions and an
   evacuation step, to make K dynamic and bound it from below; model the
   block-granularity version to state the reviewers' scenario as a theorem.
   *Partly done 2026-10-30:* movable content, the R5 reserve and the evacuation step are
   in `ModelGaps.MovableSide`/`Combined` (`10-model-gaps.md` §3, §3b); the
   block-granularity version remains.
3. Model pcp ownership together with partly-used block conversion (research
   report §D.14: PCPBuddy pages merging under a stale list index after a
   HIGHATOMIC/isolation/October-style conversion).
4. Quantify `peak` under DCPerf-like workloads (see `05-experiments.md`) to turn the
   bound into an expected number of 1 GB ranges per machine size.

## 9. Status after the prototype series (added 2026-10-31)

The body above is the design draft of 2026-10-29 and is left as written; `15-synthesis.md` is
the account of what was built on v7.3 between 2026-10-29 and 10-31 and what it showed. Kernel
series: `steer-oct2026` patches 1–4, `steer-r5` patches 5–9, `steer-wm` patch 10, all exported
under `experiments/quick-suite/kernels/`. Per requirement of §2:

| req. | built as | tested in | status |
|---|---|---|---|
| R1 content tracking | label-based only: per-region count of non-movable-labelled blocks (`steer_nm`, patch 1), per-block free pages (patch 3), per-region free-buddy index by migratetype and order (`zone->steer_free`, patch 4), per-region whole-free-block count (patch 7); boot-reserved blocks counted once | 07, 12 (index page-exact at every read), 11, 14 | partial — labels, not content bits; blocks polluted by steals stay invisible to the policy (07 §4) |
| R2 no pollution | `nosteal` (bit 2, van Riel's patch 4/5); otherwise v7.3's rules unchanged — `ALLOC_NOFRAGMENT` is implied on the two-zone guest anyway | 06, 07; `TypeFollowsContent.nonmovable_alloc_not_in_movable_block` proved | available; not the limiting factor in any run |
| R3 pack regions | steered claim: most-tainted region with a buddy, else highest clean one — sampled (patches 1–2), then exact with deferral to lower orders and `claim_fresh_forced` (patch 4); within-region best-fit refill (`pack`, patch 3) | 07 (bound met with equality), 08 (sampled pick fails in the first second), 12 (exact pick: 0 misses, storm at boot + 1), 10 §2 (`Complete`) | **done** for the region choice; best-fit refill helps only on the full 3 GiB guest and doubles claims during churn |
| R4 refuse rather than taint | not implemented for non-movable requests (`Proposal.refuse_admissible` covers it); the strict reserve refuses *movable* requests instead (patch 9) | — | unbuilt on the non-movable side |
| R5 keep capacity in tainted regions | reserve of r whole free pageblocks per tainted region that movable allocations, pcp refills and compaction targets may not take (patches 5–8, escape form; patch 9, strict); the reserve as a per-zone high-order watermark kept by kcompactd compacting one region at a time, tainted first, with kswapd's balance test aware of it (patch 10) | 11 (only strict holds; whole blocks, not pages), 14 (strict + watermark = containment at the control's requester cost, ≈ 0.25 % of the guest in kcompactd; soft watermark alone breaches), 10 §3–3b (`Rules.reserve`, `Rules.escape`, obligations (i)–(iii)) | **done** as refusal + watermark; **evacuation of movable content out of tainted regions (§3.4) never prototyped** (`MStep.evacuate` proved safe, liveness open) |
| R6 unmovable vs reclaimable inside tainted regions | not built | — | unbuilt |
| R7 lock-free fast path | nothing added on the fast path: the index and counters are maintained under `zone->lock` in the free-list helpers; the strict reserve costs one buddy-order comparison per movable pick (11 §3.3) | 11, 14 (`walk_steps`, `index_check`) | not addressed; pcp ownership (Weiner) not integrated |
| §4 eBPF hook surface | not built; the policy is fixed C. It would receive the per-region index, taint and whole-free-block counts and r, must see a `Complete` candidate list (10 §2) and sit inside a kernel that enforces 10 §3b (i)–(iii) | — | unbuilt (15 §8 item 8) |

The theorem the kernel now instantiates is `ModelGaps.Combined.taint_bound_general`
(tainted ≤ boot + ⌈peak/r⌉ + misses + breaches); with the exact index the miss counters read 0
(`claim_fresh == claim_fresh_forced`, `walk_miss`) and with the strict reserve the breach counters read 0
(`mov_breach`, `fresh_reserve_miss`) in every run — measured per run, not enforced by construction: a walk
miss falls back to the list head and a fresh claim that finds no clean region with r free blocks still
opens one (R4 unbuilt; 15 §3, corrected 2026-11-03) — and the measured region count is boot + 1 in every
aged run of both mixes (15 §5). What §5 of this note says about K is sharpened by 10 §3 and 11 §5.2: K is the
capacity *reserved* for non-movable content, in whole free pageblocks. The production form and its
sysctls are in 14 §5.1 and 15 §6.
