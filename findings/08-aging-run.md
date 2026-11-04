# 08 — Aging run: does region steering beat v7.3 once the free lists are scrambled?

Date: 2026-10-30. Kernels: v7.3 (`baseagecap`) and v7.3 + `steer-oct2026` patches 1–3
(`steeragecap`: steering, bit 1; `steerpackagecap`: steering + R3 packing, bits 1|4).
Suite: `experiments/quick-suite/` with the new arm token `age` (3 h of mixed churn before
phase 1) and the `cap` token of `07` §3c (phase-1 storm inside a 512 MB memcg), two fresh
boots per arm, six 8 GiB / 8 vCPU guests in parallel on the 72-core host. Every column:
`08-aging-run-tables.md`. Probes: `guest/region_taint.py` (per 1 GiB region, kpageflags
content view and page_owner view, migrated records excluded), now taken at every snapshot
(`snap/<tag>.taint.json`, `host/taint_table.py`), a sampler every 15 min during the churn
(`age/`, `host/age_series.py`), the steer counters, and the whole-run `mm_page_alloc_extfrag`
trace, from which every claim can be attributed to a 1 GiB region and a task.

## 1. The question and the protocol

`07` §3c ended in a tie: with the storm capped to half a region, v7.3 and the steering
kernel both finish at boot taint + 1 region, because v7.3's claim takes the head of the
order-10 Movable free list and after boot that list is in pfn order, so base packs at the
bottom of the zone by accident. A 90 s hand-run mix did not change that. The open question
was whether hours of churn scramble the lists enough for the two policies to separate.

**Phase A (`age`)**, inserted between the boot probes and the storm, runs for `AGE_T` = 10 800 s:

* anonymous allocate/touch/free cycles (`stress-ng --vm 4`) over 25, 50, 35, 45, 30, 40 % of
  RAM in 45 s rounds, every other round with `MADV_HUGEPAGE` (order-9 allocations and frees);
* fork/pthread bursts (`stress-ng --fork 2 --pthread 1`) and a gcc compile loop (fork+exec of
  gcc, cc1, as, ld);
* build-like slab churn: a tree of 20 k small files created, stat'ed, read and removed, over and over;
* page cache: a file of 1/4 of RAM read again and again, caches dropped (`drop_caches` = 3)
  every fourth pass, which frees pages in LRU order, not pfn order.

