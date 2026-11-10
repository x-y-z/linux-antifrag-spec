# 20 — Four proof items: the kernel-to-model refinement, trace-level hygiene, block granularity and the pcp layer, movable demand

Date: 2026-11-04. Lean: `specs/MMSpecs/MMSpecs/{Refinement,LinuxReach,BlockModel,PcpHazard,MovableDemand}.lean`
(new; `Linux.lean`, `LinuxHygiene.lean`, `Patchsets.lean` touched for one guard), imported from `MMSpecs.lean`;
`lake build` clean, no new `sorry` (the only `sorry` are the `PAPER` imports of `FarachColton.lean`);
`#print axioms` of every theorem named below: `propext`, `Classical.choice`, `Quot.sound` only (§6; `stale_index`
needs only `propext`, `Quot.sound`). Settles `TODO.md` "Formal refinement kernel → model" (B2, B3, B5, B6), "Lean,
trace-level hygiene" (B9), "Block granularity and the pcp layer" (04 §8 items 2–3) and "A bound that charges movable
demand directly" (10 §4). Commits on `main`: 3b357f0 (item 1), e29ac4f (item 2), 6510c94 (item 3), bf798d4 (item 4).

The one finding that changes a claim of `15` §3: **the kernel's `mov_breach` counter is not an upper proxy of the
model's breach count β** (§1.3). It counts a movable take that drops a tainted region from exactly r to r − 1 whole
free blocks; the model's breach is `mov` crossing K − r, which happens when the region's free blocks are already
below r. The two events never coincide in a step, and an escape-rule trace with `mov_breach = fresh_reserve_miss =
walk_miss = 0` exceeds boot + ⌈peak/r⌉ (`movBreach_not_proxy`). What makes β = 0 on the strict kernel is the
*refusal* (patches 9 and 12 enforce rules (i) and (ii)), proved as `ktrace_strict`; reading the counters as zero
never was the argument. `15` §3 is corrected by a dated addendum, not rewritten.

## 1. Item 1 — the kernel's counters refine the bin model (`Refinement.lean`; B2, B3, B5, B6)

### 1.1 The kernel-level model

