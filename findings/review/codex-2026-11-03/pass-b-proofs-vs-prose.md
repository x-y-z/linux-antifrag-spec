Read-only review completed. I did not run `lake`; I read the supplied axiom output and inspected the theorem statements, definitions, proofs, and relevant patch hunks.

Below, Lean filenames refer to `specs/MMSpecs/MMSpecs/`. Patch numbers refer to `experiments/quick-suite/kernels/steer-r5/`.

1. **The strict kernel does not enforce the theorem’s fresh-region reserve condition — HIGH**

   **Evidence.** [ModelGaps.lean:536–538](/home/ziy/workspace1/repos/MM-specs/specs/MMSpecs/MMSpecs/ModelGaps.lean:536) defines `Rules.reserve.openFresh` as `"s.mov i + r ≤ cfg.K"`. [Lines 897–901](/home/ziy/workspace1/repos/MM-specs/specs/MMSpecs/MMSpecs/ModelGaps.lean:897) require `"s.live i = 0 → R.openFresh s i"` on every non-movable allocation.

   But [patch 5:294–308](/home/ziy/workspace1/repos/MM-specs/experiments/quick-suite/kernels/steer-r5/0005-mm-page_alloc-R5-movable-side-reserve-for-the-steere.patch:294) searches for a reserve-qualified clean region, then executes `"atomic_long_inc(&steer_stat[STEER_FRESH_RESERVE_MISS]);"` and falls through to an unrestricted clean-region search. [Patch 7:293–300](/home/ziy/workspace1/repos/MM-specs/experiments/quick-suite/kernels/steer-r5/0007-mm-page_alloc-count-the-R5-reserve-in-whole-free-pag.patch:293) changes the preferred candidate’s test to whole blocks; it does not eliminate that fallback. Patch 9’s strict refusal applies to the movable picker ([lines 83–128](/home/ziy/workspace1/repos/MM-specs/experiments/quick-suite/kernels/steer-r5/0009-mm-page_alloc-strict-R5-reserve-refuse-instead-of-es.patch:83)).

   **What is wrong.** This contradicts [11:274–278](/home/ziy/workspace1/repos/MM-specs/findings/11-movable-reserve.md:274), `"The strict kernel is that rule at pageblock granularity"`, and [04:204–206](/home/ziy/workspace1/repos/MM-specs/findings/04-proposed-algorithm.md:204), `"the strict reserve makes breaches 0"`. The kernel can open a region below reserve while recording no `mov_breach`. The general theorem can accommodate such an opening through `openBreach`; the zero-breach reserve corollary cannot.

   **What would settle it.** A hard rejection on `fresh_reserve_miss`, or an explicit weaker kernel rule plus a correctly mapped `openBreach` counter. For the measured runs, inspect `fresh_reserve_miss` and record the selected region’s free-block count at every fresh claim. Zero misses in particular runs would establish a run-specific condition, not the universal implementation claim.

2. **Changing the slot from a page to a whole pageblock does not establish the claimed refinement — HIGH**

   **Evidence.** [ModelGaps.lean:481–507](/home/ziy/workspace1/repos/MM-specs/specs/MMSpecs/MMSpecs/ModelGaps.lean:481) says both kinds occupy `"the region's K slots"` and defines available space by `"s.live j + s.mov j < cfg.K"`. [Lines 813–818](/home/ziy/workspace1/repos/MM-specs/specs/MMSpecs/MMSpecs/ModelGaps.lean:813) use that arithmetic predicate for completeness and the exact oracle.

   [11:285–293](/home/ziy/workspace1/repos/MM-specs/findings/11-movable-reserve.md:285) instead concludes `"Whole blocks, not pages, are the slot"` and `"K in the model is therefore whole free pageblocks"`. [Patch 7:144–168](/home/ziy/workspace1/repos/MM-specs/experiments/quick-suite/kernels/steer-r5/0007-mm-page_alloc-count-the-R5-reserve-in-whole-free-pag.patch:144) explicitly assigns a fragment allocation cost zero: `"if (buddy_order < pageblock_order) return 0;"`.

   **What is wrong.** Neither proposed interpretation directly matches all formal transitions:

   - With page slots, fragmented free pages satisfy `live + mov < K` even when no claimable whole buddy exists.
   - With pageblock slots, `live` must count occupied or claimed blocks, not non-movable pages divided by 512. Mixed blocks, allocations within fragments, relabelling, and block reconstitution need an abstraction relation and corresponding transitions.

   Thus [12:188–199](/home/ziy/workspace1/repos/MM-specs/findings/12-region-index.md:188), `"misses is zero in the kernel, as Complete says it must be"` and `"K … is exactly that free capacity"`, do not follow merely from exact free-list accounting. `K` is fixed capacity in the formal configuration, not the instantaneous free-block count.

   **What would settle it.** A pageblock-state refinement defining `live`, `mov`, `peak`, and the treatment of mixed/fragmented blocks, proving that kernel events simulate `GStep`. A bound using `r = 32` blocks must use a numerator measured in those same modeled slots.

