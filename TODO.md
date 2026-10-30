# TODO

Follow-ups noticed while running experiments; check off or move into a findings note when done.

## From the aging run (`findings/08-aging-run.md`, 2026-10-30)

- [x] **Per-region free-buddy index in `steer_pick`.** (patch 4, commit c0ade5c, `steer4` arms running 2026-10-30) The 64-entry sample of the order-10 free list
  misses the tainted region within 0.5–3 s of load and the fresh rule then opens every clean region once
  (4–5 fresh claims per run, none later). Replace the sample by per-region free lists or a per-region
  count of free order-≥9 buddies, rerun `steeragecap`; expected: fresh claims disappear, regions after
  the churn drop from 7 to 4 (boot + 1), 1 GiB probe recovers from 1/3.
- [ ] **Movable-side rule (R5).** Keep movable allocations out of tainted regions while clean ones have
  room, then rerun the memory-full pilot mix (`results/steerpackagecap/pilot-pressure`: anon up to 70 %
  + 3/8-of-RAM file), where even an exact pick has no free buddy in the tainted region to take.
- [ ] **Residue lifetime.** (in progress: `findings/09-churn-residue.md` session) Identify the ≈ 70 blocks / ≈ 10 MB of churn residue that taint four regions
  on every kernel (`page_owner_stacks.txt`; candidates: `__getblk_slow` buffer pages, kernfs/proc inodes,
  `alloc_slab_obj_exts`) and test whether a lifetime-aware `pick_tainted` (H5) changes the region count.
- [x] **Spec gaps (`Proposal.lean`, `BinModel.lean`).** (`ModelGaps.lean`, commit 016cf2b, `findings/10-model-gaps.md`) State the taint bound for an exact oracle and make
  the sampled pick a refinement obligation (a bounded sample is an oracle error the bound does not
  budget for); model movable allocations so that K = *free* capacity of a tainted region and R5 is what
  preserves "a tainted region with capacity exists".
- [ ] **Confirm the fresh-claim mechanism directly.** A debugfs dump of the order-10 Movable list by
  region at the first fresh claim (the trace only shows that no tainted candidate was in the sample).
- [ ] **Suite: phase 2 `stress-ng --exec` dies with SIGILL after 0.5 s** on this guest in every run
  (`stressor terminated with unexpected signal 4`), taking the fork/pthread stressors down with it; the
  gcc loop still provides the churn. Drop `--exec` or replace it with a shell exec loop (phase A already
  avoids it).
- [ ] **Suite: R3 pack arm makes 2× the claims during churn** (784–842 vs 382–398) with no end-of-run
  difference — check whether best-fit refill drains the typed pool's fuller blocks and empties it more
  often, or whether it is relabelling traffic worth avoiding.
