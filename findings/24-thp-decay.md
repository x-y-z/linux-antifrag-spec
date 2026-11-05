# 24 — Does the THP rate decay? The control and the production form over a 24 h horizon

Date: 2026-11-05 (runs started 2026-11-04). Kernels: `steer4` (= `steer-oct2026` patches 1–4: steering and the exact
per-region index, no reserve — the control of `12`, `14`, `18`, `19`) and `steer10` (= `steer-wm` patches 1–10, the
production form of `14` §5.1: strict reserve of 32 whole pageblocks per tainted region, kcompactd watermark 32). Suite:
`guest/suite_wm24.sh` (= `suite_wm.sh` + tokens `long` / `creep<N>` + the extended sampler), `guest/creep_resident.c`,
`host/thp24_batch.sh`, `host/thp24_plan.sh`, `host/thp24_table.py`. Tables: `24-thp-decay-tables.md`. Runs:
`results/steer4agecaplongcreep60/run1`, `results/steer10agecaprsv32wmstrictlongcreep60/run1` (one host batch, same
start minute, host record per run and every 15 min in `results/logs/thp24-host.log`).

**Where this sits in the study.** The goal is a formalized, specified and bounded anti-fragmentation mechanism for the
page allocator (`AGENTS.md`); 1 GiB regions are the unit of measurement, not the feature, and the same contract at
pageblock granularity is what 2 MiB THP needs. The theorem bounds how far non-movable memory *spreads* (tainted regions
≤ boot + ⌈peak/r⌉ + misses + breaches, both error terms zero under the strict rules, `20` §1); what a user sees of that
bound is the 2 MiB THP success rate over time. On the 3 h production mix the control's THP fault fallback share equals
the production form's (0.05 % of attempts, `14` §3.2) because the mix leaves the control only ≈ 70 polluted pageblocks of
4096 (`09`), too few to matter at pageblock granularity. The expectation behind this note — that the production form keeps
the THP rate flat where the unbounded allocator's decays — was drawn from Rik van Riel's evaluation (THP success 74 % →
42 % once 1 674–2 131 of 32 k blocks held non-movable pages, B4 RFC of 2026-10-06) and from Johannes Weiner's 2023 figure
(7 % of memory non-movable in 34 % of the blocks), not from a measurement of this series. This note
measures it: the same mix for 24 h with a slow non-movable creep that mimics long uptime, applied identically to both
arms, with the THP rate, the block-level pollution and the daemons' cost sampled every 15 min. Lineage: the
block-pollution metric and the buildup pattern are Rik's (page-table-heavy processes plus small slab files that persist
across rounds); the migration-budget framing — some migration per update is unavoidable, the question is what a
bounded budget buys — is Farach-Colton's reallocation bound (`03`); the control is Johannes's hygiene plus our steering
and exact index without a movable-side rule; what this study adds is the contract (`10` §3b) whose enforcement the
production form is, and this measurement of whether the enforcement is what keeps the THP rate flat.

## 1. The questions

1. Does the control's THP fault fallback share rise over a 24 h horizon, and at what block-level pollution (pageblocks
   holding any non-movable page, Rik's and Johannes's unit) does it start to?
2. Does the production form's share stay at its 3 h value (0.05 %) over the same horizon, under the same creep?
3. Does the production form's kcompactd cost stay constant per hour or grow with time; does the control's direct
   compaction cost grow?
4. At what horizon do the two curves separate, if they do within the run?

## 2. Method

### 2.1 The long-run arm

`suite_wm24.sh` is `suite_wm.sh` with two tokens and a longer sampler record; everything after phase A (the capped
storm, phases 2–4, the probes before and after compaction, attribution) is unchanged, so the end-of-run containment
table is the usual one.

* **`long`**: phase A — the production mix of `08` (anon rounds of 25–50 % of RAM, every other round `MADV_HUGEPAGE`;
  fork/pthread bursts and a compile loop; a 20 k-file tree created, read and removed; a 1/4-of-RAM page-cache file
  re-read with `drop_caches` every 4th pass) — runs 86 400 s instead of 10 800 s, sampled every 900 s (97 samples).
