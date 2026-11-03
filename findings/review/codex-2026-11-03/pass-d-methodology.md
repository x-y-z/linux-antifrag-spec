Read-only review. I inspected the methodology, scripts, retained logs and selected snapshots cited below; I did not rerun guests or inspect every compressed dump. No files were modified.

1. **The “every control has zero clean Normal regions” headline is false — HIGH**

   **Evidence:** [15-synthesis.md:119–120](/home/ziy/workspace1/repos/MM-specs/findings/15-synthesis.md:119) says “against zero `ZONE_NORMAL` regions for every control and escape arm.” However, [13-1g-probe.md:195–196](/home/ziy/workspace1/repos/MM-specs/findings/13-1g-probe.md:195) reports `steer4agecap` with “0, 2 / 5” clean Normal regions and `steer7agecaprsv32` with “3 / 5.”

   The retained snapshots confirm exceptions: [steer4agecap/run3/p5-before.taint.json:1](/home/ziy/workspace1/repos/MM-specs/experiments/quick-suite/results/steer4agecap/run3/snap/p5-before.taint.json:1) records `"po_nm_pages": 0` for regions 5 and 7; [steer7agecaprsv32/run1/p5-before.taint.json:1](/home/ziy/workspace1/repos/MM-specs/experiments/quick-suite/results/steer7agecaprsv32/run1/snap/p5-before.taint.json:1) records zero for regions 4–6.

   **What is wrong:** The summary turns an advantage over particular controls into a universal separation contradicted by its own tables and raw data. The escape arm above matches the strict arm’s three clean Normal regions at this endpoint; that does not imply equal claim histories or reserve integrity.

   **What would settle it:** Regenerate the per-run clean-Normal table with `host/probe1g_table.py`, explicitly identify the comparison cohort, and reconcile §6/§7 and overview headline 12 with those rows.

2. **Page_owner cleanliness is a placement proxy, not demonstrated gigantic-page capability — HIGH**

   **Evidence:** [13-1g-probe.md:169–176](/home/ziy/workspace1/repos/MM-specs/findings/13-1g-probe.md:169) defines the headline as `"po_nm_pages == 0"` and calls the flushed probe “capability net of the transient journal pins.” [region_taint.py:30–35](/home/ziy/workspace1/repos/MM-specs/experiments/quick-suite/guest/region_taint.py:30) counts only owner records typed `Unmovable`, `Reclaimable` or `HighAtomic`, excluding migrated records.

   There is a direct counterexample: [13-1g-probe.md:270–281](/home/ziy/workspace1/repos/MM-specs/findings/13-1g-probe.md:270) calls regions “1, 2, 4, 5, 6 clean.” Yet [run2/p5-after-compact.p1g.flush.txt:3–11](/home/ziy/workspace1/repos/MM-specs/experiments/quick-suite/results/steer9agecaprsv32strict/run2/probe/p5-after-compact.p1g.flush.txt:3) reports region 4 failing migration and region 1 failing on `"PageReserved"` with `"owner: none"`; the three successful regions are 5, 6 and 2.

   **What is wrong:** Five owner-clean regions do not mean five usable regions, and three owner-clean Normal regions do not mean three obtainable Normal gigantic pages. Missing records and movable-typed pins are outside the predicate. Excluding genuinely free PCP pages is appropriate, but absence of an owner record does not establish that a page is free or migratable.

   Also, the premise that page_owner simply misses *all* pre-initialization allocations is too broad: [linux/mm/page_owner.c:885–899](/home/ziy/workspace1/repos/linux/mm/page_owner.c:885) skips reserved pages but explicitly registers other “early allocated” pages.

   **What would settle it:** Report owner cleanliness as its exact predicate, separately report reserved/missing-owner exclusions, and validate capability with per-region successful allocations. The existing traced run already establishes the distinction.

