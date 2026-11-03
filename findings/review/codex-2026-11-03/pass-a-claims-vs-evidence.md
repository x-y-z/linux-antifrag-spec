Read-only review completed. The principal containment counters largely reproduce; several headline interpretations do not. Paths below are relative to the repository root. I did not rerun Lean builds, boot kernels, or independently validate every proof.

1. **Controls and escape arms do retain clean Normal regions. — HIGH**

   **Evidence:** `findings/15-synthesis.md:119–120` says “against zero `ZONE_NORMAL` regions for every control and escape arm”; `findings/00-overview.md:150–151` repeats this. But `findings/13-1g-probe.md:195–196` explicitly reports “**0, 2 / 5**” for `steer4agecap` and “`steer7agecaprsv32`: **3 / 5**”. The watermark-soft rows in `findings/14-reserve-watermark-tables.md:479–483,495–499` likewise show three clean Normal regions at `p5-before`.

   **What is wrong:** This overstates strict reserve’s advantage over both the exact-index control and production escape arms. The raw `experiments/quick-suite/results/steer4agecap/run2/snap/p5-before.taint.json:1` confirms nonzero `po_nm_pages` only in regions 3, 4, 6 and 8: Normal regions 5 and 7 are clean. The contradiction is already inside note 13’s table versus its prose at lines 201–203; synthesis reproduces the incorrect prose without naming it.

   **What settles it:** Regenerate `probe1g_table.py` for each named arm at `p5-before`, and report the control/escape ranges separately by mix.

2. **The 3.7-GiB observation does not establish bound equality for both suite kernels. — HIGH**

   **Evidence:** `findings/15-synthesis.md:46` claims “3 + ⌈3.7⌉ = 7 … met with equality by both kernels”; `findings/00-overview.md:67–73` makes the same claim. The actual source, `findings/07-steering-prototype.md:93–106`, describes a “standalone 240 s storm on the `steer` kernel” with a “warm Reclaimable pool … from a previous storm”, ending at “967 k (3.7 GiB)”. Lines 148–149 assert that “any placement of 3.7 GiB … into 5 GiB … touches every region”.

   **What is wrong:** The conversion to approximately 3.7 GiB is sound, but this is one differently initialized steering experiment, not a measured peak for both suite arms. Moreover, 3.7 GiB fits in four 1-GiB regions; touching all five Normal regions does not follow from volume alone. Boot overlap, available capacity and other non-movable content must be accounted for. Note 07 itself allows “full or the bounded scan missed” at lines 138–139.

   I found the table and sampler script, but did not locate a retained raw standalone series under `results/`. `guest/storm_probe.sh:4,11` writes and prints `/var/tmp/storm_samples.txt`, without identifying an archived run.

   **What settles it:** Retained peak series for the corresponding base and steer suite runs, including total non-movable content, initial occupancy and per-region capacity. Until then, describe numerical agreement, not empirical verification of theorem equality or placement inevitability.

3. **The kernel’s cumulative fresh-claim counter is not the proved `freeNever` quantity. — HIGH**

   **Evidence:** `findings/15-synthesis.md:150–152` says “tainted = boot + fresh claims” and “the kernel’s `claim_fresh` counter is the quantity the theorem bounds”. `findings/00-overview.md:220–221` even says the equality “holds with room to spare”. However, `findings/12-region-index.md:206–209` states that regions become label-clean again and “`claim_fresh` (8) exceeds the regions opened (2 beyond boot)”.

   The theorem requires `GTrace freeNever` in `specs/MMSpecs/MMSpecs/ModelGaps.lean:1250–1265`. Its documentation explicitly says “the peak is the total ever claimed” at lines 1257–1259. For an arbitrary free gate, lines 1239–1241 prove only `nrTainted ≤ boot + f`.

   **What is wrong:** A theorem about permanent claims cannot automatically bound a kernel counter that counts reopening after relabelling/freeing. Nor is its cumulative “peak” interchangeable with measured peak live memory. An equality cannot hold “with room to spare”.

   **What settles it:** A refinement mapping from kernel relabelling, frees and reopening events into the formal state, with a precisely defined demand counter; otherwise retain the inequality and explicitly state the unproved correspondence.

