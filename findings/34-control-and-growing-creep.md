# 34 — The unsteered control under the long creep, and a creep that grows past the volume term

Date: 2026-12-11 (runs 2026-12-09 01:54 UTC → 2026-12-11 02:37 UTC). Kernels: `base` (v7.3 unpatched), `steer4` (patches
1–4: steering and the exact per-region index, no reserve — the control of `24`), `steer10rd` with the tokens
`rsv32 wm strict acct` (production form v2 = patches 1–12 + 15, `27`). Suite: `guest/suite_wm34.sh` (= `suite_wm24.sh`
+ the `acct` tokens of `suite_wm26.sh` + the new token `grow<N>`), `guest/creep_resident34.c`, `host/creep34_plan.sh`,
`host/creep34_table.py`. Tables: `34-control-and-growing-creep-tables.md`. Runs (8 GiB guests, one run per arm):

- batch `c34-ctl`: `results/baseagecaplongcreep60/run1`, `results/steer4agecaplongcreep60/run2`,
  `results/steer10rdagecaprsv32wmstrictacctlongcreep60/run1`;
- batch `c34-grow`: `results/steer4agecaplonggrow90/run1`, `results/steer10rdagecaprsv32wmstrictacctlonggrow90/run1`.

**Where this sits in the study.** The goal is a formalized, specified and bounded anti-fragmentation mechanism for the
page allocator (`AGENTS.md`); the 1 GiB region is the unit of measurement, not the feature. The bound is stated in live
volume: tainted regions ≤ boot + ⌈peak/r⌉ + misses + breaches, both error terms zero under the strict rules. Finding
`24` ran the production mix for 24 h with a slow non-movable creep and left two things open: it had no unsteered
kernel in the batch (§4 item 6), and its creep reached a steady state at about two thirds of one region, so the volume
term of the bound was never taken more than once (§5). This note closes both. Lineage: the control's block-level
packing is Johannes Weiner's freelist hygiene; the block-pollution metric, the buildup pattern (page-table-heavy
processes plus small files that persist) and the THP decay being looked for (74 % → 42 %) are Rik van Riel's; running
for a day because a layout is aged by its usage pattern, not its fullness, is Farach-Colton's aging result, and packing
non-movable content densely into few regions is his density invariant inverted (`03`); what this study adds is the
contract and its bound, and here the measurement of the bound's volume term taken three times in one run.

## 1. The questions

1. Without any steering, does pageblock pollution grow without bound under the `24` creep, and at what pollution does
   the THP rate fall?
2. When the live non-movable volume grows past one region's capacity several times, does the production form open one
   region per region's worth of volume — regions opened against ⌈peak/K⌉, ⌈peak/(K−r)⌉ and ⌈peak/r⌉ (K = 512 blocks per
   region, r = 32)?
3. What does each additional tainted region cost the production form (`24` §3.5), at 3, 4 and 5 tainted regions?

## 2. Method

**Control batch.** The arm of `24` unchanged (`age cap long creep60`: 24 h of the production mix, 60 residents per
hour with 1–5 h lifetimes, a sample every 15 min), on three kernels started in the same minute. `base` has no steering
debugfs, so its region count is the page_owner census per sample (regions holding any non-movable page).

**Growing creep.** Token `grow90`: 90 residents per hour that never exit before the end of the churn, capped at 1 450
(`GROW_MAX`), reached at hour 16; the last 8 h hold the volume constant. The resident is `creep_resident34.c` with
`ro`: it read-touches its 512 MiB mapping once per 2 MiB (256 page-table pages, no anonymous page), keeps 400 small
files open and 4 idle threads — ≈ 450 non-movable pages per resident against ≈ 530 for the writing resident of `24`.
Live volume therefore rises by ≈ 80 blocks' worth per hour, from 136 at boot to 1 434 (2.8 GiB, 35 % of the guest).

