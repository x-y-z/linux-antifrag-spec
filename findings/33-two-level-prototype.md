# 33 — The hierarchical contract in the kernel: reserve profile, the pcp layer, a two-level prototype and its measurement

2026-12-08 (§5.5 added 2026-12-09). Closes the open items of `TODO.md` "From the hierarchical contract (`findings/25`)". Tables: `33-two-level-prototype-tables.md`.

**Goal of the study.** A formalized, specified and bounded anti-fragmentation mechanism for the Linux page allocator: an
explicit contract between the allocator and a replaceable placement policy, a proved bound on how far non-movable memory
spreads (tainted units ≤ boot + ⌈peak/r⌉ + misses + breaches, both error terms zero under the strict rules), and kernel
counters that refine the model. It is not a 1 GiB THP feature. The 1 GiB region is the unit the earlier findings measure
because it is the hardest contiguity case; `findings/25` stated the contract for a chain of unit sizes, and this finding
puts two of them in the kernel at once — the 2 MiB block that 2 MiB THP needs and the 1 GiB region — over a 64 KiB
pageblock, and measures both bounds in one run.

**Lineage.** From Johannes Weiner: freelist migratetype hygiene (the base invariant every level's label rests on),
`defrag_mode`, and the per-cpu pageblock buddy RFC whose problem §2 solves in the smallest way. From Rik van Riel:
type-follows-content and the whole-run relabelling rule (§3.2 is his rule applied to the chain a claim opens), the region
as the unit of accounting, fill-tainted-first. From Martin Farach-Colton: the inverted packed-memory-array density
invariant — a hierarchy of density thresholds, one per level, is the PMA's own structure, and §1 is the choice of those
thresholds. What this study adds: the contract per level, its bound as a theorem (`Hierarchy.lean`, `findings/25`), the
four Lean follow-ups of §7, and a kernel in which the per-level counters are the theorem's terms.

## 0. Summary

* **Reserve profile (§1), decided before the code: (r_0, r_1, r_2) = (K_0, K_1, 32)** — a tainted 64 KiB unit takes no
  movable page, a tainted 2 MiB block takes no movable unit, only the 1 GiB region mixes, with the production reserve.
  It gives each target its best bound (tainted blocks ≤ boot + ⌈peak units / 32⌉; tainted regions exactly the one-level
  production bound), and its kernel form below the top is a label check. A mixing arm (r_1 = 8) was measured against it
  in both mixes and did better on no containment count.
* **pcp layer (§2, patch 20)**: the block label is re-read when a page leaves a pcp list, rather than draining before a
  relabel; one load and compare per pcp allocation, no cross-CPU work on the relabel path. No stale entry was seen in
  any run.
* **Two-level prototype (§3, patches 20–22 on the `steer-rd` tip, branch `antifrag-2026/steer-hier`, exported under
  `kernels/steer-hier/`)**: 64 KiB pageblock, 2 MiB block, 1 GiB region; per-level counters, a wholly-free-unit bitmap per
  block, bottom-up entry search, whole-run relabelling, the movable up-chain check, the relabel gate with refusal
  counters, the merge rule, watermarks as fractions of K_j, and a clean-unit census by page_owner per level.
* **Fast path (§4, measured first, same batch as v2)**: with every level-1 rule on, −5.7 % / −2.7 % on 1- and 8-thread
  anonymous faults and −0.1 % / +1.4 % on file create / unlink, inside a 7–17 % run-to-run spread; the pcp re-check
  alone −2.9 % / −2.0 %.
* **Measured at 8 GiB, pilot mix and 3 h production mix, four arms per batch (§5)**: both error terms are zero at both
  levels in every prototype run and the kernel's self-checks pass. Per level, production mix, v2 against the prototype
  with the decided profile: 2 MiB blocks opened 259 against 378 (of 64 KiB units: 20,198), 1 GiB regions opened 1
  (forced) against **0**; clean 2 MiB blocks at the end of the mix 3724 against **3740** of 4096, at the end of the suite
  3506 against 3505; clean 1 GiB regions at the end 4 against **5** of 8, in both batches. Tainted blocks are the
  minimum that can hold the labelled units (606 = ⌈19,372 / 32⌉). 2 MiB THP: all churn samples fully served in the
  production mix; fallbacks 1.1 % against 2.0 % in the pilot mix and 0.02 % against 0.007 % in the production mix.
* **Cost**: the 64 KiB pageblock — not the level-1 rules — changes who pays: in the pilot mix 10 times fewer direct
  reclaim stalls than v2, in the production mix 2.3 times more and twice the direct compaction stalls, with 0.39 times
  the page migration. A refused level-1 claim walks first: one pilot run refused 105 M attempts in the network phase
  with loopback throughput 8 % below v2; patch 22 makes the refusal O(1) but its effect on throughput is not shown (§5.6).
* **Lean (§7)**: the four follow-ups of `25` §8 — liveness per level, the "clean and within its own reserve" variant,
  the converse lifting, zone-boundary units as boot taint — are proved; `lake build` is clean, `sorry` only in
  `FarachColton.lean`.
* **One 64 GiB pair (§5.5, pilot mix)**: error terms zero at both levels; regions opened 3 (v2) against 2; clean 1 GiB
  regions at the end 57 against **58** of 64; clean 2 MiB blocks 30,774 against **30,910** of 32,768; tainted blocks
  1,910 for a minimum of 1,909; at the cost of +47 % movable allocation stalls, 2.4 times the THP fallbacks (0.19 %) and
  −6.5 % loopback throughput.
* **Not good enough**: the level-1 watermark pass
  (96 % of its runs make no progress, §5.6). Open items in §8.

## 1. The per-level reserve profile (decided before the code)

The levels of the prototype: a 4 KiB page in a 64 KiB pageblock ("unit", K_0 = 16 pages), a unit in a 2 MiB block
(K_1 = 32 units), a block in a 1 GiB region (K_2 = 512 blocks). `Hierarchy.lean` gives, per level j, for any trace,

    tainted_{j+1} ≤ boot_{j+1} + ⌈peak_j / r_j⌉ + misses_j + breaches_j          (taint_bound_level)

where peak_j is the peak number of tainted level-j units (pages at j = 0) and r_j is the number of wholly free children
a tainted level-(j+1) unit keeps out of movable use. Composed under the strict rules with exact indexes
(`taint_bound_strict_product`): tainted_{j+1} ≤ boot + ⌈peak_pages / (r_0 · … · r_j)⌉. The product is the price of
mixing: every level that lets movable content into a tainted unit (r_j < K_j) divides the volume one tainted unit above
it is guaranteed to hold.

What each setting buys, on the measured live non-movable peaks of `findings/22` (8 GiB guest, DCPerf-shaped loads, pages
of 4 KiB without the page_owner depot; the unsteered kernel of `22` had non-movable pages in 376 / 192 / 630 / 209 blocks
of 2 MiB and 8 / 2 / 8 / 6 regions at those peaks):

| profile (r_0, r_1, r_2) | guaranteed non-movable volume per tainted region | bound on tainted 2 MiB blocks above boot, of 4096: web 92,873 / kv 25,705 / build 183,845 / mix 31,593 pages | bound on tainted 1 GiB regions above boot, of 8 | what may mix |
|---|---|---|---|---|
| **A (16, 32, 32)** — lower reserves at K | 16·32·32 pages = 64 MiB (today's one-level figure) | ⌈peak/512⌉ = **182 / 51 / 360 / 62** | ⌈peak/16384⌉ = **6 / 2 / 12 / 2** | movable content only into the wholly free 2 MiB blocks of a tainted region above 32 |
| B (16, 8, 32) — mixing inside the block | 16·8·32 pages = 16 MiB | ⌈peak/128⌉ = 726 / 201 / 1437 / 247 | ⌈peak/4096⌉ = 23 / 7 / 45 / 8 (vacuous on 8) | also movable content into a tainted block's free 64 KiB units above 8 |
| C (4, 4, 32) — the example of `25` §6.1 | 4·4·32 pages = 2 MiB | ⌈peak/16⌉ = 5805 / 1607 / 11491 / 1975 (vacuous for web, build) | ⌈peak/512⌉ = 182 / 51 / 360 / 62 (vacuous) | movable pages into tainted units as well |
| A with r_2 = 77 (15 %) | 154 MiB | as A | ⌈peak/39424⌉ = 3 / 1 / 5 / 1 | as A; `findings/30` §6–§8 measured this and kept r = 32 |

**Decision: profile A, (r_0, r_1, r_2) = (K_0, K_1, 32).** A tainted 64 KiB unit takes no movable page and a tainted
2 MiB block takes no movable unit; only the top level mixes, with the reserve of the production form. Reasons:

1. **Each target needs one bound, and A gives both at their best.** 2 MiB THP is served by clean 2 MiB blocks: the bound
   that matters is level 1's, tainted blocks ≤ boot + ⌈peak units / r_1⌉, and it is inversely proportional to r_1 —
   r_1 = 8 allows four times the tainted blocks of r_1 = 32 for the same content (726 against 182 for the web peak, 18 %
   against 4.4 % of an 8 GiB machine's blocks). The 1 GiB target is served by clean regions: level 2's bound with A is
   exactly the one-level production form's (⌈peak/16384⌉), so adding the middle level costs the top level nothing. With
   B the composed top-level bound is four times weaker and vacuous on the 8 GiB guest for three of the four loads.
2. **Mixing below the top buys little that the top does not already give.** What r_j < K_j buys is movable use of the
   free children of tainted units. At the top that is up to 480 of 512 blocks of a region (94 %), which is why r_2 stays
   32. At level 1 it would be the free 64 KiB units of tainted 2 MiB blocks: at most ⌈peak/512⌉ blocks' worth (≤ 9 % of
   RAM at the build peak, 1.5 % for the mix), and it is memory in units of 64 KiB inside blocks that can never again be a
   2 MiB page — movable content that lands there is exactly the content compaction then has to move out. At level 0 it
   would be single pages inside non-movable 64 KiB units, the mixing type-follows-content exists to prevent.
3. **It is the setting whose kernel form is label-only below the top.** r_j = K_j needs no per-unit free count on the
   movable path: "a tainted unit takes no movable content" is the label check the free lists already implement
   (Johannes' hygiene), so the movable fast path pays one comparison at level 1 and nothing at level 0 (§3.3, cost in
   §4). r_1 < K_1 needs the free-unit count of the block on every movable take of a sub-block buddy.

The price of A is stated, not hidden: the wholly free units of tainted blocks are usable only by non-movable requests
(stranded for movable ones) until the block empties and the label goes back through the gate (§3.4). §5 measures that
stock (`tfree_units`) and the requester cost against a mixing arm with r_1 = 8, same batch.

**What the kernel enforces of A, and what it only counts.** Level 2 is enforced as in the production form (exact index,
R4 and R5 strict). Level 1 is enforced (exact index, fresh rule, movable check, gate; §3). Level 0 is enforced only as a
label: the prototype has no packing rule and no index inside a 64 KiB unit, so which labelled unit a non-movable page
lands in is the free lists' order, and misses_0 is not zero. The bounds this finding instantiates are therefore the two
upper levels', stated from the kernel's own count of labelled units:

    tainted blocks  ≤ boot blocks  + ⌈peak labelled units / 32⌉  + misses_1 + breaches_1
    tainted regions ≤ boot regions + ⌈peak tainted blocks / 32⌉ + misses_2 + breaches_2

and the page-volume form needs the measured fill of a labelled unit (pages per tainted unit, §5) in place of K_0.

## 2. The pcp layer at 64 KiB (patch 20)

The hazard (`20` §3.2, `PcpHazard.pcp_stale_can_pollute`): a page freed to a per-cpu list is filed under the label its
block had at that moment; a relabel while it sits there leaves the list type stale, and `__rmqueue_pcplist()` then serves
a non-movable request from a block that is now movable (or the converse) without any rule seeing it. With 64 KiB
pageblocks a relabel covers 1/32 of the memory it used to, so the same content movement relabels 32 times as often.

Two fixes were on the table (`25` §6.3):

| | drain before relabel | re-check the label on the pcp allocation path |
|---|---|---|
| where the cost falls | on every relabel | on every pcp allocation |
| cost | all cpus' pcp lists of the zone: one lock per cpu, O(cpus) + the pages on them; at 32× the relabel rate | one pageblock-bitmap read for a page whose struct page is already in cache, the same read the free path does for the same page |
| can it run where relabels happen | no — relabels happen under `zone->lock` in the claim; the pcp locks nest outside it, so the drain must be deferred, and then the stale window is still open | yes, the read needs no lock |
| what it leaves | nothing stale, but a refill that races the deferred drain | a stale entry is found when it is about to be used |

**Decision: the re-check**, as patch 20 (`0020-…pcp-al….patch`), on by default (`vm.steer_pcp_recheck = 1`). When a page
leaves a pcp list its block's label is read; if the mobility class differs from the list's, the page goes back to the
buddy under its current label and the next entry is taken (`pcp_stale_nm`, `pcp_stale_mov`). The cost argument is the
table's second row and third row: the drain cannot be made correct without deferring it, and its cost scales with the
relabel rate the small pageblock multiplies, while the re-check is one read per allocation whatever the rate.

One correction was needed, found by the first stress run: a refill by `__rmqueue_steal()` puts pages on the list whose
label differs on purpose (the steal does not relabel), and the re-check bounced every one of them (6276 of 6276) back to
the buddy. `rmqueue_bulk()` now marks stolen pages in `page->private`; the re-check lets a marked page through and
clears the mark; `free_pcppages_bulk()` clears it before the page returns to the buddy.

The per-cpu pageblock cache of Johannes Weiner's RFC removes the hazard at its root (a cpu owns whole blocks, so a list
entry's label cannot change under it) and would replace this patch; the re-check is the smallest change that makes the
levels above it sound today. Measured cost: §4.

## 3. The prototype (patches 21 and 22)

Branch `antifrag-2026/steer-hier` = production form v2 (`steer-rd`, patches 1–12 + 15) + patches 20, 21 and 22 (22 = the dry stamp of §5.6, off by default); exported in
`experiments/quick-suite/kernels/steer-hier/` with a `SERIES.md`. Built with `CONFIG_PAGE_BLOCK_MAX_ORDER=4` on
arm64 / 4 KiB pages: the pageblock is the 64 KiB unit. With the v2 `.config` (pageblock = 2 MiB) patch 21 allocates
nothing and every rule of it is off.

### 3.1 State

Per 2 MiB block a `struct steer_mid` of three 32-bit maps: units labelled non-movable, of those the boot-labelled ones,
and units wholly free (maintained from the free-list add / delete of buddies of order ≥ 4). Per zone: a bitmap of tainted
blocks that hold a wholly free unit (`steer_mid_cand`, the exact level-1 index); `steer_nm[r]` now counts tainted 2 MiB
blocks of region r and the region's free-block count and reserve are in 2 MiB blocks; current / peak / boot counts of
labelled units, tainted blocks and tainted regions. All under `zone->lock`. 12 bytes per 2 MiB block plus one bit.
`mid_check` in debugfs recomputes the maps from the pageblock bitmap and the free lists and must read `ok`.

### 3.2 Non-movable side: bottom-up entry, whole-run relabelling (`vm.steer_h` bit 1)

A non-movable request that finds nothing on its own lists enters at the lowest level that can serve it:

1. a wholly free unit of a tainted block (`steer_h_claim1`): among the first `vm.steer_scan1` (64) candidates of the index
   the fullest block is taken, the buddy is found by pfn, no free list is walked. Counted `claim_tainted_1`.
2. otherwise v2's region rules choose a buddy (a block of a tainted region before any clean region: `claim_tainted`,
   `claim_fresh`), and level 1's fresh rule is checked on the block it opens: a block opened below order 9 must leave
   r_1 wholly free units besides its movable content, else the request is refused under `ALLOC_NOFRAGMENT`
   (`nm_refused_strict_1`) or the open is counted as a breach (`fresh_reserve_miss_1`). Counted `claim_fresh_1`.

Whatever is opened is relabelled as a run and no further (`steer_h_take`, van Riel's rule): the units the request covers
and nothing else of the buddy. A claim of an order-10 buddy in a clean region labels one 64 KiB unit of one block of one
region — the chain the claim opens — and the other 255 units stay movable and free. (The stock claim relabels the whole
buddy; at 64 KiB pageblocks that would taint up to 64 units per claim.) The single-buddy steal does not take pages of a
clean block's unit for a non-movable request while a labelled unit could serve it.

### 3.3 Movable side: the up-chain check (bit 2)

Before a movable request splits a buddy below 2 MiB that consists of wholly free units, the block is looked up: in a
clean block nothing is restricted; in a tainted block the take must leave `vm.steer_reserve1` wholly free units. With
profile A (r_1 = 32) that is "never", and the check is one flag per order saying whether the Movable list holds any buddy
outside tainted blocks. Protected buddies are moved to the list tail, as v2 does for reserve blocks at level 2. The same
rule covers a movable fallback's claim-back of free non-movable units and compaction's choice of targets. A whole 2 MiB
block is level 2's business and goes through v2's reserve rule unchanged.

### 3.4 The relabel gate and the merge rule (bits 4 and 8; `25` §6.2)

A label goes back to movable only through the gate: a wholly free unit inside a block that stays tainted is no landing
and may go; a unit that still holds movable content needs the block's r_1; the last label of a block that holds content
needs the region's r_2. A refusal keeps the label (`relabel_refused_1`, `relabel_refused_2`; `relabel_ok_j`;
`relabel_ungated` counts label changes that reached the bitmap by another path). Free buddies of different labels do not
merge across a 2 MiB boundary; below it the merged run is movable and the non-movable side's label is cleared if the gate
lets it (`merge_cleared`, else `merge_taint_refused`) — this is the model's `freeNM` relabel event, and it is what gives
the stranded units of profile A back when a block empties.

### 3.5 Per-level watermarks as fractions (`25` §4.5, `19` §5)

`vm.steer_wm1_pct`: a tainted block with fewer than pct % of its units wholly free and at least one unit of movable
content is compacted within itself by kcompactd (`wm1_runs`, `wm1_units`, `wm1_noprogress`); the pass takes no other
block, so it cannot take a block below level 2's reserve. `vm.steer_wm2_pct`: a tainted region with fewer than pct % of
its blocks wholly free is low — a fraction of the fan-out per tainted region instead of v2's count per zone, which a
61-region zone never reached (`19` §5). Both default 0. With profile A a tainted block holds no movable units, so level
1's pass has nothing to do by construction; it is exercised by the mixing arm.

### 3.6 Counters (the measurement rules, per level)

| term of the bound | level 1 (units in blocks) | level 2 (blocks in regions) |
|---|---|---|
| opened inside a tainted parent | `claim_tainted_1` | `claim_tainted` |
| parents opened (`claim_fresh_j`) | `claim_fresh_1` | `claim_fresh` |
| misses (`walk_miss_j`) | `walk_miss_1` (scan cap hit), `open_ungated_1` (block opened outside the steered claim) | `walk_miss` |
| breaches | `fresh_reserve_miss_1`, `viol_1` | `fresh_reserve_miss`, `viol_2` |
| refusals instead of breaches | `nm_refused_strict_1`, `mov_refused_strict_1`, `mov_claimback_refused_1` | `nm_refused_strict`, `mov_refused_strict` |
| tainted now / peak / boot | `levels:` blocks | `levels:` regions |

Level 0 has no rule to break but its mixing is counted: `nm_partial_mixed` (a unit claimed for non-movable while it held
movable pages) and `mov_frag_nm` (a movable request served a fragment of a labelled unit by the steal). Headline, at
every level, is the clean-unit census by page_owner (`guest/census_levels.py`: units, blocks and regions without a
non-movable or reserved page). The refusal counters count attempts — one request tries several orders — and are not
request counts.

## 4. Fast-path cost, measured first

Before any containment run: two 8 GiB guests booted together, production form v2 and the prototype, the same sysctls,
`vm.min_free_kbytes` pinned to v2's 45056 in both (a 64 KiB pageblock makes khugepaged set a quarter of it).
`guest/fastpath_bench.sh`: order-0 anonymous faults at 1 and 8 threads (pcp allocate / free, refill under `zone->lock`)
and a 200 k-file create / unlink loop (slab growth: the non-movable claim path). Seven rounds per configuration,
interleaved; v2 ran 21 rounds over the same window. Medians, against v2 (tables §1):

| configuration | anon faults, 1 thread | anon faults, 8 threads | file create | file unlink |
|---|---:|---:|---:|---:|
| v2 (2 MiB pageblocks) | 526,010 /s | 1,645,417 /s | 114,487 /s | 140,011 /s |
| prototype, `steer_h=0`, re-check off (64 KiB pageblocks alone) | −0.7 % | −1.9 % | −1.7 % | −0.4 % |
| + pcp re-check (patch 20) | −2.9 % | −2.0 % | −0.9 % | +0.4 % |
| + two-level rules (patch 21, profile A) | −5.7 % | −2.7 % | −0.1 % | +1.4 % |

The spread of one configuration over its rounds is 7–17 % (min to max) at 1 thread and 5–7 % at 8, so only the 1-thread
anonymous-fault row separates from noise: the pcp re-check costs about 2 % of a single-threaded order-0 fault loop and
the two-level rules about 3 % more (the merge rule's label comparison on every buddy merge at or above 64 KiB, and the
movable pick's flag test); at 8 threads, where `zone->lock` dominates, all three are within 3 % of v2 and of each other.
The non-movable side (file create / unlink) shows no cost: a claim per 64 KiB unit instead of per 2 MiB block is 32 times
as many possible claims; the run made 828 unit claims and 71 block opens on the prototype against 146 block claims on
v2, each a bitmap lookup. No stale pcp entry was found in the run
(`pcp_stale_* = 0`). This is the cost when no rule refuses; the cost when level 1 refuses is in §5.3.

## 5. Measurement

### 5.1 Arms and batches

| arm | kernel | pageblock | level-1 rules | r_1 |
|---|---|---|---|---|
| **v2** | `steer10rd` (production form v2) | 2 MiB | — (the pageblock label is level 1) | — |
| **H r1=32** | `hier` | 64 KiB | all (`vm.steer_h = 15`), profile A | 32 |
| **H r1=8** | `hier` | 64 KiB | all, mixing inside the block | 8 |
| **H level 1 off** | `hier` | 64 KiB | none (`vm.steer_h = 0`): the region rules only, stock whole-buddy relabelling | — |

All four carry v2's sysctls (`…rsv32wmstrictacct`, `lat`), `vm.min_free_kbytes = 45056`, the same suite
(`guest/suite_hier.sh` = `suite_wm28.sh` + the prototype's tokens and the per-level census). The fourth arm separates
what the small pageblock does by itself from what the level-1 rules do. Batches, each launched within 80 s:
**P1** = 8 GiB memory-full pilot mix (phase A 1500 s, then the suite's storm, process, network and page-cache phases);
**M1** = 8 GiB production mix (phase A 3 h); **B1** = 64 GiB pilot pair (v2, H r1=32), run a day later once the host was free. **W1**, **W2** = 8 GiB pilot pairs for patch 22 and the watermark fractions (§5.6). Tables §2–§5.

The shared snapshot readers that hard-code a 2 MiB pageblock count 64 KiB pageblocks as "blocks" on the `hier` kernel;
every per-level figure below is from `guest/census_levels.py` (page_owner + kpageflags, the same reader on all arms) or
from the kernel's counters.

### 5.2 Batch P1: the pilot mix at 8 GiB

Units opened per level (the kernel's claim counters, whole suite) and what is left clean (page_owner census):

| | v2 | H r1=32 | H r1=8 | H level 1 off |
|---|---:|---:|---:|---:|
| 64 KiB units opened inside tainted blocks (`claim_tainted_1`) | — | 16,622 | 15,444 | 368 |
| 2 MiB blocks opened (`claim_fresh_1`; v2: `claim_tainted`) | 283 | 382 | 399 | 71 + 384 ungated |
| 1 GiB regions opened (`claim_fresh`) | 1 (forced) | **0** | 1 (forced) | 1 (forced) |
| misses: `walk_miss_1` / `walk_miss` | — / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| breaches: `fresh_reserve_miss_1` + `viol_1` / `fresh_reserve_miss` + `viol_2` | — / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| level-0 mixing: `nm_partial_mixed` + `mov_frag_nm` | — | 0 | 0 | 0 |
| labelled units at the end / tainted blocks / ⌈units / 32⌉ | — | 19,536 / 611 / 611 | 19,513 / 627 / 610 | 21,302 / 688 / 666 |
| clean 64 KiB units, end of churn (of 131,072) | 120,866 | 121,292 | 121,480 | 121,137 |
| **clean 2 MiB blocks, end of churn (of 4096; boot 3805–3817)** | 3727 | **3740** | 3718 | 3727 |
| clean 2 MiB blocks, worst churn sample | 3724 | 3734 | 3715 | 3724 |
| clean 2 MiB blocks, end of suite | 3470 | **3500** | 3492 | 3478 |
| **clean 1 GiB regions, end of churn / end of suite (of 8; boot 5)** | 5 / 4 | **5 / 5** | 5 / 4 | 5 / 4 |
| non-movable pages at the end of churn / of the suite | 73,638 / 150,419 | 73,585 / 142,600 | 71,074 / 106,443 | 72,486 / 101,741 |
| non-movable pages per tainted unit, end of churn (of 16) | 13.0 | 14.1 | 14.1 | 13.5 |
| `mid_check`, `index_check` | ok | ok | ok | ok |

* **Both error terms are zero at both levels in every prototype arm**, by enforcement: no block was opened while a
  tainted block had a free unit the scan did not see, no block was opened against its reserve, no movable landing took a
  tainted block or region below its reserve. Level 0's two mixing paths did not fire either.
* **Level 1 is tight.** With profile A the tainted blocks are exactly the minimum that can hold the labelled units
  (611 = ⌈19,536 / 32⌉: every tainted block is labelled in full, `mid_fill 32:N`). With the level-1 rules off the stock
  whole-buddy relabel leaves 22 blocks more than that minimum and labels 9 % more units; with r_1 = 8 the mixing costs 17
  blocks over the minimum (92 tainted blocks hold fewer than 32 labelled units and movable content in the rest).
* **By page_owner the levels differ little at 2 MiB and by one region at 1 GiB.** Profile A ends the churn with 13 more
  clean 2 MiB blocks than v2 (3740 against 3727, of 4096) and the suite with 30 more; the mixing arm has 9 fewer than v2
  at the end of the churn. That v2 and profile A are this close is what §1 predicts: a 2 MiB pageblock label *is* level 1
  with r_1 = K_1, so v2 already enforces profile A's level-1 rule — the prototype's gain at that level is the tight
  packing of 64 KiB units and whole-run relabelling, not a new rule. At 1 GiB the prototype with profile A is the only
  arm that opened no region in the whole suite: the capped slab storm of phase 1 forces one fresh region in the other
  three (`claim_fresh_forced = 1`), while profile A's level-1 refusal sent those requests to the other zone's tainted
  blocks (ZONE_DMA's tainted blocks went from 85 to 214) and kept 5 of 8 regions clean.
* **The relabel gate was exercised lightly**: 3 blocks went back to movable through the gate at level 2
  (`relabel_ok_2`), none was refused, no label changed outside it (`relabel_ungated = 0`); the merge rule refused 396
  merges and cleared 15 labels (887 and 292 with r_1 = 8). No stale pcp entry in any arm.

2 MiB THP and the requester's bill (same batch):

| | v2 | H r1=32 | H r1=8 | H level 1 off |
|---|---:|---:|---:|---:|
| THP faults served / fallen back, whole run | 613,699 / 12,790 (2.0 %) | 608,271 / 6,827 (1.1 %) | 603,086 / 6,598 (1.1 %) | 608,642 / 7,879 (1.3 %) |
| churn-time THP sampler (5 × 128 faults): success mean / min | 1.00 / 1.00 | 0.89 / 0.47 | 1.00 / 1.00 | 1.00 / 0.99 |
| sampler fault latency p50 / p99 (median of samples) | 107 µs / 0.9 ms | 112 µs / 4.4 ms | 123 µs / 5.0 ms | 116 µs / 3.6 ms |
| final probe: THP success, 2 MiB hugetlb, 1 GiB hugetlb | 1.0, 448/448, 1/3 | 1.0, 448/448, 1/3 | 1.0, 448/448, 1/3 | 1.0, 448/448, 1/3 |
| direct-reclaim stalls of movable requests (`allocstall_movable`), churn | 273,695 | **27,664** | 24,968 | 103,308 |
| pages scanned by direct reclaim, churn | 42.9 M | 7.5 M | 7.2 M | 16.9 M |
| pages reclaimed by kswapd, churn | 301 M | 375 M | 372 M | 374 M |
| kswapd / kcompactd CPU, churn | 59 s / 35 s | 73 s / 30 s | 70 s / 28 s | 68 s / 30 s |
| direct compaction stalls / failures, churn | 113,922 / 67,194 | 88,616 / 23,164 | 91,299 / 24,361 | 104,542 / 31,716 |
| loopback iperf3, 8 streams (phase 3) | 154.5 Gbit/s | 142.2 (−8.0 %) | 147.7 (−4.4 %) | 152.1 (−1.6 %) |

* **2 MiB THP**: over the run the prototype arms fall back on about half as many THP faults as v2 (1.1 % against
  2.0 %), with the same number served within 2 %. The churn-time sampler caught one bad sample of five under profile A
  (60 of 129 faults served as THP at t = 652 s, the others 129 of 129) and a tail latency four to five times v2's in all
  three 64 KiB arms.
* **Requester cost**: the movable requesters' direct-reclaim stalls are 10 times fewer under the prototype than under
  v2 in this batch, and kswapd does the reclaim instead (+25 % pages, +14 s CPU). The arm with the level-1 rules off
  already has 2.6 times fewer stalls than v2, so part of the difference is the 64 KiB pageblock itself and part is the
  level-1 rules; this batch does not say by which mechanism, and §6 does not build on it beyond "not worse".

### 5.3 What a level-1 refusal costs (P1, phases 1 and 3)

Under profile A a clean block that holds any movable content cannot be opened below order 9 (rule (ii) with r_1 = K_1),
so when a zone has neither a free labelled unit nor a wholly free 2 MiB block a non-movable request under
`ALLOC_NOFRAGMENT` is refused there and served by the next zone. That happened in the capped storm (4.2 M refused
attempts) and above all in the 130 s network phase: **105 M refused attempts** (`nm_refused_strict_1`, about five per
request, one per order tried) while ZONE_DMA served the buffers — and loopback throughput 8.0 % below v2 in the same
batch (r_1 = 8: 582 refusals in the whole suite, −4.4 %; level 1 off: none, −1.6 %). The refusal is correct (it is what
kept the fourth region clean) but each refused request walks the claim path first; v2 pays this once per 2 MiB block
claimed, the prototype once per request for as long as the zone stays dry. A per-zone "level 1 dry" stamp, cleared when
a unit becomes wholly free or a label changes, makes the refusal O(1): patch 22, written after this batch and measured in §5.6.

### 5.4 Batch M1: the production mix at 8 GiB, 3 h

Three hours of the production mix, then the suite's phases; four guests launched within 80 s (tables §3).

| | v2 | H r1=32 | H r1=8 | H level 1 off |
|---|---:|---:|---:|---:|
| 64 KiB units opened inside tainted blocks, phase A / whole suite | — | 8,220 / 20,198 | 7,576 / 18,126 | 343 / 343 |
| 2 MiB blocks opened, phase A / whole suite | 137 / 259 | 155 / 378 | 184 / 395 | 69 + 114 ungated / 69 + 361 |
| 1 GiB regions opened, phase A / whole suite | 0 / 1 (forced) | **0 / 0** | 0 / 1 (forced) | 0 / 1 (forced) |
| misses and breaches, level 1 / level 2 | — / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| level-0 mixing (`nm_partial_mixed` + `mov_frag_nm`), stale pcp entries | — | 0, 0 | 0, 0 | 0, 0 |
| labelled units / tainted blocks / ⌈units / 32⌉, end of phase A | — | 12,316 / 386 / 385 | 12,251 / 413 / 383 | 13,276 / 416 / 415 |
| the same at the end of the suite | — | 19,372 / 606 / 606 | 19,449 / 622 / 608 | 20,812 / 663 / 651 |
| free units stranded in tainted blocks, end of phase A / suite | — | 1,137 / 2,583 | 1,775 / 5,189 | 1,705 / 5,554 |
| **clean 2 MiB blocks, end of phase A (of 4096; boot 3805–3817)** | 3724 | **3740** | 3711 | 3733 |
| clean 2 MiB blocks, worst of 36 samples | 3711 | 3736 | 3709 | 3724 |
| clean 2 MiB blocks, end of suite | 3506 | 3505 | 3497 | 3465 |
| **clean 1 GiB regions, end of phase A / end of suite (of 8; boot 5)** | 5 / 4 | **5 / 5** | 5 / 4 | 5 / 4 |
| non-movable pages per tainted unit, end of phase A (of 16) | 13.1 | 13.3 | 13.0 | 13.6 |
| relabels through the gate (level 2) ok / refused; merges refused / labels cleared | — | 4 / 0; 8,021 / 20 | 4 / 0; 26,505 / 759 | 0 / 0; 0 / 0 |
| `mid_check`, `index_check` | ok | ok | ok | ok |

| | v2 | H r1=32 | H r1=8 | H level 1 off |
|---|---:|---:|---:|---:|
| THP faults served / fallen back, whole run | 5,152,907 / 363 | 5,033,707 / 1,085 | 5,122,986 / 1,129 | 4,956,730 / 1,014 |
| churn-time THP sampler, 36 samples: success mean / min | 1.00 / 1.00 | 1.00 / 1.00 | 1.00 / 1.00 | 1.00 / 1.00 |
| sampler fault latency p50 / p99 (median of samples) / worst p99 | 108 µs / 0.93 ms / 5.4 ms | 106 µs / 1.06 ms / 10.0 ms | 108 µs / 0.89 ms / 8.4 ms | 109 µs / 1.11 ms / 12.6 ms |
| final probe: THP success, 2 MiB hugetlb, 1 GiB hugetlb | 1.0, 448/448, 1/3 | 1.0, 448/448, 1/3 | 1.0, 448/448, 1/3 | 1.0, 448/448, 1/3 |
| `allocstall_movable`, phase A | 1,272 | 2,873 | 2,898 | 2,298 |
| direct compaction stalls / failures, phase A | 16,275 / 2,245 | 33,722 / 6,059 | 36,190 / 6,465 | 33,795 / 4,756 |
| pages reclaimed by kswapd, phase A; kswapd CPU | 13.9 M; 1.6 s | 27.8 M; 3.6 s | 29.4 M; 3.7 s | 28.5 M; 3.5 s |
| pages migrated, phase A; kcompactd CPU | 44.2 M; 165 s | 17.1 M; 104 s | 17.9 M; 106 s | 17.0 M; 105 s |
| movable picks deferred at level 1 (`mov_deferred_1`), phase A | — | 4.0 M | 127.9 M | 0 |
| refused level-1 attempts (`nm_refused_strict_1`), phase A / whole suite | — | 0 / 2.33 M | 0 / 0 | 0 / 0 |
| loopback iperf3 (phase 3) | 191.5 Gbit/s | 185.5 (−3.1 %) | 182.7 (−4.6 %) | 192.2 (+0.4 %) |

* **The bounds hold with both error terms zero at both levels for three hours**, by enforcement, and the consistency
  checks pass at every sample. No arm opened a region during the mix; in the suite's capped storm afterwards v2, the
  mixing arm and the arm without level-1 rules were each forced to open one, and profile A again was not — the same
  outcome as P1, so "5 clean regions of 8 at the end instead of 4" has now been seen in both batches.
* **Level 1 is tight under profile A and only there**: 386 tainted blocks for 12,316 labelled units at the end of the mix
  (minimum 385; the one extra is a boot block of ZONE_DMA), 606 = ⌈19,372 / 32⌉ at the end of the suite. With r_1 = 8
  the blocks are 30 over the minimum in the mix and hold 517 movable units; without the level-1 rules 12 over at the end
  of the suite, with 7 % more units labelled. Profile A also strands the fewest free units, not the most: 1,137 units
  (71 MiB, 0.9 % of RAM) at the end of the mix against 1,775 and 1,705 — tight packing uses the stock that §1 feared
  would be the price of r_1 = K_1.
* **By page_owner**: profile A keeps 16 more clean 2 MiB blocks than v2 at the end of the mix (3740 against 3724; worst
  sample 3736 against 3711), the mixing arm 13 fewer than v2. At the end of the suite v2 and profile A are equal
  (3506, 3505). The differences are 0.4 % of the blocks; on this load the middle level's gain at 2 MiB is small, as in
  P1, for the reason given there (v2's pageblock label already is level 1 with r_1 = K_1).
* **2 MiB THP**: every one of the 36 churn samples served all its faults as THP in every arm. Fallbacks over the run are
  three times v2's in the three 64 KiB arms (≈ 1,050 against 363) and still 0.02 % of the faults; the worst-sample tail
  latency is 1.6–2.3 times v2's.
* **Requester and background cost: the sign of P1 does not carry over.** In the production mix the three 64 KiB arms —
  alike, with or without the level-1 rules — have 2.3 times v2's movable allocation stalls, twice its direct compaction
  stalls and twice its kswapd reclaim, and 0.39 times its page migration with 0.63 times its kcompactd CPU. So the
  10-fold drop in stalls of P1 is a property of that memory-full mix, and what is common to both batches is only that
  the differences belong to the 64 KiB pageblock, not to the level-1 rules (the fourth arm matches the other two here).
* **Mixing inside the block costs the movable path**: with r_1 = 8, 128 M movable picks met a tainted block at its
  reserve and went on, 32 times profile A's count — reason 3 of §1, measured — and the loopback phase is 4.6 % below v2
  with no refusal at all, against 3.1 % under profile A with 2.3 M refused attempts.

### 5.5 Batch B1: one 64 GiB pair

Run on 2026-12-09 after the 128 GiB batch released the host (two 64 GiB / 16 vCPU guests launched 20 s apart beside two
8 GiB guests of another study; `host/hier_big_batch.sh`, `guest/suite_bighier.sh`; tables §4). 64 regions, 32,768 blocks of
2 MiB, 1,048,576 units of 64 KiB. The big suite snapshots at phase boundaries only, so there is no churn-time sampler.

| | v2 | H r1=32 |
|---|---:|---:|
| 64 KiB units opened inside tainted blocks (`claim_tainted_1`) | — | 17,993 |
| 2 MiB blocks opened | 719 | 702 |
| 1 GiB regions opened (`claim_fresh`, all forced) | 3 | **2** |
| misses and breaches, level 1 / level 2 | — / 0 | 0 / 0 |
| level-0 mixing, stale pcp entries, ungated relabels | — | 0, 0, 0 |
| labelled units (peak) / tainted blocks (peak) / ⌈units / 32⌉ at the end | — | 61,076 (61,844) / 1,910 (1,934) / 1,909 |
| labelled regions: boot → end; level-2 bound boot + ⌈peak blocks / 32⌉ | — | 4 → 6; 4 + 61 |
| free units stranded in tainted blocks, end of the mix / of the suite | — | 8,450 / 6,895 (0.8 % / 0.7 % of RAM) |
| **clean 2 MiB blocks: boot / aged / end of suite (of 32,768)** | 31,013 / 30,872 / 30,774 | 31,034 / **30,910 / 30,910** |
| **clean 1 GiB regions: boot / aged / end of suite (of 64)** | 58 / 57 / 57 | 58 / **58 / 58** |
| non-movable pages per tainted unit, aged / end (of 16) | 13.7 / 14.1 | 13.6 / 13.9 |
| 1 GiB hugetlb pages got of 31 asked: before / after compaction | 3 / 31 | **31 / 31** |
| 2 MiB hugetlb got / asked; THP success at the final probe | 3968 / 3968; 1.0 | 3968 / 3968; 1.0 |
| THP faults served / fallen back, whole run | 3,840,644 / 2,715 (0.07 %) | 3,412,677 / 6,482 (0.19 %) |
| `allocstall_movable`, phase A | 12,106 | 17,749 (+47 %) |
| direct compaction stalls / failures, phase A | 160,480 / 25,436 | 159,950 / 42,326 |
| pages reclaimed by kswapd; kswapd CPU, phase A | 616 M; 62.8 s | 520 M; 60.9 s |
| pages migrated; kcompactd CPU, phase A | 7.9 M; 10.0 s | 11.0 M; 15.1 s |
| movable requests refused at a region's reserve (`mov_refused_strict`) | 7.80 M | 12,144 (+ 193,673 at level 1) |
| refused level-1 non-movable attempts (`nm_refused_strict_1`) | — | 0 |
| loopback iperf3 | 180.0 Gbit/s | 168.3 (−6.5 %) |
| `mid_check`, `index_check` | ok | ok |

* **The 8 GiB result holds at 64 GiB, and the differences are larger.** Both error terms are zero at both levels;
  tainted blocks are one over the minimum for the labelled units (1,910 against ⌈61,076 / 32⌉ = 1,909, the extra being
  ZONE_DMA's boot block). The prototype opened 2 regions where v2 opened 3 (all forced, during the mix: this mix does
  force opens at 64 GiB, with or without the middle level), and by page_owner it ends with **58 clean regions of 64
  against 57** and **136 more clean 2 MiB blocks** (30,910 against 30,774; +38 when aged) — the block count does not
  fall during the suite's later phases under the prototype, and falls by 98 under v2.
* **The 1 GiB probe before compaction**: 31 of 31 gigantic pages under the prototype against 3 of 31 under v2 (both
  31 of 31 after compaction). One run; the allocation path of the probe was not examined, so this is recorded, not
  explained.
* **Cost at 64 GiB**: +47 % movable allocation stalls, two thirds more failed direct compactions, 2.4 times the THP
  fallbacks (0.19 % of faults), +40 % migration and +5 s kcompactd CPU; kswapd reclaims 16 % less. Loopback throughput
  is 6.5 % below v2 with **no** level-1 refusal in the run, so the network-phase deficit seen at 8 GiB (§5.3, §5.4) is
  not, or not only, the refused walk — it is also there when nothing is refused, which again points at the 64 KiB
  pageblock (the 8 GiB arm with level 1 off lost 0–2 %, so this needs its own control at 64 GiB).
* **The up-chain check moves the refusals down a level**: movable requests refused at a region's reserve fall from
  7.8 M to 12 k, with 194 k refused at a block instead — the movable side meets a tainted block's label before it
  reaches the region's count.

### 5.6 Batches W1 and W2: the dry stamp and the watermark fractions (8 GiB pilot pairs)

Two pairs run beside M1 (the host carried eight guests, so their absolute throughput is not comparable with P1's).

**W1 — patch 22.** The refused walk of §5.3 is remembered per zone and start type for the current jiffy and forgotten
when a unit becomes wholly free or a label changes (`vm.steer_h` bit 16, off by default):

| | H r1=32 | H r1=32 + dry stamp |
|---|---:|---:|
| refused level-1 attempts (`nm_refused_strict_1`) / claim walks skipped (`dry1_skip`) | 2.50 M / — | 0.40 M / 11.2 M |
| stamps set | — | 80,480 |
| loopback iperf3 | 109.1 Gbit/s | 109.6 Gbit/s |
| clean 2 MiB blocks, end of churn / suite; clean regions | 3744 / 3503; 5 | 3745 / 3498; 5 |
| misses, breaches, `mid_check` | 0, 0, ok | 0, 0, ok |

The stamp does what it is for — 11.2 M walks answered in O(1), containment unchanged — but this run's network phase
refused 2.5 M attempts, not P1's 105 M, and throughput is equal in both arms. So W1 neither reproduces the 8 % of §5.3
nor shows it removed: how often the Normal zone runs dry in that phase varies between runs by a factor of 40, and the
cost of §5.3 stands as one observation.

**W2 — per-level watermark fractions**, exercised for the first time:

| | H r1=8, `wm1_pct = 25` | H r1=32, `wm2_pct = 6` |
|---|---:|---:|
| level-1 passes / units made wholly free / passes without progress | 24,576 / 1,940 / 23,560 (96 %) | — |
| level-2 passes (`wm_runs`) | 2,904 | 3,098 |
| kcompactd CPU over the churn (W1's H r1=32: 31.0 s) | 41.7 s | 30.3 s |
| clean 2 MiB blocks, end of churn / suite; clean regions at the end | 3723 / 3496; 4 | 3743 / 3506; 5 |
| relabels through the gate: ok / refused (level 2) | 6 / 1 | 1 / 2 |
| misses, breaches, `mid_check` | 0, 0, ok | 0, 0, ok |

Both run and break nothing. Level 2's fraction behaves as the absolute count does at this size (6 % of 512 is 31 blocks
against v2's 32). Level 1's pass works badly: 96 % of its runs make no progress and it costs a third more kcompactd CPU
for 1,940 units (121 MB) over the suite, with the same clean-block count as the mixing arm without it (3492 in P1). The
pass picks a block by its free-unit count and then finds nothing it can pack; it needs the per-block movable-page count
that v2's level-2 pass has (§8).

## 6. What the measurement says about the contract

1. **The contract holds at two levels at once, by enforcement.** In ten prototype runs (three each in P1 and M1, two each in W1 and W2) no block was
   opened past a free labelled unit, none against its reserve, no movable landing took a tainted block or region below
   its reserve, no label changed outside the gate, and the per-block state agreed with the pageblock bitmap and the free
   lists at every sample. The two bounds of §1 are therefore instantiated with zero error terms, from the kernel's own
   counts: at the end of M1, tainted blocks 606 = ⌈19,372 labelled units / 32⌉, and tainted regions 3 = boot.
2. **The reserve-profile decision is confirmed by its control.** The mixing arm has more tainted blocks for the same
   content (+17 and +30 over the minimum), fewer clean 2 MiB blocks than v2 during the load in both batches, more stranded
   free units and 32 times the deferred movable picks of profile A in M1, and it opens the fourth region where profile A does not. Nothing
   measured speaks for r_1 < K_1.
3. **What the middle level buys is at the top, not in the middle.** At 2 MiB the gain over v2 is 13–16 clean blocks of
   4096 during the load and nothing after the suite: v2's 2 MiB pageblock label already enforces level 1 with r_1 = K_1,
   and the prototype only packs the 64 KiB units more tightly inside it. At 1 GiB the prototype keeps one more region
   clean through the capped storm in both batches, because a level-1 refusal sends the request to the other zone's
   labelled units where v2 is forced to open a region. That is one region of eight, seen twice; it is the outcome the
   product bound predicts (a refusal below turns a forced open above into a spill), not yet a distribution.
4. **The costs are those of the small pageblock.** Fast path −3 to −6 % on anonymous faults with everything on; under
   load the fourth arm (64 KiB pageblocks, no level-1 rule) tracks the two prototype arms on every reclaim and
   compaction counter. Whether a 64 KiB pageblock is acceptable is thus a question about Johannes Weiner's pageblock
   machinery at that order (pcp batching, compaction's per-pageblock scanning, kswapd's targets), not about the contract;
   the per-cpu pageblock cache of his RFC is the form that question should be asked in.
5. **Level 0 is the gap.** A labelled unit holds 13 of 16 non-movable pages at the end of the mix and 11–12 after the
   suite, with no rule keeping it there; the page-volume bound therefore carries a measured fill, not K_0. The same
   contract one level down (a packing order inside the labelled units) is what would close it.

## 7. Lean follow-ups (`25` §8)

Three new files in `specs/MMSpecs/MMSpecs/`, imported by `MMSpecs.lean`; `Hierarchy.lean` is unchanged. `lake build`
completes (3158 jobs); the only `sorry` are the four imported paper results of `FarachColton.lean`; `#print axioms` of
every theorem named below gives `propext`, `Classical.choice`, `Quot.sound`.

| follow-up | file | main statements | what is weaker than asked |
|---|---|---|---|
| liveness per level | `HierarchyLiveness.lean` | `evac_pair`: one evacuation step is two `HStep`s (free a movable page under source u, allocate under target w) with all tags zero. `evacuate_level_drains`: under `LevelGate` and `ReserveAllowed`, 2·\|movable pages below u\| quiet steps leave the level-j unit u wholly free. `evacuate_level_restores`: `HInv` kept with the same budgets, u wholly free, taint equal at every level, and no tainted unit at any level newly below its reserve. `evacStep_lift`: at level 0 it projects to `Liveness.evacStep`. | no pinned pages (the gate assumes every movable page below u can move); no `Sweeps` analogue; the target condition is sufficient, not necessary; the tie to `Liveness.lean` is at level 0 only |
| "clean and within its own reserve" | `HierarchyVariant.lean` | `VStep`: `HStep` with a child counted free iff clean and within its own reserve. `taint_bound_level_variant` and the chain / closed / product / strict-exact forms: the same statements. `vflip_succ_iff`, `no_vflip_of_whollyFree`, `Two.variant_breach_moves`: the breach is charged at the landing that takes the child to its reserve, not at the first landing in a wholly free child. | proofs redone, not one theorem over both notions; no refinement between `VStep` and `HStep` (start states only); the path-hook contract and liveness are not redone for the variant |
| converse lifting | `HierarchyFollowups.lean` §A | `gstep_lift`: every level-0 `GStep` on the view lifts to an `HTrace` with the same level-0 tags (one `HStep`, two for `evacuate`), given `UpperOK` — the upper levels' side conditions for the page chosen. `gstep_lift_L1`: unconditional for one level. | none; a lifting for L > 1 without upper hypotheses is false, and the file says so |
| zone-boundary units as boot taint | `HierarchyFollowups.lean` §B | the tree padded to full fan-out, one non-movable edge page per partial unit. `boundary_card_le`: at most one boundary unit per level per edge. `taint_bound_level_boundary`: the level bound from a start state whose boundary units are exempt from the reserve. `taint_bound_closed_edges`, `taint_bound_strict_product_edges`: boot_j ≤ interior + \|E\|, and tainted_{j+1} ≤ interior + (j+1)·\|E\| + ⌈peak/∏r⌉. | a smaller K per partial unit is not modelled; the edge page counts in the page peak; "permanently tainted" holds while the edge page is non-movable, not as a trace invariant |

For the prototype the variant matters in one place: with r_1 < K_1 the kernel's movable check is the variant's (it
counts a block's wholly free units, and charges the landing that reaches the reserve), and `taint_bound_level_variant`
is the bound that arm instantiates. The boundary theorem covers the partial blocks and regions at the zone edges that the
kernel labels at boot (`steer_mid_boot`).

## 8. What remains

* **Level-0 packing rule and index**: non-movable pages go to labelled units in free-list order; `misses_0` is measured
  (fill 11–14 of 16), not zero.
* **Level-1 watermark pass**: needs a per-block movable-page count to choose a block it can pack (96 % of passes without
  progress, +35 % kcompactd CPU; §5.6). The level-2 fraction works.
* **Cost of a level-1 refusal**: 105 M refused attempts and −8 % loopback throughput in one run (P1), 2.3 M and −3 % in M1,
  2.5 M in W1 (no v2 arm in that batch). Patch 22 removes the walks; a run in which the zone stays dry is needed to show the
  throughput effect. The refusal counters count attempts, not requests.
* **Requester cost of the 64 KiB pageblock**: the direction differs between the two mixes (§5.4) and the mechanism is not
  identified; fallbacks and worst-sample THP latency are above v2's in the production mix. A stock v7.3 build with
  64 KiB pageblocks (`basepb4`) is built and unused; it is the control this needs.
* **One region of eight**: the 1 GiB gain is one forced open avoided, in two batches. The 64 GiB pair shows the same direction (58 against 57 of 64, 2 forced opens against 3); it needs
  repeats before it is a result about the product bound rather than about this storm.
* **No level-1 redirect**: a refused non-movable request falls to the next zone (ZONE_DMA's tainted blocks 85 → 165 in
  M1, → 214 in P1); a form of patches 16/18 at level 1 would keep it in the zone.
* **The pcp layer** is the smallest fix; with the per-cpu pageblock cache of Johannes Weiner's RFC a pcp list is bound to
  a block and patch 20 is not needed.
* **Shared readers** (`region_taint.py`, `blockscan.py`, the snapshot summary) hard-code a 2 MiB pageblock; on the
  `hier` kernel only `census_levels.py` is right.
* **Lean**: liveness per level has no pinned pages and no `Sweeps` analogue; the variant is not shown to refine `HStep`
  (§7, last column).

## 9. Addendum (2026-12-12): what `36` settles

`36-two-level-followups.md` worked the items of §8 with a control this finding lacked — production form v2 built with
64 KiB pageblocks and no two-level logic (`steer10rdpb4`) — and three more patches (23–25). Read with this finding:

* **No figure here is affected by the reader defect** (§8, last-but-one item): every table came from `census_levels.py`
  and the kernel counters. The readers are fixed (`36` §1).
* **§5.5 (64 GiB)**: with two more batches and the control, regions opened are v2 3 / 3 / 3, prototype 2 / 2 / 2,
  control 2 / 2. The region avoided, the 31 / 31 gigantic pages before compaction and the whole cost (stalls, THP
  fallbacks, kcompactd time) are the 64 KiB pageblock's: the control has them too. The −6.5 % loopback is inside v2's
  own spread (173–207 Gbit/s over three batches). The middle level's own contribution at this size is +119 / +114
  clean 2 MiB blocks over the control and error terms that stay zero (`36` §2.1).
* **§5.4 (8 GiB)**: the ÷10 of stalls in the pilot mix is the pageblock's (control = prototype). In the production mix
  the control stalls 8.3× as often as v2 and opens eight regions by forced claims; the prototype stalls 2.6× and opens
  none — there the level-1 rules recover about two thirds of the pageblock's cost (`36` §2.2).
* **§5.3, §5.6 (refusal, patch 22)**: a refused request costs 0.69 µs (2.0 walks of 346 ns); in a zone held dry,
  loopback throughput is −18 % and the stamp returns it to −12 %. Patch 22 stays and `vm.steer_h` = 31 is the
  recommended default (`36` §3).
* **§5.6 (level-1 pass)**: with the movable-page count of patch 23 the passes halve and the no-progress share goes from
  93 % to 83 %; the pass remains optional (`36` §4).
* **§6 item 5 (level 0)**: a packing rule and index (patch 25) lower the units opened at level 0 by 20–31 % over a run
  and change no tainted-unit, clean-block or clean-region count under profile A, for −9 % loopback; not adopted. The
  fill for the page-volume bound: 15.1 of 16 by the kernel's counts, 13.5 by `page_owner` (`36` §5).
