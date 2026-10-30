# 10 — The two model gaps of the aging run, made explicit in the spec

Date: 2026-10-30. Spec: `specs/MMSpecs/MMSpecs/ModelGaps.lean` (new, imported from
`MMSpecs.lean`; `lake build` clean, no `sorry`). Evidence: `08-aging-run.md` §2.2, §3.2,
§3.5, §3.6. Design it refines: `04-proposed-algorithm.md` §2 (R5), §3.2–3.4, §4 (hook surface).

## 1. What the aging run showed and what the model assumed

`Proposal.taint_bound_policy` says: every admissible policy keeps tainted 1 GiB regions
≤ ⌈peak non-movable demand / K⌉. The aged prototype met its own contract and still tied
v7.3 at 7 of 8 regions, for two reasons that are assumptions of the model, not failures of
the theorem:

| gap | model assumption | kernel reality (`08`) |
|---|---|---|
| 1, the oracle | the policy sees the whole state; `taintedHasSpace` is the truth | `steer_pick()` sees 64 of ≈ 1 080 order-10 list entries; at +0.5–3 s of the churn none lay in the tainted region, the pick said "no admissible tainted region" and the fresh rule opened regions 4–7 once each (4–5 fresh claims per run, none later) |
| 2, movable content and K | `BinModel` has no movable allocations; a region's capacity for non-movable content is the constant K | K is the *free* capacity of a tainted region; page cache and anon churn consume it (memory-full pilot: 0 free order-9/10 buddies in `ZONE_NORMAL`, a fallback takes whatever reclaim or `munmap` just produced, in a random region) |

`ModelGaps.lean` states both as definitions, proves the counter-models on a two-region
configuration (`cfg2`: 2 regions, K = 2, everything closed by `decide`), and proves the
bounds that do hold.

## 2. Gap 1 — a policy that sees a sample (`ModelGaps.Sampled`)

**Definitions.** An observation is a per-region flag "a free buddy of the requested order
was seen here" (`Obs`), an oracle is `State → Obs`. `Sound obs`: a flag is raised only for
a region with room. `Complete obs`: every *tainted* region with room is flagged.
`Exact = Sound ∧ Complete`. `obsTaintedHasSpace obs s` is `taintedHasSpace` as the
policy sees it, and `SampledAdmissible obs π` is `Proposal.Admissible` with that
observed predicate in place of the true one — exactly what `steer_pick()` satisfies.
`sampledCanonical` is `Proposal.canonical` over the observed predicate (the prototype's
pick, abstractly); `sampledCanonical_admissible` is its contract proof.

Two oracles are given: `indexOracle` (the flag is "this region has room", what a per-region
index of free buddies gives) with `indexOracle_exact`, and `sampleOracle seen` (an
arbitrary "visited" predicate intersected with the truth, what a bounded list scan gives)
with `sampleOracle_sound` — and nothing more.

**(a) Exact oracle = the old theorem.** `sampledAdmissible_iff_admissible`: under an
exact oracle the sampled contract *is* `Admissible`. `taint_bound_exact_init` is then
literally `taint_bound_policy`; `taint_bound_exact` is the same bound from any
capacity-bounded start state, tainted ≤ boot + ⌈peak/K⌉.

**(b) Incomplete oracle breaks the bound.** `hideOnce` is a sound oracle that reports no
space in exactly one state, `live = (1, 0)` — the moment after the first page tainted
region 0, the two-region version of the sample missing region 8 at +0.5 s. `πhide` is the
sampled canonical policy with it; `πhide_sampledAdmissible` proves it keeps the sampled
contract. `sampled_bound_fails`: after two pages (peak 2, K = 2, bound ⌈2/2⌉ = 1) both
regions are tainted. `sampled_one_miss`: the trace has exactly one miss and meets the
weakened bound below with equality, so that bound is tight.

**(c) The bound that holds.** A *miss* is an allocation step at which some tainted region
has room but the observation shows none (`missCost`); `OStep`/`Trace` are `PStep`
and its reflexive-transitive closure tagged with the accumulated misses. The invariant
`MissInv b m`: with `b` boot-tainted regions and `m` misses, either no region beyond
`b + m` is tainted or the peak once exceeded the capacity of all but `b + m + 1` of them.
`missInv_step` is its preservation (a fresh open is paid for either by the miss counter or,
when the oracle hid nothing, by every tainted region being full); `taint_bound_misses`:

> tainted ≤ boot + ⌈peak/K⌉ + misses

for every sampled-admissible policy, from any bounded start state. With 4–5 misses on an
8-region guest this is vacuous, which is what `08` measured.

