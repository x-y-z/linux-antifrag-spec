# 15 — Synthesis: what the prototype series of 2026-10-29 … 10-31 established

Date: 2026-10-31 (written 2026-11-02). Read this first; it is self-contained and points into
`findings/04` (the proposal), `07`–`14` (the experiments, one note each) and
`specs/MMSpecs/MMSpecs/{Patchsets,Proposal,ModelGaps}.lean` (the proofs). Every number below is
taken from the tables of those notes; where two notes disagree the later one is cited and the
disagreement named. Guest throughout: arm64 QEMU, 8 GiB / 8 vCPU, kernel v7.3 with
`page_owner=on`; `ZONE_DMA` = 1 GiB regions 1–3, `ZONE_NORMAL` = regions 4–8; boot reservations
taint regions 1, 3 and 8, so "boot" = 3 and the best any policy can reach after one storm that fits
a region is boot + 1 = 4 of 8.

> **Erratum, 2026-11-03.** An independent review (Codex; raw output and the author's verdict on every item in
> `review/codex-2026-11-03/`, `triage.md`) found a number of statements here stronger than the data or the theorems:
> the controls do keep clean `ZONE_NORMAL` regions (§6), the strict arms' one fresh claim is the storm's and not the
> probe's (§5), two THP-fallback denominators were mixed (§5), the breach term omits `fresh_reserve_miss` and the
> "tainted = boot + fresh claims" equality is not what the kernel shows (§3, §7), "no single site category cleans a
> block" and "in either order" misquote 09 (§7), the cost figures mixed strict and soft arms and cross-batch pilots
> (§6), and the reproduce commands passed a stem where a path is required (§9). Every change below is marked
> *(corrected 2026-11-03)*; numbers were corrected in place with the old value named. The conclusions that survive
> unchanged: zero fresh opens in the churn and boot + 1 at the end in every strict run, zero breaches, the watermark
> removing the refusal's requester cost within its batch, and the probe diagnosis.

## 1. The question

A 1 GiB range is usable for a gigantic page only while every frame in it is free or migratable;
one slab page, page table or kernel stack pins it for as long as that allocation lives, and
compaction cannot help. v7.3 places such non-movable fallbacks at the head of the first fallback
list that has a buddy — the largest free buddy of a compatible type, under the claim rules — with no
regard to which 1 GiB region holds it, so the number of pinned 1 GiB regions tracks the number of
*events*, not the live volume of non-movable memory (van Riel: on a 765 GB node after 53 days, none
of 754 1 GiB ranges was free *of non-movable pageblocks* — a pageblock-type census, (corrected 2026-11-03)). The study asks
whether a placement rule for non-movable memory — general enough to leave the policy to an eBPF
hook — can carry a proof that the number of tainted regions is bounded by the live volume, and
whether a kernel that implements it keeps that bound under hours of mixed synthetic churn (§5; not the
application mix of `research/workloads.md`), at what cost.

## 2. The proposal, in one paragraph

`findings/04`: track content per block and per 1 GiB region (R1); never let a non-movable page
land in a block that keeps a Movable label (R2); when a non-movable request has to fall back,
*place* it — into a region that is already tainted and still has room, else into an empty one,
never by list order (R3, the packing rule); let callers that have a cheap fallback fail rather
than open a region (R4); keep usable capacity inside tainted regions by keeping movable content
out of them and evacuating what is there (R5); separate unmovable from reclaimable inside tainted
regions (R6); keep the fast path local (R7). The policy that picks *which* admissible region is a
`struct_ops`-style hook with four callbacks fed only admissible candidates; the kernel enforces
admissibility, the hook orders and refuses. Under that contract the bound is
tainted regions ≤ boot taint + ⌈peak non-movable pages / K⌉, with K the capacity of a region.

## 3. The theorem chain

All theorems are proved in Lean 4 without `sorry` (`lake build` clean on 2026-11-02; the only
`sorry` in the project are the `PAPER` imports of `FarachColton.lean`). Each layer adds one
assumption the previous layer made silently, and each new term corresponds to a counter the
kernel exports.

