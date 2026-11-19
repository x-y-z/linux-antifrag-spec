# 28 — The measurement opens of `TODO.md`: second runs of v2's pairs, the alone run, the fullness histogram, the control's walk cap, the watermark's unit, the strict refusal's THP bursts

Date: 2026-11-18/19. Batches: D (one 8 GiB guest: the alone run of `18` §9), V28A (three 8 GiB guests: v2 and the first form on the
production mix, plus v2 with the churn-time THP sampler), A28 (two 64 GiB guests: v2 and the first form on the production mix), W28
(two 64 GiB guests: the control and v2 on the walk-histogram debug kernels). Tables: `28-measurement-opens-tables.md`; the second
runs of items 1 and 2 are folded into `27-production-form-v2.md` §10 and `18-watermark-sweep.md` §9 as dated addenda, and into their
tables files. Kernels: `steer10` (first form, patches 1–12 of `steer-wm`), `steer10rd` (production form v2, + `steer-rd` patch 15,
`acct`), `steer4` (the control, patches 1–4), and two debug builds `steer4wh` / `steer10rdwh` (`kernels/walkhist-debug/`).

## 1. The questions

The study's object is a bounded anti-fragmentation mechanism for the page allocator (`AGENTS.md`): a contract between the
allocator and the placement policy, and a proved bound on how far non-movable memory spreads — tainted regions ≤ boot + ⌈peak/r⌉
+ misses + breaches, both error terms zero under the strict rules (`10`, `15` §3, `20`). The 1 GiB region is the unit of
measurement, not the product. Production form v2 (`27`: steering, the exact index, the reserve of r = 32 whole pageblocks per
tainted region, the strict refusal, the kcompactd watermark, R4, and patch 15's watermark accounting) instantiates the bound at
boot + 1 on the 8 GiB guest and boot + 0 on the 64 GiB guest on every run so far. What `TODO.md` still carried on 2026-11-18, on
the measurement side of our own tree, were six items that each rest on one run, one reading or one unread counter:

1. **Second runs of v2's production-mix pairs** (`27` §6, §10): the 8 GiB production mix's kswapd reclaim 4.4× and its 17 against
   10 memcg kills, and the 64 GiB mix's `19` §5 cost removal, were one same-batch pair each. Also: the redirect + accounting arm's
   `walk_miss` 35 = `nm_walk_refused` 35 (`27` §5) was the first non-zero walk miss on a strict arm.
2. **The alone-versus-concurrent pair** (`18` §9, review D10): every cost reading of the production form was taken with 4–8 other
   guests on the host; the one strict production run with no other guest was never run because the host was never empty.
3. **The `nm_fill` fullness histogram** of patch 3 (`steer-wm` tree): debugfs appeared to read 10 of 581 typed blocks in
   `steer13packagecap`, and zeros without the pack bit — either `block_free[]` is not maintained for every typed block or the
   histogram loop skips most, and until that is known the histogram is not evidence.
4. **The control's walk cap** (`19` §4): `vm.steer_scan` = 4096 is an absolute budget over free lists that grow with the zone;
   at 64 GiB the control's two-ended walk missed 51 times in the storm and opened 30 regions in 2 s, while the production form on the
   same geometry walked 87 steps per pick against 383 and missed 0 times. Why the production form's walk stays short was not pinned
   down; the decision — scale the cap, a per-region list, or leave the control a control — waited on a `walk_steps` histogram.
5. **The watermark's unit** (`19` §5, `27` §7): 32 whole free blocks is never reached on a 61-region zone with 25 % headroom
   (0 passes). With v2's accounting the kernel's balance test carries the reserve's per-order view, so the requester's bill no longer
   waits on this; what was left is whether kcompactd should keep a *share* of a large zone whole proactively.
6. **The strict refusal's THP bursts** (`24` §3.2): one probe of 129 `MADV_HUGEPAGE` faults got 0 THPs with 2.6 GiB free, all 129
   refused in 88 ms; `mov_refused_strict` counts attempts, not faults, so the rate of such faults per hour was unknown, and whether a
   refused THP fault should fall to direct compaction before falling back was undecided.

Lineage, as in every note: the hygiene invariant, `defrag_mode` and the reclaim-storm fixes are Johannes Weiner's; the region as the
unit of accounting, fill-tainted-first and the refusal on the non-movable side are Rik van Riel's; the density invariant, the aging
result and the reallocation bounds are Martin Farach-Colton's; the contract and its proof are this study's. Items 4 and 6 are about
the two places where our kernel's own counters could still have hidden an error term — a walk that misses (the `misses` term, `10` §2
/ `ModelGaps.Sampled`) and a refusal whose requester-side cost was measured per attempt — and items 1, 2 and 5 are about the cost
readings that the recommendation of `27` §8 quotes.

## 2. Method

* **Same-batch rule** (`14` §6): every cost ratio below is within one host batch; containment counts are compared across batches.
  Host record per run (`host-start.txt` / `host-end.txt`, `host/host_record.sh`) and, for batch D, a 5-minute host log
  (`results/logs/wm18-D-host.log`: load, guests, kernel-build processes) because the alone run's claim is about the host.
* **Item 3** is a code reading plus a check of every recorded snapshot: the histogram's six buckets summed against `/proc/pagetypeinfo`'s
  typed-block count (Unmovable + Reclaimable + HighAtomic) of the same zone in the same snapshot, over every `steer1x*` run (1 322
  zone-snapshots), then one boot of a kernel with the code (the debug build of item 4 carries patches 1–12 and therefore patch 3's
  histogram).
* **Item 4** adds instrumentation, not behaviour, on two debug branches off the series (`walkhist-steer4` on the `steer-oct2026` tip,
  `walkhist-steer10rd` on the `steer-rd` tip; builds `linux-steer4wh`, `linux-steer10rdwh`): every steered pick's two-ended walk records
  its step count in a log2 histogram split by outcome (buddy found / cap hit), and per bucket of how many buddies of the chosen
  region the exact index said the walked list held at that moment ("targets"): walks, misses, steps and the area's `nr_free`
  summed. Three new lines in debugfs `steer` (`walk_hist_found`, `walk_hist_missed`, `walk_targets`), read by `host/walk28_table.py`
  from the snapshots and the phase-A samples. One 64 GiB batch, the control and v2 side by side (arms `steer4whagecap-64g`,
  `steer10rdwhagecaprsv32wmstrictacct-64g`, `host/big_batch.sh` with `KERNEL=` the debug stems, `guest/suite_big26.sh`).
* **Item 6** adds, on the v2 debug branch only, four per-request counters next to `mov_refused_strict`: `mov_refused_hi_ok` /
  `mov_refused_hi_fail` (movable requests of order ≥ pageblock order — the THP faults — that met the strict refusal at least once and
  then succeeded / failed) and `mov_refused_lo_ok` / `_fail` (the same below pageblock order); a `task_struct` bit set at the refusal
  and read at the exit of `__alloc_frozen_pages()`. The rest of item 6 is read from the existing traces: the phase-A samples of
  `24`'s 24 h pair (96 samples with a 129-fault probe each and the `thp_fault_*` deltas around it), the 12 samples of each v2 run
  of `27`, and — new here — v2 under `18` §8's `lat` sampler (`guest/suite_wm28.sh` = `suite_wm26.sh` + the `lat` token: 128 ×
  2 MiB `MADV_HUGEPAGE` faults every 300 s of the churn), run beside the second-run pair of item 1.
* **Items 1, 2 and 5** are runs of existing arms and a decision from existing data; their method is `27` §3 and `18` §2.

## 3. Item 3 — the `nm_fill` histogram counts every typed block; the reading that doubted it mixed two views of taint