3. **`mov_breach` and the theorem’s breach budget count different threshold crossings — HIGH**

   **Evidence.** [15:50](/home/ziy/workspace1/repos/MM-specs/findings/15-synthesis.md:50) identifies `"breaches = mov_breach"`. [ModelGaps.lean:868–874](/home/ziy/workspace1/repos/MM-specs/specs/MMSpecs/MMSpecs/ModelGaps.lean:868) defines:

   > `s.mov i + r ≤ cfg.K ∧ cfg.K < s.mov i + 1 + r`

   and separately counts clean openings with `"cfg.K < s.mov i + r"`.

   [Patch 7:201–209](/home/ziy/workspace1/repos/MM-specs/experiments/quick-suite/kernels/steer-r5/0007-mm-page_alloc-count-the-R5-reserve-in-whole-free-pag.patch:201) increments the kernel counter when:

   > `steer_free_blocks[r] >= steer_reserve`  
   > `steer_free_blocks[r] < steer_reserve + cost`

   **What is wrong.** Both count crossing events rather than individual pages; the suspected per-page mismatch is **not** present. The actual mismatch is the boundary:

   - Lean crosses `mov > K − r`, independently of `live`.
   - The kernel crosses whole-free-block availability below `r`.
   - Lean’s accumulated budget also includes `openBreach`.

   Even in an ideal partition into slots, these are unequal. For example, at `K=10, r=3, live=2, mov=5`, one movable allocation reduces free slots from three to two, so the kernel-style counter increments; Lean’s `movBreach` remains zero. If non-movable allocations have already reduced free space below `r`, later movable growth can cross Lean’s boundary without crossing the kernel’s boundary at that step.

   **What would settle it.** A theorem bounding accumulated Lean breaches by the actual exported counters, including opening breaches, or instrumentation implementing the formal predicates. Equality cannot be assumed from the counter’s name.

4. **An exact index can still produce an inadmissible placement after a bounded walk misses — HIGH**

   **Evidence.** [04:204–206](/home/ziy/workspace1/repos/MM-specs/findings/04-proposed-algorithm.md:204) says `"the exact index makes misses 0"`. Yet [patch 4:364–378](/home/ziy/workspace1/repos/MM-specs/experiments/quick-suite/kernels/steer-r5/0004-mm-page_alloc-exact-per-region-index-of-free-buddies.patch:364) increments `STEER_WALK_MISS`, then takes `"get_page_from_free_area(area, fallback_mt)"`, sets `"*forced = false"`, and returns that page.

   [ModelGaps.lean:837–840](/home/ziy/workspace1/repos/MM-specs/specs/MMSpecs/MMSpecs/ModelGaps.lean:837) requires a selected region to be tainted whenever the oracle reports a tainted candidate. [Lines 858–859](/home/ziy/workspace1/repos/MM-specs/specs/MMSpecs/MMSpecs/ModelGaps.lean:858) charge a miss only when the observation reports none.

   **What is wrong.** If the index reports a tainted candidate but the capped walk misses it and returns a clean list head, the policy violates `MSampledAdmissible`. With the index retained as `obs`, `missCost` is zero—not one. Consequently, an unforced fresh claim on this path is not automatically the theorem’s oracle miss.

   [12:36–45](/home/ziy/workspace1/repos/MM-specs/findings/12-region-index.md:36) documents the fallback and reports `"walk_miss stayed 0"`, which supports the measured traces but does not establish a universal exact-policy implementation.

   **What would settle it.** Refuse/defer after a failed walk, use a directly addressable per-region candidate, or model the effective observation after the walk and retain its miss term. A targeted list arrangement with the only tainted buddy beyond both scanned ends would test this path.

