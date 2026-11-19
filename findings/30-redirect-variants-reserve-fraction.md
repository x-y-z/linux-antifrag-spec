# 30 — Two redirects that keep the non-movable pool, and the reserve as a fraction of the region (steer-wm patch 16)

Date: 2026-11-18 (runs 2026-11-18/19). Three host batches of four 8 GiB guests and one of two 64 GiB guests. Tables:
`30-redirect-variants-reserve-fraction-tables.md`. Kernel: patch 16 on the production form v2 tip (`kernels/steer-rd/0016-*.patch`
on patch 15, build stem `steer16`, `kernels/steer-rd/SERIES.md`). Two open items of `TODO.md` (2026-11-18): the redirect variants of
`26` §7 item 3, and the reserve as a fraction of the region (`22` §6, `19` §5).

## 1. The question

The study's object is a bounded anti-fragmentation mechanism for the page allocator (`AGENTS.md`): an explicit contract between the
allocator and the placement policy, and a proved bound on how far non-movable memory spreads — tainted regions ≤ boot + ⌈peak/r⌉ +
misses + breaches, both error terms zero under the strict rules (`10`, `15` §3, `20`, `Refinement.lean`). The 1 GiB region is the unit of
measurement. Production form v2 (`27`: patches 1–12 + 15, the accounting on, the redirect off) holds the bound on every mix and
geometry measured, and `27` left two questions about its parameters open:

1. **The redirect.** `26` built it (patch 15, `vm.steer_redirect`): a movable request the strict pick refused goes on into the kernel's
   typed fallback under the reserve rule — Rik van Riel's type-follows-content claim of a wholly free non-movable block, with this
   study's reserve in front of it. It is correct (0 breaches; every claim a `relabel` step of `KRules.strict`) and it buys the most
   requester-side relief of `26`'s arms, but it spends a tainted region's whole free non-movable blocks down to r, where the refusal
   had kept them for the non-movable side: on the 8 GiB pilot the non-movable side then crossed its reserve, was refused 12–13 k
   times by R4 and opened the next region at +121 s instead of +1 516 s. `26` §7 item 3 named two one-line variants that would take
   only the blocks the non-movable side does not need — a second threshold above r for the relabel, and a redirect confined to the
   regions whose taint is boot's (never freed, so never claimed back) — and asked whether either keeps the relief without the price.
   Since then v2's accounting has removed most of the requester's bill on its own (`27`: 0.49–0.75× on the 8 GiB pilot, ≈ 0.01× at
   64 GiB), so the question is now narrower: **is there anything left for a redirect to gain over v2, and can a variant gain it
   without paying a region or the pool?**
2. **The reserve's unit.** r = 32 whole pageblocks per tainted region is 6.25 % of a 1 GiB region of 2 MiB blocks; it was set once on
   the 8 GiB guest and never changed. `22` §6 extrapolated the bound to 256 and 765 GiB nodes: ⌈peak/r⌉ with r = 32 is vacuous for a
   build host at 8 % of RAM or Rik's measured 13 %, and the reserve that keeps an eighth of the node capable is r* ≈ 77 blocks ≈ 15 %
   of a region at either size — the same fraction, because peak and the region count both scale with RAM. `19` §5 made the same
   point for the kcompactd watermark (an absolute 32-block unit the 64 GiB zone never reaches). **Should the production form state
   its reserve as a fraction of the region?** The experiment is a same-batch pair at r = 32 and r = 77 on both mixes.

Both items are the contract's *parameters*, not its rules: the bound's form does not change, only r in ⌈peak/r⌉ and, for the redirect,
which `relabel` steps the kernel takes among those the strict rule already admits (`26` §8).

## 2. What was built (patch 16)

Four sysctls, all default 0, so that v2 is unchanged until they are set; one counter split; one bookkeeping array.

* **`vm.steer_r_relabel` — the relabel threshold.** With the redirect on, `steer_mov_fallback_pick()` admits a whole free buddy on a
  non-movable list only if its tainted region keeps max(r, r_relabel) whole free blocks after the take; the pick's rule for the
  Movable lists stays at r (that is `Rules.reserve`; the threshold is a choice among the relabels the rule admits). The suite's
  bare `relabel` token sets 3r = 96, the value `26` §7 named. Counter `mov_relabel_held`: fallbacks that had a block admissible at r
  and none at r_relabel.