3. **A class-A/B stopping page does not establish that the rest of its region is clean — HIGH**

   **Evidence:** [13-1g-probe.md:261–264](/home/ziy/workspace1/repos/MM-specs/findings/13-1g-probe.md:261) states that a candidate failing on an anon/file page without `PG_lru`, or an ext4 buffer, “is a clean region that was busy.” But [13-1g-probe.md:33–39](/home/ziy/workspace1/repos/MM-specs/findings/13-1g-probe.md:33) says the scan “refuses the whole range at the first page” failing its predicate. [probe_1g.py:116–123](/home/ziy/workspace1/repos/MM-specs/experiments/quick-suite/guest/probe_1g.py:116) retains the stopping record using `setdefault('stopped_by', rec)`.

   **What is wrong:** An early transient obstruction can hide a later slab, page-table or reserved page in the same candidate. The trace identifies an observed failure mechanism, not an exhaustive classification of the entire region. Likewise, [probe1g_table.py:59–60](/home/ziy/workspace1/repos/MM-specs/experiments/quick-suite/host/probe1g_table.py:59) labels a page “ext4 bdev buffer page” from `mask.startswith('0x148c48')`; that allocation mask alone does not identify the filesystem or reference holder.

   **What would settle it:** Require an independent complete region census or eventual successful allocation before calling the region clean. For class B’s specific cause, retain mapping/inode identity and buffer-reference or migration-callback evidence, rather than only the GFP mask.

4. **The old-probe equality is reproducible, but its causal interpretation is not established — MEDIUM**

   **Evidence:** [13-1g-probe.md:155–163](/home/ziy/workspace1/repos/MM-specs/findings/13-1g-probe.md:155) claims equality in “158 of 158” snapshots and concludes that the probe “therefore tracked the content view.” However, [suite.sh:139–146](/home/ziy/workspace1/repos/MM-specs/experiments/quick-suite/guest/suite.sh:139) executes `probe.sh` **before** `snap.sh`; [probe.sh:16](/home/ziy/workspace1/repos/MM-specs/experiments/quick-suite/guest/probe.sh:16) allocates gigantic pages and then frees them before the census. The new passes also execute sequentially: [probe_1g.sh:91–98](/home/ziy/workspace1/repos/MM-specs/experiments/quick-suite/guest/probe_1g.sh:91), `"echo 0 > $H1"` followed by `asis`, `drain`, `flush`.

   **What is wrong:** The content census observes memory after an allocation/migration/free intervention. Equality therefore does not independently establish the pre-probe obstruction or isolate drain/flush effects from repeated attempts and elapsed time.

   I independently compared integer `hugetlb_1g_got_of_4` against `FREE + MOVABLE_ONLY` for all currently present paired `p5-before`/`p5-after-compact` files: **180/180 matched**. The cited [probe1g_table.py:30–83](/home/ziy/workspace1/repos/MM-specs/experiments/quick-suite/host/probe1g_table.py:30) displays columns; it does not compute/assert the published 158/158 statistic or preserve its cohort.

   **What would settle it:** Retain the original 158-file manifest and an explicit equality checker. For causality, collect pre- and post-probe censuses and compare repeated as-is attempts against drain/flush interventions from equivalent starting states.

5. **The `--exec` fix never reached the pilot or watermark suites — HIGH**

   **Evidence:** [TODO.md:38–41](/home/ziy/workspace1/repos/MM-specs/TODO.md:38) marks the problem fixed: “`--exec` dropped, shell exec loop added,” while explaining that SIGILL takes “the fork/pthread stressors down with it.” That fix exists in [suite.sh:105–109](/home/ziy/workspace1/repos/MM-specs/experiments/quick-suite/guest/suite.sh:105). But [suite_pilot.sh:127–130](/home/ziy/workspace1/repos/MM-specs/experiments/quick-suite/guest/suite_pilot.sh:127) and [suite_wm.sh:133](/home/ziy/workspace1/repos/MM-specs/experiments/quick-suite/guest/suite_wm.sh:133) still run `"--fork 4 --exec 2 --pthread 2 --vfork 1"`.

   Retained evidence includes [steer4agecap/run3/suite.log:16–17](/home/ziy/workspace1/repos/MM-specs/experiments/quick-suite/results/steer4agecap/run3/suite.log:16) and [steer10agecaprsv32wmstrict/run1/suite.log:20–21](/home/ziy/workspace1/repos/MM-specs/experiments/quick-suite/results/steer10agecaprsv32wmstrict/run1/suite.log:20): both announce 300 seconds of process churn, then report `"unexpected signal 4 'SIGILL'"`.

   **What is wrong:** The current reproduction scripts implement different phase-2 workloads. Importantly, the retained §5 aged cohort does **not** demonstrate a clean before/after-fix comparison: both base runs, both steer runs, all three patch-4 controls, both patch-9 strict runs, and all four watermark runs contain phase-2 SIGILL. The later same-batch control was rerun, but its phase 2 was still broken. Phase A remains separate and does not use `--exec`.

   **What would settle it:** A per-run script hash plus phase-2 completion/work counters, and matched control/treatment reruns using the same corrected script. Restrict current claims explicitly to the workload actually completed.

