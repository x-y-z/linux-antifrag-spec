# Project goal (read this first, every session)

**The goal is a formalized, specified, and bounded anti-fragmentation mechanism for the Linux
page allocator.** It is not a 1 GiB THP feature. The 1 GiB region is the unit of measurement
because it is the hardest contiguity case and the one that can be counted exactly; the
mechanism, the specification and the proofs are stated for any contiguity unit, and the same
contract at pageblock granularity is what 2 MiB THP needs.

What "formalized, specified, bounded" means here:

- **Specified**: an explicit contract between the allocator and the placement policy — when a
  non-movable fallback may open a clean region, what the movable side must respect, and what
  the kernel enforces regardless of policy. The policy itself is replaceable (an eBPF
  `struct_ops` hook); the contract is not.
- **Bounded**: a proved bound on how far non-movable memory spreads, stated in terms of live
  volume rather than event count (tainted regions ≤ boot + ⌈peak/r⌉ + misses + breaches, with
  both error terms zero under the strict rules). Lean 4 sources in
  `repos/MM-specs/specs/MMSpecs`, built clean with no `sorry` outside imported paper results.
- **Formalized**: the kernel's own counters refine the model, so a run instantiates the theorem
  by enforcement, not by observation.

## What it builds on

- **Practical basis — Johannes Weiner's patchsets**: freelist migratetype hygiene (v6.10, the
  model's base invariant), `defrag_mode` and its reclaim-storm fixes (v6.15+), and the per-cpu
  pageblock buddy allocator RFC (the proposal's fast path). His objection to the
  convert-any-block patch ("a flurry of short-lived unmovable allocations might explode the
  unmovable blocks") is what the contract answers, as a theorem.
- **Practical basis — Rik van Riel's patchsets**: the type-follows-content series of October
  2026 (closes the three paths that put non-movable pages into movable blocks; our `nosteal`
  reimplements its patch 4) and the GigaBlocks prototype (region as the unit of accounting,
  fill-tainted-first, the evacuation worker, refusal on the non-movable side). Our series
  replaces his budgeted scan with an exact per-region index and his movable fallback with a
  strict reserve; those two differences are the two error terms of the bound.
- **Theoretical basis — Martin Farach-Colton's papers**: the packed-memory-array density
  invariant (inverted for unmovable content: pack densely into few regions — the taint bound is
  that inverted invariant), the file-system aging result (a layout is aged by its usage pattern,
  not its fullness — hence hours-long aging runs and lifetime-aware placement as the hook's
  policy dimension), and the memory-reallocation bounds (some migration per update is
  unavoidable — hence a budgeted compaction worker rather than avoidance). Mapping in
  `repos/MM-specs/findings/03-farach-colton-mapping.md`; imported theorems in
  `FarachColton.lean`.

## Deliverables and where they are

- Entry point: `repos/MM-specs/findings/15-synthesis.md`; index with proof-status table:
  `findings/00-overview.md`; the proposal: `findings/04-proposed-algorithm.md`.
- Kernel series (patches 1–15 on v7.3, branches of `repos/linux`): exported under
  `repos/MM-specs/experiments/quick-suite/kernels/`; production form (v2, 2026-11-09,
  `findings/27`) = patches 1–12 plus patch 15 (`kernels/steer-rd/`, on the patch-12 tip; 13–14
  are not part of the form) with steering, exact index, reserve 32 whole pageblocks per tainted
  region, strict refusal, kcompactd watermark, and patch 15's watermark accounting on
  (`vm.steer_wm_account = 1`, `vm.steer_refuse_kswapd = 1`; the redirect off). The first form
  (kernel `steer10` = patches 1–10, so no strict refusal on its path; `findings/14` §5.1, `findings/28`) is its control.
- Experiments: `repos/MM-specs/experiments/quick-suite/` (README has arm tokens and pitfalls);
  one numbered finding per experiment; same-batch comparisons only for cost.
- Open items: `repos/MM-specs/TODO.md`. Upstream drafts: `repos/MM-specs/drafts/linux-mm/`.

## Rules for every session and brief

1. State the goal above in the first lines of every brief you write for another session, and
   frame every finding, overview and summary around it. Do not describe the work as "1 GiB page
   allocation"; describe it as the bounded anti-fragmentation mechanism measured at 1 GiB.
2. Keep the lineage visible: say what came from Johannes, what from Rik, what from
   Farach-Colton, and what this study adds (the contract and its proof).
3. Measurement rules: count regions opened (the kernel's `claim_fresh`), not residue pages;
   headline capability = clean-region count by page_owner; cost figures only within one host
   batch; commit only your own paths; never edit suite scripts while a guest runs them.