4. **The empirical breach term omits fresh-opening breaches. — HIGH**

   **Evidence:** `findings/15-synthesis.md:50` identifies “breaches = `mov_breach`”. But `ModelGaps.lean:871–874` defines `openBreach` for opening a region with fewer than `r` free slots, and lines 897–908 charge both opening and movable-allocation breaches.

   The actual soft run has both: `experiments/quick-suite/results/steer10agecaprsv32wm/run1/snap/pA-aged.txt:129–130` reads:
   > `fresh_reserve_miss 4`  
   > `mov_breach 18053`

   Note 14 acknowledges those four misses at `findings/14-reserve-watermark.md:112`.

   **What is wrong:** `mov_breach` alone is not the complete formal error term described by the cited theorem. Relatedly, `14-reserve-watermark.md:198–199` says the theorem establishes a breach is forced “exactly when” clean regions are full. `ModelGaps.lean:1383–1398` proves a necessary condition and a demand lower bound, not that converse.

   **What settles it:** An explicit mapping including `fresh_reserve_miss`, with any overlap explained, and a corrected one-way statement of `escape_breach_clean_full`.

5. **The sole strict fresh claim is attributed to the wrong phase and task. — HIGH**

   **Evidence:** `findings/15-synthesis.md:88` calls it “the probe’s claim at 10 845 s”; `findings/14-reserve-watermark.md:105–106` calls it “the end-of-run 1 GiB hugetlb probe”.

   In `experiments/quick-suite/results/steer10agecaprsv32wmstrict/run1/suite.log:18`, phase 1 starts at `up=10843s`; phase 5 starts only at `up=11868s` on line 33. Decompressed `extfrag.raw.gz:143` records:
   > `stress-ng-dentr-4138320 … 10845.360152 … pfn=0x1cbc00 … alloc_migratetype=2 … change_ownership=1`

   For patch-9 strict run1, decompressed `extfrag.raw.gz:144` records the first region-7 claim at `10886.846727`, after its storm starts at `10885s` (`suite.log:16`).

   **What is wrong:** These are storm-time non-movable claims, not end-of-run probe claims; the patch-9 row also borrows the watermark run’s timestamp. The earlier account in `11-movable-reserve.md:253–255` correctly identifies the storm.

   **What settles it:** Join the first fresh-region trace event to each run’s phase boundaries and task. The existing files already settle these examples.

6. **“All were sampling misses” is stronger than the historical instrumentation supports. — HIGH**

   **Evidence:** `findings/15-synthesis.md:86` reports “(0: all were sampling misses)”. But `findings/08-aging-run.md:244–246` explicitly says the trace cannot show the free-list state at a fresh claim and requests a dump to confirm the mechanism.

   `experiments/quick-suite/results/steeragecap/run1/snap/pA-aged.txt:108–117` records `claim_fresh 5`, but contains no forced-fresh counter. Also, `08-aging-run.md:109` places the first region-5 claim at “+2570 s, order 9”, contradicting its prose at lines 154–159 that all fresh openings occurred within 0.5–3 seconds and took order 10.

   **What is wrong:** The five/four fresh counts are measured; zero forced claims and an exact miss count are not. Later exact-index results do not retroactively reveal the earlier instantaneous free lists.

   **What settles it:** An instrumented repeat recording all admissible tainted-region buddies at each fresh claim. Until then, label the miss attribution an inference and correct the timing exception.

7. **The corrected clean-region tool changes its migration exclusion between old and new runs. — MEDIUM**

   **Evidence:** `guest/region_taint.py:32–35` includes Unmovable, Reclaimable and HighAtomic allocations but excludes records beginning “Page has been migrated”. `host/probe1g_table.py:38–47` uses that `po_nm_pages` result when available, but otherwise uses `nonmovable_alloc.regions_1g`.

   `guest/pageowner_agg.py:29–38,53–56` shows that `nonmovable_alloc` includes migrated records; the separate `nonmovable_alloc_excl_migrated` excludes them. In `results/basecap/run1/snap/p5-after-compact.po.json:5,16`, the two region counts are respectively **4** and **3**.

   **What is wrong:** The same “clean regions” column gives four clean regions via the legacy fallback, versus five under the newer exclusion rule. This is an actual numerical difference, not merely terminology. Note 13 prescribes the inconsistent fallback at `13-1g-probe.md:169–173`.

   **What settles it:** Use the exclusion field consistently where present; regenerate both snapshot tags and explicitly mark runs lacking compatible data.

