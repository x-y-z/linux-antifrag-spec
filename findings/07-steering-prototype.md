# 07 — Region steering prototype on v7.3 (`steer-oct2026`)

Date: 2026-10-29/30. Kernel: v7.3 + three patches
(`experiments/quick-suite/kernels/steer-oct2026/`, branch `steer-oct2026` of `repos/linux`):
region steering (patches 1–2, §1) and within-region packing, "R3" (patch 3, §3).
Suite: `experiments/quick-suite/` arms `steer` / `steer-3g` (steering), `steerpack` /
`steerpack-3g` (steering + R3), `basecap` / `steercap` / `steerpackcap` (memcg-capped storm,
§4), three fresh boots each, compared with the arms of `06-quick-suite-results.md`.

## 1. What was built

The proposal of `04-proposed-algorithm.md` §3.2 says that a non-movable request which
has to fall back should be *placed*: into a 1 GiB region that is already tainted and
still has room, else into an empty region, never by taking whatever buddy happens to be
at the head of a fallback free list. v7.3 has the opposite structure: `__rmqueue_claim`
and `__rmqueue_steal` call `get_page_from_free_area`, i.e. the list head, and the
label logic (`try_to_claim_block`) only decides what happens to the block *after* the
location is fixed. The prototype keeps every v7.3 rule and changes only the location:

* **Taint accounting.** Each zone keeps `steer_nm[r]`, the number of pageblocks in its
  r-th 1 GiB region (`STEER_REGION_ORDER = 30 − PAGE_SHIFT`) whose label is
  Unmovable, Reclaimable or HighAtomic. `set_pageblock_migratetype` is the only runtime
  writer of the label, so the counter is maintained there under `zone->lock`.
  Right after `memblock_free_all()`, before the first buddy allocation, every block that
  contains a memblock-reserved page (kernel image, vmemmap, early allocations, CMA
  before it is released) is counted once as well: those blocks are non-movable content
  under a Movable label and the regions holding them are the ones boot has already
  spent (3 of 8 on the 8 GiB guest, 2 of 3 on the 3 GiB guest).
* **Steered pick.** For a non-movable `start_migratetype`, `steer_pick` scans up to
  `vm.steer_scan` (64) entries of the fallback free list — half from the head, half from
  the tail — and takes the buddy whose region has the largest `steer_nm`; if no scanned
  candidate lies in a tainted region it takes the one in the highest clean region, so
  new regions open from the top, one at a time. Movable requests are untouched.
  This is `Proposal.canonical` with "fullest tainted region" = most non-movable blocks
  and "empty region" = highest region without such blocks; the bound
  `Proposal.taint_bound_policy` covers it up to two approximations (bounded scan, label
  rather than content as the taint test — see `Proposal.lean`).
* **Optional rule 5.** `vm.steer_nonmovable` bit 2 makes `__rmqueue_steal` skip Movable
  blocks for non-movable requests (van Riel's patch 4/5); the `nosteal` arm token sets
  it. The default arms run with bit 1 only.
* **Observability.** `/sys/kernel/debug/steer` prints the counters per region and the
  cumulative number of non-movable claims and steals that went to a tainted region, to a
  fresh region, or were refused; `guest/snap.sh` records it in every snapshot and
  `host/summarize.py` derives "label-tainted regions" from it.

Nothing moves pages: there is no evacuation of movable content out of tainted regions
(§3.4 of the proposal) and movable allocations are not steered away from them (§3.3),
so a tainted region can fill up with page cache and force the next region open. That
is deliberate for this step: it isolates the effect of *placement* alone.

The tail sampling matters at boot. Boot-time frees are queued with `FPI_TO_TAIL` in pfn
order, so a head-only scan saw only the lowest region of a freshly booted zone, opened
it, and from then on packed everything there — one region, but the wrong one, next to
a top region that boot reservations had tainted anyway. With both ends sampled the
first claim after boot lands in the top region and the 8 GiB guest comes up with all
of `ZONE_NORMAL`'s non-movable blocks in its last region (`0 0 0 0 230` at boot,
`0 0 0 0 430` after a 40 s dentry storm, zero fresh claims).