* **`vm.steer_redirect_boot` — the boot-confined redirect.** `steer_init_reserved()` already counts, once at boot, the pageblocks
  that hold memblock-reserved pages (memmap, kernel image, early allocations) into `steer_nm[]`; patch 16 keeps a copy of that
  count per region (`zone->steer_boot_nm[]`, debugfs line `zone X boot_nm:`). With the sysctl on, the redirect relabels only in
  regions with `steer_boot_nm[r] > 0` — the regions boot tainted, whose taint never dies, so the relabel can never be what keeps a
  region from going clean, and whose idle whole blocks are the ones `26` §6 saw idle (129–166 blocks in the 64 GiB boot region).
  A region that a later claim opened keeps its whole free non-movable blocks for the non-movable side. Counter `mov_bootrd_held`.
* **`vm.steer_reserve_pct` and `vm.steer_wm_pct` — the reserve and the watermark as a fraction of the region.** r = ⌈pct ×
  pageblocks-per-region / 100⌉ (512 blocks per region here: 15 % → 77, 6.25 % → 32), written through to `vm.steer_reserve` so that
  every reader of r — the pick, the guard, the compaction target check, the watermark's `avail`, R4's `openFresh`, the accounting —
  sees one value; `vm.steer_wm_pct` does the same for `vm.steer_wm_blocks`. The suite's `pct<N>` token sets the reserve after
  `rsv<N>`. The watermark's unit was **not** changed in the runs below (§5 says why).
* **`mov_guard_bulk`.** `rmqueue_bulk()` calls `__rmqueue()` in a loop under one hold of the zone lock and re-enters it in the claim
  or steal mode that served the previous page; a strict refusal by the guard on that continuation was counted as
  `mov_guard_refused` together with the plain path's (a movable request whose Movable lists were empty at every order), which `26`
  §9 listed as a limitation. `__rmqueue()` now notes at entry whether it was entered in `RMQUEUE_NORMAL` mode; the guard counts
  the continuation's refusals as `mov_guard_bulk` and the plain path's as `mov_guard_refused`; a redirected refusal's stay
  `mov_redirect_guard`.

Lineage: the redirect is Rik's type-follows-content claim under this study's reserve (`26` §2.3); the two variants are placement
choices among the `relabel` steps `KRules.strict` admits, in the direction of Farach-Colton's inverted density invariant (`03`: pack
non-movable content into few regions — the refusal enforces a stronger packing than the rule states, `26` §7 item 4). The fraction
is `22` §6's reading of the bound at scale. Nothing here touches the non-movable side (patches 4 and 12) or the accounting (patch 15).

Verification: the smoke run (`results/steer16pilotcaprsv32wmstrictacctbootrdrelabel/runsmoke`, both variants on, the pilot churn for
300 s at scale 0.1): no warning in the console, `index_check ok … bad_slots 0` at every read, `mov_breach 0`; the guard split
reads 0 plain / 7 bulk / 25.2 M redirected; `boot_nm` 37 / 0 / 48 in `ZONE_DMA` regions 1–3 and 84 in `ZONE_NORMAL` region 8
(`nm_blocks` 281 there at the end of the churn: the other 197 are claims since boot).

## 3. Method

Three batches through `host/f30_plan.sh` (which chains the batches of `30` and `31`, lets `host/f30_batch.sh` wait for host room and
yields to another session's batch that is already waiting), guest script `guest/suite_wm30.sh` (= `suite_wm23.sh`'s census + the
tokens of `suite_wm26.sh` + `relabel` / `bootrd` / `pct<N>`), all arms of a batch on the same `steer16` binary so that the only
difference between arms is the sysctls:

