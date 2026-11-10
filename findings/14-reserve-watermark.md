# 14 — R5 as a high-order watermark kept by kcompactd (steer-wm patch 10)

Date: 2026-10-31. Kernel: v7.3 + `steer-oct2026` patches 1–4 + `steer-r5` patches 5–9 + patch 10 of the new
branch `steer-wm` (`experiments/quick-suite/kernels/steer-wm/0001–0010*.patch`; worktree `/raid/ziy/src/linux-steer-wm`,
build `/raid/ziy/build/linux-steer-wm`, arm stem `steer10` via the symlink `/raid/ziy/build/linux-steer10`). Suite:
`guest/suite_wm.sh` (= `suite_pilot.sh` + tokens `wm[<N>]`, `strict`, and kswapd0/kcompactd0 CPU time in every snapshot
and sample), `host/run-arm-wm.sh`, `host/wm_table.py` (`--cost`, `--series`). Every column of every run:
`14-reserve-watermark-tables.md`. Model: `Rules.reserve r` / `Rules.escape r` of findings/10 §3–3b; the watermark is
the liveness side (keep a block available) that the bound does not need and findings/11 §6 asked for.

> **Erratum, 2026-11-03** (review `review/codex-2026-11-03/triage.md`, items A5, A8–A12, B10, C9): the strict arms' one
> fresh claim is the capped storm's, not the probe's; the THP-fallback percentages now use one denominator (attempts);
> the tainted region sits *at least* at r, not exactly at r at every sample; the strict kcompactd cost is 189–191 s
> (the soft arm's 199–213 s was folded in); the pilot's cost ratios against the control and patch 9 are cross-batch and
> descriptive; `clean_full_movable_demand` is one-way; `wm_blocks_*` are inventory deltas. Each change is marked in place.
> Patch 11 (`kernels/steer-wm/0011-*`) fixes the review's kernel findings and has not been run (TODO).

## 1. The question

Findings/11 showed that only the *strict* form of the movable-side reserve holds the region bound (boot + 1 after a
3 h churn and after the memory-full pilot), and that the strict form makes the requester pay: a movable whole-block
request whose only candidates are the reserve's blocks is refused in `__rmqueue()`, THP faults fall back, and the
refused requests reclaim and compact directly while kswapd and kcompactd — whose balance tests count the reserve's
blocks as free — stay idle. 11 §6 proposed the production form: treat the reserve as a per-zone *high-order
watermark* that background work maintains, so that kcompactd rather than the requester produces the whole blocks the
movable side needs ("produce a block inside a tainted region", 04 §3.4, turned into "keep whole blocks outside the
reserve"). The question here: does the watermark form keep the strict form's region count while returning THP success
and the churn's throughput to the control's, and what does kcompactd's extra work cost?

## 2. What was built (patch 10)

Everything sits on patches 1–9; the reserve (`vm.steer_reserve = r` whole free pageblocks per tainted region, bit 8 of
`vm.steer_nonmovable`) and its counters are unchanged. Patch 10 adds:

* **The watermark.** `vm.steer_wm_blocks` (default 0 = off) is the number of whole free pageblocks that must exist in a
  zone *outside* the tainted regions' reserves: clean regions count in full, a tainted region counts
  max(0, free blocks − r) (`steer_avail_blocks()`, from the per-region whole-block counters of patch 7, read without
  the zone lock; `steer_blocks_low()` = below the watermark). The debugfs file gets a per-zone line
  `wm: on … avail … low … backoff_ms … next_in_ms …`.
* **kcompactd keeps it** (`steer_wm_kcompactd()` in mm/compaction.c). `kcompactd_work_requested()` is true while a
  populated zone is below the watermark and not backed off, so the daemon runs from the allocator's wake or at the
  latest on its 500 ms proactive tick. A run compacts **one 1 GiB region at a time with both scanners pinned inside
  the region** (`cc->steer_wm`, `cc->steer_lo/hi`; order −1, `MIGRATE_SYNC_LIGHT`, skip hints ignored and not set):
  the region's free fragments are assembled into whole blocks of that region. The region is chosen by
  `steer_wm_pick_region()`: among the regions whose free pages outside whole blocks amount to ≥ 1 pageblock and that
  are not deferred, a **tainted region first** (the one with the most fragments — 04 §3.4's "produce a block inside a
  tainted region", giving the non-movable side capacity and the movable side blocks above r), else the clean region
  with the most fragments. `compact_finished()` ends a pass as soon as the zone is back above the watermark
  (`COMPACT_SUCCESS`) or the scanners meet. A pass that gains no whole block defers its region for 2 s; a zone with no
  region to work on backs off exponentially, 0.5 s → 4 s (the 30 s cap of the first draft left kcompactd idle through a
  whole anon round). `drain_all_pages()` after each pass lets the freed pages coalesce. Eight passes at most per wake
  per zone, then the daemon re-evaluates. This is the intra-region form of the "free scanner in clean regions, migrate
  scanner in tainted regions" evacuation of the task brief: compaction's scanners must run towards each other within
  one pfn range, and evacuating the top (boot-tainted) region into the clean regions below it would need an inverted
  pair; producing the tainted region's blocks out of its own fragments needs no cross-region move and gets the same
  blocks (`MStep.evacuate` proper — moving the tainted region's *movable* pages out — is still not prototyped).
* **kswapd's balance test.** `pgdat_balanced()` treats a zone as unbalanced for a request of order ≥ `pageblock_order`
  while it is below the watermark, whatever the order-9 free-list check sees (the reserve's blocks satisfied it in
  patch 9, which is why kswapd slept through the strict runs). kswapd then reclaims a compaction gap, drops the order
  (`kswapd_shrink_node`), balances on base pages and wakes kcompactd — the `defrag_mode` pattern of 6.15, not a
  reclaim-until-blocks loop. Counter `wm_kswapd_unbalanced`.
* **Direct compaction sees the reserve.** `compaction_suit_allocation_order()` no longer returns `COMPACT_SUCCESS` to a
  movable whole-block request (no `ALLOC_STEER_NM`) when the only free blocks are reserve blocks
  (`wm_suit_continue`), and `__compact_finished()` does not stop a movable direct compactor, or kcompactd working for
  one, at a free block it may not take (`wm_finish_continue`). Patch 9's THP fault therefore compacts for a block
  outside the reserve instead of refusing and reclaiming (findings/11 §3.3: 2.3 M compaction stalls with 0.06 %
  success).
* **The movable pick becomes a soft preference.** When `steer_mov_pick()` finds no acceptable buddy at any order (or
  its walk misses) it marks the zone (`ZONE_STEER_WM_LOW`; `rmqueue()` wakes kcompactd once the zone lock is dropped,
  at most once per jiffy, `wm_wakeups`) and then **takes the head — a breach, counted in `wm_soft_fallback` and
  `mov_breach` — unless bit 16 of `vm.steer_nonmovable` or `vm.steer_reserve_strict` asks for patch 9's refusal**. The
  two arms are therefore `Rules.escape r` + watermark (`wm`, soft) and `Rules.reserve r` + watermark (`wmstrict`); the
  bound of 10 §3b for the soft arm carries the breach term, and the watermark's job is to make it small.
* Counters (`/sys/kernel/debug/steer`): `wm_wakeups`, `wm_runs` (region passes), `wm_blocks_tainted` /
  `wm_blocks_clean` (whole blocks gained by passes, by region kind), `wm_noprogress`, `wm_backoff`,
  `wm_kswapd_unbalanced`, `wm_suit_continue`, `wm_finish_continue`, `wm_soft_fallback`, `wm_migrate_scanned` /
  `wm_free_scanned`. Breaches of obligation (i) are `mov_breach` (crossings of the reserve line by a movable allocation)
  and `compact_refused` (migration targets refused by patch 8); a movable page can land in a region below r only
  through a soft fallback, so `wm_soft_fallback` is the per-allocation count.

**Verification.** In a 10-minute memory-full smoke churn on the new kernel (soft, strict and watermark-off in turn),
`index_check ok … bad_slots 0` at every read (the lock-held recount of the per-region, per-order index and of the
whole-block sums against the free lists), and the sum of the per-region whole-block counters equalled the kernel's own
`nr_free_pages_blocks / 512` at every read (3790 = 1472 + 2318, 3787 = 1471 + 2316, 3776 = 1471 + 2305); the
`/proc/pagetypeinfo` totals read a moment earlier differed by the pages freed in between (6–28 blocks under load, 3–7 on
an idle guest), as in patches 3–4. No warning, BUG or OOM kill in `dmesg` of the smoke runs or of any suite run below.
The smoke A/B also fixed the back-off cap: with the watermark on, the strict pick's THP fallbacks fell from 12–40 % of
faults (patch 9 alone, findings/11) to 0.3 % while direct compaction stalls rose 8×, and the soft pick breached as the
escape form does once the 70 % anon rounds had consumed every clean block.

## 3. Results on the production mix (3 h churn at ≈ 25 % headroom, then the capped storm)

Five guests ran side by side from 02:51 to 06:10 on 2026-10-31 (ports 2351–2355, 8 GiB / 8 vCPU each, MAXT 16200):
`steer10agecaprsv32wm/run1,2` (watermark-soft), `steer10agecaprsv32wmstrict/run1,2` (watermark-strict) and a fresh control
`steer4agecap/run3`, all through `host/run-arm-wm.sh` → `guest/suite_wm.sh`. They are compared with findings/11's
`steer4agecap/run1,2` (controls, 16:37 batch of 2026-10-30) and `steer9agecaprsv32strict/run1` (patch 9 strict, 17:49, alone on
the host) and `steer9agecaprsv32strict/run2` (patch 9 strict, started 04:11 by the probe session, 2 h alongside this batch
and the last hour alone; `vm.steer_reserve_strict=1` rather than bit 16, the same `steer_strict()` test). All five new runs:
`index_check ok … bad_slots 0` in every snapshot, DMA + Normal, and nothing in `dmesg` beyond the memcg OOM kills that the
fragmentation cgroup is designed to take (the controls have the same four). Full rows: tables file, "Production mix".

### 3.1 Containment

| arm (runs) | fresh claims (all forced): churn → end | regions labelled / by page_owner: after churn → end, of 8 | regions with **no** non-movable content at the end | breaches ; soft fallbacks ; strict refusals (churn) | non-movable blocks per region after the churn (regions 1…8) |
|---|---|---|---|---|---|
| control, patches 1–4 (3) | 8–11 → 8–11 | 5/4, 5/4, 7/6 → same | 2, 4, 4 | — | run3: `37 0 49 2 10 1 2 289` (7 tainted) |
| patch 9 strict r = 32 (2) | 0 → 1 (1), 0 → 1 (1) | 3/2 → 4/3, 3/2 → 4/3 | 5, 5 | 0 ; — ; 46 M / 49 M | `37 0 48 0 0 0 0 336` (3), `37 0 48 0 0 0 0 334` (3) |
| **watermark-soft** r = 32, wm = 32 (2) | 5 → 5, 10 → 11 | 4/3 → 4/3, 3/2 → 4/3 | 5, 5 | 18 053 / 8 362 ; 644 k / 311 k ; 0 | `37 0 52 2 0 0 0 301` (4), `37 0 48 0 0 0 0 298` (3) |
| **watermark-strict** r = 32, wm = 32 (2) | 0 → 1 (1), 0 → 1 (1) | 3/2 → 4/3, 3/2 → 4/3 | 5, 5 | 0 ; 0 ; 215 M / 218 M | `37 0 48 0 0 0 0 326` (3), `37 0 48 0 0 0 0 336` (3) |

* **Watermark-strict reproduces patch 9's containment exactly.** No fresh region is opened in 3 h of churn in either run
  (`claim_fresh 0`, `fresh_reserve_miss 0`, `mov_breach 0`); the only fresh claim is the forced one at 10 845 s — the capped storm's first claim, 2 s into
  phase 1 (`up=10843s` in `suite.log`; the probe runs at 11 868 s), not the end-of-run probe as this said before
  (erratum 2026-11-03) — and the storm then fills that region (region 7: 128 / 110 blocks) — boot + 1, as in patch 9
  and as the bound boot + ⌈peak/r⌉ requires. Five of the eight regions end with no non-movable content at all (the controls:
  2–4). The sampler shows how the reserve is kept: the tainted Normal region sits at exactly `32T` (32 free whole blocks, never
  below) at every sample where the zone is tight, while kcompactd keeps producing whole blocks in the clean regions.
* **Watermark-soft does not hold obligation (i) but, on this mix, ends in the same place.** Movable allocations crossed the
  reserve line 18 053 / 8 362 times and 644 k / 311 k movable pages were placed by the soft fallback, i.e. inside a tainted
  region's reserve. Those breaches cost 5 and 10 fresh opens during the churn (4 of run1's 5 with `fresh_reserve_miss`), fewer
  than the controls' 8–11 but not zero; most of the opened blocks were freed again before the churn ended (run2's label view
  still shows 3 regions after the churn), so the end state — 4/3 of 8, 5 regions with no non-movable content — matches
  strict. With 25 % headroom kcompactd refills the reserve faster than the churn drains it most of the time; the pilot (§4)
  shows what happens when it cannot.

### 3.2 What the requesters paid

| arm (runs) | THP faults in churn: fallback / allocated | pgsteal direct / kswapd, churn (M pages) | allocstall, run | compact_stall / compact_success, churn (k) | THP probe p99 µs ; 1 GiB got of 3 |
|---|---|---|---|---|---|
| control (3) | 2.1–2.6 k / 4.08–4.79 M (0.05–0.06 %) | 1.3–1.7 / 12.6–19.6 | 6.4–7.1 k | 46–57 / 34–43 | 83–128 ; 1–2 |
| patch 9 strict (2) | 549 k, 648 k / 3.98, 4.35 M (13.8 %, 14.9 %) | 165, 204 / 0.0, 0.0 | 906 k, 1 083 k | 2 310, 2 743 / 1.5, 1.4 | 72, 76 ; 1 |
| watermark-soft (2) | 1.6 k, 1.3 k / 4.77, 4.87 M (0.03 %) | 0.8, 0.4 / 3.7, 3.1 | 2.9 k, 2.2 k | 19.7, 16.5 / 16.2, 14.3 | 90, 105 ; 1 |
| watermark-strict (2) | 2.5 k, 2.9 k / 4.84, 4.92 M (0.05–0.06 %) | 1.1, 1.3 / 4.7, 3.9 | 4.8 k, 5.6 k | 22.6, 24.6 / 17.2, 18.2 | 73, 88 ; 1 |

Patch 9 alone made the requesters pay for the reserve (two runs, 16 h apart, agree): 14–15 % of THP faults fell back, direct
reclaim ran 100× the control's with kswapd idle, 0.9–1.1 M allocation stalls, 2.3–2.7 M direct-compaction attempts with 1.5 k successes. With the watermark the same
strict refusal costs the requesters **less than the control does**: THP fallback is at the control's rate (0.05–0.06 %) with
the control's number of THPs allocated, direct reclaim is at the control's level, kswapd reclaim is a quarter of the control's,
allocation stalls and direct compaction are halved. The THP latency probe at the end is unchanged (p99 73–105 µs vs 83–128).
The 1 GiB probe stays at 1 of 3 on every kernel for the reasons findings/13 gives; the capability metric is the
"regions with no non-movable content" column above.

### 3.3 What the daemons paid, and churn throughput

| arm (runs) | kswapd / kcompactd CPU s in the 3 h churn (`/proc/<pid>/schedstat`) | kcompactd wakes (`compact_daemon_wake`) ; watermark passes ; no-progress passes ; back-offs | whole blocks produced by passes: tainted / clean | pages migrated in churn (`pgmigrate_success`) | pages scanned by passes: migrate / free | churn work: compiles / cache passes / tree cycles / anon rounds |
|---|---|---|---|---|---|---|
| control run3 (same batch) | 2.1 / 1.1 | 321 ; — | — | 3.2 M | — | 129 762 / 27 025 / 2 836 / 238 |
| control run1, run2 (16:37 batch) | n/a | 377, 407 ; — | — | 2.7 M, 2.5 M | — | 88 103, 88 317 / 21 203, 21 241 / 1 575, 1 585 / 236 |
| patch 9 strict run1 (alone), run2 (2 h with this batch, 1 h alone) | n/a | 0, 0 ; — | — | 0, 0 | — | 136 702, 174 332 / 26 738, 32 686 / 2 431, 3 601 / 237, 239 |
| watermark-soft (2) | 0.4 / 212.8, 0.4 / 198.5 | 95, 53 ; 22 685, 20 837 ; 10 537, 9 219 ; 13 429, 11 904 | 47.6 k / 69.3 k, 17.4 k / 91.9 k | 56.9 M, 53.1 M | 309 M / 1 502 M, 288 M / 1 343 M | 127 776, 129 122 / 26 181, 26 097 / 2 911, 2 996 / 238 |
| watermark-strict (2) | 0.7 / 189.0, 0.5 / 190.9 | 99, 80 ; 21 348, 21 040 ; 9 236, 9 123 ; 12 139, 11 949 | 13.7 k / 109.5 k, 13.8 k / 109.7 k | 51.8 M, 50.9 M | 275 M / 1 397 M, 285 M / 1 339 M | 131 281, 130 538 / 26 707, 26 320 / 2 966, 3 043 / 238 |

* **The bill moves to kcompactd: ≈ 190–213 s of CPU over the 10 800 s churn**, i.e. 1.8–2.0 % of one vCPU or 0.22–0.25 % of
  the 8-vCPU guest, against 1.1 s for the control. The daemon ran ≈ 21 k region passes (two per second), 43 % of them
  without gaining a whole block, and moved 51–57 M pages (≈ 200–220 GB in 3 h, ≈ 20 MB/s) against the control's 3 M.
  kswapd got *cheaper* (0.4–0.7 s vs 2.1 s): with whole blocks always on offer, fewer order-9 requests fail and boost the
  watermark. `wm_kswapd_unbalanced` fired 7–13 k times, `wm_finish_continue` 74–131 k, `wm_suit_continue` 0.1 k (soft) /
  23 k (strict).
* **Churn throughput is unchanged.** The five guests of this batch did 127.8–131.3 k compiles, 26.1–27.0 k cache passes,
  2.84–3.04 k tree cycles and 238 anon rounds each — compiles within ± 1.5 % of one another, cache passes within 3 %,
  tree cycles within 7 % (control 2 836, watermark arms 2 911–3 043), in both directions, the control included (erratum
  2026-11-03: this said "within ± 1.5 %" of everything). The spread across
  batches is far larger than any arm effect (88 k compiles for the two controls that ran together on 2026-10-30 16:37,
  136.7 k for the patch-9 strict run that ran alone at 17:49, 174.3 k for its repeat that overlapped this batch for 2 h and then ran alone), which is also the resolution of findings/11 §4's
  "−25–35 % churn throughput" for the strict form: that figure compared runs from different batches (and the suite logs
  show the strict run doing *more* work than its controls, not less), so it is a host-concurrency artefact, not a cost of the
  refusal. Within a batch, neither the refusal nor the watermark changes the work done.

**Added 2026-11-04.** The review batch (§8.1) adds a fourth `steer10` strict run and one run each of patch 11 (`steer11`) and patch 12 (R4 on the non-movable side, `steer12`) on this mix: the same end state in all three (0 → 1 claims, 0 breaches, 5 clean regions, kcompactd 165–170 s), `mov_refused_override`, `nm_refused_strict` and `nm_walk_refused` all 0.

## 4. Results on the pilot mix (memory-full, 25 min churn)

One run per watermark arm (`steer10pilotcaprsv32wm/run1`, `steer10pilotcaprsv32wmstrict/run1`, both 04:37–05:20), against the existing `steer4pilotcap/run1,2` controls and the four `steer9pilotcaprsv32strict` runs of findings/11 (patch 9, strict refusal, no watermark). Full rows in the tables file; the sampler series is in its "Phase-A sampler series" section.

| arm | fresh claims (forced) churn → end | regions label / page_owner, end | regions with no non-movable content | breaches ; strict refusals | THP faults churn: fallback / allocated | compact_stall / success churn | allocstall run | THP probe p99 |
|---|---|---|---|---|---|---|---|---|
| control (patches 1–4), 2 runs | 64–77 → 64–77 | 5/7, 6/6 | 1, 2 | — | 8.6–11.5 k / 546–552 k (1.6–2.1 %) | 66–67 k / 31 k | 32–35 k | 196–382 µs |
| patch 9 strict r=32, 4 runs | 0 → 1 (1) | 4/3 | 5 | 0 ; 7.5–88 M | 98–292 k / 251–295 k (28–52 %) | 335–1019 k / 0.6–0.8 k | 178 k – 1.97 M | 145–1017 µs |
| **watermark-soft** r=32, wm=32 | 122 → 122 (122) | 6/6 | 2 | 4 334 ; 0 | 16.5 k / 557 k (2.9 %) | 67 k / 26 k | 48 k | 192 µs |
| **watermark-strict** r=32, wm=32 | 0 → 1 (1) | 4/3 | 5 | 0 ; 138 M | 10.7 k / 562 k (1.9 %) | 142 k / 41 k | 241 k | 179 µs |

Cost side (p0-boot → pA-aged unless noted):

| arm | kswapd / kcompactd CPU s | kcompactd wakes ; wm passes ; no-progress | wm blocks tainted / clean | pgsteal kswapd / direct (M) | pgmigrate_success |
|---|---|---|---|---|---|
| control | n/a (no schedstat in those runs) | 9.9–14 k ; — | — | 112–141 / 4.7–5.6 | 7.6–9.3 M |
| patch 9 strict | n/a | 0–1 ; — | — | 0 / 16–150 | 0–117 k |
| watermark-soft | 65 / 76 | 21 k ; 3 255 ; 2 172 | 6 532 / 1 784 | 250 / 9.9 | 24.9 M |
| watermark-strict | 52 / 40 | 8.6 k ; 3 469 ; 1 781 | 3 521 / 8 856 | 260 / 51 | 14.4 M |

What the two arms did:

- **Watermark-strict keeps patch 9's containment and removes its THP cost.** Same end state as patch 9 strict (3 regions labelled, 4 by page_owner, 5 regions with no non-movable content, one forced fresh claim by the capped storm, 2 s into phase 1 — not by the probe, erratum 2026-11-03), zero breaches, and THP fallback drops from 28–52 % of faults to 1.9 % — the control's rate — with THP allocations back at the control's count (562 k vs 251–295 k under patch 9). The sampler shows why: the Normal tainted region (8) sits at 32–62 free blocks, at exactly 32 (`32T`) in 7 of the 10 samples, whenever the clean regions are at 0 (erratum 2026-11-03: not "exactly 32 for the whole churn"), the four clean regions run at 0 free whole blocks most of the time (memory is full), and kcompactd produces a steady 8.9 k clean + 3.5 k tainted blocks in 25 min that THP faults consume as they appear. Direct compaction still runs 142 k times (control 67 k) and allocstall is 7× the control's, because the pilot is memory-full and the reserve is withheld from movable allocations — against patch 9's 0.18–1.97 M stalls in four runs from other batches, fewer in one of them (0.6–0.8 k successes) — descriptive only, the pilot has no same-batch control or patch-9 run (erratum 2026-11-03: "3–8× less").
- **Watermark-soft does not hold the reserve.** With the refusal gone, movable allocations breach the reserve 4 334 times and fall through to a soft fallback 423 k times; the tainted region is repeatedly drained to 0–8 free blocks (`0T`/`8T` in the series), so fresh claims are 122 — *more* than the controls' 64–77 — and the end state (6 labelled regions, 2 with no non-movable content) equals the control. The watermark alone, as a kcompactd target, cannot protect a reserve that the allocator is allowed to take; it only buys THP supply (fallback 2.9 %, allocations 557 k) at the price of the most kcompactd CPU of any arm (76 s in 25 min).
- **Cost.** Both watermark arms make kswapd reclaim about twice as much as the control (250–260 M vs 112–141 M pages, counts inflated by large folios) because `pgdat_balanced()` keeps the node "unbalanced" while whole blocks are below the watermark; kswapd used 52–65 s and kcompactd 40–76 s of CPU over the 25 min churn on 8 vCPUs (kcompactd 0.33 % strict / 0.64 % soft of the machine, with kswapd 0.77 % / 1.2 %; erratum 2026-11-03: "0.5–0.7 %"). Half the kcompactd passes make no progress (1.8–2.2 k of 3.3–3.5 k), which is the 4 s back-off cap at work in a memory-full guest: when every clean region is at 0 free blocks there is nothing to compact, and the daemon re-checks every 4 s.
- **Churn work is not comparable across batches.** Both watermark pilots ran side by side (14.4 k and 14.0 k compiles, 1.7–1.8 k cache passes); the controls and patch 9 runs ran at other times under different host load (7.7–15.5 k compiles). Only same-batch comparisons are meaningful; see §5.

**Added 2026-11-04.** The same-batch pilot (§8.2: control, patch 9 strict, soft and strict watermark in one wave) gives allocstall 4.9× the control's, direct compaction 1.5×, direct reclaim 6.6×, kswapd reclaim 1.05× and kcompactd CPU 2.1× for the strict watermark, and 5.7× fewer stalls than patch 9 strict; the ratios in this section are cross-batch and are superseded by those.

## 5. Reading

1. **The TODO item's hypothesis holds for the strict form and fails for the soft form.** "Let kswapd/kcompactd balance on whole
   free blocks outside the tainted regions' reserve so that background compaction, not the requester, pays" — yes: with the
   watermark, patch 9's refusal keeps its containment (0 fresh opens in 3 h, boot + 1 at the end, 5 of 8 regions with no
   non-movable content, the tainted region pinned at exactly r free blocks) while THP fallback falls from 12.1–13.0 % of attempts (13.8–14.9 % of successful THP faults; one denominator from now on, erratum 2026-11-03) to the
   control's 0.05 % on the production mix and from 28–52 % to the control's 1.9 % on the memory-full pilot, direct reclaim from
   165–204 M to 1 M pages, allocation stalls from 0.9–1.1 M to 5 k. "… instead of a refusal" — no: the watermark cannot replace the
   refusal. Once the allocator may take the reserve it does (8–18 k breaches in 3 h at 25 % headroom, 4.3 k in 25 min when
   memory is full), and the bound carries the breach term of 10 §3b: on the pilot the soft arm opened 122 regions against the
   controls' 64–77 and ended where the control ends. The production form of R5 is therefore **refusal + watermark**
   (`vm.steer_nonmovable` bit 8 + bit 16 or `vm.steer_reserve_strict=1`, `vm.steer_reserve=32`, `vm.steer_wm_blocks=32`).
   *Addendum 2026-11-09 (`27`): production form v2.* Zi adopted patch 15's watermark accounting into the form: **v2 = patches 1–12 +
   `steer-rd` patch 15 with `vm.steer_wm_account = 1`, `vm.steer_refuse_kswapd = 1`, `vm.steer_redirect = 0`**, every other sysctl as
   above (patch 15 on the patch-12 tip, patches 13–14 not part of the form; kernel stem `steer10rd`, arms `steer10rd…acct`). A
   movable caller's high-order watermark check, kswapd's balance test and compaction's tests count only whole free blocks the caller
   may take — the kernel's CMA / highatomic discount, Johannes Weiner's `defrag_mode` balance pattern — so the zone that refused in the
   fast path no longer looks balanced to the slow path. Re-baselined against the form above in four same-batch pairs (both mixes, 8 and
   64 GiB): containment identical in every view; the requester's remaining bill 0.49–0.75× on the 8 GiB pilot, ≈ 0.01× at 64 GiB on
   both mixes, stalls 0.35× and THP fallback 0.12× on the 8 GiB production mix, at kcompactd CPU unchanged and kswapd doing the
   reclaim the requesters did. The form stated above is the first form and is v2's control.
2. **Why the soft arm is mix-dependent.** `clean_full_movable_demand` (10 §3c) says a breach can happen only when every
   clean region is full and a movable request arrives. At 25 % headroom that state is rare and short — kcompactd refills clean
   whole blocks (69–92 k per run) faster than the churn's bursts drain them, so the soft arm's breaches are few enough to cost
   only 5–10 fresh opens, most of them transient. In the memory-full pilot it is the normal state (`0c[0]` in four clean regions
   at most samples), the soft pick drains the tainted region to 0–8 blocks and every reclaimable-slab burst finds no tainted
   buddy. The refusal is what turns "all clean regions full" into direct compaction instead of a breach; the watermark is what
   keeps that state rare.
3. **The cost is a background CPU budget, not latency.** 189–191 s of kcompactd CPU per 3 h of churn (0.22 % of the guest; the soft arm 199–213 s — erratum 2026-11-03)
   and ≈ 20 MB/s of migration bandwidth buy the containment with no requester-visible cost in the churn counters and the end-of-run probe on the production
   mix (churn-time latency was not measured); in the memory-full pilot it is 40 s (strict) / 76 s (soft) per 25 min
   (0.33 / 0.64 % of the guest) plus kswapd's 52 / 65 s and a doubling of its reclaim, and direct compaction
   still runs twice the control's rate because the pilot leaves nothing to compact. 43–50 % of the passes gain nothing; the 4 s
   back-off cap (set after the smoke A/B found the 30 s cap too slow) bounds that spin to a few passes a second. Where the
   first version of the suite's reading used `pgsteal_*` as a cost proxy, those counters are inflated by large folios (an order-9
   page-cache folio counts 512); `/proc/<pid>/schedstat` run time is the number to compare and `suite_wm.sh` now records it.