5. **“3 + ⌈3.7⌉ = 7, met with equality” does not use the theorem’s measured `peak` — HIGH**

   **Evidence.** [15:46](/home/ziy/workspace1/repos/MM-specs/findings/15-synthesis.md:46) uses `"live reclaimable slab peaks at 3.7 GiB"` to claim equality. [00:71–73](/home/ziy/workspace1/repos/MM-specs/findings/00-overview.md:71) repeats it. The underlying measurement is explicitly a `"standalone 240 s storm"` with a warm pool ([07:95–106](/home/ziy/workspace1/repos/MM-specs/findings/07-steering-prototype.md:95)), measuring reclaimable slab.

   Formal `total` is `"∑ i, s.live i"` ([Patchsets.lean:350](/home/ziy/workspace1/repos/MM-specs/specs/MMSpecs/MMSpecs/Patchsets.lean:350)); `Bounded` requires `"s.total ≤ s.peak"` ([lines 357–359](/home/ziy/workspace1/repos/MM-specs/specs/MMSpecs/MMSpecs/Patchsets.lean:357)). The allocation update is `"max s.peak (s.total + 1)"` ([ModelGaps.lean:897–901](/home/ziy/workspace1/repos/MM-specs/specs/MMSpecs/MMSpecs/ModelGaps.lean:897)).

   **What is wrong.** The boot term counts initially tainted regions; it does not subtract their contents from `total`. The arbitrary-start theorem therefore uses a peak covering all modeled non-movable occupancy, including start-state content—not only reclaimable slab from a separate storm measurement. The empty-start `BinModel.taint_bound` cited in that row does not itself have a boot term ([Patchsets.lean:528–533](/home/ziy/workspace1/repos/MM-specs/specs/MMSpecs/MMSpecs/Patchsets.lean:528)).

   The same starting-state problem affects reserve instantiation: [ModelGaps.lean:1173–1175](/home/ziy/workspace1/repos/MM-specs/specs/MMSpecs/MMSpecs/ModelGaps.lean:1173) requires `0 < r`, `s₀.Bounded`, and `"0 < s₀.live i → s₀.mov i + r ≤ cfg.K"`. Boot count alone does not establish these.

   **What would settle it.** A same-run, same-unit peak covering the full modeled occupancy, with an explicit start-state mapping and reserve check. Alternatively, prove a separate theorem using incremental demand excluding boot content. The numerical result seven might survive that check; the supplied evidence does not establish equality.

6. **The no-free equality is promoted to a kernel-counter bound despite documented region reopens — HIGH**

   **Evidence.** [ModelGaps.lean:1250–1252](/home/ziy/workspace1/repos/MM-specs/specs/MMSpecs/MMSpecs/ModelGaps.lean:1250) proves equality specifically for `"GTrace freeNever"`. [Lines 1261–1265](/home/ziy/workspace1/repos/MM-specs/specs/MMSpecs/MMSpecs/ModelGaps.lean:1261) likewise require `freeNever` to bound fresh claims. With arbitrary frees, [lines 1239–1241](/home/ziy/workspace1/repos/MM-specs/specs/MMSpecs/MMSpecs/ModelGaps.lean:1239) prove only `"s.nrTainted ≤ s₀.nrTainted + f"`.

   [15:150–152](/home/ziy/workspace1/repos/MM-specs/findings/15-synthesis.md:150) nevertheless concludes `"the kernel's claim_fresh counter is the quantity the theorem bounds"`. In contrast, [12:206–209](/home/ziy/workspace1/repos/MM-specs/findings/12-region-index.md:206) explicitly reports regions becoming label-clean and `"claim_fresh (8)"` exceeding `"2 beyond boot"`.

   **What is wrong.** Equality is bookkeeping under a restricted transition system, not empirical evidence that kernel claims count distinct permanently tainted regions. Persistent residue does not imply that every modeled slot is never freed, or that label-based regions never reopen.

   Moreover, `tainted ≤ boot + fresh` and a bound on `tainted` do **not** imply an upper bound on cumulative `fresh`. The no-free model also changes peak accounting: [ModelGaps.lean:1279–1284](/home/ziy/workspace1/repos/MM-specs/specs/MMSpecs/MMSpecs/ModelGaps.lean:1279) obtains `peak = total` only with no frees and an initially equal peak and total.

   **What would settle it.** Separate bounds for current taint, distinct regions ever opened, and cumulative reopening events; then map each to a counter. A per-region claim/cleaning trace from `steer4agecap/run2` directly tests the claimed equality. [09:266–271](/home/ziy/workspace1/repos/MM-specs/findings/09-churn-residue.md:266) correctly calls permanence an assumption; the synthesis should preserve that qualification.