## 2. Results

Medians over three runs per arm (`06-quick-suite-tables.md` has every column and the
per-run spread). "Regions" are 1 GiB; the 8 GiB guest has 8 (3 in `ZONE_DMA`, 5 in
`ZONE_NORMAL`), the 3 GiB guest has 3 (all `ZONE_DMA`). Three views of taint are shown:
the kpageflags content view of `blockscan.py` (a region counts if any block in it holds
a page that is neither free nor LRU/movable — includes pcp-held pages), the page_owner
view (regions with at least one allocated non-movable page), and the prototype's own
label counters.

### 2.1 Eight-gigabyte guest, 25 % utilisation

The `base` column is `base-v2`: v7.3 rerun three times on the current suite (the first
batch's `base` runs used a larger probe and are not directly comparable in the
activity rows; their taint numbers are the same).

| | `base` (v7.3, `base-v2`) | `steer` |
|---|---|---|
| regions with non-movable content (kpageflags): boot → after storm → end | 4 → 7 → 7 | 4 → 7 → 7 |
| regions with allocated non-movable pages (page_owner), end | 6 | 6 |
| label-tainted regions (steer counters): boot → after storm → end | — | 3 → 7 → 7 |
| non-movable claims into tainted / fresh regions, whole run | — | 1029 / 4 |
| non-movable blocks per region after the storm (run 1) | — | `37 0 48 134 492 492 504 512` |
| blocks labelled Unmovable / Reclaimable after the storm (pagetypeinfo) | 252 / 1850 | 254 / 1804 |
| allocated non-movable pages after the storm (page_owner) | 114.5 k | 115.2 k |
| `Slab` / `SReclaimable` after the storm (first-batch `base` run 1 / `steer` run 1) | 529 / 469 MB | 515 / 457 MB |
| `U_po` after the storm / end (per run, end: 0.168, 0.161, 0.164 vs 0.169, 0.161, 0.162) | 0.164 / 0.164 | 0.175 / 0.162 |
| `U_2M` end / scatter end | 0.240 / 3.0 | 0.237 / 3.0 |
| THP probe end: success / p99 fault | 1.000 / 75 µs | 1.000 / 78 µs |
| hugetlb 1 GiB at end: got / asked | 1 / 3 | 1 / 3 |
| direct reclaim pages / PSI full in p4 / pages migrated, whole run | 45.6 k / 27 ms / 79 k | 41.9 k / 26 ms / 53 k |

### 2.1.1 What the storm actually holds (`guest/storm_probe.sh`)

The suite snapshots the storm only after it ends — after `rm -rf` of the 200 k files
and stress-ng's exit — so the phase-1 numbers above are the *survivors*, not the peak.
Sampling once per second during a standalone 240 s storm on the `steer` kernel
(8 GiB guest, warm Reclaimable pool of 700 k free pages from a previous storm):

| t (s) | reclaimable slab (pages) | free Reclaimable pages | non-movable claims (cumulative) |
|---|---|---|---|
| 0 | 10 k | 699 k | 820 |
| 61 | 383 k | 325 k | 820 |
| 121 | 601 k | 108 k | 820 |
| 142 | 668 k | 41 k | 820 |
| 162 | 735 k | 0.5 k | 846 |
| 203 | 858 k | 2.7 k | 975 |
| 240 | **967 k (3.7 GiB)** | 0.9 k | 1087 |
| 252 (after rm) | 40 k | 159 k | 1087 |

The slab grows linearly at ≈ 3.6 k pages/s for the whole phase and never plateaus;
claims are zero while the typed pool has pages and resume at exactly the second it
runs dry, at one per 0.3 s — one block per 512–1024 pages consumed. The label
footprint of the suite's storm (1850 Reclaimable + 254 Unmovable blocks ≈ 1.05 M
pages) is therefore the peak content plus ≈ 10 %, not an amplification of it.