* **`creep60`**: the extra non-movable source. The mix alone polluted 203 → 218 blocks by page_owner in 3 h on the
  control (`steer4agecap/run4`: ≈ 5 blocks per hour, 0.12 % of blocks), so a run of a day would not reach the few
  percent of blocks at which Rik measured the decay. The creep is the slow version of his buildup: every 60 s a
  *resident* (`creep_resident.c`) is spawned that maps 512 MiB and touches one byte per 2 MiB (256 PTE pages, 1 MiB of
  page tables, 256 anon pages), creates 400 small files in its own directory and keeps them open (dentries, inodes,
  `struct file`s, pinned while the descriptors are held — `drop_caches` cannot shed them, which is why the mix's own slab
  churn leaves no residue, `09`), starts 4 idle threads (16 KiB kernel stacks), then sleeps for a lifetime drawn
  uniformly from 1–5 h and exits, unlinking its files. The population reaches ≈ 180 residents after 5 h (≈ 180 MiB of
  page tables, ≈ 100 MiB of unreclaimable slab, ≈ 11 MiB of stacks) and then turns over at 60 arrivals and 60 exits per
  hour: new non-movable pages keep being allocated while old ones are freed, so the blocks claimed at each arrival
  keep a scattering of survivors — the long-uptime pattern. Sized for roughly 1 % of blocks per hour on the control;
  the measured rate is in §3.2. Applied identically to both arms (same binary, same schedule, same seeds-free uniform
  lifetimes).