Peak utilisation is ≈ 75 % of RAM (anon 50 % + the 2 GiB file + slab); `MemFree` at the
samples ranges from 2.1 to 6.1 GB. Per run the churn did ≈ 142 k compiles, 3.4 k tree
cycles, 29.6 k page-cache passes and 239 anon rounds — the same within 2 % across all six
guests, so the kernels saw the same work. No OOM kill occurred during the churn (the
phase-4 memcg kills are the suite's usual ones). The churn ends with `drop_caches`, a
`pA-aged` snapshot, then the capped storm and the normal phases follow.

A pilot with a heavier mix (anon up to 70 % plus a 3/8-of-RAM file: memory full, 0.3–0.5 GB
free) is kept as `results/steerpackagecap/pilot-pressure` and discussed in §3.5; the
production mix was lowered so that non-movable fallbacks keep a choice of blocks.

**What aging does to the free lists.** After boot `ZONE_NORMAL` has 1 084–1 093 free
order-10 Movable buddies and almost nothing at lower orders. After the churn, with the
same 7.6 GB free, it has 360–587 order-10 buddies, 320–540 of order 9 and 1–3 k at each
order below — half of the free memory sits in buddies smaller than a pageblock — and the
order of the order-10 list no longer has anything to do with pfns (the trace of §2.2 shows
claims landing in every region from the first second). This is the regime the question
asked for.

## 2. Results

### 2.1 Regions tainted: boot → after churn → after the capped storm → end

Blocks with allocated non-movable pages per 1 GiB region (page_owner view; regions 4–8 are
`ZONE_NORMAL`, 1–3 `ZONE_DMA`; region 2 stays clean in every run and is omitted). The
content view (kpageflags, includes pcp-held pages) gives 4 → 7 → 7 → 7 regions of 8 in
every run of every arm.

| run | region | boot | after churn | after storm | end (p5-before) |
|---|---|---|---|---|---|
| `baseagecap/run1` | 3 / 4 / 5 / 6 / 7 / 8 | 1 / 147 / 0 / 0 / 0 / 0 | 2 / 154 / 19 / 14 / 23 / 6 | 2 / 182 / 75 / 74 / 71 / 43 | 2 / 183 / 75 / 74 / 71 / 43 |
| `baseagecap/run2` | 1, 3 / 4 / 5 / 6 / 7 / 8 | 0, 1 / 145 / 0 / 0 / 0 / 0 | 1, 1 / 161 / 14 / 20 / 17 / 3 | 1, 1 / 175 / 64 / 65 / 67 / 87 | 1, 1 / 177 / 64 / 65 / 68 / 87 |
| `steeragecap/run1` | 3 / 4 / 5 / 6 / 7 / 8 | 1 / 0 / 0 / 0 / 0 / 146 | 3 / 5 / 1 / 29 / 9 / 172 | 3 / 53 / 1 / 109 / 84 / 202 | 3 / 53 / 1 / 109 / 85 / 203 |
| `steeragecap/run2` | 3 / 4 / 5 / 6 / 7 / 8 | 1 / 0 / 0 / 0 / 0 / 147 | 2 / 12 / 6 / 10 / 19 / 175 | 2 / 98 / 6 / 49 / 111 / 185 | 2 / 98 / 6 / 49 / 111 / 185 |
| `steerpackagecap/run1` | 3 / 4 / 5 / 6 / 7 / 8 | 1 / 0 / 0 / 0 / 0 / 147 | 3 / 1 / 7 / 12 / 23 / 162 | 3 / 1 / 33 / 116 / 102 / 190 | 3 / 1 / 33 / 116 / 102 / 190 |
| `steerpackagecap/run2` | 3 / 4 / 5 / 6 / 7 / 8 | 1 / 0 / 0 / 0 / 0 / 145 | 3 / 8 / 10 / 6 / 23 / 160 | 2 / 66 / 120 / 6 / 95 / 164 | 2 / 66 / 122 / 6 / 96 / 164 |
| **regions with such pages, all runs** | | 2 | 6 (`base` run2: 7) | 6 (7) | 6 (7) |

Steer label counters (non-movable-labelled blocks per `ZONE_NORMAL` region 4…8; claims
into tainted / fresh regions, cumulative):

| run | boot | after churn | after storm | end | claims tainted / fresh: churn end → run end |
|---|---|---|---|---|---|
| `steeragecap/run1` | `0 0 0 0 234` | `5 1 29 9 256` | `55 1 109 85 286` | `63 1 119 107 292` | 452 / 5 → 593 / 5 |
| `steeragecap/run2` | `0 0 0 0 234` | `12 6 10 19 259` | `98 6 52 111 269` | `110 6 78 121 269` | 469 / 4 → 609 / 4 |
| `steerpackagecap/run1` | `0 0 0 0 234` | `1 7 12 23 246` | `1 37 116 103 274` | `1 63 122 107 274` | 855 / 4 → 996 / 4 |
| `steerpackagecap/run2` | `0 0 0 0 232` | `9 10 6 23 244` | `69 120 6 95 248` | `91 138 6 107 248` | 912 / 4 → 1061 / 4 |

Label-tainted regions: 3 of 8 at boot, 7 of 8 after the churn, in all four steer runs.
Steals by non-movable requests: 0 everywhere.

### 2.2 Where the claims went (trace, `change_ownership=1`, non-movable requests)

Claims per 1 GiB region (regions 1–3 are `ZONE_DMA`, used when `ZONE_NORMAL` is below its
watermark during the anon peaks):

| run | during the churn (3 h) | during the capped storm |
|---|---|---|
| `baseagecap/run1` | 1:59 2:52 3:43 4:34 5:71 6:67 7:52 8:23 (401) | 4:14 5:29 6:30 7:24 8:19 (116) |
| `baseagecap/run2` | 1:43 2:45 3:61 4:42 5:64 6:68 7:53 8:23 (399) | 4:7 5:25 6:24 7:26 8:43 (125) |
| `steeragecap/run1` | 3:137 4:7 5:5 6:80 7:10 8:143 (382) | 4:25 6:40 7:38 8:15 (118) |
| `steeragecap/run2` | 3:159 4:16 5:6 6:9 7:78 8:130 (398) | 4:43 6:21 7:46 8:5 (115) |
| `steerpackagecap/run1` | 1:2 3:329 4:22 5:20 6:27 7:137 8:247 (784) | 5:15 6:52 7:40 8:14 (121) |
| `steerpackagecap/run2` | 1:1 3:330 4:24 5:40 6:26 7:159 8:262 (842) | 4:30 5:55 7:36 8:2 (123) |

Base's churn claims are uniform over all eight regions in every half hour of the run
(`08-aging-run-tables.md` has the per-half-hour split); the storm's are uniform over the five
`ZONE_NORMAL` regions. The steering kernel puts every `ZONE_DMA` claim into the boot-tainted
region 3 (none into 1 or 2, against ≈ 100 each on base) and 80–90 % of its `ZONE_NORMAL`
churn claims into region 8 plus one more region; the storm's claims, however, spread over
four regions on both steer arms.

The first claim into each `ZONE_NORMAL` region, steer kernel (time from the start of the churn,
fallback order is the order of the buddy taken):

| run | region 5 | region 6 | region 7 | region 8 (tainted) | region 4 |
|---|---|---|---|---|---|
| `steeragecap/run1` | claim 128, +2570 s, order 9 | **claim 1, +0.5 s**, order 10 | claim 11, +0.7 s | claim 16, +0.8 s | claim 31, +2.9 s |
| `steeragecap/run2` | **claim 1, +0.5 s**, order 10 | claim 4, +0.6 s | claim 9, +0.7 s | claim 14, +0.8 s | claim 25, +1.3 s |
| `steerpackagecap/run1` | **claim 1, +0.6 s**, order 10 | claim 6, +0.7 s | claim 13, +0.8 s | claim 21, +1.0 s | claim 28, +1.9 s |
| `steerpackagecap/run2` | **claim 1, +0.7 s**, order 10 | claim 3, +0.8 s | claim 11, +1.0 s | claim 25, +1.5 s | claim 28, +2.0 s |

### 2.3 Residue and capability at the end

| medians of two runs | `baseagecap` | `steeragecap` | `steerpackagecap` | (`basecap`, `07`, no aging) |
|---|---|---|---|---|
| page_owner non-movable pages: boot → after churn → end | 59.2 k → 61.6 k → 124.8 k | 59.3 k → 61.7 k → 100.8 k | 59.3 k → 61.9 k → 99.2 k | 59.3 k → — → 136 k |
| blocks with such pages: boot → after churn → after storm → end | 147 → 218 → 454 → 456 | 148 → 222 → 452 → 453 | 147 → 209 → 449 → 451 | 146 → — → 453 → 456 |
| `U_po` after storm / end (p5-before) | 0.111 / 0.111 | 0.110 / 0.110 | 0.110 / 0.110 | 0.108 / 0.109 |
| `U_2M` end (p5-after-compact) / scatter | 0.175 / 2.2 | 0.188 / 2.7 | 0.174 / 2.5 | 0.165 / 1.9 |
| 1 GiB regions with non-movable content (kpageflags), end | 7 of 8 | 7 of 8 | 7 of 8 | 5 of 8 |
| hugetlb 1 GiB got / asked at end; THP probe success / p99 | **1 / 3**; 1.000 / 76 µs | **1 / 3**; 1.000 / 77 µs | **1 / 3**; 1.000 / 71 µs | 3 / 3; 1.000 / 73 µs |
| blocks labelled Unmovable / Reclaimable at end | 240 / 260 | 250 / 258 | 245 / 261 | 248 / 272 |
| non-movable-labelled blocks full / partly free / empty, end | — | 74 / 377 / 58 | 72 / 378 / 55 | — |

The storm's survivors differ between the arms (124.8 k pages on base against ≈ 100 k on
the steer arms) because base kept ≈ 40 k pages of ext4 inodes the shrinkers had reclaimed on
the other kernels (`ext4_alloc_inode` 39.9 k pages in `baseagecap/run1` against 1.0 k in
`steeragecap/run1`; the storm cgroup's `slab_reclaimable` at the end of the storm varies
105–313 MB between runs of the same arm). That is shrinker timing, not placement, and it
does not show in `U_po`, which is identical.

