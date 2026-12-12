# 36 — Follow-ups of the two-level prototype: the pageblock-size control, the level-1 pass, the refused claim, level-0 packing, and the step cost at constant free memory

2026-12-12. Closes seven open items of `TODO.md` (`33` §5.3–§5.6 and §6 item 5, `34` §6). Tables:
`36-two-level-followups-tables.md`. Kernel: patches 23–25 on the `steer-hier` tip (`kernels/steer-hier/`, `SERIES.md`).

**Goal of the study.** A formalized, specified and bounded anti-fragmentation mechanism for the Linux page allocator: an
explicit contract between the allocator and a replaceable placement policy, a proved bound on how far non-movable memory
spreads (tainted units ≤ boot + ⌈peak/r⌉ + misses + breaches, both error terms zero under the strict rules), and kernel
counters that refine the model. It is not a 1 GiB THP feature; the 1 GiB region is the unit of measurement, and the same
contract at pageblock granularity is what 2 MiB THP needs. `33` put the contract in the kernel at two units at once (2 MiB
block and 1 GiB region over a 64 KiB pageblock). This finding answers what `33` and `34` left open about that prototype
and about the production form's cost.

**Lineage.** From Johannes Weiner: freelist migratetype hygiene (the invariant every label rests on), `defrag_mode`, and
the per-cpu pageblock buddy RFC, whose subject — what a small pageblock costs — §2 measures. From Rik van Riel:
type-follows-content, the region as the unit of accounting, fill-tainted-first and whole-run relabelling. From Martin
Farach-Colton: the inverted packed-memory-array density invariant (one density threshold per level), aging by usage
pattern (hence the hours-long runs), and the reallocation bounds (some migration per update is unavoidable — §4 is a pass
that migrated without result). What this study adds: the contract, its proof, and here the measurements that say which
part of the prototype's gain and cost belongs to the contract's rules and which to the pageblock size.

## 0. Summary, one line per item

| item | result |
|---|---|
| 1. Shared readers and the pageblock size | Fixed (`region_taint.py`, `blockscan.py`, `pageowner_agg.py`, four host readers read the pageblock size instead of assuming 2 MiB). **No figure of `33` changes**: every figure there came from `census_levels.py` and the kernel counters. |
| 2. The 64 KiB pageblock's own cost | Control C = production form v2 built with 64 KiB pageblocks and no two-level logic. **At 64 GiB the prototype's cost is the pageblock's** (movable allocation stalls C 19.5 k / 17.2 k, prototype 20.8 k / 14.7 k, v2 8.5 k / 5.2 k), and so is the gain of one region and of 31 / 31 gigantic pages before compaction. **At 8 GiB under the production mix the control is worse than the prototype**: it opens 8 regions by forced claims (prototype 0, v2 0) and stalls 8.3× as often as v2 where the prototype stalls 2.6×. |
| 3. Repeats of the 64 GiB pair | Three batches. Regions opened v2 3 / 3 / 3, prototype 2 / 2 / 2, control 2 / 2. The middle level's own gain over the control: **+119 / +114 clean 2 MiB blocks** and error terms 0 in all three (control: 40 walk misses in one batch). |
| 4. Level-1 watermark pass with a movable-page count | Patch 23. Passes halve (15,330 → 7,939), the no-progress share falls **from 93 % to 83 %**, units freed rise 1,928 → 2,538, kcompactd 34.0 → 30.3 CPU s (27.8 with no pass). The count removes the passes that had nothing to move; the rest fail for another reason (§4). |
| 5. A refused level-1 claim, and patch 22 | Patch 24 measures it per request: **0.69 µs** (2.0 walks of 346 ns, 5 attempts each). In a zone held dry, loopback throughput is **−18 %**; patch 22's stamp takes back most of it (**+17 %** over dry, 10 of 12 rounds). **The stamp stays, and bit 16 belongs in the default** (`vm.steer_h` = 31). |
| 6. A level-0 packing rule and index | Patch 25. Units opened at level 0 over the whole run −20 % (production mix) / −31 % (pilot mix), but **tainted units, clean 2 MiB blocks and clean regions do not move** and loopback throughput is −9 % in a paired bench. Under reserve profile A a tainted block labels all its units, so there is nothing for level-0 packing to give back. **Not adopted; the bit stays off.** The fill the page-volume bound should carry is 15.1 of 16 pages per unit in use (kernel view), 13.5 by `page_owner`. |
| 7. Step cost per tainted region at constant free memory | A ballast holds the mix's memory constant while v2's tainted regions go 2 → 5 (two guests, 18 h). **No requester-side step**: without pressure, stalls stay at 0.6–1.2 k per hour and the THP probe at 100 % at every region count (`34`: 0.8 k → 3.6 M); under constant pressure they are flat from 2 to 4 regions. kcompactd: no step unpressured (50.8 / 61.3 / 54.0 / 45.2 CPU s/h), about +10 s/h per region under pressure. `34`'s rise was memory, not regions. |