* **The sampler** (every 900 s, into `age/sample-NNN.txt`): the per-region taint of `region_taint.py` (page_owner and
  kpageflags content views); a 128 × 2 MiB `MADV_HUGEPAGE` probe (`thp_probe.py 0.25`) with the `thp_fault_alloc` /
  `thp_fault_fallback` counters read before and after it, so that the mix's own fallback share over the interval is
  computed with the probe's faults excluded; `/proc/pagetypeinfo` (free order-9 and order-10 buddies per migratetype);
  `blockscan.py` (pageblocks holding any non-movable page by kpageflags: the count Rik's numbers are stated in);
  `compact_stall` / `compact_success` / `compact_fail`, direct and kswapd reclaim, allocation stalls; `kswapd0` and
  `kcompactd0` CPU time from `/proc/<pid>/schedstat`; the steer counters (fresh claims, forced claims, breaches, watermark
  passes); `PageTables`, `SUnreclaim`, `KernelStack`; PSI; the number of live residents; the guest's load average.
* **End of phase A**: a snapshot `pA-aged-live` with the residents still alive (the long-uptime state under load), then
  the residents are killed and the usual `pA-aged` snapshot, storm, phases and probes follow.

### 2.2 The batch

`host/thp24_plan.sh`: a 20-minute smoke of the new suite on the production-form kernel (7 min of churn, a resident every
20 s with 1–3 min lives, phases at scale 0.1) with an automatic check of the sampler's new sections, then the pair
`steer4agecaplongcreep60` (control) and `steer10agecaprsv32wmstrictlongcreep60` (production form) launched 20 s apart
by `host/thp24_batch.sh` (the host rule: running + 2 ≤ 8 small-guest equivalents, re-checked every 10 min; `MAXT`
91 800 s). The host record per run (`host-start.txt` / `host-end.txt`) and a line every 15 min in
`results/logs/thp24-host.log` (load, free memory, guests) are the context for the cost figures; both guests saw the
same host at every instant, which is what a same-batch comparison needs.

### 2.3 Reading the tables

`thp24_table.py --series` prints one row per hour (the sample nearest each hour mark; interval quantities are over the
hour before it); `--cost` the daemons' and the requesters' cost per hour; `--csv` every 15-min sample. "THP fallback,
mix" is Δ`thp_fault_fallback` / Δ(`thp_fault_alloc` + `thp_fault_fallback`) between the end of one sample's probe and
the start of the next's — the mix's own `MADV_HUGEPAGE` rounds, ≈ 1.9 M attempts per hour. "Probe" is the sampler's own
128 faults: THP success = `AnonHugePages` of the mapping / 256 MiB, and the fault latency percentiles. Three block
counts: page_owner (allocated non-movable pages, migrated records excluded — the one to use), kpageflags
(`blockscan.py`: any page that is neither free nor LRU/anon/mapped — includes pcp-held and in-flight pages),
content (`region_taint.py`'s per-region view, the same flags with a different movable mask — over-counts further).

## 3. Results

Both guests ran the full 24 h of churn and every phase after it (`DONE` in both run directories; 96 samples each; 1 439
residents spawned in each, 178 / 187 alive at the end of the churn; the host carried 2–8 guests and a load average of 15–65
over the day, the same for both at every instant: `results/logs/thp24-host.log`). The only `dmesg` entries are the memcg's
own OOM kills inside the capped page-cache phase 4, as in every 3 h run. All hourly tables are in `24-thp-decay-tables.md`
(T1 the THP rate and the pollution, T2 the cost, T3 the creep, T4–T6 the end-of-run containment).

### 3.1 Summary

| | control (`steer4`) | production form (`steer10` r = 32, wm 32, strict) |
|---|---|---|
| THP fault fallback share of the mix, per hour, h 1–12 → h 13–24 (T1) | 0.077 % → 0.074 % (per-hour range 0.06–0.09 %) | 0.085 % → 0.092 % (0.05–0.13 %) |
| … whole churn (33.3 k / 44.4 M and 39.6 k / 44.3 M faults) | 0.075 % | 0.089 % |
| … the 3 h production mix without the creep (`14` §3.2, `steer4agecap` / `steer10…strict` runs) | 0.05–0.06 % | 0.04–0.05 % |
| THP probe (128 × 2 MiB every 15 min): mean success; samples below 100 % | 97.2 %; 11 of 96, all after h 6.8 (65–97 %, five at 65 %) | 98.9 %; 2 of 96 (94 % at h 9.3; **0 %** at h 16.4: all 129 faults refused, `thp_fault_alloc` Δ 0) |
| pageblocks with a non-movable page by page_owner: start → plateau (of 4 096) | 206 → 374–393 (9.1–9.6 %) from h 6 on; 380 reached at h 8.9 | 214 → 377–391 (9.2–9.5 %) from h 6 on; 380 reached at h 7.6 |
| … rate in the first hours, blocks/h (h 0–1, 1–2, 2–3, 3–4, 4–5, 5–6, 6–7) | 52, 46, 40, 23, 7, 2, 0 | 48, 43, 39, 18, 13, 3, 0 |
| … by kpageflags (`blockscan.py`, Rik's unit), median over the run | 1 095 (27 %) | 845 (21 %) |
| fresh regions opened (`claim_fresh`, all forced) and when | 1 → 8 within the first 1.5 h (3 at h 0.26, 5 at h 0.77, 7 at h 1.27, 8 at h 1.53), none after | **0 for 12.9 h, then 1** (h 12.88, region 7, `fresh_reserve_ok`); none after |
| regions tainted by page_owner, after the churn → end of run (of 8) | 6 → 6 | 2 → 3 (3, 7, 8; region 7 by label from h 12.9, by content once the storm packed 175 Reclaimable blocks into it) |
| **clean regions by page_owner at the end (headline capability)** | **2 of 8** (1, 2) | **5 of 8** (1, 2, 4, 5, 6) |
| breaches ; walk misses ; strict refusals | — ; 0 ; — | 0 ; 0 ; 3.93 G |
| kcompactd CPU per hour, h 1–12 → h 14–23 (total) | 1.0 → 0.6 s (18 s) | 70 → 55 s (1 480 s = 1.7 % of one CPU) |
| watermark passes: blocks produced per hour in tainted / clean regions, h 1–12 → h 14–23 | — | 2.5 k / 36 k → 13.3 k / 30 k |
| direct compaction stalls per hour (success), h 1–12 → h 14–23 | 25.9 k (76.8 %) → 29.7 k (75.6 %) | 17.0 k (60.9 %) → 28.0 k (50.2 %) |
| direct reclaim, pages scanned per hour, h 1–12 → h 14–23 (run total) | 0.74 M → 0.93 M (22 M) | 1.67 M → 5.44 M (84 M) |
| allocation stalls, run total ; kswapd CPU, churn | 88 k ; 30 s | 248 k ; 60 s |
| `mm_page_alloc_extfrag` events, whole run | 9 773 | 567 |

### 3.2 The THP rate: flat on both arms

The mix's own `MADV_HUGEPAGE` rounds — 1.4–2.1 M THP faults per hour on each arm — fell back on 0.06–0.09 % of their
faults on the control in every hour of the 24 and on 0.05–0.13 % on the production form. Neither series has a trend: the
control's first 12 hours average 0.077 %, its last 12 hours 0.074 %; the production form's 0.085 % and 0.092 %. Both are a
little above their 3 h value (0.05 %) from the first hour on, which is the creep's standing memory (≈ 200 MiB of page
tables, 75 MiB of slab, 20–30 MiB of stacks) rather than ageing. The fault-latency median halves at h 12 on both arms
(113 → 62 µs), together with a rise of the mix's faults per hour from 1.6 M to 2.1 M — a property of the mix, identical on
both arms, not of either allocator.

The point probe tells the same story with one nuance. On the production form it faulted all 128 regions as THPs in 94 of
96 samples; on the control in 85 of 96. The control's eleven misses all lie after hour 6.8 — at 65 % (84 of 129 regions)
five times, otherwise 78–97 %, with fault p99 of 2–10 ms — and seven of them fall on samples with ≤ 4 free order-9 buddies
in the zone; but an empty order-9 pool is the control's normal state (56 of 96 samples have ≤ 2 free Movable order-9
buddies, the median over the samples that probed 100 % is 1), so the sampled supply does not explain which samples
missed. The production form's one hard miss is of a different kind: at h 16.4 the probe got 0 THPs with 2.6 GiB free —
`thp_fault_fallback` rose by exactly the probe's 129 faults, `thp_fault_alloc` by none, the whole probe took 88 ms — the
strict refusal turning a burst of movable order-9 requests away from reserve blocks while kcompactd had not yet refilled
the pool (free Movable order-9 buddies: 2). That is the requester-side cost of `11` §3.2 caught in the act; over the hour
it is invisible in the mix's share (0.10 %).

### 3.3 Block-level pollution saturates — identically on both arms

The creep did what it was sized for in its first three hours: 40–52 new polluted pageblocks per hour on the control
(1.0–1.3 % of blocks per hour), 39–48 on the production form. Then the rate fell with the resident population's approach
to its plateau (≈ 180 residents from h 5: T3) and reached zero at h 6–7. From hour 6 to hour 24 the page_owner count
stayed in 374–393 on the control and 377–391 on the production form — **9.5 % of the blocks on both**, with 60 arrivals
and 60 exits per hour of residents whose page tables and slab are allocated and freed the whole time. Turnover added no
blocks: the end-of-churn pair of snapshots shows why. Killing the 178 live residents on the control removed 82 k
non-movable pages (152 k → 70 k) but freed only 10 of 390 polluted blocks (`pA-aged-live` → `pA-aged`: 390 → 380); on the
production form 157 k → 71 k pages and 419 → 411 blocks. The residents lived, almost to the last block, inside blocks
that held other non-movable content as well. Each arrival's PTE pages and slab objects were placed by the steered
fallback pick (patches 1–3, present in both arms) into blocks and regions already tainted; the exact index (patch 4) found
them without a miss (`walk_miss` 0 on both). At pageblock granularity the two arms are the same allocator, and the
pollution they produce is the inverted density invariant of `03` §1 holding at block level: the number of polluted blocks
tracks the live non-movable volume (≈ 180 residents × ≈ 1 MiB of page tables and slab ≈ 180 blocks over the mix's own
≈ 210), not the number of allocations that have ever happened.

Rik's decay (74 % → 42 %) was measured on a kernel without any of this, at 5–7 % of blocks polluted; here both arms sit at
9.5 % for 18 hours with the THP rate flat. What a 2 MiB fault needs is one wholly free or compactable block among 4 096,
and with 90 % of the blocks clean on either arm the supply is set by compaction, not by the pollution — the control
succeeds 76 % of its 650 k direct compactions, hour after hour, at a rising cost (§3.5) but with no loss of THPs. The
question the brief asked — at what block-pollution level does the control's THP rate start to fall — has no answer
inside this run, because with steering the pollution does not reach the level.

### 3.4 Region-level containment separates in the first hour

Where the two arms differ is the unit the theorem is stated in. The control opened regions as the creep's volume grew: 3
fresh claims in the first 15 min, 8 by h 1.5, every one forced (no tainted region had a claimable whole free block at the
instant of the claim), after which 6 of 8 regions held non-movable pages by page_owner for the remaining 22.5 h —
228 blocks in region 8, 102 in region 7, 27 / 11 / 6 / 6 in regions 4, 5, 6, 3 at the end of the churn (T6). The
production form opened none for 12.9 h: the creep's whole plateau was packed into region 8 (386 of its 512 blocks
labelled non-movable at the end of the churn, 483 by the kernel's own count) and the boot-tainted region 3. At h 12.88 a
non-movable claim found no claimable whole block in a tainted region — region 8 was full to the reserve — and opened
region 7 (`claim_fresh_forced` 0 → 1, `fresh_reserve_ok` 1, no walk miss): the volume term of the bound, ⌈peak/r⌉, taking
one more unit as the live non-movable volume passed one region's claimable capacity. Nothing else happened for the next
11 h; the end-of-run storm then packed 175 Reclaimable blocks into the already-opened region 7 instead of opening
another. End state: 3 regions tainted (boot 2 by page_owner + 1 forced), 5 of 8 clean by page_owner against the control's
2 — the same 5 regions as the 3 h runs (`14` §3.2), after 24 h and 1 439 residents. Zero breaches, zero misses: both
error terms of the bound are zero, as the strict rules say they must be.

### 3.5 Cost: a step function of the tainted-region count, not of time

The production form's kcompactd ran 65–81 s per hour for the first 12 hours (T2) — the 3 h runs' 52–67 s per hour
(`steer10…strict/run2–5, 21, 23`: 156–201 s per 3 h) — and 37–58 s per hour afterwards: the daemon's cost did not grow
with time. What changed at h 13 is where it worked and what the requesters paid. With a third tainted region the
watermark keeps 96 rather than 64 wholly free blocks, and the passes that produce them moved from the clean regions to
the tainted ones (blocks produced per hour in tainted regions 2.5 k → 13.3 k, in clean regions 36 k → 30 k). On the
requester side, direct reclaim went from 1.7 M to 5.4 M pages scanned per hour (3.3×), kswapd from 1.1 to 4.1 s per
hour, direct compaction stalls from 17 k to 28 k per hour with the success rate falling from 61 % to 50 %, and
allocation stalls accordingly (248 k over the run against the control's 88 k). Each of these series is flat within
h 1–12 and flat again within h 14–24: the production form's cost is a function of how many regions are tainted (the
strict refusal refuses more often when more blocks are reserved), it stepped once when the bound's volume term did, and
it did not creep.

The control's cost is the opposite shape: no daemon (kcompactd 18 s in 24 h), and a direct-compaction bill that grew
slowly and steadily — 22 k stalls in hour 1, 29–32 k per hour in hours 14–24 (+15 % over the day at a constant 76 %
success), direct reclaim 0.74 → 0.93 M pages per hour. The requesters compact more as the day goes on and get the same
THP rate for it. Over the whole run the production form's requesters still paid more than the control's (direct reclaim
3.8×, allocation stalls 2.8×, direct compaction success 55 % vs 76 %), and its daemon 80× — the price of the 5 clean
regions.

## 4. Reading

1. **The THP rate did not decay on either arm within 24 h**, and the two curves did not separate: the mix's fallback share
   was 0.06–0.09 % on the control and 0.05–0.13 % on the production form in every hour. The expectation that the
   production form keeps a THP rate flat where the control's decays is **not supported at this horizon** — not because
   the production form failed, but because the control did not decay. Any claim of that form in the study's summaries
   should be read as Rik's base-vs-patched result, not ours.
2. **Pageblock pollution is the same on both arms (9.5 %) and saturates with the live non-movable volume.** Steering with
   the exact index (patches 1–4, the control) already packs non-movable pages densely at block granularity; the production
   form's extra rules — the reserve, the strict refusal, the watermark — act at region granularity and change nothing a
   2 MiB fault can see. This is the block-level instance of the density invariant the bound is built on (`03`), and it is
   what Johannes's objection to convert-any-block predicted would be missing without a rule: here the rule is the steered
   pick itself.
3. **The region-level containment separated in the first hour and held for 23 more**: 8 forced opens and 6 of 8 regions
   tainted on the control by h 1.5; 1 forced open at h 12.9 and 3 of 8 on the production form, with 5 clean regions at
   the end — the headline capability, at the same value as after 3 h. The one open is the bound's volume term doing its
   job (region 8 full to the reserve), with both error terms zero.
4. **The production form's kcompactd cost stayed constant per hour** (70 s/h, then 55 s/h after the third region was
   tainted; 1.7 % of one CPU over the day). Its requester-side cost — direct reclaim, allocation stalls, refused THP
   bursts — is also flat in time but **steps with the tainted-region count** (×3.3 direct reclaim when 2 → 3). The
   control's direct-compaction cost grows slowly with time (+15 % stalls per hour over the day) at a constant success
   rate.