## 3. Reading

### 3.1 Base no longer packs at the bottom — it never did under load

The pfn order that made v7.3 pack by accident in `07` §3c does not survive the first
second of a mixed load. Base's first claim of the churn lands in region 5, the next in
6 and 7, and over three hours its 400 claims are spread evenly over all eight regions of
both zones, half-hour after half-hour; the storm's 116–125 claims then spread evenly over
the five `ZONE_NORMAL` regions. The §3c result was a property of a quiet system — a storm
started on lists that nothing had touched since boot — not of the allocator. Under
sustained load the largest-buddy pick is a random pick of regions, as `BinModel.base_can_scatter`
says it can be.

### 3.2 Steering does not end with fewer tainted regions — it spends them in the first second

All six runs end at 7 of 8 regions with non-movable content and 6 (one base run: 7) with
allocated non-movable pages; the steer counters say 7 of 8 label-tainted regions from
the end of the churn onwards. Steering therefore does **not** beat v7.3 on the region count
after aging.

The counters and the trace say why, and it is not the hours of scrambling. Within 0.5–3 s of
the start of the churn — the moment `dd`, four `stress-ng --vm` workers, the fork/pthread
stressors and the first compiles all start — the steering kernel makes four to five *fresh*
claims, one into each of the clean regions 4, 5, 6 and 7, and never another one afterwards
(`claim_fresh` stays at 4–5 for the remaining three hours and the storm; the one exception is
`steeragecap/run1`'s region-5 claim, number 128 at +2570 s, order 9 — the table of §2.2 has it; and this kernel
had no forced-claim counter, so "sampling miss" is an inference from the timing, confirmed only indirectly by the
exact index of `12` — erratum 2026-11-03). Every one of the first-seconds claims took an order-10 buddy, so this is
not a fall-back to a short low-order list: at those
instants none of the 64 entries that `steer_pick` samples (32 from the head, 32 from the
tail of the order-10 Movable list, of ≈ 1 080) lay in region 8, the only tainted region,
and the policy's fresh rule — "the highest clean region" — chose the highest clean region
*present in the sample* (region 6 before region 7 in `steeragecap/run1`). After the first
second every `ZONE_NORMAL` region carries at least one non-movable block, every candidate
the sampler sees is "tainted", and from then on the pick is "the most-tainted region among
64 random entries": it does concentrate (80–90 % of the churn's `ZONE_NORMAL` claims into
region 8 plus one more region, against base's uniform spread; 100 % of the `ZONE_DMA`
claims into region 3, where the sample covers the small list well), but it can neither keep a
region clean nor stop the storm's claims from landing in four regions.