## 1. Shared readers and the pageblock size (item 1)

`guest/pageowner_agg.py`, `guest/region_taint.py` and four host readers (`probe1g_table.py`, `summarize.py`, `r5_table.py`,
`leak_analyze.py`) took a pageblock to be 512 pages. On the prototype's kernel a pageblock is 16 pages, so the fields they
called "blocks" counted 64 KiB units and the 1 GiB fields were meaningless (an old `po.json` of the 64 GiB prototype run
reads 30,219 "blocks" and 89 "regions" tainted; recomputed, 1,162 and 4). They now read the size from the dump
(`host/pbsize.py` on the host side) and report 2 MiB blocks and 1 GiB regions on any build. `guest/blockscan.py` was
already pfn-based; the README pitfall that named it is corrected.

Checks: on a dump of a 2 MiB kernel the output is byte-identical before and after; on the control kernel's smoke run the
fixed readers agree with `census_levels.py` at every level.

**No figure of `33` is affected.** Its tables were produced from `census_levels.py`, which is per level by construction,
and from the kernel's counters; none of its text quotes a `po.json` or `region_taint` field of a prototype run.

## 2. The control: production form v2 with a 64 KiB pageblock (items 2 and 3)

`33` compared the prototype (64 KiB pageblock, level-1 rules) with v2 (2 MiB pageblock), so the pageblock size and the
rules were one difference. The control separates them: kernel `steer10rdpb4` is v2's source (`steer-rd`,
`caef0f79dac4`) with the prototype's `.config`, `CONFIG_PAGE_BLOCK_MAX_ORDER=4`, no patch 20 and no two-level logic;
tokens `rsv1024 wm1024`, so that the reserve and the kcompactd watermark are the same 64 MiB per tainted region as v2's
32 blocks of 2 MiB. Below, v2 / C / H are v2, the control and the prototype.

### 2.1 64 GiB, memory-full pilot mix: three batches

B1 is the pair of `33` §5.5 (run33, no control); B2 and B3 (run36, run37, 2026-12-11) are v2, C and H launched together.

| | v2 | C | H |
|---|---|---|---|
| regions opened (`claim_fresh`) | 3 / 3 / 3 | – / 2 / 2 | 2 / 2 / 2 |
| clean 1 GiB regions at the end, of 64 | 57 / 57 / 57 | – / 58 / 58 | 58 / 58 / 58 |
| clean 2 MiB blocks at the end, of 32,768 | 30,774 / 30,786 / 30,789 | – / 30,820 / 30,815 | 30,910 / 30,939 / 30,929 |
| gigantic pages before compaction, of 31 | 3 / 31 / 11 | – / 31 / 31 | 31 / 31 / 31 |
| misses and breaches, all levels | 0 | 40 walk misses (B2), 0 (B3) | 0 |
| movable allocation stalls, phase A | 12,881 / 8,481 / 5,175 | – / 19,520 / 17,232 | 19,067 / 20,776 / 14,704 |
| THP fault fallbacks, phase A | 2,715 / 1,555 / 762 | – / 6,035 / 6,098 | 6,482 / 8,081 / 4,555 |
| kcompactd CPU s | 10.7 / 9.9 / 8.3 | – / 22.2 / 20.8 | 16.6 / 22.2 / 22.2 |
| pages migrated, M | 8.4 / 6.7 / 3.9 | – / 12.1 / 8.4 | 11.8 / 12.9 / 9.8 |
| loopback iperf3, Gbit/s | 180.0 / 172.7 / 207.3 | – / 159.1 / 168.1 | 168.3 / 171.0 / 170.5 |

