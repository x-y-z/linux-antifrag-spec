# Findings overview (2026-10-31)

**Start with `15-synthesis.md`**: the question, the proposal, the theorem chain, the prototype
series as one table, the aged-run results across kernels, the production form and its cost, the
two measurement lessons, and what is open. The notes `01`–`14` are the record it is drawn from;
this page is the index.

> Corrections of 2026-11-03, after the independent review in `review/codex-2026-11-03/` (`triage.md` has
> every item and its verdict), are marked *(corrected 2026-11-03)* here and in `15`.

## Headline results

Numbering is kept from the 2026-10-29 version; headlines that the prototype series changed are
marked *(corrected)* or *(amended)*, new ones are appended.

1. **The v7.3 allocator has no bound on how far unmovable memory spreads.**
   Without `ALLOC_NOFRAGMENT`, `__rmqueue_steal` places non-movable pages in
   MOVABLE blocks without relabelling, and `rmqueue_bulk` caches whole batches of
   such pages so later requests never reach the claim path. In the abstract bin
   model, `n` non-movable pages can taint `n` distinct 1 GB regions
   (`BinModel.base_can_scatter`, proved). This is the formal shadow of van Riel's
   "0 of 754 ranges free after 53 days", and under load it is what v7.3 does: after the first
   second of a mixed churn its claims land uniformly in all eight regions (`08` §3.1).
2. **Packing yields a provable bound.** Under the discipline "fill a tainted region
   that still has capacity before opening a clean one", the number of tainted
   regions never exceeds ⌈peak non-movable pages / K⌉ (`BinModel.taint_bound`,
   proved by an inductive invariant), hence at least `regions − ⌈peak/K⌉` regions
   stay 1 GB-capable (`gigaCapable_bound`). *(amended)* K is the capacity *reserved* for
   non-movable content, counted in whole free pageblocks (`10` §3, `11` §5.2).
3. **The bound is policy-independent.** Any placement policy satisfying the
   admissibility contract — including every eBPF tie-breaker — inherits the bound
   (`Proposal.taint_bound_policy`, `admissible_choice`). The contract is the only
   thing the kernel must enforce; the hook may pick *which* admissible region and
   *whether to refuse*. *(amended)* The contract presupposes a `Complete` view of the free state
   (`10` §2): the candidate list must come from a per-region index, never from a list sample.
4. *(corrected)* **Movable allocations do not pin, but they are not harmless: they consume the
   capacity the bound is stated in.** `Linux.movable_alloc_preserves_thpCapable` and
   `Realloc.impure_persists` still hold — an unmovable page pins its block until it dies and
   nothing undoes it — but K in ⌈peak/K⌉ is the *free* capacity of a tainted region, and page cache
   and anon churn fill it: without a movable-side rule one movable page can force a fresh open even
   under an exact pick (`ModelGaps.MovableSide.movable_bound_fails`), and the exact-index kernel made
   6–17 forced fresh claims per aged run for exactly that reason (`12` §3.2). The proved statement
   is now `Combined.taint_bound_general`: tainted ≤ boot + ⌈peak/r⌉ + oracle misses + reserve
   breaches, where r is the reserve R5 keeps free in every tainted region; the exact-index,
   strict-reserve kernel makes both error terms zero (`11`, `14`).
5. **Farach-Colton's lesson transfers inverted.** PMAs keep gaps everywhere to make
   moves cheap; for unmovable content the right invariant is the opposite
   (pack densely), while the aging lesson — it is the *usage pattern*, not
   fullness, that ages a layout — argues for lifetime-aware placement and for
   evaluation by aging runs, not by utilisation sweeps. The aging runs of `08`–`14` are that
   evaluation.
6. **Measured on v7.3 (quick suite, `06-quick-suite-results.md`).** One slab/dentry
   storm at ≤ 25 % utilisation raises the share of 2 MiB blocks holding unmovable
   pages from 0.08 to 0.22 and taints 7 of 8 one-gigabyte regions; compaction cannot
   undo it, while 2 MiB THP still succeeds 100 %. `defrag_mode` is a no-op on any guest with a
   populated zone below `ZONE_NORMAL` (the common server layout: `ALLOC_NOFRAGMENT` is already
   implied), and on a single-zone guest it eliminates steals (0 vs 294 k events, 0.5 k vs 36 k
   non-movable pages in Movable blocks) and restores 2 MiB THP (100 %/74 µs p99 vs
   89.5 %/2.5 ms) at the price of 6× more kswapd reclaim and 28× more allocation
   stalls — but it leaves every 1 GiB region tainted in both guests. Residue is mostly
   reclaimable slab (ext4 inodes, dentries) and ext4's deliberately unmovable metadata
   buffers, and whole-block claims of order-10 buddies spread it over 2.7× more blocks
   than its volume needs (`scatter`). Rik van Riel's October type-follows-content RFC, run on
   the same guest (H3), removes the label pollution (667 → 4 Movable-labelled blocks
   with residue after the page-cache phase) but changes nothing about tainted regions, and strands
   73 k movable pages under non-movable labels with 116× more kcompactd wakeups: label hygiene
   without packing/evacuation moves the problem rather than solving it — as the RFC's own cover letter
   expects: it is stage 1 of a plan whose stages 2–3 are evacuation and gigablock targeting
   (`research/linux-mm-patchsets.md` §B.4), and the experiment tests the stage, not the plan
   *(corrected 2026-11-03)*. *(amended)* The "1 GiB
   hugetlb probe 4/4 → 1/4" figure of this note, like every later "got / asked" number, is the
   content view of `13` §5.1 and is superseded by the clean-region count (headline 12).
7. **Region steering meets the bound exactly, and the bound is the problem (`07`).**
   A v7.3 prototype of the proposal's placement rule (`steer-oct2026`: non-movable
   fallbacks go to the 1 GiB region with the most non-movable blocks, else the highest
   clean one) does what it says — 1029 of 1033 claims land in tainted regions and the
   regions fill to 512/512 one by one — and ends at boot taint + ⌈peak/K⌉ = 3 + 4 = 7
   of 8 regions, the same as base, because the slab storm's live reclaimable slab
   peaks at 3.7 GiB (967 k pages; measured with `guest/storm_probe.sh` in one standalone 240 s storm on
   the steer kernel, not inside the suite runs; the theorem's peak also counts the 232 MB of boot content,
   and 3 + ⌈3.93⌉ is still 7 — the suite runs are consistent with the bound, which was not measured in them
   *(corrected 2026-11-03)*). What the
   snapshots show afterwards, 12 % survivors spread over every peak block, is the lifetime problem
   (H5). With the storm capped to half a region (`cap` arms) both kernels end at boot + 1, because
   v7.3's largest-buddy pick is pfn-ordered after boot and packs by accident. Within-region packing
   (R3: exact per-block free counts, best-fit refill) is the part that measurably helps on the full
   3 GiB guest: 15–20 % fewer blocks with residue (`U_po` 0.467 vs 0.544/0.603, THP probe 100 % in
   every run), 6 % on the 8 GiB guest — and nothing on the aged 8 GiB guest, where it only makes
   2× the claims (`08` §3.4, `12` §3.4).
   **Aged (`08`):** after 3 h of mixed churn at ≤ 75 % utilisation (`age` arms) the
   accident is gone — v7.3's claims land uniformly in all eight regions from the first
   second of load — but steering does not end with fewer tainted regions either: both
   kernels finish at 7 of 8, because within 0.5–3 s of the churn's start the prototype's
   64-entry sample of the order-10 free list holds no buddy of the tainted region and its
   "fresh" rule opens all four clean regions, one claim each. A sampled pick is an oracle error the
   bound does not budget for, and K is the *free* capacity of a tainted region, which movable
   allocations consume unless R5 keeps them out — in the memory-full pilot no placement exists at all.
8. **Both aging-run gaps are theorems and counter-models (`ModelGaps.lean`, `10`).**
   A policy acting on a *sampled* observation keeps only
   tainted ≤ boot + ⌈peak/K⌉ + misses (`Sampled.taint_bound_misses`); a two-region counter-model
   exceeds the exact bound and meets the weakened one with equality (`sampled_bound_fails`,
   `sampled_one_miss`); with a complete observation the exact bound returns
   (`sampledAdmissible_iff_admissible`, `taint_bound_exact`). The refinement obligation is
   `Complete`: a per-region index of free buddies meets it (`indexOracle_exact`, kernel patch 4), a
   bounded list sample is only `Sound`. With movable allocations in the model, R5 as a reserve of `r`
   slots per tainted region (`Rules.reserve r`) restores tainted ≤ boot + ⌈peak/r⌉
   (`taint_bound_reserve`). Both gaps compose into tainted ≤ boot + ⌈peak/r⌉ + misses + breaches
   (`Combined.taint_bound_general`, a breach = a region whose movable content crossed the reserve
   line), from which the composed R5 bound (`taint_bound_reserve_sampled`), the exact-index policy
   form (`taint_bound_reserve_policy`) and the "while a clean region has room" variant
   (`Rules.escape`: the breach term stays and is tight, `escape_bound_fails`; a breach needs live
   movable content ≥ (regions − tainted)·K, `clean_full_movable_demand`) follow; an evacuation step
   keeps every invariant. The conservative reading of `09` (a claimed slot is permanent) is a free
   gate on the same relation: every bound holds unchanged (`Conservative.taint_bound_conservative`),
   tainted = boot + fresh claims exactly (`nrTainted_eq_claims`, `Combined.gtrace_nrTainted_eq`), so
   the bound is a bound on the kernel's `claim_fresh` counter (`claims_bound`, `fresh_claims_bound`).