5. **The point probe shows the control's THP service degrading intermittently after h 7** (11 of 96 samples below 100 %,
   down to 65 %) where the production form's did not (2 of 96) — the expected shape, but at a sample count that does not
   separate the arms with confidence; the one 0 % sample on the production form is the strict refusal itself.
6. **For the mechanism's case this means**: the THP-rate argument for the production form over a steered control cannot
   be made from a 24 h run of this mix at 8 GiB; the argument is the region count and the clean-region census, which is
   what `AGENTS.md` makes the headline. Whether an *unsteered* allocator's block pollution grows without bound under the
   same creep — Rik's comparison — is a run of `base` with the same tokens, not done here (§5).

## 5. Limitations

* One run per arm; the two guests shared one host batch (same start minute, same host load at every instant: the cost
  figures are comparable with each other and with nothing outside the batch).
* The creep is synthetic: 60 residents per hour with uniform 1–5 h lifetimes is one long-uptime pattern; a population
  whose volume keeps growing (lifetimes of days, or a rising arrival rate) would keep the pollution rising on both arms
  and might reach the level at which the control's THP rate falls. The run answers "does turnover at a steady volume age
  the layout", and the answer for a steered allocator is no.
* The control is `steer4` (steering + exact index), the study's standing control, not an unpatched kernel: the
  comparison that produced Rik's 42 % (base vs patched) is not in this note.
* The THP probe is 128 faults every 15 min at whatever phase of the mix the sample lands on; the arms' samples are not
  phase-aligned. Its misses are reported as counts, not as a rate difference.
* page_owner counts exclude migrated records (`po_migrated_nm_pages` 0 on the control, 122–290 on the production form);
  the kpageflags count includes pcp-held and in-flight pages and is noisy (± 400 blocks between samples); the content view
  over-counts further (T1).
* 8 GiB guest, 4 KiB pages, pageblock order 9, 8 regions of which 3 are `ZONE_DMA`; the 64 GiB scaling of `22` was not
  repeated for 24 h.

## 6. Reproduce

```
cd experiments/quick-suite
./host/thp24_plan.sh                      # smoke, then the 24 h pair (waits for room on the host)
python3 -I host/thp24_table.py results steer4agecaplongcreep60 steer10agecaprsv32wmstrictlongcreep60 [--cost|--csv|--creep]
python3 -I host/wm_table.py results steer4agecaplongcreep60 steer10agecaprsv32wmstrictlongcreep60       # the usual containment table
python3 -I host/probe1g_table.py results 'longcreep' --md                                                # clean regions by page_owner
```
