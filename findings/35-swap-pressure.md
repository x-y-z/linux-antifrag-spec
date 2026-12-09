# 35 — Swap under the production form's reclaim: does v2's extra kswapd work become swapping and lost performance?

Date: 2026-12-09. Four host batches, each one pair of 64 GiB / 16 vCPU guests launched 20 s apart: production form v2 (kernel
`steer19` = patches 1–12 + 15 + 19, tokens `rsv32 wm strict acct`) against Rik van Riel's GigaBlocks tree (kernel `giga`), both
with swap. Tables: `35-swap-pressure-tables.md` (`host/swap35_tables.sh`). Guest suite `guest/suite_swap35.sh`
(= `suite_big29.sh` + the swap tokens), plan `host/swap35_plan.sh`, reader `host/swap35_table.py`.

## 1. The question

The study's object is a bounded anti-fragmentation mechanism for the page allocator (`AGENTS.md`): a contract between the
allocator and the placement policy, and the proved bound tainted ≤ boot + ⌈peak/r⌉ + misses + breaches, measured at the 1 GiB
region. The contract's movable side is a strict refusal and a watermark that does not count the reserve; a refused or denied
request wakes kswapd. `32` §4 measured what that costs at 25 % headroom on a swapless 128 GiB guest: 3.94 M file pages reclaimed
against 0.26 M on Rik's tree, 2.06 M file refaults against 0.22 M, equal throughput. Every guest of the study had `Swap: 0`, so that
extra reclaim could only take page cache. With swap it could take anonymous memory instead, and anonymous memory that is swapped
out and faulted back is lost work. Two questions, asked where memory is full (the pilot mix: anon up to 70 % of RAM plus a
3/8-of-RAM file — the required arm) and at 25 % headroom (the 3 h aged mix of `32`):

1. Does v2 swap more than Rik's tree, and by how much?
2. Does throughput move?

Lineage: the freelist hygiene and `defrag_mode` are Johannes Weiner's; the region as the unit, fill-tainted-first, evacuation and
the tree compared against are Rik van Riel's; the inverted density invariant and the result that some migration per update is
unavoidable are Farach-Colton's; this study adds the contract and its proof. What is priced here is the contract's movable side.

## 2. Setup

| batch | mix | swap | runs | UTC |
|---|---|---|---|---|
| S35p | memory-full pilot, 1500 s | 16 GiB swap file | `steer19pilotcaprsv32wmstrictacctswap-64g/run1`, `gigapilotcapswap-64g/run1` | 18:07 → 18:55 |
| S35a | aged production mix, 3 h | 16 GiB swap file | `steer19agecaprsv32wmstrictacctswap-64g/run1`, `gigaagecapswap-64g/run1` | 18:55 → 22:18 |
| S35z | memory-full pilot | zswap (lzo, pool ≤ 20 % of RAM) in front of the same file | `steer19pilotcaprsv32wmstrictacctzswap-64g/run1`, `gigapilotcapzswap-64g/run1` | 22:18 → 23:06 |
| S35q | memory-full pilot (second pair) | 16 GiB swap file | `…swap-64g/run2` of both | 23:06 → 23:55 |

* **Swap** is a 16 GiB file on the work filesystem (the guest's second virtio disk), `vm.swappiness` = 60 (default), MGLRU on (as in
  every run of the study). The kernels are built without `CONFIG_ZRAM`; **zswap stands in for the zram variant** asked for.
* **64 GiB, not the 128 GiB geometry of `32`.** The 24 h creep batches of `34` held three small guests during these batches and hold
  two more until 2026-12-11; a 128 GiB pair is the whole host. At 64 GiB `ZONE_NORMAL` has 61 regions, so patch 19 is not needed, but
  the kernel is `steer19` throughout so that it is the kernel of `32`. The pilot has still never run at 128 GiB.
* Each batch shared the host with the three 8 GiB creep guests of `34` (7 of 8 equivalents). Cost is compared only inside a batch.
* New in the suite copy: the whole `/proc/vmstat`, PSI and swap usage at every snapshot, a swap section in the phase-A sampler, and
  the anon stressor's bogo-ops (`--metrics-brief`; reporting only). An 8 GiB smoke run (`…acctzswap-8g/run9`) checked the script.
* "Churn" is phase A (p0-boot → pA-aged); "run" adds the capped storm and phases 2–4 (→ p5-before).

## 3. What `pswpout` measures in this mix

The mix's anon stressor (`stress-ng --vm`, 0.19.02) pages its own memory out with `madvise`, with no reclaim involved. Side check
(`guest/madv35_check.sh`, 8 GiB guest, 25 % of RAM, 7 GiB free, `results/steer19madvcheck-8g/run1/madv.txt`): 379 k pages of
`pswpout` in 30 s with `pgscan_anon`, `pgscan_kswapd` and `pgscan_direct` all 0, the same with `--vm-madvise normal`. So once a
guest has swap, most of `pswpout` is the workload's own doing on either kernel (aged mix: 723 M and 781 M pages in 3 h with 93 k
and 1 k anon pages reclaimed). **Reclaim-driven swap is `pgscan_anon` / `pgsteal_anon`**, which only the LRU reclaim path counts;
`pswpout` is reported next to it. This also means the stressor's swapped pages are freed with the mapping, not faulted back: the
churn's `pswpin` says whether *reclaim* took something the workload still wanted.