9. **An exact region index removes the sampling failure; the capped storm then meets the bound on
   aged lists, but the churn still opens regions for lack of capacity (`12`).** Patch 4 of
   `steer-oct2026` keeps, per zone, 1 GiB region, migratetype and order, the number of free buddies
   (`zone->steer_free`, verified page-exact at 84 of 84 reads); the steered claim takes the
   most-tainted region with a buddy, defers to a lower order while a tainted region still has one,
   and opens a clean region only when every tainted region is empty (`claim_fresh_forced`). On the
   aged arms every fresh claim was forced (0 oracle misses), the first-second burst of `08` is gone,
   and the storm lands in exactly two regions (boot + 1) against four on `08`'s steer kernel and five
   on v7.3. Yet 6–17 forced fresh claims trickle in over the 3 h: the tainted region holds 1–4 % of
   the zone's free order-10 buddies and at 19 of 48 samples the zone has none, so with
   `ALLOC_NOFRAGMENT` there is nothing to place into. Regions after the churn: 5 of 8 in three runs,
   7 in one (`08`: 7 in all). The remaining taint is the `breaches` term — R5's problem, not the
   pick's. *(amended)* "1 GiB probe 1/3 → 1–2/3" reads as clean regions 2 → 2, 4 of 8 (`13` §5.3).
10. **The movable-side reserve R5 holds the bound only as a hard rule, and alone it makes the
   requester pay (`11`).** Patches 5–9 of `steer-r5` implement `Rules.reserve r` at the buddy choice
   of movable requests (plus the pcp refill, compaction targets and the fresh rule). The escape
   forms (let movable pages in when nothing else is free; counted in pages or in whole blocks) tie
   the control on the memory-full pilot — 47–85 forced fresh opens per run, thousands of breaches —
   because large folios and anon rounds split every whole block of the clean regions within 20 s;
   the page-based form also cost up to 2 × 10¹⁰ free-list steps. The strict form (refuse the
   movable request) keeps every claim of the churn in the boot-tainted region, zero fresh opens,
   exactly r whole blocks free, zero breaches, and ends at boot + 1 after the storm's one admissible
   open — in the pilot and in the 3 h production mix alike — at the price of THP success during the
   churn 60–75 % against 98 % (production mix: 14 % of THP faults fall back), direct reclaim 100×
   with kswapd idle, and an allocation-stall storm. The reserve must be counted in whole free
   pageblocks. *(corrected)* The "−25–35 % churn throughput" of `11` §4 was a cross-batch artefact
   (`14` §5.6; erratum pointer in `11` §4; the table cells of `11` §4 were also swapped): within a batch the
   five guests' compiles agree within ±1.5 %, cache passes within 3 %, tree cycles within 7 %, the strict
   arms doing the most work — refusal *with* the watermark, no refusal-only arm in that batch
   *(corrected 2026-11-03)*.
11. **Churn residue is pinned slab, and nothing userspace does recovers a region (`09`).** The
   ≈ 70 blocks (≈ 10 MB) every aged kernel leaves in four `ZONE_NORMAL` regions are slab pages kept
   alive by one live object across 5–14 allocation sites per block, plus permanent vmalloc
   bookkeeping; `drop_caches` in every order, idle timeout, process teardown, global reclaim, journal
   checkpoint, SLUB shrink, compaction and even unmounting the churned filesystem cleaned one block of
   55. No site rule would help; only not opening the region does. Hence the conservative reading in
   the spec and the rule "count regions opened (`claim_fresh`), not residue pages".
12. **The 1 GiB hugetlb probe measured in-flight pages, not placement (`13`).** The probe read 1 of
   3 on every aged kernel, including strict-reserve runs with three `ZONE_NORMAL` regions free of any
   non-movable allocation, because `alloc_contig_frozen_pages()` refuses a whole candidate on one
   folio held in a per-CPU LRU batch before the drain that would have released it, and, once drained,
   ext4's journal- and mount-referenced metadata buffers (movable by label, pinned in practice) fail
   migration — one `ZONE_NORMAL` region permanently on this guest. The old number equals the
   kpageflags content-free count in 158 of 158 snapshots. Headline capability is now the
   **clean-region count by page_owner**, a placement metric: strict reserve 3 of 5 `ZONE_NORMAL`
   regions, v7.3 and patches 1–3 0 of 5, the exact-index control 0–2, the escape and soft-watermark arms
   0–3 (the soft watermark ends at 3 after 5–11 fresh opens the churn gave back) *(corrected 2026-11-03): not
   "every control and escape arm 0 of 5"*. The traced three-pass probe (`probe_1g.sh`) gives 3 of 3 on a
   quiet strict guest (regions 5, 6 and `ZONE_DMA`'s 2; region 4 stays journal-pinned); every earlier
   "got / asked" figure is reinterpreted, no region-count conclusion changes. A
   one-line kernel fix (drain first) removes the first class.
13. **R5 as a kcompactd high-order watermark gives containment at the control's requester cost
   (`14`).** Patch 10 (`steer-wm`) keeps, per zone, `vm.steer_wm_blocks` whole free pageblocks
   outside the tainted regions' reserve: kcompactd compacts one region at a time, tainted first, and
   kswapd's balance test sees the watermark. With the strict refusal kept, the production mix shows
   0 fresh opens in 3 h, boot + 1 at the end, 5 of 8 regions with no non-movable content, THP
   fallback at the control's 0.05 % (patch 9 alone: 14 %), direct reclaim and allocation stalls at or
   below the control's; the bill is 189–191 s of kcompactd CPU per 3 h (≈ 0.22 % of the guest; the soft
   form 199–213 s — *(corrected 2026-11-03)* from "190–213 s, 0.25 %").
   The soft form (watermark without refusal) breaches 8–18 k times and, when memory is full, opens
   122 regions — more than the control. **Production form: `vm.steer_nonmovable` = 65545 (masks 1 + 8 +
   65536: steer, reserve, strict pick; or mask 9 with `vm.steer_reserve_strict = 1`), `vm.steer_reserve =
   32`, `vm.steer_wm_blocks = 32`** *(corrected 2026-11-03): "bits 1 + 8 + 16" mixed positions and masks*. Two
   runs per production arm, one per watermark pilot arm, parameters not swept, same-batch comparisons
   only (`15` §5–6).
   *(amended 2026-11-09, `27`)*: **production form v2** adds patch 15's watermark accounting — `vm.steer_wm_account = 1`,
   `vm.steer_refuse_kswapd = 1`, `vm.steer_redirect = 0`; kernel `steer10rd`, patch 15 on the patch-12 tip, patches 13–14 not in the
   form — so that a movable caller's watermark, kswapd's balance test and compaction's tests count only whole blocks it may take
   (the kernel's CMA / highatomic discount, Johannes's `defrag_mode` pattern). Same containment as the form above in four same-batch
   pairs on both mixes at 8 and 64 GiB; the requester's bill 0.49–0.75× on the 8 GiB pilot, ≈ 0.01× at 64 GiB on both mixes, stalls
   0.35× on the 8 GiB production mix, kcompactd CPU unchanged, kswapd doing the reclaim. The form above is the first form and v2's
   control.

14. **`peak` is small and mostly reclaimable; the reserve, not the volume, is what fails at scale** (`22`). Under four
   datacenter-like arms the peak live non-movable volume is 1.3–9.1 % of an 8 GiB guest (web 4.6, key-value 1.3, build host 9.1,
   production mix 1.6), what separates them is reclaimable cache (87 % of the build peak), the irreducible rest is 1–2 % of RAM,
   and ⌈peak/K⌉ = 1 in every arm while `base` taints up to 8 of 8 regions with it. At 765 GiB and Rik's 13.1 % the exact-placement
   bound leaves 661 of 765 regions capable; the production reserve r = 32 is vacuous there — ≈ 77 blocks (15 % of a region) keeps
   ⅛ free at any size, so the reserve belongs as a fraction of the region. The production form opened 0 regions under the web
   tier (`base`: 8 of 8 tainted) and 4 under the build (3 below the reserve: the miss term of the bound, live for the first time).

## Where each piece lives