8. **The cost conclusions still make prohibited cross-batch comparisons. — HIGH**

   **Evidence:** `findings/15-synthesis.md:102–105` restricts cost comparisons to the 02:51 batch. Nevertheless, lines 125–127 state that the pilot doubles kswapd reclaim, doubles direct compaction and multiplies allocation stalls sevenfold.

   `findings/14-reserve-watermark.md:184` explicitly says the pilot controls and patch-9 runs ran “at other times under different host load”. Its §5 repeats cross-batch absolute comparisons at lines 191–193 and 207–208.

   **What is wrong:** These are presented as treatment effects despite the stated restriction. The accompanying “still 3–8× below the refusal alone” is also not true across all reported allocation-stall results: `14-reserve-watermark-tables.md:40–45` gives patch-9 counts **178238–1966551**, versus watermark-strict **240863**. One patch-9 run has fewer stalls.

   **What settles it:** Same-batch pilot control, strict-only and strict-plus-watermark runs, with work-normalized counters. Existing cross-batch totals can remain descriptive observations, not causal cost ratios.

9. **The throughput erratum replaces one bad comparison with an overbroad “<1.5%” conclusion. — HIGH**

   **Evidence:** `findings/15-synthesis.md:132–134` and `00-overview.md:133–135` say refusal changes work by less than 1.5%. `14-reserve-watermark.md:151–157` applies “within ±1.5%” to compiles, cache passes, tree cycles and anon rounds; lines 222–224 extend the conclusion to refusal “with or without the watermark”.

   The same-batch rows in `14-reserve-watermark-tables.md:12,15–18` report control tree cycles **2836**, versus **2966–3043** for strict watermark: increases of **4.6–7.3%**. Cache passes also vary by more than 1.5%. The batch membership at `14-reserve-watermark.md:86–91` contains no fully matched strict-only arm.

   **What is wrong:** Approximately 1.5% describes compiler counts, not every work measure, and does not isolate strict refusal without the watermark. The old table also swapped work attribution: `11-movable-reserve.md:238,241` assigns 137k to control and 88k to strict, while their raw `suite.log:9` and `suite.log:10`, respectively, show **88103** and **136702**.

   **What settles it:** Correct the swapped rows, report each work counter separately, and restrict the inference to the configurations actually run together.

10. **The cost summary mixes strict and soft CPU measurements and reports unmeasured zero CPU. — MEDIUM**

   **Evidence:** `findings/15-synthesis.md:113–125` describes the strict production form, then assigns it “190–213 s” and pilot “0.5–0.7%”. `14-reserve-watermark-tables.md:29–32` gives strict **189.0–190.9 s**; **212.8 s** belongs to soft. Pilot rows 57–58 give kcompactd **76.4 s soft**, **39.5 s strict**, and kswapd **65.0/52.2 s**.

   Additionally, `15-synthesis.md:98` reports strict-only pilot kcompactd CPU as **0**, whereas the source rows `14-reserve-watermark-tables.md:40–43` contain **—** for CPU and **0–1 wakes**.

   **What is wrong:** Missing schedstat is not zero CPU. For 1500 seconds × 8 vCPUs, strict pilot kcompactd is approximately **0.33%**, or **0.76%** including kswapd; neither interpretation yields the stated strict range. The production CPU range also includes another policy.

   **What settles it:** Keep strict/soft and kcompactd/combined CPU separate. Retain “unmeasured” for patch-9 CPU. The recorded schedstat files already settle the watermark values.

11. **Production and pilot THP fallback percentages use different denominators. — MEDIUM**

   **Evidence:** `findings/15-synthesis.md:88` reports **13.8–14.9%** of THP faults falling back, while line 98 reports **28–52%** for strict pilots. `14-reserve-watermark-tables.md:13–14,40–43` supplies the fallback and successful-allocation counts.

   Raw `results/steer9agecaprsv32strict/run1/snap/pA-aged.txt:83–85` reads:
   > `thp_fault_alloc 3980186`  
   > `thp_fault_fallback 549410`  
   > `thp_fault_fallback_charge 0`

   **What is wrong:** 13.8% is fallback/successful allocations. As a fraction of attempted faults it is `549410 / (3980186 + 549410)` = **12.13%**; run2 is **12.96%**. The pilot’s 28–52% instead uses fallback/(fallback + allocations). This also explains part of note 11’s “12%” versus note 14’s “13.8%” disagreement.

   **What settles it:** State one denominator and recompute every percentage. Preserve the raw counter pairs.

12. **“Exactly r free blocks at every sample” contradicts the sampler. — MEDIUM**

   **Evidence:** `findings/15-synthesis.md:120–121` says “pinned at exactly r free whole blocks at every sample”. But `14-reserve-watermark-tables.md:185–187` reports strict run1 region-8 values **42**, **64**, **47**; lines 202 and 210 report strict run2 values **173** and **147**.

   Raw `results/steer10agecaprsv32wmstrict/run1/age/sample-010.txt:63` ends with:
   > `55t[152]`

   **What is wrong:** The samples support a reserve floor, not constant equality. Note 14’s narrower wording, “at every sample where the zone is tight” (`14-reserve-watermark.md:108–109`), was lost in synthesis.

   **What settles it:** Report the observed minimum and range, distinguishing tight-zone samples from all samples.

