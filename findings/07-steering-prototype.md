# 07 — Region steering prototype on v7.3 (`steer-oct2026`)

Date: 2026-10-29. Kernel: v7.3 + two patches
(`experiments/quick-suite/kernels/steer-oct2026/`, branch `steer-oct2026` of `repos/linux`).
Suite: `experiments/quick-suite/` arms `steer` (8 GiB guest) and `steer-3g` (3 GiB guest),
three fresh boots each, compared with the arms of `06-quick-suite-results.md`.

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
* **…and it changes nothing that matters, because the peak it packs is the wrong
  peak.** The storm leaves 115 k allocated non-movable pages (0.44 GiB, 515 MB of
  slab) but *labels* 2058 blocks (4.0 GiB): the label footprint is 4.5× the content.
  Both arms have the same 7 content-tainted regions, the same 6 page_owner regions and
  the same THP and 1 GiB probe results, the same reclaim and PSI, and the same
  `U_po` (0.16 in every run of both arms). The bin model's `peak` is attained in claimed blocks, not in pages, and in
  claimed blocks this workload needs four regions whatever their order. The content
  bound ⌈115 k / 262 k⌉ = 1 is out of reach for any *placement* rule.
* **Where the factor 4.5 comes from** is the label amplifier of `06` §5: under
  `ALLOC_NOFRAGMENT` (the 8 GiB guest's `ZONE_NORMAL`) every pcp refill whose typed
  buddy list is momentarily empty claims a whole free block, while the pages freed a
  moment ago sit on other CPUs' per-cpu lists; and `__rmqueue_claim` deliberately picks
  the *largest* free buddy, i.e. the emptiest block, the opposite of packing. Region
  steering only decides where that new block comes from, not whether it is needed or
  how full the block is. This is R3 of the proposal (pack within the region: refill
  from the fullest claimed block, per-cpu ownership of blocks) and it is exactly the
  effect Weiner's pcp-buddy series targets; without it the region bound is honoured
  but hollow.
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
* **For the spec.** `Proposal.taint_bound_policy` bounds tainted regions by
  ⌈peak / K⌉ where `peak` is the peak number of *occupied cells*; the prototype shows
  that in the kernel a cell is occupied by a *claimed block*, so `peak` must be read as
  the peak of claimed blocks, and the gap between claimed blocks and non-movable pages
  — the amplifier — is a separate quantity the model does not have. Closing it is R3,
  and the measurement of record for R3 is "labelled blocks ÷ allocated non-movable
  pages × 512" at the storm's peak (4.5 here).


## 4. Limitations and next steps

* The policy is label-driven. Blocks polluted by steals keep a Movable label, so a
  region can hold non-movable content that the counters do not see; the content view
  (`blockscan.py`, kpageflags) and the page_owner view are reported alongside the
  counters for that reason. A content-based count would need per-block occupancy, which
  is what Weiner's pcp-ownership and van Riel's superpageblock series add.
* The scan is bounded and only samples the list; after enough churn the two ends are
  no longer representative. A per-region free-buddy index would make the pick exact.
* No evacuation and no movable-side steering, hence no R3/R5 (see `04` §3.4): the
  prototype can only pack what falls back, it cannot shrink taint afterwards.
* The hook surface of `04` §4 is not wired: the policy is a fixed function. The
  `struct_ops` version is the next implementation step once the placement effect is
  established.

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