| batch | mix | arms | question |
|---|---|---|---|
| R1 | 8 GiB memory-full pilot (`26`'s mix: anon up to 70 % of RAM + a 3/8-of-RAM file, 25 min) | `steer16pilotcaprsv32wmstrictacct` (v2), `…rediracct` (v2 + redirect as `26`), `…rediracctrelabel` (v2 + redirect, relabel only above 3r = 96), `…acctbootrd` (v2 + redirect confined to boot-tainted regions) | item 1 |
| R4 | the pilot again (2026-11-19 15:17–16:01) | `steer18pilotcaprsv32wmstrictacct` (v2), `…rediracct`, `…acctwhole` (v2 + redirect confined to whole blocks, patch 18 `vm.steer_redirect_whole`), `…acctbootrdwhole` (boot-confined + whole only) — on `steer18`, `guest/suite_wm30b.sh`, `host/f30_plan2.sh` | item 1, after §4.2's diagnosis |
| R2 | 8 GiB production mix (3 h) and the pilot | `steer16agecaprsv32wmstrictacct` vs `…acctpct15` (r = 32 vs 77); `steer16pilotcaprsv32wmstrictacct` run2 vs `…acctpct15` | item 2 |
| B2 | 64 GiB / 16 vCPU production mix (`host/big_batch.sh`, `guest/suite_big30.sh`) | `steer16agecaprsv32wmstrictacct-64g` vs `…acctpct15-64g` | item 2 at scale |

Measured as the earlier notes: regions opened = the kernel's `claim_fresh` (and when, from the phase-A sampler), regions tainted by
label and by page_owner, clean regions by page_owner (the headline), `mov_breach`, the guard and R4 counters, the boot region's
`boot_nm` / `nm_blocks` / whole free blocks from the sampler, the requester's bill over the churn (THP fault fallback share, direct
and kswapd reclaim, allocation stalls, direct compaction), kswapd and kcompactd CPU from schedstat. Tables: `host/f30_table.py
--redirect` (the new columns), `host/rd26_table.py` (`26`'s columns), `host/taint_table.py`. Cost figures compare within one batch only.

Batch R4 was added after R1 (§4.2) and ran on `steer18` = patch 16 + patch 18; an earlier launch of it (2026-11-19 11:45) went onto a host
that another session's two 128 GiB guests already filled, because `host/f30_batch.sh` weighed a 128 GiB guest as one equivalent — killed
after three minutes, overlays and partial results removed, the counter fixed (a 128 GiB guest = 4), re-queued, and the batch reported here
is the clean second launch.

## 4. Item 1 — the redirect variants (batch R1, 2026-11-19 06:17–07:00, four 8 GiB guests, memory-full pilot)

### 4.1 Containment: the same end state in all four arms, the opening earlier in all three redirects

| arm (`steer16pilotcaprsv32wmstrict…/run1`) | `claim_fresh` churn → end ; first open (min of phase A) | regions label / page_owner, end | clean regions (page_owner), end | `mov_breach` | R4 `nm_refused_strict` | Normal boot region: `nm_blocks` t = 0 → pA → end ; whole free pA → end |
|---|---|---|---|---|---|---|
| `acct` (v2) | 0 → 1 ; — (the storm) | 4 / 3 | 5 | 0 | 0 | 316 → 332 → 444 ; 132 → 0 |
| `rediracct` (redirect as `26`) | 1 → 1 ; 8 | 4 / 3 | 5 | 0 | 1 047 | 315 → 222 → 234 ; 84 → 76 |
| `rediracctrelabel` (relabel only above 3r = 96) | 3 → 3 ; 8 | 4 / 3 | 5 | 0 | 365 | 316 → 229 → 254 ; 70 → 50 |
| `acctbootrd` (redirect confined to boot-tainted regions) | 2 → 2 ; 3 | 4 / 3 | 5 | 0 | 13 292 | 320 → 243 → 251 ; 59 → 50 |

All four end where `26` and `27` ended on this mix: boot + 1 (region 7 opened, the two `ZONE_DMA` boot regions and Normal's region 8
tainted; 3 regions tainted by page_owner, 5 of 8 clean), `mov_breach` 0, `index_check` ok in both zones at every snapshot. The
pilot's non-movable volume exceeds a region, so the one opening is paid in every arm; what differs is **when** and **what the boot
region holds**. v2 opens region 7 in the storm (claim_fresh 0 through the 25-minute churn) and the non-movable side fills its own
region first — the boot region's label count *rises* 316 → 444 over the run, its whole free blocks go 132 → 0: the inverted density
invariant of `03`, the non-movable side packed into the regions it already taints. Every redirect arm opens region 7 inside the churn
(minute 3–8), and the boot region's label count *falls* 316 → 222–243 in the first three minutes and stays there (234–254 at the
end): the movable side has taken ~80 of its blocks and the non-movable side, refused by R4 365–13 292 times, claimed 1 550–1 640
blocks instead of v2's 283 (`claim_tainted`, p5-before) and spilled into region 7 — `26` §5's dynamics, reproduced on patch 16.