| layer (file, namespace) | theorem | statement | the empirical quantity |
|---|---|---|---|
| bin model (`Patchsets.lean`, `BinModel`) | `base_can_scatter` | v7.3's placement has no bound: n pages can taint n regions | 06/07: an uncapped storm taints 7 of 8 regions; 08: under churn v7.3's claims land uniformly in all 8 |
| | `taint_bound`, `gigaCapable_bound` | "fill a tainted region with room before opening a clean one" keeps tainted ≤ ⌈peak/K⌉, hence regions − ⌈peak/K⌉ stay 1 GiB-capable | 07: a standalone 240 s storm on the steer kernel (one run, warm pool) peaks at 3.7 GiB of live reclaimable slab; the theorem's `peak` also counts the start state's content, 232 MB at boot here, so the bound evaluates to 3 + ⌈3.7 + 0.23⌉ = 7 of 8, and both suite kernels end at 7 — consistent with the bound, not a measurement of it inside the suite runs (corrected 2026-11-03) |
| policy (`Proposal.lean`) | `taint_bound_policy`, `admissible_choice`, `refuse_admissible`, `canonical_admissible` | every `Admissible` policy (any tie-break, including refusal) inherits the bound | 07: 1029 of 1033 claims into tainted regions, regions fill 492–512 of 512 blocks one by one |
| sampled oracle (`ModelGaps.lean`, `Sampled`) | `taint_bound_misses`; `sampled_bound_fails`, `sampled_one_miss`; `sampledAdmissible_iff_admissible`, `taint_bound_exact`; `indexOracle_exact` vs `sampleOracle_sound` | a policy acting on a *sample* of the free state keeps only tainted ≤ boot + ⌈peak/K⌉ + misses; the term is needed and tight; a `Complete` observation (per-region index) removes it | misses = fresh claims not forced: 4–5 per run with the 64-entry sample (08; that kernel had no forced counter, the attribution is inferred from the claims' timing), 0 with the per-region index (12: `claim_fresh == claim_fresh_forced` at every snapshot, `walk_miss` 0 — the bounded walk after the index can still miss and take the list head, which would be a miss the index does not see; it never did) (corrected 2026-11-03) |
| movable side (`MovableSide`) | `movable_bound_fails`; `taint_bound_reserve`, `reserve_K_mov`, `reserve_K_openFresh` | without a movable-side rule one movable page can fill the only tainted region and force a fresh open under an exact oracle; with a reserve of r slots per tainted region, tainted ≤ boot + ⌈peak/r⌉ (r = K is "no movable page in a tainted region") | 12: 6–17 *forced* fresh claims per 3 h because the tainted region holds 1–4 % of the zone's free order-10 buddies; r = `vm.steer_reserve` in whole free pageblocks (11) |
| both at once (`Combined`) | **`taint_bound_general`**; `taint_bound_reserve_sampled`, `taint_bound_reserve_policy`; `taint_bound_escape`, `escape_bound_fails`, `clean_full_movable_demand` | tainted ≤ boot + ⌈peak/r⌉ + misses + breaches for any movable-side rule; under `Rules.reserve` breaches = 0; under `Rules.escape` (let movable pages in when every clean region is full) the breach term stays and is tight, and a breach needs live movable content ≥ (regions − tainted)·K | the kernel counts two of the theorem's breach events: `mov_breach` (a movable allocation crossing the reserve line, rule (i)) and `fresh_reserve_miss` (a clean region opened below the reserve, `openBreach`, rule (ii)); a compaction target crossing the line had no counter before patch 11. Both 0 in every strict run, so the trace is a `Rules.reserve` trace and β = 0 follows (`gtrace_reserve_breaches`); in the escape runs `mov_breach` counts crossings of rule (i), a stronger event than the theorem's `movBreach` (mov > K − r), so it is an upper proxy for β, not β: 1.9–5.7 k in the escape pilots (11); 8–18 k + 0–4 `fresh_reserve_miss` on the aged mix and 4.3 k on the pilot for the soft watermark (14) (corrected 2026-11-03) |
| lifetime (`Combined` free gate, `Conservative`) | `gtrace_nrTainted_eq`, `nrTainted_eq_claims`, `fresh_claims_bound`, `claims_bound`, `taint_bound_conservative` | if a claimed slot is never given back (`freeNever`), tainted = boot + fresh claims and the bound becomes a bound on fresh claims; under any other free gate only tainted ≤ boot + fresh claims holds (`gtrace_nrTainted_le`), and every taint bound holds by inclusion | 09: no userspace knob recovered a residue block's region within 15 min, which motivates the reading; 12 §3.2 saw the churn hand opened regions back (`claim_fresh` 8 against 2 regions opened), so the kernel is *not* in the `freeNever` regime: `claim_fresh` over-counts regions, the region count is the measured quantity and the reading is an assumption (corrected 2026-11-03) |

On the exact-index, strict-reserve kernel the counters of both error terms read zero in every run
(`walk_miss`, `fresh_reserve_miss`, `mov_breach`) and its measured region count is boot + 1 in every
run of both mixes (§5). *Read zero, not forced to zero* (corrected 2026-11-03): the kernel does not enforce the
terms — a walk miss falls back to the list head and a fresh claim that finds no clean region with r
free blocks opens one anyway (R4 on the non-movable side is unbuilt) — so the instantiation is per
run, by counters. Nor is there a formal refinement from the kernel's blocks to the model's slots;
what the instantiation assumes is: slot = whole pageblock, `live` = blocks a non-movable claim took,
`mov` = whole blocks movable allocations took, fragments uncounted (11 §5.2), r = `vm.steer_reserve`
(TODO). `MStep.evacuate` / `GStep.evacuate` show that an
evacuation worker can never break the bound; its liveness role is not proved and the worker was
never built.

> **Addendum, 2026-11-04 (`20-model-refinement.md`).** Four rows join the chain, and one statement in the
> `Combined` row above is withdrawn. *(a) Refinement* (`Refinement.lean`): `ktrace_bound` — over a kernel-level state
> with slot = whole pageblock and the events the counters name, tainted ≤ boot + ⌈peak/r⌉ + 2·(claim_fresh −
> claim_fresh_forced) + fresh_reserve_miss + viol, where `viol` counts movable landings that leave a tainted region
> below r (rule (i) as an event; not a kernel counter); `ktrace_strict_exact` — under the strict rules (patches 9 + 12)
> with claim_fresh = claim_fresh_forced, tainted ≤ boot + ⌈peak/r⌉, with no counter reading assumed: this is the
> instantiation the paragraph above describes "per run, by counters", now by enforcement. **Withdrawn:** "`mov_breach`
> … is an upper proxy for β". It is not: the model's breach (mov crossing K − r) is never a kernel crossing (free blocks
> falling through r by a movable take), and `movBreach_not_proxy` is an escape trace with `mov_breach =
> fresh_reserve_miss = walk_miss = 0` one region above boot + ⌈peak/r⌉. `mov_breach ≤ viol` is what holds
> (`ktrace_movBreach_le_viol`). The strict runs' β = 0 stands, by the refusal. Also: B5 (`ktrace_start_le_peak`: the
> start state's content is inside `peak`) and B6 (boot + claim_fresh − relabels ≤ tainted ≤ boot + claim_fresh,
> `relabel_breaks_equality`). *(b) Trace level* (`LinuxReach.lean`): `reachable_wf_hygiene` — `WF`, the pcp invariant
> `PcpOK` and `Hygiene` hold in every state reachable from a state that has them, so `nofragment_alloc_label` and
> `hygiene_invariant` no longer rest on an assumed well-formed state (one guard added to the model: a freed range is on
> no pcp list). *(c) Block level* (`BlockModel.lean`, `PcpHazard.lean`): `flurry_explodes` is the review thread's
> objection as a theorem (R2 alone: n short-lived pages label n blocks at peak 1), `pack_bound` the rule that
> prevents it (block-level packing: labelled blocks ≤ ⌈peak/C⌉), `pack_region_bound` why the region rule is still
> needed; `pcp_stale_can_pollute` is D.14 as a counter-model (a HIGHATOMIC reserve/unreserve relabels a block under a
> pcp-held page; the stale list index then pollutes under `ALLOC_NOFRAGMENT`). *(d) Movable demand*
> (`MovableDemand.lean`): `taint_bound_total_demand` (tainted ≤ boot + ⌈(peak + M)/K⌉ + misses for any rule, vacuous at
> full memory), `taint_bound_escape_demand` (β = 0 while M < (N − boot − ⌈peak/r⌉)·K), `movable_peak_not_determining`
> (above it, the same (boot, peak, M) gives 2 or 1 regions): the breach count stays the honest parameter.

## 4. The prototype series

Branches of `repos/linux` on v7.3, exported as patches under `experiments/quick-suite/kernels/`;
arm names select the kernel build and the tokens set the sysctls (`experiments/quick-suite/README.md`).