4. **What the counters verified.** The per-region whole-block index, which the watermark, the pick and the compaction target
   check all read, matched the free lists at every lock-held recount (`bad_slots 0`, 60 snapshots) and the zone-wide
   `nr_free_pages_blocks` exactly; `mov_breach` counts allocations that cross the reserve line, `wm_soft_fallback` allocations placed
   below it by the escape (until patch 11 not those of the walk-miss path), so the second is ≥ the first and both are 0 in
   every strict run; `wm_blocks_*` are the Δ of the whole-block index across a pass including its pcp drain, i.e. the net
   change of the region's inventory during the pass, which includes concurrent allocations and frees, not blocks
   attributable to the pass alone (erratum 2026-11-03: "agree by construction", "page-exact").
5. **For the model.** The kernel now implements `Rules.reserve r` (strict) with a cooperating background step that restores the
   clean regions' supply, and `Rules.escape r` + the same step (soft). The soft arm's measured breach counts are the
   `breaches` term of `Combined.taint_bound_general` made concrete (18 053 breaches, 5 fresh opens: the bound is loose by
   design, every breach *may* but need not open a region). Nothing in the strict arm's data contradicts
   `MovableSide.taint_bound_reserve`: tainted = boot + 1 with the +1 being the storm's forced claim (erratum 2026-11-03).