### 4.2 The two variants never fired: the pool leaves through a path no whole-block rule governs

`mov_relabel_held` and `mov_bootrd_held` read **0** in both variant arms at every sample and at the end. The variants were in
effect (debugfs header `r_relabel 96` / `redirect_boot 1`, `env.txt`), and the redirect was busy (1.9–2.0 k `mov_redirect_claim`,
0.8–1.1 k `mov_redirect_steal`, 73–81 M `mov_redirect_fail` per run), so the hold had nothing to hold. Two facts from the sampler
and the code explain it:

1. **The whole free blocks the variants govern sat at the reserve floor.** Normal's boot region read 44 (relabel arm) / 32 (bootrd
   arm) whole free blocks at t = 0 and 19 / 8 at minute 3, then 32 or fewer (`T`, at or below r) at every sample to the end; the
   region 7 the redirect arms opened read 32T from its first sample. The window between r and 3r in which `r_relabel` acts, and the
   whole blocks of a non-boot tainted region that `redirect_boot` would protect, were consumed by the **non-movable side's own
   allocations** (fill-tainted-first: `claim_tainted` 1 319–1 387 by pA), not by the redirect. On this mix the redirect's
   whole-block relabel — the only thing `Rules.reserve`, patch 15's guard and both variants reason about — is rare.
2. **The boot region's labels fall through `try_to_claim_block()` at buddy orders below the pageblock.** `mov_redirect_claim` counts
   every successful `__rmqueue_claim()` on a redirected refusal. `steer_mov_fallback_pick()` guards buddies of `current_order ≥
   pageblock_order` and returns the head unguarded below that; the kernel's claim rule then relabels the whole block when its free
   pages plus alike pages reach half a block (`free_pages + alike_pages >= 1 << (pageblock_order − 1)`), for any movable request of
   order ≥ pageblock_order / 2 (`should_try_claim_block()`). A redirected refusal is exactly such a request arriving at a
   non-movable list whose head buddy lies in a partly used, more-than-half-free non-movable block of the boot region. 333 claims by
   minute 3 in the relabel arm against a label count that fell by 78 and a `claim_tainted` of 286 in the same window: the two sides
   relabel the boot region's partly used blocks back and forth, which is `26` §5's "claims 1 400–1 700 blocks instead of 55".

