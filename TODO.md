# TODO

Follow-ups noticed while running experiments; check off or move into a findings note when done.

## From the aging run (`findings/08-aging-run.md`, 2026-10-30)

- [x] **Per-region free-buddy index in `steer_pick`.** (patch 4, commit c0ade5c, `steer4` arms running 2026-10-30) The 64-entry sample of the order-10 free list
  misses the tainted region within 0.5–3 s of load and the fresh rule then opens every clean region once
  (4–5 fresh claims per run, none later). Replace the sample by per-region free lists or a per-region
  count of free order-≥9 buddies, rerun `steeragecap`; expected: fresh claims disappear, regions after
  the churn drop from 7 to 4 (boot + 1), 1 GiB probe recovers from 1/3.
- [x] **Movable-side rule (R5).** (`steer-r5` patches 5–9, `findings/11-movable-reserve.md`, 2026-10-30) Keep movable allocations out of tainted regions while clean ones have
  room, then rerun the memory-full pilot mix (`results/steerpackagecap/pilot-pressure`: anon up to 70 %
  + 3/8-of-RAM file), where even an exact pick has no free buddy in the tainted region to take.
  Result: only the strict form (refuse) holds the bound; the escape form ties the control; the cost is THP and direct reclaim.
- [x] **Residue lifetime.** (`findings/09-churn-residue.md`, commit 910f930: slab pages pinned by live objects + vmalloc bookkeeping, 5–14 sites per block; no userspace knob and no site rule recovers a region — only not opening it) Identify the ≈ 70 blocks / ≈ 10 MB of churn residue that taint four regions
  on every kernel (`page_owner_stacks.txt`; candidates: `__getblk_slow` buffer pages, kernfs/proc inodes,
  `alloc_slab_obj_exts`) and test whether a lifetime-aware `pick_tainted` (H5) changes the region count.
- [x] **Spec gaps (`Proposal.lean`, `BinModel.lean`).** (`ModelGaps.lean`, commit 016cf2b, `findings/10-model-gaps.md`) State the taint bound for an exact oracle and make
  the sampled pick a refinement obligation (a bounded sample is an oracle error the bound does not
  budget for); model movable allocations so that K = *free* capacity of a tainted region and R5 is what
  preserves "a tainted region with capacity exists".
- [x] **Why does the 1 GiB hugetlb probe fail on regions with no non-movable content?** (`findings/13`, 2026-10-31: `pfn_range_valid_contig()` → `page_is_unmovable()` refuses a whole 1 GiB candidate on one page held in a per-CPU LRU folio batch — a reference and no `PG_lru`, invisible to every userspace census — before `alloc_contig_range()` would have drained it; a second class, ext4 metadata buffer pages the journal references, fails migration after isolation. Fix: `guest/probe_1g.sh` three-pass probe with per-candidate kprobe report, `host/probe1g_table.py`, headline = clean regions by page_owner; kernel patch `kernels/probe-debug/0001-*.patch` drains first.) (`findings/11` §3.4) After the
  suite's phases 1–4 the strict-reserve runs end with regions 5 and 6 free of any non-movable allocation and the probe
  still gets 1 of 3; `test_pages_isolated` fires only for the `ZONE_DMA` region, so `alloc_contig_pages()` refuses or
  fails those ranges before the isolation test, and no userspace per-page census shows why. Instrument the return path of
  `alloc_contig_range()` and fix the probe; until then read the region counts, not the probe.
- [x] **R5 as a high-order watermark instead of a refusal.** (done 2026-10-31, `findings/14`: as a complement to the refusal, yes — requester cost gone, kcompactd pays ≈ 0.25 % of the guest; as a replacement, no — the soft form breaches and ties the control when memory is full) (`findings/11` §5.3, §6) The strict reserve holds the bound but
  costs 12 % THP fallbacks, ~100× direct reclaim with kswapd idle and 25–35 % of the churn's throughput at 25 % headroom,
  because the mixes exhaust whole free blocks rather than free memory. Let kswapd/kcompactd balance on whole free blocks
  outside the tainted regions' reserve so that background compaction, not the requester, pays.
- [x] **Confirm the fresh-claim mechanism directly.** (superseded by patch 4: `claim_fresh == claim_fresh_forced` at every snapshot, `findings/12` §3.1; the remaining question is how empty the index was at each forced claim, `12` §4) A debugfs dump of the order-10 Movable list by
  region at the first fresh claim (the trace only shows that no tainted candidate was in the sample).
- [x] **Suite: phase 2 `stress-ng --exec` dies with SIGILL after 0.5 s** (fixed 2026-10-31: `--exec` dropped, shell exec loop added; no VM was running) on this guest in every run
  (`stressor terminated with unexpected signal 4`), taking the fork/pthread stressors down with it; the
  gcc loop still provides the churn. Drop `--exec` or replace it with a shell exec loop (phase A already
  avoids it).
- [ ] **Suite: R3 pack arm makes 2× the claims during churn** (784–842 vs 382–398) with no end-of-run
  difference — check whether best-fit refill drains the typed pool's fuller blocks and empties it more
  often, or whether it is relabelling traffic worth avoiding.
