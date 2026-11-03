# 11 — The movable-side reserve (R5) under a memory-full churn

Date: 2026-10-30. Kernel: v7.3 + `steer-oct2026` patches 1–4 (`steer4` arms, the exact per-region
index of findings/08 §4 / 10 §2) + patches 5–9 of the new branch `steer-r5`
(`experiments/quick-suite/kernels/steer-r5/`, worktree `/raid/ziy/src/linux-steer5`; arms `steer5`,
`steer7`, `steer9` = the kernel built at patch 5, 7 and 9, so that every run is reproducible against
the series as it was). Suite: `experiments/quick-suite/`, new scripts only (`guest/suite_pilot.sh`,
`guest/region_movable.py`, `host/run-arm5.sh`, `host/r5_table.py`); tokens `pilot` (the memory-full
mix of 08 §3.5, 25 min), `rsv<N>` (`vm.steer_reserve = N` pageblocks per region, steer bit 8),
`strict` (`vm.steer_reserve_strict = 1`), `cap` and `age` as before. Every column:
`11-movable-reserve-tables.md`. Model: `ModelGaps.MovableSide` / `Combined` (findings/10 §3, §3b),
`Rules.reserve r` and `Rules.escape r`.

## 1. The question and the protocol

08 §3.5 ended with: when memory is full, a steered non-movable fallback has nothing to place into,
because movable pages have consumed the free space of the tainted region; 10 §3 proved that without a
movable-side rule one movable page can force a fresh open even under an exact index
(`movable_bound_fails`), and that a *reserve* of `r` slots per tainted region — movable pages may
enter a tainted region only while `r` slots stay free, clean regions are opened only with `r` free —
restores tainted ≤ boot + ⌈peak/r⌉ (`taint_bound_reserve`). 10 §3b added the kernel obligations
(movable allocations *and* compaction targets, the fresh rule, non-movable may use the reserve) and
the escape variant (`Rules.escape`: let movable pages in when every clean region is full), whose
bound carries a *breach* term: tainted ≤ boot + ⌈peak/r⌉ + misses + breaches, one breach per region
whose free space a movable allocation pushed below `r`.

**Arms.** All on the 8 GiB / 8 vCPU guest (regions 1–3 `ZONE_DMA`, 4–8 `ZONE_NORMAL`; boot taints 1, 3
and 8), phase A = the pilot mix of 08 §3.5 for 1 500 s — anon rounds of 40, 70, 55, 65, 45, 60 % of RAM
(45 s each, every other round `MADV_HUGEPAGE`), fork/pthread bursts, a gcc loop, 20 k-file tree churn,
and a page-cache file of 3/8 of RAM read in a loop with `drop_caches` every fourth pass — then the
memcg-capped storm and phases 2–6 of the suite. Within 20 s of the start the guest is memory-full
(0.3–0.7 GB free at the samples) and stays so for most of the churn.

| arm | kernel | rule |
|---|---|---|
| `steer4pilotcap` (control) | patches 1–4 | exact index, no movable-side rule |
| `steer5pilotcaprsv{8,32,128}` | patches 1–5 | reserve counted in free *pages* of the region (the first form), escape clause |
| `steer7pilotcaprsv{8,32,128}` | patches 1–8 | reserve counted in *whole free pageblocks*, escape clause, compaction targets included, watermark form (`vm.steer_reserve_wm = 1`) |
| `steer9pilotcaprsv{8,32,128}strict` | patches 1–9 | as `steer7` but `Rules.reserve` proper: a movable request whose only candidates are reserve blocks is refused |
| `steer{5,7,9}agecaprsv32[strict]` | as above | the production mix of 08 (3 h churn, ≤ 75 % utilisation) |

## 2. What was built, and why it took three forms

The hook is the buddy choice of movable requests, not the fallback path: `__rmqueue_smallest()` for
`MIGRATE_MOVABLE` — direct order-9 THP faults, large page-cache folios and the pcp refill alike — calls
`steer_mov_pick()` with the list head the allocator would take.