So `26` §7 item 3's premise — "at a refusal the only unprotected blocks are a tainted region's whole free non-movable blocks above
r" — was true of the model's rule and of the whole-block path, and false of the kernel's fallback as a whole: the half-free claim is
a relabel the contract does not mention (it moves a block from the non-movable side to the movable side with the non-movable
side's live pages still in it — the block becomes a Movable-labelled block with non-movable content, which is not a breach in
`Combined`'s sense but is the pool loss). Both variants are correct and inert. The third variant this suggests — confine the
redirect to the whole-block relabel, so that a redirected refusal either takes a whole free block above r (a `relabel` step of
`KRules.strict`) or fails as the strict refusal did — is a one-line test at the same entry (`vm.steer_redirect_whole`, patch 18,
§4.4).

### 4.3 The requester's bill, same batch (phase A churn unless stated)

| arm | THP fault fallback / alloc = share | pgsteal direct / kswapd (M) | allocstall (run) | compact stall / success / fail (k) | kswapd / kcompactd CPU s | kcompactd wakes ; wm passes | 1 GiB probe at the end |
|---|---|---|---|---|---|---|---|
| v2 | 9.5 k / 575 k = **1.62 %** | 31.8 / 282.8 | 177 950 | 104.0 / 49.6 / 54.4 | 58.8 / 41.4 | 6 928 ; 3 798 | 1 / 3 |
| + redirect | 5.4 k / 589 k = 0.91 % | 11.7 / 302.9 | 38 386 | 86.8 / 46.5 / 40.2 | 71.0 / 44.3 | 7 810 ; 3 307 | 1 / 3 |
| + redirect above 3r | 6.0 k / 571 k = 1.04 % | 11.6 / 290.5 | 39 477 | 81.3 / 41.3 / 40.0 | 75.7 / 44.4 | 10 603 ; 3 271 | 3 / 3 |
| + boot-confined redirect | 6.1 k / 564 k = 1.07 % | 11.1 / 285.0 | 38 622 | 81.1 / 42.7 / 38.3 | 77.1 / 45.5 | 10 078 ; 3 188 | 1 / 3 |

The three redirect arms are one arm measured three times (held counters 0; the spread between them — first open at 3 vs 8 minutes,
R4 refusals 365 vs 13 292, the plain-path guard count 90 vs 2.55 M — is the memory-full pilot's run-to-run spread, as `26` §4 and
`27` §6 saw it, not the variants). Against v2 the redirect still buys about what `26` reported with the accounting on: THP fallback
0.56–0.66×, direct reclaim 0.35–0.37×, stalls 0.22×, failed direct compactions 0.70–0.74×, at kswapd CPU 1.2–1.3× and kcompactd
within 10 %. The strict refusal's residual bill on v2 — 1.62 % THP fallback, 178 k stalls — is what the non-movable pool costs the
requester on a memory-full 8 GiB guest; `27` §4 put v2 at 0.49–0.75× of the first form on the same mix, and this batch's v2 is in
that band (first form in `26`: 2.73 %).

### 4.4 What this says about item 1

* **With v2's accounting in place there is nothing left to gain in containment**: v2 is at boot + 1 with 0 breaches and 5 clean
  regions, the bound's floor on this mix, and no redirect variant can improve on the end state. What a redirect can buy is the
  requester's bill (≈ 0.6× THP fallback, ≈ 0.2× stalls here), and on this geometry it pays for it with the non-movable pool (the boot
  region's labels 444 → 234–254, the opening at minute 3–8 instead of the storm) and with 0.4–13 k R4 refusals of the non-movable side.
* **Neither variant of `26` §7 item 3 changes that**, because neither reaches the path that spends the pool: the kernel's half-free
  block claim at sub-pageblock orders, which `Rules.reserve` does not model (the model's `relabel` is a whole-slot event). The
  `mov_guard_refused` split worked as intended: the plain path (Movable lists empty at every order) read 90–229 refusals in two
  redirect arms against 95–260 bulk-refill continuations, i.e. roughly half of what `26` §9 counted as plain was the pcp refill's
  claim / steal continuation; the 2.55 M of the bootrd arm is one burst between minutes 5 and 8 when the zone had no whole free
  block in any region (`0c[0] 0c[0] 0c[0] 31T[42] 1T[26]`) and MemFree sat at 350–620 MB — the reserve rule refusing the plain
  fallback, which the first form never saw because it failed the request before reaching it.
* **The redirect stays off in the production form** (`27`), and the variants are not candidates for it. The one open question item 1
  leaves is whether the redirect's relief comes from the whole-block relabels at all — answered by batch R4 (§4.5).

### 4.5 Batch R4: the redirect confined to whole blocks is v2 — the relief and the pool loss are one mechanism

| arm (`steer18pilotcaprsv32wmstrict…/run1`) | first open | regions label / po, end ; clean | breaches | redirect claim / steal / fail (k) | `mov_whole_held` (k) | R4 refusals | boot region `nm_blocks` t = 0 → end ; whole free pA → end | THP fallback | pgsteal direct (M) | allocstall | compact stall / fail (k) | kswapd / kcompactd CPU s |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| `acct` (v2) | the storm | 4 / 3 ; 5 | 0 | 0 / 0 / 0 | 0 | 0 | 338 → 450 ; 135 → 0 | 1.43 % | 32.0 | 192 279 | 100.4 / 54.5 | 54.9 / 40.9 |
| `rediracct` (redirect as `26`) | min 8 | 4 / 3 ; 5 | 0 | 2.1 / 0.9 / 85 514 | 0 | 376 | 220 → 238 ; 91 → 78 | 0.96 % | 10.8 | 37 150 | 71.5 / 34.3 | 77.6 / 47.0 |
| `acctwhole` (whole blocks only) | the storm | 4 / 3 ; 5 | 0 | **0 / 0** / 123 724 | 167 675 | 0 | 334 → 450 ; 140 → 0 | 1.28 % | 29.3 | 147 497 | 96.5 / 49.6 | 50.6 / 39.0 |
| `acctbootrdwhole` (boot-confined + whole only) | the storm | 4 / 3 ; 5 | 0 | **0 / 0** / 128 437 | 112 887 | 0 | 348 → 442 ; 121 → 1 | 1.42 % | 28.5 | 149 747 | 96.2 / 50.7 | 56.6 / 39.0 |

With the sub-pageblock path closed, the redirect **never claims and never steals**: in 124–128 M redirected refusals per run not one
whole free non-movable block above r was there to take (`mov_whole_held` 113–168 M counts the half-free claims and single-buddy
steals the variant refused, one or more per refusal as the claim loop walks down the orders; `mov_redirect_fail` = every redirected
request failed the zone as the strict refusal would have). The arm is v2 in every containment number — region 7 opened in the storm,
`claim_fresh` 0 through the churn, the boot region's labels 334 → 450 with its whole free blocks spent by the non-movable side
(140 → 0), 0 R4 refusals, 5 clean regions — and v2 in the bill within the pilot's spread (THP fallback 1.28 / 1.42 % against v2's
1.43 % and R1's v2 at 1.62 %; stalls 147–150 k against 192 k here and 178 k in R1; direct reclaim 28.5–29.3 M against 32.0 M; kcompactd
39.0 against 40.9 s). The plain redirect in the same batch reproduces R1: THP fallback 0.96 %, stalls 37 k, direct reclaim 10.8 M,
first open at minute 8, the boot region's labels 338 → 238, 376 R4 refusals, kswapd CPU 1.4×.

So the whole of the redirect's relief on this geometry comes from the path §4.2 identified: the kernel's half-free block relabel and
single-buddy steals into the tainted region's partly used non-movable blocks — which is also the whole of the pool loss. There is no
variant of the redirect that keeps the non-movable side's pool and buys the requester's relief, because they are the same event
seen from the two sides; `26` §7 item 3's "unprotected whole free blocks above r" were never the redirect's source of relief on an
8 GiB guest. (At 64 GiB, where `26` §6 saw the boot region idle 164–172 whole free blocks, the whole-block redirect would have targets;
there v2's accounting already gets the bill to ≈ 0.01× without spending them, `27`, so no 64 GiB run of patch 18 was made.)

**Item 1 closes**: v2's accounting leaves nothing to gain in containment (boot + 1, 0 breaches, 5 clean regions in all eight arms of
R1 and R4), and the redirect's residual relief on the memory-full 8 GiB pilot — THP fallback ≈ 0.6×, stalls ≈ 0.2×, direct reclaim
≈ 0.35× of v2 — is bought only by relabelling the boot region's partly used non-movable blocks for movable content (labels 444–450
→ 234–254, the next region opened at minute 3–8 instead of at the storm, 0.4–13 k R4 refusals of the non-movable side). Neither the
threshold, nor the boot confinement, nor the whole-block confinement is a candidate for the production form; the redirect stays off.
The `mov_guard_refused` split (plain path 0–229 against bulk-refill continuation 95–260 per run) stays in the kernel as a reading aid.