The sampling limitation that `07` §4 listed as a risk "after enough churn" therefore
bites immediately, as soon as a burst of movable allocations splits the head of the
order-10 list and the tail happens not to hold the tainted region's buddies. The fix is
not a larger `vm.steer_scan` (the list is a random permutation after the first second;
the sample has to be exhaustive to be reliable) but a per-region index of free buddies —
per-region free lists, or a per-region count of free order-≥9 buddies that lets the pick
refuse a clean region while a tainted one still has one.

### 3.3 Aging taints every region with a few megabytes, and that is what costs the 1 GiB pages

The churn's surviving residue is small: 2.4–2.7 k pages (≈ 10 MB) on top of the 59 k
boot pages, in ≈ 70 extra blocks — but in four of the five `ZONE_NORMAL` regions on
every kernel (region 5 of `steeragecap/run1` with 1 block is the only near-miss). The
1 GiB hugetlb probe at the end gets 1 of 3 pages in every aged run, against 3 of 3 in
every un-aged `cap` run of `07` §3c; the one page comes from region 2, the `ZONE_DMA`
region nothing ever touched. Three hours of ordinary load at ≤ 75 % utilisation thus did
to 1 GiB capability what the uncapped 3.7 GiB storm did in `06`/`07`, with 0.03 % of
memory. The lifetime problem (H5) — residue is set by what survives, not by how much
was allocated — is the dominant effect once lists are scrambled, and placement that opens
a fresh region for a single claim makes it worse than it needs to be.