- **The one region and the 1 GiB probe are the pageblock's.** The control opens 2 regions and yields 31 of 31 gigantic
  pages before compaction, as the prototype does; v2 opens 3 and yields 3, 31 and 11. `33` §5.5 called the probe result
  unexplained: a 64 KiB label leaves less movable memory stranded inside a tainted region's labelled part, with or
  without a middle level.
- **The cost is the pageblock's.** Stalls, THP fallbacks, kcompactd time and migration are the same in C and H and
  about twice v2's. The −6.5 % loopback of `33` §5.5 is within v2's own spread over three batches (173–207 Gbit/s); C and
  H are equal.
- **What the middle level adds over the control**: +119 and +114 clean 2 MiB blocks at the end (H − v2 is +136 / +153 /
  +140, C − v2 is +34 / +26), and error terms that are zero in all three batches where the control, which has no
  level-1 reserve, missed 40 walks in one. At this size and mix the middle level buys about 230 MiB of 2 MiB-clean
  memory in 64 GiB.

### 2.2 8 GiB: where the control is not equal to the prototype

One batch of five guests per mix (tables §3 and §4; H here is the `hier25` build at `steer_h` 15, the same rules as
`33`).

| | v2 | C | H |
|---|---|---|---|
| **production mix, 3 h** | | | |
| regions opened, end of phase A / end | 0 / 1 | 8 / 8 (all forced) | 0 / 0 |
| clean 1 GiB regions, end of phase A, of 8 | 5 | 4 | 5 |
| clean 2 MiB blocks, end of phase A / end | 3,730 / 3,493 | 3,681 / 3,421 | 3,737 / 3,514 |
| movable allocation stalls, phase A | 1,036 | 8,629 | 2,671 |
| direct compaction stalls | 17,118 | 55,669 | 30,795 |
| THP fault fallbacks | 181 | 4,531 | 1,072 |
| kcompactd CPU s ; pages migrated | 181.3 ; 44.0 M | 16.6 ; 7.4 M | 124.3 ; 18.4 M |
| loopback iperf3, Gbit/s | 129.3 | 134.6 | 141.5 |
| **pilot mix** | | | |
| regions opened, end of phase A / end | 0 / 1 | 1 / 1 (forced) | 0 / 0 |
| clean 2 MiB blocks, end of phase A / end | 3,725 / 3,501 | 3,698 / 3,423 | 3,743 / 3,505 |
| movable allocation stalls, phase A | 173,974 | 23,344 | 23,367 |
| THP fault fallbacks | 9,489 | 6,901 | 4,497 |
| loopback iperf3, Gbit/s | 134.8 | 136.2 | 142.7 |

- **Pilot mix**: the ÷10 of direct-reclaim stalls that `33` §5.4 reported for the prototype is the pageblock's (C equals
  H). v2's 174 k stalls are its 2 MiB reserve granularity under a memory-full mix.
- **Production mix**: the ×2.3 of `33` §5.4 is also the pageblock's direction, but the control pays far more of it — 8.3×
  v2's stalls against the prototype's 2.6×, 25× the THP fallbacks against 6× — and it opens eight regions by forced
  claims. With no middle level a 64 KiB-pageblock v2 has nowhere to put a non-movable page but a fresh pageblock of a
  tainted region, its kcompactd does almost nothing (16.6 CPU s), and requesters compact for themselves. The level-1
  rules recover about two thirds of the pageblock's stall cost and keep the regions.

So the answer to "what does the 64 KiB pageblock cost" depends on the mix: about ×2 in stalls at 64 GiB whatever the
rules; at 8 GiB under a long-lived mix, ×8 without the middle level and ×2.6 with it. This is the question Johannes
Weiner's per-cpu pageblock cache asks from the other side; the control is not stock v7.3 (`basepb4` stays built and
unrun) because the comparison wanted was v2's rules at two pageblock sizes.

## 3. A refused level-1 claim, and patch 22 (item 5)

`33` knew a refusal only as attempts (105 M in one run). Patch 24 counts walks and requests and, with
`vm.steer_refuse_timing`, times the claim walk. A direct bench then holds the Normal zone dry: one page pinned in each
2 MiB block (`guest/dry_pin36.c`), page cache, and a pipe-buffer filler (`guest/dry_fill36.c`) that stops when the DMA
zone starts serving — no wholly free block and no free page in a labelled unit, so every non-movable request walks,
is refused and is served by DMA. Twelve interleaved rounds of 20 s (D37; tables §2), ratios paired per round:

| loopback iperf3 | median ratio | rounds |
|---|---|---|
| dry / not dry | 0.817 | 11 of 12 below 1 |
| dry with the stamp / dry | 1.171 (quartiles 1.13–1.31) | 10 of 12 above 1 |
| dry with the stamp / not dry | 0.883 | |
| v2 in the same state, dry / not dry | 0.969 | |

Per 20 s in the dry state: 7.17 M requests refused, 14.4 M walks (2.0 per request, 5 attempts per walk), 346 ns per walk
(371 ns in the noisier D36), so **0.69 µs per refused request** and 5.0 s of CPU in 20 s. With the stamp: 4,894 walks and
27.4 M requests turned away in O(1). File create is −4 % dry and +5 % with the stamp (9 of 12); anonymous faults are
−5 % in both, which is the pinned state and not the refusal.

**Decision: patch 22 stays, and its bit should be on by default (`vm.steer_h` = 31).** `33` §5.6 saw equal throughput
with and without it because those runs were rarely dry; when the zone is dry the walk is a fifth of loopback
throughput and the stamp returns two thirds of that. What remains (−12 %) is the request being served from another
zone; a level-1 form of the redirect stays open. The first smoke of the bench, with the pin alone, showed no refusal at
all: free pages in labelled units are enough to keep the zone out of the state.

## 4. The level-1 watermark pass with a movable-page count (item 4)

`33` §5.6: the pass picked a tainted 2 MiB block by its wholly free units and found nothing to pack in 96 % of runs.
Patch 23 (`vm.steer_wm1_count`, default 1) reads, from the per-unit free counts the series already keeps exact, the
block's movable pages, predicts how many units a pass confined to the block can empty, and skips a block for which
that is zero. No new per-block state. One batch, 8 GiB pilot mix, three guests (W36; tables §6), at the end of phase A:

| | pass, count off | pass, count on | no pass |
|---|---|---|---|
| passes | 15,330 | 7,939 | – |
| passes without progress | 14,322 (93.4 %) | 6,577 (82.8 %) | – |
| blocks skipped as no gain | – | 121,964 | – |
| units freed (predicted) | 1,928 | 2,538 (10,379) | – |
| kcompactd CPU s, phase A | 34.0 | 30.3 | 27.8 |
| clean 2 MiB blocks, end of phase A / end | 3,710 / 3,491 | 3,711 / 3,500 | 3,697 / 3,478 |
| movable allocation stalls | 24,494 | 22,151 | 29,097 |

The count does what it was added for: half the passes, a third more units freed, and the pass's extra kcompactd time
falls from +22 % to +9 %. It does not make the pass efficient: 83 % of the remaining passes still free nothing and the
pass delivers a quarter of the units the count predicts. The prediction assumes every movable page of the block can be
isolated and that the free scanner stays in the block; the remainder is pages that could not be isolated or freed
space taken before the unit emptied. The pass is worth +13 to +22 clean 2 MiB blocks of 4,096 either way. It stays an
option (`vm.steer_wm1_pct`, default off); the count stays on with it.

## 5. A level-0 packing rule and index (item 6)

Patch 25, `vm.steer_h` bit 32: a non-movable request below the pageblock order takes its page from the labelled unit of
its type with the fewest free pages, found through one more bitmap per 2 MiB block, a per-zone bitmap of candidate
blocks and a small cache, with the scan capped at `vm.steer_scan0` = 64 blocks. `open_0` counts, on every setting, a
wholly free labelled unit taking its first non-movable page; with `claim_tainted_1` and `claim_fresh_1` it is the
number of units opened at level 0 — the measurement rule applied one level down. Same batches as §2.2 (H = bit off,
HL0 = bit on):