## 5. Item 2 at 8 GiB: r = 32 against 15 % of the region (77 blocks), batch R2

Patch 16's `vm.steer_reserve_pct` sets r = pct × blocks per region (15 % of 512 = 77 whole pageblocks per tainted region, 39 424
reserved pages against 16 384); the kcompactd watermark stays at its own 32 blocks in both arms (`vm.steer_wm_pct` 0: the pair isolates
the reserve), everything else is v2. One batch, four 8 GiB guests: the pair on the 3 h production mix and the pair on the memory-full
pilot (the pilot's v2 arm is its second run; its first is R1's).

### 5.1 Containment: the same floor in all four arms

| arm | `claim_fresh` churn → end | regions label / page_owner: churn → end ; clean | breaches ; R4 refusals ; `walk_miss` | tainted Normal region: whole free blocks pA-aged → end ; `nm_blocks` → | strict refusals, end (M) |
|---|---|---|---|---|---|
| production mix, r = 32 (v2) | 0 → 1 | 3 / 2 → 4 / 3 ; 5 | 0 ; 0 ; 0 | 160 → 0 ; 332 → 470 | 224 |
| production mix, r = 77 | 0 → 1 | 3 / 2 → 4 / 3 ; 5 | 0 ; 0 ; 0 | 157 → 0 ; 326 → 465 | 249 |
| pilot, r = 32 (v2, run 2) | 0 → 1 | 3 / 2 → 4 / 3 ; 5 | 0 ; 0 ; 0 | 119 → 2 ; 330 → 431 | 145 |
| pilot, r = 77 | 0 → 1 | 3 / 2 → 4 / 3 ; 5 | 0 ; 0 ; 0 | 142 → 0 ; 342 → 459 | 166 |