13. **The synthesis incorrectly says note 08 lacks churn-phase data. — MEDIUM**

   **Evidence:** `findings/15-synthesis.md:81` says “08’s arms have no churn-phase split”; lines 85–86 therefore substitute whole-run costs.

   But `results/baseagecap/run1/snap/p0-boot.txt:54`, `pA-aged.txt:54` and `p5-before.txt:54` contain `pgsteal_direct` values **0**, **1619964**, **2611902**, respectively. Note 08 already documents the `pA-aged` snapshot at `08-aging-run.md:36–37`.

   **What is wrong:** Churn deltas are recoverable. The displayed 2.6–2.8 M range also pools the base and steer whole-run values into both rows rather than preserving arm-specific results.

   **What settles it:** Compute the same `p0-boot → pA-aged` deltas used for later kernels. The two base direct-reclaim deltas are approximately **1.44–1.62 M**, and steer **1.77–1.78 M** pages.

14. **Sample-size caveats and universal conclusions are inconsistent with the reported repetitions. — MEDIUM**

   **Evidence:** `findings/15-synthesis.md:106–108` says “Two runs per arm … containment numbers are identical across repetitions”; lines 179–180 again say “two runs per arm is what exists”. Yet its pilot rows 99–100 correctly specify **one** run per watermark arm, and its control rows 85 and 87 show differing region counts. `00-overview.md:163–164` repeats the blanket two-run caveat.

   Stronger generalizations include “nothing visible” paid by requesters (`15-synthesis.md:121–123`), “zero requester-visible cost” (`14-reserve-watermark.md:205–206`), and “more runs would not change the verdict” (`08-aging-run.md:237–239`).

   **What is wrong:** Observed strict containment repeats consistently, but that does not establish identical containment across all arms, equivalence of requester cost, or a future-run guarantee. The one-run pilot particularly needs its sample size retained beside its conclusions. The end-of-run THP probe also cannot establish latency equivalence throughout churn.

   **What settles it:** Qualify these as observations from two production runs and one watermark pilot run, distinguish strict from control variability, and use repeated same-batch runs with churn-time latency measurements for a cost-equivalence claim.

## Checked and found consistent

- **Completed-run counts match both §5 tables:** production arms have **2, 2, 3, 2, 2, 2** runs; pilot arms have **2, 4, 1, 1**. Every counted directory has a `DONE` marker and a terminating `suite done` log entry.
- **Containment values reproduce:** across all those runs, I checked `pA-aged` and `p5-before` fresh/forced counters and page_owner region sets. The strict rows’ **0 → 1 fresh**, **0 breaches**, and **3/2 → 4/3 label/page_owner regions** agree with the source tables.
- **Soft breach counts reproduce:** **18053**, **8362**, and pilot **4334** agree with raw snapshots; soft fresh counts **5 → 5**, **10 → 11**, and **122 → 122** also agree.
- **Recorded CPU arithmetic reproduces:** for example, strict production run1 schedstat changes from **221824** to **189025001632 ns** (`snap/p0-boot.cost.txt:41`, `pA-aged.cost.txt:41`), yielding **189.0248 s**. The other recorded watermark CPU values match their detailed table rows.
- **Configuration spot-check passed:** strict watermark run1 `env.txt:17–20` records reserve **32**, strict **1**, watermark **32**.
- **Modern clean-region computation is consistent:** the taint-based path counts non-movable allocation types with migrated records excluded; Normal means regions **4–8**. The inconsistency is the legacy fallback identified above.
- **Old-probe/content-free equality reproduces:** all **180 currently available paired end snapshots** checked agree numerically. This supports the historical 158/158 observation, although its original cohort is not enumerated.
- **Earlier numerical headlines have table sources:** the 1029/4 claims and packing results trace to note 07; the 6–17 forced claims and four-run region counts to note 12; the escape walk/breach figures to note 11. Note 06 supplies the overview’s 667→4 pollution, 73k stranded-page and 116× wakeup figures. I did not independently recompute every older headline from raw traces.
- **Proof-source spot-check passed:** the cited combined-bound and conservative-counter theorems exist. Executable `sorry` occurrences found were the four in `FarachColton.lean`; no build was run.