### 3.4 R3 packing changes nothing here

`steerpackagecap` ends at `U_po` 0.110 like `steeragecap` (0.110) and `baseagecap`
(0.111); the full/partial/empty histogram of non-movable-labelled blocks is the same
(72–74 / 377–378 / 55–58). On the 8 GiB guest the storm consumes whole fresh blocks and
leaves nothing to pack, as in `07` §3b; the aging churn does not change that. What the
pack arm does show is twice as many claims during the churn (784–842 against 382–398): the
best-fit refill drains the typed pool's fuller blocks first and the pool runs empty more
often. The claims are relabelled back by movable requests as fast as they are made (the
label counts at the end are within 10 blocks of the other arms), but it is extra
relabelling traffic for no gain.

#### Addendum 2026-11-04: the pack arm's doubled claims — cause and verdict

Kernel `steer-wm` patches 1–13 (`linux-steer13`; patch 13 adds the trace event `mm_steer_claim`, one record per
steered non-movable claim with the requester's own free pool in the zone at that instant — pages and highest free order —
and the per-region index dump of `12` §6). Arms `steer13agecap` (`vm.steer_nonmovable` 1) and `steer13packagecap` (1 + 4,
R3 best-fit refill, `vm.steer_pack_scan` 16), the production mix shortened to one hour (`AGE_T` 3600, sample 300 s), one
batch (06:12–07:30, five to seven guests on the host, the two arms side by side), one run each; the churn did the same
work within 1 % (compiles 58 234 / 58 416, page-cache passes 12 384 / 12 459, tree cycles 1 265 / 1 233, anon rounds 80 / 80).
Tool: `python3 -I host/steer_claims.py results steer13agecap steer13packagecap` (claims by rule and pool state, movable
claim-backs, per-block ping-pong; its ping-pong part also reads the old traces of this note and `12`).

| churn (1 h) unless noted | `steer13agecap` | `steer13packagecap` | (`08` 3 h: `steeragecap` / `steerpackagecap`; `12`: `steer4agecap` / `steer4packagecap`) |
|---|---|---|---|
| non-movable claims | 214 | **319** (1.49×) | 382–398 / 784–842 (2.1×); 337–385 / 615–616 (1.6×) |
| … made with the requester's pool at 0 pages / 1–63 / ≥ 4 096 pages but no buddy ≥ order 9 | 95 / 49 / 50 | **151 / 78** / 49 | — |
| median pool at a claim (pages) | 1–2 | 1 | — |
| movable claims of typed blocks (whole typed blocks handed back) | 243 | **378** (1.56×) | 506–510 / 1 004–1 069; 443–517 / 835–870 |
| non-movable re-claims of a block the movable side had taken back | 33 | 56 | 83–84 / 239–271; 67–80 / 173–183 |
| distinct blocks claimed non-movable in the run / claims; blocks claimed 2–3 / ≥ 4 times | 298 / 364; 42 / 6 | 336 / 464; 82 / 7 | 382–415 / 523–538; 561–593 / 925–991 |
| forced fresh claims (all in the churn) | 5 | 7 | — ; 8–11 / 6–17 |
| label-tainted regions after churn → end | 5 (1, 3, 5, 7, 8) → 5 | **4** (1, 3, 4, 8) → 4 | 7 / 7; 7, 5 / 5, 5 |
| page_owner regions after churn → end; clean `ZONE_NORMAL` at the end | 4 → 4; 2 / 5 | 3 → 3; 3 / 5 | 6 / 6; 6, 4 / 4, 4 |
| `U_po` at `p5-before`; THP probe p99 | 0.111; 130 µs | 0.112; 155 µs | 0.110 / 0.110; 0.110 / 0.109 |
| THP faults fallen back / allocated; `compact_stall`; `allocstall_movable` | 799 / 1.88 M; 18 812; 1 935 | 913 / 1.89 M; 19 434; 2 680 | — |
| kswapd / direct reclaim (pages); kcompactd / kswapd CPU s | 2.07 M / 0.20 M; 0.3 / 0.4 | 4.88 M / 0.67 M; 0.4 / 0.6 | kswapd 19.0, 17.2 M / 15.4, 21.4 M; 16.2, 19.6, 12.6 M / 16.9, 19.5 M |
| steered-walk steps per pick | 37 | 29 | 80 / 57 (whole run, `12`) |