6. **The residue evidence does not prove that site segregation cannot help or that regions never recover — HIGH**

   **Evidence:** [15-synthesis.md:148–149](/home/ziy/workspace1/repos/MM-specs/findings/15-synthesis.md:148) says “No single site category cleans a block” and “only never opening it does.” Yet [09-churn-residue.md:138–140](/home/ziy/workspace1/repos/MM-specs/findings/09-churn-residue.md:138) explicitly reports one single-category block. The generated [g1/classify.md:518–524](/home/ziy/workspace1/repos/MM-specs/experiments/quick-suite/results/residue/g1/classify.md:518) says removing the other-inode category cleans **one** block; [classify.md:1632–1638](/home/ziy/workspace1/repos/MM-specs/experiments/quick-suite/results/residue/g1/classify.md:1632) says `vmap_area` alone accounts for **five** sole-category blocks after the final steps.

   **What is wrong:** The categorical statement is numerically false. More fundamentally, deleting a category from an already mixed layout does not simulate allocating categories into separate pools from the outset. Nor do short teardown experiments establish indefinite persistence: [09-churn-residue.md:275–285](/home/ziy/workspace1/repos/MM-specs/findings/09-churn-residue.md:275) admits two 15-minute experiments and that `echo 2` was “always after `echo 1`,” contradicting the synthesis’s [line 146](/home/ziy/workspace1/repos/MM-specs/findings/15-synthesis.md:146) “in either order.”

   **What would settle it:** Correct the single-category counts and tested ordering. Test segregation prospectively, and measure recovery over longer idle/teardown periods. The supported conclusion is that the tested interventions did not recover a region during the observed interval.

7. **Allocation-stack categories do not identify the surviving objects or eliminate observer effects — MEDIUM**

   **Evidence:** [09-churn-residue.md:164–172](/home/ziy/workspace1/repos/MM-specs/findings/09-churn-residue.md:164) attributes surviving slabs to mixtures of dead stressors and specific live tasks, then calls the remainder “permanent bookkeeping.” But [residue_classify.py:68–75](/home/ziy/workspace1/repos/MM-specs/experiments/quick-suite/host/residue_classify.py:68) classifies the page’s allocation stack by the first matching regex; it does not inspect live slab objects.

   [09-churn-residue.md:263–265](/home/ziy/workspace1/repos/MM-specs/findings/09-churn-residue.md:263) further concludes that because no block is solely stack depot, “the block and region counts stand.” The same note acknowledges that observer-induced “slab/vmalloc traffic is not separable” at [lines 281–282](/home/ziy/workspace1/repos/MM-specs/findings/09-churn-residue.md:281).

   **What is wrong:** Page allocation provenance is not the identity or lifetime of the last live slab object. Removing observed stack-depot pages retrospectively also cannot establish the layout that would have arisen without instrumentation: the observer can change allocation order and trigger claims.

   **What would settle it:** SLUB object-level allocation/free tracking or a slab-object inspection for the specific survivor claims; matched `page_owner=off` runs using claim counters and actual allocation probes for the observer question.