7. **Compaction’s reserve check is advisory, so “every path” enforcement remains unproved — MEDIUM**

   **Evidence.** [11:274–276](/home/ziy/workspace1/repos/MM-specs/findings/11-movable-reserve.md:274) claims enforcement on `"every path … allocation, pcp refill, compaction target"`. But [patch 8:33–39](/home/ziy/workspace1/repos/MM-specs/experiments/quick-suite/kernels/steer-r5/0008-mm-compaction-migration-targets-respect-the-R5-reser.patch:33) places the check after:

   > `if (cc->ignore_block_suitable) return true;`

   Its helper is explicitly `"Advisory, read without zone->lock"` ([lines 92–114](/home/ziy/workspace1/repos/MM-specs/experiments/quick-suite/kernels/steer-r5/0008-mm-compaction-migration-targets-respect-the-R5-reser.patch:92)). Formal `GStep.allocMov` requires `R.mov` in the actual source state ([ModelGaps.lean:905–908](/home/ziy/workspace1/repos/MM-specs/specs/MMSpecs/MMSpecs/ModelGaps.lean:905)).

   **What is wrong.** The displayed patch supplies a bypass and an unlocked eligibility check, not an atomic reserve-preserving transition. Whether surrounding isolation code closes those gaps requires confirmation. I am not claiming an observed violation or crash.

   **What would settle it.** The final compaction/isolation path showing a locked recheck or equivalent reservation, including `ignore_block_suitable` callers; otherwise, a concurrent allocation/compaction experiment recording the reserve immediately before and after isolation.

8. **`TypeFollowsContent.Step` does not implement its stated replacement of Linux’s rules — HIGH**

   **Evidence.** [Patchsets.lean:82–88](/home/ziy/workspace1/repos/MM-specs/specs/MMSpecs/MMSpecs/Patchsets.lean:82) calls the relation `"identical to Linux.Step except for the claim threshold and the steal fallback list"`, but `Step.base` accepts any `Linux.Step` subject to an event-wide condition excluding an available movable fallback for a non-movable allocation.

   The replacement constructors at [lines 90–104](/home/ziy/workspace1/repos/MM-specs/specs/MMSpecs/MMSpecs/Patchsets.lean:90) include only a sub-block `claimBlock` and filtered `steal`. The advertised result is [00:198](/home/ziy/workspace1/repos/MM-specs/findings/00-overview.md:198), `"label discipline without defrag_mode under the October 2026 rules"`.

   **What is wrong.**

   - The `base` guard can reject a valid **whole-block claim** merely because its fallback is movable. The guard does not distinguish stealing from relabelling claims, and there is no replacement `claimBig` constructor.
   - Conversely, old `Linux.Step.claimBlock` transitions remain admitted through `base` for movable requests, because the guard’s `mt ≠ .movable` conjunct is false. Thus the old threshold was not actually replaced for that direction.

   The positive label theorem is proved for this relation, but the claimed correspondence to the patched allocator is unsupported. It also explicitly excludes PCP-served allocations through `hnotpcp` ([Patchsets.lean:112–117](/home/ziy/workspace1/repos/MM-specs/specs/MMSpecs/MMSpecs/Patchsets.lean:112)); it is not a proof of every R2 path.

   **What would settle it.** Define unchanged constructors separately, replace the two affected constructors, and demonstrate both a whole movable-block claim by a non-movable request and rejection of an old-threshold movable conversion containing pinned content.

