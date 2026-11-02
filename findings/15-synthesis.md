# 15 — Synthesis: what the prototype series of 2026-10-29 … 10-31 established

Date: 2026-10-31 (written 2026-11-02). Read this first; it is self-contained and points into
`findings/04` (the proposal), `07`–`14` (the experiments, one note each) and
`specs/MMSpecs/MMSpecs/{Patchsets,Proposal,ModelGaps}.lean` (the proofs). Every number below is
taken from the tables of those notes; where two notes disagree the later one is cited and the
disagreement named. Guest throughout: arm64 QEMU, 8 GiB / 8 vCPU, kernel v7.3 with
`page_owner=on`; `ZONE_DMA` = 1 GiB regions 1–3, `ZONE_NORMAL` = regions 4–8; boot reservations
taint regions 1, 3 and 8, so "boot" = 3 and the best any policy can reach after one storm that fits
a region is boot + 1 = 4 of 8.

## 1. The question

A 1 GiB range is usable for a gigantic page only while every frame in it is free or migratable;
one slab page, page table or kernel stack pins it for as long as that allocation lives, and
compaction cannot help. v7.3 places such non-movable fallbacks wherever the head of a free list
happens to point, so the number of pinned 1 GiB regions tracks the number of *events*, not the
live volume of non-movable memory (van Riel: 0 of 754 ranges free after 53 days). The study asks
whether a placement rule for non-movable memory — general enough to leave the policy to an eBPF
hook — can carry a proof that the number of tainted regions is bounded by the live volume, and
whether a kernel that implements it keeps that bound under hours of realistic churn, at what cost.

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
| | `taint_bound`, `gigaCapable_bound` | "fill a tainted region with room before opening a clean one" keeps tainted ≤ ⌈peak/K⌉, hence regions − ⌈peak/K⌉ stay 1 GiB-capable | 07: the storm's live reclaimable slab peaks at 3.7 GiB, 3 + ⌈3.7⌉ = 7 of 8 regions, met with equality by both kernels |
| policy (`Proposal.lean`) | `taint_bound_policy`, `admissible_choice`, `refuse_admissible`, `canonical_admissible` | every `Admissible` policy (any tie-break, including refusal) inherits the bound | 07: 1029 of 1033 claims into tainted regions, regions fill 492–512 of 512 blocks one by one |
| sampled oracle (`ModelGaps.lean`, `Sampled`) | `taint_bound_misses`; `sampled_bound_fails`, `sampled_one_miss`; `sampledAdmissible_iff_admissible`, `taint_bound_exact`; `indexOracle_exact` vs `sampleOracle_sound` | a policy acting on a *sample* of the free state keeps only tainted ≤ boot + ⌈peak/K⌉ + misses; the term is needed and tight; a `Complete` observation (per-region index) removes it | misses = fresh claims not forced: 4–5 per run with the 64-entry sample (08), 0 with the per-region index (12: `claim_fresh == claim_fresh_forced` at every snapshot) |
| movable side (`MovableSide`) | `movable_bound_fails`; `taint_bound_reserve`, `reserve_K_mov`, `reserve_K_openFresh` | without a movable-side rule one movable page can fill the only tainted region and force a fresh open under an exact oracle; with a reserve of r slots per tainted region, tainted ≤ boot + ⌈peak/r⌉ (r = K is "no movable page in a tainted region") | 12: 6–17 *forced* fresh claims per 3 h because the tainted region holds 1–4 % of the zone's free order-10 buddies; r = `vm.steer_reserve` in whole free pageblocks (11) |
| both at once (`Combined`) | **`taint_bound_general`**; `taint_bound_reserve_sampled`, `taint_bound_reserve_policy`; `taint_bound_escape`, `escape_bound_fails`, `clean_full_movable_demand` | tainted ≤ boot + ⌈peak/r⌉ + misses + breaches for any movable-side rule; under `Rules.reserve` breaches = 0; under `Rules.escape` (let movable pages in when every clean region is full) the breach term stays and is tight, and a breach needs live movable content ≥ (regions − tainted)·K | breaches = `mov_breach`: 0 in every strict run; 1.9–5.7 k in the escape pilots (11); 8–18 k on the aged mix and 4.3 k on the pilot for the soft watermark (14) |
| lifetime (`Combined` free gate, `Conservative`) | `gtrace_nrTainted_eq`, `nrTainted_eq_claims`, `fresh_claims_bound`, `claims_bound`, `taint_bound_conservative` | if a claimed slot is never given back, tainted = boot + fresh claims exactly, so the bound is a bound on the kernel's `claim_fresh` counter; every bound holds under any free gate by inclusion | 09: no userspace knob recovers a region, so the conservative reading is the one the data supports |