### 2.2 Three-gigabyte guest, ≈ 90 % utilisation

| | `base-3g` | `steer-3g` |
|---|---|---|
| regions with non-movable content (kpageflags): boot → after storm → end | 2 → 3 → 3 | 2 → 3 → 3 |
| regions with allocated non-movable pages (page_owner), end | 3 | 3 |
| label-tainted regions (steer counters): boot → after storm → end | — | 2 → 3 → 3 |
| non-movable claims into tainted / fresh; steals into tainted / fresh | — | 709 / 1; 1341 / 0 |
| non-movable blocks per region after the storm → end (run 1) | — | `419 478 511` → `87 29 258` |
| `U_po` after the storm / end (per-run end values: 0.555, 0.603, 0.620 vs 0.544, 0.523, 0.635) | 0.600 / 0.603 | 0.564 / 0.544 |
| `U_2M` end / scatter end | 0.630 / 4.6 | 0.589 / 4.4 |
| Movable-labelled blocks with non-movable pages (page_owner): after storm / end † | 25 / 677 | 0 / 547 |
| p4 steals by movable allocations from Reclaimable / Unmovable blocks | 165 k / 123 k | 150 k / 110 k |
| THP probe end: success / p99 fault; `thp_fault_fallback` (per-run success: 1.000, 0.984, 0.928 vs 1.000, 1.000, 0.887) | 0.984 / 589 µs; 62 | 1.000 / 79 µs; 29 |
| `compact_daemon_wake` / direct reclaim pages / PSI full at p5 | 462 / 42 k / 531 ms | 443 / 38 k / 561 ms |

† counts by allocation gfp and includes compaction-migrated page cache (`06` §3.7).


## 3. Reading

* **The steering works as specified.** On the 8 GiB guest 1029 of 1033 non-movable
  claims went to a region that was already tainted; the four fresh ones (all during the
  storm) are the moments at which no scanned candidate lay in a tainted region, i.e.
  the tainted regions were full or the bounded scan missed their last free buddies. The regions fill one after the other
  to 492–512 of 512 blocks (`134 492 492 504 512`), which is the greedy packing of
  `Proposal.canonical`, and the count of label-tainted regions after the storm is
  exactly the bound in *block* terms: 3 regions tainted by boot, the top one with room
  for 280 more blocks, plus ⌈(2058 − 280) / 512⌉ = 4 fresh ones = 7.
* **…and it changes nothing that matters, because the peak is 3.7 GiB.** The
  storm's live reclaimable slab reaches 967 k pages (§2.1.1), i.e. 3.7 of the
  guest's 8 GiB; at that peak the content alone needs four regions, and 3 boot
  regions + 4 = 7 is what both arms end with. The bound ⌈peak / K⌉ is met exactly by
  steering and, at this peak, by accident in base, because any placement of 3.7 GiB
  of pinned content into 5 GiB of `ZONE_NORMAL` touches every region. What the
  snapshots show afterwards — 115 k pages of survivors (12 % of the peak) spread over
  the 2058 blocks that were full at the peak, `U_po` 0.16 in every run of both arms —
  is the lifetime problem of H5, not a placement problem: taint is set by the peak,
  and nothing in either kernel shrinks it when the peak recedes.
* **There is no label amplifier to speak of.** The first version of this note blamed a
  4.5× gap between labelled blocks and content on pcp refills claiming whole blocks;
  that compared the footprint set at the peak with the content left after it. Measured
  properly, claims happen only when the typed free pool is empty (§2.1.1), and the
  footprint exceeds the peak by ≈ 10 % (Unmovable blocks, order fragmentation inside
  the pool, pages parked on per-cpu lists). Within-region packing (R3) can recover at
  most that 10 %; it cannot change the region count.