**Cause.** The extra claims are claims made with an *empty* pool. The bucket that does not move between the arms is the
≈ 50 claims per hour made while the requester's lists still held thousands of pages but no buddy of the order asked for
(an order-≥ 3 slab or stack request against a pool of order-0–2 fragments — a claim no pool shape avoids under
`ALLOC_NOFRAGMENT`); the 105 additional claims of the pack arm sit in the 0-page (+56) and 1–63-page (+29) buckets. Best-fit
refill takes the requester's pages from the fullest typed block, so the other typed blocks of the pool are left alone and
drain to empty as their objects die; a wholly empty typed block is a whole free order-9/10 buddy on the Unmovable or
Reclaimable list, and the next movable high-order request that finds the Movable list short (the anon rounds with
`MADV_HUGEPAGE`, the page-cache file) takes it and relabels it Movable: 378 such hand-backs against 243, 135 more, the same
excess as the claims. The following non-movable burst then finds its pool empty and claims again — in 56 of the pack arm's
churn claims a block the movable side had taken back earlier (33 without pack). So the doubling of §3.4 is relabelling
traffic, and the mechanism is the one guessed there: the typed pool is drained block by block and handed back block by block.

**Verdict: harmless, and still without gain on this guest.** (a) Placement: every extra claim went to a tainted region
(rule 0 of the steered pick in 311 of 319; the 7 forced ones are the capacity events of `12` §3.2 — at each, every tainted
region had zero whole free blocks and the zone one or two, `12` §6 — against 5 in the plain arm), and the pack arm ended
the churn and the run at boot + 1 label-tainted regions (4 of 8) against 5 for the plain arm, 3 against 4 by page_owner,
inside the run-to-run spread of `12` (5, 5 against 7, 5). (b) CPU: ≈ 240 extra `move_freepages_block` relabels per hour,
microseconds each; the steered walk is *shorter* under pack (29 against 37 steps per pick) because the pool it drains lives
in fewer blocks. (c) Requester cost in the same batch: THP fallbacks 799 against 913 of 1.9 M faults, compaction stalls
18.8 k against 19.4 k, allocation stalls 1.9 k against 2.7 k — the same within this suite's noise. kswapd and direct reclaim
read 2.4× and 3.3× higher under pack in this pair, but the three-hour same-batch pairs of this note and `12` put the pack
arm's kswapd reclaim at 15.4 / 21.4 M against 19.0 / 17.2 M and 16.9 / 19.5 M against 16.2 / 19.6 / 12.6 M pages — inside
the plain arm's own spread — so one pair cannot attribute it to the pack bit; it is the one figure a second one-hour pair
should settle before R3 is called free. (d) What the traffic buys: the Movable side gets whole typed blocks back sooner,
which is what R3 is for on a machine whose typed pool keeps partially used blocks; on this guest the pool is small and
short-lived, the end-of-run block count (212 against 216 blocks with non-movable allocations after the churn, 453 against
459 at the end) and `U_po` do not move, as §3.4 found. Nothing to avoid, nothing gained: the `pack` bit stays an option, off
in the production form. Two notes: the fullness histogram `nm_fill` of patch 3 reads only 10 blocks of 581 typed on this tree
(all wholly empty) and all zeros without the pack bit — it is not usable as evidence here and is a follow-up (TODO); and the
pack arm's first forced claim came 2.3 s into the churn with regions 5–7 at zero free pages (the fresh lists are consumed
from the top of the zone), the plain arm's first at +130 s — the first-seconds exhaustion of §3.2, now with the zone's
state attached.