The exact-index, strict-reserve kernel makes both error terms zero, and its measured region count
is boot + 1 in every run of both mixes (§5). `MStep.evacuate` / `GStep.evacuate` show that an
evacuation worker can never break the bound; its liveness role is not proved and the worker was
never built.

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
| `probe-debug` (one patch) | `lru_add_drain_all()` at the top of `alloc_contig_frozen_pages()` | — | class-A refusals of the 1 GiB probe 14 of 14 → 0 of 7 on the debug guest | 13 §5.2 |

## 5. The aged runs across kernels

Production mix (`age` + `cap` tokens): 3 h of mixed churn at ≈ 25 % headroom — anon rounds of
25–50 % of RAM alternating `MADV_HUGEPAGE`, fork/pthread bursts and a gcc loop, a 20 k-file tree,
a 2 GiB page-cache file with `drop_caches` — then the capped slab storm (512 MB memcg, peak
≈ 0.45 region) and the suite's phases 2–6. "Regions" are of 8: label view / page_owner view;
"clean" = regions with no allocated non-movable page at the end (the headline metric of 13).
Churn-phase deltas; 08's arms have no churn-phase split (whole-run values in brackets).

| kernel, arm (runs) | regions after churn → end | clean at end | fresh claims: churn → end (of which forced) | breaches | THP faults fallen back in churn | direct reclaim in churn, M pages | kcompactd CPU s in churn |
|---|---|---|---|---|---|---|---|
| v7.3, `baseagecap` (2) | — / 6, 7 → — / 6, 7 | 2, 1 | no counter; 400 claims spread over all 8 regions | — | [2.6–2.9 k, whole run] | [2.6–2.8, whole run] | — |
| patches 1–3, `steeragecap` (2) | 7 / 6 → 7 / 6 | 2 | 4–5 → 4–5 (0: all were sampling misses) | — | [as above] | [as above] | — |
| patches 1–4, `steer4agecap` (3) | 7 / 6, 5 / 4, 5 / 4 → same | 2, 4, 4 | 8–11 → 8–11 (all) | — | 2.1–2.6 k of 4.1–4.8 M (0.05–0.06 %) | 1.3–1.7 | 1.1 (one run) |
| patches 1–9 strict r = 32, `steer9agecaprsv32strict` (2) | 3 / 2 → 4 / 3 | 5 | **0 → 1** (the probe's claim at 10 845 s) | 0 | 549–648 k of 4.0–4.3 M (13.8–14.9 %) | 165–204, kswapd 0 | 0 wakes |
| patches 1–10, watermark soft r = wm = 32, `steer10agecaprsv32wm` (2) | 4 / 3, 3 / 2 → 4 / 3 | 5 | 5 → 5, 10 → 11 (all) | 18 053, 8 362 | 1.3–1.6 k (0.03 %) | 0.4–0.8 | 199–213 |
| **patches 1–10, watermark strict, `steer10agecaprsv32wmstrict` (2)** | **3 / 2 → 4 / 3** | **5** | **0 → 1** | **0** | **2.5–2.9 k (0.05–0.06 %)** | **1.1–1.3** | **189–191** |

Memory-full pilot (`pilot` token: anon rounds up to 70 % of RAM plus a 3/8-of-RAM file, 25 min,
0.3–0.7 GB free), the regime 08 §3.5 found first:

| kernel (runs) | fresh claims (forced) | regions label / page_owner, end | clean at end | breaches | THP fallback in churn | kcompactd CPU s |
|---|---|---|---|---|---|---|
| patches 1–4 (2) | 64–77 | 5 / 7, 6 / 6 | 1, 2 | — | 1.6–2.1 % | — |
| patches 1–9 strict (4) | 0 → 1 | 4 / 3 | 5 | 0 | 28–52 % | 0 |
| watermark soft (1) | 122 | 6 / 6 | 2 | 4 334 | 2.9 % | 76 |
| **watermark strict (1)** | **0 → 1** | **4 / 3** | **5** | **0** | **1.9 %** | **40** |

Three caveats on these tables. *Same-batch comparison only:* the host ran 4–6 guests at a time and
absolute churn work varies by 2× between batches (88 k compiles for the two 2026-10-30 controls, 174 k
for a strict run that ran mostly alone), so cost figures are comparable only within the
2026-10-31 02:51 batch (control run 3, the four watermark runs); counts per unit of work (fresh
claims, breaches, fallbacks per THP) are robust. *Two runs per arm* (three for the patch-4
control, four for the strict pilot); the containment numbers are identical across repetitions,
the cost numbers have the usual 2× spread. *The old 1 GiB probe column is omitted on purpose* —
it read 1 of 3 on every aged kernel and measured something else (§7).

## 6. The production form and what it costs

The form that holds the bound is **strict refusal plus the watermark** (14 §5.1): on top of
steering (`vm.steer_nonmovable` bit 1) and the exact index, the reserve (bit 8,
`vm.steer_reserve = 32` whole free pageblocks per tainted region), the refusal (bit 16 or
`vm.steer_reserve_strict = 1`) and the kcompactd watermark (`vm.steer_wm_blocks = 32`). What it
buys, on this guest: no fresh region opened in 3 h of churn at 25 % headroom nor in 25 min with
memory full; boot + 1 regions at the end of every run (4 / 3 of 8, against 5–7 / 4–7 for the
controls); five of eight regions, three of the five `ZONE_NORMAL` regions, with no non-movable
allocation at all, against zero `ZONE_NORMAL` regions for every control and escape arm; the tainted
region pinned at exactly r free whole blocks at every sample. What the requesters pay: nothing
visible — THP fallback at the control's rate with the control's number of THPs, direct reclaim
and allocation stalls at or below the control's, THP fault p99 unchanged. What the daemons pay:
kcompactd ≈ 190–213 s of CPU per 10 800 s churn, i.e. ≈ 0.25 % of the 8-vCPU guest, moving
≈ 20 MB/s, 43 % of its region passes without gaining a block; in the memory-full pilot 0.5–0.7 %
of the guest, kswapd reclaim doubled, direct compaction twice and allocation stalls seven times the
control's (still 3–8× below the refusal alone). The soft watermark without the refusal is not a
production form: it breaches the reserve whenever every clean region is full
(`clean_full_movable_demand`), and on the memory-full pilot that is the normal state (122 fresh
opens, the control's end state).

Two corrections to earlier notes belong here. The strict reserve's "−25–35 % churn throughput"
of 11 §4 compared runs from different host batches; within one batch the refusal changes the work
done by less than 1.5 % (14 §5.6, pointer in 11 §4). And the escape forms' "tie" is not noise: it is
the breach term of `taint_bound_general`, thousands of breaches per run once movable demand exceeds
the clean capacity, exactly as 10 §3b predicted before the kernel was built.

## 7. Two lessons about measurement

**Lifetime (09).** After three hours of churn every kernel carries ≈ 70 extra blocks of
≈ 2.4–2.7 k non-movable pages (10 MB) in four of the five `ZONE_NORMAL` regions. They are slab
pages kept alive by one live object among hundreds of dead ones — a cross-section of 5–14 allocation
sites per block (task structs and stacks of exited stress-ng threads next to a live kworker's, buffer
heads, inode and dentry slabs, SVE state, bio pools, vma and maple nodes) — plus permanent vmalloc
bookkeeping (one `vmap_area` and one kernel PTE page per mapping) and `page_owner`'s own stack depot.
Ten removal steps (`drop_caches` 1/2/3 in either order, idle timeout, process teardown, global
reclaim, journal checkpoint, SLUB shrink, compaction) freed 2.5 k pages and cleaned one block of
55; unmounting the churned filesystem cleaned none. No single site category cleans a block, so
segregating sites would not recover a region; only never opening it does. Hence the spec's
conservative reading (10 §3c: a claimed slot is permanent, tainted = boot + fresh claims) and the
measurement rule used from 12 on: **count regions opened, not residue pages** — the kernel's
`claim_fresh` counter is the quantity the theorem bounds, and the storm's survivors (`U_po`
≈ 0.11 in every aged arm) do not discriminate policies at all.

**The 1 GiB probe (13).** The hugetlb probe read 1 of 3 at the end of every aged run on every
kernel, including the strict runs whose regions 4–6 held no non-movable allocation. The cause is in
the allocator, not in the regions: `alloc_contig_frozen_pages()` refuses a whole 1 GiB candidate
under the zone lock at the first page with a reference and no LRU bit, *before* the step that would
drain the per-CPU LRU folio batches, and an idle CPU keeps its last ≤ 31 folios in such a batch
indefinitely (class A); once those are drained, ext4 metadata buffer pages that jbd2 or the mount
references fail migration (class B) — movable by gfp, block label and LRU state, pinned in practice,
one `ZONE_NORMAL` region permanently on this guest in every configuration. Neither class is visible
to any userspace census, and the old number equals the kpageflags "content-free" region count in
158 of 158 snapshots. The headline capability is therefore the **clean-region count by page_owner**
(strict reserve 3 of 5 `ZONE_NORMAL`, every control 0 of 5), and the traced three-pass probe
(`probe_1g.sh`: as is / after drain / after a journal flush, with the stopping page and its class) is
the secondary number: on the aged strict run it gives 2 of 3 while the phase-4 deletion is still
writing metadata and 3 of 3 once the guest is quiet (13 §6.5). Every earlier "got / asked" figure in
06–12 is reinterpreted this way; no conclusion drawn from region counts or the claim trace changes.
A one-line kernel fix (drain first) removes class A on a quiet guest and is a candidate for upstream.

## 8. What remains open

Pointers: 14 §6, 13 §8, 10 §4, `TODO.md`.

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
5. **Block granularity and the pcp layer** are still outside the model (04 §8 items 2–3); 11 §5.2
   found the block-granularity gap empirically (K must be counted in whole free pageblocks because a
   claim under `ALLOC_NOFRAGMENT` takes order-≥ 9 buddies only).
6. **The pack arm's claim count** (2× during churn in 08, 60 % more in 12) with no end-of-run
   difference is unexplained: best-fit refill drains the typed pool's fuller blocks first.
7. **Scaling.** r = 32 is 6 % of a region on an 8 GiB guest; on a 765 GB node the same rule
   reserves a smaller fraction and the THP cost should scale with the share of order-9 demand that
   finds no clean whole block. Single node, two zones, 4 K pages, arm64 only.
8. **The eBPF hook surface is not built**: the prototype's policy is fixed C. From the series, the
   hook `pick_tainted` would receive the per-region index (free buddies per region, migratetype and
   order — `zone->steer_free`), the per-region taint counts (`steer_nm`) and whole-free-block counts
   (`steer_free_blocks`), and the reserve r; what it must respect is now exact: the candidate list it
   sees must be `Complete` for "a tainted region with a free buddy of this order exists" (10 §2 — an
   index, never a list sample), and the kernel around it must enforce 10 §3b (i)–(iii): no movable
   allocation, evacuation or compaction target takes a tainted region below r free blocks, a clean
   region is opened only with ≥ r free blocks, and non-movable requests may use the reserve. The hook
   can order and refuse; it cannot make the bound worse than boot + ⌈peak/r⌉.
9. **Probe follow-ups** (13 §8): a full suite run on the `probe-debug` kernel to confirm the as-is
   pass equals the drain pass at the end of a real run; `summarize.py`'s headline hugetlb column still
   reports the old metric; whether jbd2 could be asked to checkpoint a buffer whose only reference is
   on its checkpoint list is a filesystem question outside this study.
10. **A forced-claim dump** (12 §4): how empty "every tainted region empty" was at each forced claim,
    one buddy short or hundreds.

## 9. Reproduce

```bash
cd ~/workspace1/repos/MM-specs/experiments/quick-suite          # kernels: patches in kernels/<series>/ on v7.3, builds under /raid/ziy/build/linux-<stem>
sg kvm -c 'KERNEL=steer10 PORT=2351 MAXT=16200 ./host/run-arm-wm.sh steer10agecaprsv32wmstrict 1'   # production form, 3 h mix (+ control: KERNEL=steer4 … steer4agecap)
sg kvm -c 'KERNEL=steer10 PORT=2352 MAXT=7200  ./host/run-arm-wm.sh steer10pilotcaprsv32wmstrict 1'  # memory-full pilot
./host/wm_tables.sh && python3 -I host/probe1g_table.py results 'steer10' --md                       # containment, cost, clean regions
export PATH=$HOME/.elan/bin:$PATH; (cd ../../specs/MMSpecs && lake build)                            # the theorem chain, no sorry
```