6. **Erratum for findings/11 §4.** The "−25–35 % churn throughput" attributed to the strict reserve compared runs from
   different host batches (the raw suite logs show the strict run doing 136.7 k compiles against its controls' 88.1–88.3 k).
   The same-batch data here shows no throughput effect of the refusal, with or without the watermark. The other costs listed
   there (12–14 % THP fallbacks, ~100× direct reclaim with kswapd idle, the allocstall storm) are confirmed by its own counters
   and are what patch 10 removes. findings/11 is another session's file and is left as written; this note supersedes that
   sentence.

## 6. Limitations

* Two runs per watermark arm and two patch-9 strict runs on the production mix, one per watermark arm on the pilot (2026-11-04: four strict production runs, four strict pilots, two soft pilots, one run each of patches 11 and 12 — §8). The arm differences reported are
  10–100× (THP fallback, direct reclaim, stalls) or exact (fresh claims, breaches); the within-arm spread is small, but a third
  run would still be the normal next step before changing defaults.
* The host was shared with the probe session's guests throughout (4–6 guests at a time). Absolute churn work therefore varies
  by batch and only same-batch comparisons are made; counters per unit of work (fallbacks per THP allocated, breaches per
  churn) are robust to it, CPU seconds are not, so the daemon CPU figures should be read as "≈ 0.25 % of the guest", not to
  three digits.
* The watermark's parameters — 32 blocks, 0.5–4 s zone back-off, 2 s region defer, ≤ 8 regions per run, "one region with
  ≥ 1 block of fragments at a time" — were set once from the smoke A/B and not swept. In particular the 43–50 % no-progress
  passes suggest the "fragments ≥ one block" trigger is too optimistic in a memory-full zone, and `wm_blocks` = `reserve`
  was a convenience, not a derived choice (a smaller watermark would spend less kcompactd CPU for the same containment if
  the reserve is what matters; a larger one would buy THP supply).
* Daemon CPU time exists only for runs made with `suite_wm.sh` (the five new production runs and the two pilots); the 2026-10-30
  controls and patch-9 runs have none, so the control's kcompactd cost is from one run.
* kswapd's balance test now keeps the node "unbalanced" below the watermark; on the production mix kswapd reclaimed a quarter
  of the control's pages, but in the memory-full pilot it reclaimed twice as many. That interaction (reclaim driven by a
  high-order target that compaction, not reclaim, can satisfy) was not isolated (2026-11-04: in the same-batch pilot kswapd reclaimed 1.05× the control's pages and used 0.74× its CPU — the "twice" was cross-batch, §8.2); `kswapd_shrink_node()` already drops the
  order after a compaction gap and the measured kswapd CPU is small, but a mix with page cache to lose could pay more.
* Single node, 8 GiB, two zones, 1 GiB regions, 4 K pages, arm64; ZONE_DMA's two tainted regions were under the same
  watermark but its series was not inspected.

## 7. Reproduce

* Kernel: `/raid/ziy/src/linux-steer-wm`, branch `steer-wm` on `steer-r5` (patches 1–10 =
  `experiments/quick-suite/kernels/steer-wm/0001…0010-*.patch` on v7.3); build `/raid/ziy/build/linux-steer-wm`, config copied
  from `linux-steer9`; arm stem `steer10` via the symlink `/raid/ziy/build/linux-steer10 -> linux-steer-wm`.
* Runs: from `experiments/quick-suite`, `PORT=23xx MAXT=16200 host/run-arm-wm.sh steer10agecaprsv32wmstrict 1`
  (production mix; `steer10agecaprsv32wm` for the soft arm, `steer4agecap` for the control; the runner derives
  `linux-<stem>` from the arm name — `KERNEL=`, if set, is a full Image path or, since 2026-11-04, a build stem such as `steer11`; erratum 2026-11-03) and
  `MAXT=7200 host/run-arm-wm.sh steer10pilotcaprsv32wmstrict 1` (pilot). Tokens: `wm[N]` sets `vm.steer_wm_blocks` (bare `wm`
  = 32), `strict` sets bit 16 and `vm.steer_reserve_strict=1`, `rsv<N>` the reserve; `guest/suite_wm.sh` parses them itself
  and records every sysctl in `env.txt`. Never edit `guest/*.sh` while a guest runs it.
* Tables: `host/wm_tables.sh` regenerates `14-reserve-watermark-tables.md` (`host/wm_table.py results <arms>` in `main`,
  `--cost`, `--series` modes; `host/r5_table.py --trace`; `host/taint_table.py`). Per-run raw data under
  `results/steer10*/run*/`, `results/steer4agecap/run3/` (snapshots `snap/<tag>.txt`, `.cost.txt` with the schedstat lines,
  `age/sample-*.txt`, `suite.log`, `env.txt`, `dmesg.txt`).
* Smoke A/B of the three modes on one guest: scratch `smoke.sh` of this session (120 s memory-full churn per mode, `steer`
  debugfs and vmstat deltas); not kept in the repo, the numbers are in §2.

## 8. Addendum 2026-11-04 — the review batch: patch 11, R4 on the non-movable side (patch 12), the same-batch pilot

Run 2026-11-03 21:41 – 2026-11-04 01:00 UTC after the Codex review (`findings/review/codex-2026-11-03/triage.md`), with the
suite-script fixes of commit 412b35a in place (phase 2 without `stress-ng --exec`, `nowm` parsed, the script's hash and every
steering sysctl in `env.txt`, a host record per run). Kernels: `steer10` = patch 10 as before (Image sha256 `c783d4d3…`, the
same binary as the 2026-10-31 runs), `steer11` = patches 1–11 (`f7dc4a94…`), `steer12` = patches 1–12 (`efe3f135…`,
`vm.steer_r4 = 1`). Wave 1 (six guests side by side): the three strict production-mix runs
`steer10agecaprsv32wmstrict/run4`, `steer11agecaprsv32wmstrict/run1`, `steer12agecaprsv32wmstrict/run1` (3 h churn) and the
three strict pilots `steer10pilotcaprsv32wmstrict/run3`, `steer11pilotcaprsv32wmstrict/run1`, `steer12pilotcaprsv32wmstrict/run1`.
Wave 2 (22:27–23:10, started when the wave-1 pilots were done, while the three production runs continued): the same-batch
pilot that §4 lacked — `steer4pilotcap/run3` (control), `steer9pilotcaprsv32strict/run5` (patch 9 strict),
`steer10pilotcaprsv32wm/run2` (soft) and `steer10pilotcaprsv32wmstrict/run4` (strict), all through `suite_wm.sh`. Full rows in the
tables file ("Review batch of 2026-11-03/04"); `host/wm_table.py results <arms>` regenerates them.

### 8.1 Patch 11 and patch 12 on the production mix: containment unchanged, as predicted

| run | fresh claims: churn → end | regions label / page_owner, end | no non-movable content, end | `mov_breach` ; `fresh_reserve_miss` ; `walk_miss` | `mov_refused_override` ; `nm_refused_strict` ; `nm_walk_refused` | `compact_refused` | strict refusals, churn | THP fallback / allocated, churn | allocstall, run | kcompactd CPU s, churn | `index_check` |
|---|---|---|---|---|---|---|---|---|---|---|---|
| `steer10…strict/run4` (patch 10) | 0 → 1 (forced) | 4 / 3 | 5 | 0 ; 0 ; 0 | — ; — ; — | 32 590 | 289 M | 2.1 k / 5 637 k (0.04 %) | 3 963 | 169.5 | ok, `bad_slots 0`, every snapshot |
| `steer11…strict/run1` (patch 11) | 0 → 1 (forced) | 4 / 3 | 5 | 0 ; 0 ; 0 | 0 ; — ; — | 29 162 | 293 M | 2.3 k / 5 634 k (0.04 %) | 4 958 | 166.9 | ok, `bad_slots 0`, every snapshot |
| `steer12…strict/run1` (patch 12, R4) | 0 → 1 (forced) | 4 / 3 | 5 | 0 ; 0 ; 0 | 0 ; 0 ; 0 | 32 276 | 289 M | 2.7 k / 5 594 k (0.05 %) | 6 126 | 165.2 | ok, `bad_slots 0`, every snapshot |

* **Same end state in all three**: no fresh region opened in 3 h of churn (the twelve sampler readings of `claim_fresh` are 0 in
  every run), one forced fresh claim by the capped storm at the start of phase 1, regions 3, 7, 8 tainted by page_owner at the
  end, five regions with no non-movable content, zero breaches, `fresh_reserve_miss 0`, `walk_miss 0`. The four `steer10` strict
  production runs now agree run for run (run1–run4: 5 clean regions, 0 → 1 claims, 0 breaches).
* **Patch 11's fixups did what the triage said they could, and no more.** The override counter stayed at 0 (no OOM or
  no-watermark request met the strict refusal), the locked compaction recheck refused in the same range as before
  (`compact_refused` 29–33 k against 27–32 k in the earlier runs), and the reserve's reading now excludes CMA / HIGHATOMIC /
  ISOLATE buddies (triage C4): the tainted `ZONE_DMA` region 3 reads `479t[479]` under patch 10 but `456t[478]` under patch 11 and
  `464t[479]` under patch 12 at the end — 15–22 whole blocks below the whole-block total, of which the region's CMA block
  accounts for 15 (one order-9 and seven order-10 CMA buddies in the same snapshot). The reading only went down, and the
  region stayed far above r.