Patch 3 (`steer-wm` 0003, the R3 packing prototype) keeps `zone->block_free[b]`, the free pages of every pageblock of the zone, and the
debugfs `steer` file prints, per zone, a histogram of the **non-movable-labelled** blocks by their free pages (`0 | 1–127 | 128–255 |
256–383 | 384–511 | 512`, plus `free_in_nm`, the free pages inside such blocks). The code (`mm/page_alloc.c` on `steer-wm` at
patch 14, `block_free_adjust()` and the loop in `steer_show()`):

* `block_free[]` is sized for the whole zone (`mm_init.c`: `block_free_n` = blocks from the zone's first pageblock to its last) and
  adjusted in `__add_to_free_list()` and `__del_page_from_free_list()` for every buddy of every order — a buddy above pageblock
  order adds `pageblock_nr_pages` to each block it spans. Nothing is skipped by type: the array is exact for every block, typed or not.
* The histogram loop walks every block of the zone under `zone->lock` and **skips the blocks whose migratetype is not Unmovable,
  Reclaimable or HighAtomic** (`steer_mt_nonmovable()`); it is a histogram of *typed* blocks by construction.

What the snapshots say (`host`-side check, 2026-11-18, every `results/steer1[0-4]*/run*/snap/*.txt`): in **1 322 zone-snapshots** the
six buckets sum to `/proc/pagetypeinfo`'s Unmovable + Reclaimable + HighAtomic block count of the same zone **exactly in 1 315** and
within +1 to +3 in the other 7 — all seven at `pA-aged`, `p1-slab` or `p2-proc`, where the two files are read a few hundred
milliseconds apart while claims are happening (debugfs first, `pagetypeinfo` later: the histogram is the larger count each time). The
run the item named reads, at `p1-slab`: `zone DMA nm_fill: … 512:10` (10 Unmovable blocks in `ZONE_DMA`, all wholly free, 5 120 free
pages — `pagetypeinfo`: 10 Unmovable blocks, 5 Unmovable order-10 buddies) and `zone Normal nm_fill: 0:77 1-127:298 128-255:60 256-383:10
384-511:1 512:3 free_in_nm:38090` (449 blocks; `pagetypeinfo`: 190 + 259 = 449). The "10 of 581" was the DMA line read alone against
the two zones' label counts (`nm_blocks` 37 + 58 + 196 + 337 = 628 at that snapshot, 581 at another): **`nm_blocks` is the label view
of taint and counts Movable-labelled blocks whose content is memblock-reserved** (`steer_init_reserved()`: the boot taints of
regions 1, 3 and 8), which no histogram of typed blocks can contain. The "all zeros without the pack bit" is `ZONE_DMA` on the
`steer13agecap` run, whose DMA zone had **0 typed blocks** at every snapshot (`pagetypeinfo` agrees): the histogram is independent
of the pack bit (bit 2 only changes which buddy `pack_pick()` takes), and `block_free[]` is allocated and maintained on every
steering kernel since patch 3.

So the histogram **is** evidence, with its unit stated: typed blocks by free pages, both zones, a view that excludes the boot-reserved
Movable-labelled blocks and the pcp-held pages (a block whose last free page sits on a pcp list reads as full). Readers that want
the label or page_owner view keep `nm_blocks` and `region_taint.py`. Confirmed on a live kernel by the smoke boot of the
`steer10rdwh` debug build (patches 1–12 + 15 + the instrumentation), 2026-11-19: the histogram's bucket sum equals pagetypeinfo's
Unmovable + Reclaimable block count at every one of the five snapshots of the boot, exactly (§3.1).

### 3.1 Smoke boot

`steer10rdwhagecaprsv32wmstrictacct/runsmoke` (8 GiB, the production mix at scale 0.1 with a 120 s churn, 02:43–02:48 UTC, no
dmesg issue). At each snapshot the `ZONE_NORMAL` histogram against the same snapshot's `pagetypeinfo` (Unmovable + Reclaimable
blocks of the zone):

| snapshot | `nm_fill` buckets 0 / 1–127 / 128–255 / 256–383 / 384–511 / 512 | sum | pagetypeinfo typed blocks | `free_in_nm` |
|---|---|---|---|---|
| p0-boot | 84 / 11 / 8 / 42 / 1 / 2 | 148 | 134 + 14 = 148 | 15 744 |
| pA-aged | 74 / 15 / 24 / 26 / 74 / 13 | 226 | 174 + 52 = 226 | 55 124 |
| p1-slab | 78 / 115 / 220 / 13 / 4 / 1 | 431 | 431 | 49 482 |
| p5-before | 75 / 100 / 10 / 12 / 248 / 20 | 465 | 222 + 243 = 465 | 134 124 |
| p0-after-probe | 82 / 12 / 9 / 42 / 1 / 2 | 148 | 148 | 16 388 |

Five of five equal, with no read skew because the smoke run's snapshots fall at quiet points. `ZONE_DMA` reads `0` in every bucket
with 0 typed blocks in pagetypeinfo while its label view `nm_blocks` reads 37 / 0 / 48 for regions 1–3: those are the
memblock-reserved blocks `steer_init_reserved()` counts as taint by label, not typed blocks, and that is the whole difference between
the two views that the TODO entry had read as a gap. `block_free` is maintained for every typed block (patch 3's
`block_free_adjust()` runs on every free-list add and remove of a block whose type is in the index); the histogram loop skips
nothing, and the 1322 zone-snapshots of the existing runs agree with it to within the read skew of the three storm snapshots (§3).
The reader stays as it is; the unit goes into the README's token row.

## 4. Item 4 — the control's walk cap: why the production form's walk stays short, and when it does not