9. **`hygiene_invariant` is conditional one-step preservation, not an established reachable-state invariant — MEDIUM**

   **Evidence.** [00:196](/home/ziy/workspace1/repos/MM-specs/findings/00-overview.md:196) says hygiene is `"preserved by every Linux.Step"`. The actual theorem requires both `"WF z"` and `"Hygiene z"` for each step ([LinuxHygiene.lean:589–591](/home/ziy/workspace1/repos/MM-specs/specs/MMSpecs/MMSpecs/LinuxHygiene.lean:589)).

   `WF` constrains free heads and tails but not PCP consistency ([Basic.lean:286–291](/home/ziy/workspace1/repos/MM-specs/specs/MMSpecs/MMSpecs/Basic.lean:286)). `Step.pcpAlloc` requires only membership in `z.pcp` ([Linux.lean:283–285](/home/ziy/workspace1/repos/MM-specs/specs/MMSpecs/MMSpecs/Linux.lean:283)).

   **What is wrong.** The theorem is valid as stated, but its `WF` hypothesis cannot simply be propagated through arbitrary modeled traces. For example, the definitions admit a well-formed free order-2 buddy and a PCP entry pointing at one of its tail frames. `pcpAlloc` overwrites that tail with `used`, violating `WF`. A subsequent `reserveHA` can relabel the block containing that used frame ([Linux.lean:295–298](/home/ziy/workspace1/repos/MM-specs/specs/MMSpecs/MMSpecs/Linux.lean:295)), breaking the surviving large buddy’s uniform-label requirement ([Basic.lean:299–300](/home/ziy/workspace1/repos/MM-specs/specs/MMSpecs/MMSpecs/Basic.lean:299)).

   This is a model-domain issue, not evidence of a kernel bug.

   **What would settle it.** A strengthened state invariant connecting PCP entries to allocated, aligned, disjoint ranges, preservation of that invariant, and a trace-level hygiene theorem. Alternatively, describe the current result explicitly as one-step preservation assuming a well-formed source.

10. **The escape discussion turns necessary conditions and upper bounds into equivalences and exact predictions — MEDIUM**

   **Evidence.** [ModelGaps.lean:1385–1387](/home/ziy/workspace1/repos/MM-specs/specs/MMSpecs/MMSpecs/ModelGaps.lean:1385) proves that an escape-rule movable breach implies every clean region is full. [Lines 1397–1398](/home/ziy/workspace1/repos/MM-specs/specs/MMSpecs/MMSpecs/ModelGaps.lean:1397) then derive a lower bound on movable demand.

   But the docstring at [lines 1371–1375](/home/ziy/workspace1/repos/MM-specs/specs/MMSpecs/MMSpecs/ModelGaps.lean:1371) says no breach `"means the live movable content never reached"` that threshold. [10:173–174](/home/ziy/workspace1/repos/MM-specs/findings/10-model-gaps.md:173) says to expect the region count to exceed the bound `"by exactly that number"`.

   **What is wrong.** The proved implication is one-way. Reaching the demand threshold need not cause a breach: there may be no subsequent movable allocation, or the policy may refuse. Likewise, the theorem gives an upper allowance per breach, not a mandatory extra tainted region per breach.

   The concrete `escape_bound_fails` equality witness ([ModelGaps.lean:1442–1446](/home/ziy/workspace1/repos/MM-specs/specs/MMSpecs/MMSpecs/ModelGaps.lean:1442)) establishes attainability, not equality for every trace or kernel run.

   **What would settle it.** Replace the equivalence/exact-excess wording with the proved implications. A stronger inevitability statement would need explicit progress and allocation-demand assumptions.

11. **The hygiene module’s opening proof-status description is stale — LOW**

   **Evidence.** [LinuxHygiene.lean:6–8](/home/ziy/workspace1/repos/MM-specs/specs/MMSpecs/MMSpecs/LinuxHygiene.lean:6) says the merge-free side is `"proved for the non-merging case"` and refers to `"what remains"`. Yet [lines 483–492](/home/ziy/workspace1/repos/MM-specs/specs/MMSpecs/MMSpecs/LinuxHygiene.lean:483) prove the general merge-loop result by strong induction, and [lines 589–664](/home/ziy/workspace1/repos/MM-specs/specs/MMSpecs/MMSpecs/LinuxHygiene.lean:589) cover the complete step relation.

   **What is wrong.** The header understates the completed proof and contradicts the current proof-status table’s merge-loop description ([00:196](/home/ziy/workspace1/repos/MM-specs/findings/00-overview.md:196)).

   **What would settle it.** Update the module header to describe the existing conditional one-step theorem and general merge proof.

### Checked and found consistent

