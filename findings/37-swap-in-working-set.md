# 37 — Swap-in cost on a resident working set: what the contract's reclaim costs when swapped pages are needed again

Date: 2026-12-11. Four host batches, each one pair of 64 GiB / 16 vCPU guests launched 20 s apart: production form v2 (kernel
`steer19` = patches 1–12 + 15 + 19, tokens `rsv32 wm strict acct`) against Rik van Riel's GigaBlocks tree (kernel `giga`), both
with a 16 GiB swap file and default `vm.swappiness`. Tables: `37-swap-in-working-set-tables.md` (`host/swap36_tables.sh`). Guest
suite `guest/suite_swap36.sh` (= `suite_swap35.sh` + token `wset`), working set `guest/wset36.c`, plan `host/swap36_plan.sh`,
readers `host/wset36_table.py`, `host/wset36_phase4.py`, `host/swap35_table.py`. The scripts carry `36` in their names: the number
was taken by another finding while the runs were out. Closes `35` §6 item 1; restates `35` §4.2 and §4.4.

## 1. The question

The study's object is a bounded anti-fragmentation mechanism for the page allocator (`AGENTS.md`): a contract between the
allocator and the placement policy, and the proved bound tainted ≤ boot + ⌈peak/r⌉ + misses + breaches, measured at the 1 GiB
region. The contract's movable side is a strict refusal and a watermark that does not count the reserve; a refused request goes to
reclaim. `35` found that with swap v2 reclaims more than Rik's tree where memory is full, but the mix's anonymous memory was
short-lived: `pswpin` was 0 and only writes were paid. The question the swap runs were meant to answer — does the extra reclaim
lower performance through swapping — needs memory that is touched again after it was swapped. This finding adds it:

1. Does v2 swap in more than Rik's tree, and by how much?
2. What does that do to the working set's touch rate and latency, and to the rest of the churn?

Lineage: the freelist hygiene and `defrag_mode` are Johannes Weiner's; the region as the unit, fill-tainted-first, evacuation and
the tree compared against are Rik van Riel's; the inverted density invariant and the result that some migration per update is
unavoidable are Farach-Colton's; this study adds the contract and its proof. What is priced here is the contract's movable side,
where it can hurt most.

## 2. Setup

The base is the memory-full pilot of `35` (anon stressor rounds of 40–70 % of RAM, a 3/8-of-RAM file read in a loop, compile,
fork and file-tree loops, 1500 s), unchanged. Added: one process (`wset36.c`) that holds **25 % of RAM (16 GiB) as 4 KiB anonymous
pages** from before the churn to the end of phase 4, and touches it on a fixed schedule. Peak anonymous demand is therefore 95 % of
RAM next to the 24 GiB file: dropping page cache is not enough, reclaim must swap.

How the touch pattern was chosen:

- **Hot part, 20 % of the set (3.2 GiB)**: touched at uniformly random pages, 41 k touches/s, so a hot page is touched every 20 s
  on average. This is the part reclaim should leave alone.
- **Cold part, 80 % (12.8 GiB)**: every page exactly once per **300 s**, in an order with no locality (index · stride mod n). A
  page sits untouched for a whole period — long enough to reach the oldest generation when memory is full — and swap readahead
  cannot bring its neighbours in for free. It is the worst case for swap-in cost per touch. 10.9 k touches/s.
- A touch reads and increments a counter in the page, so a page swapped in is dirty and must be written again if reclaimed again.
- The schedule is open-loop: touches are due per 1 ms tick on 2 hot and 4 cold threads; a thread more than 1 s behind drops its
  backlog and counts the touches as **missed**. Work rate = touches done; latency = duration of one touch, in a log histogram.

| batch | variant | runs | UTC |
|---|---|---|---|
| W36a | base | `steer19pilotcaprsv32wmstrictacctswapwset-64g/run1`, `gigapilotcapswapwset-64g/run1` | 18:15 → 19:15 |
| W36b | base, second pair | `…wset-64g/run2` | 19:16 → 20:17 |
| W36m | anon rounds lowered by 15 points (25–55 %; peak anonymous demand 80 %) — token `wsetm` | `…wsetm-64g/run1` | 20:18 → 21:17 |
| W36f | cold period 100 s instead of 300 s (three times the cold touch rate) — token `wsetf` | `…wsetf-64g/run1` | 21:18 → 22:20 |

An 8 GiB smoke run (`steer19pilotcaprsv32wmstrictacctswapwset-8g/run9`, lowered rounds) swapped at most 5 % of the set; that is why
the base keeps the pilot's rounds. 64 GiB as in `35`. No OOM kill in any run.

## 3. Results