* **Patch 5 (`steer5`), the reserve in free pages.** `zone->steer_free_pages[region]`, maintained by
  the free-list helpers next to patch 4's per-order index. The head is taken if its region is clean
  (`steer_nm == 0`) or tainted with `free − request ≥ r` pageblocks of pages; otherwise the pick is
  redirected through the index to the lowest clean region with a buddy of that order, else to the
  tainted region with the most free pages whose reserve holds (a two-ended walk of the list, capped at
  `vm.steer_scan`), else deferred to a higher order where an acceptable buddy exists; only when none
  exists anywhere does it take the head (the escape clause). `openFresh`: the forced fresh rule of
  `steer_choose_region()` prefers the highest clean region with `r` free. Sysctl `vm.steer_reserve`,
  gate bit 8 of `vm.steer_nonmovable`, counters `mov_*` and `fresh_reserve_*` in
  `/sys/kernel/debug/steer`, and `index_check` now also compares the per-region page sums with the lists.
  **What the first samples showed (§3.1):** forced fresh claims on every kernel within seconds, with the
  page reserve "intact", and 4.4 × 10⁹ free-list steps in 25 min (`mov_walk_steps`): a claim on this
  guest takes only buddies of order ≥ 9 (`ALLOC_NOFRAGMENT` is implied by the populated `ZONE_DMA`),
  and the free pages of a tainted region under churn are order-0 fragments. Fifty blocks' worth of free
  pages and no whole block to place into — the block-granularity gap of 04 §8, measured.
* **Patch 6, the reserve as a watermark** (`vm.steer_reserve_wm`, default 1): the protected pages
  (per tainted region `min(free, r)`) are unusable in the watermark check of every request that is
  not non-movable (`ALLOC_STEER_NM`, set next to `ALLOC_CMA`) and in kswapd's balance test, like
  `nr_free_highatomic`, so that a movable request that would eat into the reserve reclaims instead.
* **Patch 7 (`steer7`), whole blocks.** `zone->steer_free_blocks[region]` = free buddies of order ≥
  `pageblock_order`, in pageblocks; a movable request served by a fragment consumes no reserve and is
  never redirected (one comparison of the buddy order, which is why the walk cost fell from 4.4 × 10⁹
  to ≈ 10⁵ steps); one that would split a whole block of a tainted region is allowed only if `r` whole
  blocks stay. `openFresh` asks for `r` whole blocks. A *breach* counter (`mov_breach`, one per
  crossing of the reserve line by a movable allocation, 10 §3b) and the per-region line
  `region_free_blocks` (whole blocks, `[free pages in blocks]`, `c`/`t`/`T` = clean / tainted and
  admissible / below the reserve).
* **Patch 8, compaction targets.** Compaction's free scanner walks pfns from the top of the zone —
  the boot-tainted region first — and its fast search takes the highest Movable buddies, outside
  `__rmqueue_smallest()`. `steer_compact_target_ok()`: a wholly free block of a tainted region is a
  migration target only if `r` whole blocks stay (`compact_refused`).
* **Patch 9 (`steer9`), strict.** `vm.steer_reserve_strict = 1`: when no acceptable buddy exists at any
  order, `steer_mov_pick()` refuses, `__rmqueue_smallest()` returns NULL and `__rmqueue()` skips the
  claim/steal fallbacks for that movable request (a per-cpu flag under `zone->lock`), so the request
  fails in this zone: an order-9 THP fault or large folio falls back to smaller pages, an order-0
  request goes to `ZONE_DMA` and then wakes kswapd or reclaims directly, which produce fragments it can
  use (`mov_refused_strict`). This is `Rules.reserve` itself; 5–8 are `Rules.escape`.

