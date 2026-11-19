# 29 — Rik van Riel's tree, the two error terms closed: whole-block requests through the index, the strict refusal's accounting, the index arms repeated, and 128 GiB

Date: 2026-11-18/19. Kernel `gigaidx` rebuilt = `kernels/gigablock-index/` patches 1–7 on the 36 of `kernels/gigablock-2026-10-03/`
(branch `giga-index`, head 09800c054b14; the 5-patch build of `17` is kept as `Image.p5`, every run's `kernel.txt` carries the
Image's sha256). Controls in every batch: `giga` (his tree as run in `16`) and, on the pilot, our production form v2
(`steer10rdpilotcaprsv32wmstrictacct`, `27`). Guest as in every note since `06`: arm64 QEMU, 8 GiB / 8 vCPU, `page_owner=on`,
`ZONE_DMA` = 1 GiB regions 1–3, `ZONE_NORMAL` = regions 4–8; §5 adds a 128 GiB / 32 vCPU guest. Full tables:
`29-gigablock-opens-tables.md` (`experiments/quick-suite/host/giga29_tables.sh`). This note finishes the four items `17` left in
`TODO.md` on his tree.

The goal this note serves is the project's (`AGENTS.md`): a formalized, specified and bounded anti-fragmentation mechanism for
the page allocator, measured in 1 GiB regions because they are the contiguity unit that can be counted exactly — not a 1 GiB
page feature. The bound of `15` §3 is tainted regions ≤ boot + ⌈peak/r⌉ + misses + breaches, both error terms zero under the
strict rules. Rik van Riel's GigaBlocks tree supplies the region accounting, the evacuation worker and the refusal on the
non-movable side; `17` put our two mechanisms into it one term at a time — the exact index for the misses term, the strict
reserve for the breaches term — and found two things in the way: a request class his placement path never sees (the misses
term by construction, §2 here), and a strict refusal whose cost his tree could not pay and whose spill opened the neighbouring
zone (§3 here). Both are closed in this note with one patch each; the accounting follows the kernel's own CMA / highatomic
discount and Johannes Weiner's `defrag_mode` balance pattern, as it did on our tree (`26`). Headline capability is the
clean-region count by page_owner; regions opened are counted, not residue pages; cost is compared within a host batch only.

## 1. The questions and the batches

| item (`TODO.md`, from `17`) | what was done | where |
|---|---|---|
| order ≥ pageblock_order through the index (`17` §3.1–3.2, §5.4) | patch 6, `vm.gigablock_index_whole` (default 1): `__rmqueue_gigablock()` no longer refuses whole-block requests when the index is on | §2, batches E / F |
| strict refusal spills into `ZONE_DMA` (`17` §4.1) | patch 7, `vm.gigablock_strict_account` (token `acct`): the port of our patch 15's accounting half (`26`) — a movable caller's watermark view excludes the non-movable free pool, compaction's finish test follows, a refusal wakes kswapd | §3, batch P |
| repeat the index arms (`17` §6) | runs 2 and 3 of `gigaidxagecap`, `…noseed`, `…relgate` with a `giga` control in each batch, on the 7-patch build (patch 6 on) | §4, batches E / F |
| his visit budget at > 64 gigablocks | a 128 GiB / 32 vCPU guest (125 `ZONE_NORMAL` gigablocks): `giga` and our v2 on the production mix, the whole host | §5, batch G |

| batch | mix | arms (run) | host |
|---|---|---|---|
| P | pilot, memory-full 25 min, then the capped storm | `gigapilotcap` (5), `gigastrictpilotcap` (2), `gigastrictpilotcapacct` (1), `steer10rdpilotcaprsv32wmstrictacct` (3) | 4 guests next to one other 8 GiB guest, 22:28–23:13 UTC 2026-11-18 |
| E | production, 3 h churn then the capped storm | `gigaagecap` (5), `gigaidxagecap` (2), `gigaidxagecapnoseed` (2), `gigaidxagecaprelgate` (2) | §4 |
| F | production | `gigaagecap` (6), `gigaidxagecap` (3), `gigaidxagecapnoseed` (3), `gigaidxagecaprelgate` (3) | §4 |
| G | production, 128 GiB / 32 vCPU | `gigaagecap-128g` (1), `steer10rdagecaprsv32wmstrictacct-128g` (1) | §5 |

All through `host/giga29_driver.sh` → `host/giga29_batch.sh` / `host/big29_batch.sh` → `host/run-arm-gigaidx.sh` /
`host/run-arm-big.sh` → `guest/suite_gigaidx29.sh` / `guest/suite_big29.sh` (the suite README has the tokens). The 7-patch
kernel's smoke test is in `kernels/gigablock-index/README.md`.

## 2. Whole-block requests through the index (patch 6)

**2.1 The term.** `17` §5.4 named the term neither of `16`'s attributions had: his `__rmqueue_gigablock()` returns before any
lookup for `order >= pageblock_order` ("large requests need a free run; leave them to the size-ordered search"), because his
cursor scan cannot find a whole free movable block within its budget. The only such non-movable request in the suite's mixes
is the huge zero folio (`alloc_huge_zero_folio()`, order 9, `__GFP_MOVABLE` cleared; the shrinker drops it under reclaim and
the next read fault allocates it again, 150–200 times per 3 h on every kernel, ours included). On his tree each reallocation
went to the size-ordered search, which takes the first order-10 movable block in list order wherever it lies: 162–197 order-9
claims of movable blocks per production run, the same regions opening at the same points of the workload in all three index
runs of `17`, re-opening regions his worker had just cleared. In the bound's terms a miss by construction — a claim on a view
that excludes two orders — and the reason the index alone did not bring his count to boot + 1.

**2.2 The patch.** With the exact index (patch 1) the target's order-9 and order-10 movable buddies are known, so the one
condition goes: with `vm.gigablock_index_whole` (default 1) and the index on, a whole-block request runs through
`gigablock_scan_zone()` like any other claim; `gigablock_find_block_indexed()` walks the order-9 / order-10 movable list for a
buddy headed in the target, `gigablock_block_serves()` records it as a free run, and `gigablock_claim_run()` retypes and splits
it as it does for a smaller request that found a whole run. A capped walk still hands over to his scan; `0` restores the
refusal. Counters `gigablock_claim_whole_tried` / `_placed`. The smoke boot placed its two zero-folio allocations in the target
(2 tried / 2 placed).

**2.3 Expectation** (`17` §5.4, `TODO.md`): the order-9 openings gone, the breaches remaining. Measured in §4.

## 3. The strict refusal's accounting (patch 7): batch P, memory-full pilot

**3.1 The term.** `17` §4.1: under `vm.gigablock_movable_strict` a movable request takes only from the Movable (and CMA) free
lists, but the zone's watermarks are met by the free pages on the non-movable lists too — seeding and refill keep a pool in
the target gigablock of up to the high watermark, and under load it is most of what is free. So a refused request fails the
zone from the fast path, falls to the next zone in the zonelist (every `ZONE_DMA` region opened in the first four seconds of
the storm), and enters a slow path that finds the zone balanced: kswapd never wakes, the requester reclaims and compacts
directly, 36 % of the churn's THP faults fall back. `26` met the same cost on our tree and settled that the fix is accounting,
not redirect: the watermark check counts for a caller only what that caller may take, as CMA pages count only with
`ALLOC_CMA` and the highatomic reserve only with `ALLOC_RESERVES`; kswapd's balance test and compaction's suitability test
call the same function, so the daemons do the work (the balance pattern of Johannes Weiner's `defrag_mode`), and a refusal
that returns nothing wakes kswapd.

**3.2 The patch.** `vm.gigablock_strict_account` (default 0; nothing changes with it off or without the strict refusal).
`ALLOC_GIGABLOCK_NM` marks a non-movable request wherever `ALLOC_CMA` is decided; a caller without it — a movable request,
kswapd's `pgdat_balanced()`, kcompactd's suitability test — gets the accounting: `__zone_watermark_unusable_free()` adds
`zone->nr_free_nonmovable`, so the order-0 check sees only the movable side's free pages; the high-order loop of
`__zone_watermark_ok()` counts Movable (and CMA) buddies only (`gigablock_account_denied`); `__compact_finished()` does not
declare success on a fallback buddy the refusal will deny; a refusal marks the zone and `rmqueue()` wakes kswapd once the lock
is dropped, at most once per jiffy per zone (`gigablock_refuse_kswapd_wakes`). His non-movable side — claims, seeding,
evacuation, release — is untouched, and so is the refusal itself. The port differs from our patch 15 in one respect that
follows from his tree: our reserve is a count of whole blocks per tainted region, so our accounting applies at orders
≥ pageblock_order only; his strict refusal denies the non-movable lists at every order, so his accounting discounts the whole
pool at order 0 as well.

**3.3 Result** (batch P, one host batch, 2026-11-18 22:28–23:13 UTC; run deltas boot → `p5-before`, churn deltas boot → `pA-aged`):

| | `gigapilotcap/run5` (his) | `gigastrictpilotcap/run2` (strict, no accounting) | `gigastrictpilotcapacct/run1` (strict + accounting) | `steer10rdpilotcaprsv32wmstrictacct/run3` (ours, v2) |
|---|---|---|---|---|
| regions tainted, label / page_owner: boot → after churn → end (of 8) | 1 / 2 → 6 / 7 → 6 / 7 | 1 / 2 → 4 / 5 → 4 / 5 | 1 / 2 → **2 / 3 → 2 / 3** | 3 / 2 → 3 / 2 → 4 / 3 |
| clean regions by page_owner at the end: all / `ZONE_NORMAL` (which) | 1 / 0 (2) | 3 / 3 (5, 6, 7) | **5 / 3 (1, 2, 5, 6, 7)** | 5 / 3 (1, 2, 4, 5, 6) |
| regions opened beyond boot (label view), run | 6 (1, 3, 5, 6, 7, 8) | 3 (1, 2, 8) | **1 (8)** | 1 (7) |
| `ZONE_DMA` regions with a non-movable block at the end ; `free_nonmovable` DMA / Normal (pages) | 2 ; 9 614 / 123 279 | 2 ; 21 439 / 105 943 | **0 ; 0 / 150 807** | — |
| his scan: partial sweeps / target tried → served | 155 / 321 → 205 | 0 / 195 → 188 | 0 / 186 → 180 | — |
| index: hits / exact empties ; strict refusals ; accounting denials ; refusal kswapd wakes | — | 192 / 7 ; **83.3 M** ; — ; — | 184 / 6 ; **65 k** ; 1.60 M ; 31 257 | strict refusals 160 k |
| Movable-gfp pages in non-movable blocks at the end (page_owner) | 557 | 0 | 0 | 0 |
| seeded + refilled blocks ; evacuation requests ; blocks cleared | 91 ; 89 ; 174 | 38 ; 7 ; 32 | 12 ; 13 ; 39 | — (wm passes 3 649) |
| THP fault fallback share in the churn | 2.56 % | **40.0 %** | **1.19 %** | 1.72 % |
| pgsteal direct / kswapd in the churn (M pages) | 24.5 / 343.0 | **114.3 / 0.0** | 22.8 / 380.2 | 42.1 / 354.1 |
| allocstall (movable), run | 76 383 | **1 925 167** | 63 417 | 250 811 |
| compaction stalls / successes in the churn (k) | 131.8 / 49.2 | **768.6 / 0.5** | 119.5 / 45.5 | 126.4 / 54.6 |
| kswapd / kcompactd CPU s, run | 77.9 / 18.1 | 0.0 / 9.0 | 65.4 / 4.0 | 64.4 / 48.4 |
| churn work: compiles / cache passes / tree cycles | 18 980 / 2 524 / 491 | 18 014 / 1 875 / 539 | 19 105 / 2 580 / 486 | 18 926 / 2 498 / 478 |
| THP probe p99 µs (`p5-before`) | 86 | 102 | 86 | 82 |
| 1 GiB at the end: hugetlb got of 3, before / after compaction ; three-pass probe after compaction | 1 / 1 ; 1 / 1 / 1 | 0 / 0 ; 0 / 0 / 0 | **1 / 2 ; 2 / 2 / 2** | 1 / 1 ; 1 / 1 / 1 |

(The `oom_kill` column is 10–14 on every kernel: the phase-4 memcg's own kills, as in every pilot run since `11`.)

**The DMA regions stay closed, and the requester pays less than on his unchanged tree.** With the accounting the strict hybrid
ends at 2 regions by label and 3 by page_owner — the boot region plus region 8, opened at the storm start by the one order-0
claim the exactly-empty target could not serve, as in every index run memory-full (`17` §4.1) — and 5 clean regions, three of
them in `ZONE_NORMAL`, the same clean count as our production form in the same batch. Not one movable request reached
`ZONE_DMA`'s gigablocks: all three DMA regions are label-clean at the end and the DMA zone's `free_nonmovable` is 0, against
2 of 3 tainted on his unchanged tree and under strict refusal without the accounting. The mechanism is the one §3.1 named,
read from the counters: the refusals fell from 83.3 M to 65 k, because kswapd now sees the zone the movable side sees
(1.60 M high-order checks denied by the accounting, 31 k wakes from `rmqueue()`, 47 944 `pageoutrun` against 10) and keeps
the Movable lists supplied — 380 M pages reclaimed by kswapd against 0.0 without the accounting; the slow path that used to
run with kswapd asleep is almost never entered (allocation stalls 63 k against 1.93 M, direct reclaim 22.8 M against 114 M
pages, direct compaction 120 k stalls with 45.5 k successes against 769 k with 0.5 k). The THP fault fallback share of the
churn is 1.19 %, lower than his tree's 2.56 % and our v2's 1.72 % in the same batch, and the end-of-run probe got 2 of 3
gigantic pages after compaction, which no kernel has produced on this mix before (`16`, `17`: 0–1). kcompactd spends 4 s; his
evacuation ran 13 times for 39 blocks. The churn's throughput is his tree's within 2 %.

**What the accounting is, in the bound's terms.** The strict refusal is the breaches term set to zero by construction; `17`
§5.3 found that his evacuation gate cannot supply the demand the refusal denies, and that the refusal without a watermark is
"the fragmentation of ours with a reclaim profile no production system would accept". The accounting is not a watermark —
nothing in his tree holds whole free blocks for the movable side — it is the kernel's existing balance loop told the truth:
free pages the movable side may not have are not free to it. kswapd then reclaims movable content until the movable side is
balanced, which is what `defrag_mode`'s `pgdat_balanced()` does for whole blocks on v6.15+, and what our patch 15 does for
reserve blocks. On his tree the discount is the whole non-movable pool (his pool is bounded at the high watermark or a third
of the free pages, so in steady state the zone keeps at most twice the high watermark free); on ours it is r whole blocks per
tainted region. Both leave the contract untouched: no movable request took a non-movable page (0 Movable-gfp pages in
non-movable blocks, 65 k refusals all served elsewhere), and the non-movable side opened one region at the storm, for the
reason `17` §5.2 gave (the ⌈peak/r⌉ term with his r = the target's own leftovers).

**Against `26` on our tree.** The accounting bought the same thing on both trees — containment unchanged, THP fallback
down, direct reclaim and stalls down, kswapd doing the work — and more on his: our v2's reduction was 2.42 → 1.81 % THP
fallback and 0.57× direct reclaim on the 8 GiB pilot (`27`), his strict hybrid's is 40.0 → 1.19 % and 0.20×, because his
refusal denied far more (every order, every non-movable buddy) and so had far more to recover. What the accounting does not
do on his tree is what it did not do on ours either: it does not make the reserve. The one region opened at the storm is the
missing r; `17` §5.2 stands.

**3.4 Whole-block requests on the pilot** (patch 6 on in both strict arms): `gigablock_claim_whole_tried` 0 in both — under
strict refusal the non-movable lists keep their whole blocks (the breaches that stripped them are gone), so the 4–14 zero-folio
reallocations of a pilot run were served from the typed lists by `__rmqueue_smallest()` and never reached the fallback path.
The patch's effect is measured where the request reaches the claim path, on the production mix (§4).

## 4. The production mix: whole-block requests through the index, and the index arms repeated (batches E and F)

### 4.1 Batch E (3 h churn at ≈ 25 % headroom, then the capped storm; 2026-11-18 23:21 → 02:40 UTC, four guests next to four others from 01:33)

| | `gigaagecap/run5` (his) | `gigaidxagecap/run2` (index, patch 6) | `gigaidxagecapnoseed/run2` (index, no seeding) | `gigaidxagecaprelgate/run2` (index, release on gate) |
|---|---|---|---|---|
| regions tainted, label / page_owner: boot → after churn → end (of 8) | 1 / 2 → 4 / 5 → 4 / 5 | 1 / 2 → **2 / 2 → 3 / 2** | 1 / 2 → 2 / 3 → 3 / 3 | 1 / 2 → 3 / 4 → 3 / 3 |
| `ZONE_NORMAL` regions beyond boot at the end: label / page_owner (which) | 2 / 2 (5, 6) | 1 / **0** (5 by label: 26 blocks, 0 pages) | 1 / **0** (5 by label: 34 blocks, 0 pages) | 1 / 1 (8) |
| clean regions by page_owner at the end: all / `ZONE_NORMAL` (which) | 3 / 2 (1, 7, 8) | **6 / 4 (1, 2, 5, 6, 7, 8)** | 5 / 4 (2, 5, 6, 7, 8) | 5 / 3 (1, 2, 5, 6, 7) |
| regions beyond boot that took a claim in the trace, run ; fresh claims by fallback order | 7 ; o9 4 · o10 30 | 7 ; **o9 12** · o10 9 | 7 ; **o9 3** · o10 1 | 7 ; **o9 6** · o10 6 |
| his scan: partial sweeps / target tried → served | 94 / 405 → 331 | 0 / 534 → 519 | 0 / 831 → 664 | 0 / 536 → 510 |
| index: hits / exact empties ; entries walked (k) | — | 519 / 17 ; 57 | 821 / **167** ; 125 | 528 / 31 ; 69 |
| huge zero folio allocations ; whole-block requests through the index: tried / placed | 159 ; — | 163 ; **164 / 150** | 168 ; **177 / 173** | 170 ; **180 / 170** |
| order-9 claims of movable blocks in the trace (all paths) | 196 | 162 | 174 | 177 |
| movable requests taking whole free non-movable blocks ; blocks converted → movable | 692 ; 734 | 1 015 ; 1 106 | 925 ; 1 015 | 838 ; 963 |
| seeded + refilled blocks ; released blocks ; release passes | 74 ; 0 ; — | 414 ; 0 ; — | 0 ; 0 ; 0 | 322 ; 61 ; 23 391 |
| evacuation: requests ; blocks cleared ; pages migrated | 36 ; 51 ; 10 275 | 24 ; 69 ; 29 678 | 5 ; 42 ; 21 266 | 15 ; 47 ; 3 340 |
| Movable-gfp pages in non-movable blocks at the end (page_owner) | 1 572 | 1 843 | 2 588 | 2 217 |
| THP fault fallback share in the churn | 0.06 % | 0.06 % | 0.06 % | 0.06 % |
| pgsteal direct / kswapd in the churn (M pages) | 1.65 / 19.98 | 1.33 / 15.41 | 1.96 / 20.71 | 2.34 / 19.27 |
| allocstall (movable), run | 8 052 | 7 188 | 8 276 | 9 350 |
| compaction stalls / successes in the churn (k) | 57.8 / 42.8 | 57.2 / 43.7 | 58.0 / 43.5 | 61.2 / 43.8 |
| kswapd / kcompactd CPU s, run | 2.6 / 1.4 | 2.2 / 1.7 | 2.6 / 1.6 | 3.1 / 1.9 |
| churn work: compiles / cache passes / tree cycles | 145 852 / 30 481 / 3 226 | 143 512 / 30 145 / 3 195 | 144 538 / 30 028 / 3 212 | 144 804 / 30 048 / 3 201 |
| 1 GiB at the end: hugetlb got of 3, before / after compaction ; three-pass probe after compaction | 0 / 0 ; 0 / 0 / 0 | **1 / 3 ; 3 / 3 / 3** | 1 / 2 ; 2 / 2 / 2 | 1 / 1 ; 1 / 1 / 1 |

(Run deltas boot → `p5-before`, churn deltas boot → `pA-aged`; the host carried 5 guests for the first 2 h 12 min of the batch and 8
afterwards, so churn work is 7 % below batch A of `17` and the four runs are comparable with each other only. "Fresh claims" are
`host/claim_regions.py`'s: a non-movable claim in a region with no non-movable-labelled block at that moment, by the order of the
buddy taken.)

**4.2 The order-9 term after patch 6.** Every huge-zero-folio reallocation of the run reached the fallback path on all three index
arms (`thp_zero_page_alloc` 163 / 168 / 170 against `gigablock_claim_whole_tried` 164 / 177 / 180 — his breaches strip the
kernel-side lists of whole blocks, so `__rmqueue_smallest()` never has one), and the index placed **150 / 173 / 170** of them in
the target gigablock. In `17`'s three index runs every one of these ~160 requests per run went to the size-ordered search; the
regions they opened — 5, 6, 7 at +102 / +189 / +1 406 s and the DMA regions — were the same in every run. Here the order-9
openings are 12 / 3 / 6 fresh claims per run (`17` §3.2 counted 23 fresh claims in `gigaidxagecap/run1`, nearly all order 9),
the first of them at +1 745 s / +482 s / +665 s instead of +102 s, and they are the requests the index could not place: the
14 / 4 / 10 whole-block lookups that found the target exactly empty of order-9 and order-10 movable buddies (the index-empty
count rose with it: 17 / 167 / 31 against 1 / 4 / 8 in `17`, since a whole-block lookup is an exact-empty verdict whenever the
target holds no whole free movable block) and fell to the size-ordered search. That is the expectation of `17` §5.4 met for the
term it named — the miss by construction is gone, 150–173 of ~165 requests are placed where the policy wants them — and the
remainder re-labelled: a zero-folio reallocation that finds the target without a whole free movable block is the ⌈peak/r⌉ term
with his r = 0 whole blocks (`17` §5.2), not a miss, and it opens a region exactly as our kernel's `claim_fresh_forced` would if
the reserve were spent. Our kernel does not see it because its reserve keeps r = 32 whole blocks typed in the tainted region and
its strict refusal keeps them there; his tree's breaches (`gigablock_movable_claim_free` 838–1 015 blocks per run) hand them
back to the movable side as fast as seeding and claims type them.

**The breaches remain**, as expected: 1 015 / 925 / 838 whole non-movable blocks converted back to movable by movable requests
per run (his unchanged tree 692 in the same batch — more on the index arms because the index keeps more whole blocks typed
non-movable in the target, where the movable side finds and takes them), 1 843–2 588 Movable-gfp pages inside non-movable
blocks at the end by page_owner (his 1 572). Under strict refusal they are 0 (§3).

**The end state.** `gigaidxagecap/run2` ends with `ZONE_NORMAL` at the boot region alone by page_owner (regions 5–8 hold no
non-movable page; region 5 keeps 26 non-movable labels on blocks his worker emptied), 6 clean regions of 8 — more than our
production form's 5 — and the first 3 of 3 gigantic pages after compaction any kernel has produced on this mix (`16`, `17`:
0–2). The unseeded arm ends the same way by page_owner (region 5 labelled, empty) with 5 clean regions; the release arm keeps
region 8 (opened at +1.7 s of the churn by an order-10 `dd` claim when the target was still filling, 70 labelled blocks and
6 non-movable pages at the end). The one thing the worker's timing still decides is whether the labels of a region it has
emptied are gone by the snapshot; what it no longer decides is whether non-movable pages sit outside the boot region, because
the order-9 request that kept re-opening regions behind it is now placed.

### 4.3 Batch F (the same four arms, 2026-11-19 01:33 → 04:52 UTC, four guests next to four others until 02:40, then next to three)

| | `gigaagecap/run6` (his) | `gigaidxagecap/run3` (index, patch 6) | `gigaidxagecapnoseed/run3` (index, no seeding) | `gigaidxagecaprelgate/run3` (index, release on gate) |
|---|---|---|---|---|
| regions tainted, label / page_owner: boot → after churn → end (of 8) | 1 / 2 → 5 / 5 → 5 / 5 | 1 / 2 → **1 / 2 → 2 / 2** | 1 / 2 → **1 / 2 → 2 / 2** | 1 / 2 → 2 / 3 → 2 / 3 |
| `ZONE_NORMAL` regions beyond boot at the end: label / page_owner (which) | 3 / 3 (5, 6, 7) | 1 / **0** (6 by label: 18 blocks, 0 pages) | 1 / **0** (6 by label: 32 blocks, 0 pages) | 1 / 1 (8: 3 blocks, 405 pages) |
| clean regions by page_owner at the end: all / `ZONE_NORMAL` (which) | 3 / 1 (1, 2, 8) | **6 / 4 (1, 2, 5, 6, 7, 8)** | **6 / 4 (1, 2, 5, 6, 7, 8)** | 5 / 3 (1, 2, 5, 6, 7) |
| regions beyond boot that took a claim in the trace, run ; fresh claims by fallback order | 7 ; o10 10 | 7 ; **o9 3** · o10 4 | 6 ; **o9 5** · o10 7 | 7 ; **o9 6** · o10 4 |
| first opening of each Normal region beyond boot (churn seconds; `17` §3.2: +102 / +189 / +285–1 406 s on the 5-patch build) | 5: −12, 6: +1, 7: +259, 8: +300 | 8: +2 (o10 `dd`), 7: +1 049, 6: +7 855, 5: +9 129 | 7: +11, 5: +2 852, 6: +5 118 | 8: +2 (o10 `dd`), 5: +131, 6: +489, 7: +1 576 |
| his scan: partial sweeps / target tried → served | 79 / 304 → 250 | 0 / 468 → 458 | 0 / 538 → 532 | 0 / 553 → 533 |
| index: hits / exact empties ; entries walked (k) | — | 459 / 10 ; 62 | 532 / 5 ; 67 | 541 / 31 ; 68 |
| huge zero folio allocations ; whole-block requests through the index: tried / placed | 156 ; — | 162 ; **172 / 164** | 156 ; **164 / 155** | 158 ; **174 / 163** |
| order-9 claims of movable blocks in the trace (all paths) | 159 | 169 | 162 | 172 |
| movable requests taking whole free non-movable blocks ; blocks converted → movable | 798 ; 873 | 1 007 ; 1 067 | 663 ; 716 | 1 089 ; 1 176 |
| seeded + refilled blocks ; released blocks ; release passes | 332 ; 1 ; — | 440 ; 0 ; — | 0 ; 0 ; 0 | 455 ; 69 ; 23 301 |
| evacuation: requests ; blocks cleared ; pages migrated | 40 ; 51 ; 11 657 | 7 ; 42 ; 19 392 | 21 ; 58 ; 54 583 | 25 ; 51 ; 15 759 |
| Movable-gfp pages in non-movable blocks at the end (page_owner) | 433 | 1 239 | 2 235 | 1 753 |
| THP fault fallback share in the churn | 0.06 % | 0.06 % | 0.06 % | 0.07 % |
| pgsteal direct / kswapd in the churn (M pages) | 1.55 / 16.80 | 1.19 / 11.98 | 1.82 / 22.64 | 1.29 / 13.25 |
| allocstall (movable), run | 7 337 | 6 633 | 8 115 | 7 265 |
| compaction stalls / successes in the churn (k) | 57.1 / 43.0 | 55.0 / 42.5 | 58.0 / 42.8 | 56.5 / 42.4 |
| kswapd / kcompactd CPU s, run | 2.8 / 1.5 | 2.0 / 1.4 | 4.2 / 2.4 | 2.3 / 2.5 |
| churn work: compiles / cache passes / tree cycles | 119 658 / 24 250 / 2 862 | 119 260 / 24 436 / 2 735 | 117 959 / 23 712 / 2 865 | 117 037 / 22 992 / 2 927 |
| 1 GiB at the end: hugetlb got of 3, before / after compaction ; three-pass probe after compaction | 1 / 1 ; 1 / 1 / 1 | **1 / 3 ; 3 / 3 / 3** | 1 / 1 ; 1 / 1 / 1 | 1 / 2 ; 2 / 3 / 3 |

(The host carried 8 guests for the first 67 min of this batch, hence 18 % less churn work than batch E; the four runs are
comparable with each other only.)

### 4.4 Three runs per index arm: what is the rule

`17` §6 asked whether `ZONE_NORMAL` at boot + 1 at the end of the three production index runs was the rule or what his
evacuation worker happened to have cleared. The repeats were made on the 7-patch build, so run1 (5 patches, `17`) and runs 2–3
(patch 6 on) are two different kernels and are read as such:

| arm | run (build) | `ZONE_NORMAL` beyond boot at the end: label / page_owner | clean regions, all / Normal | fresh claims o9 / o10 | first Normal opening beyond boot (churn s) |
|---|---|---|---|---|---|
| `gigaidxagecap` | 1 (5 patches, `17` §3.1) | 2 / 2 (7, 8) | 3 / 2 | ≈ 20 / 3 | 8: +25 |
| | 2 (patch 6) | 1 / 0 (5 labelled, empty) | 6 / 4 | 12 / 9 | 8: +2 |
| | 3 (patch 6) | 1 / 0 (6 labelled, empty) | 6 / 4 | 3 / 4 | 8: +2 |
| `gigaidxagecapnoseed` | 1 (5 patches, `17` §3.2) | 1 / 1 (8) | 4 / 3 | ≈ 18 / 4 | 8: +27 |
| | 2 (patch 6) | 1 / 0 (5 labelled, empty) | 5 / 4 | 3 / 1 | 7: +482 |
| | 3 (patch 6) | 1 / 0 (6 labelled, empty) | 6 / 4 | 5 / 7 | 7: +11 |
| `gigaidxagecaprelgate` | 1 (5 patches, `17` §3.2) | 1 / 1 (8) | 4 / 3 | ≈ 18 / 8 | 8: +25 |
| | 2 (patch 6) | 1 / 1 (8) | 5 / 3 | 6 / 6 | 8: +2 |
| | 3 (patch 6) | 1 / 1 (8) | 5 / 3 | 6 / 4 | 8: +2 |
| `gigaagecap` (his, control) | 3–6 | 2–3 / 2–3 | 2–3 / 0–2 | o10 10–30, o9 0–4 | 5–8: −12 to +300 |

(Run1's fresh-claim counts are `17` §3.1–3.2's 23 fresh claims and the "182 / 182 order-9 claims against 197 seeded" reading,
nearly all order 9; the trace reader was run on them in `17` with the same definition.)

**The rule, with patch 6: `ZONE_NORMAL` ends at boot + 0 by page_owner on the index arm and the unseeded arm (4 of 4 runs),
boot + 1 by label (a region his worker emptied, whose labels the next claims-and-frees have not yet turned back), and boot + 1
by both views on the release arm (2 of 2).** What differs between runs is now only *when* the few remaining order-9 fallthroughs
land (3–12 per run, at +11 s to +9 129 s) and whether the worker's last pass has cleared them by the snapshot — the regions they
open hold 1–18 claims and are emptied within the churn in every run of the first two arms. The release arm's region 8 is a
different opening: at +2 s of the churn an order-10 `dd` claim (the page-cache file being written while the target still fills)
takes a whole block in region 8 in both runs, and with the release pass draining the target's whole blocks (61–69 returned per
run) region 8 keeps taking claims (43–49 in the trace) and stays labelled and populated to the end (3–6 blocks, 6–405 pages) —
the same mechanism `17` §4.2 saw memory-full, at headroom: the release returns the blocks the target would otherwise serve its
next claims from. So the end state of `17` was indeed the worker's timing on a tree whose order-9 request kept re-opening
regions behind it; with that request placed, boot + 0 is the rule and the worker's timing shows only in labels.

**Against the production form.** Our v2 ends the production mix at 4 / 3 (label / page_owner) with 5 clean regions and one
region opened at the storm (`claim_fresh` 1 = `claim_fresh_forced` 1, `27`); his tree with the index and patch 6 ends at 2 / 2
with 6 clean regions and no `ZONE_NORMAL` opening left at the end — one more clean region than ours, because his worker
empties the region the storm opened while our kernel keeps it (our evacuation of `23` is not in the form). That is the misses
term closed on his tree (the scan and the order-9 bypass) with the breaches term still open (838–1 089 whole blocks per run
breached, 1 239–2 588 Movable-gfp pages inside non-movable blocks at the end); the strict refusal closes the second and, with
the accounting of §3, no longer costs what `17` §5.3 measured. The two terms are now closed separately on his tree; closing
both at once on the production mix (a `gigastrictagecapacct` run) is the one combination not run here (§7).

## 5. His visit budget at > 64 gigablocks: the 128 GiB / 32 vCPU guest (batch G)

**5.1 The geometry.** `host/big29_batch.sh` boots a 128 GiB / 32 vCPU guest (four small-guest equivalents; two of them are the
whole host, so the batch launched only when no other guest ran — after a 410-minute wait, 2026-11-19 04:53 → 11:42 UTC, logged in
`results/logs/big29-G.log`) with a 384 GiB sparse second disk; `guest/suite_big29.sh` is `suite_big26.sh` with the mix scaling of
`19` §3 (627 file-tree directories of 500 files, 16 anon workers, a 32 GiB page-cache file, the 512 MB storm cap and 3 GiB
phase-4 memcg unchanged). `ZONE_DMA` = regions 1–3, `ZONE_NORMAL` = regions 4–128: **125 gigablocks**, the first geometry on
which his per-claim visit budget (`GIGABLOCK_CLAIM_GIGABLOCK_LIMIT` = 64 mixed gigablocks checked per claim) can bind. Arms
`gigaagecap-128g/run1` (his tree) and `steer10rdagecaprsv32wmstrictacct-128g/run1` (our v2), production mix, one batch
(11:42 → 15:09 UTC, nothing else on the host).

**5.2 Result** (run deltas boot → `p5-before`; `17` / `19` numbers for comparison):

| | `gigaagecap-128g/run1` (his, 125 Normal gigablocks) | `gigaagecap-64g/run1–2` (his, 61; `19`) | `steer10rdagecaprsv32wmstrictacct-128g/run1` (ours, **steering off in `ZONE_NORMAL`**, §5.4) | `steer10rd…acct-64g/run1` (ours, v2 at 64 GiB; `27`) |
|---|---|---|---|---|
| regions tainted of N, label / page_owner: boot → after churn → end | 5 / 6 → 41 / 42 → **41 / 42** of 128 | 3 / 4 → 18 / 19, 13 / 14 of 64 | 2 / 6 → 2 / 57 → 2 / 58 of 128 (label view is the DMA zone only) | 6 / 4 → 6 / 4 → 6 / 4 |
| clean regions by page_owner at the end: all / `ZONE_NORMAL` | **86 / 84** | 45 / 43, 50 / 48 | 70 / 68 | 60 / 58 |
| regions opened beyond boot (label view), churn → run ; when | **50 → 50**, all within the first 13 s of the churn (+0.9 … +12.6 s; 50 fresh order-10 claims by `dd`, `bash`, `mkdir`, 1 order-9) | 15–16, in the first 2 s | 0 (DMA) ; Normal: 57 regions hold non-movable pages, 1 340 claims counted fresh (unsteered) | 0 ; `claim_fresh` 2 (forced 2) |
| his scan: partial sweeps (4-block-walk budget) / full sweeps / step budget ; target tried → served ; mixed-search hits | **303 / 0 / 0** (all 303 by the 2-min sample) ; 324 → 152 ; 180 | 115–122 / 0 / 0 ; 221–238 → 144–150 ; 172–198 | — | — |
| his claims with nothing free / smaller only ; gigablocks skipped as fully non-movable | 234 / 85 ; 72 | 117–120 / 99–110 ; 24 | — | — |
| mixed gigablocks (label view), peak during the churn → end | 55 → 41 (of 128) | 18–19 → 13–18 (of 64) | — | — |
| his evacuation: requests ; gate verdicts open / wmark | **0** ; 0 / 139 | 0 ; 0 / 35–60 | — | — |
| claims in the storm (trace) | **0** (the storm's non-movable demand came from the typed lists of the 41 opened regions) | — | 0 | 0 |
| THP fault fallback share in the churn ; allocation stalls (movable), run | 0.000 % ; 598 | 0.000 % ; 135–155 | 0.001 % ; 1 501 | 0.000 % ; 76 |
| pgsteal direct / kswapd in the churn (M pages) | 0.03 / 0.39 | 0.00 / 0.00–0.19 | 0.12 / 1.28 | 0.02 / 5.90 |
| kswapd / kcompactd CPU s, run ; kcompactd share of the guest | 0.7 / 34.6 ; 0.010 % | 0.0–0.3 / 23.7–28.5 ; 0.014–0.016 % | 0.6 / 58.0 ; 0.017 % | 2.5 / 17.9 ; 0.010 % |
| churn work: compiles / cache passes / tree cycles | 184 378 / 2 082 / 298 | 148 615–193 861 / 3 351–4 562 / 464–587 | 182 962 / 2 079 / 294 | 192 233 / 4 404 / 560 |
| 1 GiB at the end: hugetlb got of 62, before / after compaction ; three-pass probe after compaction | 62 / 62 ; 62 / 62 / 62 | 31 / 31 of 31 | 61 / 62 ; 62 / 62 / 62 | 31 / 31 of 31 |

**5.3 Does the visit budget bind, and does `gigablock_claim_partial_scan` become a full-sweep miss?** No, and no. His misses
at 128 GiB are the same kind as at 8 and 64 GiB — the 4-content-scan walk budget (`gigablock_claim_partial_scan` 303, against
115–122 at 64 GiB and 94–106 at 8 GiB), spent in the first seconds of the churn when the target gigablock still fills — and the
full-sweep counter (`gigablock_claim_full_scan`, the cursor having passed every block of a gigablock) is 0 as at every size. The
gigablock-visit budget is decremented only for gigablocks the claim may serve from (mixed and not full,
`gigablock_can_serve_claim()`), so it binds only when a claim checks more than 64 mixed gigablocks in one pass; his tree
mixed at most 55 of the 125 here (41 at the end), so the budget had 9 to spare at the peak and the mixed-search loop still
reached every candidate. At this mix his tree mixes a roughly constant 30–45 % of the zone's gigablocks (4–6 of 8, 13–19 of 61,
41–55 of 125) in the first seconds of load, so > 64 mixed gigablocks needs ≥ ~160 `ZONE_NORMAL` gigablocks — a guest of
≈ 192–256 GiB, which is 6–8 small-guest equivalents and half the host's RAM on its own. The budget is a property of his design
that this host cannot make bind with the production mix; what the 128 GiB run shows instead is the term that does scale: the
first-seconds openings grow with the zone (4 → 15 → 50 regions as N goes 8 → 61 → 125), every one of them an order-10 fallback
by a page-cache or shell request while the target gigablock has no whole free movable block yet (`gigablock_claim_nothing_free`
234), and his evacuation never ran (0 requests; the gate's watermark verdict closed it 139 times) because the non-movable free
pool sat above the high watermark for the whole run. The 41 opened regions then served the storm entirely from their typed
lists (0 claims in the storm's trace), which is the pool doing what his design intends, at the cost of 41 of 125 regions. By
page_owner 86 of 128 regions are clean at the end and all 62 gigantic pages the probe asks for are produced, as at 64 GiB.

**5.4 Our v2 did not run as v2 at 128 GiB — the series caps a zone at 64 regions.** `STEER_MAX_REGIONS` is 64
(`include/linux/mmzone.h`, the size of the per-zone arrays `steer_nm`, `steer_free_pages`, `steer_free_blocks`,
`steer_wm_region_next`), and `mm/mm_init.c` sets `steer_nregions = 0` for a zone that spans more: on this guest `ZONE_NORMAL`
has 125, so the debugfs report shows `zone Normal … nregions 0`, no index, no reserve, no watermark and no refusal for the
Normal zone, while the DMA zone (3 regions) is steered as usual. The arm therefore ran the unsteered kernel in `ZONE_NORMAL`
(`claim_fresh` 1 340 is every typed-list fallback counted as fresh with no region to steer to; 0 forced, 0 refusals, 0
watermark passes) and ended with 57 of 128 regions holding non-movable pages, 70 clean — behind his tree's 86. **This row
measures nothing about the production form**; it measures a limit of our implementation that `19` (61 regions) and `27` did
not reach, and it is filed as its own item in `TODO.md`: lift the cap (the arrays are a few hundred bytes per region; the exact
index `steer_free` is already sized per zone) and rerun v2 at 128 GiB. The bound's statement is unaffected (it is per region
count N, with no N in the proof), but a kernel that enforces it must cover the zone, and this one does not above 64 regions.
Containment at 128 GiB on our side is therefore not reported here; the 64 GiB column (`27`: 6 / 4 regions, 60 clean, 0 opened)
is the largest geometry where v2 has run.

**5.5 Cost.** Both guests paid nothing visible on the requester side (THP fallback ≤ 0.001 %, 600–1 500 stalls in 3 h on
32 vCPUs); his kcompactd spent 35 s and ours 58 s (0.01–0.02 % of the guest), the 58 s being the plain kernel's compaction plus
the DMA zone's watermark work. Same-batch, the two are comparable with each other only.

## 6. Reading

The goal is the project's: a formalized, specified, bounded anti-fragmentation mechanism for the page allocator, with the 1 GiB
region as the unit of measurement, not a 1 GiB page feature. `16` measured Rik van Riel's tree against the bound of `15` §3 and
attributed his region count to the two error terms; `17` put our mechanism for each term into his tree and found, for each, a
remainder it could not reach. This note closes both remainders, one patch each, and reads them in the bound's terms:

**6.1 The misses term has three parts on his tree, and all three are now zero or named.** The scan budget (`17` §5.1: the index
removes it, partial scans 106 → 0, confirmed again in six runs here: 0 partial sweeps against 79–94 on his tree in the same
batches); the request class the placement path never saw (§2 / §4 here: `order >= pageblock_order`, one condition, 150–173 of
~165 requests per run placed, the openings at +102 / +189 / +1 406 s gone); and what is left when both are gone — 3–12 claims per
run that found the target gigablock without a whole free movable block and opened a region through the size-ordered search —
which is not a miss at all but the ⌈peak/r⌉ term with his r = 0 (`17` §5.2), the same event our kernel counts as
`claim_fresh_forced` when the reserve is spent. The misses term is exactly what the model says it is: a claim made on an
incomplete view. His tree's view is complete now at every order, and `ZONE_NORMAL` ends at boot + 0 by page_owner.

**6.2 The breaches term closes under the strict refusal, and its cost was a misaccounting, not a price of the rule.** `17` §5.3
measured the strict hybrid at 36–40 % THP fallback memory-full, kswapd asleep, the refused requests opening every `ZONE_DMA`
region, and concluded that his gate could not pay for the refusal and a watermark was needed. Half of that stands: nothing in
his tree holds whole free blocks for the movable side, and §3's one region opened at the storm is that missing reserve. The other
half does not: the cost came from a watermark check that counted, for a movable request, pages the refusal would deny it — the
non-movable pool — so the slow path saw a balanced zone and kswapd never woke. Told the truth (patch 7: the CMA / highatomic
discount pattern applied to `nr_free_nonmovable`, kswapd's balance test and compaction's suitability and finish tests calling the
same function, a refusal waking kswapd), the strict hybrid costs *less* than his unchanged tree on the requester side (THP
fallback 1.19 % against 2.56 %, direct reclaim 0.93×, stalls 0.83×), keeps the DMA zone untouched (0 refused requests reached it),
and holds our v2's containment. This is `26`'s result on our tree a second time, on a tree that is not ours: the accounting is
the part of the mechanism that makes the strict reserve affordable, and it is the kernel's own balance loop (Johannes Weiner's
`defrag_mode` pattern) rather than anything new.

**6.3 What his tree still lacks is r.** With both terms closed, his tree memory-full opens exactly one region at the storm
(§3), as ours does — but ours opens it because r = 32 whole blocks per tainted region were spent (`claim_fresh_forced` 1 =
`claim_fresh` 1), his because the target held none to begin with (`gigablock_claim_index_empty` 6–7 at the storm start). The
bound is the same statement on both: tainted ≤ boot + ⌈peak/r⌉, misses 0, breaches 0; what the reserve buys is the *r* in the
denominator, and at 8 GiB with one storm the two give the same count. At scale the difference is the number of regions the
first seconds of load open: 15 of 61 on his tree at 64 GiB (`19` §4), 50 of 125 at 128 GiB (§5), 0 on ours at 64 GiB — and at
128 GiB ours was not measured, because the series caps a zone at 64 regions (§5.4), which is the one thing this note found
missing on our side.

**6.4 Lineage.** His: the gigablock accounting, the target and the claim path, seeding and refill, the evacuation worker and
its gate, the release pass, the strict refusal's placement (our patch 9 ported to his `__rmqueue()` in `17`). Ours: the exact
index (`17`, patch 1–2), the one condition that puts whole-block requests through it (patch 6), the strict refusal (patch 4) and
its accounting (patch 7, from our patch 15 of `26`), and the reading of each in the bound's terms. The kernel's: the CMA and
highatomic discounts in `__zone_watermark_unusable_free()` / `__zone_watermark_ok()` that the accounting copies, and
`defrag_mode`'s `pgdat_balanced()` as the pattern of a balance test that counts only what the caller may take. The proof: the
two error terms of `Refinement.ktrace_bound` are instantiated on his tree by the same counters as on ours (`claim_whole_placed`
for the view's completeness at every order, `movable_refused` with 0 Movable-gfp pages in non-movable blocks for the breaches).

## 7. What could not be compared

* **Both patches on at once on the production mix.** Strict refusal with the accounting ran on the pilot (§3), the index with
  whole-block placement on the production mix (§4); a `gigastrictagecapacct` run (both terms closed, 3 h churn) is the
  combination not run. The pilot says the accounting's cost at headroom will be the production form's or less; it was not measured.
* **The index arms at scale.** `17` §6's item stands: the index arms have not run on the 64 GiB or 128 GiB guest; §5 runs his
  unchanged tree and (unsteered in `ZONE_NORMAL`, §5.4) our v2.
* **Our v2 at 128 GiB.** Not measured: `STEER_MAX_REGIONS` = 64 switches steering off for a zone of 125 regions (§5.4). The
  rerun after the cap is lifted is a `TODO.md` item; until then `27`'s 64 GiB runs are the largest geometry of the production form.
* **His visit budget.** Still not bound: it needs > 64 *mixed* gigablocks in one zone, which at this mix's 30–45 % mixing rate is
  a guest of ≈ 192–256 GiB (6–8 small-guest equivalents alone).
* **Two runs of the strict pilot arms.** `gigastrictpilotcap` has run1 (5 patches) and run2 (7 patches, patch 6 on, no order-9
  request reached the claim path on either), `gigastrictpilotcapacct` one run; the accounting's numbers are a mechanism with
  counters behind it (refusals 83 M → 65 k, 31 k wakes, 1.6 M denials, kswapd 0 → 380 M pages), not a spread, and read as such.
* **Cost across batches.** The host carried 5 guests through P, 5 then 8 through E, 8 then 7 through F; churn work differs by up
  to 18 % between batches and every cost figure is compared inside its own batch only (`AGENTS.md`).
* **The label view undercounts transient openings** and the trace view counts every claim; §4.4 reads the end state by
  page_owner and names the labelled-but-empty regions.
* **Order-9 requests other than the zero folio** do not occur in these mixes; patch 6 covers order 10 too, untested by the mixes.
* **The OOM override of his strict refusal.** Patch 4 refuses every movable request on the non-movable lists, OOM victims and
  `ALLOC_NO_WATERMARKS` requests included (our patch 9 has `mov_refused_override`); no run has hit it, and it is noted, not fixed.

## 8. Reproduce

```bash
cd /raid/ziy/src/linux-giga && git checkout giga-index            # patches 1–7; or: git am kernels/gigablock-index/*.patch on gigablock-v7.3
KSRC=/raid/ziy/src/linux-giga KBUILD=/raid/ziy/build/linux-gigaidx ~/workspace1/qemu-img/build-kernel.sh   # -> /raid/ziy/build/linux-gigaidx/arch/arm64/boot/Image
cd ~/workspace1/repos/MM-specs/experiments/quick-suite
nohup ./host/giga29_driver.sh > results/logs/giga29-driver.log 2>&1 &    # batches P, E, F (each waits for host room), then G (waits for an empty host)
./host/giga29_tables.sh                                                   # -> findings/29-gigablock-opens-tables.md
python3 -I host/claim_regions.py results gigaidxagecap                    # claims per region and the opens, by fallback order, from the extfrag trace (slow)
```