- **Axiom status:** the supplied [axioms.txt:1–35](/tmp/claude-13865/-home-scratch-ziy-research-1-workspace1/7d9f47ce-a29e-43cc-81be-3d7f1796929e/scratchpad/axioms.txt:1) lists only the stated standard axioms—or fewer—for its successful queries. Line 33 is the acknowledged wrong-name error; it is not an axiom report for `MMSpecs.Linux.hygiene_invariant`.
- **Four PAPER sorries:** the actual `sorry` bodies are at [FarachColton.lean:106](/home/ziy/workspace1/repos/MM-specs/specs/MMSpecs/MMSpecs/FarachColton.lean:106), [152](/home/ziy/workspace1/repos/MM-specs/specs/MMSpecs/MMSpecs/FarachColton.lean:152), [222](/home/ziy/workspace1/repos/MM-specs/specs/MMSpecs/MMSpecs/FarachColton.lean:222), and [231](/home/ziy/workspace1/repos/MM-specs/specs/MMSpecs/FarachColton.lean:231), matching [00:206–209](/home/ziy/workspace1/repos/MM-specs/findings/00-overview.md:206). I checked their status and labels, not their fidelity to the external papers.
- **Bin and policy bounds:** the empty-start qualifications, ceiling expressions, policy-choice closure, and admissible refusal match the formal statements ([Patchsets.lean:528–561](/home/ziy/workspace1/repos/MM-specs/specs/MMSpecs/MMSpecs/Patchsets.lean:528); [Proposal.lean:90–138](/home/ziy/workspace1/repos/MM-specs/specs/MMSpecs/MMSpecs/Proposal.lean:90)). Refusal is intentionally vacuously admissible; these are safety results, not allocation-progress guarantees.
- **Counter-models:** `sampled_one_miss` explicitly proves one miss and equality; `movable_bound_fails` proves the two-region failure; `escape_bound_fails` explicitly proves zero misses, one breach, two fresh claims, and equality ([ModelGaps.lean:470–473](/home/ziy/workspace1/repos/MM-specs/specs/MMSpecs/MMSpecs/ModelGaps.lean:470), [617–629](/home/ziy/workspace1/repos/MM-specs/specs/MMSpecs/MMSpecs/ModelGaps.lean:617), [1442–1446](/home/ziy/workspace1/repos/MM-specs/specs/MMSpecs/ModelGaps.lean:1442)). These justify the stated concrete tightness examples.
- **Miss meaning inside the model:** under sampled admissibility, a charged allocation must open a clean region while a real tainted candidate exists. Thus “fresh claims not forced” is correct *within the formal abstraction* ([ModelGaps.lean:149–152](/home/ziy/workspace1/repos/MM-specs/specs/MMSpecs/MMSpecs/ModelGaps.lean:149), [197–205](/home/ziy/workspace1/repos/MM-specs/specs/MMSpecs/MMSpecs/ModelGaps.lean:197)); the kernel mapping has the qualifications above.
- **General versus reserve theorem:** `GStep.alloc` does not require all tainted regions to be full. General admissibility is relative to `obs`; missed capacity is charged. `R.openFresh` becomes a hard reserve requirement specifically under `Rules.reserve`. The general proof intentionally does not need oracle soundness or restrictive movable rules ([ModelGaps.lean:1157–1176](/home/ziy/workspace1/repos/MM-specs/specs/MMSpecs/MMSpecs/ModelGaps.lean:1157)).
- **Reserve and evacuation results:** `r=K` yields the stated restrictions; exact observation removes misses; `Rules.reserve` removes formal breaches; evacuation preserves the invariant without proving liveness ([ModelGaps.lean:587–598](/home/ziy/workspace1/repos/MM-specs/specs/MMSpecs/MMSpecs/ModelGaps.lean:587), [1128–1147](/home/ziy/workspace1/repos/MM-specs/specs/MMSpecs/MMSpecs/ModelGaps.lean:1128), [1310–1367](/home/ziy/workspace1/repos/MM-specs/specs/MMSpecs/MMSpecs/ModelGaps.lean:1310)).
- **Linux label theorem’s actual scope:** `nofragment_alloc_label` correctly includes a HIGHATOMIC alternative and excludes PCP delivery; `steal_can_pollute` is explicitly an existential two-block model witness ([Linux.lean:540–551](/home/ziy/workspace1/repos/MM-specs/specs/MMSpecs/MMSpecs/Linux.lean:540), [654–661](/home/ziy/workspace1/repos/MM-specs/specs/MMSpecs/MMSpecs/Linux.lean:654)). The latter should be read with the model’s explicit omission of claim-failure prerequisites ([Linux.lean:240–243](/home/ziy/workspace1/repos/MM-specs/specs/MMSpecs/MMSpecs/Linux.lean:240)).