*(§4.1 is what the existing counters already said, §4.2 what batch A28 added on 2026-11-19, §4.3 batch W28's histogram of the same day and the decision.)*

### 4.1 What the existing counters already say

The per-snapshot deltas of `picks` and `walk_steps` on the A27 / `aged2` runs (`host/walk28_table.py`, which also reads the plain
counters) split `19` §4's means by phase:

| 64 GiB production mix | boot (p0) | the 3 h churn (Δ to pA-aged) | the storm and after (Δ to p5-before) |
|---|---|---|---|
| v2 (`steer10rdagecaprsv32wmstrictacct-64g/run1`): picks ; steps ; steps per pick ; misses | 528 ; 1 056 ; 2 ; 0 | 146 ; 62.5 k ; **428** ; 0 | **0 ; 0 ; — ; 0** |
| control (`steer4agecap-64g/run2`): picks ; steps ; steps per pick ; misses | 530 ; 1 060 ; 2 ; 0 | 145 ; 57.1 k ; **394** ; 0 | **60 ; 221 k ; 3 684 ; 49** |

The two means `19` §4 quoted — 87 and 383 steps per pick over the whole run — are not two walk lengths. Boot's 528–530 picks at 2
steps each (pfn-ordered lists, the boot region at the tail) dominate the production form's mean; the churn's 145–146 picks walk
**394–428 steps per pick on both kernels**, with 0 misses on both; and the whole difference is the storm, where the control made 60
picks of 3 684 steps each (49 at the cap) and **the production form made none**. The production form's non-movable requests in the
storm did not fall back at all: the reserve rule keeps the tainted region 61's whole free blocks on the non-movable lists un-split by
movable requests (`27` §7: ≈ 172 whole free blocks above r idle there after the churn), so the Unmovable and Reclaimable requests of
the storm were served from their own lists and `__rmqueue_claim()` was never entered. On the control, movable requests had taken
those blocks apart (no R5), the storm's requests fell back to the 14 k-entry Movable order-10 list with few region-61 buddies on it,
and the walk missed. The histogram of W28 (§4.3) was run to confirm the shape (the churn's walks should be the same distribution on both
kernels; the control's storm walks should sit in the `≥ 4096` bucket with few targets on the list) — it did, with one correction to
the "reserve rule" half of this reading.

### 4.2 The miss term on the first form: batch A28's `steer10agecaprsv32wmstrict-64g/run4`

`19` §4 read the production form's 0 misses at 64 GiB as a consequence of the reserve rule ("the reserve keeps what the walk is
looking for where the walk looks") and the control's 51 misses as the sampled-oracle term made visible by the zone's size. A28's
first-form run shows that the first half of that reading was three runs' luck and the second half applies to the first form too.
The kernel `steer10` (patches 1–10) has the same `steer_pick()` as the control: the exact index chooses the region, the two-ended walk
capped at `vm.steer_scan` = 4096 looks for one of that region's buddies on the fallback list, and a miss takes the list head blind —
a fresh claim counted unforced. R4 on the non-movable side (patch 12: a miss is refused, `nm_walk_refused`, and the request goes on
to a lower order or to reclaim) is in v2's kernel `steer10rd` and not in `steer10`.

What happened in `run4`, from the 900 s sampler (`age/sample-*.txt`) and the phase snapshots:

1. **The first anon round took region 61's typed whole free blocks down to the reserve.** At t = 77 s region 61 had 448 typed
   blocks (`nm_blocks`), as in every other run; at t = 981 s it had 310, and 308 from then on. `run3` and v2's `run2` kept 450 / 448
   throughout. In that window `run4`'s movable side was under more pressure than `run3`'s (allocstall_movable 2827 against 1570, THP
   fallback 1451 against 552, direct compaction stalls 7581 against 3751, picks whose head lay in a tainted region 19.6 k against
   10.3 k), the zone's whole free blocks outside the reserve fell to the floor (`steer_blocks_low`: the watermark pass ran 27 times by
   t = 981 s and 337 times over the churn, gaining 1071 blocks inside tainted regions and 5097 in clean ones; `run3`: 0 passes, avail
   980 at the same sample), and the movable fallback took region 61's typed whole free blocks above r — the contract allows it: the
   movable side must leave r whole blocks in a tainted region and may use the rest. The region ended the churn with 409 whole free
   blocks, 376 of them Movable-labelled, 33 typed — the reserve, and nothing above it.
2. **The storm's non-movable demand then had to come through the walk.** Phase 1 needed 37 whole-block picks (`picks` 674 → 711;
   0 in `run3`, `run1`, `run2`, whose typed free space inside region 61 was intact). Each pick chose region 61 (the exact index said
   it had 293–409 free buddies of the order asked for — `index_check ok`), the walk had to find one of them among 14.6 k entries
   of the Movable order-9 / order-10 lists, and it missed 13 times: 104.5 k steps for 37 picks, **2 825 steps per pick** (the churn's 672
   picks: 80 steps per pick), against `19`'s 383 for the control's storm. The 24 walks that found a buddy averaged ≈ 2 100 steps.
3. **Each miss opened a region.** 11 of the 13 misses took a list-head buddy in a clean region (two misses took a head inside a
   tainted region); the pick's packing rule then chose region 61 again for the next request (it is the fullest region above its
   reserve), the walk missed again, and the sequence ran until the storm's demand was met: 11 regions opened in 240 s, each
   holding 2 blocks (one order-10 buddy) at the end, region 60 six.

Why a free-list walk misses with 293 targets on a 14.6 k-entry list: the list is in free-time order and a region's buddies are freed
together (the anon rounds release a region's content in one sweep), so they sit as a cluster, not spread uniformly; a walk that covers
8 192 entries from the two ends misses the cluster whenever it lies in the middle third, as a block, which is why the storm's walks
either found in ≈ 2 000 steps or hit the cap — the all-or-nothing pattern W28's histogram (§4.3) is built to show. The churn's 80
steps per pick are the other regime: a pick that follows a free closely finds the buddy near a list end.

What this means for the bound and for item 4: the bound held (tainted 15 ≤ 4 + 0 + 13 + 0), the term that paid it is `misses`, and
the first form pays it exactly as the control does once its typed free space is spent — the exact index removes the *choice* error
(which region) but not the *find* error (where on the list), and that is a property of the capped walk at this zone size, not of the
rule set. v2 ran the same storm in the same batch with 0 picks (its region 61 kept 448 typed blocks: under the accounting kswapd
reclaimed 5.75 M pages in the churn against `run4`'s 0.35 M and the pass ran 10 times, so the typed free space the storm needed was
still there) and, had a walk missed, patch 12 would have refused it instead of opening a region. The miss term is zero on v2 by
construction, not by the reserve rule; on the first form it is zero while the storm's demand fits the typed free space and 11 when it
does not. `19` §4 carries a dated addendum to that effect.

### 4.3 Batch W28: the `walk_steps` histogram on both kernels in one batch, and the decision

**Setup.** The debug patches of `kernels/walkhist-debug/` (on the control's tip `564da71f365b` and on v2's tip `caef0f79dac4`;
kernels `steer4wh`, `steer10rdwh`) add three lines to the debugfs `steer` dump: `walk_hist_found` and `walk_hist_missed` (steps per
non-movable pick in 14 log₂ buckets, by outcome) and `walk_targets` (per bucket of the exact index's count of the chosen region's free
buddies of the asked order on the walked list — 0, 1, 2–3, …, ≥ 64: walks, misses, steps, list length), plus the per-request refusal
outcomes of §6.3 on v2's kernel. Two 64 GiB guests in one batch (`big_batch.sh W28`, `suite_big26.sh`, 0 other guests at launch),
2026-11-19 08:16–11:38 UTC. The instrumentation changed nothing measurable: the control went 3 → 40 fresh claims (37 unforced, 38
regions opened in the label view, 22 of 64 clean by page_owner, hugetlb probe 10 → 20 of 31), as `19`'s two control runs did; v2 went
2 → 2, 60 clean, 31 of 31 — v2's plain runs. Reader: `host/walk28_table.py` (the full table and the per-sample series are in
`28-measurement-opens-tables.md`).

| phase (Δ) | control `steer4wh`: picks ; misses ; steps per pick | control: found walks by length ; targets on the list ; list length | v2 `steer10rdwh`: picks ; misses ; steps per pick | v2: found walks by length ; targets ; list length |
|---|---|---|---|---|
| boot (p0) | 528 ; 0 ; 2 | all 528 in 2–3 ; ≥ 64 targets for 402 of them (the boot region) ; 15.0 k | 530 ; 0 ; 2 | all 530 in 2–3 ; same ; 15.0 k |
| the 3 h churn | 154 ; 0 ; 369 | 150 in 256–511, 2 in 64–127, 1 in 128–255, 1 in 1 k–2 k ; 147 with ≥ 32 targets, 7 with 1–7 ; 8.1–10.2 k (0.65 k for the 1–3-target walks) | 144 ; 0 ; 396 | all 144 in 256–511 ; 31 with 32–63 targets, 113 with ≥ 64 ; 7.7–10.1 k |
| the storm (240 s) | 63 ; **60, all at the cap**, taken blind: `claim_fresh` 3 → 40 | 3 found (128–255, 512–1 k, 1 k–2 k: 710 steps mean) with 8–15 targets on 13.6 k ; **the 60 misses: all with 4–7 targets on 13.5 k** | 62 ; **29, all at the cap, all refused** (`nm_walk_refused` 29, `claim_fresh` 2 → 2) | 33 found: 9 with 8–15 targets at 1 605 steps (lists 6.6 k mean), 16 with 16–31 targets at 177 steps (0.73 k), 7 with 32–63 at 57 steps (0.74 k), 1 with 1 target at 2 steps (0.74 k) ; **the 29 misses: all with 4–7 targets on 13.9 k** |
| after the storm | 0 | — | 0 | — |

What the histogram says:

1. **The churn's walks are one distribution on both kernels**: every found walk but four sits in the 256–511 bucket (150 of 154 on the
   control, 144 of 144 on v2), 0 misses, the chosen region (61) holding ≥ 32 of its buddies on a list of 8–10 k entries. All of them
   fall in the first 900 s sample (the first anon round and the compile loop's start; region 61's typed label count goes 156–160 at
   boot → 448 by t ≈ 77 s in every run: 144–154 order-10 picks × 2 blocks). `19` §4's "87 against 383 steps per pick" were therefore
   not two walk lengths: 87 is the boot's 530 two-step walks diluting the churn's 400 when the storm adds no picks, 383 the control's
   60 capped storm walks added on top. The question `19` §4 left — whether the production form's walk is short because the deferred
   buddies sit at the list ends or because the reserve keeps them at pageblock order — has a third answer: in the churn it is not
   shorter at all, and in the storm (next point) it is not shorter either.
2. **The storm's walks miss or find by the number of the region's buddies on the walked list, on both kernels alike.** With 4–7 targets
   on the 13.5–13.9 k-entry list — the order-10 Movable list, 13 954 entries at boot (`19` §4, A28) — **89 of 89 walks hit the cap**
   (60 on the control, 29 on v2); with ≥ 8 targets, 12 of 12 found, in 710–1 605 steps; on the ≈ 730-entry list — the order-9 Movable
   list, 652 at boot — 24 of 24 found within 2–177 steps. A 4 096-step walk reads 29 % of a 13.9 k list; had the 4–7 buddies been placed
   independently, the chance of missing all of them would be 0.71⁴–0.71⁷ = 25–9 %, and 89 of 89 is not that: the region's buddies sit
   together in the part of the list the walk does not reach (freed together, in free-time order), and the storm's repeated walks over
   the same standing list miss the same cluster again — §4.2's all-or-nothing pattern, now with its determinant: misses at 4–7
   targets, finds at ≥ 8. So the `19` §4 sentence "the reserve keeps what the walk is looking for where the walk looks" is wrong: v2's
   walk, once the storm made it run, missed exactly as the control's did.
3. **Everything that differs between the kernels happens after the miss.** The control takes the list head: 37 regions opened, each
   with 2–6 typed blocks at the end (`nm_blocks` of p1-slab), region 61 gaining 6. v2 refuses (patch 12, `nm_walk_refused` 29 =
   `walk_miss` 29) and the request moves to the next lower order, whose ≈ 730-entry list the same walk searches to the end and where it
   finds a region-61 buddy in 2–177 steps: 0 regions opened, region 61 gaining 36 typed blocks (342 → 378). The find error is paid in
   steps — 4 096 per miss, 119 k in the storm, a few hundred microseconds of list walking in total — and not in regions.
4. **Why v2 needed the walk here and not in A28.** At the churn's end region 61 held 342 typed blocks on this run against 448 on A28's
   `run2`: the movable side had taken 106 typed whole blocks above the reserve during the churn (which the contract allows), so the
   storm's typed demand exceeded the typed free space and 62 requests fell back. Which runs need the walk in the storm is the movable
   side's pressure in the first anon round — that is the run-to-run variation behind A28's `run4` (first form: 13 misses, 11 regions)
   and the three first-form runs before it (0 picks): the first form pays the miss term in some runs, v2 in none.

**Decision (item 4).** `vm.steer_scan` stays at 4 096 and the control stays a control. Scaling the cap to the list's length would make
the control's find error zero at this size (14 k steps instead of 4 096, the cost of a miss × 3.4) and would still be Rik's budgeted
scan in another coat: a budget that holds at one zone size and not at the next. The production form does not need it: patch 12
turns a miss into a refusal, the request is served at the next order from the region the index chose, and the bound's `misses` term is
zero by construction, which is what the kernel's `nm_walk_refused` witnesses for the refinement. A per-region free list — the exact
index is already per region, so the natural next structure is the buddies of each region on their own list, making the find exact and
the walk unnecessary — is the right change if the walk's cost ever matters; at 64 GiB it is 119 k steps per storm, and it does not.
Recorded in `TODO.md` as a design option, not an open item. What this adds to the lineage: Johannes's hygiene gives the typed lists the
walk falls back from, Rik's budgeted scan is what the capped walk still is, and the contract's R4 on the non-movable side is what makes
the budget's failure harmless — the sampled-oracle miss of `ModelGaps.Sampled` refused rather than counted.

## 5. Item 5 — the watermark's unit: a decision

**Decision: the kcompactd watermark stays an absolute count in the reserve's unit (`vm.steer_wm_blocks` = 32 whole free pageblocks
outside the tainted regions' reserve), and no proactive "share of the zone" is added to the production form.** Reasons, from the
data in hand:

1. **The watermark holds nothing of the bound; its job is the requesters' supply near exhaustion.** `18` §10: at every `wm_blocks`
   from 8 to 64, with every trigger and defer, the containment is identical (0 fresh claims over the churn, boot + 1, 5 clean
   regions, 0 breaches); the watermark is a cost knob for kcompactd and a THP-supply knob for the requesters, nothing in the
   contract's three rules depends on it. A share rule would change the daemon's budget, not the bound.
2. **The unit is already proportional in the quantity that matters: it is r.** The watermark refills what the reserve protects —
   32 whole blocks is one region's reserve — so "the zone is at the watermark" means "the clean regions' whole blocks are gone and
   one reserve's worth of movable whole blocks can still be made from fragments". On 8 GiB (`ZONE_NORMAL` 2 560 blocks) that is
   1.25 % of the zone, on 64 GiB (31 232 blocks) 0.10 %: the *share* fell with N, the *unit* did not, and neither did the thing the
   requesters need, a whole block when the head of their list is protected. A share of the zone (say 1.25 % → 390 blocks at
   64 GiB) would make the pass run on a zone that still has 13–43 GiB free and hundreds of whole clean blocks (`19` §5: `avail` never
   below 28 k of 29.8 k blocks on the production mix) — compaction with nothing a requester is waiting for.