* **In the full guest there is no measurable difference either.** The 3 GiB guest has
  no region to spare, and the medians that look better for `steer-3g` (`U_po` 0.544
  against 0.603 at the end, THP probe 100 % / 79 µs against 98.4 % / 589 µs) are
  inside the run-to-run spread: per run, `U_po` ends at 0.555 / 0.603 / 0.620 for
  `base-3g` and 0.544 / 0.523 / 0.635 for `steer-3g`, THP success at 1.000 / 0.984 /
  0.928 against 1.000 / 1.000 / 0.887. What steering does change is deterministic
  and visible in the counters — the storm fills the two boot-tainted regions first
  (`419 478 511`) and no non-movable claim lands in a Movable block during the storm
  (0 against 25 polluted blocks after p1) — but the residue that survives the storm is
  spread over the same number of blocks, because that number is set by how many
  blocks were claimed, not by where.
* **For the spec and the suite.** `Proposal.taint_bound_policy` is confirmed in the
  form it has: tainted regions = boot taint + ⌈peak / K⌉, with `peak` the peak of
  pinned content, and the prototype attains it with equality. Two consequences. The
  quick suite's storm, with a peak of 45 % of the guest, cannot discriminate placement
  policies — any policy taints 7 of 8 — so a placement test needs a storm whose peak
  is well under one region (e.g. the same storm inside a memory cgroup of 512 MB, so
  that the shrinkers cap the dentry/inode cache). And the quantity that remains after
  the peak, the 12 % of survivors scattered over every peak block, is what a
  lifetime-aware `pick_tainted` (H5) or an evacuation/pack step would have to
  address; the suite now has `guest/storm_probe.sh` to measure peaks directly.


## 3b. Within-region packing (R3): `steerpack`, `steerpack-3g`

### What was added (patch 3)

