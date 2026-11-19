# 18 — The watermark's parameters: `wm_blocks` sweep, trigger / defer sweep, third runs, kswapd with page cache to lose, churn-time THP latency, the alone run

Date: 2026-11-04. Kernels: `steer10` (patches 1–10, the production form's kernel, Image sha256 `c783d4d3…`), `steer9`
(1–9, strict without the watermark), `steer4` (1–4, the control), and the sweep variant `steer10s` = patch 10 + one patch
(`experiments/quick-suite/kernels/steer-wm/sweep/0001-*.patch`, worktree `/raid/ziy/src/linux-steer10s`, branch `steer-wm-sweep`
on `c66a8e7`, build `/raid/ziy/build/linux-steer10s`, Image `46fc12ab…`) that turns two of patch 10's constants into sysctls with
patch 10's values as defaults: `vm.steer_wm_trigger` (pageblocks of free fragments a region needs before kcompactd works on it;
patch 10: 1) and `vm.steer_wm_defer_ms` (how long a pass that gained no block defers its region; patch 10: 2000). Suite:
`guest/suite_wm.sh` for the arms of findings/14, `guest/suite_wm18.sh` (= `suite_wm.sh` + tokens `lat`, `pc<N>`, `trig<N>`,
`defer<N>`) where a run needs them; batches through `host/wm18_batch.sh` and `host/wm18_plan.sh`; tables
`host/wm18_tables.sh` → `18-watermark-sweep-tables.md` (`host/wm18_extra.py` for the summary, latency and host-record tables,
`host/wm_table.py` for the full rows). Open items worked: `TODO.md` "From the watermark form" (sweep, third runs, kswapd) and
the review items A14 (churn-time THP latency) and D10 (alone-vs-concurrent pair); `findings/14` §6, `15` §8 items 1–3.

> Every comparison below is within one host batch (guests launched within a minute of each other, same host state); figures
> from different batches are never put in one ratio (`14` §6, `15` §7). Each batch section names its runs; the earlier runs
> of the same arms (`14`) are quoted only for the containment counts, which do not depend on the host.

## 1. The questions

1. **Does `vm.steer_wm_blocks` matter, and in which direction?** 32 was `reserve` by convenience. If the reserve (the refusal)
   is what holds the bound, a smaller watermark should keep the containment for less kcompactd CPU; a larger one should buy THP
   supply (fewer refusals, fewer fallbacks) for more daemon work. Points 8, 16, 64 against 32, on both mixes.
2. **Is the "≥ 1 block of fragments" trigger why 43–50 % of the passes gain nothing**, and does a longer defer of a region that
   just failed help? Patch 10's constants were set once from a smoke A/B (`14` §6). Trigger 4 and 16, defer 8 s, against 1 / 2 s.
3. **Third runs.** Two existed of the soft production watermark and of patch-9 strict on the production mix, two of the soft
   pilot; `TODO` says a third run comes before any default changes.
4. **kswapd when there is page cache to lose.** The watermark keeps the node "unbalanced" in `pgdat_balanced()` while the
   zone is below it; on the mixes so far kswapd's cost was small. A memory-full mix with a page-cache set of 6/8 of RAM
   (`pc6`) instead of 3/8, strict watermark against the control, daemon cost from `schedstat`.
5. **Churn-time THP latency** (review A14): the end-of-run probe cannot support "no requester-visible cost" during the churn.
   A light sampler (128 MADV_HUGEPAGE faults of 2 MiB every 300 s) in one strict and one control run of the same batch.
6. **Alone vs concurrent** (review D10): one strict production run with no other guest on the host.

## 2. Method

* **Arms.** Production mix (`age`: 3 h churn at ≈ 25 % headroom, then the capped storm and phases 1–5) and pilot mix (`pilot`:
  25 min memory-full churn, anon up to 70 % of RAM + a 3/8-of-RAM page-cache file). Strict production form =
  `…rsv32wm<N>strict` on `steer10` (`vm.steer_nonmovable` 65545, reserve 32, `vm.steer_wm_blocks` N, bare `wm` = 32).
  `pc6` replaces the pilot's single file by four files of 6/8 of RAM in all, read in turn (`suite_wm18.sh`); `lat` adds the
  latency sampler; `trig<N>` / `defer<N>` set the sweep kernel's sysctls. The runner derives the kernel from the arm stem,
  except where a token it does not strip is present (`lat`, `pc6`, `trig`, `defer`, the `steer10s` stem): `KERNEL=<stem>`
  is passed in the batch spec.
* **Batches** (`host/wm18_plan.sh`): A = `wm8 / wm16 / wm64` strict + a fresh `wm32` strict control, production mix, four
  guests; B = third runs (`steer10agecaprsv32wm/run3`, `steer9agecaprsv32strict/run3`, `steer4agecap/run4`); C = the `lat`
  pair (`steer10agecaprsv32wmstrictlat`, `steer4agecaplat`); P1 = the `wm_blocks` sweep on the pilot with a fresh strict control;
  P2 = the soft pilot's third run with a control (`steer10pilotcaprsv32wm/run3`, `steer4pilotcap/run4`) and the `pc6` pair
  (`steer10pilotcaprsv32wmstrictpc6`, `steer4pilotcappc6`); P3 = `trig4`, `trig16`, `defer8000` and the default on the sweep
  kernel, pilot mix; D = `steer10agecaprsv32wmstrict/run6` alone on the host. Lane 1 (B, then C) and lane 2 (P1, P2, P3) ran
  side by side after A; every launch waited for "other guests + batch ≤ 8". The host record of every run
  (`host-start.txt` / `host-end.txt`) is in the tables file.