**Refinement obligation.** `Complete` is what the kernel's pick — or the candidate list the
hook surface of `04` §4 hands to `pick_tainted` — must satisfy for the exact bound: the
observation must be complete for "exists a tainted region with a free buddy of the
requested order". A per-region index of free buddies (per-region free lists, or a
per-region count of free order-≥ 9 buddies) meets it (`indexOracle_exact`); a bounded
sample of a zone-wide free list meets only `Sound`, and no `vm.steer_scan` short of the
whole list changes that once the list is a random permutation (`08` §3.2). For the eBPF
design this means `cands[]` must be *computed from an index*, not sampled from a list; the
hook itself can stay a filter/orderer over admissible candidates.

## 3. Gap 2 — movable allocations consume K (`ModelGaps.MovableSide`)

**Model.** `MState` adds `mov : region → ℕ` (movable pages) to `live` and `peak`; both
kinds occupy the region's K slots, tainted still means `0 < live`, free capacity is
`K − live − mov`. `MStep R` has the steering steps of `BinModel` under an *exact* oracle
(`allocFresh` requires that no tainted region has room, `K ≤ live + mov` for every tainted
region) plus `allocMov`/`freeMov`, which change `mov` only. `Rules R` carries the
movable-side policy: `R.mov s i` (may a movable page enter region `i`) and `R.openFresh s i`
(which clean regions the fresh rule may open). `Rules.none` is v7.3 and the prototype.

**(a) Counter-model.** `movable_bound_fails`: under `Rules.none`, from empty, one
non-movable page taints region 0, one movable page fills it (1 + 1 = K), and the next
non-movable page finds no tainted region with room — so the exact, admissible fresh rule
opens region 1: two tainted regions, peak 2, bound 1. No oracle improvement helps; this is
the §3.5 pilot in two regions. `movable_step_violates_reserve`: the movable step of that
trace is forbidden by every reserve r ≥ 1 below.

**(b) R5 as a reserve.** `Rules.reserve r`: a movable page may enter a tainted region
only if r slots stay free after it (`live = 0 ∨ live + mov + 1 + r ≤ K`), and a clean
region is opened for non-movable content only if it has r slots free (`mov + r ≤ K`);
movable pages go anywhere in clean regions. `r = K` is the strong form of R5 — no movable
page in a tainted region, open only empty regions (`reserve_K_mov`, `reserve_K_openFresh`).
The invariant `ReserveInv r b`: capacities respected, every tainted region has at most
`K − r` movable pages (so when it is full, at least r of its pages are non-movable), and
the peak accounts for all but `b + 1` tainted regions at r pages each. `reserveInv_step`
proves it preserved by all five step kinds, and `taint_bound_reserve`:

> tainted ≤ boot + ⌈peak/r⌉

from any start state satisfying the invariant (`taint_bound_reserve_init` from empty). With
r = K this is the original bound. The honest reading of `BinModel.taint_bound` is therefore:
K was always *the capacity reserved for non-movable content*, and without a movable-side
rule that reserve is whatever the page cache and anon churn leave behind — in the pilot,
nothing.

The model also shows the cost of the rule: when every tainted region is full and every
clean region has fewer than r free slots, no non-movable allocation step is enabled at
all — the request must refuse (R4) or reclaim first. That is the regime of the pilot, and it
is where `04` §3.4's slow path ("reclaim/compaction to *produce* a block inside a tainted
region") has to act.

## 4. What remains

* The combined statement, tainted ≤ boot + ⌈peak/r⌉ + misses (sampled oracle *and*
  movable content). The two invariants have the same shape and the proofs compose
  mechanically; not written.
* The R5 variant "movable allocations stay out of tainted regions *while a clean region has
  room*" (`04` §3.3). Once every clean region is full it lets movable pages into tainted
  regions and the reserve invariant breaks; a bound for it needs movable demand as a
  parameter. Not modelled.
* Evacuation (`04` §3.4): a step that moves movable pages out of a tainted region restores
  the reserve; adding it to `MStep` is straightforward and keeps `ReserveInv`. Not written.
* Block granularity (the reviewers' scenario of `04` §7) and the pcp layer: still open
  items 2–3 of `04` §8.
* Kernel side: the per-region free-buddy index of `steer-oct2026` patch 4 (commit
  `c0ade5c`, `steer4` arms) is the `Complete` obligation made concrete — its debugfs check
  against the free lists is the soundness/completeness test of `indexOracle`; the
  movable-side reserve has no prototype yet.