**State** (`KState`): per 1 GiB region, `nm` = pageblocks the kernel labels non-movable (`steer_nm[]`, boot
reservations included), `mv` = blocks holding movable content and not wholly free; whole free blocks are
`free = K − nm − mv` (`steer_free_blocks[]`, with patch 11's restriction to claimable types), `K` = claimable blocks
of the region; `peak` = running peak of Σ nm. **Mapping** `KState.toM`: slot = whole pageblock, `live := nm`,
`mov := mv`, same peak — the assumption of `15` §3 made a definition.

**Events** (`KEvent`, `KStep`), named after the counters: `claimTainted` (non-movable fallback claim of a whole free
block in a tainted region, picked by the exact index), `claimReserve` (the same with ≤ r free blocks left — rule
(iii), no counter), `claimForced` (fresh claim when the index shows no tainted region with a free block;
`fresh_reserve_miss` when the clean region has < r free), `claimUnforced` (fresh claim after a walk miss whose list
head fell in a clean region while a tainted one had room — `claim_fresh − claim_fresh_forced`), `walkTainted` (a walk
miss that landed in a tainted region anyway: `walk_miss` with no model cost), `movTake` (a movable allocation takes
a whole free block; `mov_breach` when it takes a tainted region from r to r − 1 free blocks, the condition of
`steer_count_breach()`), `relabel` (a movable request claims a wholly free non-movable-labelled block — the only way
`steer_nm` decreases), `freeMov` (a movable block becomes wholly free), `stutter` (fragments, pcp traffic, own-type
lists, frees that leave a label alone). **Movable-side policies** (`KRules`): `none` (v7.3, patches 1–4),
`escape r` (patches 5–8: the strict take rule, except that a movable take may enter a tainted region when every
clean region has no whole free block), `strict r` (patch 9: a movable take is refused unless the region is clean or
keeps r free blocks after it; patch 12: a fresh claim is refused unless the clean region has r free blocks). The
`relabel` clause of `strict` — the fallback claim of a movable request also respects the reserve — is an
*assumption stated in the file*, not something the kernel was checked to do.

**Counters** (`Tags`): `forced`, `unforced`, `walkMiss`, `reserveMiss`, `movBreach` as the kernel keeps them, plus
two it does not: `viol` = movable landings (a take or a relabel) that leave a region tainted and below r free
blocks — rule (i) of `10` §3b as the kernel's own event — and `relabels`.

### 1.2 The simulation and the bound

A kernel event is one `GStep` (two for `relabel`: `freeNM` then `allocMov`), under an oracle and a one-point
admissible policy chosen per step: the exact index for a claim into a tainted region or a forced open, the blind
oracle (shows nothing) for an unforced open. `kstep_ginv` is the per-step preservation of `Combined.GInv`, and the
trace theorem is

> **`ktrace_bound`**: tainted ≤ boot + ⌈peak/r⌉ + 2·(claim_fresh − claim_fresh_forced) + fresh_reserve_miss + viol,

from any bounded start whose tainted regions are within their reserve. Misses are exactly the unforced fresh claims
(an unforced open is also an `openBreach` when it lands below the reserve, hence the second copy of the term;
the kernel counts `fresh_reserve_miss` only on the forced path); breaches are at most `fresh_reserve_miss + viol`.
Corollaries: `ktrace_unforced_le_walkMiss` (misses ≤ `walk_miss`), `ktrace_movBreach_le_viol` (every kernel crossing
is a violation), `ktrace_strict` (under `KRules.strict`, `viol = fresh_reserve_miss = 0` by construction, so tainted ≤
boot + ⌈peak/r⌉ + 2·unforced), **`ktrace_strict_exact`** (with `claim_fresh = claim_fresh_forced`, every exact-index
run: tainted ≤ boot + ⌈peak/r⌉ — the instantiation `15` §3 claims, with its hypotheses explicit).

**B5** — `ktrace_start_le_peak`: the start state's non-movable total is below the trace's peak, i.e. `peak` is the
peak of the total *including* boot content, never the demand since boot. **B6** — `ktrace_nrTainted_le` and
`ktrace_nrTainted_ge`: boot + claim_fresh − relabels ≤ tainted ≤ boot + claim_fresh under any lifetime; the equality
of `Combined.gtrace_nrTainted_eq` is the case of no relabel, and `relabel_breaks_equality` is the one-relabel witness
(`claim_fresh` 8 against 2 regions in `12` §3.2 is relabels at work).

### 1.3 What cannot be simulated: `mov_breach` (B3)

A model breach in tainted region i happens at the step where `mov i` goes from K − r to K − r + 1; the region's
free blocks at that step are r − live i ≤ r − 1, already below r. The kernel's crossing fires when free goes from r
to r − 1 by a movable take. So a model breach step is never a kernel crossing; the crossing happens earlier in a
region whose free blocks fall through r by a movable take, and not at all when they fell through r by a
non-movable claim using the reserve (rule (iii)) or by the open itself at exactly r free blocks (`fresh_reserve_ok`).
**`movBreach_not_proxy`**: under `KRules.escape 2` on two regions of K = 3 (`decide`-checked, nine events): a movable
block into clean region 0; the forced open of region 0 at exactly 2 free blocks; three movable blocks fill region 1;
the escape clause lets a movable take region 0's last block (free 1 → 0: no crossing, but `mov` crosses K − r: a
model breach, `viol = 1`); two frees in region 1; the next non-movable request opens region 1. End: two tainted
regions at peak 2, `mov_breach = fresh_reserve_miss = walk_miss = 0`, one above boot + ⌈peak/r⌉, and `ktrace_bound`
met with equality through `viol`.