8. **The documented reproduction commands pass kernel stems where image paths are required — MEDIUM**

   **Evidence:** [15-synthesis.md:215–216](/home/ziy/workspace1/repos/MM-specs/findings/15-synthesis.md:215) and [README.md:91](/home/ziy/workspace1/repos/MM-specs/experiments/quick-suite/README.md:91) use `"KERNEL=steer10"`. But [run-arm-wm.sh:31–37](/home/ziy/workspace1/repos/MM-specs/experiments/quick-suite/host/run-arm-wm.sh:31) derives an image path only when `KERNEL` is empty, then runs `"sha256sum \"$KERNEL\""` and passes that value unchanged to `run.sh`. The latter requires a file at [qemu-img/run.sh:32](/home/ziy/workspace1/qemu-img/run.sh:32): `"kernel not found: $KERNEL"`.

   Separately, [11-movable-reserve.md:360–371](/home/ziy/workspace1/repos/MM-specs/findings/11-movable-reserve.md:360) says its commands are “literal,” but supplies strict arm names without `KERNEL`; [run-arm5.sh:30](/home/ziy/workspace1/repos/MM-specs/experiments/quick-suite/host/run-arm5.sh:30) does not strip `strict`.

   **What is wrong:** These commands do not select the documented build. The first treats `steer10` as a filename; the second derives `linux-steer9strict`.

   **What would settle it:** Use a full image path, or omit `KERNEL` when the wrapper’s token parser supports the arm. Check the resulting `kernel.txt` path/hash. The README already correctly documents the `run-arm5.sh` token limitation at lines 121–123.

9. **“Realistic churn” is not validated by the implemented aging workload — MEDIUM**

   **Evidence:** [15-synthesis.md:21](/home/ziy/workspace1/repos/MM-specs/findings/15-synthesis.md:21) calls it “realistic churn.” The proposed realistic aging tier in [research/workloads.md:484–499](/home/ziy/workspace1/repos/MM-specs/research/workloads.md:484) includes memcached, PostgreSQL, web serving, periodic git/build/network activity, and hourly compaction. [05-experiments.md:24–27](/home/ziy/workspace1/repos/MM-specs/findings/05-experiments.md:24) proposes 4–12 hours with those application workloads.

   The implemented [suite_wm.sh:91–106](/home/ziy/workspace1/repos/MM-specs/experiments/quick-suite/guest/suite_wm.sh:91) instead repeatedly runs stressors, compiles `int main(){return ...;}`, recreates one 20,000-file tree, and globally drops caches every fourth file read.

   **What is wrong:** This is a concrete synthetic fragmentation stress mix, but the application workload design does not validate its realism or production cost representativeness. In particular, repeated global cache dropping is a material workload intervention, not merely passive aging.

   **What would settle it:** A measured allocation/lifetime/reclaim profile showing correspondence to the proposed application workloads, or completed application-aging runs. Otherwise qualify “realistic” and “production mix” as names for this synthetic protocol.

10. **Host timing robustness is asserted more strongly than the recorded controls justify — MEDIUM**

   **Evidence:** [15-synthesis.md:102–106](/home/ziy/workspace1/repos/MM-specs/findings/15-synthesis.md:102) acknowledges 4–6 concurrent guests and 2× work variation, then says counts per unit of work “are robust.” [qemu-img/run.sh:40–50](/home/ziy/workspace1/qemu-img/run.sh:40) supplies `"-smp \"$CPUS\" -m \"$MEM\""` but no explicit hugepage backing configuration. [run-arm-wm.sh:35–44](/home/ziy/workspace1/repos/MM-specs/experiments/quick-suite/host/run-arm-wm.sh:35) records the guest kernel and launches QEMU without collecting host backing or scheduling measurements.

   **What is wrong:** The launcher does not establish whether guest RAM actually used host THPs, and the cited metadata does not resolve it retrospectively. Normalizing work counts does not by itself remove scheduling effects on allocation bursts, reclaim timing or overlapping workloads. This is an unverified robustness claim, not evidence that host THP caused the results.

   **What would settle it:** Per-run QEMU `smaps` backing information, host THP/reclaim counters and scheduling/load records, plus matched isolated-versus-concurrent runs. Until then, retain the same-batch restriction without claiming normalization makes counts invariant.