## 4. Results

### 4.1 Memory-full pilot with swap (the required arm; two pairs)

Churn, v2 / Rik's tree:

| | S35p v2 | S35p Rik | S35q v2 | S35q Rik |
|---|---|---|---|---|
| anon reclaimed, `pgsteal_anon` (M pages) | 45.6 | 38.8 | 37.5 | 27.7 |
| `pswpout` (M; includes the stressor's own) | 111.7 | 98.9 | 101.2 | 91.0 |
| `pswpin` ; `workingset_refault_anon` ; `_restore_anon` | 0 ; 0 ; 0 | 0 ; 0 ; 0 | 0 ; 0 ; 0 | 0 ; 0 ; 0 |
| file reclaimed, `pgsteal_file` (M) | 299.8 | 222.9 | 381.0 | 273.3 |
| `workingset_refault_file` (M) ; `_restore_file` | 271.0 ; 0 | 210.8 ; 0 | 342.8 ; 0 | 247.9 ; 0 |
| reclaimed by kswapd / directly (M) | 343.6 / 1.8 | 250.7 / 11.0 | 416.4 / 2.1 | 282.5 / 18.5 |
| `pgmajfault` | 4 426 | 4 392 | 4 520 | 4 663 |
| kswapd / kcompactd CPU s | 69.1 / 7.0 | 67.4 / 22.2 | 72.2 / 7.9 | 61.8 / 20.9 |
| allocation stalls, normal / movable | 3 / 13 301 | 343 / 43 944 | 0 / 11 675 | 431 / 61 802 |
| THP fault fallback share | 0.255 % | 0.675 % | 0.192 % | 0.957 % |
| PSI memory `some` s ; PSI io `some` s | 10.8 ; 98.6 | 16.1 ; 77.7 | 12.2 ; 82.0 | 19.3 ; 81.2 |
| compiles / cache passes / tree cycles | 23 198 / 312 / 52 | 23 483 / 317 / 64 | 23 188 / 322 / 56 | 23 154 / 326 / 57 |
| anon stressor bogo-ops (M) | 651 | 683 | 728 | 701 |
| THP probe p99 µs, end | 128 | 111 | 139 | 102 |

* **v2 swaps more: +18 % and +36 % anon pages reclaimed** (6.8 M and 9.9 M pages more in 25 minutes), +13 % and +11 % `pswpout`.
  The anon share of what reclaim takes is the same on both kernels (9–13 %): v2 does not prefer anon, it reclaims more of
  everything — +32 % and +39 % pages in all, +34 % and +39 % file — and what was direct reclaim on Rik's tree is kswapd's on v2.
* **None of it comes back.** `pswpin`, anon refaults and anon restores are 0 during the churn on both kernels in both pairs, and
  major faults are equal. The anon that reclaim takes is cold by the time it is taken (the stressor's rounds free their memory).
  The file side does come back: +29 % and +38 % file refaults on v2, none of them restored to the active list on either kernel.
* **Throughput does not move beyond the pair-to-pair spread.** Compiles −1.2 % / +0.1 %, cache passes −1.6 % / −1.2 %, anon
  bogo-ops −4.6 % / +3.8 %, tree cycles 52 against 64 in the first pair and 56 against 57 in the second. The sign flips between the
  pairs for the anon stressor and the tree-cycle gap of the first pair is not repeated; cache passes are the only quantity lower on
  v2 both times, by 1–2 %. Two pairs do not resolve an effect of that size.
* The requester is better off on v2 where it is measured: allocation stalls ÷3–5, THP fallback share ÷2.6–5, memory PSI −33 % and
  −37 %, kcompactd CPU ÷3. kswapd's CPU is +3 % and +17 %. IO PSI is +27 % in the first pair and equal in the second.

### 4.2 Memory-full pilot with zswap (one pair)

No page reached the swap file on either kernel (`pswpout` 0, `zswpwb` 0); zswap took 104.7 M (v2) and 106.6 M (Rik) pages, all of it
the stressor's own page-out: **reclaim took no anon at all in the churn on either kernel** (`pgscan_anon` 0) and all of the pressure
went to page cache — 591 M file pages on v2 against 480 M (+23 %), file refaults 509 M against 434 M (+17 %). Work: compiles
23 188 / 22 898 (+1.3 %), cache passes 373 / 368, tree cycles 80 / 83, bogo-ops 718 M / 700 M (+2.6 %). Allocation stalls 4 975
against 65 580, THP fallback 0.030 % against 0.742 %. Why reclaim leaves anon alone with zswap on was not established.

### 4.3 Aged production mix with swap (25 % headroom; one pair)

| churn | v2 | Rik's tree |
|---|---|---|
| anon reclaimed (pages) ; `pswpin` | 93 k ; 0 | 1 k ; 0 |
| file reclaimed (M) ; file refaults (M) | 1.78 ; 1.24 | 0.23 ; 0.22 |
| `pswpout` (M, the stressor's own) | 723 | 781 |
| kswapd / kcompactd CPU s | 1.1 / 12.4 | 0.1 / 17.6 |
| allocation stalls ; THP fallback share | 23 ; 0.000 % | 71 ; 0.000 % |
| compiles / cache passes / tree cycles ; bogo-ops (M) | 169 617 / 3 621 / 386 ; 6 102 | 170 735 / 3 632 / 384 ; 6 026 |

The extra reclaim of `32` is there (×8 file pages) and it stays on page cache: 93 k anon pages in three hours, none faulted back,
work within −0.7 % … +1.3 %.

### 4.4 After the churn: the memcg phase

Whole-run `pswpin` is not 0, and all of it is phase 4 (a 3 GiB memcg holding a 2.7 GiB anon set plus fio's cache: limit reclaim,
all direct, inside the cgroup — not the mechanism's refusals). Six of the eight runs swap in 0.2–0.45 M pages there. Two v2 runs
are higher: the aged run 2.59 M (major faults 1.07 M against 0.18 M, fio 96.1 k against 100.4 k IOPS, −4 %) and the zswap pilot
1.38 M (fio 106.6 k against 107.1 k). The two v2 swap-file pilots are at the level of Rik's tree (0.43 M and 0.41 M against
0.45 M and 0.45 M). Two of four v2 runs and none of four on his tree is not a result, but it is the one place in these batches
where swapped-out anon is faulted back in volume, and it is open (§6).

### 4.5 Containment (comparable with the swapless runs)

| | v2 pilot ×2 ; zswap ; aged | Rik's tree pilot ×2 ; zswap ; aged |
|---|---|---|
| regions opened beyond boot (`claim_fresh` − boot; his label series) | 1, 1 ; 1 ; 0 (all forced) | 38, 46 ; 35 ; 20 |
| clean regions by page_owner at the end, of 64 | 59, 59 ; 59 ; 60 | 33, 28 ; 29 ; 44 |
| misses (`walk_miss`, `fresh_reserve_miss` ; his partial-scan budget hits) | 0 | 253, 369 ; 277 ; 126 |
| breaches (`mov_breach` ; his movable pages in non-movable blocks, end) | 0 | 20, 28 ; 28 ; 49 |
| strict refusals (k) | 2 159, 4 584 ; 4 764 ; 2.9 | — |
| 1 GiB probe as is, end, of 31 | 30, 28 ; 5 (31 after journal flush + drain) ; 27 | 24, 13 ; 12 ; 19 |

Swap changes nothing in the bound's terms: boot + 1 under memory-full pressure, boot + 0 at headroom, both error terms 0, as in the
swapless runs (`27`, `32`).

## 5. Answer

* **Does v2 swap more than Rik's tree?** Yes where memory is full: 18 % and 36 % more anonymous pages reclaimed in the two pilot
  pairs (about 7–10 M pages, 27–39 GiB, in 25 minutes on a 64 GiB guest), in proportion to its larger total reclaim (+32 %, +39 %).
  At 25 % headroom the extra reclaim is page cache; anon reclaim is 93 k pages in 3 h. With zswap neither kernel's reclaim took anon.
* **Does throughput move?** Not measurably. During the churn nothing that reclaim swapped out was swapped back in, on either
  kernel, in any of the four batches; churn work differs by −5 % … +4 % with no consistent sign across the two pilot pairs, and by
  under 1.5 % in the aged and zswap pairs. Stalls, THP fallback and memory pressure are lower on v2.
* **What this does not cover.** The mix's anonymous memory is short-lived, so swapping it costs writes and nothing else. A workload
  whose anon set is resident and re-touched — where a swapped page is a major fault — is not in these batches; the memcg phase
  (§4.4) is the nearest thing and it is where the two high v2 readings are. One host, n = 2 for the pilot, n = 1 for the rest.

## 6. Open

1. A resident, re-touched anonymous working set under v2's refusals with swap (e.g. the creep resident of `24` sized to tens of
   GiB, or a key-value store), so that swap-in and major faults price the extra anon reclaim; this is the case §5 does not answer.
2. Phase 4's swap-in under v2 (2 of 4 runs high): repeat the pair three times and read the memcg's own `memory.stat` per second.
3. Why reclaim scans no anon with zswap enabled (§4.2).
4. The pilot at 128 GiB (patch 19), with and without swap, when the host is free.
5. The mix's own `madvise` page-out dominates `pswpout`; a stressor without it would make `pswpout` readable directly.