3. **v2's accounting makes the kernel's own balance test, not the pass, react when a requester actually lacks a whole block it may
   take** (`27` §5, §7): on the 64 GiB production mix the pass still runs once (`avail` ≈ 28.8 k), but `pgdat_balanced()` and
   compaction's suitability and finish tests see only the whole blocks a movable caller may take, kswapd runs 162 balance passes and
   wakes kcompactd 155 times, and the requester's bill reads as the control's (direct reclaim 0.010×, stalls 0.008×, failed direct
   compactions 0.017×, THP fallback 9 in 22.6 M). On the 64 GiB memory-full pilot the same mechanism runs 14.4 k balance passes and
   11.6 k kcompactd wakes at 10.1 s of kcompactd CPU (the first form's proactive compaction cost 31.5 s there) and removes the
   requester's bill to two decimals. This is Johannes Weiner's `defrag_mode` loop with the reserve's per-order view — the daemon
   works exactly when and where a requester could not be served — and it is what a proactive share would have been for.
4. **A proactive share already exists upstream and is paid on every kernel alike**: `vm.compaction_proactiveness` (20 by default)
   makes kcompactd keep the zone's fragmentation score below a threshold that *is* a share of the zone; at 64 GiB it cost 23.1 s /
   3 h on the production form, 14.9 s on the control and 23.7 s on Rik's tree (`19` §5, `compact_daemon_wake` 0 — none of it was ours).
   Adding a second share-based trigger inside the steering code would duplicate it with a different unit.
5. **The absolute floor is reached where it should be.** The 64 GiB pilot's second run (`19` §10) reached the 32-block floor in its
   first anon rounds (11 passes, 151 blocks compacted, the reserve refilled, then quiet) at no visible cost; the 8 GiB production
   mix is at the floor continuously (21–22 k passes per 3 h, 183–195 s of kcompactd, `14` §3.3) because 32 blocks is 64 MB of a zone
   that is regularly down to its last few hundred MB. Both are the unit doing what it is for. *Added 2026-11-19 (A28, §4.2):* the
   64 GiB production mix reached the floor too, in the first form's fourth run — 337 passes in the churn, 1 071 blocks gained inside
   tainted regions and 5 097 in clean ones, 17.5 s of kcompactd against 18.1 s in the run with 0 passes — and the pass is not what
   opened that run's 11 regions (the capped walk is, §4.2); the floor was reached because the anon round spent the whole blocks,
   which is the case the unit is for, and a share-based trigger would have run the pass for the whole 3 h instead.

What this closes and what it leaves: `19` §5's and `27` §7's item is **closed as decided**: the watermark's unit is r, absolute, and
the proactive share is `compaction_proactiveness`'s, outside the series. Left open, as a daemon-budget question for a deployment
rather than for the contract: whether `vm.steer_wm_blocks` should default to a *multiple* of r on zones with many tainted regions
(it refills one reserve at a time), which `18` §3 bounded in cost (kcompactd CPU monotonic in the setting, −16 … +16 % between 8 and
64) and which no run so far has needed. Nothing for the model: the watermark and kswapd are outside `KStep` (`26` §8, `27` §8 item 5).

## 6. Item 6 — the strict refusal's THP bursts: how often, and whether to compact before falling back

### 6.1 Refused THP faults per hour, from the traces

`mov_refused_strict` is incremented once per `rmqueue()` call that met the refusal: a THP fault that is refused in the fast path
tries each zone of its zonelist, then the slow path's retries, so the counter is many attempts per fault; and many refused attempts
belong to requests that then succeed (another zone, a compacted block). The samples give the ratio directly (`thp_fault_fallback`
delta against `mov_refused_strict` delta over the same 15 minutes):

| run (production form unless stated) | samples | refusals (attempts) | THP fallbacks | attempts per fallback | fallback share of faults | per-15-min fallbacks: min / median / max |
|---|---|---|---|---|---|---|
| `24` 24 h pair, strict (`steer10…strictlongcreep60/run1`) | 96 | 3.93 G | 39 476 | 99 650 | 0.089 % | 54 / 420 / 717 |
| `24` 24 h pair, control (`steer4agecaplongcreep60/run1`) | 96 | — | 33 683 | — | 0.076 % | — |
| 8 GiB production mix, first form (`run27`, V27A) | 12 | 234.8 M | 2 294 | 102 k | 0.049 % | 82 / 233 / 299 |
| 8 GiB production mix, **v2** (`acct/run1`, V27A) | 12 | 223.5 M | **282** | 792 k | **0.006 %** | **1 / 26 / 45** |
| 8 GiB production mix, control (`steer4agecap/run3`, `run4`, `lat/run1`, `18` batches B/C) | 11 each | — | 2 271–2 425 | — | 0.045–0.054 % | 88–152 / 210–226 / 281–333 |
| 64 GiB production mix, first form (`run3`, A27) | 12 | 431 k | 5 393 | 80 | 0.026 % | 0 / 402 / 1 142 |
| 64 GiB production mix, **v2** (`acct-64g/run1`, A27) | 12 | 7 548 | **9** | 839 | 0.00004 % | 0 / 0 / 9 |
| 8 GiB memory-full pilot, first form / v2 (V27P) | 10 | 192 M / 150 M | 15 942 / 12 067 | 12.1 k / 12.5 k | 2.50 / 1.86 % | 631 / 2 038 / 2 723 vs 395 / 1 483 / 1 838 |
| 64 GiB memory-full pilot, first form / v2 (P26b) | 10 | 23.0 M / 6.1 M | 130 427 / 1 191 | 176 / 5 159 | 4.46 / 0.036 % | 5 994 / 11 778 / 22 585 vs 18 / 101 / 300 |

Read per hour on the 8 GiB production mix: the first form falls back on **≈ 760 THP faults per hour**, the control in the same batch
(`18` B/C, `24`) on 760–810 and 1 400 per hour — i.e. the first form's THP fallbacks are the mix's own (the control has no refusal
and the same rate), and the refusal's *excess* over 24 h is 39.5 k − 33.7 k ≈ 5.8 k faults, **≈ 240 per hour**, 0.013 % of the
1.85 M faults the mix makes in an hour — a number inside the two arms' per-hour spread (0.06–0.09 % vs 0.05–0.13 %, `24` §3.2).
Per attempt, the counter is useless as a requester-cost measure: ≈ 100 000 refused attempts per fallback on the 8 GiB mix, 80 at
64 GiB, 5 000 at the 64 GiB pilot under v2 — the ratio moves four orders of magnitude with the geometry and the form, because an
attempt is cheap and most refused requests are served elsewhere. **The per-request counters of the debug branch are the right
instrument** (§6.3, batch W28: `mov_refused_hi_ok / _fail`).

The burst `24` §3.2 caught — 129 of 129 probe faults refused in 88 ms at h 16.4, `thp_fault_alloc` Δ 0 — is one sample of 96 on the
first form; the 36-sample `lat` run of `18` §8 (same form, 3 h) has **0 samples with a fallback** against the control's 2 (35 and 17 of
129). The shape is the first form's signature: a request refused in the fast path enters the slow path, whose compaction
*suitability* test (`compaction_suitable()` → `__zone_watermark_ok()` at the requested order) counts the reserve's whole free blocks
as supply and returns `COMPACT_SUCCESS` without compacting, the retry is refused again, and the fault falls back in under a
millisecond — 0.68 ms per fault in that burst, far too fast for a compaction pass. That is exactly the test v2's accounting changes.

### 6.2 Does the burst still occur under v2?