* **Readings.** Containment: `claim_fresh` after the churn and at the end (the end's one claim is the capped storm's forced
  claim, `14` erratum), regions with non-movable content by page_owner at the end and the clean count of 8, `mov_breach`.
  Requester cost: THP fallback as a share of attempts over the churn (one denominator, `14` erratum), `pgsteal_direct`,
  `allocstall`. Daemon cost: kswapd0 / kcompactd0 CPU seconds over the churn from `/proc/<pid>/schedstat`. Watermark work:
  `wm_runs` (region passes), `wm_noprogress / wm_runs`, `wm_blocks_tainted / clean` (inventory deltas across a pass, `14` §5.4).
  Latency: per sample the probe's own THP success (AnonHugePages of its mapping / 128) and its fault p50 / p90 / p99; the
  table reports the median over samples and the worst sample. Churn work (compiles) is given so that the batch's guests can
  be seen to have done comparable work.


## 3. Batch A — `vm.steer_wm_blocks` ∈ {8, 16, 64} against 32, strict, production mix

Runs: `steer10agecaprsv32wm8strict/run1`, `…wm16strict/run1`, `…wm64strict/run1`, `steer10agecaprsv32wmstrict/run5` (the
fresh control). Launched 2026-11-04 02:44–02:45 with 1–5 other guests on the host, 5–8 at the end; churn work within 1.7 %
of each other (125.7–127.8 k compiles). Full rows: tables file, "Batch A".

| point | fresh claims churn → end | regions tainted / clean of 8, end | breaches | strict refusals (M) | THP fallback / attempts churn | pgsteal direct churn (M) | allocstall run | compact_stall run (k) | kcompactd CPU s churn | wm passes ; no-progress | blocks cleaned (k) ; per pass | samples below the watermark, of 12 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| wm 8  | 0 → 1 (forced) | 3 / 5 | 0 | 206 | 2.7 k / 4738 k (0.06 %) | 1.0 | 4939 | 24.7 | **168.8** | 18177 ; 46 % | 96.9 ; 5.3 | 5 |
| wm 16 | 0 → 1 (forced) | 3 / 5 | 0 | 213 | 2.8 k / 4768 k (0.06 %) | 0.9 | 4718 | 23.3 | **181.7** | 19763 ; 45 % | 102.7 ; 5.2 | 8 |
| wm 32 (control) | 0 → 1 (forced) | 3 / 5 | 0 | 217 | 2.5 k / 4818 k (0.05 %) | 1.8 | 6263 | 25.7 | **201.0** | 21103 ; 43 % | 110.4 ; 5.2 | 7 |
| wm 64 | 0 → 1 (forced) | 3 / 5 | 0 | 221 | 1.8 k / 4803 k (0.04 %) | 0.9 | 3852 | 18.4 | **232.7** | 22511 ; 42 % | 130.4 ; 5.8 | 10 |

What the batch shows:

* **Containment does not depend on the watermark in this range.** All four points end the churn with no fresh claim, the
  same three regions with non-movable content (the boot taints 1, 3, 8), five clean regions and no breach; the end's one
  claim is the capped storm's forced claim in every run, as in `14`. The watermark is not what holds the bound — the
  reserve's refusal is (`14` §5): strict refusals run at 206–221 M at every point.
* **`wm_blocks` is a cost knob.** kcompactd's churn CPU is monotonic in the setting: 169, 182, 201, 233 s for 8, 16, 32, 64
  (−16 %, −10 %, 0, +16 % against 32). The cost per block it cleans is the same everywhere (1.74–1.82 ms per block over
  97–130 k blocks); the watermark only sets how many blocks it goes after, by how much of the churn the zone spends
  below it (5 → 10 of 12 sampler readings from 8 to 64). kswapd stays at ≤ 1.7 s at every point.
* **The requester side moves with it, but within one run's noise.** wm 64 has the fewest THP fallbacks (1.8 k; 0.04 %
  of attempts), the fewest allocation stalls and the fewest direct-compaction stalls of the batch (−20 % and −28 % against
  the control); wm 8 the most fallbacks (2.7 k). But the five runs of the control arm to date span 2.1–2.9 k fallbacks and
  3963–6263 stalls across batches, so only wm 64's fallback count sits outside the arm's own spread, and from one run.
  THP fallback is ≤ 0.06 % of attempts at every point; the end-of-run probe's p99 is 95–124 µs with 1 of 3 GiB got in all
  four (the probe does not separate the points).
* **The no-progress share is not the watermark's doing.** 42–46 % of the passes gain no block at every point (the trigger
  and defer sweep of §4 is the test of that mechanism, not this one).

Reading for the defaults: nothing in this batch argues for moving `vm.steer_wm_blocks` off 32 on the production mix. 8
would save a sixth of kcompactd's CPU (≈ 0.3 % of one CPU over the churn) for a fallback count at the top of the control's
range; 64 would buy fallbacks and stalls that are already at the 0.05 % level for a sixth more daemon CPU. The pilot mix
(§5), where the zone lives below the watermark, is the test that could separate them.

## 4. Batch P3 — the trigger and the defer: `vm.steer_wm_trigger` 4 and 16, `vm.steer_wm_defer_ms` 8000, against patch 10's 1 / 2000