No region opened in either churn, one at the storm, 5 clean regions, 0 breaches, 0 R4 refusals, no walk miss — boot + 1 on both
mixes at either r. The bound's ⌈peak/r⌉ term is at its floor of one on both mixes (the pilot's non-movable volume exceeds a region,
the production mix's storm opens its one region at the pack's end) and a larger r cannot take it below one. What the larger reserve
does is pack the non-movable side denser into the region it already has — on the pilot the boot region holds 459 labelled blocks at
the end against 431 and the storm's region 156 against 196, with 142 against 119 whole free blocks idle in it at the quiet point —
which is `03`'s inverted density invariant tightened by 2.4×, with nothing in the count to show for it on an 8 GiB guest.

### 5.2 The bill (same batch)

| arm | THP fault fallback / alloc = share (churn) | pgsteal direct / kswapd (M, churn) | allocstall (run) | compact stall / success / fail (k) | kswapd / kcompactd CPU s | kswapd wakes from refusals (k) ; `kswapd unbalanced` (k) | THP probe p99 µs |
|---|---|---|---|---|---|---|---|
| production mix, r = 32 (v2) | 0.3 k / 5 064 k = 0.01 % | 0.5 / 17.7 | 1 219 | 18.4 / 16.3 / 2.1 | 2.0 / 177.0 | 271 ; 16.6 | 114 |
| production mix, r = 77 | 0.3 k / 5 060 k = 0.01 % | 0.8 / 33.9 | 1 963 | 29.8 / 26.6 / 3.3 | 3.4 / 181.5 | 274 ; 30.5 | 120 |
| pilot, r = 32 (v2, run 2) | 8.1 k / 574 k = **1.39 %** | 36.6 / 273.7 | 216 525 | 101.1 / 43.3 / 57.8 | 52.5 / 42.0 | 108 ; 281 | 145 |
| pilot, r = 77 | 12.3 k / 570 k = **2.11 %** | 46.3 / 279.6 | 305 945 | 119.1 / 51.1 / 68.0 | 62.8 / 42.6 | 123 ; 328 | 200 |

On the memory-full pilot the 15 % reserve costs the requester outside v2's own spread: THP fallback 2.11 % against 1.39 % here and
1.43–1.62 % in R1 and R4's v2 runs, stalls 306 k against 178–217 k over the three v2 runs, direct reclaim 1.27×, failed direct
compactions 1.18×, kswapd CPU 1.2×, the THP probe's p99 1.4×. On the production mix, which has no THP pressure (fallback 0.01 % at
either r), the difference is kswapd's: 1.9× the kswapd reclaim, 1.6× the stalls, 1.8× `kswapd unbalanced` — inside the 3.1× spread
`28` measured for v2's kswapd volume across same-mix runs, so not attributable from one pair, but with the sign the pilot shows
and 11 % more strict refusals (249 M against 224 M) behind it. kcompactd is unchanged (the watermark pass stayed at 32 blocks).

### 5.3 What the pair says

The reserve is the movable side's price for the bound's ⌈peak/r⌉ term (`10` §3b, `11`): it keeps r whole free blocks of every tainted
region for the non-movable side so that the non-movable side's next claim finds room where taint already is. On an 8 GiB guest with a
512-block region, r = 32 is 6 % of the region and already more than the non-movable side consumes between quiet points on either mix
(the churn opens no region at r = 32; `27`, `28`: no v2 run has paid the term in the churn). Raising it to 15 % reserves 45 more
blocks per tainted region that nothing claims — 90 MiB per region, 360 MiB over the 8 GiB guest's four tainted regions at the end,
held out of movable use on a memory-full mix — and the strict refusal that enforces it is what the requester pays. The 64 GiB pair (§6) asks the other
half of the question: whether r = 32 is too *small* where a region is the same 512 blocks but the zone has 61 of them.