| patch (branch) | what it adds | arm tokens | the one number it changed | note |
|---|---|---|---|---|
| 1–2 (`steer-oct2026`) | per-zone, per-region count of non-movable-labelled blocks; the fallback claim takes, among 64 sampled entries of the free list, the buddy in the most-tainted region, else the highest clean one; `nosteal` | `steer`, `nosteal` | claims into tainted / fresh regions 1029 / 4; regions after the uncapped storm 7 of 8 — the same as v7.3, because the storm's peak is 3.7 GiB | 07 |
| 3 | R3: exact free pages per block, best-fit refill of non-movable buddies | `pack` | blocks with residue at the end, 3 GiB guest: `U_po` 0.467 against 0.544 / 0.603, THP probe 100 % in every run; 8 GiB: 0.154 against 0.162; 2× claims during churn, no gain when aged | 07 §3b, 08 §3.4, 12 §3.4 |
| 4 | exact per-region, per-migratetype, per-order index of free buddies (`zone->steer_free`, `index_check` page-exact at 84 of 84 reads); defer to a lower order while a tainted region has a buddy; open a clean region only when every tainted one is empty | stem `steer4` | unforced fresh claims 4–5 → 0; the capped storm lands in 2 regions on aged lists (08's steer kernel: 4, v7.3: 5); regions after churn 7 → 5 in three of four runs | 12 |
| 5–6 (`steer-r5`) | R5 as a reserve counted in free *pages*, with a watermark form | `rsv<N>`, `nowm` | nothing: ties the control (47–85 forced opens on the pilot) and costs 10⁹–10¹⁰ free-list steps | 11 §2, §3.2 |
| 7–8 | the reserve counted in *whole free pageblocks*; compaction's migration targets respect it | stem `steer7` | walk cost 10⁹ → 10⁵–10⁷ steps; region count still the control's (2–6 k breaches) | 11 |
| 9 | strict: a movable request whose only candidates are reserve blocks is refused in `__rmqueue()` | stem `steer9`, `strict` | fresh opens during the churn 8–11 → **0** in both mixes, end 4 / 3 of 8; THP fallback 0.05 % → 14 % and direct reclaim 100× (production mix) | 11 |
| 10 (`steer-wm`) | the reserve as a per-zone high-order watermark that kcompactd keeps by compacting one region at a time, tainted first; kswapd's balance test sees it; the movable pick is soft unless strict | stem `steer10`, `wm[N]` | with strict: THP fallback back to the control's 0.05 %, direct reclaim at the control's, containment unchanged; cost moves to kcompactd, 190–213 s CPU per 3 h | 14 |
| 15 (`steer-rd`, on the patch-12 tip; 13–14 not in the form) | for a movable caller, `__zone_watermark_ok()`'s high-order loop — hence kswapd's balance test and compaction's suitability and finish tests — counts only whole free blocks the caller may take (the kernel's CMA / highatomic discount, Johannes's `defrag_mode` pattern); kswapd woken from a refusal; the reserve guard on every movable fallback path; an optional redirect into the typed fallback, off | stem `steer10rd`, `acct`, `kwake`, `redir` | containment unchanged in four same-batch pairs; the requester's bill 0.49–0.75× on the 8 GiB pilot, ≈ 0.01× at 64 GiB on both mixes, stalls 0.35× on the 8 GiB production mix, kcompactd CPU unchanged — **production form v2** (2026-11-09) | 26, 27 *(row added 2026-11-09)* |
| `probe-debug` (one patch) | `lru_add_drain_all()` at the top of `alloc_contig_frozen_pages()` | — | class-A refusals of the 1 GiB probe 14 of 14 → 0 of 7 on the debug guest | 13 §5.2 |

## 5. The aged runs across kernels

Production mix (`age` + `cap` tokens): 3 h of mixed churn at ≈ 25 % headroom — anon rounds of
25–50 % of RAM alternating `MADV_HUGEPAGE`, fork/pthread bursts and a gcc loop, a 20 k-file tree,
a 2 GiB page-cache file with `drop_caches` — then the capped slab storm (512 MB memcg, peak
≈ 0.45 region) and the suite's phases 2–6. "Regions" are of 8: label view / page_owner view;
"clean" = regions with no allocated non-movable page at the end (the headline metric of 13).
Churn-phase deltas; 08's arms have no churn-phase split (whole-run values in brackets).

| kernel, arm (runs) | regions after churn → end | clean at end | fresh claims: churn → end (of which forced) | breaches | THP faults fallen back in churn, of attempts (= allocated + fallen back) | direct reclaim in churn, M pages | kcompactd CPU s in churn |
|---|---|---|---|---|---|---|---|
| v7.3, `baseagecap` (2) | — / 6, 7 → — / 6, 7 | 2, 1 | no counter; 400 claims spread over all 8 regions | — | 2.8–2.9 k of 5.3 M (0.06 %) | 1.4–1.6 | — |
| patches 1–3, `steeragecap` (2) | 7 / 6 → 7 / 6 | 2 | 4–5 → 4–5 (no forced counter on this kernel; 08 §3.2 reads them as sampling misses from their timing — four of five in the first 3 s, one at +2570 s) | — | 2.6–2.7 k of 5.1–5.2 M (0.05 %) | 1.8 | — |
| patches 1–4, `steer4agecap` (3) | 7 / 6, 5 / 4, 5 / 4 → same | 2, 4, 4 | 8–11 → 8–11 (all) | — | 2.1–2.6 k of 4.1–4.8 M (0.05–0.06 %) | 1.3–1.7 | 1.1 (one run) |
| patches 1–9 strict r = 32, `steer9agecaprsv32strict` (2) | 3 / 2 → 4 / 3 | 5 | **0 → 1** (the capped storm's first claim, 2 s into phase 1 — not the probe's (corrected 2026-11-03)) | 0 | 549–648 k of 4.5–5.0 M (12.1–13.0 %; was given as 13.8–14.9 % of *successful* THP faults (corrected 2026-11-03)) | 165–204, kswapd 0 | not recorded (0 wakes) |
| patches 1–10, watermark soft r = wm = 32, `steer10agecaprsv32wm` (2) | 4 / 3, 3 / 2 → 4 / 3 | 5 | 5 → 5, 10 → 11 (all) | 18 053, 8 362 | 1.3–1.6 k (0.03 %) | 0.4–0.8 | 199–213 |
| **patches 1–10, watermark strict, `steer10agecaprsv32wmstrict` (2)** | **3 / 2 → 4 / 3** | **5** | **0 → 1** | **0** | **2.5–2.9 k (0.05–0.06 %)** | **1.1–1.3** | **189–191** |

Memory-full pilot (`pilot` token: anon rounds up to 70 % of RAM plus a 3/8-of-RAM file, 25 min,
0.3–0.7 GB free), the regime 08 §3.5 found first:

| kernel (runs) | fresh claims (forced) | regions label / page_owner, end | clean at end | breaches | THP fallback in churn | kcompactd CPU s |
|---|---|---|---|---|---|---|
| patches 1–4 (2) | 64–77 | 5 / 7, 6 / 6 | 1, 2 | — | 1.6–2.0 % | — |
| patches 1–9 strict (4) | 0 → 1 (the storm's claim) | 4 / 3 | 5 | 0 | 28–52 % | not recorded (0–1 wakes) |
| watermark soft (1) | 122 | 6 / 6 | 2 | 4 334 | 2.9 % | 76 (kswapd 65) |
| **watermark strict (1)** | **0 → 1** | **4 / 3** | **5** | **0** | **1.9 %** | **40** (kswapd 52) |

Three caveats on these tables. *Same-batch comparison only:* the host ran 4–6 guests at a time and
absolute churn work varies by 2× between batches (88 k compiles for the two 2026-10-30 controls, 174 k
for a strict run that ran mostly alone), so cost figures are comparable only within the
2026-10-31 02:51 batch (control run 3, the four watermark runs); counts per unit of work (fresh
claims, breaches, fallbacks per THP) are robust. *Two runs per production arm* (three for the patch-4
control), four for the strict pilot and **one** for each watermark pilot arm; the strict arms'
containment numbers are identical across their repetitions, the controls' are not (5–7 regions),
the cost numbers have the usual 2× spread (corrected 2026-11-03). *The old 1 GiB probe column is omitted on purpose* —
it read 1 of 3 on every aged kernel and measured something else (§7). Two more, added 2026-11-03:
*phase 2 never ran as described* — `stress-ng --exec` dies with SIGILL within a second on this guest and
takes the fork/pthread stressors with it in every run of every arm above (the 2026-10-31 fix reached
`suite.sh` only, not `suite_pilot.sh` / `suite_wm.sh`), so phase 2 was the gcc loop alone, identically
for all arms, after the churn whose numbers are compared here (phase A does not use `--exec`; TODO); and
*the host side is not in the record* — whether guest RAM was THP-backed and what else ran on the host
were not captured, so the same-batch rule is the only control for it.

## 6. The production form and what it costs

The form that holds the bound is **strict refusal plus the watermark** (14 §5.1): on top of
steering (`vm.steer_nonmovable` mask 1, bit 0) and the exact index, the reserve (mask 8, bit 3;
`vm.steer_reserve = 32` whole free pageblocks per tainted region), the refusal (mask 65536, bit 16, or
`vm.steer_reserve_strict = 1`) and the kcompactd watermark (`vm.steer_wm_blocks = 32`) — i.e.
`vm.steer_nonmovable = 65545`, not 25 ((corrected 2026-11-03): the earlier text added bit numbers as if they were masks). What it
buys, on this guest: no fresh region opened in 3 h of churn at 25 % headroom nor in 25 min with
memory full; boot + 1 regions at the end of every run (4 / 3 of 8, against 5–7 / 4–7 for the
controls); five of eight regions, three of the five `ZONE_NORMAL` regions, with no non-movable
allocation at all in the page_owner view — a *placement* metric, not a demonstrated 1 GiB allocation: of
the three, regions 5 and 6 take a gigantic page once the guest is quiet and region 4 stays pinned by
ext4 journal buffers (§7). The controls end with 0–2 clean `ZONE_NORMAL` regions (v7.3 and patches 1–3:
0 in every run; patches 1–4: 0, 2, 2 in three runs) and the escape and soft-watermark arms with 0–3 — the
soft watermark at 3 of 5 in both production runs, after 5–11 fresh opens, because the churn gave most of
the regions it opened back (14 §3). The end-of-run clean count therefore separates strict from the
controls, not from the soft form; the fresh-claim and breach counts do that ((corrected 2026-11-03): this
paragraph said "zero `ZONE_NORMAL` regions for every control and escape arm", which 13 §5.3's own table
contradicts). The tainted region is never taken below r free whole blocks by a movable allocation
(`mov_breach` 0); it sits at exactly r whenever the zone is tight and at 33–64 otherwise (14's series),
and the patch-9 strict pilots dip to 29–31 when non-movable claims use the reserve, which is what it is
for ((corrected 2026-11-03): not "exactly r at every sample"). What the requesters pay, as far as the churn counters
and the end-of-run probe show: THP fallback at the control's rate with the control's number of THPs,
direct reclaim and allocation stalls at or below the control's, THP fault p99 unchanged at the end of
the run (not measured during the churn). What the daemons pay: kcompactd 189–191 s of CPU per 10 800 s
churn (the soft form 199–213 s; (corrected 2026-11-03) from "190–213 s"), i.e. ≈ 0.22 % of the 8-vCPU guest, moving
≈ 20 MB/s, 43 % of its region passes without gaining a block; in the memory-full pilot kcompactd 40 s
and kswapd 52 s per 1 500 s (0.33 % and, together, 0.77 % of the guest; soft: 76 + 65 s), and — against a
control and patch-9 runs from *other batches*, so descriptive only — kswapd reclaim ≈ 2×, direct
compaction ≈ 2× and allocation stalls 0.24 M against the control's 32–35 k and the refusal alone's
0.18–1.97 M in four runs, fewer in one of them ((corrected 2026-11-03): "seven times", "3–8× below"). Same batch, 2026-11-04 (14 §8.2): kswapd reclaim 1.05×, direct compaction 1.5×, direct reclaim 6.6×, stalls 323 k against the control's 65 k and patch 9's 1.85 M, with the same containment. The soft
watermark without the refusal is not a
production form: it breaches the reserve whenever every clean region is full
(`clean_full_movable_demand`), and on the memory-full pilot that is the normal state (122 fresh
opens, the control's end state).

Two corrections to earlier notes belong here. The strict reserve's "−25–35 % churn throughput"
of 11 §4 compared runs from different host batches (and the work cells of its table were swapped between
the control and the strict run, erratum in 11); within one batch the five guests' compile counts agree
within ±1.5 %, their cache passes within 3 % and their tree cycles within 7 %, in both directions and
with the strict arms doing the most work — a statement about refusal *with* the watermark, the batch
having no refusal-only arm (14 §3, §5.6; (corrected 2026-11-03) from "less than 1.5 %"). And the escape forms' "tie" is not noise: it is
the breach term of `taint_bound_general`, thousands of breaches per run once movable demand exceeds
the clean capacity, exactly as 10 §3b predicted before the kernel was built.

*Addendum 2026-11-09 (`27`): production form v2.* The form above is the first form. Zi adopted patch 15's watermark accounting
on 2026-11-09: **v2 = patches 1–12 + `steer-rd` patch 15, `vm.steer_wm_account = 1`, `vm.steer_refuse_kswapd = 1`,
`vm.steer_redirect = 0`**, every other sysctl as above; patch 15 sits on the patch-12 tip and patches 13 and 14 are not part of
the form (kernel `steer10rd`, arms `steer10rd…acct`). Re-baselined against the first form in four same-batch pairs: identical
containment (regions opened, when and by whom; label, page_owner and clean counts; 0 breaches; `index_check ok`) and the
requester's remaining bill mostly gone — memory-full pilot at 8 GiB THP fallback 2.42 → 1.81 %, direct reclaim 0.57×, stalls
0.66×; at 64 GiB 4.15 → 0.03 %, 0.011×, 0.007×; production mix at 8 GiB 0.048 → 0.006 %, stalls 0.35×; at 64 GiB 0.028 → 0.00004 %,
direct reclaim 0.010×, stalls 0.008× (the cost `19` §5 had made attributable). What the daemons pay: kcompactd CPU unchanged or
lower on every pair; kswapd does the reclaim the requesters did (8 GiB pilot 1.15×; 8 GiB production mix 4.0 → 17.8 M pages in
3 h at 2.2 s of CPU; 64 GiB from none to 608 M / 5.9 M pages at 61 / 2.5 s). The first form is v2's control from here on.

## 7. Two lessons about measurement

**Lifetime (09).** After three hours of churn every kernel carries ≈ 70 extra blocks of
≈ 2.4–2.7 k non-movable pages (10 MB) in four of the five `ZONE_NORMAL` regions. They are slab
pages kept alive by one live object among hundreds of dead ones — a cross-section of 5–14 allocation
sites per block (task structs and stacks of exited stress-ng threads next to a live kworker's, buffer
heads, inode and dentry slabs, SVE state, bio pools, vma and maple nodes) — plus permanent vmalloc
bookkeeping (one `vmap_area` and one kernel PTE page per mapping) and `page_owner`'s own stack depot.
Ten removal steps (`drop_caches` 1, 2 after 1, 3; idle timeout, process teardown, global
reclaim, journal checkpoint, SLUB shrink, compaction) freed 2.5 k pages and cleaned one block of
55; unmounting the churned filesystem cleaned none. No single site category cleans more than 5 of the
49–55 blocks (vmalloc bookkeeping, after every step; one block at the suite's own state) and none
cleans a region, so segregating sites — tested only by deleting a category from the mixed layout, not
by allocating categories apart from the start — would not have recovered a region within the 15 min
observed; not opening it would have ((corrected 2026-11-03): this said "in either order" and "no single site
category cleans a block"). Hence the spec's conservative reading *as an assumption* (10 §3c: a
claimed slot is permanent, under which tainted = boot + fresh claims) and the measurement rule used from
12 on: **count regions opened, not residue pages**. In the kernel the relation is the inequality
tainted ≤ boot + fresh claims: 12 §3.2 saw the churn hand opened regions back and `claim_fresh` exceed
the regions opened, so the headline is the region count (label and page_owner views) with `claim_fresh`
beside it, not the counter alone ((corrected 2026-11-03)); the storm's survivors (`U_po` ≈ 0.11 in every aged arm)
do not discriminate policies at all.

**The 1 GiB probe (13).** The hugetlb probe read 1 of 3 at the end of every aged run on every
kernel, including the strict runs whose regions 4–6 held no non-movable allocation. The cause is in
the allocator, not in the regions: `alloc_contig_frozen_pages()` refuses a whole 1 GiB candidate
under the zone lock at the first page with a reference and no LRU bit, *before* the step that would
drain the per-CPU LRU folio batches, and an idle CPU keeps its last ≤ 31 folios in such a batch
indefinitely (class A); once those are drained, ext4 metadata buffer pages that jbd2 or the mount
references fail migration (class B) — movable by gfp, block label and LRU state, pinned in practice,
one `ZONE_NORMAL` region permanently on this guest in every configuration. Neither class is visible
to any userspace census, and the old number equals the kpageflags "content-free" region count in
158 of 158 snapshots (180 of 180 with the runs since; the census follows the probe, so it describes the
state the probe left). The headline is therefore the **clean-region count by page_owner** — a
placement metric, no allocated non-movable page in the region — strict reserve 3 of 5 `ZONE_NORMAL`,
controls 0–2, soft watermark 3 (§6; (corrected 2026-11-03) from "every control 0 of 5"), and the traced three-pass
probe (`probe_1g.sh`: as is / after drain / after a journal flush, with the stopping page and its class —
the first obstacle in the range, read together with the census, not a census of the rest) says which of
the clean regions a gigantic page can actually take: on the aged strict run 2 of 3 while the phase-4
deletion is still writing metadata and 3 of 3 once the guest is quiet (regions 5, 6 and `ZONE_DMA`'s 2;
region 4 stays journal-pinned, 13 §6.5). Every earlier "got / asked" figure in
06–12 is reinterpreted this way; no conclusion drawn from region counts or the claim trace changes.
A one-line kernel fix (drain first) removes class A on a quiet guest and is a candidate for upstream.

## 8. What remains open

Pointers: 14 §6, 13 §8, 10 §4, `TODO.md`. *Items 1–3 were worked on 2026-11-04 in `18-watermark-sweep.md`: the
`wm_blocks` sweep (8 / 16 / 64 against 32, both mixes) and a trigger / defer sweep on a sysctl variant changed no containment
count and moved only kcompactd's CPU (the no-progress passes are cheap); the third runs repeat the first two; kswapd's cost
with page cache to lose is below the control's (the bill is the requesters' direct reclaim); churn-time THP latency (A14) is
no worse than the control's; every default stays. What remains of them is filed there (§10).*

1. **Watermark parameters were set once, not swept** (32 blocks, 0.5–4 s back-off, 2 s region
   defer, ≤ 8 regions per wake); 43–50 % no-progress passes say the "one block of fragments"
   trigger is too eager in a memory-full zone, and `wm_blocks = reserve` was a convenience.
2. **Third runs before changing any default**; the arm differences are 10–100× or exact, but two
   runs per arm is what exists.
3. **kswapd's balance test** keeps the node "unbalanced" below the watermark: a quarter of the
   control's reclaim at 25 % headroom, twice the control's when memory is full. Not isolated; a mix
   with page cache to lose could pay more.
4. **Evacuation was never prototyped.** `MStep.evacuate` keeps every invariant; patch 10's
   intra-region passes produce a tainted region's blocks from its own fragments, which is not the
   same as moving its movable content out. Its liveness is also not stated in Lean.
   *(2026-11-05: prototyped — `23-evacuation.md`: `steer-wm` patch 14, kcompactd's inverted scanner pair under the obligations of
   10 §3b, `vm.steer_evacuate` off by default. It keeps the tainted region's Movable-labelled blocks wholly free between storms and
   lets the storm pack 50 more blocks into it, but the count stays boot + 1 on both mixes, the strict refusal's requester-side cost is
   not measurably reduced (pilot THP fallback 2.46 % vs 2.68 %, inside the arm's spread; on a full machine every freed block is retaken
   by a THP fault), soft + evacuation loses the count on the pilot (80 opens, 6–7 of 8 tainted, THP fallback 8.2 %), and it costs
   +30–35 % kcompactd CPU (1.9 ms per block of inventory vs patch 10's 1.5). Liveness is stated from the counters, not in Lean: the gate
   cannot see movable pages inside non-movable-labelled blocks, which is all of the residue; 11 % of sweeps are stuck. Default stays off.)*
5. **Block granularity and the pcp layer** are still outside the model (04 §8 items 2–3); 11 §5.2
   found the block-granularity gap empirically (K must be counted in whole free pageblocks because a
   claim under `ALLOC_NOFRAGMENT` takes order-≥ 9 buddies only).
6. **The pack arm's claim count** (2× during churn in 08, 60 % more in 12) with no end-of-run
   difference is unexplained: best-fit refill drains the typed pool's fuller blocks first.
7. **Scaling.** r = 32 is 6 % of a region on an 8 GiB guest; on a 765 GB node the same rule
   reserves a smaller fraction and the THP cost should scale with the share of order-9 demand that
   finds no clean whole block. Single node, two zones, 4 K pages, arm64 only. → Measured in `19` (2026-11-04) on a 64 GiB /
   16 vCPU guest with 61 `ZONE_NORMAL` regions: the reserve is 0.4 % of the zone, the THP fallback share halves (0.026 %) rather
   than falling sevenfold, the watermark pass never runs (an absolute floor of 32 blocks), and the refusal's direct reclaim
   becomes attributable; the control's free-list walk is the sampled oracle and misses at scale (51 misses, 30 regions opened),
   the production form does not. Still single node, two zones, 4 K pages, arm64. → `peak` itself measured in `22` (2026-11-06) under
   four datacenter-like arms: 1.3–9.1 % of RAM on 8 GiB (web 4.6, kv 1.3, build 9.1, mix 1.6), 87 % of a build host's peak reclaimable
   cache; ⌈peak/K⌉ = 1 everywhere; extrapolated to 765 GiB the K bound leaves 661 of 765 capable at Rik's 13.1 % while r = 32 is
   vacuous — the reserve that keeps ⅛ free is ≈ 77 blocks (15 % of a region) at any size, so r should be a fraction of the region;
   a 32 GiB point (peak ∝ RAM^0.25) says the 13 % is accumulation, not a per-RAM property; the production form under the web arm
   opened 0 regions in 70 min (`base`: 8 of 8 tainted), under the build arm 4 with `fresh_reserve_miss` = 3 (the miss term, as predicted).
8. **The eBPF hook surface is not built**: the prototype's policy is fixed C. From the series, the
   hook `pick_tainted` would receive the per-region index (free buddies per region, migratetype and
   order — `zone->steer_free`), the per-region taint counts (`steer_nm`) and whole-free-block counts
   (`steer_free_blocks`), and the reserve r; what it must respect is now exact: the candidate list it
   sees must be `Complete` for "a tainted region with a free buddy of this order exists" (10 §2 — an
   index, never a list sample), and the kernel around it must enforce 10 §3b (i)–(iii): no movable
   allocation, evacuation or compaction target takes a tainted region below r free blocks, a clean
   region is opened only with ≥ r free blocks, and non-movable requests may use the reserve. The hook
   can order and refuse; it cannot make the bound worse than boot + ⌈peak/r⌉.
   *(2026-11-04: built — `21-bpf-hook.md`: `struct steer_policy_ops` with four callbacks over kernel-built candidate lists, the
   obligations enforced around the call, a program that reproduces the fixed policy and one that does not. Verified on the
   production arm: the program's 12.0 M decisions equal the built-in's (`differs 0`), the hook kernel with and without the
   program places every claim in the same region as the `steer-wm` kernel, the different policy stayed admissible (fresh
   claims 0, breaches 0) while refusing 197 M times; the hook costs ~190 ns per movable pick against 48 ns built in,
   0.007 % of the machine, churn throughput unchanged.)*
9. **Probe follow-ups** (13 §8): a full suite run on the `probe-debug` kernel to confirm the as-is
   pass equals the drain pass at the end of a real run; `summarize.py`'s headline hugetlb column still
   reports the old metric; whether jbd2 could be asked to checkpoint a buffer whose only reference is
   on its checkpoint list is a filesystem question outside this study.
10. **A forced-claim dump** (12 §4): how empty "every tainted region empty" was at each forced claim,
    one buddy short or hundreds.
11. **R4 on the non-movable side is unbuilt** (added 2026-11-03): the strict kernel still opens a clean
    region below the reserve when none has r free blocks (`fresh_reserve_miss`) and takes the list head
    when the walk after the index misses (`walk_miss`); both read 0 in every run, neither is enforced.
12. **The two error terms on Rik van Riel's tree, closed one at a time** (2026-11-18/19, `29-gigablock-opens.md`;
    `16` and `17` are the comparison and the first hybrid). The misses term had a part no attribution had named — his
    placement path refused `order >= pageblock_order`, so each of the ~160 huge-zero-folio reallocations per run opened a
    region through the size-ordered search; one condition routes them through the exact index (patch 6) and `ZONE_NORMAL`
    ends at boot + 0 by page_owner in four of four runs of the index and unseeded arms, 6 clean regions of 8, 3 of 3 gigantic
    pages; the 3–12 remaining order-9 openings per run are lookups that found the target with no whole free movable block —
    the ⌈peak/r⌉ term with his r = 0, which only a reserve closes. The breaches term closes under his copy of our strict
    refusal, and its cost (`17` §5.3: 36–40 % THP fallback, kswapd asleep, the refused requests filling `ZONE_DMA`) is the
    same misaccounting `26` found on our tree: with the watermark check told what the refusal denies (patch 7, the CMA /
    highatomic discount pattern, Johannes Weiner's `defrag_mode` balance loop doing the work) the DMA regions stay closed,
    THP fallback is 1.19 % against his tree's 2.56 % and our v2's 1.72 % in the same batch, and containment is our v2's.
    What his tree still lacks is the reserve itself: memory-full the storm opens one region on both trees for the same
    reason, and ours opens it because r = 32 was spent, his because r = 0. The two closures were measured separately; the
    production mix with both on is the combination not run. At 128 GiB (125 `ZONE_NORMAL` gigablocks) his tree opens 50
    regions in the first 13 s and his visit budget still cannot bind (it counts mixed gigablocks, at most 55 here); our v2
    turned out not to run there at all — `STEER_MAX_REGIONS` = 64 switches steering off above 64 regions per zone — which is
    the one implementation gap this note found on our side; closed by `32` (patch 19: 1 region opened against his 51,
    121 of 128 clean against 79, both error terms 0, same batch).
12. **No formal refinement from kernel to model** (added 2026-11-03): slot = whole pageblock, `live` / `mov`
    as blocks, fragments uncounted (§3) is an informal mapping; `peak` in the theorem includes the
    start state's content; `claim_fresh` is not the `freeNever` quantity.
13. **Patch 11** (`steer-wm`, 2026-11-03, review fixups: reserve counts claimable buddies only, locked
    order-sized compaction recheck, OOM/no-watermark override of the refusal, kcompactd polls while the
    watermark is on, hotplug allocation, histogram bounds) builds (`linux-steer11`) and has not run; the
    reserve accounting change can only lower a tainted region's reading, so the containment of §5 is
    expected to stand — to be shown by a `steer11` pair in one batch (TODO).
14. **Phase 2 of the pilot/watermark suites** still runs `stress-ng --exec` (SIGILL); port the `suite.sh`
    fix, implement `nowm` in `suite_wm.sh`, record `vm.steer_reserve_wm` in `env.txt` (TODO).

15. **Rik van Riel's GigaBlocks prototype measured on this guest** (`16`, 2026-11-03): his 36 patches cherry-pick onto
    v7.3 cleanly and both zones are tracked; on the same two mixes in one batch his tree ends at 4–5 / 7–8 of 8 regions tainted
    (production / pilot) against our boot + 1, opening regions within 1–20 s of load because the claim's 256-pageblock scan
    budget misses the target's free blocks (`gigablock_claim_partial_scan` 73–259 per run, full sweeps 0) — the misses term of
    §3 with a different sample — and because movable allocations fall back onto the kernel lists (12–17 M LRU adds into
    non-movable blocks per run, the breach term); seeding spreads each miss over up to hundreds of blocks and the typed fast
    path then places later kernel allocations wherever those blocks are. Evacuation recovers blocks (58–197 per run), never a
    region. He pays almost no daemon CPU (kcompactd 1.2 s per 3 h against our 156 s) and the same THP fallback rate, but 4× our
    kswapd reclaim and 2.7× our compaction stalls. The data says the exact index should replace his scan and the strict reserve
    his evacuation gate; the hybrid to test is his gate plus our refusal without the watermark (TODO). Not comparable: scale
    (8 GiB vs 256 GiB; 64 GiB in `19`), mixes (3 h vs 22 h soaks).
16. **The same three kernels on a 64 GiB / 16 vCPU guest** (`19`, 2026-11-04; 61 `ZONE_NORMAL` regions, one batch per mix): the
    production form's taint is its boot set at both sizes (3 of 61 regions by page_owner, 58 clean, no region opened in 3 h, 0
    breaches); ⌈peak/r⌉ is per-region and was not even paid; the control opened 30 regions in two seconds of the storm because its
    free-list walk (`vm.steer_scan` 4096, absolute) misses on lists eight times longer — `walk_miss` 51, the sampled-oracle term
    of §3 as a kernel counter, zero on the production form whose reserve keeps the walk short; Rik's tree opens 15 regions in the
    first two seconds of load and his evacuation never runs (gate closed), his visit budget cannot bind below 65 gigablocks. Costs:
    THP fallback 0.026 % (control 0), kcompactd 23 s per 3 h with **no** watermark pass (the 32-block floor is never reached on a
    zone with 16 GiB of headroom; the 189 s of `14` were that pass), and the strict refusal's slow path now attributable: 2.96 M
    directly reclaimed pages, 32 k failed direct compactions against 0 / 0.8 k for the control (the 17 memcg kills of that run were
    phase 4's cgroup, not the refusal's: see the second run) — the refusal
    should redirect, not fail (TODO). The memory-full pilot (`19` §8) keeps the containment (boot + 1, 57 of 61 clean against
    19 and 30) and shows the cost at its worst: THP fallback 3.37 % against the control's 0.51 % (1.9–2.6 vs 1.6–2.0 % on 8 GiB),
    278 M pages reclaimed directly, 1.14 M failed direct compactions, kswapd never woken — the zone is balanced as far as the
    slow path can tell; the watermark pass still never runs (min `avail` 86 blocks). Rik's evacuation never runs on the large
    guest either (gate closed). Second runs (`19` §10) reproduce every term and every cost reading; in the pilot's second run
    the watermark pass did fire (11 passes in the first anon rounds, 151 blocks, kcompactd 21 s — no visible cost) and his gate
    opened twice (14.5 k pages migrated, end state unchanged); the memcg kills of the aged run were phase 4's, not the refusal's.

17. **The contract at several nested levels** (`25`, 2026-11-04; design and Lean only, nothing built): the one-level contract
    instantiated per level of a nest (64 KiB ⊂ 2 MiB ⊂ 512 MiB), `Combined.GInv` inductive at every level for one hierarchical
    step (`Hierarchy.hstep_hinv`), the per-level bound tainted_{j+1} ≤ boot_{j+1} + ⌈peak tainted_j / r_j⌉ + misses_j + breaches_j
    (`taint_bound_level`), the peaks nesting (`peak_chain`) and the composed bound tainted_L ≤ boot_L + ⌈peak pages / (r_0 ⋯ r_{L−1})⌉
    under strict reserves and exact indexes (`taint_bound_strict_product`), level 0 literally the one-level model (`hstep_level0`),
    the hook's candidate list as a list of paths (`pathOK_iff_candidates`), two-level counter-models for each error term. The
    design cost it exposes: the composed guarantee is the *product of the reserves*, so mixing movable content into tainted
    units at a lower level divides the top-level guarantee by that level's fan-out over its reserve (today's label semantics
    are the `r = K` corner at the lower levels); a relabel that leaves a parent at its reserve is a breach by a free; and the
    pcp hazards of `20` §3.2 move to the smallest level at 32× the event rate. Open: liveness per level, the finer "clean and
    within its own reserve" variant, anything measured (TODO).

18. **The exact index inside Rik's claim path, and his gate with our strict refusal** (`17`, 2026-11-04; five patches on his
    tree, kernel `gigaidx`, four host batches of four guests on both mixes, his tree and the production form as controls in
    each): the misses term is gone (partial scans 106 → 0, 359 of 360 claims placed in the target gigablock, the first-seconds
    openings 4 → 1) and the index is exact against `/proc/pagetypeinfo` in back-to-back reads; the region count stays above
    boot + 1 on his tree for a term `16` did not name — order-9 non-movable requests (the huge zero folio, dropped by the
    shrinker and reallocated ~160× per 3 h) bypass his placement path (`order >= pageblock_order`), and his breaches (740–990
    whole blocks per run back to movable) leave no whole block on the kernel-side lists for them, so each reallocation can open
    a region; the production form serves the same request from the tainted region's reserve (0 order-9 claims). Strict
    refusal without a watermark on his tree gives our region count (3 by label, 5 clean regions, 3 in `ZONE_NORMAL`) at 96× the
    direct reclaim and 9.7 % THP fallback, memory-full 36 % with the refused requests opening all three `ZONE_DMA` regions: the
    gate alone cannot supply the demand the refusal denies, the watermark of `14` is what makes strict refusal affordable.
    Memory-full, the index opens regions through 48 exact-empty verdicts in the storm's first seconds — his ⌈peak/r⌉ term, with
    r set by the target's free blocks since his tree holds no reserve — and still ends 4 / 3 clean against his 7 / 0. Seeding
    off and the release path made reachable from the poll (it was unreachable by oversight: its only caller runs on claims,
    which a pool above high does not make) change nothing on the production mix (240 blocks returned in 23 k passes; the same
    order-9 openings in the same seconds in every index run, the end state is his evacuation worker's timing) and cost regions
    memory-full, where the blocks his seeding converts ahead are the only reserve the tree has (48 → 56 → 77 exact empties,
    4 / 5 → 5 / 6 → 7 / 8 regions with seeding, without it, with the release draining it). `16` §5.2's
    breach proxy corrected: his `movable_added_marked` is an LRU-add counter, page_owner's Movable-gfp pages in non-movable
    blocks is the measure. Open: route order ≥ pageblock_order requests through the index in his tree (one condition), the
    DMA spill of strict refusal, repeats of the single index runs (TODO).

10. **Does the THP rate decay over a long horizon?** (2026-11-05, `24-thp-decay.md`): the production mix for 24 h with a slow
    non-movable creep mimicking long uptime (60 residents/h with 1–5 h lives: page tables, open small files, idle threads — Rik's
    buildup slowed down), control `steer4` and the production form side by side. **Neither arm's THP rate decayed and the curves
    did not separate**: the mix's fallback share stayed at 0.06–0.09 % (control) and 0.05–0.13 % (production form) in every hour.
    Pageblock pollution saturated at 9.5 % of blocks on both arms once the resident population plateaued and did not grow under 18 h
    of turnover: steering with the exact index, present in both arms, packs the creep densely at block granularity, so the reserve,
    the refusal and the watermark change nothing a 2 MiB fault sees. The region count separated in the first hour (control 8 forced
    opens, 6 of 8 tainted, 2 clean by page_owner at the end; production form 1 open at h 12.9 when region 8 was full to the reserve,
    3 of 8 tainted, 5 clean, 0 breaches, 0 misses). kcompactd 70 → 55 s per hour (constant in time; 1.7 % of a CPU); the
    requester-side cost is flat in time but stepped ×3.3 (direct reclaim) when the tainted count went 2 → 3; the control's direct
    compaction grew +15 % stalls per hour over the day at constant success. The THP-rate case for the production form over a
    steered control cannot be made from this mix at 8 GiB; the capability is the region census. Open: the same creep on an
    unsteered `base` kernel (the comparison Rik's 74 % vs 42 % was).

19. **The strict refusal redirects instead of failing the zone** (`26`, 2026-11-06; `steer-wm` patch 15 on the production form,
    kernel `steer10rd`, one same-batch memory-full pilot of four 8 GiB guests, the 64 GiB pilot in `26` §6). Item 16's fix, in two
    parts behind sysctls that default to 0. The **accounting** (`vm.steer_wm_account` + `vm.steer_refuse_kswapd`: a movable caller's
    watermark order check, kswapd's balance test and compaction's tests count only whole blocks it may take — the kernel's CMA /
    highatomic discount, Johannes's `defrag_mode` pattern) keeps the production form's containment and dynamics exactly (0 opens in
    the churn, region 7 at the storm, 5 clean regions, 0 breaches) and removes about forty per cent of the requester's bill (THP
    fallback 2.73 → 1.70 %, direct reclaim 0.60×, stalls 0.59×, failed direct compactions 0.55×) at the control's daemon CPU:
    **it should join the production form** (one run; a second batch before the default moves). The **redirect** (`vm.steer_redirect`:
    a refused request goes on into the kernel's typed fallback under the reserve rule, with the same guard on the fallback path that
    `Refinement.lean` had to assume covered) is correct — 0 breaches, every claim a `relabel` step of `KRules.strict` — and buys the
    most relief (both parts: THP fallback 1.23 %, direct reclaim 0.24×, stalls 0.15×), but the only unprotected blocks at a refusal
    are a tainted region's whole free non-movable blocks above r, and taking them for movable content is what the strict refusal
    had, de facto, been preventing: the non-movable side loses its pool, crosses the reserve (allowed), is refused 12–13 k times by
    R4, claims 1 400–1 700 blocks instead of 55 and opens the next region at +121 s instead of +1 516 s. Same end state on this mix
    only because the pilot's non-movable volume exceeds a region; on a mix that fits one, the redirect pays ⌈peak/r⌉ where the
    production form pays nothing (`24` §3). The inverted density invariant of `03`, measured: the refusal enforces a stronger packing
    than the rule states, the redirect only the rule. Not in the production form; a relabel threshold above r and a boot-region-only
    redirect are filed. The guard's counter read 0 on the run that can read it: the production form's `mov_breach 0` was the truth
    on this mix, not only the counter's view.
    At 64 GiB, where the boot region idles 164–172 unreachable whole free blocks and the control's third run reads THP fallback 4.80 %
    with 312 M pages reclaimed directly and no kswapd or watermark pass, the redirect converts ≈ 250 of those blocks, the background
    machinery starts for the first time on that geometry and the bill falls tenfold (both parts: stalls 0.013×, direct reclaim 0.02×)
    at the same 59 clean regions and no R4 refusal. The accounting alone there (second batch, 2026-11-09, `26` §6.1) does better
    without spending the boot region: THP fallback 0.03 % against the control's 4.15 %, direct reclaim 0.011×, stalls 0.007×,
    kcompactd woken 11.6 k times for order-9 work at a third of the control's CPU, the boot region's 512 labels untouched, 0 R4
    refusals — Johannes's `defrag_mode` loop on the reserve's per-order view. The accounting is the fix at both sizes; the redirect
    is not needed where it has targets and costs packing where it has few. **Adopted 2026-11-09 as production form v2 (`27`)**: re-baselined against the first
    form in four same-batch pairs (both mixes, 8 and 64 GiB) — containment identical on all, the requester's bill 0.49–0.75× on
    the 8 GiB pilot, ≈ 0.01× at 64 GiB on both mixes, stalls 0.35× and THP fallback 0.12× on the 8 GiB production mix, kcompactd
    CPU unchanged, kswapd doing the reclaim; the redirect stays off.
    *2026-11-19 (`28`)*: the measurement opens of `TODO.md` are closed. v2 reproduces on three more same-batch runs and independently of
    the host's load; the `misses` term of the bound is real on the first form (A28: 13 misses, 11 regions opened in the storm, the bound
    held with the term paid) and W28's `walk_steps` histogram on both kernels shows the capped walk's find error is all-or-nothing in
    the chosen region's buddies on the walked list, the same on control and v2 — what zeroes the term is patch 12's R4 on the
    non-movable side (29 misses refused, 0 regions), not the reserve rule; `19` §4 is corrected by addendum. The watermark's unit stays
    r = 32, the control's cap stays 4096, and a refused THP fault already compacts by its gfp: v2's accounting is the fix, the residue
    70 failed `hi` requests per hour at 64 GiB, at most 2 of them THP faults in 3 h.

20. **Redirect variants that keep the non-movable pool, and the reserve as a fraction** (`30`, 2026-11-19; `steer-rd` patches 16
    and 18 on v2, kernels `steer16` / `steer18`, four same-batch host batches). The two variants `26` §7 filed — a relabel threshold
    above r (3r) and a redirect confined to boot-reserved regions — and a third that confines the redirect to whole free blocks, all
    on the memory-full 8 GiB pilot against v2 and `26`'s redirect. **Item 1**: v2's accounting leaves nothing to gain in containment
    (boot + 1, 0 breaches, 5 clean regions in all eight arms), and the redirect's residual relief — THP fallback ≈ 0.6×, stalls ≈ 0.2×,
    direct reclaim ≈ 0.35× of v2 — comes entirely from the kernel's half-free block relabel at sub-pageblock orders, which no
    whole-block rule reaches: the variants' held counters read 0, and the whole-block-only redirect is v2 in every number (0 claims
    in 124 M redirected refusals, the boot region's labels 334 → 450, the next region at the storm). Relief and pool loss are one
    event seen from the two sides; no variant is a candidate; the redirect stays off. **Item 2**: r = 77 (15 % of the region,
    `vm.steer_reserve_pct`) against r = 32 in three pairs — 8 GiB production mix and pilot, 64 GiB production mix — changes no
    containment number anywhere (no region opened in any churn, boot + 1 at the 8 GiB storms, 60 of 64 clean at 64 GiB) and costs
    the movable side at the strict refusal that enforces it: pilot THP fallback 1.39 → 2.11 % and stalls 1.41× (outside v2's band),
    production-mix refusals 1.11×, at 64 GiB refusals 5.2× and a phase-5 THP probe at 82 % success before compaction (100 % after).
    The reserve protects the non-movable stream between refills — a volume in blocks set by the workload, not a share of the unit
    — so it **stays an absolute 32 whole pageblocks**; `22` §6's r* ≈ 77 is the proved bound's slack at 765 GiB (worst case one claim
    per r blocks across regions, which the fill-tainted-first pick never does), a proof item rather than a knob. The form is
    unchanged; the fraction knob stays as a tool, 0 by default. Filed: r = 16 on the pilot.

21. **Evacuation's scanner and gate driven by the index, and liveness in Lean** (`31`, 2026-11-19; `steer-evac` patch 17 on
    `steer-wm` 1–14 + 15, kernel `steer17`, one same-batch production-mix run of four 8 GiB guests: v2, v2 + evacuation as `23`,
    v2 + evacuation with the index, the first form). `23`'s three opens closed. The **scanner** walks only the blocks patch 3's
    index says can hold movable content the pass may move — never a wholly free block, a non-movable-labelled block only with a
    recorded residue or on every 4th, deep, sweep — and skips 48 % of block visits: pfns scanned per page moved 91 → 31 at
    **unchanged kcompactd CPU** (254 s in both arms, 17 µs per page moved, 4.9 µs above v2's watermark passes): `23` §3.5's budget
    was a pfn count, the worker's cost is migration. The **gate** adds the LRU folios the scanner meets inside non-movable-labelled
    blocks (`mixed_pages`) and now counts 1 161 of the 1 780 residue pages it was blind to — 2.3 blocks under its 8-block threshold,
    all file pages, and it is right not to fire; the storm-opened region ends at 101 movable pages (v2: 24 k), 0 THP and 0 anon left
    in either tainted region of the index arm. The **put-backs by class** (the kernel's measure of the pinned set): file pages with
    buffer heads (the jbd2-held class B of `13`) 73–78 %, anon 17–20 %, plain file 5–6 %, **THP 0** in 15 M moves, non-LRU 0 — per
    attempt and transient; no class stays behind for the run. Containment identical in all four arms (boot + 1 at the storm, 5 clean
    regions, 0 breaches), 40 more whole free blocks in the tainted region at the quiet point, +40 % kcompactd CPU. A tainted region's
    movable content can be removed; its label is kept by its non-movable content (346 pages in the storm's region, 103 k in the boot
    region) and only the relabel gate of `25` §6.2 could clear it. **Lean**: `Liveness.lean` — `Live p s i j` (the gate's preconditions
    with the pinned pages `p` explicit) gives `evacuate_progress`, `evacuate_drains` in exactly `mov i − p` steps, composed with
    `ReserveInv` and the tagged trace (no miss, breach or fresh claim), and `sweeps_bounded`: progress in bounded sweeps unless pinned;
    standard axioms, no `sorry`. Evacuation stays off in v2; if on, with `vm.steer_evac_index = 1`.

22. **The hierarchical contract in the kernel** (`33`, 2026-12-08; `steer-hier` patches 20–22 on the `steer-rd` tip, kernel `hier`
    with 64 KiB pageblocks; 8 GiB pilot mix and 3 h production mix, four same-batch arms each). The contract of `25` at the 64 KiB
    unit, the 2 MiB block and the 1 GiB region at once. The **reserve profile** was decided first: (r_0, r_1, r_2) = (K_0, K_1, 32),
    mixing only at the top — the inverted PMA's thresholds chosen so that each target (2 MiB THP, 1 GiB) keeps its best bound. The
    **pcp layer** is a label re-check on the pcp allocation path (patch 20). The **prototype** (patch 21) adds an exact level-1
    index, bottom-up claims with Rik's whole-run relabelling, the movable up-chain check, the relabel gate and per-level counters.
    Both error terms are zero at both levels in every run; tainted 2 MiB blocks equal ⌈labelled units / 32⌉ exactly; against v2 in
    the production mix 16 more clean 2 MiB blocks of 4096 during the load, none after the suite, and **one more clean region of 8
    at the end in both batches** (no forced open at the storm: the level-1 refusal spills to the other zone's labelled units). The
    costs are the 64 KiB pageblock's, not the rules' (fast path −3 to −6 % on anonymous faults; reclaim and compaction counters
    equal with the level-1 rules off), which points at Johannes' per-cpu pageblock work rather than at the contract. Lean: the four
    follow-ups of `25` §8 proved. One 64 GiB pair (2026-12-09): 58 clean regions of 64 against v2's 57, 136 more clean 2 MiB blocks, +47 % movable allocation
    stalls. Open: repeats at 64 GiB, a level-0 packing rule, the level-1 watermark pass, the cost of a
    refused level-1 claim.

23. **The region cap removed** (`32`, 2026-12-09; `steer-rd` patch 19 on the v2 tip, kernel `steer19`). The series sized four
    per-region arrays by `STEER_MAX_REGIONS` = 64 and switched steering off for a larger zone, so v2 had never run above 61
    regions (`29` §5.4). Patch 19 allocates them per zone at init, as the exact index already was; no rule changes, the fast path
    stays O(1), the picks and the watermark terms are O(N) reads. 8 GiB same-batch pair: containment identical to v2, cost
    inside v2's range. **128 GiB (125 `ZONE_NORMAL` regions), same batch as Rik van Riel's tree: 1 region opened beyond boot
    against 51; clean regions by page_owner 121 of 128 against 79; misses 0, breaches 0**; requester cost nil on both (THP
    fallback 0.000 %, 528 against 453 stalls in 3 h), kcompactd 27.5 against 40.1 CPU s. The bound has no N in it and now the
    kernel that enforces it has none either. Open: the cap survives on the side branches (`steer-rd16`, `steer-evac17`,
    `steer-bpf`'s hook ABI, `steer-hier`); the memory-full pilot at 128 GiB was not run.
24. **The unsteered control and the growing creep** (`34`, 2026-12-11; closes the two opens of `24`). Under `24`'s creep an
    unsteered v7.3 keeps pageblock pollution at the level of the steered arms (9.5 %, Johannes's hygiene) and its THP rate
    flat, but taints all 8 regions in the first hour (clean at the end 0 / 2 / 5 of 8 for `base` / `steer4` / v2). With
    residents that never exit, the live volume reaches 2.8 regions' worth and v2 opens exactly ⌈peak/K⌉ = 3 regions, one
    per region's worth, never ahead of the volume, with zero breaches (⌈peak/r⌉ = 45); `steer4` taints all 8 and shows
    Rik's decay (THP success 99.9 % → 37 % at 82 % of blocks polluted, onset at 20–28 %) where v2 holds 93 % at 38 %.
    kcompactd costs 10–23 CPU s/h more per tainted region; the requester-side cost at 4–5 tainted regions is confounded
    with memory pressure.
25. **The two-level prototype against its pageblock-size control** (`36`, 2026-12-12; `steer-hier` patches 23–25, kernels
    `hier25` and `steer10rdpb4`; closes the opens of `33` and `34` §6). With production form v2 rebuilt at 64 KiB pageblocks
    as the control, the prototype's gain of one region at 64 GiB and its cost (stalls about ×2) turn out to be the
    pageblock's; what the middle level of the contract adds is +119 / +114 clean 2 MiB blocks and error terms that stay
    zero — and, at 8 GiB under the production mix, the difference between 8 forced region opens with 8.3× v2's stalls
    (control) and none with 2.6× (prototype). A refused level-1 claim costs 0.69 µs; in a dry zone that is −18 % loopback
    and patch 22's stamp returns two thirds of it (kept, `vm.steer_h` = 31). The level-1 pass with a movable-page count
    still fails to progress in 83 % of runs; a level-0 packing rule changes nothing the contract counts under profile A
    and is not adopted. With a ballast holding the mix's memory constant while the creep taints 2 → 5 regions, v2's
    requester-side cost shows no step per tainted region (the rise of `34` was shrinking memory) and kcompactd at most
    about +10 CPU s/h per region, under pressure only.

## 9. Reproduce

```bash
cd ~/workspace1/repos/MM-specs/experiments/quick-suite          # kernels: patches in kernels/<series>/ on v7.3, builds under /raid/ziy/build/linux-<stem>
sg kvm -c 'PORT=2351 MAXT=16200 ./host/run-arm-wm.sh steer10agecaprsv32wmstrict 1'   # production form, 3 h mix (+ control: … steer4agecap 1); the runner derives linux-<stem> from the arm name —
sg kvm -c 'PORT=2352 MAXT=7200  ./host/run-arm-wm.sh steer10pilotcaprsv32wmstrict 1'  # memory-full pilot.  KERNEL=, if given, is a full Image path, never a stem (corrected 2026-11-03)
./host/wm_tables.sh && python3 -I host/probe1g_table.py results 'steer10' --md                       # containment, cost, clean regions
export PATH=$HOME/.elan/bin:$PATH; (cd ../../specs/MMSpecs && lake build)                            # the theorem chain, no sorry
```