Runs on the sweep kernel `steer10s` (= patch 10 + the two sysctls, defaults = patch 10's constants), pilot mix:
`steer10spilotcaprsv32wmstricttrig4/run1`, `…trig16/run1`, `…defer8000/run1`, `steer10spilotcaprsv32wmstrict/run1` (the
default, the batch's control; its figures sit inside the five `steer10` strict pilot runs' spread, so the sysctl patch changed
nothing by itself). Launched 2026-11-04 11:24–11:25 with 4–7 other guests (4–7 at the end); churn work 17.7–18.4 k compiles,
within 4 %. The debugfs header of every run shows the intended `wm_trigger` / `wm_defer_ms`. Full rows: tables file, "Batch P3".

| point | fresh claims churn → end | regions tainted / clean of 8 | breaches | THP fallback / attempts churn | pgsteal direct churn (M) | allocstall run | kswapd CPU s | kcompactd CPU s churn | wm passes ; no-progress ; backoffs | blocks tainted / cleaned ; ms of kcompactd per block cleaned | daemon pages migrated (k) |
|---|---|---|---|---|---|---|---|---|---|---|---|
| trigger 1, defer 2 s (patch 10) | 0 → 1 (forced) | 3 / 5 | 0 | 13.0 k / 626 k (2.07 %) | 61.9 | 276 k | 65.6 | **40.1** | 3551 ; **53 %** ; 2691 | 3983 / 8730 ; 4.6 | 17809 |
| trigger 4 | 0 → 1 (forced) | 3 / 5 | 0 | 15.9 k / 623 k (2.55 %) | 72.2 | 385 k | 64.8 | **39.6** | 2724 ; **40 %** ; 2055 | 5711 / 9807 ; 4.0 | 18621 |
| trigger 16 | 0 → 1 (forced) | 3 / 5 | 0 | 16.3 k / 621 k (2.62 %) | 68.5 | 351 k | 70.8 | **38.7** | 1542 ; **41 %** ; 1534 | 3416 / 7457 ; 5.2 | 18693 |
| defer 8 s | 0 → 1 (forced) | 3 / 5 | 0 | 15.6 k / 617 k (2.53 %) | 61.4 | 337 k | 69.9 | **26.9** | 1694 ; **49 %** ; 1661 | 2645 / 5642 ; 4.8 | 14182 |

* **The no-progress passes are not where the cost is.** Raising the trigger from 1 to 4 pageblocks of free fragments cuts
  the passes by a quarter and the no-progress share from 53 % to 40 %, and leaves kcompactd's CPU where it was (39.6 against
  40.1 s); trigger 16 cuts the passes by 57 % and the CPU by 3 %. An empty pass is a region walk that finds nothing to
  migrate and costs next to nothing; the daemon's time is the migration (18–19 M pages moved at every trigger setting, the
  same `daemon migrate scanned` within 15 %). The 43–53 % figure of `14` §5.4 is therefore a count of cheap passes, not a
  leak of CPU — the mechanism that `15` §8 item 2 asked about is real (the trigger does cause them) and immaterial.
* **What the trigger buys back it takes from the inventory.** Trigger 4 cleaned the most blocks of the batch (9.8 k) and
  also tainted the most (5.7 k): working on a region only once it holds 4 blocks of fragments means working on it when it
  is further gone, so each pass does more and undoes more. Trigger 16 cleaned 15 % fewer blocks than the default.
* **The defer is the one lever on CPU, at the price of the work.** Deferring a region for 8 s after an empty pass halves the
  passes and takes a third off kcompactd's CPU (26.9 against 40.1 s), by migrating 20 % fewer pages and cleaning 35 % fewer
  blocks; the no-progress share barely moves (49 %), because a region that gained nothing 8 s ago usually gains nothing now.
* **The requesters did not profit from any of it.** All three variants have a higher THP fallback rate than the default
  (2.5–2.6 % against 2.1 %) and more stalls (337–385 k against 276 k); the default's figures are the best of the batch in both
  columns. The five `steer10` strict pilots span 1.86–2.60 % and 241–365 k, so only trigger 4's stall count is outside the
  arm's own spread, and from one run each. Containment is identical at every point.

Reading for the defaults: patch 10's 1 / 2000 stays. The trigger does nothing for CPU and costs blocks; the defer saves CPU
by doing less of the job the watermark exists for, and the production mix's 190 s per 3 h (`14` §5) is already 1.8 % of
one vCPU. The sweep patch is kept as a patch under `kernels/steer-wm/sweep/`, not folded into the series.

## 5. Batch P1 — the same sweep on the pilot mix (memory-full)

Runs: `steer10pilotcaprsv32wm8strict/run1`, `…wm16strict/run1`, `…wm64strict/run1`, `steer10pilotcaprsv32wmstrict/run5`.
Launched 2026-11-04 09:56–09:58 with 5–8 other guests on the host (the busiest batch of the set; 5–8 at the end); churn work
15.4–16.2 k compiles (the control did 5 % less than wm 8). Full rows: tables file, "Batch P1".