**Volume and the bound.** peak = running maximum of the page_owner non-movable page count, in blocks' worth (pages /
512). boot = 2 regions (3 and 8). Three ceilings are reported: ⌈peak/K⌉ (exact placement), ⌈peak/(K−r)⌉ (a region's
claimable capacity under the reserve) and ⌈peak/r⌉ (the contract's proved term, loose). Regions opened = the kernel's
`claim_fresh`. Cost is grouped by the cumulative `claim_fresh` and compared only inside one batch.

## 3. Results: the unsteered control (`c34-ctl`)

| | `base` | `steer4` | v2 |
|---|---|---|---|
| polluted pageblocks (page_owner), h 0 → h 24, of 4 096 | 215 → 388 (9.5 %) | 206 → 388 (9.5 %) | 212 → 383 (9.4 %) |
| regions tainted by page_owner during the churn, of 8 | 8 from h 1 | 6 from h 1 | 2 throughout |
| regions opened (`claim_fresh`, all forced) | no counter | 6, all in the first hour | 0 in the churn; 1 at the end-of-run storm |
| clean regions by page_owner at the end | **0 / 8** | **2 / 8** (1, 2) | **5 / 8** (1, 2, 4, 5, 6) |
| peak volume, blocks' worth ; ⌈peak/K⌉ ; ⌈peak/r⌉ | 316 ; 1 ; 10 | 324 ; 1 ; 11 | 320 ; 1 ; 10 |
| mix THP fault fallback share, whole churn (hourly range) | 0.077 % (0.056–0.106) | 0.072 % (0.053–0.088) | 0.014 % (0.003–0.025) |
| THP probe: mean success ; samples below 100 % | 99.0 % ; 5 of 95 | 98.0 % ; 6 of 91 | 100 % ; 0 of 95 |
| kcompactd ; kswapd CPU s/h | 1.0 ; 1.5 | 0.8 ; 1.4 | 51.7 ; 2.0 |
| direct reclaim, pages scanned /h ; allocation stalls /h | 0.93 M ; 4.0 k | 0.87 M ; 3.8 k | 0.72 M ; 2.1 k |
| direct compaction stalls /h (success) | 27.8 k (75.1 %) | 28.0 k (76.1 %) | 14.4 k (83.5 %) |
| walk miss ; reserve miss ; breaches | no counter | 0 ; — ; — | 0 ; 0 ; 0 |

1. **Pollution does not grow without bound on `base`.** It follows the live volume and saturates at 9.5 % of the
   pageblocks once the resident population plateaus (hour 5–6), exactly as on the two steered arms. Johannes's hygiene
   already packs at block level; steering adds nothing there at this volume.
2. **The THP rate does not fall on `base` at 9.5 %.** The hourly fallback share drifts from ≈ 0.06–0.08 % in the first
   half to 0.08–0.10 % in hours 17–24 — a factor of 1.3, three orders of magnitude short of Rik's 74 % → 42 %.
   `steer4` repeats `24` (0.072 %). The decay does appear, on `steer4`, once the volume grows (§4.3).
3. **The arms separate at region level, within the first hour.** `base` has non-movable pages in all 8 regions from
   the second sample and ends with no clean region; `steer4` opens 6 regions in the first hour and ends with 2; v2
   opens none in 24 h and ends with 5 — boot + ⌈peak/K⌉ = 3 tainted, the exact-placement count.
4. **v2 has the lowest THP fallback share in the batch (÷5) and the lowest requester-side cost**, paid for by
   kcompactd: 51.7 CPU s/h against ≈ 1.

## 4. Results: the growing creep (`c34-grow`)

### 4.1 Regions opened against the volume term

| h | residents | peak, blocks' worth | ⌈peak/K⌉ ; ⌈peak/(K−r)⌉ ; ⌈peak/r⌉ | v2: opened ; tainted (po) | `steer4`: `claim_fresh` ; tainted (po) |
|---|---|---|---|---|---|
| 0 | 1 | 136 | 1 ; 1 ; 5 | 0 ; 2 | 1 ; 3 |
| 1 | 92 | 224 | 1 ; 1 ; 7 | 0 ; 2 | 8 ; 6 |
| 3 | 273 | 386 | 1 ; 1 ; 13 | 1 ; 3 | 8 ; 6 |
| 5 | 455 | 541 | 2 ; 2 ; 17 | 1 ; 3 | 8 ; 6 |
| 8 | 727 | 785 | 2 ; 2 ; 25 | 1 ; 3 | 8 ; 6 |
| 9 | 818 | 864 | 2 ; 2 ; 27 | 2 ; 4 | 8 ; 6 |
| 11 | 1 000 | 1 025 | 3 ; 3 ; 33 | 2 ; 4 | 10 ; 6 |
| 13 | 1 182 | 1 191 | 3 ; 3 ; 38 | 2 ; 4 | 23 ; 8 |
| 14 | 1 273 | 1 271 | 3 ; 3 ; 40 | 3 ; 5 | 75 ; 8 |
| 16 | 1 450 | 1 433 | 3 ; 3 ; 45 | 3 ; 5 | 128 ; 8 |
| 24 | 1 450 | 1 434 | 3 ; 3 ; 45 | 3 ; 5 | 128 ; 8 |

The three opens of v2 (all forced, each with its reserve: `fresh_reserve_ok 3`):

| open | between h | live volume, blocks' worth | region opened | labels per ZONE_NORMAL region (4..8) before → after |
|---|---|---|---|---|
| 1 | 2.28–2.53 | 323 → 340 | 6 | 0 0 0 0 484 → 0 0 12 0 487 |
| 2 | 8.85–9.10 | 846 → 864 | 7 | 0 0 504 0 493 → 0 0 480 42 495 |
| 3 | 13.93–14.19 | 1 253 → 1 271 | 5 | 0 0 481 420 496 → 0 60 480 379 495 |

- **The volume term is taken three times and v2 opens exactly one region each time.** Regions opened ≤ ⌈peak/K⌉ in
  all 96 samples, with equality in 57; at the end 3 opened = ⌈1 434/512⌉ = ⌈1 434/480⌉, tainted = boot + 3 = 5, clean
  regions by page_owner **3 / 8** (1, 2, 4). Against the proved term ⌈peak/r⌉ = 45 the run sits at 3: the contract's
  bound holds with a factor of 15 to spare, and the tight count is the exact-placement one, as in `22`.
- **Each region is used to its claimable capacity before the next opens**: region 8 at 484 labels, region 6 at 504
  (kcompactd then brings it back to 480 = K − r), region 7 at 420. The third open came early — region 7 still had 60
  claimable blocks by label count, but its free whole blocks were down to 15 (movable pages may fill a tainted region
  down to the reserve, and memory was full). Volume between opens: 523 and 407 blocks' worth.
- **Error terms.** `mov_breach 0`, `walk_miss 0`. `fresh_reserve_miss 11`, all at the third open, with
  `nm_refused_strict 11`: by the counters, eleven non-movable claims found no clean region with r free blocks and were
  refused rather than opened below the reserve; no region beyond the three was opened. This is the first v2 run of
  the study with a non-zero miss counter at 8 GiB, and it happens with 2.8 GiB pinned non-movable and < 0.4 GiB free.
- **`steer4` spreads immediately and then loses the index.** 8 `claim_fresh` in the first 45 min (6 of 8 regions
  tainted at 200 blocks' worth, where ⌈peak/K⌉ = 1); from hour 10.6, when region 4 fills to 512 labels, `walk_miss`
  climbs to 48 308 and `claim_fresh` to 128 — more than there are regions, so on this arm the counter counts events,
  not distinct regions; the distinct count is the census: 8 of 8 tainted from hour 13, **0 / 8** clean at the end.

### 4.2 Step cost per tainted region (v2, same run)

| tainted regions (opened) | hours | residents | kcompactd CPU s/h | kswapd CPU s/h | direct reclaim scanned /h | allocation stalls /h | direct compaction stalls /h (success) | mix THP fallback share | probe mean (samples < 100 %) | kcompactd watermark blocks /h, tainted / clean | strict refusals /h |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 2 (0) | 0.0–2.3 | 24–205 | 44.9 | 0.7 | 0.35 M | 0.8 k | 9.0 k (87.2 %) | 0.004 % | 100 % (0 of 9) | 3.5 k / 33.1 k | 128 M |
| 3 (1) | 2.5–8.9 | 250–795 | 55.0 | 23.8 | 17.7 M | 73.5 k | 74.1 k (47.1 %) | 0.133 % | 98.6 % (3 of 25) | 9.6 k / 25.7 k | 228 M |
| 4 (2) | 9.1–13.9 | 841–1 251 | 72.2 | 141.4 | 170 M | 1.29 M | 351 k (30.6 %) | 2.38 % | 86.7 % (6 of 19) | 14.6 k / 17.7 k | 567 M |
| 5 (3) | 14.2–23.9 | 1 296–1 450 | 95.1 | 219.9 | 411 M | 3.60 M | 543 k (31.6 %) | 6.61 % | 69.1 % (22 of 38) | 25.9 k / 10.0 k | 1 292 M |

- **kcompactd rises by 10, 17 and 23 CPU s/h per added region** (44.9 → 55.0 → 72.2 → 95.1), its work shifting from
  clean to tainted regions (watermark blocks 3.5 k → 25.9 k per hour in tainted regions). This is the opposite sign of
  the first form's step in `24` §3.5 (70 → 55 s/h at 2 → 3), and here it is measured three times in one run.
- **The requester-side cost is not a per-region step; it is dominated by free memory.** Direct reclaim goes
  0.35 M → 17.7 M → 170 M → 411 M pages/h and allocation stalls 0.8 k → 3.6 M per hour while the pinned non-movable
  volume grows from 0.3 to 2.8 GiB of 8 and the mix keeps its size. The two effects — one more region whose reserve
  the movable side must respect, and less memory for the movable side — are not separable in this run (§6).

### 4.3 The THP rate over time, and where it falls

| h | live volume, blocks' worth | `steer4`: polluted blocks ; fallback share ; attempts /h | v2: polluted blocks ; fallback share ; attempts /h |
|---|---|---|---|
| 1 | 225 | 297 (7.3 %) ; 0.04 % ; 2.08 M | 292 (7.1 %) ; 0.001 % ; 2.07 M |
| 4 | 462 | 541 (13.2 %) ; 0.08 % ; 2.10 M | 528 (12.9 %) ; 0.02 % ; 2.09 M |
| 5 | 541 | 824 (20.1 %) ; 0.13 % ; 2.08 M | 612 (14.9 %) ; 0.03 % ; 2.07 M |
| 6 | 622 | 1 156 (28.2 %) ; 1.10 % ; 2.08 M | 687 (16.8 %) ; 0.05 % ; 2.09 M |
| 8 | 786 | 1 861 (45.4 %) ; 6.11 % ; 1.99 M | 844 (20.6 %) ; 0.29 % ; 2.09 M |
| 10 | 947 | 2 485 (60.7 %) ; 23.5 % ; 1.45 M | 1 034 (25.2 %) ; 1.03 % ; 2.08 M |
| 12 | 1 112 | 2 686 (65.6 %) ; 28.6 % ; 1.37 M | 1 195 (29.2 %) ; 2.42 % ; 2.06 M |
| 14 | 1 275 | 2 950 (72.0 %) ; 38.7 % ; 1.27 M | 1 384 (33.8 %) ; 4.28 % ; 2.06 M |
| 16 | 1 433 | 3 354 (81.9 %) ; 55.4 % ; 1.14 M | 1 547 (37.8 %) ; 6.38 % ; 2.04 M |
| 20 | 1 427 | 3 376 (82.4 %) ; 61.3 % ; 1.11 M | 1 550 (37.8 %) ; 6.93 % ; 2.02 M |
| 23 | 1 430 | 3 377 (82.4 %) ; 62.7 % ; 1.10 M | 1 548 (37.8 %) ; 7.16 % ; 2.02 M |

- **Rik's decay reproduces on the control once the volume grows**: THP fault success on `steer4` falls from 99.9 % to
  37–39 % and holds there for the last 8 h; its probe fails outright in 25 of 33 late samples. v2 ends at 93 %.
- **Where it falls**: the fallback share passes 1 % between 20 % and 28 % of pageblocks polluted, 6 % at 45 %, 23 % at
  61 %, 61 % at 82 %. At 9.5 % (§3) there is no effect. v2 lies on roughly the same curve of fallback against
  *polluted blocks* (0.29 % at 20.6 %, 1.0 % at 25 %, 6.4–7.2 % at 38 %), so in this run the THP rate is a function of
  block pollution, and what the mechanism changes is the pollution a given volume costs: at 1 430 blocks' worth
  v2 has 1 548 polluted blocks (1.08 per block's worth, the minimum is 1.0) where `steer4` has 3 377 (2.4).
- **Why `steer4` blows up**: from hour 5 its polluted-block count leaves its label count (824 polluted against 666
  labelled) — non-movable pages enter movable-labelled blocks inside tainted regions (`steal_tainted` 1.78 M at the
  end; v2: 0). This is Johannes's objection ("a flurry … might explode the unmovable blocks") happening at block level
  where no rule bounds the movable side; v2's label count and polluted count stay within 2 % of each other.
- **Throughput proxy**: the mix's THP fault attempts stay at 2.0–2.1 M/h on v2 and fall to 1.1 M/h on `steer4`.
  Against that, v2 scans more in direct reclaim at the same volume (411 M against 52 M pages/h in the last period) and
  stalls more (3.6 M against 1.0 M/h); `steer4` spends it in daemons instead (kcompactd 669, kswapd 796 CPU s/h against
  95 and 220).

## 5. Reading

1. `24` §4 item 6 is answered: an unsteered v7.3 keeps pageblock pollution bounded by the live volume under a
   steady-state creep (hygiene suffices at block level) and its THP rate does not decay at 9.5 % of blocks; what it
   loses is every 1 GiB region in the first hour. The contract is what separates 0, 2 and 5 clean regions.
2. `24` §5 is answered: with the volume growing to 2.8 regions' worth, the production form opens ⌈peak/K⌉ regions —
   one per region's worth, three times, never ahead of the volume — with zero breaches. The proved term ⌈peak/r⌉ stays
   loose by the factor K/r, as `22` found; the measured count instantiates the exact-placement reading.
3. The THP rate falls where block pollution passes ≈ 20–28 % here; the bounded mechanism reaches that level only when
   the volume itself is that large, the control at 40 % of that volume.
4. The cost of a tainted region to the production form is ≈ 10–23 kcompactd CPU s/h; the requester-side cost at
   4 and 5 tainted regions of 8 is a memory-pressure figure, not a per-region one, and is large.

## 6. Limitations

- One run per arm; 8 GiB guests only. The control batch shared the host with up to four guests of other sessions in
  two intervals (host line every 15 min in `results/logs/thp24-host.log`); the growing batch ran alone.
- The growing creep pins 35 % of the guest as non-movable while the mix keeps its size, so §4.2's requester-side
  figures and v2's rising fallback share confound the tainted-region count with shrinking movable memory. A run that
  holds free memory constant (a larger guest, or a mix that shrinks with the creep) is needed to separate them.
- The `ro` resident differs from `24`'s (no anonymous page per touched 2 MiB), so resident counts are not comparable
  across the two batches; volumes in blocks' worth are.
- `fresh_reserve_miss` and `nm_refused_strict` are read as the same 11 events from their equality, not from a trace.
- `steer4`'s `claim_fresh` above 8 counts events; its distinct-region figures are the page_owner census.
- `results/steer4agecaplonggrow90/run1/extfrag.raw.gz` (118 MiB) is over the hosting limit and is not committed;
  `extfrag_events.txt` and all samples are.

## 7. Reproduce

```bash
cd experiments/quick-suite
RATE=90 GROW_MAX=1450 LONG_T=86400 host/creep34_plan.sh gate smoke ctl grow
```

```bash
python3 -I host/creep34_table.py results steer4agecaplonggrow90/run1 steer10rdagecaprsv32wmstrictacctlonggrow90/run1 --volume --every 4
```

`--opens`, `--levels` and `--thp` give the other tables; `host/probe1g_table.py results 'longgrow90|longcreep60' --md`
gives the clean regions by page_owner.

## 8. Addendum (2026-12-12): the step cost at constant free memory (`36` §7)

The confound of §6 (second item) is removed in `36` §7: the same growing creep with a movable ballast that is handed
back as the residents pin memory, so the mix keeps its memory while v2's tainted regions go 2 → 5. Regions opened are
again ⌈peak/K⌉ = 3 with 0 breaches. The requester-side figures of §4.2 do not recur: without pressure, allocation stalls
stay at 0.6–1.2 k per hour and the THP probe at 100 % at every region count (here: 0.8 k → 3.6 M and 100 % → 69 %);
under constant pressure they are flat from 2 to 4 regions. kcompactd shows no step without pressure (50.8 / 61.3 /
54.0 / 45.2 CPU s/h) and about +10 s/h per region with it. §4.2's requester-side rise is therefore the shrinking
movable memory; its kcompactd step (10–23 s/h) holds only under pressure.