So `mov_breach` is a lower proxy of the rule-(i) violations (`ktrace_movBreach_le_viol`) and no proxy of β. The
counter condition the kernel should keep instead is `viol`: count every movable landing that leaves a tainted region
below r free blocks (`free_after < r` rather than `free_before ≥ r ∧ free_after < r`). On the strict kernel both read
zero by construction; on the escape kernel `viol` is the number to report.

### 1.4 What it buys for `15` §3, and what stays open

The "instantiation per run, by counters" of `15` §3 becomes: the strict kernel (patches 9 + 12) is a `KRules.strict`
system, every exact-index run has `claim_fresh = claim_fresh_forced`, and `ktrace_strict_exact` gives boot + ⌈peak/r⌉
with no counter reading assumed. The assumptions that remain are the mapping itself (slot = whole pageblock; a
block counts in `nm` from its claim to its relabel, in `mv` from its first movable page to wholly free; fragments
are stutter — `11` §5.2 is the empirical reason this is the right unit) and the `relabel` clause of `strict`. Not
modelled: HIGHATOMIC/CMA/isolate blocks (patch 11 excludes them from the reserve count), zone boundaries, the
compaction-target path (patch 8 guards it; in the model it is a `movTake`), and the pcp refill of movable buddies
(a `movTake` in bulk).

## 2. Item 2 — trace-level hygiene (`LinuxReach.lean`; B9)

**Statement.** `PcpOK z`: every pcp entry (p, o, lmt) covers allocated frames, is aligned to 2^o, lies inside the
zone, and the entries are pairwise disjoint. **`step_wf_pcp`**: `WF z → PcpOK z → Step fl z e z' → WF z' ∧ PcpOK z'`
for every constructor of `Linux.Step`, by induction on the step. **`reachable_wf_hygiene`**: from any state with
`WF`, `PcpOK` and `Hygiene`, every state reachable by `Steps fl` has all three — freelist migratetype hygiene is an
invariant of the v7.3 step relation at trace level, with the start-state obligation stated once (`pcpOK_of_empty`:
a zone with empty pcp lists satisfies `PcpOK`).

**What the proof needed.** The split of a free buddy keeps `WF` (`expand_allocate_wf`: the new heads p + 2^k are
aligned and inside the old range, their tails were tails, every old tail finds its head by `pow_index`), and the
merge loop of `__free_one_page` keeps it (`freeOne_wf`, strong induction on the order with the invariant `Covered`:
every free buddy is disjoint from the range being freed or lies inside it; `covered_merge` carries it through a
merge with the buddy, `place_wf` closes it). Used frames outside the freed range are untouched by the merge loop
(`freeOne_page_outside`), which is what keeps the other pcp entries allocated across a drain.

**One change to the model.** `Linux.Step`'s `freeDirect`, `pcpPut` and the source frame of `migrate` now carry
`NotOnPcp z p o`: the range is on no pcp list. Without it the model admitted a double free of pcp-held frames, after
which `pcpAlloc` of the stale entry turned a free buddy's tails into allocated frames and broke `WF` — an
over-approximation the kernel does not have (a page is allocated, on a pcp list, or in the buddy allocator, never
two of these). The guard removes behaviour, so every safety theorem proved before still holds; `hygiene_invariant`
and the `TypeFollowsContent.Step` copy in `Patchsets.lean` carry the same hypothesis. `LinuxHygiene.lean`'s header
no longer says the trace-level statement is open.

**What it buys.** `nofragment_alloc_label`, `hygiene_invariant` and `nonmovable_alloc_not_in_movable_block` take
`WF` and `Hygiene` of the source state as hypotheses; `reachable_wf_hygiene` discharges them for every reachable
state from a boot state, so they now hold along traces, not just at a state assumed well-formed. Open: `PcpOK` does
not say `lmt = label (blockOf p)` for pcp entries, because the kernel does not keep it — that is exactly the hazard of
§3.2.

## 3. Item 3 — block granularity and the pcp layer (`BlockModel.lean`, `PcpHazard.lean`; 04 §8 items 2–3)

