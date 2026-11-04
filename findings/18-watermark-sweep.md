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