* **R4 on the non-movable side never had to act.** `nm_refused_strict 0` and `nm_walk_refused 0` at every reading of the
  patch-12 runs (production and pilot): the strict kernel now *enforces* `Rules.reserve` on the non-movable side (triage B1,
  B4, C3), and on these mixes the enforcement costs nothing because the escapes it closes were never taken
  (`fresh_reserve_miss 0`, `walk_miss 0` — the same zeros patch 9 reported). No non-movable allocation failed: `dmesg` has no
  allocation failure and no global OOM (the 3–15 OOM kills per run are the memcg-constrained ones inside `fragcg`, the
  capped storm's cgroup, as in every run of this suite), `allocstall_normal` 0 in the production runs and 29–39 in the pilots,
  within the patch-10 runs' 38–43.
* **Cost within the batch's spread**: kcompactd 165–170 CPU s over the 3 h churn for the three kernels (156–191 s in the four
  `steer10` runs), kswapd 0.5–0.8 s, THP fallback 0.04–0.05 % of 5.6 M faults, THP probe p99 72–75 µs, 1 GiB probe 1 of 3 in all
  three. Phase 1's storm and the end-of-run figures match the earlier runs.
* **Tainted-region readings below r are not breaches.** The sampler shows the Normal tainted region at `28T`–`31T` in single
  samples of the strict pilots (`steer11…/run1` at 8 and 21 min, `steer10…/run4` at 8 min) and of the patch-9 pilots
  (`25T`–`31T`), always with `mov_breach 0`: the reserve line is crossed by non-movable claims inside the already-tainted
  region (`claim_tainted` 125 → 128 across the `28T` sample) and, from patch 11 on, by HIGHATOMIC buddies leaving the reading —
  not by movable allocations, which the counter would show. §4's "exactly 32 in 7 of 10 samples" reads the same way.