### 3.1 The reviewers' scenario and the rule that prevents it

**Model.** Blocks of non-movable capacity C pages with a *sticky* label: a claim sets it, a free leaves it (the
kernel relabels only on a whole-block claim by another type). `Convert` = R2 alone, the "convert any movable
block" allocator: any block with room may receive a non-movable page and is relabelled. `Pack` = R3 at block level:
a labelled block with room while one exists, an unlabelled block only when every labelled block is full (Weiner's
per-cpu ownership inside the pcp, the prototype's `pack` refill on the zone lists).

**`flurry_explodes`**: under `Convert`, for every n ≤ blocks there is a trace in which at most one non-movable page is
live at any time (peak 1), n blocks end labelled non-movable and all are empty — the labelled count tracks the
events, not the live volume. This is Weiner's "flurry of short-lived unmovable allocations might explode the
unmovable blocks" and Dev Jain's "lots of UNMOVABLE pageblocks … unable to be rescued" as a theorem, in the
*label* reading, which is the one that matters for `steer_nm`, `U_2M` and the THP-capability census.
**`pack_bound`**: under `Pack`, labelled blocks ≤ ⌈peak/C⌉ from an empty zone (one block at peak 1) — the invariant of
`BinModel.inv_step` over labels, simpler because a free changes no label. **`pack_region_bound`**: regions with a
labelled block ≤ labelled blocks ≤ ⌈peak/C⌉, so block-level packing bounds *regions* by blocks' worth of demand;
the region bound ⌈peak/K⌉ with K blocks per region needs the region rule on top — the two levels compose (block
packing inside the region, region packing across regions = `KState` with slot = whole pageblock), they do not
collapse. This is `11` §5.2 ("whole blocks, not pages, are the slot") made formal: K is whole free pageblocks
because a claim under `ALLOC_NOFRAGMENT` takes order-≥ 9 buddies, and a block's own capacity C is a separate
counter.

### 3.2 The stale-list-index hazard (research report §D.14) as a counter-model

**`pcp_stale_can_pollute`**: on the two-block zone of `steal_can_pollute` (block 0 full of unmovable content, block 1
labelled UNMOVABLE with one frame on the UNMOVABLE pcp list — its content movable, e.g. page cache a steal once put
there — and one free frame), with `WF`, `Hygiene`, `PcpOK` and no polluted block: under `ALLOC_NOFRAGMENT`,
`reserve_highatomic_pageblock` converts block 1 to HIGHATOMIC, `unreserve_highatomic_pageblock` hands it to a
movable request (label MOVABLE), still no polluted block (`zP2_clean`); then `__rmqueue_pcplist` serves an UNMOVABLE
request from the stale entry and block 1 is polluted (`zP3_polluted`, `zP3_label`) — through the one path
`nofragment_alloc_label` excludes by its pcp hypothesis. `stale_index` names the stale index itself: the entry's
list type is `unmovable`, the block's label `movable`. The three states keep the trace-level invariants
(`zP3_invariants` by `reachable_wf_hygiene`), so this is not an artefact of a malformed state.

**What it says for 04 §8 item 3.** The hazard needs no owner field on the pcp entry: the list type *is* the stale
index and the current `Zone.pcp` carries it. Weiner's ownership layer adds the pcp-level merge pass that merges
under that index; in this model the only merge is `freeOne` at drain time, which re-reads the label, so the hazard
is confined to the allocation path. Closing it is a drain before conversion (what isolation does) or a label
re-check in the pcp allocation path — the invariant `PcpOK` would then gain `lmt = label (blockOf p)`. A full
ownership model (owner per entry, pcp-level merging, the four-phase refill) is not written; `PcpOwnership` in
`Patchsets.lean` stays the abstract view.

## 4. Item 4 — charging movable demand directly (`MovableDemand.lean`; 10 §4)

**`taint_bound_total_demand`**: along any trace whose live movable content stays ≤ M (`GTraceB`), for *any*
movable-side rule (`Rules.none` included) and any sampled-admissible policy, tainted ≤ boot + ⌈(peak + M)/K⌉ +
misses. The proof charges the capacity to all content: at a fresh open every tainted region is full, so tainted·K ≤
non-movable total + movable total ≤ (peak − 1) + M (`nrTainted_mul_K_le`). It is a bound in the movable demand,
true, and vacuous exactly where `10` §3 found the problem: in the memory-full pilot M ≈ 0.9·N·K and the bound reads
tainted ≤ N.

**`escape_no_breach_below_threshold`** / **`taint_bound_escape_demand`**: under `Rules.escape r` with an exact index,
from a bounded start within its reserve, if the live movable content stays below (N − boot − ⌈peak/r⌉)·K along the
trace, no step breaches and tainted ≤ boot + ⌈peak/r⌉. This is `clean_full_movable_demand` lifted to the trace by
induction: a breach needs every clean region full, which that much movable content cannot do while the bound holds
for the prefix (peak is monotone along a trace, `gtrace_peak_mono`).

**`movable_peak_not_determining`**: above the threshold the movable peak does not determine the taint. Three regions
of K = 3, r = 2, the escape rule, the exact index, the same canonical policy, from the empty zone; both traces have
non-movable peak 2 and live movable content never above 8 (threshold 6). Trace A — the non-movable page first, eight
movable pages (regions 1 and 2 full, two into tainted region 0 through the escape clause, the second a breach), two
frees in region 1, the next non-movable page opens region 1 — ends with two tainted regions, β = 1. Trace B — the
same eight movable pages first (two into region 0 while it is clean), one free in region 0, two non-movable pages
into region 0 — ends with one tainted region, β = 0. Any bound boot + ⌈peak/r⌉ + f(M) tight for A is loose by one
for B; β is exact for both. The difference is *when* the movable pages arrive relative to the claim, as `10` §4
predicted.

**Strongest true form.** `taint_bound_general` as it stands, with the movable demand entering only through the
threshold that makes β vanish (and the total-demand bound as the rule-free fallback). The TODO's expectation holds.

## 5. Status against the TODO and the open items of `04` §8, `10` §4, `15` §8

| item | state after this note |
|---|---|
| Formal refinement kernel → model (B2, B3, B5, B6) | done: `ktrace_bound`, `ktrace_strict_exact`, counter-model `movBreach_not_proxy`; B3 settled against `15` §3's "upper proxy" (it is not one) |
| Trace-level hygiene (B9) | done: `reachable_wf_hygiene`, with the `NotOnPcp` guard added to three constructors |
| Block granularity (04 §8 item 2) | done at block level: `flurry_explodes`, `pack_bound`, `pack_region_bound`; the region level is `Refinement.KState` |
| pcp layer, D.14 (04 §8 item 3) | the hazard is a counter-model (`pcp_stale_can_pollute`, `stale_index`); ownership with pcp-level merging not modelled |
| Movable-demand bound (10 §4) | done: true in the total-demand form, zero-breach threshold under escape, pair counter-model above it; the breach count stays the parameter |
| Still open | liveness of evacuation and of the watermark; a lifetime-driven free gate; the kernel's `mov_breach` condition should become `viol` (free_after < r) if the escape kernel is measured again; the `relabel` clause of `KRules.strict` to be checked in the kernel |

*Note, 2026-11-09.* The last item of the "still open" row is closed by code, not by proof: `Refinement.lean`'s docstring of
`KRules.strict` says that whether the strict kernel's refusal in `__rmqueue()` also covers the typed fallback path of a movable
request (the `relabel` clause) "is an assumption this file makes explicit, not a fact it proves". `steer-wm` patch 15 (`26` §2.2,
§8; `kernels/steer-rd/`) puts the reserve guard on every movable fallback — the plain path that ran unguarded when the Movable lists
were empty at every order, and the redirected path — so on the patch-15 kernel, which is the production form v2 of `27`, the clause is
a property of the code (`mov_guard_refused` counts its refusals; 0 on the accounting arm's runs, `26` §5, `27`). The Lean sources are
unchanged: the file still states the assumption, and it now holds by construction for the kernel the findings measure.

## 6. `#print axioms`

```
'MMSpecs.Refinement.kstep_ginv' depends on axioms: [propext, Classical.choice, Quot.sound]
'MMSpecs.Refinement.ktrace_bound' depends on axioms: [propext, Classical.choice, Quot.sound]
'MMSpecs.Refinement.ktrace_strict' depends on axioms: [propext, Classical.choice, Quot.sound]
'MMSpecs.Refinement.ktrace_strict_exact' depends on axioms: [propext, Classical.choice, Quot.sound]
'MMSpecs.Refinement.ktrace_movBreach_le_viol' depends on axioms: [propext, Classical.choice, Quot.sound]
'MMSpecs.Refinement.ktrace_unforced_le_walkMiss' depends on axioms: [propext, Classical.choice, Quot.sound]
'MMSpecs.Refinement.ktrace_start_le_peak' depends on axioms: [propext, Classical.choice, Quot.sound]
'MMSpecs.Refinement.ktrace_nrTainted_le' depends on axioms: [propext, Classical.choice, Quot.sound]
'MMSpecs.Refinement.ktrace_nrTainted_ge' depends on axioms: [propext, Classical.choice, Quot.sound]
'MMSpecs.Refinement.movBreach_not_proxy' depends on axioms: [propext, Classical.choice, Quot.sound]
'MMSpecs.Refinement.relabel_breaks_equality' depends on axioms: [propext, Classical.choice, Quot.sound]
'MMSpecs.Linux.expand_allocate_wf' depends on axioms: [propext, Classical.choice, Quot.sound]
'MMSpecs.Linux.freeOne_wf' depends on axioms: [propext, Classical.choice, Quot.sound]
'MMSpecs.Linux.step_wf_pcp' depends on axioms: [propext, Classical.choice, Quot.sound]
'MMSpecs.Linux.reachable_wf_hygiene' depends on axioms: [propext, Classical.choice, Quot.sound]
'MMSpecs.Linux.hygiene_invariant' depends on axioms: [propext, Classical.choice, Quot.sound]
'MMSpecs.Linux.nofragment_alloc_label' depends on axioms: [propext, Classical.choice, Quot.sound]
'MMSpecs.Linux.steal_can_pollute' depends on axioms: [propext, Classical.choice, Quot.sound]
'MMSpecs.BlockModel.flurry_explodes' depends on axioms: [propext, Classical.choice, Quot.sound]
'MMSpecs.BlockModel.pack_bound' depends on axioms: [propext, Classical.choice, Quot.sound]
'MMSpecs.BlockModel.pack_region_bound' depends on axioms: [propext, Classical.choice, Quot.sound]
'MMSpecs.Linux.pcp_stale_can_pollute' depends on axioms: [propext, Classical.choice, Quot.sound]
'MMSpecs.Linux.stale_index' depends on axioms: [propext, Quot.sound]
'MMSpecs.Linux.zP3_invariants' depends on axioms: [propext, Classical.choice, Quot.sound]
'MMSpecs.ModelGaps.Combined.taint_bound_total_demand' depends on axioms: [propext, Classical.choice, Quot.sound]
'MMSpecs.ModelGaps.Combined.escape_no_breach_below_threshold' depends on axioms: [propext, Classical.choice, Quot.sound]
'MMSpecs.ModelGaps.Combined.taint_bound_escape_demand' depends on axioms: [propext, Classical.choice, Quot.sound]
'MMSpecs.ModelGaps.Combined.movable_peak_not_determining' depends on axioms: [propext, Classical.choice, Quot.sound]
```

## 7. Reproduce

```
export PATH=$HOME/.elan/bin:$PATH; cd specs/MMSpecs && lake build
```
then `lake env lean` on a file containing the `#print axioms` lines of §6 after `import MMSpecs`.