With v2 (`vm.steer_wm_account = 1`): the watermark check a movable caller runs — in `get_page_from_freelist()`, in
`compaction_suitable()` and in `__compact_finished()` — counts only whole blocks it may take, so a refused THP fault's direct
compaction **runs instead of returning early**, and kswapd's balance test is false until a usable whole block exists. The runs say
so in the counters: on the 8 GiB production mix the direct-compaction *successes* are equal (17.5 k vs 17.7 k) while the failures
fall 0.71× and the THP fallbacks 0.12× (2 294 → 282 in 3 h, **≈ 94 per hour, a tenth of the control's own rate**); at 64 GiB the
successes rise 30× (0.42 k → 12.7 k), the failures fall 0.017× and the fallbacks go from 5 393 to **9 in 3 h**. Per 15-minute sample
v2's worst reading on the 8 GiB mix is 45 fallbacks (the first form's 299, the control's 281–333): a 129-fault burst would have shown as
a sample of ≥ 129 and there is none. The direct check — v2 under the `lat` sampler, 36 probes of 128 faults during the churn — is
batch V28A's third guest (§6.3), and the per-request residue at 64 GiB is W28's (§6.3).

### 6.3 Per-request counters and the `lat` run

The debug kernel of §2 counts the *outcome per refused request*: a task that was refused by the strict rule at least once on its way
through `__alloc_frozen_pages_noprof()` is counted once when the request completes, by order class (`hi` = pageblock order and above,
the THP fault; `lo` = everything smaller) and by result (`ok` = a page was returned, `fail` = NULL): `mov_refused_hi_ok`,
`mov_refused_hi_fail`, `mov_refused_lo_ok`, `mov_refused_lo_fail`. `mov_refused_strict` stays the per-attempt count. A
refused THP fault that "falls back" is `hi_fail`; §6.1's traced fallbacks are the mix's whole fallback count, refused or not.

**Smoke boot (8 GiB, 120 s churn, v2 debug kernel):** 3.78 M attempts refused at the end of the churn for 1.89 M + 289 requests —
**2.0 attempts per refused request** — and not one failed: `hi` 289 ok / 0 fail, `lo` 1.89 M ok / 0 fail. Every refused THP fault of
the smoke run got its huge page from the fast path's next attempt or from the slow path. The series sample at the second
minute of the churn reads 462.7 k attempts for 186 + 231.3 k requests, the same ratio.

**64 GiB production mix (batch W28, 3 h churn, v2 debug kernel `steer10rdwhagecaprsv32wmstrictacct-64g/run1`):** over the
10 831 s churn, 6 573 refused attempts for 5 270 refused `hi` requests — 1.25 attempts per refused request, 1 752 refused requests
per hour — of which 5 059 got their page and **211 failed: 70 per hour**. `lo`: 0 attempts refused in the whole run (the smoke run's
1.89 M `lo` refusals were an 8 GiB memory-full churn; at 25 % headroom no small-order movable request reached the fallback in 3 h).
Of the 211 failures at most 2 were THP faults: vmstat's `thp_fault_fallback` went 0 → 2 in the churn (22.86 M THP faults allocated;
the control in the same batch 39 fallbacks), so 209 were other `order ≥ 9` movable requests that fail silently and retry smaller —
page-cache large folios (readahead up to order 9 under `__GFP_NORETRY`) in a mix that writes and drops a page-cache file every
cycle. Per 900 s sample the refused `hi` requests run 200–885, the failures 8–40; nothing approaches a 129-fault event, and the
sampler's own THP fallbacks are 0–2 per sample. After the churn the storm, proc, net and cache phases add 0 refusals and 0
fallbacks; the probe phase adds 11 080 attempts, 1 289 `hi` ok, **707 `hi` failed and 353 THP fallbacks** (`compact_fail` + 1 061,
`allocstall_movable` + 354) — with 31 GiB of the 61-region zone pinned in the hugetlb probe's pages (31 of 31 got; the control's
probe got 10, pinned 10 GiB, and its THP probe fell back 0 times): the memory-full artefact of the probe, not the mix, and the
residue §6.4 names — refused faults that fail after a real compaction attempt when half the zone is pinned.

**The `lat` sampler under v2 (batch V28A's third guest, `steer10rdagecaprsv32wmstrictacctlat/run1`):** 36 samples of 128 × 2 MiB
`MADV_HUGEPAGE` faults every 300 s of the 3 h churn. THP success 1.000 in every sample (min = median = 1.000), 0 sampler
fallbacks of 6329 sampler faults; fault latency p50 / p90 / p99 medians over the samples 113 / 160 / 1013 µs; the worst sample
p99 4454 µs at t = 90 min, the worst 128-fault total 39 ms (median 20 ms). `18` §8's pair, in its own batch, read 107 / 140 / 1143 µs
and a worst total of 34 ms for the first form and 109 / 153 / 1191 µs, 52 sampler fallbacks and 168 ms for the control; the three
are not one batch, and the latencies are host-sensitive, so the reading is "v2 within the first form's envelope, no sampler
fallback", not a ratio. The 129-fault burst of `24` §3.2 happened at hour 16.4 of a 24 h run on the first form; 36 samples over 3 h
cannot see an hour-16 event, and §6.2's per-15-min fallback counts of the 3 h runs (max 45 on v2) are the evidence that it did not
happen inside the window measured here. Containment of the `lat` run: 0 → 1, 3 of 8, 5 clean, 0 breaches — the sampler's 4.6 k extra
huge-page faults changed nothing.

### 6.4 Decision: should a refused THP fault fall to direct compaction before falling back?

**It already does, by its gfp, and v2 is what makes that compaction real; no new fallback step is added.** A `MADV_HUGEPAGE`
fault under `transparent_hugepage/defrag = madvise` (the guests' setting and the upstream default) allocates with
`GFP_TRANSHUGE_LIGHT | __GFP_DIRECT_RECLAIM` and without `__GFP_NORETRY` (`vma_thp_gfp_mask()`); `__alloc_pages_slowpath()` runs
direct compaction *before* direct reclaim for such a costly order (`compact_first`), then reclaim, then the compaction retries of
`should_compact_retry()`. The first form's refused faults went through that path and came out empty in a millisecond because
compaction's suitability test saw whole free blocks — the reserve's — and declared the zone fit; the fault fell back not for lack of a
compaction step but because the step was told it was not needed. Patch 15's accounting corrects the test (`steer_account_avail()` in
the suitability and finish tests and in `__zone_watermark_ok()`), and the counters above show compaction working for those requests
under v2. Adding a forced compaction round at the refusal site would therefore duplicate the slow path for the first form and be a
no-op for v2; the right fix was the accounting, which is in the form. What remains measurable is the residue — refused requests that
fail after a real compaction attempt — and that is `mov_refused_hi_fail` (§6.3).

## 7. Items 1 and 2 — the second runs and the alone run (addenda in `27` §10 and `18` §9)

### 7.1 Item 1 — second same-batch pairs of the production mix (V28A at 8 GiB, A28 at 64 GiB)

`27` §6 and §7 compared production form v2 with the first form on the 3 h production mix once at each size and named the readings
that wanted a second run: kswapd reclaim 4.4× (17.8 M pages in 3 h), phase 4's memcg kills 17 against 10, and whether the redirect
arm's `walk_miss` 35 = `nm_walk_refused` 35 of `26` §9 recurs anywhere in v2. The second pairs ran in the same host batch as each
other (V28A: 2026-11-19 02:49–06:07 UTC, three 8 GiB guests — first form `run28`, v2 `run2`, v2 + `lat` sampler `run1` — beside four
other 8 GiB guests at 1-min load ≈ 35; A28: 04:54–, two 64 GiB guests). The full rows are in `27`'s tables file (batches V27A and
A27 now carry both pairs); the dated addendum is `27` §10.1.

**8 GiB (V28A), first form `run28` → v2 `run2`, with the first pair (`run27` → `run1`) in brackets:**

| reading | first form | v2 | ratio | first pair |
|---|---|---|---|---|
| fresh claims churn → end (forced) ; regions tainted by page_owner, end ; clean of 8 ; breaches ; guard refusals ; `walk_miss` ; `nm_walk_refused` | 0 → 1 (1) ; 3 ; 5 ; 0 ; — ; 0 ; — | 0 → 1 (1) ; 3 ; 5 ; 0 ; 0 ; 0 ; 0 | identical | identical |
| churn work, compiles | 130 728 | 127 456 | 0.98 | 0.99 |
| THP faults at churn: fallback / allocated | 2.0 k / 4863 k = 0.04 % | 0.2 k / 4748 k = 0.004 % | 0.10 | 0.12 |
| allocstall, run | 4428 | 1207 | 0.27 | 0.35 |
| direct compaction: success / fail (churn, k) | 16.6 / 5.2 | 16.8 / 2.1 | 1.01 / 0.40 | 1.01 / 0.71 |
| pgsteal direct / kswapd, churn (M) | 1.1 / 6.2 | 0.5 / 19.5 | 0.45 / **3.1** | 1.2 / **4.4** |
| kswapd CPU s churn ; pageoutrun run | 0.9 ; 879 | 2.6 ; 2619 | 2.9 ; 3.0 | 4.4 ; 4.2 |
| kcompactd CPU s churn ; wm passes | 200.9 ; 21 629 | 183.5 ; 21 594 | 0.91 ; 1.00 | 1.01 ; 1.04 |
| kswapd wakes from refusals ; wm denials | — | 257 585 ; 2.99 M | | 278 593 ; 3.30 M |
| memcg OOM kills, phase 4 | 11 | 15 | | 10 → 17 |
| THP probe p99 at the end, µs | 141 | 120 | | 79 → 87 |

What reproduces and what does not:

* **Containment is identical for the fourth time on this mix** (the two pairs, and the `lat` run: 0 → 1, 3 of 8 by page_owner, 5 clean,
  0 breaches, `index_check ok`). `walk_miss` and `nm_walk_refused` are 0 on every v2 run; `26` §9's 35 = 35 belonged to the redirect
  arm, which is not v2, and does not recur.
* **The requester's bill falls again, by about the same factors**: THP fallback 0.10× (0.12×), stalls 0.27× (0.35×), failed direct
  compactions 0.40× (0.71×), successes equal. Direct reclaim is within noise (0.45× here, 1.2× in the first pair: 0.5–1.1 M pages
  on either form).
* **kswapd reclaim 3.1× (4.4×)**: v2's kswapd reclaims 15–20 M pages in 3 h on the three v2 runs of this mix (17.8, 19.5, 15.2 M) against
  4.0–6.2 M on the first form, at 2.2–2.6 s of CPU. The ratio is 3–4× and the absolute volume is stable; it is the accounting making
  the balance test false until a usable whole block exists (`27` §2.1), paid at well under 1 % of one CPU.
* **memcg kills 15 against 11 (17 against 10)**: the direction repeats (v2 13–17 on three runs, first form 10–11 on two), the spread
  is wide; these are phase 4's cgroup kills under a memcg limit (`19` §10), not allocator failures, and no run of either form fails an
  allocation.
* kcompactd CPU equal or lower on v2 (0.91×, 1.01×); churn throughput equal within 2 %.

**64 GiB (A28, 2026-11-19 04:54–08:16 UTC, two 64 GiB guests beside three 8 GiB guests of V28A), first form `run4` → v2 `run2`,
with the first pair (`run3` → `run1`, batch A27) in the last column:**

| reading | first form `run4` | v2 `run2` | ratio | first pair (`run3` → `run1`) |
|---|---|---|---|---|
| fresh claims churn → end (forced) | 2 (2) → **13 (2)** | 2 (2) → 2 (2) | | 2 (2) → 2 (2) on both |
| regions tainted at the end, label / page_owner, of 64 ; clean by page_owner, all / `ZONE_NORMAL` | **17 / 15 ; 49 / 47** | 6 / 4 ; 60 / 58 | | 6 / 4 ; 60 / 58 on both |
| `walk_miss` ; `nm_walk_refused` ; breaches ; `index_check` | **13** ; — (no R4 on this side in `steer10`) ; 0 ; ok | 0 ; 0 ; 0 ; ok | | 0 ; — / 0 ; 0 ; ok |
| churn work, compiles | 195 915 | 194 943 | 1.00 | 189 916 → 192 233 |
| THP faults at churn: fallback / allocated | 3.8 k / 22 669 k = 0.017 % | 0.1 k / 22 523 k = 0.0004 % | 0.03 | 0.028 % → 0.000 % |
| allocstall, run | 10 491 | 443 | 0.042 | 10 003 → 76 (0.008) |
| direct compaction success / fail, churn (k) | 0.8 / 24.8 | 8.4 / 1.4 | 10 / 0.056 | 0.4 / 26.9 → 12.7 / 0.5 (0.017) |
| pgsteal direct / kswapd, churn (M) | 3.39 / 0.35 | 0.18 / 5.75 | 0.053 / 16 | 1.68 / 0.00 → 0.02 / 5.90 (0.011) |
| kswapd / kcompactd CPU s, churn | 0.1 / 17.5 | 2.3 / 14.3 | — / 0.82 | 0.0 / 18.1 → 2.5 / 17.9 (0.99) |
| watermark passes churn ; kswapd-unbalanced ; kcompactd wakes | **337 ; 7.5 k ; 2** | 10 ; 0 ; 142 | | 0 ; 0 ; 0 → 1 ; 0 ; 155 |
| strict refusals (k) ; kswapd wakes from refusals ; wm denials | 384.9 ; — ; — | 8.0 ; 1267 ; 185 k | | 476.2 → 8.3 ; 1421 ; 212 k |
| oom_kill run ; THP probe p99 at the end (µs) ; 1 GiB probe got of 31 before / after compaction | 1 ; 62 ; 31 / 31 | 1 ; 61 ; **24** / 31 | | 3 ; 62 ; 31 / 31 → 1 ; 64 ; 31 / 31 |