Churn (p0-boot → pA-aged; working-set window churn_start → churn_end), v2 / Rik's tree.

### 3.1 Swap-in and the working set

| | W36a | W36b | W36f (100 s) | W36m (80 %) |
|---|---|---|---|---|
| **`pswpin`** = `workingset_refault_anon` (M) | 6.17 / 3.39 | 6.48 / 3.27 | 8.58 / 4.02 | 0 / 0 |
| `workingset_restore_anon` (M) | 2.38 / 1.82 | 2.20 / 1.25 | 3.91 / 1.93 | 0 / 0 |
| `pgmajfault` (M) | 5.76 / 3.35 | 6.23 / 1.95 | 7.90 / 3.17 | 0.005 / 0.005 |
| working set's major faults (M) | 4.90 / 3.26 | 5.96 / 1.59 | 7.45 / 2.76 | 0 / 0 |
| working set swapped out, MiB: peak ; at churn end | 10,720 ; 2,127 / 10,405 ; 947 | 10,682 ; 1,740 / 5,753 ; 142 | 8,134 ; 1 / 7,699 ; 0 | 0 / 0 |
| `pgsteal_anon` (M) | 24.3 / 77.4 | 68.1 / 81.2 | 60.8 / 68.4 | 65.3 / 68.7 |
| `pswpout` (M) | 44.4 / 113.3 | 108.1 / 111.2 | 98.2 / 99.8 | 117.0 / 118.8 |
| **cold touches done / missed (M)** | 12.09 / 4.66 — 13.32 / 3.22 | 13.43 / 2.99 — 14.96 / 1.46 | 41.98 / 7.61 — 46.36 / 3.23 | 16.64 / 0 — 16.75 / 0 |
| cold touches missed, share of due | 28 % / 19 % | 18 % / 9 % | 15 % / 7 % | 0 / 0 |
| **cold latency p50 / p99 / p99.9** | 1.5 µs / 6.3 ms / 18.9 ms — 1.3 µs / 4.2 ms / 18.9 ms | 1.8 µs / 4.7 ms / 16.8 ms — 1.3 µs / 1.0 ms / 11.5 ms | 1.2 µs / 0.49 ms / 7.9 ms — 1.2 µs / 0.10 ms / 4.2 ms | 1.3 / 3.1 / 10.2 µs on both |
| cold latency max (s) | 1.08 / 1.51 | 1.13 / 0.81 | 1.15 / 1.10 | 0.009 / 0.009 |
| cold touches over 100 µs | 9.4 % / 6.7 % | 9.8 % / 3.2 % | 2.9 % / 1.0 % | 0.003 % / 0.005 % |
| time spent in cold touches (s, of 4 threads × churn) | 3,303 / 2,251 | 2,510 / 1,243 | 2,054 / 957 | 24 / 25 |
| hot touches done / missed (M) | 60.3 / 2.48 — 56.9 / 5.05 | 59.3 / 2.27 — 61.3 / 0.32 | 58.2 / 3.76 — 59.8 / 2.16 | 62.4 / 0 — 62.8 / 0 |
| hot latency p99 / p99.9 (µs) | 3.1 / 90 — 5.6 / 590 | 4.6 / 246 — 2.8 / 14 | 8.2 / 852 — 5.1 / 295 | 2.6 / 9.2 on both |

- **v2 swaps in about twice as much** wherever the working set is swapped at all: `pswpin` ×1.82, ×1.98, ×2.13 in the three pairs
  at 95 % peak demand. The working set's own major faults are ×1.5, ×3.7, ×2.7.
