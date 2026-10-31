# Findings overview (2026-10-29)

## Headline results

1. **The v7.3 allocator has no bound on how far unmovable memory spreads.**
   Without `ALLOC_NOFRAGMENT`, `__rmqueue_steal` places non-movable pages in
   MOVABLE blocks without relabelling, and `rmqueue_bulk` caches whole batches of
   such pages so later requests never reach the claim path. In the abstract bin
   model, `n` non-movable pages can taint `n` distinct 1 GB regions
   (`BinModel.base_can_scatter`, proved). This is the formal shadow of van Riel's
   "0 of 754 ranges free after 53 days".
2. **Packing yields a provable bound.** Under the discipline "fill a tainted region
   that still has capacity before opening a clean one", the number of tainted
   regions never exceeds ⌈peak non-movable pages / K⌉ (`BinModel.taint_bound`,
   proved by an inductive invariant), hence at least `regions − ⌈peak/K⌉` regions
   stay 1 GB-capable (`gigaCapable_bound`).
3. **The bound is policy-independent.** Any placement policy satisfying the
   admissibility contract — including every eBPF tie-breaker — inherits the bound
   (`Proposal.taint_bound_policy`, `admissible_choice`). The contract is the only
   thing the kernel must enforce; the hook may pick *which* admissible region and
   *whether to refuse*.
4. **Movable allocations are harmless; non-movable placement is everything.**
   `Linux.movable_alloc_preserves_thpCapable` (proved) and
   `Realloc.impure_persists` (proved): an unmovable page pins its block until it
   dies, and nothing (not compaction) can undo it.
5. **Farach-Colton's lesson transfers inverted.** PMAs keep gaps everywhere to make
   moves cheap; for unmovable content the right invariant is the opposite
   (pack densely), while the aging lesson — it is the *usage pattern*, not
   fullness, that ages a layout — argues for lifetime-aware placement and for
   evaluation by aging runs, not by utilisation sweeps.
6. **Measured on v7.3 (quick suite, `06-quick-suite-results.md`).** One slab/dentry
   storm at ≤ 25 % utilisation raises the share of 2 MiB blocks holding unmovable
   pages from 0.08 to 0.22 and taints 7 of 8 one-gigabyte regions; compaction cannot
   undo it and the 1 GiB hugetlb probe drops from 4/4 to 1/4 while 2 MiB THP still
   succeeds 100 %. `defrag_mode` is a no-op on any guest with a populated zone below
   `ZONE_NORMAL` (the common server layout: `ALLOC_NOFRAGMENT` is already implied), and
   on a single-zone guest it eliminates steals (0 vs 294 k events, 0.5 k vs 36 k
   non-movable pages in Movable blocks) and restores 2 MiB THP (100 %/74 µs p99 vs
   89.5 %/2.5 ms) at the price of 6× more kswapd reclaim and 28× more allocation
   stalls — but it leaves every 1 GiB region tainted in both guests. Residue is mostly
   reclaimable slab (ext4 inodes, dentries) and ext4's deliberately unmovable metadata
   buffers, and whole-block claims of order-10 buddies spread it over 2.7× more blocks
   than its volume needs (`scatter`). Rik van Riel's October type-follows-content RFC, run on
   the same guest (H3), removes the label pollution (667 → 4 Movable-labelled blocks
   with residue after the page-cache phase; what remains at the end is page cache that
   compaction migrated in, which page_owner still types by its allocation gfp — not a
   leak) but changes nothing about tainted regions or how many blocks the
   residue touches, and strands 73 k movable pages under non-movable labels with
   116× more kcompactd wakeups: label hygiene without packing/evacuation moves the
   problem rather than solving it.