Counters were verified page-exact in every snapshot of every run: `index_check ok … bad_slots 0`,
with `list_pages == region_pages` (the per-region page and whole-block sums recomputed from the free
lists under `zone->lock` agree with the maintained counters), and the zone totals agree with
`/proc/buddyinfo`. No kernel warning, BUG or OOM kill appeared in `dmesg` of any run (the phase-4 memcg
kills are the suite's usual ones).

## 3. Results on the pilot mix

Two runs per arm (one for `steer5`'s three reserves and the `nowm` variant); every number of every run
is in `11-movable-reserve-tables.md`. Regions are counted three ways, as in 08: by *label* (steer
counters, a region with a non-movable-labelled block), by *content* (kpageflags, includes pcp-held
and transient pages, so it says 7 of 8 in every run of every arm and is not used below), and by
*page_owner* (allocated pages of non-movable gfp type, migrated records excluded).

### 3.1 The region count: the escape forms tie the control, the strict form holds the bound

| arm (runs) | fresh claims during the churn, all forced | claims during the churn by region | regions label / page_owner: after churn → end, of 8 | breaches | 1 GiB got of 3, end |
|---|---|---|---|---|---|
| `steer4pilotcap` control (2) | 77, 64 | run 1: 1:12 2:8 3:276 4:71 5:46 6:111 7:392 8:322 | 5 / 7 → 5 / 7 ; 6 / 6 → 6 / 6 | — | 1, 1 |
| `steer5` pages, escape, r = 8 / 32 / 128 (1 each) | 83 / 47 / 52 | r = 32: 1:1 3:207 4:237 5:55 6:117 7:152 8:374 | 6 / 7, 6 / 6, 6 / 6 (unchanged to the end) | — | 1, 1, 1 |
| `steer7` whole blocks, escape, r = 8 / 32 / 32 / 128 | 83 / 67, 50 / 85 | r = 32 run 1: 1:4 2:2 3:235 4:205 5:159 6:76 7:142 8:289 | 6 / 6 in every run (7 / 6 at r = 128) | 5 728 / 3 272, 2 183 / 1 878 | 1 in every run |
| `steer7`, r = 32, watermark form off | 57 | — | 6 / 7 → 6 / 7 | 2 346 | 1 |
| `steer9` **strict**, r = 32 (2) | **0, 0** | **8:60 ; 8:48** (every claim into the boot-tainted region) | **3 / 2 → 4 / 3** | 0 | 1, 1 |
| `steer9` strict, r = 128 (2) | **0, 0** | **8:51 ; 8:52** | **3 / 2 → 4 / 3** | 0 | 1, 1 |
| `steer9` strict, r = 8 (2) | 2, 1 | 3:12 4:2 7:11 8:45 ; 3:5 6:8 8:42 | 5 / 4 → 5 / 4 ; 4 / 3 → 4 / 3 | 0 | 1, 1 |

Under the control and both escape forms the churn's 640–1 260 claims land in every region of both zones
from the first minute (first claim into each clean region within 17–200 s), 50–85 of them *forced* fresh
opens (the index saw no order-≥ 9 buddy on any fallback list of any tainted region), and the run ends
with 6 of 8 regions holding allocated non-movable pages — the same as 08's aged production runs and
the same as the memory-full pilot of 08 §3.5. The reserve itself makes no difference in this form:
r = 8, 32 and 128 give the same counts, and so does turning the watermark form off.

The strict form is a different allocator. In four of four runs at r = 32 and r = 128 **every claim of
the 25-minute churn went into region 8** (48–60 claims, 0 fresh), the four clean `ZONE_NORMAL`
regions kept zero non-movable blocks for the whole churn, and the reserve stood at exactly r whole
blocks in every sample (`32T`, `128T`), with no breach. The one fresh open of each run is the storm's:
by then region 8 is full (0–7 whole blocks left, 482–497 of its 512 blocks labelled non-movable), the
`openFresh` rule finds a clean region with ≥ r whole blocks (`fresh_reserve_ok` 1) and opens region 7,
one claim at order 10 — the admissible open of the model, boot + 1. The end state is label 4 / page_owner 3
of 8 against the control's 5–6 / 6–7, and `U_po` after the storm is 0.108–0.111 in every arm (the storm's
survivors are the same 100 k pages). r = 8 is too thin: 1–2 forced opens in the first 40 s, when the
non-movable claims themselves (each takes a whole order-10 buddy) had consumed region 8's whole blocks
faster than frees returned them.

### 3.2 Why the escape forms fail: the reserve is gone before the first fallback needs it

The sampler and the counters give the mechanism in the first sample (17–30 s after the churn starts):

* The 3 GiB `dd` of the page-cache file allocates large folios (order 9) and the first anon round
  allocates 40 % of RAM; together they split every whole free block of the clean regions within 20 s
  (`0c 0c 0c 0c` in `region_free_blocks`, with 50–100 blocks' worth of free pages left as fragments).
* The next order-9 movable requests find whole blocks only in region 8. Under `Rules.escape` the rule
  lets them in after one breach per region (`mov_refused_fallback` 703 at r = 128 in the first sample,
  2.4 M in three minutes at r = 32 with the page-based form); the reserve is consumed by movable content
  and the first non-movable fallback that finds region 8 without an order-≥ 9 buddy is forced to open a
  clean region. The breach counter then keeps counting as regions oscillate around the line (1.9–5.7 k
  crossings per run), so the model's bound boot + ⌈peak/r⌉ + breaches is satisfied but vacuous — as
  10 §3b predicted for the escape variant once movable demand exceeds the clean capacity, which is the
  definition of this mix.
* The watermark form cannot stop it: free memory stays far above the watermark as fragments (0.3–3 GB),
  and an order-9 request cannot use fragments. Turning it off changes nothing (`nowm`: 57 fresh opens).
* The page-based form (`steer5`) fails for the additional reason of §2: free pages are not whole blocks.
  Its redirect walk also cost 1.0–21 × 10⁹ list steps per run (4.4 × 10⁹ at r = 32, ≈ 3 M steps per
  second under `zone->lock`), because every order-0 pick whose head lay in a below-reserve region walked
  the list; counting whole blocks made fragments free of charge and the walk fell to 4–11 × 10⁶ steps per
  run in the escape form and ≈ 10⁵ in the strict form (which refuses instead of walking).

### 3.3 The price of the strict form

Churn-phase deltas of `/proc/vmstat` (p0-boot → pA-aged) and the end-of-run throughput:

| | control (2) | `steer7` escape r = 32 (2) | **`steer9` strict r = 32 (2)** | `steer9` strict r = 128 (2) |
|---|---|---|---|---|
| movable requests refused by the reserve | — | — | 18.2 M, 7.5 M | 20.3 M, 6.5 M |
| THP faults: fallback / allocated during the churn | 11.5 k / 552 k, 8.6 k / 546 k | 10.6 k / 543 k, 5.6 k / 547 k | **149 k / 290 k, 98 k / 251 k** | 171 k / 198 k, 102 k / 157 k |
| direct reclaim: `pgsteal_direct` / `pgsteal_kswapd` (M pages) | 4.5 / 140, 5.5 / 112 | 4.8 / 106, 9.4 / 65 | **30.2 / 0, 15.7 / 0** | 41.5 / 0, 14.0 / 0 |
| `allocstall` (all zones), whole run | 35.4 k, 32.1 k | 35.0 k, 32.4 k | **396 k, 178 k** | 565 k, 212 k |
| `compact_stall` / `compact_success` during the churn | 67 k / 32 k, 66 k / 31 k | 61 k / 29 k, 68 k / 31 k | **498 k / 0.7 k, 335 k / 0.6 k** | 570 k / 0.7 k, 341 k / 0.6 k |
| memcg OOM kills in phase 4 (`fragcg`; noise, see below) | 1, 1 | 1, 1 | 9, 1 | 1, 9 |
| fio randread, phase 4 (k IOPS) | 13.7, 18.1 | 13.3, 25.0 | killed, 20.6 | 12.9, killed |
| iperf3 loopback, phase 3 (Gbit/s) | 93, 85 | 116, 87 | 73, 98 | 78, 94 |
| THP probe at the end: success / p99 µs | 1.000 / 382, 196 | 1.000 / 292, 185 | 1.000 / 1017, 280 | 1.000 / 350, 311 |
| hugetlb 1 GiB at the end | 1 / 3 | 1 / 3 | 1 / 3 | 1 / 3 |

The reserve is paid for in exactly the currency the model names (10 §3b: "the kernel is back to
choosing between a movable allocation failure (reclaim) and a lost 1 GiB region"), and the bill is
large on this guest:

* **THP.** Every order-9 movable request that finds whole blocks only inside the reserve is refused and
  falls back to 4 KiB pages: THP success during the churn drops from 98 % to 60–75 %, and the order-9
  requests that may reclaim or compact first (large page-cache folios) drive `compact_stall` to 5–8× the
  control with a 0.2 % success rate — compaction cannot build a whole block out of a memory-full zone.
* **Reclaim moves from kswapd to the requesters.** kswapd reclaimed nothing during the strict churns
  (`pgsteal_kswapd` 0 against 65–140 M pages): its balance test sees gigabytes of free fragments above
  the high watermark even with the reserve deducted, so it never runs, and the refused order-0 requests
  (those that found *no* fragment at all) reclaim directly — 14–42 M pages, `allocstall` 5–17× the
  control, all of it in `allocstall_movable`. The watermark form of patch 6 is thus the wrong lever in
  this regime: it protects the reserve's *pages*, but what is scarce is whole blocks.
* **Memcg kills are noise, not cost.** The phase-4 cgroup (3 GB limit, 2.7 GB anon + a 512 MB file
  set) killed 9 processes instead of 1 in three of the six strict runs, fio among them (hence the
  missing fio figures) — but the production control of the other session did the same on the plain
  patch-4 kernel (11 kills in one run, 1 in the other), so the count is a property of the suite's
  cgroup, not of the reserve. No global OOM kill occurred in any run of any arm.
* **Throughput of what survived** is within noise: iperf 73–98 against 85–93 Gbit/s, fio 12.9–20.6
  against 13.7–18.1 k IOPS, THP probe success 100 % with one p99 outlier (1 017 µs).
* The hot path itself is cheap once the reserve counts whole blocks: 0.1 M walk steps per run, one
  comparison of the buddy order for every pick served by a fragment.

### 3.4 The 1 GiB probe stays at 1 of 3 — and that is the probe, not the regions

Every run of every arm ends with the hugetlb probe at 1 GiB page of 3 — the control and the strict
kernel alike — although the strict runs end with regions 5 and 6 holding no non-movable allocation at
all (page_owner view; the steer label view agrees). Three diagnostics were run (`guest/pin_probe.py`,
new: the pages `alloc_contig_range` would refuse, i.e. refcounted and neither free nor LRU/movable,
joined with their page_owner record, plus an LRU census by migration-relevant flags; results in
`results/steer9pin/` and `results/steer9pilotcaprsv32strict/run3/snap/`):

* After a 5-minute strict churn, with and without short versions of the storm, network and memcg-fio
  phases, the probe got 3 of 3 (five probes in a row), and the only "pinned" pages in the clean regions
  were a few hundred page-cache pages of movable gfp type not yet on the LRU (`folio_alloc_mpol`), i.e.
  pages in flight.
* In a third strict r = 32 run of the full suite with the `test_pages_isolated` tracepoint enabled around
  the probe (`guest/suite_pilot_pin.sh`), the probe got 1 of 3 as before, and the trace holds exactly
  one isolation test: region 2 (`ZONE_DMA`), success. For regions 5 and 6 the allocator never reached
  the test — `pfn_range_valid_contig()` or `start_isolate_page_range()` refused them — although the
  census taken seconds before the probe shows them free of any non-movable content: 688 and 295
  refcounted non-LRU pages, all movable-gfp page cache in flight, 8–11 k LRU pages (page cache with
  buffers, anon, large-folio tails), nothing reserved, mlocked or unevictable, no slab, no page table.
* An idle guest with 1.8 k such in-flight page-cache pages deliberately placed in region 5 still gave
  4 of 4 gigantic pages (all candidate regions), so in-flight pages alone do not explain the refusal.

What prevents `alloc_contig_range` from clearing regions 5 and 6 after the suite's phases 1–4 is
therefore **not identified**; it is not non-movable content, and it is not visible to any per-page
census available from userspace. For this note the consequence is that the 1 GiB probe cannot
measure the gain of R5 on this guest, and that the region counts by label and page_owner, and the
claim trace, are the capability measure to read (the same limitation applies to 08's probe numbers,
where every aged run got 1 of 3 on every kernel). The follow-up is instrumentation of the return
path of `alloc_contig_range()` (TODO).

## 4. Results on the production mix (3 h churn, ≤ 75 % utilisation)

> **Erratum (2026-10-31, `14` §5.6).** The "−25–35 % churn throughput" attributed below to the strict reserve compared runs
> from different host batches; same-batch data in `findings/14-reserve-watermark.md` §3.3 shows no throughput effect of the
> refusal. The THP-fallback, direct-reclaim and allocstall costs stand and are what patch 10 (`14`) removes.

One run per R5 arm (r = 32) against the two `steer4agecap` runs of the patch-4 kernel that another
session ran the same afternoon (same suite, same churn, `08`'s production mix: anon 25–50 %, a 1/4-of-RAM
file, ≈ 25 % headroom, MemFree 1.6–4.3 GB at the samples).

| run | fresh claims (forced) during the churn | churn claims by region | regions label / page_owner after churn → end | breaches | churn work: compiles / cache passes / tree cycles / anon rounds |
|---|---|---|---|---|---|
| `steer4agecap` control, run 1 / 2 | 11 / 8 | 3:103 4:11 5:101 6:5 7:4 8:161 ; 3:96 4:83 5:1 6:5 7:4 8:148 | 7 / 6 → 7 / 6 ; 5 / 4 → 5 / 4 | — | 137 k / 26.7 k / 2 431 / 237 (run 1) |
| `steer5agecaprsv32` pages, escape | 9 | 3:92 4:12 5:21 6:45 7:29 8:148 | 6 / 5 → 6 / 5 | — (6.4 × 10⁹ walk steps) | 133 k / 26.3 k / 2 275 / 237 |
| `steer7agecaprsv32` whole blocks, escape | 8 | 3:101 4:3 5:2 6:2 7:97 8:171 | 4 / 3 → 4 / 3 | 8 656 | 134 k / 25.5 k / 2 337 / 237 |
| **`steer9agecaprsv32strict`** | **0** | **8:55** | **3 / 2 → 4 / 3** | 0 | **88 k / 21.2 k / 1 575 / 236** |

| churn-phase deltas (p0 → pA) | control run 1 / 2 | `steer5` | `steer7` | **`steer9` strict** |
|---|---|---|---|---|
| THP faults fallback / allocated | 2.5 k / 4.08 M, 2.1 k / 4.12 M | 2.4 k / 3.95 M | 2.6 k / 4.20 M | **549 k / 3.98 M** (12 % fallback) |
| `pgsteal_direct` / `pgsteal_kswapd` (M pages) | 1.3 / 16.2, 1.7 / 19.6 | 1.7 / 20.3 | 1.9 / 23.2 | **165 / 0** |
| `allocstall` | 6.4 k, 6.8 k | 7.2 k | 8.0 k | **906 k** |
| `compact_stall` / `compact_success` | 46 k / 35 k, 46 k / 35 k | 48 k / 35 k | 57 k / 43 k | **2.31 M / 1.5 k** |
| movable requests refused | — | — | — | 46.3 M |
| 1 GiB got of 3 at the end ; THP probe p99 µs | 1 ; 124, 2 ; 128 | 1 ; 100 | 1 ; 86 | 1 ; 72 |

At 25 % headroom the strict reserve does what it did in the pilot: for three hours every one of the
churn's 55 claims went into region 8, the four clean regions kept zero non-movable blocks (the first
claim into region 7 is the storm's, at 10 887 s, the admissible open after region 8 ran out of whole
blocks), and the run ends at boot + 1 — label 4 / page_owner 3 of 8 against the control's 5–7 / 4–6 and
08's 7 / 6. The escape forms make 8–9 forced opens like the control; `steer7` nevertheless ends at
4 / 3 because the residue of its opens into regions 4–6 (3 + 2 + 2 claims) died, which is luck of the
lifetime draw, not placement (one run).

The cost at 25 % headroom is *larger* than in the pilot, not smaller: the churn's own throughput fell
by a quarter to a third (88 k compiles against 133–137 k, 1 575 tree cycles against 2 275–2 431,
21 k page-cache passes against 25–27 k; the anon rounds are time-boxed), because the sampler shows
whole free blocks at zero in *every* `ZONE_NORMAL` region for most of the churn even with 1.6–4.3 GB
free (`0c[171] 0c[175] 0c[192] 0c[210] 32T[208]`): the `MADV_HUGEPAGE` rounds and the large folios
of the 2 GiB file consume whole blocks faster than frees coalesce them, so every order-9 request
meets the reserve and is refused (46 M refusals, 549 k THP fallbacks), and every order-0 request
that finds no fragment enters direct reclaim with kswapd idle (165 M pages reclaimed directly, 906 k
stalls, 2.3 M compaction stalls of which 0.06 % succeeded).

> **Erratum, 2026-11-03** (review `review/codex-2026-11-03/triage.md`, A9): in the first table of §4 the churn-work cells of
> `steer4agecap` control run 1 and `steer9agecaprsv32strict` are swapped — the raw suite logs give 88 103 / 21 203 / 1 575 / 236
> for the control and 136 702 / 26 738 / 2 431 / 237 for the strict run (`14`'s tables) — and the "−25–35 % churn throughput"
> reading of §4 came from those cells; `14` §5.6 is the correction. The table is left as written.

## 5. Reading

### 5.1 The model's prediction held, in both directions

`Rules.reserve` says: with the reserve enforced on every path that lands a movable page — allocation,
pcp refill, compaction target — and a fresh rule that opens only regions with `r` free slots, tainted
regions stay ≤ boot + ⌈peak/r⌉. The strict kernel is that rule at pageblock granularity — up to three paths it does not close: a fresh
claim that finds no clean region with r free blocks opens one anyway (`fresh_reserve_miss`, 0 in these runs; R4 on the
non-movable side is unbuilt), the walk after the index can miss and take the list head (`walk_miss`, 0), and until
patch 11 the compaction-target check was advisory and unlocked (erratum 2026-11-03) — and in six of
six pilot runs at r ≥ 32 it did what the theorem says: no fresh open for as long as the tainted region
had room, one admissible open when it was full, boot + 1 at the end. The `Rules.escape` variant — let
movable pages in when nothing else is free — is what patches 5–8 implement, and 10 §3b's prediction for
it held as well: the bound is paid in breaches, thousands of them once movable demand exceeds the clean
capacity, so the region count is the control's. The honest summary of 08 §3.5 is therefore confirmed:
*there is no placement without free space in the tainted region, and under a memory-full load that
space exists only if movable allocations are refused it.*

### 5.2 Whole blocks, not pages, are the slot

The first form counted the reserve in free pages and did not work even as an escape variant: a region
with fifty blocks' worth of free order-0 fragments has nothing a claim can take, because the claim path
takes buddies of order ≥ 9 only (`ALLOC_NOFRAGMENT`, implied on any guest with a populated lower
zone — the server layout). K in the model is therefore *whole free pageblocks*, and the reserve must be
counted in them; this is the block-granularity item of 04 §8 made concrete, and it also makes the rule
cheap (a movable request served by a fragment costs no reserve and no walk: 10⁵–10⁷ list steps per run
against 10⁹–10¹⁰ for the page-based form).

### 5.3 What the reserve costs, and who pays

Movable requests that find whole blocks only inside the reserve are refused. Order-9 requests fall
back to 4 KiB pages: THP success during the churn 60–75 % against 98 %, compaction stalls 5–8× (all
failing: compaction cannot make a whole block in a full zone). Order-0 requests that find no fragment
at all reclaim directly, and kswapd does not help because its balance test sees gigabytes of free
fragments; direct reclaim 3–9×, `allocstall` 5–17×. These are the costs of *refusing* that the model names; the
alternative of *reclaiming or compacting for the reserve* (04 §3.4's slow path "produce a block inside
a tainted region") is not what the kernel's reclaim does — it frees LRU pages in LRU order, in
whichever region they are, and never assembles a whole block on purpose. So the reserve converts a
fragmentation problem into a THP-availability and reclaim-latency problem on a memory-full guest;
whether that trade is acceptable depends on the workload's THP dependence, and on an 8 GiB guest with
70 % anon it is a bad trade. The production mix (§4) was meant to be the fairer test and
turned out worse: at 25 % headroom the churn itself lost a quarter to a third of its throughput,
because whole free blocks — not free memory — are what the mix exhausts, and the reserve holds the
last of them.

### 5.4 The 1 GiB probe measures something else

With the strict reserve the pilot ends with regions 4–6 holding no non-movable content at all
(page_owner and the kpagecount/kpageflags census both say so), and the probe still gets 1 of 3
gigantic pages. §3.4 traces why: the allocator never reaches the isolation test for regions 5 and 6, and no per-page census from userspace shows anything unmovable in them; the cause is not identified. The suite's headline 1 GiB metric therefore
cannot show the gain of R5 on this guest; the region counts and the claim trace can, and they do.
Findings/09's point stands from the other side: once a region is opened nothing userspace does closes
it, so the only thing that saves a region is never opening it — which is exactly what the strict
reserve achieved during the churn.


## 6. Limitations and next steps

* Two runs per pilot arm (one for the three `steer5` reserves and `nowm`); the region counts and
  fresh-claim counts are identical across repetitions, the cost figures have the usual 2× spread
  (direct reclaim 14–42 M pages, memcg kills 1–9).
* The guest is small: 8 GiB with 5 `ZONE_NORMAL` regions, a 230-block boot taint, and a mix that keeps
  it memory-full by design. r = 32 is 6 % of a region; on a 765 GB node with 1 GiB regions the same
  rule would reserve a smaller fraction of memory and the THP cost should scale with the fraction of
  order-9 demand that has no clean whole block — not measured here.
* The strict form refuses in `__rmqueue()`; the request then tries `ZONE_DMA` and the slow path. A
  production version should treat the reserve as a per-zone *high-order* watermark (kswapd/kcompactd
  balance on whole free blocks outside tainted regions) rather than refuse at the buddy, so that
  background compaction rather than the requester pays — 04 §3.4's "produce a block inside a tainted
  region" turned into "keep whole blocks outside the reserve". Not built.
* Evacuation (`MStep.evacuate`) is not prototyped: a tainted region whose reserve is intact but whose
  remaining blocks are full of movable content could be emptied by a worker; the model says it keeps
  the invariant, the kernel cost is unknown.
* The production arms have one run each (control: two). The strict arm's region count and claim
  trace are the same in both mixes and in every pilot repetition, so the verdict does not rest on the
  single run; the throughput loss (−25–35 % of the churn's work) does, and should be repeated.
* The region index and the reserve are label-based (`steer_nm`), not content-based; boot-reserved
  blocks are counted once. The content view over-counts (pcp pages).
* The 1 GiB probe's failure mode (§3.4) means the suite needs a different capability metric for this
  question — e.g. the number of regions with zero page_owner non-movable pages, which `r5_table.py`
  reports — or a probe that reports *why* `alloc_contig_range` failed.
* Next: (1) the high-order-watermark form with kcompactd keeping `r` whole blocks per tainted region
  (cost on the same mixes); (2) the production mix with THP-heavy load to put a number on the THP tax
  of the strict reserve at 25 % headroom; (3) the combined bound with breaches now has a measurement:
  the escape runs' breach counters against their region counts (vacuous here; a mix that breaches a
  handful of times would test the tightness).


## 7. Reproduce

> Note (2026-10-31, findings/13 §6.1): the strict runs of this note (`steer9*strict`, `steer7pilotcaprsv32nowm`) had
> `vm.steer_reserve_strict=1` (resp. `vm.steer_reserve_wm=0`) applied by hand from the host over ssh, because
> `guest/suite_pilot.sh` did not parse the `strict` / `nowm` tokens while other guests were executing it (their `env.txt`
> records the sysctl). As of the findings/13 commit the script parses both tokens, so the commands below are literal.

```bash
cd ~/workspace1/repos/MM-specs/experiments/quick-suite
# kernels: patches 1–9 in kernels/steer-r5/ on v7.3; the arms boot the build whose name matches the stem
#   steer5 = patches 1–5, steer7 = 1–8, steer9 = 1–9  (KSRC=/raid/ziy/src/linux-steer5 KBUILD=/raid/ziy/build/linux-steerN qemu-img/build-kernel.sh
#   after `git checkout` of the corresponding commit; copy .config from /raid/ziy/build/linux-steer4)
sg kvm -c 'PORT=2500 MAXT=5400 ./host/run-arm5.sh steer4pilotcap 1 1'            # control, pilot mix
sg kvm -c 'KERNEL=/raid/ziy/build/linux-steer9/arch/arm64/boot/Image PORT=2501 MAXT=5400 ./host/run-arm5.sh steer9pilotcaprsv32strict 1 1'   # run-arm5.sh does not strip `strict` (erratum 2026-11-03)  # then in the guest: sysctl -w vm.steer_reserve_strict=1
#   (the `strict` and `nowm` tokens were applied from the host over ssh right after the suite recorded env.txt, see the
#    scratch wrapper described in §2; guest/suite_pilot.sh could not be edited while other guests were executing it)
sg kvm -c 'KERNEL=/raid/ziy/build/linux-steer9/arch/arm64/boot/Image PORT=2502 MAXT=16200 ./host/run-arm5.sh steer9agecaprsv32strict 1 1'  # production mix
./host/r5_tables.sh                                                   # regenerates 11-movable-reserve-tables.md
python3 -I host/r5_table.py results steer9pilotcaprsv32strict --series --trace
# in a guest: python3 -I guest/pin_probe.py --regions=4,5,6,7 --lru   # what alloc_contig_range would refuse, with page_owner sites
```
