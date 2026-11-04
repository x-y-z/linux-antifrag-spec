# 10 — The two model gaps of the aging run, made explicit in the spec

Date: 2026-10-30 (second pass the same day: §3b; third pass: §3c). Spec: `specs/MMSpecs/MMSpecs/ModelGaps.lean`
(new, imported from `MMSpecs.lean`; `lake build` clean, no `sorry`). Evidence: `08-aging-run.md` §2.2, §3.2,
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

## 3b. Both gaps at once, evacuation, and the escape variant (added 2026-10-30, second pass)

`ModelGaps.Combined` puts a sampled oracle and a policy over the movable model and tags
every step with (misses, breaches): a *miss* is `Sampled.missCost` over `MState`; a
*breach* is a region whose movable content crosses the reserve line — a movable page
entering tainted region `i` with `mov i + r ≤ K` before and `> K` after (`movBreach`, one
per region, not per page), or a clean region opened with fewer than `r` free slots
(`openBreach`). `breached r s` is the set of tainted regions currently beyond their
reserve; the composed invariant `GInv` is `Bounded ∧ |breached| ≤ β ∧ (tainted ≤ boot + m + β
∨ (tainted − boot − m − β − 1)·r + 1 ≤ peak)`, and `ginv_step` proves it for all five step
kinds under *any* movable-side rule `R` (the rules only decide how large β gets). The one
theorem the rest are instances of:

> `taint_bound_general`: tainted ≤ boot + ⌈peak/r⌉ + misses + breaches.

Instances:

| rule / oracle | theorem | bound |
|---|---|---|
| `Rules.reserve r`, sampled oracle | `taint_bound_reserve_sampled` (item 1 of §4, done) | boot + ⌈peak/r⌉ + misses |
| `Rules.reserve r`, exact index, any admissible policy | `taint_bound_reserve_policy` | boot + ⌈peak/r⌉ |
| `Rules.escape r` (reserve, except that when every clean region is full a movable page may enter a tainted region) | `taint_bound_escape` | boot + ⌈peak/r⌉ + misses + breaches |
| `Rules.none` | `MovableSide.movable_bound_fails` | none |

Under `Rules.reserve` no step breaches (`gstep_reserve_breach`: the fresh rule's
`mov i + r ≤ K` makes `openBreach` 0, the movable rule makes `movBreach` 0), which is why
the breach term disappears. **Evacuation** (`MStep.evacuate`, `GStep.evacuate`: one movable
page moved from a tainted region into a clean region with room) keeps both `ReserveInv`
and `GInv`, so the background worker of `04` §3.4 can never break the bound; it is not
needed for the bound, its role is liveness (keeping a tainted region with room), which is
not proved.

**The escape variant** (item 3 of §4). The breach term cannot be dropped:
`escape_bound_fails` is a `decide`-checked trace on two regions with K = 3, r = 2, exact
index and the canonical admissible policy — one page taints region 0, three movable pages
fill clean region 1, the escape clause lets two movable pages into region 0 (the second
crosses its reserve: one breach), region 0 is now full with a single non-movable page, two
movable frees make room in region 1, and the next non-movable page has to open it: two
tainted regions at peak 2 against ⌈2/2⌉ = 1, and exactly boot + ⌈peak/r⌉ + breaches.
The extra hypothesis for the exact bound is therefore "no breach", and
`escape_breach_clean_full` + `clean_full_movable_demand` say what that costs in movable
demand: a breach happens only when every clean region is full, i.e. when the live movable
content is at least (regions − tainted)·K. So the escape variant keeps the reserve bound
exactly as long as movable demand stays below (regions − boot − ⌈peak/r⌉)·K; beyond that
each region it has to breach costs one more tainted region, and the kernel is back to
choosing between a movable allocation failure (reclaim) and a lost 1 GiB region.

**For the kernel session prototyping `vm.steer_reserve` (patch 5).** The model's
obligations are in the docstring of `Rules.reserve`; in short: (i) movable allocations,
evacuation targets and compaction migration targets may not take a tainted region below
`r` free slots (`live + mov + 1 + r ≤ K` before the page lands); (ii) the fresh rule may
open a clean region only with at least `r` free slots (`mov + r ≤ K`) — opening a nearly
full clean region is a breach even with an exact index; (iii) non-movable allocations may
use the reserve, that is what it is for. Under (i)–(iii) with an exact index the guarantee
is boot + ⌈peak/r⌉, so `r` is the unit of the bound: `r = K` is "no movable page in a
tainted region", `r = K/2` doubles the admissible region count for the same peak. If the
kernel implements the escape clause instead of failing movable allocations when every
clean region is full, count breaches (regions whose free space fell below `r` by a movable
allocation) and expect the region count to exceed the bound by at most that number — each breach may, but need
not, open a region (`escape_bound_fails` shows the equality can be reached; corrected 2026-11-03 from "by exactly").

## 3c. The conservative reading: a claimed slot is permanent (added 2026-10-30, third pass)

`09` §4.5: the kernel's unit of survival is the slab page, a claimed block stays
non-movable until the last long-lived object in any of its ≈ 500 pages dies, and after 3 h
of churn 55 of 55 residue blocks stayed pinned through every reclaim knob. `BinModel.free`
is therefore an optimistic step the evidence does not exhibit at the hour scale. The spec
now carries the reading in which it never happens, at both levels:

* **Bin-model level** (`ModelGaps.Conservative`): `CStep` is `BinModel.Step` without `free`,
  tagged 1 for a fresh open and 0 for a claim into a tainted region; `CSteps` sums the tags.
  `cstep_step` is the inclusion in `Step`, so `taint_bound` holds unchanged
  (`taint_bound_conservative`: frees only ever helped). `nrTainted_eq_claims`:
  **tainted = boot + fresh claims**, exactly, because a region once tainted never goes back;
  hence `claims_bound`: fresh claims ≤ ⌈peak/K⌉ from an empty zone. The bound of `04` is,
  under this reading, a bound on the steer counter `claim_fresh` of `08` §2.1.
* **General level** (`Combined`): non-movable frees are gated by a `FreeGate F`;
  `freeAlways` is the bin model, `freeNever` the conservative reading, and any `F` in
  between is a lifetime model ("the slot's last object died"). `GStep` carries a third tag,
  the fresh claim, and `GTrace` sums it. Every bound of §3b holds for every `F` (the
  proofs did not change: a free only shrinks the tainted set, `gstep_nrTainted_le`,
  `gtrace_nrTainted_le`: tainted ≤ boot + fresh claims under *any* `F`). Under `freeNever`
  it is an equality (`gtrace_nrTainted_eq`), the peak is the running total
  (`gtrace_peak_eq_total`: no peak probe is needed), and the general bound becomes
  `fresh_claims_bound`: fresh claims ≤ ⌈peak/r⌉ + misses + breaches.

Why the conservative reading and not a faithful one. A "pinned until an unrelated object
dies" step would be a free gate `F` that fires when the slot's last object dies; the model
cannot observe object lifetimes, so such an `F` would be an assumption, not a model, and
the theorems do not need it: the faithful model's traces sit between `freeNever` and
`freeAlways` (its frees are a subset of the bin model's), so every bound holds for it by
the same inclusion. The only property that would distinguish a faithful model from the
conservative one is regions becoming clean again, which is exactly what `09` did not
observe. Reading the aging run with it: the steer kernel's 4–5 fresh claims in the first
seconds are 4–5 regions for the rest of the run, which is the measured 7 of 8.

## 4. What remains

* ~~The combined statement~~ — done: `Combined.taint_bound_general` and
  `taint_bound_reserve_sampled` (§3b).
* ~~The R5 escape variant~~ — done with the breach term and its counter-model
  (`taint_bound_escape`, `escape_bound_fails`); the exact bound needs "no breach", which
  is a movable-demand condition (`clean_full_movable_demand`). A bound that *charges* the
  demand directly (tainted ≤ boot + ⌈peak/r⌉ + f(movable peak)) is not written: the breach
  count is the honest parameter, since the same movable peak breaches 0 or many regions
  depending on when frees happen.
* ~~Evacuation~~ — done as `MStep.evacuate` / `GStep.evacuate` (invariant kept); liveness
  of evacuation (a tainted region with room exists while the worker keeps up) is not
  stated.
* Block granularity (the reviewers' scenario of `04` §7) and the pcp layer: still open
  items 2–3 of `04` §8.
* A faithful lifetime model (a free gate driven by object lifetimes) would only matter for
  recovery claims (regions becoming clean again), which no experiment has observed; not
  written, see §3c.
* Kernel side: the per-region free-buddy index of `steer-oct2026` patch 4 (commit
  `c0ade5c`, `steer4` arms) is the `Complete` obligation made concrete — its debugfs check
  against the free lists is the soundness/completeness test of `indexOracle`; the
  movable-side reserve is being prototyped as `vm.steer_reserve` (patch 5, `steer5` arms)
  with the obligations listed in §3b.

### §4 addendum, 2026-11-04 (`20-model-refinement.md`)

* ~~A bound that charges the demand directly~~ — settled in `MovableDemand.lean`: it exists for any rule
  (`taint_bound_total_demand`: tainted ≤ boot + ⌈(peak + M)/K⌉ + misses along traces whose live movable content
  stays ≤ M) and is vacuous once M approaches the clean capacity; under `Rules.escape` with the exact index
  β = 0 whenever M < (N − boot − ⌈peak/r⌉)·K (`escape_no_breach_below_threshold`, `taint_bound_escape_demand`,
  `clean_full_movable_demand` at trace level); above that threshold two traces with the same (boot, peak, M) end
  with 2 and 1 tainted regions (`movable_peak_not_determining`), so the breach count is the parameter, as expected.
* ~~Block granularity and the pcp layer~~ — `BlockModel.lean` (`flurry_explodes`: R2 alone lets n short-lived pages
  label n blocks at peak 1; `pack_bound`: block-level packing keeps labelled blocks ≤ ⌈peak/C⌉; `pack_region_bound`:
  block packing alone bounds regions by blocks, the region rule is needed on top) and `PcpHazard.lean`
  (`pcp_stale_can_pollute`: D.14 as a three-step counter-model, `stale_index`). Ownership with pcp-level merging is
  not modelled.
* The kernel-to-model mapping of §3b's obligations is now `Refinement.lean` (`ktrace_bound`, `ktrace_strict_exact`);
  the kernel's `mov_breach` is *not* an upper proxy of β (`movBreach_not_proxy`): the strict kernel's β = 0 comes from
  the refusal, and the counter the escape kernel should keep is the number of movable landings that leave a tainted
  region below r (`viol`). Trace-level hygiene is `LinuxReach.reachable_wf_hygiene`.