The proposal's R3 says that non-movable content should fill the blocks it already
occupies before touching fresh ones. v7.3 has no per-block occupancy, so the patch adds
`zone->block_free[]`, the exact number of free pages per pageblock, maintained in
`__add_to_free_list` / `__del_page_from_free_list` under `zone->lock` (verified: the sum
over non-movable blocks equals pagetypeinfo's free count to the page). With
`vm.steer_nonmovable` bit 2 set:

* `__rmqueue_smallest` for a non-movable migratetype takes, among the first
  `vm.steer_pack_scan` (16) entries of the typed free list at the smallest usable order,
  the buddy that lies in the *fullest* block (best fit), instead of the list head. This
  governs every pcp refill and buddy allocation of Unmovable/Reclaimable pages.
* the steered claim prefers, within the chosen region tier, the fullest block that is
  still claimable (≥ half free).
* `/sys/kernel/debug/steer` reports a fullness histogram of non-movable-labelled blocks
  (full / partly free / empty), which `summarize.py` carries into the tables.

### Result

Medians of three runs; per-run values in brackets where they decide the case.

| | `base-v2` | `steer` | `steerpack` |
|---|---|---|---|
| **8 GiB:** blocks with non-movable residue, `U_po` after storm → end | 0.164 → 0.164 (0.161–0.168) | 0.175 → 0.162 (0.161–0.169) | 0.164 → **0.154** (0.151–0.157) |
| `U_2M` end / scatter / `A_2M` after perfect compaction | 0.240 / 3.0 / 0.760 | 0.237 / 3.0 / 0.762 | 0.210 / 2.6 / 0.790 |
| tainted regions (content) / claims into tainted regions | 7 / — | 7 / 1029 | 7 / 1025 |
| non-movable-labelled blocks full / partly free / empty after storm → end | — | — | 106 / 595 / 1350 → 76 / 553 / 118 |
| THP probe end | 1.000 / 75 µs | 1.000 / 78 µs | 1.000 / 76 µs |

| | `base-3g` | `steer-3g` | `steerpack-3g` |
|---|---|---|---|
| **3 GiB:** `U_po` after storm → end | 0.600 → 0.603 (0.555–0.620) | 0.564 → 0.544 (0.523–0.635) | 0.497 → **0.467** (0.467–0.482) |
| `U_2M` end / scatter / `A_2M` after perfect compaction | 0.630 / 4.6 / 0.370 | 0.589 / 4.4 / 0.411 | 0.516 / 3.9 / 0.484 |
| p1 steals by non-movable requests into tainted regions (per run) | — | 290 / 1341 / 10317 | 0 / 518 / 251 |
| Movable-labelled blocks with non-movable pages after storm / end † | 25 / 677 | 0 / 547 | 3 / 458 |
| THP probe end: success (per run) / p99 | 0.984 (1.000, 0.984, 0.928) / 589 µs | 1.000 (1.000, 1.000, 0.887) / 79 µs | **1.000 (1.000, 1.000, 1.000)** / 75 µs |
| `thp_fault_fallback` / compact_daemon_wake / direct reclaim pages (whole run) | 62 / 462 / 42 k | 29 / 443 / 38 k | 3 / 387 / 39 k |

† allocation-gfp count including compaction-migrated page cache (`06` §3.7).

Best fit does what the free-list head does not: it keeps non-movable refills inside the
blocks that already hold non-movable content. On the 3 GiB guest, where the storm's
pool is refilled from thousands of partly used blocks, that is worth 15–20 % fewer
blocks with residue at the end (0.467 against 0.544 and 0.603, no overlap between the
three-run ranges), a THP probe that reaches 100 % in every run, and 5–40× fewer
single-page steals during the storm because the typed pool is less fragmented. On the
8 GiB guest the storm consumes whole fresh blocks and leaves little to pack, so the gain
is the 6 % that the per-run ranges still separate (0.151–0.157 against 0.161–0.169).
Neither guest changes its region count — the peak decides that — and the 1 GiB probe
stays at 1 of 3 and 0 of 1.

## 3c. The placement test with a capped storm: `basecap`, `steercap`, `steerpackcap`

Arm token `cap` runs the phase-1 storm inside a memory cgroup with `memory.max = 512M`;
the shrinkers then hold the dentry/inode cache at ≈ 110–135 k pages (0.45 of a region;
`memory.events max` fires 15–16 k times, no OOM). Everything else is unchanged. This is
the regime in which placement *can* matter: the storm's content fits in one region, so
the bound says boot taint + 1.

| medians of three runs | `basecap` (v7.3) | `steercap` | `steerpackcap` |
|---|---|---|---|
| 1 GiB regions with non-movable content (kpageflags): boot → after storm → end | 4 → 5 → 5 | 4 → 5 → 5 (one run 7 at end) | 4 → 5 → 5 |
| regions with allocated non-movable pages (page_owner): after storm → end | 3 → 4 † | 3 → 3 | 3 → 3 |
| label-tainted regions (steer counters) / non-movable blocks per region after storm | — | 4 of 8 / `37 0 48 0 292 0 0 234` | 4 of 8 / `37 0 48 0 294 0 0 234` |
| claims into tainted / fresh regions | — | 262 / 1 | 265 / 1 |
| blocks labelled Unmovable / Reclaimable after storm | 172 / 272 | 174 / 268 | 174 / 270 |
| `U_po` end (per run) | 0.117 (0.116–0.117) | 0.112 (0.109–0.112) | 0.109 (0.107–0.109) |
| THP probe end; hugetlb 1 GiB got / asked at end | 1.000 / 73 µs; **3 / 3** | 1.000 / 77 µs; 3 / 3 | 1.000 / 76 µs; 3 / 3 |

† the fourth region appears only after the explicit compaction and is the
compaction-migrated page cache of `06` §3.7, not pinned content.

Steering does exactly what the bound asks — one fresh region (region 5, 292 blocks) and
nothing else touched, 262 of 263 claims into tainted regions — and **base reaches the
same count**. The reason is visible once the regions are listed: on v7.3 a claim takes
the largest free buddy, i.e. the head of the order-10 Movable list, and after boot that
list is in pfn order from the bottom of the zone (`FPI_TO_TAIL`), so base's claims are
contiguous at the bottom (`ZONE_NORMAL`'s first region, which early boot allocations
had already tainted) while steering's are contiguous at the top (the region that the
vmemmap taints). Both are "boot + 1".