### 3.5 The pilot: when memory is full there is no placement to be had

The first version of the churn (anon up to 70 % plus a 3/8-of-RAM file) kept the guest at
0.3–0.5 GB free. On the steer kernel, in four minutes, it made 29 fresh claims, left
0.1–1.4 k surviving non-movable pages in each of the four previously clean regions, and
its (24 s) capped storm then spread over three regions (109, 95 and 76 blocks). With no
free high-order buddies to choose from — `buddyinfo` showed 0 free order-9 and order-10
buddies in `ZONE_NORMAL` at several sample instants even in the production mix — a
non-movable fallback takes whatever buddy reclaim or an `munmap` has just produced, in
whichever region that was. A placement policy needs free space *in the tainted region*
to place into; movable allocations consume that space unless they are kept out of it.
This is the R5 / movable-side half of the proposal (`04` §3.3–3.4), and the aging run
shows it is not optional: the bound ⌈peak / K⌉ holds with K = the free capacity of a
tainted region, and under load that capacity is whatever the page cache and anon churn
leave behind.

### 3.6 For the spec

`Proposal.taint_bound_policy` is not contradicted — every claim the prototype made was
admissible under its own (sampled) view — but the run shows two gaps between the
model and the kernel that the Lean side should make explicit:

* the model's `choose` sees the whole free state; the kernel's pick sees a sample. A
  bounded sample is an *oracle error*: it reports "no admissible tainted region" when one
  exists, and the fresh rule then opens a region the bound did not budget for. The bound
  should be stated for an exact oracle, with the sampled pick as a refinement obligation
  (or the hook surface of `04` §4 should receive a per-region index, not a list);
* K in the bound is free capacity, and movable allocations reduce it. Without R5 the
  invariant "a tainted region with capacity exists" is not preserved by movable steps,
  which the current `BinModel` does not model (it has no movable allocations at all).

## 4. Limitations and next steps

* Two runs per arm. The region counts and the fresh-claim timing are identical across
  runs and kernels, so more runs would not change the verdict; the `U_po`/survivor
  numbers have the usual spread.
* The churn is synthetic (stress-ng, gcc loop, file trees, one page-cache file). It
  scrambles the lists and keeps ≈ 25 % headroom; a real server workload would add long-lived
  non-movable content (sockets, page tables of resident processes) that this mix frees
  every 45–60 s.
* The trace cannot show the state of the free list at the moment of a fresh claim, only
  that a tainted candidate was not in the sample. A debugfs dump of the order-10 list by
  region at the first fresh claim would confirm the mechanism directly.
* Next: (1) replace the sampled pick by a per-region index and repeat `steeragecap` — if
  the fresh claims disappear, the region count after the churn should drop from 7 to 4
  (boot + 1) and the 1 GiB probe should recover; (2) add the movable-side rule (keep
  movable allocations out of tainted regions while clean ones have room) and rerun the
  pilot mix, which is the regime where even an exact pick has nothing to pick from;
  (3) the lifetime question: which allocations make up the ≈ 70 blocks of churn residue
  (`page_owner_stacks.txt`, `__getblk_slow` buffers and kernfs/proc inodes are the
  candidates) and whether a `pick_tainted` that segregates them changes the count.

## 5. Reproduce

```bash
cd ~/workspace1/repos/MM-specs/experiments/quick-suite
sg kvm -c 'ARMS="baseagecap steeragecap steerpackagecap" MAXT=16200 ./host/run-all.sh 2 1'   # ≈ 3 h 20 min
python3 -I host/summarize.py results 'run[12]'
python3 -I host/taint_table.py results baseagecap steeragecap steerpackagecap
python3 -I host/age_series.py results baseagecap steeragecap steerpackagecap
# shorter churn: SUITE_ENV="AGE_T=1800 AGE_SAMPLE=300"
```