7. **Region steering meets the bound exactly, and the bound is the problem (findings/07).**
   A v7.3 prototype of the proposal's placement rule (`steer-oct2026`: non-movable
   fallbacks go to the 1 GiB region with the most non-movable blocks, else the highest
   clean one) does what it says — 1029 of 1033 claims land in tainted regions and the
   regions fill to 512/512 one by one — and ends at boot taint + ⌈peak/K⌉ = 3 + 4 = 7
   of 8 regions, the same as base, because the slab storm's live reclaimable slab
   peaks at 3.7 GiB (967 k pages; measured with `guest/storm_probe.sh`). Claims happen
   only when the typed pool is empty, so there is no label amplifier to pack away
   (≈ 10 % slack). What the snapshots show afterwards, 12 % survivors spread over every
   peak block, is the lifetime problem (H5). With the storm capped to half a region
   (`cap` arms) both v7.3 and the steering kernel end at boot + 1 region, even after
   mixing the free lists: v7.3's largest-buddy pick is pfn-ordered after boot and packs
   by accident. Within-region packing (R3: exact per-block free counts, best-fit refill
   of non-movable buddies) is the part that measurably helps: 15–20 % fewer blocks with
   residue on the full 3 GiB guest (0.467 vs 0.544/0.603 end `U_po`, THP probe 100 % in
   every run), 6 % on the 8 GiB guest.
   **Aged (findings/08):** after 3 h of mixed churn at ≤ 75 % utilisation (`age` arms) the
   accident is gone — v7.3's claims land uniformly in all eight regions from the first
   second of load — but steering does not end with fewer tainted regions either: both
   kernels finish at 7 of 8 regions with non-movable content and the 1 GiB probe drops
   from 3/3 to 1/3 on both, because within 0.5–3 s of the churn's start the prototype's
   64-entry sample of the order-10 free list holds no buddy of the tainted region and its
   "fresh" rule opens all four clean regions, one claim each (4–5 fresh claims, none later).
   ≈ 10 MB of surviving churn residue spread over four regions is what costs the 1 GiB
   pages. A sampled pick is an oracle error the bound does not budget for (a per-region
   free-buddy index is needed), and K in ⌈peak/K⌉ is the *free* capacity of a tainted
   region, which movable allocations consume unless R5 keeps them out — in the memory-full
   pilot no placement exists at all. R3 packing changes nothing on the aged 8 GiB guest.
8. **Both aging-run gaps are now theorems and counter-models (`ModelGaps.lean`, findings/10).**
   A policy acting on a *sampled* observation keeps only
   tainted ≤ boot + ⌈peak/K⌉ + misses (`Sampled.taint_bound_misses`, a miss = an allocation
   at which the sample hid a tainted region with room); a two-region counter-model with one
   hidden state exceeds the exact bound and meets the weakened one with equality
   (`sampled_bound_fails`, `sampled_one_miss`); with a complete observation the sampled
   contract is `Admissible` and the exact bound returns (`sampledAdmissible_iff_admissible`,
   `taint_bound_exact`). The refinement obligation is `Complete`: a per-region index of free
   buddies meets it (`indexOracle_exact`, now kernel patch 4 of `steer-oct2026`), a bounded
   list sample is only `Sound`. With movable allocations in the model, one movable page can
   fill the only tainted region and force a fresh open under an exact oracle
   (`MovableSide.movable_bound_fails`); R5 as a reserve of `r` slots per tainted region
   (`Rules.reserve r`, `r = K` = no movable page in a tainted region) restores
   tainted ≤ boot + ⌈peak/r⌉ (`taint_bound_reserve`): K in the original bound was always the
   capacity *reserved* for non-movable content. Both gaps compose into one theorem,
   tainted ≤ boot + ⌈peak/r⌉ + misses + breaches (`Combined.taint_bound_general`, a breach =
   a region whose movable content crossed the reserve line), from which the composed R5
   bound (`taint_bound_reserve_sampled`, breaches = 0), the policy form with an exact index
   and the "while a clean region has room" variant (`Rules.escape`: the breach term stays
   and is tight, `escape_bound_fails`; a breach needs live movable content ≥
   (regions − tainted)·K, `clean_full_movable_demand`) all follow; an evacuation step keeps
   every invariant. What `vm.steer_reserve = r` must enforce is spelled out in the
   `Rules.reserve` docstring and findings/10 §3b. The conservative reading of findings/09
   (a claimed slot is permanent) is a free gate `freeNever` on the same relation and a
   free-less sub-relation of `BinModel.Step`: every bound holds unchanged by inclusion
   (`Conservative.taint_bound_conservative`), tainted = boot + fresh claims exactly
   (`Conservative.nrTainted_eq_claims`, `Combined.gtrace_nrTainted_eq`), so the bound is a
   bound on the kernel's `claim_fresh` counter (`claims_bound`, `fresh_claims_bound`).