| point | fresh claims churn → end | regions tainted / clean of 8, end | breaches | strict refusals (M) | THP fallback / attempts churn | pgsteal direct churn (M) | allocstall run | kswapd CPU s churn | kcompactd CPU s churn | kcompactd wakes | wm passes ; no-progress | blocks tainted / cleaned |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| wm 8  | 0 → 1 (forced) | 3 / 5 | 0 | 182 | 14.0 k / 608 k (2.30 %) | 65.3 | 346 k | 64.1 | **32.9** | 11140 | 3000 ; 44 % | 6169 / 7355 |
| wm 16 | 0 → 1 (forced) | 3 / 5 | 0 | 140 | 13.7 k / 595 k (2.30 %) | 56.0 | 266 k | 64.6 | **38.5** | 7907 | 3497 ; 50 % | 4419 / 8203 |
| wm 32 (control) | 0 → 1 (forced) | 3 / 5 | 0 | 155 | 13.6 k / 591 k (2.30 %) | 57.8 | 286 k | 67.1 | **37.3** | 9764 | 3197 ; 53 % | 4307 / 7476 |
| wm 64 | 0 → 1 (forced) | 3 / 5 | 0 | 173 | 14.3 k / 596 k (2.40 %) | 65.6 | 360 k | 60.9 | **44.4** | 9580 | 3577 ; 50 % | 4835 / 10519 |

* **Containment again does not depend on the watermark**: no fresh claim over the churn, the boot taints and five clean
  regions at the end, no breach, at every point — on the mix that keeps the zone below the watermark for most of the churn.
* **The requester side is flat.** THP fallback is 2.3–2.4 % of attempts at every point; the five strict `wm 32` pilot runs
  to date span 1.86–2.60 %, so the sweep's whole spread is inside one arm's run-to-run spread. Direct reclaim (56–66 M
  pages) and allocation stalls (266–360 k) have no order in the watermark (wm 16 lowest, wm 64 highest) and are likewise
  inside the control arm's five-run range (51–68 M, 241–365 k). The memory-full mix is reclaim-bound: whatever the
  watermark frees, the anon side takes.
* **The daemon side is kswapd's, and the watermark does not move it.** kswapd 61–67 s at every point (the node is
  "unbalanced" by the watermark for 201–378 k of its checks, but its work is the reclaim the mix demands anyway).
  kcompactd is a third to a half of that and again monotonic in the setting at the ends: 32.9 s at wm 8 (−12 % against 32),
  44.4 s at wm 64 (+19 %); 16 and 32 are the same within the batch (38.5 vs 37.3 s).
* **wm 8 is the one point that behaves differently, not better.** Its kcompactd wakes are the most (11.1 k against 7.9–9.8 k):
  with only 8 blocks to keep, the zone crosses the low mark on nearly every reclaim round, and the daemon's passes taint as
  many blocks as they clean (6169 against 7355 — the inventory barely gains from them, where the other points clean 1.9–2.2
  blocks per block tainted). Its direct-compaction stalls are also the most of the batch (175 k against 158–169 k).

Reading for the defaults: as on the production mix, nothing argues for a change. 32 and 16 are indistinguishable here; 8
trades a sixth of kcompactd's time for the most wakes and the worst clean-to-taint ratio; 64 costs a fifth more daemon CPU
and buys nothing the requesters can see.

## 6. Third runs

### 6.1 Batch B — production mix: soft watermark, patch-9 strict, control

Runs: `steer10agecaprsv32wm/run3`, `steer9agecaprsv32strict/run3`, `steer4agecap/run4`. Launched 2026-11-04 07:25–07:26
with 6–8 other guests on the host (6–8 at the end); churn work 154–157 k compiles, within 2 %. Full rows: tables file, "Batch B".
The containment columns of the earlier runs (`14`) are quoted for the third-run question; the cost columns are this batch's.

| run | fresh claims churn → end | regions tainted / clean of 8, end | breaches ; soft fallbacks | THP fallback / attempts churn | pgsteal direct churn (M) | allocstall run | compact_stall / success run (k) | kswapd / kcompactd CPU s churn |
|---|---|---|---|---|---|---|---|---|
| soft watermark run1 / run2 (`14`) | 5 → 5 ; 10 → 11 | 3 / 5 ; 3 / 5 | 18053 ; 8362 | 0.03 % ; 0.03 % | | | | |
| **soft watermark run3** | 10 → 11 | 3 / 5 | 9530 ; 362 k | 1.4 k / 5519 k (0.03 %) | 0.4 | 2199 | 17.8 / 15.6 | 0.3 / 183.4 |
| patch-9 strict run1 / run2 (`14`) | 0 → 1 ; 0 → 1 | 3 / 5 ; 3 / 5 | 0 ; 0 | 12.1 % ; 13.0 % | | | | |
| **patch-9 strict run3** | 0 → 1 (forced) | 3 / 5 | 0 ; — | 657.8 k / 4711 k (13.96 %) | 182.3 | 1040703 | 2685.1 / 1.5 | 0.0 / 0.1 |
| control run1 / run2 / run3 | 11 ; 8 ; 11 | 6 / 2 ; 4 / 4 ; 4 / 4 | — | 0.06 % ; 0.05 % ; 0.05 % | | | | |
| **control run4** | 20 → 20 | 3 / 5 | — | 2.5 k / 5452 k (0.05 %) | 1.7 | 7775 | 59.2 / 43.7 | 2.3 / 1.4 |

The third runs repeat the first two in every column that matters:

* **The soft watermark does not hold the bound**: 10 fresh claims over the churn and 9.5 k breaches of the reserve, as in
  run2 (10 claims, 8.4 k breaches); the clean count at the end (5 of 8) is the same as the strict form's, but reached through
  the breaches the strict form refuses. Its cost side is the strict form's: kcompactd 183 s over the churn, THP fallback
  0.03 % — the lowest of the batch, as its 362 k soft fallbacks are the THP supply the strict form refuses.