### 8.2 The same-batch pilot (triage A8): the watermark-strict costs, measured against a control and patch 9 in one batch

Wave 2, four guests on the host together with the three production runs (host load 26–35 at start, 41–49 at the end; the
QEMU processes at 8.4 GB RSS with 7.5 GB in `AnonHugePages` — the guest RAM is THP-backed on the host in every run of both waves,
see 8.3). Memory-full pilot mix, 25 min churn, then the capped storm.

| arm, run | fresh claims (forced) | regions label / page_owner, end | no non-movable content | breaches ; soft fallbacks ; strict refusals | THP faults churn: fallback / allocated | compact_stall / success, churn | allocstall, run | pgsteal direct / kswapd, churn (M) | kswapd / kcompactd CPU s, churn | THP probe p99 |
|---|---|---|---|---|---|---|---|---|---|---|
| control (patches 1–4), `steer4pilotcap/run3` | 144 → 144 | 6 / 6 | 2 | — | 19.9 k / 588 k (3.4 %) | 109.5 k / 41.5 k | 65 425 | 9.2 / 280.7 | 86.3 / 19.8 | 138 µs |
| patch 9 strict r = 32, `steer9pilotcaprsv32strict/run5` | 0 → 1 (1) | 4 / 3 | 5 | 0 ; — ; 70.9 M | 280.6 k / 282 k (99.5 %) | 960 k / 0.7 k | 1 845 696 | 131.2 / 0.0 | 0.0 / 1.1 | 153 µs |
| watermark-soft r = 32, wm 32, `steer10pilotcaprsv32wm/run2` | 84 → 84 | 5 / 7 | 1 | 5 345 ; 519 k ; 0 | 15.1 k / 584 k (2.6 %) | 72.2 k / 28.4 k | 52 539 | 10.9 / 292.3 | 74.8 / 76.7 | 123 µs |
| **watermark-strict** r = 32, wm 32, `steer10pilotcaprsv32wmstrict/run4` | 0 → 1 (1) | 4 / 3 | 5 | 0 ; 0 ; 150 M | 14.2 k / 595 k (2.4 %) | 159.5 k / 44.4 k | 322 830 | 61.0 / 293.5 | 64.2 / 41.7 | 106 µs |