9. **An exact region index removes the sampling failure; the capped storm now meets the bound on
   aged lists, but the churn still opens regions for lack of capacity (findings/12).** Patch 4 of
   `steer-oct2026` keeps, per zone, 1 GiB region, migratetype and order, the number of free buddies
   (`zone->steer_free`, maintained by the free-list helpers, verified page-exact against a walk of
   every free list at 84 of 84 reads); the steered claim takes the most-tainted region with a buddy,
   defers to a lower order while a tainted region still has one, and opens a clean region only when
   every tainted region is empty (`claim_fresh_forced`). On the aged capped-storm arms
   (`steer4agecap`, `steer4packagecap`) every fresh claim was forced (0 oracle misses), the
   first-second burst of 08 is gone (one forced claim at +1–5 s), and the storm lands in exactly
   two regions (boot + 1) against four on 08's steer kernel and five on v7.3. Yet 6–17 forced fresh
   claims trickle in over the 3 h: the tainted region holds 1–4 % of the zone's free order-10
   buddies (its Movable blocks are full of page cache and anon) and at 19 of 48 samples the zone has
   no free pageblock at all, so with `ALLOC_NOFRAGMENT` there is nothing to place into. Regions
   after the churn: 5 of 8 in three runs, 7 in one (08: 7 in all); 1 GiB probe 1/3 → 1–2/3. The
   remaining taint is the `breaches` term of findings/10 §3b — R5's problem, not the pick's. R3
   packing: 60 % more claims, no gain.