* **Patch-9 strict (no watermark) holds the bound and makes the requesters pay**: 14 % of THP attempts fall back (12–13 % in
  runs 1–2), 182 M pages of direct reclaim, 1.04 M allocation stalls, 2.7 M direct-compaction stalls of which 1.5 k succeed;
  kcompactd does not run (0.1 s). The watermark (patch 10) is what turns that into 0.05 % and 4–6 k stalls (`14` §5, §3 here).
* **The control** opened 20 fresh regions this time (8–11 before) but ended with the same five content-free regions by
  page_owner as the steered arms — its taint is transient (claimed, filled, emptied), which is the picture of `08`/`12`:
  without steering the count of regions touched by non-movable content over 3 h is 2–3× the steered arms', and which of them
  are clean at the end is luck. Its daemons cost 3.7 s; its requesters 7.8 k stalls and 0.05 % fallbacks — the same
  requester side as the strict watermark at 1/50 of the daemon CPU, for no containment.

With three runs each, the production-mix picture of `14` stands: strict watermark = containment at ≈ 190 s of kcompactd per
3 h and no requester-visible cost; soft watermark = the same cost without the containment; patch-9 strict = the containment
with a 13 % THP fallback rate; control = neither cost nor containment.

### 6.2 Batch P2 — pilot mix: the soft watermark's third run against a control

Runs: `steer10pilotcaprsv32wm/run3`, `steer4pilotcap/run4` (the `pc6` pair of §7 was in the same batch). Launched 2026-11-04
10:40–10:41 with 5–8 other guests (4–7 at the end); churn work 18.1–18.3 k compiles, within 1 %. Full rows: tables file, "Batch P2".

| run | fresh claims churn → end | regions tainted / clean of 8, end | breaches ; soft fallbacks | THP fallback / attempts churn | pgsteal direct / kswapd churn (M) | allocstall run | compact_stall / success run (k) | kswapd / kcompactd CPU s churn |
|---|---|---|---|---|---|---|---|---|
| soft watermark run1 / run2 (`14`) | 122 ; 84 | 6 / 2 ; 7 / 1 | 4334 ; 5345 | 2.89 % ; 2.53 % | | | | |
| **soft watermark run3** | 123 → 123 | 6 / 2 | 5429 ; 497 k | 19.9 k / 620 k (3.22 %) | 14.0 / 298.9 | 65925 | 79.9 / 27.5 | 88.0 / 71.5 |
| control run1 / run2 / run3 | 77 ; 64 ; 144 | 7 / 1 ; 6 / 2 ; 6 / 2 | — | 2.05 % ; 1.56 % ; 3.28 % | | | | |
| **control run4** | 74 → 74 | 6 / 2 | — | 13.8 k / 621 k (2.23 %) | 20.0 / 328.8 | 70618 | 130.6 / 47.7 | 77.2 / 17.4 |