Same-batch ratios, watermark-strict against the control: **allocation stalls 4.9×** (323 k vs 65 k), **direct compaction
1.5×** (160 k vs 110 k stalls, with 44 k vs 42 k successes), **direct reclaim 6.6×** (61 M vs 9 M pages), **kswapd reclaim 1.05×**
(294 M vs 281 M — not the "≈ 2×" of §4 / §6, which was cross-batch), kswapd CPU 0.74× (64 vs 86 s), kcompactd CPU 2.1× (42 vs
20 s), THP fallback rate 0.7× (2.4 % vs 3.4 %). Against patch 9 strict in the same batch: 5.7× fewer stalls (323 k vs 1.85 M),
6× fewer direct compactions, 20× fewer fallbacks (14 k vs 281 k, 2.4 % vs 99.5 % of the faults), with the same containment
(5 regions clean, 0 → 1 claims, 0 breaches). The soft watermark stays at the control's stall count (0.8×) and reclaim, pays
3.9× the control's kcompactd, and keeps 1 region clean against the control's 2 — the pattern of §4, now with the same host
state for all four. §4's "allocstall 7× the control's, direct compaction 142 k vs 67 k" becomes 4.9× and 1.5×; the direction
of every §4 statement holds, the magnitudes above replace the cross-batch ones. The three wave-1 strict pilots (patches 10,
11, 12 side by side) agree with this row: stalls 280–365 k, compaction 169–181 k, fallback 2.2–2.5 %, kswapd 64–67 s,
kcompactd 38–44 s, counters 0.