* **v2's containment is identical to its first run** (2 forced boot claims, 6 / 4 tainted, 60 clean of 64, 0 breaches, 0 misses,
  0 R4 refusals, `index_check ok`), and the requester's bill reproduces in direction and order of magnitude: THP fallback 0.03×,
  stalls 0.04×, direct reclaim 0.05×, failed direct compactions 0.06× (0.008–0.017× in the first pair — the first form's `run4` is worse
  than its `run3` on every direct-path number and v2's `run2` slightly worse than its `run1`), kcompactd CPU 0.82× (0.99×),
  churn throughput equal. The one reading against v2 is the end-of-run hugetlb probe before compaction, 24 of 31 (31 of 31 after one
  compaction pass; `run1` 31 / 31 before): seven candidate regions held a page the probe could not isolate at that instant
  (`test_pages_isolated` stop class, one region), the clean-region count by page_owner — the headline capability — is 60 as before.
* **The first form's second run is not identical to its first: it opened 11 regions in the storm.** `claim_fresh` 2 → 13 with
  `claim_fresh_forced` 2, `walk_miss` 0 → 13, all in phase 1 (the slab / dentry storm), landing in regions 6, 27, 40, 44, 50, 53,
  55–58 and 60 with 2 blocks each (6 in region 60) — the first non-zero miss term on a production-form arm in this study, and the
  first time the first form's containment at 64 GiB differs between runs (`19` §4 and `27` §7 had it at 0 opens in three runs).
  The bound holds with the term paid: 4 boot + 0 + 13 misses ≥ 15 tainted. §4.2 traces the chain and what it means for item 4;
  `27` §10.1 and `19` §4's addendum record it.

### 7.2 Item 2 — the alone run (batch D, `steer10agecaprsv32wmstrict/run6`): done, with one companion for most of it

The run is written up as `18` §9.1; the part that matters to the bounded mechanism is repeated here. It was launched
2026-11-18 22:14 UTC when `pgrep -af qemu-system` showed no other guest, and a 5-min host log ran beside it
(`results/logs/wm18-D-host.log`). It was alone for 11 min; other sessions then brought one to six 8 GiB guests and a 48-way kernel
build for 50 min, a 10-min empty window followed, and four 8 GiB guests shared the host at 1-min load ≈ 40 (of 72 CPUs) for the
last two of the three churn hours. It is the lightest host of the arm's eleven runs after `run4`, not an alone run; a truly alone
3 h window did not occur in the 19 h this session watched the host.

What it says, against the ten concurrent runs of the same arm (same table, `18` tables Batch D):

* **Containment is host-independent.** Fresh claims 0 → 1 (the forced boot claim), regions tainted by page_owner 2 → 3 after the
  churn, 5 of 8 clean at the end, 0 breaches, 0 soft fallbacks — identical to every concurrent run. The bound is enforced, not observed,
  and the host's state cannot move it.
* **The host moves throughput and the direct-path stalls, in the expected direction.** `run6` did 171 k compiles in the churn
  (busy runs 126–157 k) and has the arm's lowest direct-path readings: allocstall 3337 (busy runs 3739–6263), compact_stall 17.5 k
  (20.3–25.7 k), THP fallback at churn 0.03 % (0.04–0.06 %), kswapd-unbalanced passes 8.9 k (9.9–17.5 k). Concurrent runs
  overstate the direct stalls by 10–90 % and understate the work by 10–25 %; same-batch comparison is what cancels both.
* **The watermark worker's cost is time-driven.** kcompactd's churn CPU is 172 s in `run6` against 156–201 s elsewhere and does not
  track host load; the watermark pass count is 21.0–22.5 k in every run (paced by `vm.steer_wm_defer_ms`), the CPU per pass
  6.9–9.5 ms concurrent and 8.0 ms here, the no-progress share 42–44 % everywhere. D10's question — how much of the ≈ 190 s is the
  host's — gets the answer "within the run-to-run spread, about ± 15 %": 160–200 s per 3 h is the worker's own cost
  (1.5–1.9 % of one CPU; 0.2 % of the guest's eight).

## 8. Reading

The six opens were six places where the measurement had not yet caught up with the mechanism's contract; none of them changed the
contract, the proof or the production form. Three were settled from existing data and the source (items 3, 5, and the decision half
of 6) and three needed runs (items 1, 2, 4 and the counting half of 6: batches D, V28A, A28, W28, 2026-11-18/19).

* **The production form v2 reproduces** (item 1): on three new same-batch runs the containment is the one `27` reported in every
  view, and the requester's bill stays in the same range; the two numbers that wanted a second run moved the right way (kswapd
  reclaim 3.1× on a stable absolute volume, memcg kills 15 against 11) and the first pair's `walk_miss` 35 did not recur on v2.
  Its containment does not depend on what else the host runs (item 2); the host moves only the stall latencies, and the kcompactd
  watermark worker is time-driven on this mix.
* **The `misses` term is real on the first form and zero on v2 by construction, not by the reserve rule** (items 1 and 4). A28's
  first-form run paid it (13 misses, 11 regions; the bound 4 + 0 + 13 ≥ 15 held), and W28's histogram shows why and when: the exact
  index removes the choice error, the capped two-ended walk keeps a find error that is all-or-nothing in the number of the chosen
  region's buddies on the walked list (4–7 on a 14 k list: 89 of 89 missed; ≥ 8: 12 of 12 found), on both kernels alike. What
  separates the forms is what happens after the miss: `steer10` (patches 1–10) and the control take the list head and open a region;
  v2's patch 12 refuses and the request is served at the next order from the region the index chose. In the lineage: the walk is
  still Rik's budgeted scan, Johannes's hygiene gives it the typed lists to fall back from, and the contract's R4 on the
  non-movable side — this study's addition — is what turns the budget's failure from a tainted region into 4 096 wasted steps.
  `19` §4 is corrected by addendum; the control stays a control and `vm.steer_scan` stays 4 096.
* **The instruments were right where they were doubted** (item 3): the `nm_fill` histogram counts every typed block (its bucket sum
  equals pagetypeinfo's typed count at 1 315 of 1 322 recorded snapshots and at all five live ones); the doubt had mixed the label
  view with the page_owner view of taint, which differ by construction (README).
* **The watermark's unit stays what the bound's reserve is** (item 5): r = 32 whole blocks, absolute; v2's accounting makes the
  kernel's own balance test react where a requester lacks a block, and the proactive share-based trigger already exists upstream.
* **A refused THP fault already compacts before it falls back** (item 6), by its gfp; v2's accounting is what made that compaction
  real. The residue that remains — refused requests that fail after it — is 70 per hour at 64 GiB on the production mix, of which at
  most 2 in 3 h are THP faults (the rest large-folio page cache retrying smaller); the 129-fault burst of `24` §3.2 did not occur in
  any v2 run measured (six 3 h churns, one with a 128-fault sampler every 300 s), and the one place such failures cluster is the
  probe's memory-full tail, with half the zone pinned in 1 GiB pages.

## 9. Limitations

* One batch per question: W28 is one run per kernel, A28 and V28A one new pair each (n = 2 per pair with `27`'s), the alone run one
  run — enough to settle direction and mechanism, not ratios. The debug kernels of W28 carry instrumentation the production builds
  do not; their containment and claim counts matched the plain kernels' runs, which is the check that they measure the same thing.
* The histogram's target buckets are per walk and the walked list's identity (order 10 against order 9) is inferred from its length
  (13.5–13.9 k against ≈ 730 entries, the two lists' boot sizes), not recorded; the position of the missed buddies on the list is not
  recorded either, so "a cluster in the unreached part" is the inference from 89 of 89 all-or-nothing misses on a standing list within
  a 240 s storm, not an observation of the list. Those 89 walks are repeated walks over the same list, not independent samples.
* The composition of `mov_refused_hi_fail` (THP fault against large-folio page cache) is inferred from the vmstat difference, not
  counted per caller; a per-gfp split would settle it. The probe phase's 707 failures and 353 fallbacks are a memory-full artefact of
  the 1 GiB hugetlb probe pinning 31 GiB and are not a property of the mix.
* The alone run was alone for 11 of its 270 minutes (`18` §9.1); the conclusion rests on the containment being identical and the stall
  latencies being the lowest of the batch, not on a clean alone measurement. W28 launched with no other guest on the host; the host
  was not logged through the batch, so its cost columns are same-batch comparisons only, as every cost figure here is.
* Nothing here changes the Lean sources: the `misses` term, `ModelGaps.Sampled` and the refinement's `nm_walk_refused` witness were
  already stated; these runs instantiate them. The kernel definition of the *first* form differs between `AGENTS.md` ("patches 1–12")
  and the suite README (`steer10` = patches 1–10); the counters side with the README — the first form's kernel has no R4 on the
  non-movable side, which is exactly why it paid the miss term — and the statement in `AGENTS.md` should be corrected by its owner
  (filed as a follow-up, not changed here).

## 10. Reproduce

```
cd experiments/quick-suite
# D — the alone run (item 2): launched 2026-11-18 22:14 UTC with pgrep -af qemu-system showing no other guest
sg kvm -c './host/wm18_batch.sh D steer10agecaprsv32wmstrict:6:2671:16200'
# V28A — 8 GiB production mix: first form, v2, v2 + lat sampler (items 1 and 6)
sg kvm -c './host/rd26_batch.sh V28A steer10agecaprsv32wmstrict:28:2411:16200:steer10:suite_wm26.sh steer10rdagecaprsv32wmstrictacct:2:2412:16200:steer10rd:suite_wm26.sh steer10rdagecaprsv32wmstrictacctlat:1:2413:16200:steer10rd:suite_wm28.sh'
# A28 — 64 GiB production mix: first form, v2 (item 1)
sg kvm -c './host/big_batch.sh A28 steer10agecaprsv32wmstrict-64g:4:2414:18000:steer10:suite_big26.sh steer10rdagecaprsv32wmstrictacct-64g:2:2415:18000:steer10rd:suite_big26.sh'
# W28 — 64 GiB production mix on the walk-histogram debug kernels: control, v2 (items 4 and 6)
sg kvm -c './host/big_batch.sh W28 steer4whagecap-64g:1:2421:18000:steer4wh:suite_big26.sh steer10rdwhagecaprsv32wmstrictacct-64g:1:2422:18000:steer10rdwh:suite_big26.sh'
# debug kernels: kernels/walkhist-debug/*.steer4.patch on the steer-oct2026 tip (564da71f365b) -> /raid/ziy/build/linux-steer4wh;
#                *.steer10rd.patch on the steer-rd tip (caef0f79dac4) -> /raid/ziy/build/linux-steer10rdwh (configs copied from linux-steer4 / linux-steer10rd)
# tables
./host/v27_tables.sh            # 27's tables with the second runs (AGED / BIGA include run28 / run2)
./host/wm18_tables.sh           # 18's tables: Batch D now has run6
python3 -I host/walk28_table.py results steer4whagecap-64g steer10rdwhagecaprsv32wmstrictacct-64g [--series]
./host/w28_tables.sh           # 28's tables (W28 histogram + series, V28A, A28, the alone run's host log)
python3 -I host/wm18_extra.py results steer10rdagecaprsv32wmstrictacctlat --lat
```
