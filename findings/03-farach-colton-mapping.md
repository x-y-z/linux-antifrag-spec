# Mapping Farach-Colton et al. to physical page allocation

Source: `research/farach-colton-antifragmentation.md` (Parts C, D). Lean:
`specs/MMSpecs/MMSpecs/FarachColton.lean`.

## What transfers

| their result | Linux reading | consequence for the design |
|---|---|---|
| **Aging is usage, not fullness** (HotStorage'19; FAST'17: 2–62× slowdowns at low utilisation) | fragmentation by unmovable pages is driven by the *pattern* of kernel allocations (small, long-lived, scattered), not by memory pressure; van Riel's 9.2 h to 251/254 ranges confirms it | reason about placement *sequences*, not occupancy; evaluation must age the system (`05-experiments.md` aging run) |
| **Natural transfer size ≈ 4 MiB** (FAST'17): contiguity beyond NTS buys nothing | the analogue of NTS is the huge-page size: 2 MB blocks and 1 GB regions are the only contiguity units that matter | organise metadata and policy around blocks and regions, nothing finer or coarser (`Aging.TransferModel`) |
| **Dynamic layout score** as the aging metric | fraction of ranges that are huge-page capable, "now" and "after perfect compaction" | adopted as the primary metric (`Zone.nrThpCapable`, `SPB.gigaCapable`) |
| **Rewrite in batches / write-optimised relocation** (BetrFS) | compaction/evacuation should move whole blocks out of tainted regions in batches, asynchronously | background per-region worker, not per-allocation migration |
| **PMA density invariant** (P1): keep gaps *everywhere* so inserts move O(log² N) | for *movable* content this is what the buddy allocator + compaction already approximates; for *unmovable* content the invariant must be **inverted**: pack densely into few regions (`PMA.free_cells_lower` shows the PMA guarantees ≥ (1−τ_k) free cells per window — the opposite of what unmovables need) | two regimes: spread movable, pack unmovable |
| **Memory reallocation** (P6, FKSW'24/Jin'26): (1+ε) space with polylog(1/ε) expected moves | the moves budget is what compaction spends on movable pages; the Ω(log 1/ε) lower bound says *some* migration per update is unavoidable if space is to stay tight | accept a steady migration budget for movable content; do not try to avoid compaction, bound it |
| **Unmovable objects** (Linux variant, `Realloc.impure_persists`) | an unmovable object pins its block until it dies; cost of moving = ∞ | placement is the only lever; the objective is `nrImpure` (impure blocks), lower-bounded by `packingBound = ⌈U/B⌉` |
| **Contiguous objects / ClassSort** (P4): power-of-two classes, O(1) moves per update, offline defrag NP-hard | class-segregated regions (by size class *and* lifetime class) make packing trivial; do not aim for optimal defragmentation | region classes as a policy dimension (hook `pick_tainted`) |
| **Cost-oblivious reallocation** (P5): (1+ε)-footprint with O((1/ε) log 1/ε) cost without knowing the cost function | the "cost" of tainting a region is workload-dependent (how badly does this tenant want 1 GB pages?) | keep the policy independent of the cost model; expose the knobs through hooks |
| **Aggregate fragmentation** (Bender et al. 2026): allowing requests to be split into k pieces collapses Θ(log M) overhead to Θ(log_k log M) | kernel allocations that *can* be split (vmalloc, large kmalloc fallbacks, multi-page slabs) should be, rather than demanding high-order contiguity in tainted space | prefer order-0 placement inside tainted regions for splittable callers |

## What does not transfer

* Order preservation (PMA, list labeling) is irrelevant: physical pages have no
  logical order constraint.
* The adversary in P6 is oblivious; kernel allocation patterns are adaptive
  (e.g. slab growth reacting to our placement). Bounds must be worst-case or
  empirical, which is why the taint bound is stated in terms of the *peak*.
* File-system aging assumes everything is movable (rewrites). The Linux problem's
  defining feature is the unmovable class.

## The two ideas we adopt directly

1. **Packing invariant for unmovables** (inverse PMA): maintain
   `tainted ≤ ⌈peak_nonmovable / K⌉` (`BinModel.taint_bound`).
2. **Usage-aware placement**: lifetime/size classes as a policy dimension, since
   mixing short- and long-lived unmovables in one region is what makes `peak`
   bite (a region stays tainted until its *last* pinned page dies).