### 8.3 Phase 2 and the host record (triage D5, D10)

* **Phase 2 does not move the region counts.** With the exec churn in its new form, the set of regions tainted by page_owner
  is identical at the phase-1 and phase-2 snapshots in all ten runs; what phase 2 adds is 4–22 non-movable blocks inside the
  region the storm already tainted (Normal region 7: 60 → 64, 70 → 82, 66 → 84 in the three production runs; the control's
  region 4: 226 → 242). The region counts of 13 §5 and 15 §6 that were read after phase 2 are therefore phase-1 counts.
* **Host record** (`host-start.txt` / `host-end.txt` per run, `host/host_record.sh`): host THP `enabled madvise`, `defrag
  madvise`; the QEMU process of every run ends at 8.38–8.40 GB RSS with 7 680 MB `AnonHugePages` (≈ 94 % of the 8 GiB guest
  RAM THP-backed on the host) after starting at 1.5–2.7 GB RSS / 1.0–2.0 GB huge; load average 1–24 at the wave-1 starts (1–6
  guests), 14–19 when the production runs ended (3 guests), 35–38 when the wave-1 pilots ended (5–6 guests), 26–49 across
  wave 2 (7 guests). The host state is now part of every result directory; the matched alone-vs-concurrent pair of the
  strict production arm has not been run (TODO).

What this addendum does not cover: `nowm` (parsed and recorded now, not run), the churn-time THP latency probe, the
refinement proof, and a third run of the `steer11` / `steer12` arms.