| topic | research | spec | findings |
|---|---|---|---|
| **Synthesis of the whole series: question, proposal, theorem chain, prototype table, aged-run table, production form and cost, lifetime and metric lessons, open items** | — | all of the below | **`15-synthesis.md`** (entry point) |
| Linux v7.3 mechanisms | kernel source | `Linux.lean` | `01-linux-v7.3-model.md` |
| 2026 patchsets (Weiner pcp buddy, van Riel SPB/GigaBlocks, type-follows-content, defrag_mode fixes) | `research/linux-mm-patchsets.md`, `research/mail/` | `Patchsets.lean` | `02-patchsets.md` |
| Farach-Colton et al. | `research/farach-colton-antifragmentation.md`, `research/papers/` | `FarachColton.lean` | `03-farach-colton-mapping.md` |
| Proposed algorithm + hooks; §9 maps R1–R7 to the patches and findings that tested each | — | `Proposal.lean` | `04-proposed-algorithm.md` |
| Workloads / metrics | `research/workloads.md` | — | `05-experiments.md` |
| Quick suite measurements on v7.3 (8 GiB and 3 GiB guests, base vs `defrag_mode`, plus the type-follows-content RFC kernel) | `experiments/quick-suite/` (`kernels/tfc-oct2026/`) | — | `06-quick-suite-results.md`, `06-quick-suite-tables.md` |
| Region-steering prototype of the proposal's placement rule on v7.3 (`steer-oct2026` patches 1–3; `steer`, `steer-3g`, `pack`, `cap` arms); R3 packing; the capped-storm placement test | `experiments/quick-suite/kernels/steer-oct2026/`, `guest/storm_probe.sh` | `Proposal.canonical` (docstring) | `07-steering-prototype.md` |
| Aging run: 3 h churn before the capped storm (`age` token; `baseagecap`, `steeragecap`, `steerpackagecap`), per-region taint and claim attribution; the sampled pick fails in the first second; the memory-full pilot | `experiments/quick-suite/` (`guest/region_taint.py`, `host/taint_table.py`, `host/age_series.py`) | — | `08-aging-run.md`, `08-aging-run-tables.md` |
| Churn residue: what the ≈ 70 blocks of aging residue are (slab pages pinned by live objects, vmalloc bookkeeping), why no userspace knob removes them, and why only placement (not site segregation) can recover regions | `experiments/quick-suite/` (`guest/residue_probe.sh`, `host/residue_{run,steps,classify,table,sixruns}.{sh,py}`, `results/residue/`) | `ModelGaps.Conservative`, `Combined.freeNever` (via `10` §3c) | `09-churn-residue.md` |
| The two model gaps of the aging run: sampled oracle (miss-counted bound, counter-model, `Complete` refinement obligation), movable content vs K (counter-model, R5 reserve invariant, bound in ⌈peak/r⌉), both composed with breaches, evacuation, the R5 escape variant, what `vm.steer_reserve` must enforce (§3b (i)–(iii)), and the conservative reading of `09` | — | `ModelGaps.lean` | `10-model-gaps.md` (new file rather than edits to 04, so that 04 stays the design draft; 04 §4 and §8 point to it) |
| The movable-side reserve R5 as kernel patches 5–9 (`steer-r5`: reserve in free pages, then whole free pageblocks; watermark form; compaction targets; strict refuse) on the memory-full pilot mix and the production mix; `pilot` / `rsv<N>` / `strict` / `nowm` arm tokens, per-region page census, the pin probe; erratum pointer for the throughput figure | `experiments/quick-suite/kernels/steer-r5/`, `guest/suite_pilot.sh`, `guest/region_movable.py`, `guest/pin_probe.py`, `host/run-arm5.sh`, `host/r5_table.py`, `host/r5_tables.sh` | `Rules.reserve` / `Rules.escape` (`ModelGaps.lean`) | `11-movable-reserve.md`, `11-movable-reserve-tables.md` |
| Exact region index (`steer-oct2026` patch 4, `steer4agecap`, `steer4packagecap`): fresh claims all forced, storm at boot + 1 on aged lists, churn still opens regions for lack of free pageblocks in tainted regions; the free-buddy index per region over time | `experiments/quick-suite/` (`kernels/steer-oct2026/0004-*.patch`, `host/claim_regions.py`) | `ModelGaps.Sampled.Complete` / `indexOracle_exact` (`10` §2) | `12-region-index.md`, `12-region-index-tables.md` |
| Why the 1 GiB hugetlb probe fails on clean regions (per-CPU LRU folio batches refuse a candidate in `pfn_range_valid_contig()` before the drain; ext4 journal-pinned metadata buffers fail migration), the per-candidate traced probe, the corrected headline (clean regions by page_owner, strict reserve 3 of 5 `ZONE_NORMAL` vs 0 for every control), every earlier 1 GiB figure re-read, the aged strict run with the new probe (§6.5), a one-line kernel fix | `experiments/quick-suite/` (`guest/probe_1g.sh`, `guest/probe_1g.py`, `host/probe1g_table.py`, `kernels/probe-debug/`, `results/p1g-debug/`) | — | `13-1g-probe.md` |
| R5 as a high-order watermark (`steer-wm` patch 10: per-zone whole-free-block watermark outside the tainted regions' reserve, kswapd balance test, kcompactd region passes, soft vs strict pick; `wm[N]` / `strict` tokens, daemon CPU from schedstat): strict refusal + watermark keeps patch 9's containment at the control's requester cost, the soft watermark alone does not hold the reserve; the production form and its sysctls; the erratum for `11` §4 | `experiments/quick-suite/kernels/steer-wm/`, `guest/suite_wm.sh`, `host/run-arm-wm.sh`, `host/wm_table.py`, `host/wm_tables.sh` | `Rules.reserve` / `Rules.escape` + background step (prose) | `14-reserve-watermark.md`, `14-reserve-watermark-tables.md` |
| Rik van Riel's GigaBlocks prototype (36 patches, cherry-picked onto v7.3 as the `giga` kernel) run in our suite on both mixes next to the production form: his budgeted scan is the misses term (regions opened in the first seconds of load, 17–21 fresh opens per 3 h, 4–5 of 8 regions tainted vs our boot + 1), his movable fallback the breach term (12–17 M movable pages into non-movable blocks per run), evacuation recovers blocks but not regions; he pays no daemon CPU (1 s vs our 156 s per 3 h) but 4× kswapd reclaim; what replacing the scan by the exact index and the evacuation gate by the strict reserve would change; what could not be compared (scale, mixes) | `experiments/quick-suite/kernels/gigablock-2026-10-03/`, `guest/suite_giga.sh`, `host/{run-arm-giga.sh,giga_batch.sh,giga_table.py,giga_tables.sh}` | `ModelGaps.Sampled`, `ModelGaps.Combined` (`Rules.escape`) | `16-gigablock-comparison.md`, `16-gigablock-comparison-tables.md` |
| The exact index inside Rik van Riel's claim path, and his evacuation gate with our strict refusal (`gigablock-index` patches 1–5 on his tree, kernel `gigaidx`; arms `gigaidx…` / `gigastrict…`, tokens `noseed` / `relgate`; four host batches of four guests, his tree and the production form as controls in each): the misses term goes to zero (partial scans 106 → 0, 359 of 360 claims placed in the target gigablock, the first-seconds openings 4 → 1; the index exact against `/proc/pagetypeinfo` in back-to-back reads) but his tree stays above boot + 1 for a term `16` did not name — order-9 non-movable requests (the huge zero folio, reallocated ~160× per run) bypass his placement path (`order >= pageblock_order`) and his breaches strip the kernel-side lists of the whole blocks that would serve them; strict refusal without a watermark brings his region count to ours (3 by label, 5 clean regions) at 96× the direct reclaim and 9.7 % THP fallback (36 % memory-full, where the refused requests spill into `ZONE_DMA`); memory-full the index opens regions through 48 exact-empty verdicts at the storm start (his ⌈peak/r⌉ term with r the target's free blocks) and still ends 4 / 3 clean against his 7 / 0; seeding off and the release path made reachable from the poll change nothing with headroom (240 blocks returned in 23 k passes) and cost regions memory-full, where his seeding is the only reserve the tree has (48 → 56 → 77 exact empties, 4 / 5 → 5 / 6 → 7 / 8 regions); `16`'s breach proxy corrected (his `movable_added_marked` is an LRU-add counter) | `experiments/quick-suite/kernels/gigablock-index/`, `guest/{suite_gigaidx.sh,gigaidx_index_check.sh}`, `host/{run-arm-gigaidx.sh,gigaidx_batch.sh,gigaidx_driver.sh,gigaidx_tables.sh,gigaidx_index_check.sh,gigaidx_index_pairs.py,giga_table.py}` | — (measures the misses and breaches terms of `Rules.escape` / `ModelGaps` on his tree) | `17-gigablock-index.md`, `17-gigablock-index-tables.md` |
| The eBPF hook surface built: the placement policy as a BPF `struct_ops` object (`steer-bpf` patch 13; `pick_tainted` / `pick_clean` / `pick_movable` / `pick_compact` over kernel-built candidate lists; completeness, the reserve, R4 and the refusal semantics enforced in the kernel regardless of the program; built-in = the fixed rules as the same callbacks); a program reproducing the fixed policy and one choosing differently; verification against the fixed-C kernel region for region and counter for counter (12.0 M program decisions, `differs 0`; the alt policy admissible under 197 M refusals); the hook's cost under `zone->lock` (~190 ns vs 48 ns per movable pick, 0.007 % of the machine) | `experiments/quick-suite/kernels/steer-bpf/`, `bpf/` (programs, loader), `guest/suite_bpf.sh`, `host/{run-arm-bpf.sh,bpf_batch.sh,bpf_table.py}` | `Proposal.Admissible`, `admissible_choice`, `refuse_admissible`; `ModelGaps.Sampled.Complete` | `21-bpf-hook.md` |
| Four proof items in Lean (2026-11-04): the kernel's counters refine the bin model (slot = whole pageblock, the events the counters name, tainted ≤ boot + ⌈peak/r⌉ + 2·unforced + fresh_reserve_miss + viol; the strict kernel by enforcement; `mov_breach` is *not* an upper proxy of β — counter-model); `WF` and the pcp lists as trace-level invariants (`reachable_wf_hygiene`); the review thread's flurry at block granularity and the rule that prevents it; D.14's stale list index as a counter-model; the movable-demand bound (true for any rule, vacuous at full memory; zero breaches below a threshold; above it the breach count is the parameter) | `specs/MMSpecs/MMSpecs/{Refinement,LinuxReach,BlockModel,PcpHazard,MovableDemand}.lean` | `Refinement.ktrace_bound`, `ktrace_strict_exact`, `movBreach_not_proxy`; `Linux.reachable_wf_hygiene`; `BlockModel.flurry_explodes`, `pack_bound`; `Linux.pcp_stale_can_pollute`; `Combined.taint_bound_total_demand`, `taint_bound_escape_demand`, `movable_peak_not_determining` | `20-model-refinement.md` |
| The watermark's parameters swept and the production form's third runs (2026-11-04): `vm.steer_wm_blocks` 8 / 16 / 64 against 32 on both mixes (containment identical, kcompactd CPU monotonic −16 % … +19 %, requester side within one arm's spread), the trigger and the region defer as sysctls on a sweep kernel (the 40–53 % no-progress passes are cheap; the defer buys CPU by cleaning fewer blocks), third runs of the soft watermark, patch-9 strict and the control (all repeat), kswapd with 6/8 of RAM of page cache to lose (kswapd 0.64× the control's; the bill is the requesters' direct reclaim 8×, stalls 5.6×, THP fallback 4.6 % vs 3.8 %), churn-time THP latency sampled every 5 min (no sampler fallback vs 52; worst 128-fault sample 34 vs 168 ms), the alone-vs-concurrent pair; every default stays | `experiments/quick-suite/` (`kernels/steer-wm/sweep/`, `guest/suite_wm18.sh`, `host/wm18_{batch,plan,tables}.sh`, `host/wm18_extra.py`) | — | `18-watermark-sweep.md`, `18-watermark-sweep-tables.md` |
| Scaling to a 64 GiB / 16 vCPU guest (61 `ZONE_NORMAL` regions): the bound's terms as N grows — boot grows with RAM and is the production form's whole taint (3 of 61 regions by page_owner, 58 clean, no region opened in 3 h), ⌈peak/r⌉ unpaid, the control's bounded free-list walk misses on lists 8× longer (`walk_miss` 51 → 30 regions opened in 2 s of the storm: the sampled-oracle term of `10` as a kernel counter) while the reserve rule keeps the production form at 0 misses; Rik's tree opens 15 regions in the first 2 s of load and his evacuation never runs, his visit budget cannot bind below 65 gigablocks; the kcompactd watermark pass never runs (an absolute 32-block floor the large zone never reaches: 23 s vs 189 s per 3 h), the strict refusal's direct reclaim becomes attributable (2.96 M pages vs 0 on the control); the memory-full pilot on the same three: production form boot + 1 (57 of 61 clean) vs 19 / 30 clean, but its THP fallback 3.37 % vs the control's 0.51 % with 278 M pages reclaimed directly and kswapd never woken — the strict refusal fails the zone from the fast path and the slow path finds the zone balanced (the cost that scaled badly; fix: redirect, not fail); the 64 GiB suite, host driver, capacity-gated batch and region-count-agnostic reader; two runs per arm and mix, every term reproduced (the pilot's second run saw the watermark pass fire at no visible cost and his evacuation gate open twice without changing the end state) | `experiments/quick-suite/` (`guest/suite_big.sh`, `guest/{geom_big.sh,zone_geom.py,region_census_big.py,probe_1g_big.sh}`, `host/{run-arm-big.sh,big_batch.sh,scale_table.py,scale_tables.sh}`, `results/*-64g/`) | `Refinement.ktrace_bound` instantiated at N = 61 (both hold; the control's loosely), `ModelGaps.Sampled` (the control's `walk_miss`) | `19-scaling-64g.md`, `19-scaling-64g-tables.md` |
| R5 evacuation prototyped (2026-11-05): kcompactd's inverted scanner pair (migration source = a tainted region's movable content, target = free pages of a clean region; `steer-wm` patch 14, `vm.steer_evacuate`, off by default) under the contract of 10 §3b — never a tainted target below r, never a clean region opened, non-movable requests may use the reserve — with a gate on the index's movable estimate, ≤ 8 passes of 4 blocks per wake, a split guard, per-block resistance marks, a clean-first whole-block pick; one batch per mix (production form ± evacuation on the same binary, soft watermark + evacuation, patch-10 control). Aged: the tainted region's Movable-labelled blocks wholly free at the quiet points (211 vs 161 whole free blocks, 1.8 k vs 15 k movable pages), the storm packs 50 more blocks into it and still opens one region — boot + 1 in all four arms, strict refusals identical (228 M), kcompactd +35 % (1.9 ms per block of inventory vs patch 10's 1.5), direct reclaim slightly up; pilot: a treadmill (THP faults retake every freed block; THP fallback 2.46 % vs 2.68 %, stalls 270 k vs 296 k — inside the arm's spread), soft + evacuation loses the count (80 opens, 6–7 of 8 tainted, THP fallback 8.2 %: no clean target to move into). Liveness: the gate cannot see movable pages inside non-movable-labelled blocks (all of the residue), THP moves when a clean whole block exists, 11 % of sweeps stuck. Default stays off | `experiments/quick-suite/` (`kernels/steer-wm/0014-*.patch`, `guest/suite_wm23.sh`, `guest/region_movable23.py`, `host/evac_{batch,plan,tables}.sh`, `host/evac_table.py`) | `ModelGaps.Sampled` (`MStep.evacuate`: invariants kept, liveness unproved) | `23-evacuation.md`, `23-evacuation-tables.md` |
| Does the THP rate decay? The control and the production form over 24 h (2026-11-05): the production mix's churn run for 86 400 s with a slow non-movable creep that mimics long uptime (`creep_resident.c`: 60 residents/h, 1–5 h lifetimes, 512 MiB mapped and touched once per 2 MiB = 256 PTE pages, 400 small files kept open, 4 idle threads — Rik's buildup pattern slowed down; ≈ 180 residents at the plateau), applied identically to both arms in one host batch; sampled every 15 min: the mix's own THP fault fallback share, a 128 × 2 MiB probe, polluted pageblocks by page_owner / kpageflags, free order-9/10 per migratetype, direct compaction and reclaim, daemon CPU, the steer counters. **Neither arm's THP rate decayed and the curves did not separate**: fallback share 0.06–0.09 % (control) and 0.05–0.13 % (production form) in every hour of the 24, probe 100 % in 85 / 94 of 96 samples (the control's 11 misses all after h 7, down to 65 %; the production form's one hard miss is the strict refusal: 0 THPs of 129 at h 16.4). Pageblock pollution saturated at 9.5 % of blocks on **both** arms once the resident population plateaued (h 6) and did not grow under 18 h of turnover (killing 178 residents freed 82 k non-movable pages but 10 of 390 blocks): steering + exact index, present in both, packs the creep densely at block level, so the production form's region-level rules change nothing a 2 MiB fault sees. The region count separated in the first hour: control 8 forced opens by h 1.5, 6 of 8 tainted, 2 clean by page_owner at the end; production form 0 opens for 12.9 h, then 1 (region 8 full to the reserve — the volume term), 3 of 8 tainted, **5 clean**, 0 breaches, 0 misses. Cost: kcompactd 70 s/h then 55 s/h after the third region (1 480 s = 1.7 % of a CPU; constant in time), requester-side cost flat in time but ×3.3 direct reclaim when the tainted count went 2 → 3; the control's direct compaction grew +15 % stalls/h over the day at constant 76 % success. The THP-rate argument for the production form over a steered control cannot be made from this mix at 8 GiB; its capability is the region census. Open: the same creep on an unsteered `base` kernel (Rik's comparison) | `experiments/quick-suite/` (`guest/suite_wm24.sh`, `guest/creep_resident.c`, `host/thp24_{batch,plan}.sh`, `host/thp24_table.py`; tokens `long`, `creep<N>`) | — (block-level density: `BlockModel.pack_bound`, `20` §3.1, is the statement the saturation instantiates) | `24-thp-decay.md`, `24-thp-decay-tables.md` |
| The strict refusal redirects instead of failing the zone (`steer-wm` patch 15 on the production form, kernel `steer10rd`, 2026-11-06; three sysctls, all default 0): `vm.steer_redirect` lets a refused movable request go on into the kernel's typed fallback under the reserve rule (the only unprotected blocks at a refusal are a tainted region's whole free non-movable blocks above r, which the pick could not see: 129–166 of them idle in the 64 GiB boot region while 16.7 M refusals failed the zone), with the same guard on the plain fallback path that ran unguarded when the Movable lists were empty (`mov_guard_refused`, 0 in the run that can read it); `vm.steer_wm_account` makes the high-order part of `__zone_watermark_ok()` — hence `pgdat_balanced()`, compaction's suitability and finish tests — count, for a movable caller, only whole blocks it may take (the kernel's CMA / highatomic discount; Johannes's `defrag_mode` balance pattern); `vm.steer_refuse_kswapd` wakes kswapd from a refusal. One same-batch memory-full pilot of four 8 GiB guests: **the same end state on every arm** (regions 3, 7, 8 by page_owner, 5 clean, 0 breaches, `index_check ok`); the **accounting** alone keeps the control's dynamics (0 opens in the churn, region 7 at the storm) and cuts THP fallback 2.73 → 1.70 %, direct reclaim 0.60×, stalls 0.59×, failed direct compactions 0.55× at the control's kswapd and kcompactd CPU — **recommended for the production form**; the **redirect** buys more (both parts: THP fallback 1.23 %, direct reclaim 0.24×, stalls 0.15×) but spends the tainted region's non-movable whole blocks on movable content down to r, so the non-movable side crosses the reserve, is refused 12–13 k times by R4, claims 1 400–1 700 blocks instead of 55 and opens region 7 at +121 s instead of +1 516 s — the production form's value had been staying far inside boot + ⌈peak/r⌉, which the redirect gives up; **not recommended in this form** (variants filed). At 64 GiB (three large guests, same mix) all three arms keep `19` §8's containment (3 forced claims, 59 of 64 clean, 0 breaches, 0 R4 refusals) while the control's third run is its worst reading (THP fallback 4.80 %, 312 M pages reclaimed directly, kswapd and the watermark pass never run, the boot region holding 164–172 unreachable whole free blocks at every sample); the redirect converts ≈ 250 of that region's blocks, `avail` falls, the watermark pass and kswapd start for the first time on this geometry and the bill falls by an order of magnitude (THP fallback 0.08 %, stalls 0.13×, kcompactd CPU down), both parts 0.09 % / stalls 0.013× / direct reclaim 0.02× — at no region cost on that guest, but the boot region ends with 154 blocks relabelled Movable. The accounting alone at 64 GiB (second batch, 2026-11-09, against the control's fourth run: 4.15 %, 301 M direct, kswapd never woken) gets THP fallback **0.03 %**, direct reclaim 0.011×, stalls 0.007×, 108 k of 123 k direct compactions successful, kcompactd at a third of the control's CPU — with the boot region's 512 labels untouched, 0 R4 refusals, 59 clean, 31 / 31 on the probe; both parts' second run reproduces the first and is not better than the accounting alone on any requester-side number. **The accounting is the fix; the redirect is not needed where it has targets and harmful where it has few** | `experiments/quick-suite/kernels/steer-rd/`, `guest/suite_wm26.sh`, `guest/suite_big26.sh`, `host/rd26_{batch,tables}.sh`, `host/rd26_table.py` | `Refinement.KRules.strict` (`relabel` clause: the redirect's claims are steps it admits; the fallback-path assumption the file made explicit is now code; the accounting is outside the model) | `26-refusal-redirect.md`, `26-refusal-redirect-tables.md` |
| **Production form v2** (2026-11-09): patch 15's watermark accounting joins the form (`vm.steer_wm_account = 1`, `vm.steer_refuse_kswapd = 1`, `vm.steer_redirect = 0`; patches 1–12 + 15 on the patch-12 tip, 13–14 not part of it; kernel `steer10rd`, arms `steer10rd…acct`), defined and restated in `14` §5, `15` §4 / §6, `00`, `AGENTS.md`, the README and `kernels/steer-rd/SERIES.md`; re-baselined against the first form in four same-batch pairs — the 8 GiB memory-full pilot (the second run of `26` §5's pair), the 64 GiB pilot (the accounting alone, `26` §9's missing run), and the 3 h production mix at 8 and 64 GiB (the mix `26` had not run). **Containment identical in every view on all four**: the same regions opened at the same moment by the same kind of request, 5 of 8 and 59–60 of 64 clean by page_owner, 0 breaches, 0 R4 and guard refusals, `index_check ok`, the boot region's idle whole blocks untouched. The requester's bill: 8 GiB pilot THP fallback 2.42 → 1.81 %, direct reclaim 0.57×, stalls 0.66×, failed direct compactions 0.49× (`26`'s 0.55–0.62× reproduced in direction, not as a fixed ratio); 64 GiB pilot 4.15 → 0.03 %, 0.011×, 0.007×, kcompactd at a third; 8 GiB production mix 0.048 → 0.006 %, stalls 0.35×, failed compactions 0.71×, kswapd reclaim 4.4× (17.8 M pages in 3 h at 2.2 s of CPU — the one number that wants a second run); 64 GiB production mix 0.028 → 0.00004 %, direct reclaim 0.010×, stalls 0.008×, failed compactions 0.017× — `19` §5's attributable cost gone, with the watermark pass still never running at that size (the balance test, not the pass, carries the reserve's view). kcompactd CPU unchanged or lower on every pair; the redirect stays off; nothing changes in the contract or the model (`26` §8). | first form (`14` §5.1), `26` §7, `19` §5 | `14`, `15`, `19`, `26` | `27-production-form-v2.md`, `27-production-form-v2-tables.md`; `host/v27_tables.sh` |
| `peak` quantified under datacenter-like workloads (2026-11-06): the one workload-supplied parameter of the bound measured by a page_owner census (gfp type, migrated records excluded, the instrument's own pages removed) under four 70-min arms on `base` — web tier (nginx + Python app tier + memcached under `wrk`: DjangoBench / Mediawiki stand-in) **4.6 % of RAM**, key-value store (memcached under `memcaslap`: TaoBench stand-in) **1.3 %**, build host (v7.3 `make -j8` + source churn: Rik's node) **9.1 %**, the suite's production mix **1.6 %**; steady state reached in every arm, peak within 4–12 % of it; the difference between 1.3 % and 9 % is reclaimable cache (dentries, inodes, buffer heads, ext4 metadata buffers allocated non-movable by `__getblk_slow` and hidden under `Buffers`): reclaimable share 87 / 58 / 25 / 23 %, the irreducible remainder 1.0–1.9 % of RAM in every arm. ⌈peak/K⌉ = 1 for every arm (boot + 1 = 3 of 8 under exact placement) where `base` tainted 8, 8, 6, 2 of 8 — Rik's "placement, not amount" at guest scale; ⌈peak/r⌉ with r = 32: kv and mix 4 of 8, web 8 of 8, build vacuous. Extrapolated to 256 / 765 GiB nodes under stated class-scaling rules: working-set caches keep every arm < 0.7 % of RAM (≤ 8 tainted by K, ≤ 68 by r on 765 regions); RAM-filling caches (the 53-day build host, Rik's 13.1 %) leave 701 / 661 of 765 capable by K and make r = 32 vacuous; the reserve that keeps ⅛ free is r* ≈ 77 blocks = 15 % of a region at either size — the reserve must be a fraction of the region, not 32 blocks. A 32 GiB build run (peak 3.2 % of RAM, ×1.41 for ×4 RAM, peak ∝ RAM^0.25) shows the reclaimable slab follows the working set and only the metadata buffer cache fills memory, up to the file system's metadata: Rik's 13 % is accumulation over weeks and cores. Production form under web: 0 regions opened, content in the 2 boot regions (`base` 8 of 8) at 15.5 M strict refusals and 2.2 M directly reclaimed pages; under build: 4 opened, 3 of them below the reserve (`fresh_reserve_miss`, the miss term, first non-zero strict run), bound vacuous as predicted | `experiments/quick-suite/` (`guest/{suite_peak.sh,peak_census.py,peak_sampler.py,peak_app.py}`, `host/{run-arm-peak.sh,peak_table.py,peak_extrap.py}`, `results/basepeak*/`, `results/steer10peak*/`) | `BinModel.taint_bound` and `Combined.taint_bound_general` evaluated with a measured `peak` (the parameter, not the theorem) | `22-peak-dcperf.md`, `22-peak-dcperf-tables.md` |
| **Rik van Riel's tree, the two error terms closed one at a time** (2026-11-18/19, `gigablock-index` patches 6–7, kernel `gigaidx` rebuilt): patch 6 routes `order >= pageblock_order` requests through the exact index (`vm.gigablock_index_whole`) — in six production runs 150–173 of the ~165 huge-zero-folio reallocations per run are placed in the target gigablock, the order-9 openings fall from ~20 fresh claims per run at +102 s to 3–12 at +11 s to +9 129 s, and those are lookups that found the target without any whole free movable block (the ⌈peak/r⌉ term with his r = 0, not a miss); with that request placed `ZONE_NORMAL` ends at boot + 0 by page_owner on the index and unseeded arms (4 of 4 runs; boot + 1 on the release arm, 2 of 2), 6 clean regions of 8 and 3 of 3 gigantic pages after compaction, the breaches remaining (838–1 089 whole blocks per run). Patch 7 ports our patch 15's accounting half to his strict refusal (`vm.gigablock_strict_account`: a movable caller's watermark view excludes his non-movable free pool, compaction's finish test follows, a targetless refusal wakes kswapd — the CMA / highatomic discount and Johannes Weiner's `defrag_mode` balance pattern): on the memory-full pilot in one batch with `giga`, `gigastrict` and our v2, all three `ZONE_DMA` regions stay closed (DMA `free_nonmovable` 0), `ZONE_NORMAL` boot + 1, 5 clean regions (our v2's count), refusals 83 M → 65 k, THP fallback 40 % → 1.19 % (his tree 2.56 %, ours 1.72 %), direct reclaim 0.20×, stalls 0.03×, 2 of 3 gigantic pages; the one region opened at the storm is the missing reserve. At 128 GiB / 32 vCPU (125 `ZONE_NORMAL` gigablocks, the whole host after a 410-min wait) his visit budget still does not bind — it counts mixed gigablocks only and his tree mixed at most 55 of 125 (41 at the end, 86 of 128 clean), partial scans 303 are the 4-walk budget as at every size, 50 regions open in the first 13 s (4 → 15 → 50 as N goes 8 → 61 → 125), 0 claims at the storm; binding it needs ≈ 192–256 GiB. Our v2 was **not** measured there: `STEER_MAX_REGIONS` = 64 switches steering off for a zone of 125 regions (`nregions 0`, 57 regions tainted by page_owner, 70 clean) — filed in `TODO.md` as the one gap on our side. | `experiments/quick-suite/kernels/gigablock-index/` (0006, 0007), `guest/{suite_gigaidx29.sh,suite_big29.sh}`, `host/{giga29_batch.sh,giga29_driver.sh,big29_batch.sh,giga29_tables.sh,giga_table.py}` | — (closes the misses term on his tree; the breaches term closes under `Rules.strict` at the accounting's cost) | `29-gigablock-opens.md`, `29-gigablock-opens-tables.md` |
| **The measurement opens closed** (2026-11-19, `28`): the six open measurement items of `TODO.md` finished — three from existing data and the source, three with new runs (batches D, V28A, A28, W28). Production form v2 reproduces on three more same-batch runs (containment identical, kswapd 3.1× on a stable volume, memcg kills 15 vs 11, no `walk_miss` recurrence), independently of what else the host runs (the alone run). The `misses` term is real on the first form — A28's `steer10agecaprsv32wmstrict-64g/run4` missed 13 times and opened 11 regions in the storm, bound held 4 + 0 + 13 ≥ 15 — and W28's `walk_steps` histogram on both kernels in one 64 GiB batch shows why: the exact index removes the choice error, the capped walk's find error is all-or-nothing in the chosen region's buddies on the walked list (4–7 on the 14 k list: 89 of 89 at the cap, on control and v2 alike; ≥ 8: 12 of 12 found), and what zeroes the term is patch 12's refusal (v2: 29 misses, 29 refused, 0 regions), not the reserve rule — `19` §4 corrected by addendum, `vm.steer_scan` stays 4096, the control stays a control. `nm_fill` counts every typed block (the doubt mixed the label and page_owner views); the watermark's unit stays r = 32 absolute; a refused THP fault already compacts by its gfp and v2's accounting made that real — 70 refused `hi` requests per hour fail at 64 GiB, at most 2 THP faults in 3 h, no burst in any v2 run. | `27` §10.1, `18` §9.1, `19` §4 addendum; `TODO.md` ticks | `ModelGaps.Sampled`, the refinement's `nm_walk_refused` witness (no Lean change) | `28-measurement-opens.md`, `28-measurement-opens-tables.md`; `host/w28_tables.sh`, `host/walk28_table.py`, `kernels/walkhist-debug/`, `guest/suite_wm28.sh` |
| **Redirect variants that keep the non-movable pool, and the reserve as a fraction of the region** (2026-11-19, `30`): `steer-rd` patch 16 (`vm.steer_r_relabel`, `vm.steer_redirect_boot`, `vm.steer_reserve_pct`, the `mov_guard_refused` split) and patch 18 (`vm.steer_redirect_whole`), four same-batch host batches. Item 1 (R1, R4, memory-full pilot): v2's accounting leaves nothing to gain in containment — boot + 1, 0 breaches, 5 clean regions in all eight arms — and the redirect's residual relief (THP fallback ≈ 0.6×, stalls ≈ 0.2×, direct reclaim ≈ 0.35×) comes entirely from the kernel's half-free block relabel at sub-pageblock orders, which no whole-block rule reaches (held counters 0; the whole-block-only redirect is v2 in every number: 0 claims in 124 M redirected refusals); relief and pool loss (the boot region's labels 444 → 234–254, the next region at minute 3–8 instead of the storm, 0.4–13 k R4 refusals) are one event; no variant is a candidate, the redirect stays off. Item 2 (R2 at 8 GiB on both mixes, B2 at 64 GiB): r = 77 (15 %) against r = 32 changes no containment number in any pair and costs the movable side at the strict refusal — pilot THP fallback 1.39 → 2.11 %, stalls 1.41×; production mix refusals 1.11×; 64 GiB refusals 5.2×, phase-5 THP probe 82 % before compaction — for a 2.4× denser packing within the same regions (`03`'s inverted density beyond what the count needs). **The reserve stays an absolute 32 whole pageblocks**: what it protects is the non-movable stream between refills, a volume in blocks, not a share of the region; `22` §6's r* ≈ 77 is the theorem's slack at 765 GiB, a proof item. Form unchanged; `vm.steer_reserve_pct` stays a tool. | `experiments/quick-suite/` (`kernels/steer-rd/0016-*.patch`, `0018-*.patch`, `guest/suite_wm30.sh`, `suite_wm30b.sh`, `suite_big30.sh`, `host/f30_{batch,plan,plan2,tables}.sh`, `host/f30_table.py`) | `Rules.reserve` (`ModelGaps.lean`): the model's `relabel` is a whole-slot event, the half-free claim path is below it; `taint_bound_reserve` in r | `30-redirect-variants-reserve-fraction.md`, `30-redirect-variants-reserve-fraction-tables.md` |
| **Evacuation's scanner and gate driven by the index, and liveness in Lean** (2026-11-19, `31`): `steer-evac` patch 17 (`vm.steer_evac_index`) walks only the blocks the per-region index says can hold movable content the pass may move (never a wholly free block, a non-movable-labelled block only with a recorded residue or on every 4th, deep, sweep), records the LRU folios met inside non-movable-labelled blocks (`mixed_pages`) and adds them to the gate's estimate, and counts the folios a migration round puts back by class; `Liveness.lean` states `Live` (the gate's preconditions with the pinned pages `p` explicit) and proves `evacuate_progress`, `evacuate_drains` (exactly `mov i − p` steps), its composition with `ReserveInv` and the tagged trace, and `sweeps_bounded` (progress in bounded sweeps unless pinned). One batch (R3: v2, v2 + evacuation as `23`, v2 + evacuation with the index, the first form): containment identical in all four (boot + 1 at the storm, 5 clean regions, 0 breaches); pfns scanned per page moved 91 → 31 (48 % of block visits skipped) at **unchanged kcompactd CPU** (254 s both, 17 µs per page moved: the cost is migration, not the walk); the gate now counts 65 % of the residue it was blind to (1 161 of 1 780 pages), which is 2.3 blocks under its 8-block threshold — file pages, 0 THP, 0 anon at the end of the index arm, the storm-opened region down to 101 movable pages; put-backs 73–78 % file pages with buffers (the jbd2-held class B), 17–20 % anon, 5–6 % plain file, **THP 0**, non-LRU 0, per attempt and transient; a tainted region's movable content can be removed, its label only by the relabel gate of `25` §6.2 (non-movable content keeps it). Evacuation stays off in v2; if on, with the index. | `experiments/quick-suite/` (`kernels/steer-evac/0017-*.patch`, `guest/suite_wm30.sh`, `host/f30_{batch,plan,tables}.sh`, `host/f30_table.py --evac`) | `ModelGaps.Liveness` (`Live`, `evacuate_progress`, `evacuate_drains`, `evacuate_drains_reserveInv`, `evacuate_drains_gtrace`, `sweeps_bounded`) | `31-evacuation-opens.md`, `31-evacuation-opens-tables.md` |

Follow-ups and their state: `TODO.md`.

## Proof status

`lake build` clean on 2026-11-03 (Lean 4 + Mathlib; last change to `specs/` on 2026-11-03:
`TypeFollowsContent.Step` restated, two docstrings corrected, see `review/codex-2026-11-03/triage.md` B8–B11;
`#print axioms` of every cited theorem: `propext`, `Classical.choice`, `Quot.sound` only,
`review/codex-2026-11-03/lean-axioms-2026-11-03.txt`). Proved, by module:

| module | theorems (bold = the ones the findings cite as results) |
|---|---|
| `Basic` / `Linux` (`01`) | `MT.fallbacks_*`, `Geometry.two_halfBlock`, `Zone.thpCapable_iff_no_pinned`, `polluted_not_thpCapable`, `movable_le_block`, `pinned_le_block`; `Linux.claim_leaves_at_most_half_movable`, `allocate_movable_pinned`, `expand_pinned`, `movable_alloc_preserves_thpCapable`, **`nofragment_alloc_label`** (label discipline under defrag_mode), **`steal_can_pollute`** (two-block witness), `label_of_head`, `claimBig_label`, `claimBlock_label`, `blockOf_eq_within`, `blockOf_range_big` |
| `LinuxHygiene` (`01` §5) | **`hygiene_invariant`** — one-step preservation of freelist hygiene by every `Linux.Step` *from a well-formed (`WF`) source state*; `WF` is a hypothesis, not a proved invariant of the step relation (it does not constrain the pcp lists; a trace-level statement is open, triage B9), including the merge loop of `__free_one_page` (`freeOne_hygiene_gen`, strong induction on the order), block claiming, HIGHATOMIC reserve/unreserve, pcp traffic and compaction moves; `dyadic_nested_or_disjoint`, `heads_disjoint`, `alloc_hygiene`, `relabelBlock_hygiene`, `setLabelRange_hygieneExcept`, `place_hygiene`, `buddyOf_cases`, `allocate_wf` |
| `FarachColton` (`03`) | `PMA.τ_mono`, `ρ_anti`, `free_cells_lower`; `Aging.layoutScore_le_one`; `Realloc.impure_persists` |
| `Patchsets` (`02`) | `TypeFollowsContent.firstStealFallback_not_movable`, `claim_to_movable_strict`, **`nonmovable_alloc_not_in_movable_block`** (label discipline *without* defrag_mode under the October 2026 rules, on the buddy paths — pcp-served pages are excluded by hypothesis; `TypeFollowsContent.Step` is since 2026-11-03 spelled out as `Linux.Step` with exactly `claimBlock` and `steal` replaced, so whole-block claims from a Movable list are in and the old threshold is out for movable requests too); `PcpOwnership.owned_block_label_stable`; `SPB.clean_gigaCapable`, `taint_only_when_unavoidable`; `BinModel.total_eq_sum_tainted`, `total_of_all_full`, `inv_init`, `total_update`, `tainted_update_pos`, `tainted_update_zero`, `tainted_update_le`, `inv_step`, `inv_steps`, **`taint_bound`**, `gigaCapable_bound`, **`base_can_scatter`** |
| `Proposal` (`04`) | `pstep_sub_step`, `psteps_sub_steps`, **`taint_bound_policy`**, `admissible_choice`, `refuse_admissible`, `canonical_admissible` |
| `ModelGaps` (`10`), top level | `le_add_ceil`, `nrTainted_mul_le_total` |
| `ModelGaps.Sampled` | `indexOracle_exact`, `sampleOracle_sound`, `obsTaintedHasSpace_iff`, **`sampledAdmissible_iff_admissible`**, `ostep_pstep`, `trace_psteps`, `missInv_mono`, `missInv_step`, `missInv_trace`, **`taint_bound_misses`** (tainted ≤ boot + ⌈peak/K⌉ + misses), `missCost_exact`, `trace_exact_zero`, **`taint_bound_exact`**, `taint_bound_exact_init`, `sampledCanonical_admissible`, `hideOnce_sound`, `πhide_sampledAdmissible`, `trace_s2`, `misses_s2`, **`sampled_bound_fails`** (two-region counter-model), `sampled_one_miss` (the weakened bound is tight) |
| `ModelGaps.MovableSide` | `reserve_K_mov`, `reserve_K_openFresh`, `msteps_m3`, **`movable_bound_fails`** (one movable page forces a fresh open under an exact oracle), `movable_step_violates_reserve`, `reserveInv_step`, `reserveInv_steps`, **`taint_bound_reserve`** (tainted ≤ boot + ⌈peak/r⌉ under R5 with reserve `r`, including `MStep.evacuate`), `minit_bounded`, `taint_bound_reserve_init` |
| `ModelGaps.Combined` | `indexOracleM_exact`, `obsTaintedHasSpace_iff`, `msampledCanonical_admissible`, `count_mono`, `total_ge_unbreached`, `ginv_step`, `ginv_trace`, **`taint_bound_general`** (tainted ≤ boot + ⌈peak/r⌉ + misses + breaches, any movable-side rule), `openBreach_zero`, `movBreach_reserve`, `gstep_reserve_breach`, `gtrace_reserve_breaches`, **`taint_bound_reserve_sampled`** (both gaps composed under R5), `missCost_exact`, `gtrace_exact_misses`, `taint_bound_reserve_policy`, `taint_bound_escape`, `escape_breach_clean_full`, `clean_full_movable_demand`, `π3_admissible`, **`escape_bound_fails`** (the breach term of the escape variant is needed and tight), `nrTainted_alloc`, `gstep_nrTainted_le`, `gstep_nrTainted_eq`, `gtrace_nrTainted_le` (tainted ≤ boot + fresh claims under any free gate), **`gtrace_nrTainted_eq`** (= under `freeNever`), `fresh_claims_bound`, `alloc_peak_total`, `gtrace_peak_eq_total` |
| `ModelGaps.Conservative` | `cstep_step`, `csteps_steps`, **`taint_bound_conservative`**, `cstep_nrTainted`, **`nrTainted_eq_claims`** (tainted = boot + fresh claims), `claims_bound` |
| `ModelGaps.Liveness` (`31`, added 2026-11-19) | `EvacGate`, `Live`, `Live.gate`, **`evacuate_progress`** (under `Live` the step is enabled and moves one page, `live` and `peak` unchanged), `MStepsN`, **`evacuate_drains`** (exactly `mov i − p` steps leave the pinned `p`), `evacuate_drains_reserveInv`, `evacuate_drains_gtrace` (no miss, breach or fresh claim), `Sweeps`, `sweeps_le`, **`sweeps_bounded`** (at most `mov i − p` productive sweeps while the pinned pages remain), `evacuate_drains_sweep` |
| `HookPolicy` (`21`) | `mem_candidates`, **`candPolicy_admissible`** (every program over the kernel-built candidate set is admissible: the hook's return type carries the obligation), `taint_bound_candPolicy`, `candidates_complete` (`Complete` at this level), `candidates_sound`, `clean_candidate_no_space` (a clean region is never offered while a tainted one has room), `candPolicy_choice` |
| `Refinement` (`20` §1, added 2026-11-04) | `pickIf_admissible`, `kstep_ginv` (one kernel event keeps `Combined.GInv`), **`ktrace_bound`** (tainted ≤ boot + ⌈peak/r⌉ + 2·(claim_fresh − claim_fresh_forced) + fresh_reserve_miss + viol over the kernel-level state, slot = whole pageblock), `strict_tags`, **`ktrace_strict`**, **`ktrace_strict_exact`** (the strict kernel with claim_fresh = claim_fresh_forced: boot + ⌈peak/r⌉, by enforcement), `ktrace_unforced_le_walkMiss`, **`ktrace_movBreach_le_viol`**, `ktrace_start_le_peak` (B5), `ktrace_nrTainted_le` / `ktrace_nrTainted_ge` (B6), **`movBreach_not_proxy`** (`mov_breach` is not an upper proxy of β: an escape trace with all three counters 0 exceeds the bound), `relabel_breaks_equality` |
| `LinuxReach` (`20` §2, added 2026-11-04) | `PcpOK` (pcp entries allocated, aligned, in zone, pairwise disjoint), `WF_of_agree`, `allocate_wf_of_used`, `pow_index`, **`expand_allocate_wf`**, `Covered`, `covered_of_used`, `place_wf`, `sibling_geometry`, `covered_merge`, `freeOne_pcp`, **`freeOne_wf`**, `freeOne_page_outside`, `alloc_step_facts`, **`step_wf_pcp`** (`WF ∧ PcpOK` preserved by every `Linux.Step`), **`reachable_wf_hygiene`** (`WF ∧ PcpOK ∧ Hygiene` in every reachable state — the trace-level statement B9 asked for; `Linux.Step` gained `NotOnPcp` on `freeDirect`, `pcpPut`, `migrate`) |
| `BlockModel` (`20` §3.1, added 2026-11-04) | `pack_convert`, `labelled_update_true`, `total_of_full`, `flurry_steps`, `flurry_nrLabelled`, **`flurry_explodes`** (R2 alone: n short-lived pages, peak 1, n labelled blocks — the review thread's scenario), `pinv_step`, **`pack_bound`** (block-level packing: labelled blocks ≤ ⌈peak/C⌉), `regions_le_labelled`, **`pack_region_bound`** |
| `PcpHazard` (`20` §3.2, added 2026-11-04) | `zP_wf`, `zP_hygiene`, `zP_pcpOK`, `step1`–`step3`, **`stale_index`**, **`pcp_stale_can_pollute`** (D.14: HIGHATOMIC reserve/unreserve under a pcp-held frame, then `pcpAlloc` pollutes under `ALLOC_NOFRAGMENT`), `zP3_invariants` |
| `MovableDemand` (`20` §4, added 2026-11-04) | `GTraceB`, `nrTainted_mul_K_le`, `dinv_step`, **`taint_bound_total_demand`** (any rule: tainted ≤ boot + ⌈(peak + M)/K⌉ + misses), **`escape_no_breach_below_threshold`**, **`taint_bound_escape_demand`** (β = 0 while M < (N − boot − ⌈peak/r⌉)·K), `πD_admissible`, `traceA`, `traceB`, **`movable_peak_not_determining`** |

*Addendum, 2026-11-04 (`20-model-refinement.md`):* `lake build` clean on 2026-11-04 with the five modules above
added; `#print axioms` of every theorem they cite: `propext`, `Classical.choice`, `Quot.sound` only (`20` §6). The
`LinuxHygiene` row's "`WF` is a hypothesis … a trace-level statement is open" is superseded by
`LinuxReach.reachable_wf_hygiene`; of the items "stated in prose, not in Lean" below, the block-granularity and pcp
models and the movable-demand bound are now in Lean (the pcp layer as a counter-model, ownership with pcp-level
merging still not modelled); D.14 in the review-threads list is covered by `pcp_stale_can_pollute`. One claim of
`15` §3 is withdrawn there by addendum: `mov_breach` is not an upper proxy of the model's breach count
(`Refinement.movBreach_not_proxy`); the strict kernel's β = 0 is by refusal (`ktrace_strict_exact`).

Open (`TODO(proof)`): none. Every `sorry` left in the project is a `PAPER` theorem
imported from the literature (`FarachColton.lean`: `PMA.pma_amortized_moves`,
`ContiguousObjects.classsort_O1_moves`, `Realloc.folklore_inv_eps`,
`Realloc.lower_bound_log_inv_eps`).

Stated in prose, not in Lean (`10` §4, `14` §2, `15` §8): liveness of evacuation (a tainted
region with room stays available while the worker keeps up) and of the kcompactd watermark;
a bound that charges movable demand directly instead of the breach count; a lifetime-driven
free gate (only needed for recovery claims no experiment has observed); the block-granularity
and pcp models (04 §8 items 2–3; `11` §5.2 measured the block-granularity gap).

What the kernel series verified empirically against the model: the per-region index is `Complete`
(`index_check ok`, 0 bad slots at every read, `walk_miss` 0; misses = 0 in `12`); `Rules.reserve`
gives breaches = 0 and boot + 1 (`11`, `14` strict arms); `Rules.escape` and the soft watermark
pay the breach term (`11` §3.2, `14` §4); tainted ≤ boot + fresh claims holds with room to spare
(`12` §3.2: `claim_fresh` 8 against 2 regions opened, because the churn gives opened regions back — the
*equality* of the conservative reading is not what the kernel shows, *(corrected 2026-11-03)*). The breach counters
are `mov_breach` plus `fresh_reserve_miss` (rules (i) and (ii)); zero of both is what makes a strict run a
`Rules.reserve` trace.

### Extension, 2026-11-04 (`25-hierarchical-contract.md`): the contract at L nested levels — design and proof only, not part of the production form

The one-level contract instantiated once per level of a nest (pages ⊂ 64 KiB ⊂ 2 MiB ⊂ 512 MiB, …), with the levels tied
together only by the fact that one page change moves one child in one bin of each level's view. Nothing here was built or
measured; the rows are kept apart from the table above so that the measured chain stays the measured chain.

| module | theorems (bold = the ones `25` cites as results) |
|---|---|
| `Hierarchy` (`25`, added 2026-11-04) | `Tree`, `HState`, `view` (the one-level `MState` at level `j`: bins = level-`(j+1)` units, slots = their children), `view_total`, `view_nrTainted`, `live_add_mov_le`, `live_add_mov_lt`; the shape lemmas `live_next_*`, `mov_next_*`, `card_filter_swap`; `HStep` (one page change with the one-level side conditions at every level it is visible at), `ginv_allocNM`, `ginv_allocMov`, `ginv_freeMov`, `ginv_freeNM`, **`hstep_hinv`** (`Combined.GInv` at every level is inductive for the hierarchical step), `htrace_hinv`, `start_hinv`; **`taint_bound_level`** (tainted_{j+1} ≤ boot_{j+1} + ⌈peak tainted_j / r_j⌉ + misses_j + breaches_j at every level), **`peak_chain`** (the peaks nest), **`taint_bound_chain`**, `ceil_ceil`, `ceil_add_le`, **`taint_bound_product`** (no errors, no lower boot taint: tainted_L ≤ boot_L + ⌈peak pages / (r_0 ⋯ r_{L−1})⌉), **`taint_bound_closed`** (every lower-level unit of boot taint, miss or breach costs at most one unit at the top); `strict`, `reserve_mov_of_whollyFree_parent` (the level-`k` movable allocation is checked only above `k`), **`hstep_strict_breaches`**, `hstep_exact_misses`, **`taint_bound_strict_exact`**, **`taint_bound_strict_product`**; **`hstep_level0`** (at level 0 every `HStep` is one `GStep` with the same tags: `taint_bound_general` is the L = 1 instance); `PathOK`, `HAdmissible`, **`pathOK_step`** / `hadmissible_step` (every admissible choice is a step of the contract), `CandPathPolicy`, **`candPath_admissible`**, `hadmissible_choice`, `refuse_hadmissible`, `mcandidates`, `adm_index_iff`, **`pathOK_iff_candidates`** (the hook's candidate list is a list of paths, one per level); **`Two.miss_needed`**, **`Two.breach_needed`** (two-level counter-models, `decide`-checked: the level-2 miss term and breach term are each needed and tight) |

`lake build` clean on 2026-11-04 with `Hierarchy` added; `#print axioms` of every theorem above: `propext`, `Classical.choice`,
`Quot.sound` only. What the kernel would have to enforce per level ((i)–(v) of `25` §2) and the three design points where the
composition is weak (`25` §6: the product of the reserves, the relabel as a movable landing, the pcp layer at the smallest
level) are design statements, not results.

## Points of contact with the live review threads

* The October 2026 objections (Weiner, Dev Jain) to "convert any movable block"
  are the R2-without-R3/R5 scenario; see `02-patchsets.md` §3 and
  `04-proposed-algorithm.md` §7. The series' answer: R3 with an exact index removes the
  observation error, and R5 — as a strict reserve kept by a background watermark — is what keeps
  the capacity the bound needs; without it the escape forms reproduce the objection (`11` §3.2).
* Research report §D lists 27 invariants (8 enforced in v7.3, 7 for the pcp buddy
  allocator, 9 for gigablocks, 3 compaction interactions); the Lean files cover
  D.1 (hygiene), D.2 (homogeneous large buddies), D.6 (fallback policy),
  D.9/D.12 (ownership, routing — abstractly), D.16/D.17 (placement follows
  content, strict movable conversion), D.22 (no placement-induced failure =
  refusal), and the packing bound that the report's §E open problems ask for.
  Not yet covered: D.3–D.5 (locking/accounting), D.14 (pcp vs conversion),
  D.20–D.21 (bounded hot-path work, supply headroom), D.23 (evacuation epoch
  liveness).
* A candidate for upstream independent of the proposal: `lru_add_drain_all()` at the top of
  `alloc_contig_frozen_pages()` (`13` §5.2, `kernels/probe-debug/`).

## Method notes

* All mailing-list facts were retrieved with `semcode` against the complete
  linux-mm archive (604,163 messages); message-ids are recorded in
  `research/linux-mm-patchsets.md` and the raw threads in `research/mail/`.
* The Lean models over-approximate the kernel (nondeterministic choice of free
  pages and claim orders); every safety property proved about them holds for
  the kernel, but liveness/performance claims do not follow from them.
* Experiments: one fresh guest per (arm, repetition) on its own qcow2 overlay, 4–6 guests at a time
  on the 72-core host; the arm name selects the kernel build and the sysctls (`experiments/quick-suite/README.md`).
  Cost figures are comparable only within a batch; counts per unit of work are not affected.
  Headline capability = clean regions by page_owner; the old hugetlb probe column is kept for
  continuity only (`13`).