| | production mix: H | HL0 | pilot mix: H | HL0 |
|---|---|---|---|---|
| units opened at level 0, end of phase A | 2.44 M | 2.74 M | 0.347 M | 0.398 M |
| units opened at level 0, end of suite | 14.6 M | 11.7 M (−20 %) | 13.3 M | 9.2 M (−31 %) |
| allocated pages per labelled unit in use, of 16, end of phase A | 15.08 | 15.46 | 15.45 | 13.77 |
| labelled units at least half free, end of phase A | 453 | 101 | 207 | 864 |
| tainted 64 KiB units by `page_owner`, end of phase A | 5,057 | 5,276 | 5,479 | 5,398 |
| clean 2 MiB blocks, end of phase A / end | 3,737 / 3,514 | 3,735 / 3,512 | 3,743 / 3,505 | 3,742 / 3,497 |
| clean 1 GiB regions, end | 5 | 5 | 5 | 5 |
| level-1 refusals (attempts), end of suite | – | – | 6.5 M | 17.2 M |
| loopback iperf3, Gbit/s | 141.5 | 121.9 | 142.7 | 114.5 |

Paired fast-path bench (F36, nine interleaved rounds in one guest; tables §5), bit on against bit off: loopback
**0.914** (quartiles 0.87–1.01, 2 of 9 rounds above 1), unlink 0.964, create 1.012, anonymous faults 0.980; units
opened under loopback −30 %. In the production-mix run 99 % of the rule's scans ended at the cap.

**The rule changes which unit a page lands in and nothing the contract counts.** Under reserve profile A a tainted 2 MiB
block labels all 32 of its units, so a unit the rule leaves empty is still non-movable and gives nothing back to the
movable side: tainted units, clean blocks and clean regions are the same with and without it, and in the pilot mix it
raises the level-1 refusals 2.6-fold by using up the wholly free labelled units. It costs about 9 % of loopback throughput.
**Not adopted: the bit stays off, the patch stays in the series for `open_0` and the `l0_fill` line.** A level-0 rule
could only pay under a profile that lets movable content into a tainted block's free units (profile B, r_1 = 8), and
`33` §1 rejected that profile because its level-1 bound is four times weaker.

For the page-volume form of the level-1 bound (`33` §6 item 5), the fill to carry instead of K_0 = 16 is, under the
production mix, 15.1 pages per labelled unit in use by the kernel's free counts and 13.5 by `page_owner` at the end of
the churn (the difference is per-cpu stock), falling to 12.2 after the whole suite.

## 6. Checks

Every prototype run of this finding ends with `index_check`, `mid_check` and (patch 25) `l0_check` ok and with
`walk_miss`, `fresh_reserve_miss`, `mov_breach` and `viol_j` zero at both levels. Patches 23–25 change no rule on
their default settings other than the level-1 pick of patch 23, and no Lean statement.

## 7. Step cost per tainted region at constant free memory (item 7)

`34` §4.2 measured v2's cost at 2, 3, 4 and 5 tainted regions in one run, but the creep that taints the regions also
pinned 35 % of the guest, so "one more tainted region" and "less memory for the movable side" were one variable. Here
the growing creep (`longgrow90`, 1,450 residents that never exit, 18 h) runs with a movable ballast
(`guest/creep_ballast36.c`, token `bal`): idle anonymous memory as large as the creep will become, handed back at the
rate the residents pin memory (1,843 KiB each, the footprint measured in `34`), so that ballast plus pinned volume —
and with it the memory left to the mix — stays constant while the tainted regions go 2, 3, 4, 5. Two guests of v2 in
one batch: L, an 11 GiB guest whose mix is sized for 8 GiB and whose ballast never reaches zero (no memory pressure at
any region count), and H, an 8 GiB guest whose ballast ends at zero (the pressure of `34`'s last hours, from the first
hour). Tables §7.

Containment is as in `34`: both guests open 3 regions, one per region's worth of volume (at 163–235, 628–763 and
1,137–1,311 blocks' worth), all by forced claims, with 0 breaches, 0 walk misses, and reserve misses (310 / 8,307) that
are all strict refusals.