10. **The movable-side reserve R5 works only as a hard rule, and the kernel pays for it in THP and
   reclaim (findings/11).** Patches 5–9 of `steer-r5` on v7.3 (`steer5`/`steer7`/`steer9` arms)
   implement `Rules.reserve r` at the buddy choice of movable requests (plus the pcp refill,
   compaction targets and the fresh rule). On the memory-full pilot mix of 08 §3.5 the escape forms
   (let movable pages in when nothing else is free; counted in pages or in whole blocks, with or
   without a watermark) tie the control — 47–85 forced fresh opens per run, 6 of 8 regions with
   allocated non-movable pages, thousands of breaches — because large folios and anon rounds split
   every whole block of the clean regions within 20 s and the reserve is consumed before the first
   fallback needs it; the page-based form also cost up to 2 × 10¹⁰ free-list steps. The strict form
   (refuse the movable request) keeps every claim of the 25-minute churn in the boot-tainted region,
   zero fresh opens, exactly r whole blocks free, zero breaches, and ends at boot + 1 after the storm's
   one admissible open (4 of 8 label-tainted against 5–6; 3 of 8 by page_owner against 6–7) — the
   model's bound — at the price of THP success during the churn 60–75 % against 98 %, direct reclaim
   3–9× with kswapd idle, compaction stalls 5–8×, and more memcg kills. The reserve must be counted in
   whole free pageblocks (a claim takes only order-≥ 9 buddies under `ALLOC_NOFRAGMENT`); the 1 GiB
   hugetlb probe cannot see the gain (§3.4). On the production mix (3 h, 25 % headroom) the strict arm again makes no fresh open in the churn and ends at boot + 1 (4 / 3 of 8 against the same-day control's 5–7 / 4–6), but the churn itself loses 25–35 % of its throughput to refused order-9 requests and direct reclaim (165 M pages against 1.3–1.9 M, kswapd idle): whole free blocks, not free memory, are what both mixes exhaust, and the reserve holds the last of them.

## Where each piece lives

| topic | research | spec | findings |
|---|---|---|---|
| Linux v7.3 mechanisms | kernel source | `Linux.lean` | `01-linux-v7.3-model.md` |
| 2026 patchsets (Weiner pcp buddy, van Riel SPB/GigaBlocks, type-follows-content, defrag_mode fixes) | `research/linux-mm-patchsets.md`, `research/mail/` | `Patchsets.lean` | `02-patchsets.md` |
| Farach-Colton et al. | `research/farach-colton-antifragmentation.md`, `research/papers/` | `FarachColton.lean` | `03-farach-colton-mapping.md` |
| Proposed algorithm + hooks | — | `Proposal.lean` | `04-proposed-algorithm.md` |
| Workloads / metrics | `research/workloads.md` | — | `05-experiments.md` |
| Quick suite measurements on v7.3 (8 GiB and 3 GiB guests, base vs `defrag_mode`, plus the type-follows-content RFC kernel) | `experiments/quick-suite/` (`kernels/tfc-oct2026/`) | — | `06-quick-suite-results.md` |
| Region-steering prototype of the proposal's placement rule on v7.3 (`steer`, `steer-3g` arms) | `experiments/quick-suite/kernels/steer-oct2026/` | `Proposal.canonical` (docstring) | `07-steering-prototype.md` |
| Aging run: 3 h churn before the capped storm (`age` token; `baseagecap`, `steeragecap`, `steerpackagecap`), per-region taint and claim attribution | `experiments/quick-suite/` (`guest/region_taint.py`, `host/taint_table.py`, `host/age_series.py`) | — | `08-aging-run.md`, `08-aging-run-tables.md` |
| The two model gaps of the aging run: sampled oracle (miss-counted bound, counter-model, `Complete` refinement obligation), movable content vs K (counter-model, R5 reserve invariant, bound in ⌈peak/r⌉), both composed with breaches, evacuation, the R5 escape variant, what `vm.steer_reserve` must enforce, and the conservative reading of 09 (claimed slots permanent: tainted = boot + fresh claims) | — | `ModelGaps.lean` | `10-model-gaps.md` (new file rather than edits to 04, so that 04 stays the design draft; 04 §4 and §8 point to it) |
| Churn residue: what the ≈ 70 blocks of aging residue are (slab pages pinned by live objects, vmalloc bookkeeping), why no userspace knob removes them, and why only placement (not site segregation) can recover regions | `experiments/quick-suite/` (`guest/residue_probe.sh`, `host/residue_{run,steps,classify,table,sixruns}.{sh,py}`, `results/residue/`) | — | `09-churn-residue.md` |
| Exact region index (steer-oct2026 patch 4, `steer4agecap`, `steer4packagecap`): fresh claims all forced, storm at boot + 1 on aged lists, churn still opens regions for lack of free pageblocks in tainted regions | `experiments/quick-suite/` (`kernels/steer-oct2026/0004-*.patch`, `host/claim_regions.py`) | `ModelGaps.Complete` / `indexOracle_exact` (findings/10 §2) | `12-region-index.md`, `12-region-index-tables.md` |
| The movable-side reserve R5 as kernel patches 5–9 (`steer-r5`: reserve in whole free pageblocks, watermark form, compaction targets, strict refuse) on the memory-full pilot mix and the production mix; `pilot` / `rsv<N>` / `strict` arm tokens, per-region page census, the pin probe | `experiments/quick-suite/kernels/steer-r5/`, `guest/suite_pilot.sh`, `guest/region_movable.py`, `guest/pin_probe.py`, `host/r5_table.py` | `Rules.reserve` / `Rules.escape` (`ModelGaps.lean`) | `11-movable-reserve.md`, `11-movable-reserve-tables.md` |
| R5 as a high-order watermark (steer-wm patch 10: per-zone whole-free-block watermark outside the tainted regions' reserve, kswapd balance test, kcompactd region passes, soft vs strict pick; `wm[N]` / `strict` tokens, daemon CPU from schedstat): strict refusal + watermark keeps patch 9's containment at the control's requester cost, soft watermark alone does not hold the reserve; findings/11's churn-throughput loss was a batch artefact | `experiments/quick-suite/kernels/steer-wm/`, `guest/suite_wm.sh`, `host/run-arm-wm.sh`, `host/wm_table.py`, `host/wm_tables.sh` | `Rules.reserve` / `Rules.escape` + background step (prose) | `14-reserve-watermark.md`, `14-reserve-watermark-tables.md` |
| Why the 1 GiB hugetlb probe fails on clean regions (per-CPU LRU folio batches refuse a candidate in `pfn_range_valid_contig()` before the drain; ext4 journal-pinned metadata buffers fail migration), the per-candidate traced probe, the corrected headline (clean regions by page_owner, strict reserve 3 of 5 `ZONE_NORMAL` vs 0 for every control), every earlier 1 GiB figure re-read, a one-line kernel fix | `experiments/quick-suite/` (`guest/probe_1g.sh`, `guest/probe_1g.py`, `host/probe1g_table.py`, `kernels/probe-debug/`, `results/p1g-debug/`) | — | `13-1g-probe.md` |

## Proof status

Proved (no `sorry`): `MT.fallbacks_*`, `Geometry.two_halfBlock`,
`Zone.thpCapable_iff_no_pinned`, `polluted_not_thpCapable`, `movable_le_block`,
`pinned_le_block`; `Linux.claim_leaves_at_most_half_movable`, `allocate_movable_pinned`,
`expand_pinned`, `movable_alloc_preserves_thpCapable`, **`nofragment_alloc_label`**
(label discipline under defrag_mode), **`steal_can_pollute`** (two-block witness),
the label lemmas `label_of_head`, `claimBig_label`, `claimBlock_label` and the dyadic
alignment facts `blockOf_eq_within`, `blockOf_range_big`; `PMA.τ_mono`, `ρ_anti`,
`free_cells_lower`; `Aging.layoutScore_le_one`; `Realloc.impure_persists`;
`TypeFollowsContent.firstStealFallback_not_movable`, `claim_to_movable_strict`,
**`nonmovable_alloc_not_in_movable_block`** (label discipline *without* defrag_mode
under the October 2026 rules); `PcpOwnership.owned_block_label_stable`;
`SPB.clean_gigaCapable`, `taint_only_when_unavoidable`; `BinModel.total_eq_sum_tainted`,
`total_of_all_full`, `inv_init`, `total_update`, `tainted_update_*`, `inv_step`,
`inv_steps`, **`taint_bound`**, `gigaCapable_bound`, **`base_can_scatter`**;
`Proposal.pstep_sub_step`, `psteps_sub_steps`, **`taint_bound_policy`**,
`admissible_choice`, `refuse_admissible`, `canonical_admissible`;
`ModelGaps.le_add_ceil`, `nrTainted_mul_le_total`;
`ModelGaps.Sampled.indexOracle_exact`, `sampleOracle_sound`, `obsTaintedHasSpace_iff`,
**`sampledAdmissible_iff_admissible`**, `ostep_pstep`, `trace_psteps`, `missInv_mono`,
`missInv_step`, `missInv_trace`, **`taint_bound_misses`** (tainted ≤ boot + ⌈peak/K⌉ + misses),
`missCost_exact`, `trace_exact_zero`, **`taint_bound_exact`**, `taint_bound_exact_init`,
`sampledCanonical_admissible`, `hideOnce_sound`, `πhide_sampledAdmissible`, `trace_s2`,
`misses_s2`, **`sampled_bound_fails`** (two-region counter-model), `sampled_one_miss`
(the weakened bound is tight);
`ModelGaps.MovableSide.reserve_K_mov`, `reserve_K_openFresh`, `msteps_m3`,
**`movable_bound_fails`** (one movable page forces a fresh open under an exact oracle),
`movable_step_violates_reserve`, `reserveInv_step`, `reserveInv_steps`,
**`taint_bound_reserve`** (tainted ≤ boot + ⌈peak/r⌉ under R5 with reserve `r`, now
including `MStep.evacuate`), `minit_bounded`, `taint_bound_reserve_init`;
`ModelGaps.Combined.indexOracleM_exact`, `obsTaintedHasSpace_iff`,
`msampledCanonical_admissible`, `count_mono`, `total_ge_unbreached`, `ginv_step`,
`ginv_trace`, **`taint_bound_general`** (tainted ≤ boot + ⌈peak/r⌉ + misses + breaches, any
movable-side rule), `openBreach_zero`, `movBreach_reserve`, `gstep_reserve_breach`,
`gtrace_reserve_breaches`, **`taint_bound_reserve_sampled`** (both gaps composed under R5),
`missCost_exact`, `gtrace_exact_misses`, `taint_bound_reserve_policy`, `taint_bound_escape`,
`escape_breach_clean_full`, `clean_full_movable_demand`, `π3_admissible`,
**`escape_bound_fails`** (the breach term of the escape variant is needed and tight),
`nrTainted_alloc`, `gstep_nrTainted_le`, `gstep_nrTainted_eq`, `gtrace_nrTainted_le`
(tainted ≤ boot + fresh claims under any free gate), **`gtrace_nrTainted_eq`** (= under
`freeNever`), `fresh_claims_bound`, `alloc_peak_total`, `gtrace_peak_eq_total`;
`ModelGaps.Conservative.cstep_step`, `csteps_steps`, **`taint_bound_conservative`**,
`cstep_nrTainted`, **`nrTainted_eq_claims`** (tainted = boot + fresh claims), `claims_bound`.

Also proved (module `LinuxHygiene`): **`hygiene_invariant`** — freelist hygiene is
preserved by every `Linux.Step`, including the merge loop of `__free_one_page`
(`freeOne_hygiene_gen`, by strong induction on the order with the invariant "the
range being freed is uniformly labelled and every head outside it is hygienic"),
block claiming, HIGHATOMIC reserve/unreserve, pcp traffic and compaction moves;
supporting lemmas `dyadic_nested_or_disjoint`, `heads_disjoint`, `alloc_hygiene`,
`relabelBlock_hygiene`, `setLabelRange_hygieneExcept`, `place_hygiene`,
`buddyOf_cases`, `allocate_wf`. Two step rules were tightened to what the kernel
can reach for this (see `01-linux-v7.3-model.md` §5).

Open (`TODO(proof)`): none. Every `sorry` left in the project is a `PAPER` theorem
imported from the literature (`FarachColton.lean`).

Stated in prose, not yet in Lean (`10-model-gaps.md` §4): liveness of evacuation (a
tainted region with room stays available while the worker keeps up); a bound that charges
movable demand directly instead of the breach count; a lifetime-driven free gate (only
needed for recovery claims no experiment has observed); the block-granularity and pcp
models (04 §8 items 2–3).

Imported from papers (`PAPER`, stated with `sorry` by design):
`PMA.pma_amortized_moves`, `ContiguousObjects.classsort_O1_moves`,
`Realloc.folklore_inv_eps`, `Realloc.lower_bound_log_inv_eps`.

## Points of contact with the live review threads

* The October 2026 objections (Weiner, Dev Jain) to "convert any movable block"
  are the R2-without-R3/R5 scenario; see `02-patchsets.md` §3 and
  `04-proposed-algorithm.md` §7.
* Research report §D lists 27 invariants (8 enforced in v7.3, 7 for the pcp buddy
  allocator, 9 for gigablocks, 3 compaction interactions); the Lean files cover
  D.1 (hygiene), D.2 (homogeneous large buddies), D.6 (fallback policy),
  D.9/D.12 (ownership, routing — abstractly), D.16/D.17 (placement follows
  content, strict movable conversion), D.22 (no placement-induced failure =
  refusal), and the packing bound that the report's §E open problems ask for.
  Not yet covered: D.3–D.5 (locking/accounting), D.14 (pcp vs conversion),
  D.20–D.21 (bounded hot-path work, supply headroom), D.23 (evacuation epoch
  liveness).

## Method notes

* All mailing-list facts were retrieved with `semcode` against the complete
  linux-mm archive (604,163 messages); message-ids are recorded in
  `research/linux-mm-patchsets.md` and the raw threads in `research/mail/`.
* The Lean models over-approximate the kernel (nondeterministic choice of free
  pages and claim orders); every safety property proved about them holds for
  the kernel, but liveness/performance claims do not follow from them.