To rule out the fresh-boot artefact the protocol was repeated by hand on both kernels
with the free lists mixed first — 90 s of anonymous allocate/free cycles over 4.2 GiB,
fork churn and a page-cache fill followed by `drop_caches` — then the same capped storm
(`guest/region_taint.py` reports per-region taint on any kernel):

| after mix → after capped storm | `base` | `steer` |
|---|---|---|
| regions with page_owner non-movable pages | 3 → 3 (regions 3, 4, 5) | 2 → 3 (regions 3, 7, 8) |
| non-movable blocks in the storm's regions after the storm | region 4: 375, region 5: 74 | region 8: 428 (512 labelled, full), region 7: 13 |
| regions with content taint (kpageflags, includes pcp-held pages) | 5 | 5 (region 4 holds 2.6 k pcp pages and no allocated non-movable page) |

Still a tie at boot + 1: the mix did not scramble the order-10 list enough to move
base's claims away from the bottom. What steering buys here is therefore not a smaller
count but a *guarantee* — the choice follows the taint state rather than the accident of
list order — and the use of the region boot had already spent (region 8, which base
never touches). Whether list order stays benign over hours of churn is the aging-run
question of `05-experiments.md`; the quick suite cannot answer it.

The capped storm also shows what the uncapped one hides: with a 0.45-region peak the
1 GiB probe gets all three pages at the end in every arm (1 of 3 after the uncapped
storm), and `U_po` ends at 0.11–0.12 instead of 0.16.

## 4. Limitations and next steps

* The policy is label-driven. Blocks polluted by steals keep a Movable label, so a
  region can hold non-movable content that the counters do not see; the content view
  (`blockscan.py`, kpageflags) and the page_owner view are reported alongside the
  counters for that reason. A content-based count would need per-block occupancy, which
  is what Weiner's pcp-ownership and van Riel's superpageblock series add.
* The scan is bounded and only samples the list; after enough churn the two ends are
  no longer representative. A per-region free-buddy index would make the pick exact.
* No evacuation and no movable-side steering, hence no R5 and only the allocation
  side of R3 (see `04` §3.4): the prototype packs what is allocated, it cannot shrink
  taint afterwards — and after this storm, shrinking is the only thing that would
  change the region count.
* The hook surface of `04` §4 is not wired: the policy is a fixed function. The
  `struct_ops` version is the next implementation step once the placement effect is
  established — and on this suite it is not: placement ties with v7.3 at boot + 1 in the
  capped storm and at the peak bound in the uncapped one. The measurable gains so far
  come from R3 (best-fit refill), not from region choice.
* The next discriminating experiment is the aging run (`05-experiments.md` suite 2):
  hours of mixed churn so that free-list order no longer tracks pfn order, then repeated
  capped storms; `guest/region_taint.py` and `guest/storm_probe.sh` are the probes.

## 5. Reproduce

```bash
# kernel
git -C ~/workspace1/repos/linux worktree add /raid/ziy/src/linux-steer -b steer-oct2026 v7.3
git -C /raid/ziy/src/linux-steer am ~/workspace1/repos/MM-specs/experiments/quick-suite/kernels/steer-oct2026/*.patch
KSRC=/raid/ziy/src/linux-steer KBUILD=/raid/ziy/build/linux-steer ~/workspace1/qemu-img/build-kernel.sh
# suite
cd ~/workspace1/repos/MM-specs/experiments/quick-suite
sg kvm -c 'ARMS="steer steer-3g" ./host/run-all.sh 3 1'
python3 -I host/summarize.py results
```