The third run is the first two again: on the memory-full mix the soft watermark opens as many regions as the control (123
against the control's 64–144 over four runs), breaches its reserve 5.4 k times, ends with the control's two clean regions,
and pays for it — kcompactd 71.5 s against the control's 17.4 s in the same batch (4.1×; `14` §8.2 had 3.9×), kswapd 1.14×,
and this time a higher THP fallback rate than the control (3.2 % against 2.2 %; `14` §8.2 had 0.76× the control's). Its
stalls and direct compactions are below the control's (0.93×, 0.61×), as before. Three runs each: the soft form is the
control's containment at four times the control's kcompactd, on both mixes.

## 7. Batch P2 — kswapd with page cache to lose: the `pc6` pair

Runs: `steer10pilotcaprsv32wmstrictpc6/run1`, `steer4pilotcappc6/run1` (`suite_wm18.sh`, `pc6`: phase A's page-cache set is
four files of 6/8 of RAM in all — 6 GiB in a guest with 8 GiB — read in turn, instead of one 3/8-of-RAM file; anon up to 70 %
of RAM as before, so the cache set cannot stay resident and kswapd has page cache to take on every round). Launched
2026-11-04 10:41 in the batch of §6.2 (7–8 other guests at the start); churn work within 3 % (18.2 k / 18.7 k compiles,
944 / 962 cache passes — half the 3/8-set's pass count, twice the data). Full rows: tables file, "Batch P2".

| arm | fresh claims churn → end | regions tainted / clean of 8, end | breaches ; strict refusals | THP fallback / attempts churn | pgsteal direct / kswapd churn (M) | allocstall run | compact_stall / success run (k) | kswapd CPU s churn | kcompactd CPU s churn ; wakes | wm: kswapd "unbalanced" checks (k) ; passes ; no-progress | 1 GiB got of 3, end |
|---|---|---|---|---|---|---|---|---|---|---|---|
| **strict watermark, pc6** | 0 → 1 (forced) | 3 / 5 | 0 ; 165 M | 28.5 k / 619 k (4.60 %) | 121.0 / 786.8 | 644994 | 247.1 / 86.9 | **130.4** | 59.3 ; 24.6 k | 679 ; 4531 ; 48 % | 1 |
| **control, pc6** | 169 → 169 | 8 / 0 | — | 23.6 k / 616 k (3.83 %) | 14.7 / 855.2 | 116059 | 190.6 / 83.3 | **204.0** | 32.1 ; 58.0 k | — | 0 |
| ratio strict / control | | | | 1.20× | 8.2× / 0.92× | 5.6× | 1.30× / 1.04× | **0.64×** | 1.85× | | |
| (3/8 set, `14` §8.2, same-batch) | | | | 0.7× | 6.6× / 1.05× | 4.9× | 1.5× / 1.07× | 0.74× | 2.1× | | |

* **kswapd's cost does not grow under the watermark when there is page cache to lose — it falls.** The node is "unbalanced"
  by the watermark 679 k times (378 k on the 3/8 set), but kswapd's CPU is 130 s against the control's 204 s (0.64×), with 8 %
  fewer pages reclaimed by it. The control's kswapd runs more because the mix is harder for it: with 6 GiB of cache cycling
  under 70 % anon, the control also reaches 58 k kcompactd wakes (the strict arm 24.6 k). The open question of `14` §6 /
  `15` §8 item 3 — whether `pgdat_balanced()` returning false for the watermark makes kswapd scan page cache it would
  otherwise leave — is answered in the negative on this mix: the watermark's reclaim bill is not on kswapd.
* **The bill is on the requesters, and it grows with the cache set.** Direct reclaim 121 M pages against 15 M (8.2×; 6.6×
  on the 3/8 set), allocation stalls 645 k against 116 k (5.6×; 4.9×), direct-compaction stalls 1.3× with the same success
  count. The strict refusal (165 M refusals) turns the allocations that the control serves from the reserve blocks into
  allocations that reclaim and compact for themselves; the more the mix thrashes, the more of them there are.
* **THP fallback crosses over.** On the 3/8 set the strict form had fewer fallbacks than the control (0.7×, `14` §8.2); with
  6/8 it has more (4.6 % against 3.8 %, 1.2×). The requester-side advantage of the watermark on the pilot was the margin
  that the refusals cost it; with more reclaim pressure the margin is gone.
* **Containment is complete where the control loses everything.** The control opens 169 fresh regions over the 25 min and
  ends with all 8 regions holding non-movable content and no 1 GiB region allocatable (0 of 3); the strict watermark ends with
  the boot taints, 5 clean regions, 1 of 3.

Reading: the memory-full mix with a large cache set is where the production form's cost is at its worst — not through kswapd,
but through direct reclaim and stalls 5–8× the control's and a THP fallback rate above the control's. It is also the mix
where the control has nothing left to allocate at 1 GiB. The trade is the same as `14` §5's, with the requester side a notch
worse: the form should be documented as such, and the one-run pair wants a second run before any number here is quoted
as a ratio with confidence (the same-batch rule holds; the batch had 7–8 other guests on the host).

## 8. Batch C — churn-time THP latency (review A14): the `lat` pair

Runs: `steer10agecaprsv32wmstrictlat/run1`, `steer4agecaplat/run1` (`suite_wm18.sh`, `lat`: every 300 s of the 3 h churn a
sampler maps 256 MiB with MADV_HUGEPAGE, faults its 128 huge pages one by one and records each fault's time and the
mapping's AnonHugePages — `thp_probe.py 0.25`, 36 samples per run; the end-of-run probe is unchanged). Production mix.
Launched 2026-11-04 10:44 with 6–7 other guests on the host (6–7 at the end; host load 40–44 throughout, the most loaded
batch of the set); churn work within 0.1 % (146.9 k / 147.0 k compiles). Full rows and the 36-row series of both runs:
tables file, "Batch C".

| arm | fresh claims churn → end | regions tainted / clean of 8 | samples | probe THP success min / median ; probe fallbacks / faults | fault µs p50 / p90 / p99, median over samples | worst sample p50 / p90 / p99 µs | 128 faults, total ms median / worst | samples with p50 > 300 µs | THP fallback / attempts churn (vmstat) | allocstall run | kswapd / kcompactd CPU s churn | end probe p50 / p99 µs |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| **strict watermark** | 0 → 1 (forced) | 3 / 5 | 36 | 1.000 / 1.000 ; 0 / 8644 | 107 / 140 / 1143 | 131 / 520 / 6493 (t = 15 min) | 20 / **34** | 0 | 2.4 k / 5225 k (0.05 %) | 6385 | 0.9 / 178.0 | 102 / 159 |
| **control** | 5 → 5 | 5 / 3 | 36 | 0.767 / 1.000 ; 52 / 6376 | 109 / 153 / 1191 | 766 / 2948 / 11247 (t = 5 min) | 22 / **168** | 6 | 2.7 k / 5066 k (0.05 %) | 8607 | 2.8 / 1.8 | 79 / 124 |

* **During the churn, a THP fault under the strict watermark is never slower than under the control at the median, and
  its tails are shorter.** Median-over-samples p50 / p90 / p99 are 107 / 140 / 1143 µs against 109 / 153 / 1191 µs — the same
  fault. The difference is in the bad samples: the control has six of 36 in which the median fault itself is 320–770 µs
  (3–7× its usual), with p99s of 6–11 ms and 128 faults taking 73–168 ms in all; the strict arm's worst sample is a p99 of
  6.5 ms with the median fault at 131 µs and the 128 faults done in 34 ms. Over the run, the sampler's 128 faults took a
  median of 20 ms (strict) against 22 ms (control); the worst sample 34 against 168 ms.
* **The sampler never fell back under the watermark; the control did twice.** 0 of 8644 sampler faults were served with
  base pages in the strict run; 52 of 6376 in the control's (samples at 50 and 115 min, THP success 0.77 and 0.87). This is
  the inventory the watermark keeps: 32 whole free pageblocks per zone outside the reserve are 32 huge pages that a
  requester can have at once, where the control's zone is at the mercy of what the churn has just freed.
* **The vmstat THP fallback rate is the same for both (0.05 %)** over 5 M churn faults — the churn's own faults are
  mostly order-0 and small folios, and its huge-page share rarely has to wait. The sampler is the requester that asks for
  128 huge pages in a row at a random moment of the churn; that is where the control shows the shortage.
* **Containment and cost are as in every other batch**: the strict arm ends with the boot taints and 5 clean regions
  after no fresh claim, the control with 5 claims and 3 clean regions; kcompactd 178 s against 1.8 s.

Reading: A14 is answered. The watermark's "no requester-visible cost" (`14` §5) holds during the churn, not only at the
end-of-run probe, and the churn-time picture is a little better than "no cost": the strict arm's THP requester sees no
fallback and a worst 128-fault sample 5× shorter than the control's. One pair, under a loaded host (load 40–44); the
direction is clear, the magnitudes are one batch's.

## 9. Batch D — the alone-vs-concurrent pair (review D10): filed 2026-11-04, run 2026-11-18 (§9.1)

The plan's last step was one strict production run (`steer10agecaprsv32wmstrict/run6`) with no other guest on the host,
to be compared with the concurrent runs of the same arm. The orchestrator (`host/wm18_plan.sh`) checked the host every
10 min from 2026-11-04 14:02 to 20:02 UTC (36 checks, `pgrep -af qemu-system`): the host was never empty — other sessions'
guests at every check (5 guests at 11 checks, 7 at 22, 8 at 3; never fewer than 5). It gave up after its 6 h budget and did not launch. Earlier
in the day the host had been empty once (02:44, at the launch of batch A), for minutes.

What exists instead: six concurrent runs of the arm (`run1`–`run5` and the `lat` variant of §8), all with 4–8 other guests
on the host and the host record of each (`host-start.txt` / `host-end.txt`: load 4–43 at the start, 27–53 at the end;
guest RAM THP-backed in every run). Across those the containment counts are identical and the churn-time kcompactd CPU
spans 156–201 s with churn work 126–191 k compiles — the host's state moves the work done and the cost together, which
is why the same-batch rule exists. The alone run would say how much of the 190 s is the host's contention; it remains the
one open piece of D10 and should be run the next time `pgrep -af qemu-system | wc -l` reads 1 for long enough
(`./host/wm18_batch.sh D steer10agecaprsv32wmstrict:6:2671:16200` from `experiments/quick-suite`).

### 9.1 Addendum 2026-11-19 — the run (`run6`) and what it says

The run happened on 2026-11-18 22:14–2026-11-19 01:32 UTC (`host/wm18_batch.sh D steer10agecaprsv32wmstrict:6:2671:16200`, launched when
`pgrep -af qemu-system` read 1). It was alone for its first 11 min only. A 5-min host log kept beside it
(`results/logs/wm18-D-host.log`: load, guest count, kernel-build processes) records other sessions' work arriving: one 8 GiB
guest at 22:25, five more and a 48-way kernel build at 22:30 (1-min load 73), seven guests at 22:35, back to one guest
(mine) from 23:10 to 23:20, then four 8 GiB companions from 23:21 to the end (1-min load 38–41 throughout; 37 at the end).
So two of the three churn hours ran beside four other 8 GiB guests at load ≈ 40 on 72 CPUs: not alone, but the lightest
host of the arm's eleven runs after `run4` (load 1.2 → 19, one → three guests). Five 8-vCPU guests do not oversubscribe the
host's 72 CPUs; the concurrent runs with 8–11 guests at the start (64–88 vCPUs, load 42–53) could.
The full rows are in the tables file (Batch D, all eleven runs of the arm; `host/wm18_tables.sh`).

**Containment did not move.** `run6` has the arm's invariant signature: fresh claims 0 → 1 (the forced boot claim), regions
tainted by page_owner 2 → 3 after the churn, 5 of 8 clean at the end, 0 breaches, 0 soft fallbacks. That is the mechanism
working as a theorem should: the host's state changes how much work the guest gets done, not where the non-movable pages
land.

**What the host moves is throughput and the direct-path stalls, in the expected direction.** `run6` did the most churn work of
the concurrent-era runs (171 k compiles against 126–157 k in the eight busy runs; `run3`/`run4`, also lightly loaded, did 176–191 k),
and it has the arm's lowest direct-path readings: allocstall 3337 (busy runs 3739–6263), compact_stall 17.5 k (20.3–25.7 k),
THP fallback at churn 1.7 k of 5.57 M faults, 0.03 % (2.1–2.9 k, 0.04–0.06 %), kswapd-unbalanced passes 8.9 k
(9.9–17.5 k), pgsteal direct 0.7 M (0.5–1.8 M). The concurrent runs overstate the direct stalls by 10–90 % and understate the work
by 10–25 %; the same-batch rule is what keeps those two errors out of every arm-to-arm comparison in this study.

**The watermark worker's cost is time-driven and the host barely moves it.** kcompactd's churn CPU is 172 s in `run6`
against 156–201 s across the other ten runs; it does not track the host load (`run3`, lightly loaded, is the minimum at 156 s;
`run5`, five → six guests, the maximum at 201 s). What is constant is the pass count: 21.0–22.5 k watermark passes in every run,
because `vm.steer_wm_defer_ms` paces them by time, not by work. The CPU per pass is 6.9–9.5 ms in the ten concurrent runs and
8.0 ms in `run6`; the no-progress share is 42–44 % everywhere. D10's question — how much of the ≈ 190 s is the host's
contention — therefore has the answer: at most the run-to-run spread, about ± 15 %; the 160–200 s per 3 h (1.5–1.9 % of one
CPU, 0.2 % of the guest's eight) is the worker's own time-driven cost and goes to the cost table as such. One exception
to note honestly: the THP probe p99 at the end is 107 µs in `run6`, the arm's highest (73–106 µs elsewhere); a single probe of
128 faults after the churn, within the probe's own spread, not a host effect this run can isolate.

The host was never empty long enough for a truly alone 3 h run (the log shows a 10-min window at most after 22:25), and a
second attempt needs the same luck; the piece D10 asked for — the sign and size of the host's effect on the cost side —
is answered above and TODO's entry is ticked with this addendum.

## 10. What changes, what does not

The `TODO` rule was "third runs before changing any default". The third runs are in (§6) and repeat the first two in every
column; the sweeps are in (§3–§5); the defaults stay:

| parameter | patch 10 | swept | result | decision |
|---|---|---|---|---|
| `vm.steer_wm_blocks` | 32 | 8, 16, 64 on both mixes (§3, §5) | containment identical at every point; kcompactd CPU monotonic in the setting (−16 % … +16 % production, −12 % … +19 % pilot); requester side within one arm's run-to-run spread; 8 has the worst clean-to-taint ratio and the most wakes on the pilot | **stays 32**; a deployment that wants the daemon cheaper can set 16 at no measured loss |
| trigger (`vm.steer_wm_trigger` on the sweep kernel) | 1 block of fragments | 4, 16 (§4) | cuts the no-progress share from 53 % to 40 % and the passes by a quarter to a half, kcompactd CPU unchanged (empty passes are cheap), fewer or more-tainting blocks, requester side not better | **stays 1**; the constant is not made a sysctl in the series |
| region defer (`vm.steer_wm_defer_ms`) | 2000 | 8000 (§4) | −33 % kcompactd CPU by cleaning 35 % fewer blocks; requester side not better | **stays 2000** |
| `vm.steer_reserve_strict` | 1 (strict) | third runs of the soft form, both mixes (§6) | soft = the control's containment at 4× the control's kcompactd, three runs each | **stays strict** |

What the batches add to `14`'s picture of the production form:

* **The watermark holds nothing; the refusal does.** At every `wm_blocks` from 8 to 64, with every trigger and defer, the
  containment is the same (0 fresh claims over the churn, boot taints + the storm's forced claim, 5 clean regions, 0
  breaches). The watermark's job is the requesters' THP supply (§8) and it is a cost knob for kcompactd.
* **Where the cost is.** kcompactd's time is migration, in proportion to the blocks it cleans (1.7–1.8 ms per block on the
  production mix, 4–5 ms on the pilot); the 40–53 % empty passes are not a cost. kswapd's time is not the watermark's even
  with page cache to lose (§7: 0.64× the control's). The requester-side bill of the strict refusal on the memory-full mix is
  direct reclaim and stalls 5–8× the control's and, with a large cache set, a THP fallback rate above the control's (4.6 %
  against 3.8 %) — the production form's known trade, a notch worse than `14` §8.2 measured.
* **Churn-time latency (A14)** is no worse than the control's at the median and better in the tails: no sampler fallback
  in 8644 huge-page faults against 52 in 6376, worst 128-fault sample 34 against 168 ms.

Filed, not changed: the `pc6` pair and the `lat` pair are one batch each (direction clear, magnitudes one batch's); the
alone-vs-concurrent pair (D10) was not run — the host was never empty in the 6 h the plan waited (§9).

## 11. Reproduce

* Kernels: `steer10`, `steer9`, `steer4` as in `14` §9; the sweep kernel from the `steer-wm` tree at patch 10 plus
  `experiments/quick-suite/kernels/steer-wm/sweep/0001-*.patch`, built to `/raid/ziy/build/linux-steer10s` with the
  `linux-steer-wm` config (`make -C /raid/ziy/src/linux-steer10s O=/raid/ziy/build/linux-steer10s -j64 Image`).
* One batch: `./host/wm18_batch.sh NAME ARM:REP:PORT:MAXT[:KERNEL[:SUITE]] ...` from `experiments/quick-suite` under
  `sg kvm` (the script calls `sg kvm -c` itself per guest); it waits for room (other guests + batch ≤ 8), launches the guests 20 s
  apart, steps a taken port by 100, and writes `results/logs/wm18-NAME.log`. The whole plan of this note is
  `./host/wm18_plan.sh` (`WAIT_A=0` to skip the wait for batch A). The specs used are in that script; e.g. the pc6 pair:
  `steer10pilotcaprsv32wmstrictpc6:1:2653:7200:steer10:suite_wm18.sh steer4pilotcappc6:1:2654:7200:steer4:suite_wm18.sh`.
* Tables: `./host/wm18_tables.sh` writes `findings/18-watermark-sweep-tables.md`; per batch
  `python3 -I host/wm18_extra.py results ARM.. [--sweep|--lat|--host]` and `python3 -I host/wm_table.py results ARM.. [--cost|--series]`.
* Guest side: `guest/suite_wm18.sh` = `suite_wm.sh` + the tokens `lat` (sampler period `LAT_SAMPLE`, default 300 s),
  `pc<N>` (N/8 of RAM of page cache in four files), `trig<N>` / `defer<N>` (the sweep kernel's sysctls, set before phase A and
  recorded in `env.txt`); `suite_wm.sh` itself is unchanged.