11. **The upstream summary drops the measurement qualifier and understates existing allocator policy — MEDIUM**

   **Evidence:** [15-synthesis.md:16–18](/home/ziy/workspace1/repos/MM-specs/findings/15-synthesis.md:16) says v7.3 places fallbacks “wherever the head of a free list happens to point,” citing “0 of 754 ranges free after 53 days.” The original retained mail, [B7…txt:25–31](/home/ziy/workspace1/repos/MM-specs/research/mail/B7-riel-2026-10-reliable-1GB-page-allocation-rfc-prototype.txt:25), says **“free of non-movable pageblocks”**; the failed eight-page allocation belongs to the separate 253-GB experiment.

   The retained design document is more precise at [gigablocks.txt:55–57](/home/ziy/workspace1/repos/MM-specs/research/mail/patchwork-raw/gigablocks.txt:55): fallback chooses by “free-block size, without considering which 1 GiB range contains it.” Existing defrag policy is described at [linux-mm-patchsets.md:565–569](/home/ziy/workspace1/repos/MM-specs/research/linux-mm-patchsets.md:565): whole-block claims and delayed steals after reclaim/compaction.

   **What is wrong:** “Free” ambiguously turns a pageblock-type census into an allocation-capability result. The allocator criticism should identify the missing **1-GiB-region preference**, while preserving its size/type/claim restrictions. Moreover, [00-overview.md:60–64](/home/ziy/workspace1/repos/MM-specs/findings/00-overview.md:60) contrasts the October type-hygiene RFC with packing/evacuation, while [linux-mm-patchsets.md:1559–1578](/home/ziy/workspace1/repos/MM-specs/research/linux-mm-patchsets.md:1559) explicitly identifies that RFC as the first stage of a larger plan containing both.

   **What would settle it:** Restore the original measurement qualifier; distinguish the October 6 prerequisite RFC from the October 4 GigaBlocks prototype; describe the experiment as testing that prerequisite stage, not the full upstream design.

**Checked and found consistent**

- **Phase A implementation:** The 10,800/1,500-second defaults, 900/150-second sampling, percentage sequences, alternating hugepage advice, fork/pthread loop, 40×500-file tree and fourth-pass cache drops match [suite_wm.sh:81–106](/home/ziy/workspace1/repos/MM-specs/experiments/quick-suite/guest/suite_wm.sh:81) and [11-movable-reserve.md:27–31](/home/ziy/workspace1/repos/MM-specs/findings/11-movable-reserve.md:27). The file sizes are fractions of reported `MemTotal`, so “2 GiB” is approximate.
- **SCALE and storm timing:** [suite.sh:8,25,94–103](/home/ziy/workspace1/repos/MM-specs/experiments/quick-suite/guest/suite.sh:94) implements the 512M cap and snapshots after the workers finish; the README correctly warns that these are survivors, not peak measurements.
- **Forced-claim counters:** Across the original four patch-4 aged runs, I checked **84 paired snapshot/sample reads**: `claim_fresh == claim_fresh_forced` everywhere. [12-region-index.md:242–246](/home/ziy/workspace1/repos/MM-specs/findings/12-region-index.md:242) correctly acknowledges that the 15-minute index samples do not reconstruct capacity at each event.
- **Old-probe correlation:** The current retained paired files give **180/180 numerical matches**, with the causal limitation in issue 4.
- **Strict watermark configuration:** [steer10agecaprsv32wmstrict/run1/env.txt:14–19](/home/ziy/workspace1/repos/MM-specs/experiments/quick-suite/results/steer10agecaprsv32wmstrict/run1/env.txt:14) records bits `65545`, reserve `32`, strict `1`, watermark `32`, matching the documented configuration.
- **Upstream provenance:** The 754-range/53-day observation is present in the retained van Riel mail; the research report correctly distinguishes the full GigaBlocks prototype from the staged type-hygiene RFC.