- **The working set pays for it**: it misses 1.4–2.4 times as many cold touches (28 / 18 / 15 % of the touches due against
  19 / 9 / 7 %), spends 1.5–2.1 times as long inside cold touches, and its cold p99 is 1.5–5 times higher (6.3 / 4.7 / 0.49 ms
  against 4.2 / 1.0 / 0.10 ms). The median touch is unchanged (a resident page). The hot part is hit in both directions
  (W36a: Rik's tree misses more; W36b, W36f: v2 does).
- **v2 does not reclaim more anonymous pages here** — `pgsteal_anon` is lower on v2 in every pair. What it takes hits the resident
  set more often; the totals are dominated by the stressor's own page-out on both kernels (§4.1). Why the resident set is hit
  harder is not established (§5).
- **At 80 % peak demand nothing is swapped in on either kernel**: the working set is never touched by reclaim, its rate and latency
  are identical, 0 touches missed.

### 3.2 The rest of the churn

| | W36a | W36b | W36f | W36m |
|---|---|---|---|---|
| compiles | **12,866** / 25,060 | 24,272 / 24,156 | 22,833 / 24,149 | 25,549 / 25,482 |
| cache passes | **104** / 266 | 300 / 275 | 293 / 284 | 351 / 334 |
| tree cycles | **25** / 33 | 40 / 38 | 37 / 39 | 57 / 60 |
| anon stressor bogo-ops (M) | **254** / 671 | 690 / 693 | 689 / 692 | 907 / 915 |
| `pgsteal_file` (M) | 266 / 690 | 722 / 833 | 805 / 890 | 698 / 567 |
| `pgsteal_kswapd` / `pgsteal_direct` (M) | 199 / 91 — 746 / 21 | 744 / 45 — 881 / 33 | 818 / 48 — 926 / 33 | 742 / 21 — 617 / 18 |
| allocation stalls, movable (k) | **897** / 115 | 228 / 162 | 275 / 160 | 94 / 70 |
| kswapd CPU s | 52.7 / 196.1 | 170.8 / 216.3 | 203.7 / 243.8 | 114.0 / 137.4 |
| kcompactd CPU s | 51.1 / 43.1 | 31.5 / 55.6 | 40.1 / 57.9 | 21.5 / 41.6 |
| THP fault fallback share | **10.7 %** / 1.3 % | 0.87 % / 1.30 % | 0.91 % / 1.61 % | 0.55 % / 0.80 % |
| PSI memory some / full (s) | 198 / 156 — 128 / 89 | 88 / 67 — 98 / 75 | 131 / 102 — 93 / 75 | 20 / 19 — 29 / 28 |
| v2 `mov_refused_strict` (M) ; `mov_walk_miss` ; `mov_walk_steps` | 30.8 ; **11.5 M** ; **47.1 G** | 26.0 ; 0 ; 0.6 M | 31.1 ; 0 ; 4.9 M | 14.6 ; 0 ; 9 k |
| THP probe p99 at end (µs) | 1,156 / 97 | 1,207 / 102 | 1,261 / 101 | 1,254 / 91 |

- **In two of the three pairs at 95 % the other work is equal** (compiles +0.5 %, −5.4 %; cache passes +9 %, +3 %; stressor
  ±0.5 %), as in `35`. The cost of v2's extra swap-in lands on the working set, not on the rest.
- **In one pair (W36a) v2 collapsed**: the churn's work is half of Rik's tree (compiles 0.51, cache passes 0.39, stressor 0.38),
  movable allocation stalls are 7.8 times as many, direct reclaim takes 31 % of the pages (3 % on Rik's tree), THP fallback is
  10.7 %. The allocator-side counters name the state: 11.5 M movable requests walked the whole region index (4,096 steps each,
  47 billion steps) and found no eligible block — 0 such walks in W36b, W36f, W36m and in the pilots of `35`. The working set was
  swapped from the first 90 s (4.5 GiB with 12 GiB free at the sample). One of three runs at this pressure; it did not repeat in
  W36b with the same configuration. It is a failure mode of the movable side under near-full anonymous demand, not noise in the
  counters, and it is the most important open item (§5).
- At 80 % peak demand there is no difference to report.
- New in all four pairs, including W36m where nothing was swapped: the **THP probe p99 at the end is 1.2 ms on v2 against 0.1 ms**
  on Rik's tree (0.13 / 0.11 ms in `35`). The probe runs after the working set has exited. Not explained (§5).

### 3.3 Containment

| | W36a | W36b | W36f | W36m |
|---|---|---|---|---|
| regions opened beyond boot (run) | 3 / 60 | 1 / 55 | 1 / 57 | 1 / 49 |
| `claim_fresh` (forced), end | 5 (5) | 3 (3) | 3 (3) | 3 (3) |
| **clean regions by page_owner, of 64** | **58** / 7 | **59** / 8 | **59** / 11 | **59** / 20 |
| regions opened by a miss ; `mov_breach` (v2) | 0 ; 0 | 0 ; 0 | 0 ; 0 | 0 ; 0 |
| refused non-movable attempts (v2: `walk_miss` ; `fresh_reserve_miss` = `nm_refused_strict`) | 8 ; 0 | 0 ; 6 | 0 ; 76,372 | 0 ; 0 |
| Rik's tree: partial-scan budget hits ; breach proxy at end | 801 ; 0 | 810 ; 6 | 803 ; 1 | 532 ; 1 |

The bound holds on v2 in every run, by enforcement: every fresh claim is a forced one, and the attempts that would have opened a
clean region without r free blocks were refused (patch 12's rule; the counters record the attempts, none produced a placement).
With a 16 GiB resident set and 95 % anonymous demand **Rik's tree keeps 7–11 of 64 regions clean (28–44 in `35` without the
working set); v2 keeps 58–59**. This is the largest containment gap of the study at 64 GiB, measured in the same runs as the cost.
For capability only: the swapless and `35` runs of v2 kept 59–60.

## 4. The two open readings of `35`

### 4.1 Why reclaim took no anonymous pages with zswap (`35` §4.2) — restated, mechanism identified from the code

`stress-ng --vm` pages its own memory out with `madvise(MADV_PAGEOUT)` (`35` §3). With a swap file the write is asynchronous:
`reclaim_folio_list()` puts the folio back on the LRU under writeback (oldest generation), and whichever reclaimer scans it next
frees it — that is counted as `pgscan_anon` / `pgsteal_anon`. With zswap the store is synchronous, the folio is freed inside the
`madvise` call and never reaches the reclaim counters. So `pgsteal_anon` of 0 with zswap does not mean reclaim spared anonymous
memory, and **the `pgsteal_anon` of `35`'s swap-file pilots is largely reclaim finishing the stressor's own page-out**. `35`'s
"+18 % / +36 % anonymous pages reclaimed" therefore overstates what v2 took on its own initiative; with a resident set in the mix
(this finding) `pgsteal_anon` is lower on v2 and the damage shows in `pswpin` instead. Read from `mm/vmscan.c`, consistent with
every run; not confirmed by a dedicated run (a zswap pair with the working set would do it).

### 4.2 Phase 4's swap-in inside the 3 GiB memcg (`35` §4.4) — not specific to v2

Sixteen runs now (tables, last section and each batch). The anonymous share of what the cgroup's limit reclaim takes is either
5–9 % or 20–41 %, on both kernels: v2 6, 6, 41, 36 % in `35` and 21, 27, 7, 9 % here; Rik's tree 6, 6, 7, 27 % and 31, 9, 20,
5 %. The pages swapped in are 0.2–0.9 M in fourteen runs and 1.4 M and 2.6 M in the two v2 runs `35` flagged, so those two remain
the largest, but the state they are in (a high anonymous share) occurs on Rik's tree in four of eight runs as well. fio's read rate
is 104–109 k IOPS in all fourteen pilot runs; the aged pair of `35` is 96.1 k against 100.4 k (−4 %). The refusals do not act in
limit reclaim. This reads as a two-state anon/file balance of the cgroup's own LRU rather than a cost of the contract; the size of
the swap-in in the high state on v2 (two runs) is not explained.

## 5. Answer and what is open

**Does v2 swap in more than Rik's tree?** Yes: about twice as much (×1.8, ×2.0, ×2.1) whenever a resident working set is under
swap pressure — peak anonymous demand 95 % of RAM. **What does it do to the working set?** It misses 1.4–2.4 times as many of its
cold touches, spends 1.5–2.1 times as long in them and has a 1.5–5 times higher p99; the median is unchanged. **The rest of the
workload** is unaffected in two of three pairs and halved in one, where the movable side ran out of eligible blocks. At 80 % peak
demand the working set is not swapped and nothing differs. In the same runs v2 keeps 58–59 of 64 regions clean against 7–20.

So the contract's reclaim cost is real once swapped anonymous memory is needed again, it is confined to the regime where
anonymous demand alone nearly fills the zone, and it buys the bound in exactly the regime where the comparison tree loses it.

Open:

1. **The W36a collapse**: 11.5 M whole-index walks that find nothing, direct reclaim in place of kswapd, half the throughput. One
   of three runs. Needs: repeats to get its frequency, the state that triggers it (per-region free counts when the walk misses),
   and a fix candidate — a cached "no eligible block" verdict so that a refused request does not pay 4,096 steps, and waking
   kswapd for the reserve-excluded watermark before the walk can miss.
2. **Why v2's reclaim hits the resident set harder** with fewer anonymous pages reclaimed in total: where the working set's pages
   sit (tainted or clean regions) when they are taken, and who takes them (kswapd or direct reclaim after a refusal).
3. **THP probe p99 of 1.2 ms on v2 at the end** of all four pairs, 0.1 ms on Rik's tree and in `35`.
4. Sample size: two base pairs, one pair per variant, one host, 64 GiB; a synthetic working set (uniform hot part, strictly
   periodic cold part), not a key-value store.
5. The zswap reading (§4.1) is from the code; a zswap pair with the working set would confirm it.

Raw traces over 5 MiB are not committed: the four `extfrag.raw.gz` of the `giga…wset*` runs and eight `probe/p5-before.p1g.*.trace`
files of the `steer19…wset*` runs are in `.gitignore` and copied to `/raid/ziy/mm-specs-raw-traces/37/` on the host.