| tainted regions | 2 | 3 | 4 | 5 |
|---|---|---|---|---|
| **L (no pressure)**: kcompactd CPU s/h | 50.8 | 61.3 | 54.0 | 45.2 |
| allocation stalls /h | 0.6 k | 0.6 k | 0.9 k | 1.2 k |
| direct reclaim, pages scanned /h | 0.26 M | 0.26 M | 0.37 M | 0.48 M |
| direct compaction stalls /h | 8.0 k | 7.7 k | 10.0 k | 12.8 k |
| mix THP fallback share | 0.006 % | 0.007 % | 0.008 % | 0.011 % |
| probe THP success (samples below 100 %) | 100 % (0 of 2) | 100 % (0 of 25) | 100 % (0 of 26) | 100 % (0 of 14) |
| **H (pressure throughout)**: kcompactd CPU s/h | 90.7 | 94.3 | 112.8 | 120.3 |
| allocation stalls /h | 2.87 M | 2.56 M | 2.59 M | 3.66 M |
| direct reclaim, pages scanned /h | 321 M | 308 M | 306 M | 400 M |
| direct compaction stalls /h | 466 k | 425 k | 406 k | 502 k |
| mix THP fallback share | 6.4 % | 5.8 % | 6.3 % | 7.9 % |
| probe THP success | 70 % | 67 % | 66 % | 70 % |
| `34` §4.2, for comparison: allocation stalls /h | 0.8 k | 73.5 k | 1.29 M | 3.60 M |

- **At constant free memory the requester-side cost has no step per tainted region.** Without pressure it stays three
  orders of magnitude below `34`'s last rows at every region count (stalls 0.6 k → 1.2 k per hour where `34` went
  0.8 k → 3.6 M; fallback share 0.01 %; the THP probe at 100 % in all 67 samples). Under constant pressure it is high
  from the first hour, with two regions tainted, and flat from 2 to 4 (2.87 M, 2.56 M, 2.59 M stalls per hour). `34`'s
  rise was the shrinking movable memory, not the region count.
- **kcompactd has no consistent step either.** Unpressured: 50.8, 61.3, 54.0, 45.2 CPU s/h — within ±10 s/h of its
  mean and lower at 5 regions than at 2. Under pressure it rises 90.7 → 120.3, about +10 s/h per region, the size
  `34` reported (10–23), so that step belongs to the combination of pressure and tainted regions.
- **The fifth region under pressure** is +41 % stalls and +1.6 points of fallback share over the fourth. The ballast is
  at zero by then, so if a resident's footprint late in the run exceeds the 1,843 KiB the ballast gives back, part of
  this is again memory, not the region; it is one interval of one run.
- The slow drift in L (stalls ×2, direct compaction ×1.6 from 2 to 5 regions, at a negligible level) follows the mix's
  THP fault rate (1.79 M → 2.07 M per hour) as much as the region count.

So the production form's cost per tainted region, measured with free memory held constant, is below what one 18 h run
resolves on the requester side, and at most about 10 kcompactd CPU s/h under memory pressure. One pair; a repeat would
give the spread.

## 8. Limitations

- One run per arm in the 8 GiB batches (§2.2, §4, §5); the 64 GiB comparison has three batches, two with the control.
  Single-run throughput figures in those tables (iperf3) spread by ±10 % between identical arms; the paired benches of
  §3 and §5 are the throughput evidence.
- The control uses `rsv1024 wm1024` (the same memory as v2's reserve); other reserve sizes at 64 KiB were not tried.
- D36 shared the host with two 64 GiB guests of another session (hence D37, longer and paired); comparisons are within
  one batch throughout.
- This reader's phase A is p0-after-probe → pA-aged; `33` §5.5 used a slightly different interval for B1 (its 12,106 /
  17,749 stalls are 12,881 / 19,067 here).
- The level-1 redirect that would keep a refused request in its zone (§3) is not built.
- Raw 1 GiB-probe traces of the 64 GiB runs (30–60 MiB each) are over the hosting limit and are not committed
  (`*.trace` is ignored); copies are on the host under `/raid/ziy/mm-specs-raw-traces/36/`.

## 9. Reproduce

Kernels: `hier` (patches 20–22), `hier25` (20–25, `/raid/ziy/build/linux-hier25`), `steer10rdpb4`, `steer10rd`
(`experiments/quick-suite/README.md`). Plans: `host/f36_plan.sh` (`drysmoke`, `dry`), `host/f36_plan2.sh` (`l0age`,
`wm1`, `l0pilot`), `host/creep36_plan.sh` (`smoke`, `pair`); guest suites `suite_hier36.sh` (tokens `w1c0`, `rtime`,
`sc0n<N>`), `suite_dry36.sh` / `dry_bench36.sh`, `suite_l0fp36.sh`, `suite_wm36.sh` (token `bal`). Tables:
`python3 -I host/f36_table.py big|dry|extra|l0fp …` and `host/creep34_table.py results <arm>/run1 --levels`.
