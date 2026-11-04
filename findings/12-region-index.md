# 12 — Exact region index: does an exact pick keep the aged regions clean?

Date: 2026-10-30. Kernel: v7.3 + `steer-oct2026` patches 1–4 (`steer4agecap`: steering, bit 1;
`steer4packagecap`: steering + R3 packing, bits 1|4; the kernel is the `linux-steer` build, reached
through the `steer4` arm stem so that `results/steeragecap/` keeps the patch-1–3 runs of `08`).
Suite and protocol exactly as `08`: the `age` token (3 h of mixed churn before phase 1) and the
`cap` token (phase-1 storm in a 512 MB memcg), two fresh 8 GiB / 8 vCPU boots per arm, four guests
in parallel. Every column: `12-region-index-tables.md`. New tool: `host/claim_regions.py`
(non-movable claims per 1 GiB region per phase from the `mm_page_alloc_extfrag` trace, and the claims
that opened each boot-clean region, with time, fallback order and task). Baselines: `08`'s
`baseagecap`, `steeragecap`, `steerpackagecap` runs. Numbering: 09–11 were taken meanwhile by the
churn-residue, model-gaps and movable-reserve write-ups; this is the "per-region index" step that
`08` §4 listed first.

## 1. The question and what changed

`08` §3.2 found that the steering prototype spent all four clean `ZONE_NORMAL` regions in the first
0.5–3 s of the churn: `steer_pick()` looked at 64 of the ≈ 1 080 order-10 Movable buddies (32 from
each end of the list), none of the 64 lay in the one tainted region, and the fresh rule opened the
"highest clean region *in the sample*" once per region. The model side (`10` §2) calls this an
oracle error: tainted ≤ boot + ⌈peak/K⌉ + misses, where a miss is an allocation at which the sample
hid a tainted region with room; a `Complete` observation removes the term.

**Patch 4** (`kernels/steer-oct2026/0004-*.patch`) makes the observation complete. Per zone, per
1 GiB region, per migratetype and per order the kernel keeps the number of free buddies on the list
(`zone->steer_free`), maintained in `__add_to_free_list`, `__del_page_from_free_list` and
`move_to_free_list` next to the per-block counts of patch 3. The steered claim then

1. takes the most-tainted region whose count for this order is non-zero (ties: the highest region);
2. when no tainted region has a buddy at this order but one has a buddy at a lower order that
   `__rmqueue_claim` will still reach, returns NULL and the claim loop moves on to that order
   instead of opening a clean region (`claim_deferred`);
3. only when every tainted region is empty at every reachable order takes the highest clean region
   that has a buddy (`claim_fresh_forced`).

The buddy of the chosen region is found by walking the list from both ends (`vm.steer_scan`, now
4096, caps the walk; a miss would fall back to the list head and count in `walk_miss`; `walk_steps`
/ `picks` gives the mean length). A buddy on a non-movable list always lies in a tainted region, so
only the Movable list can yield a fresh claim. `/sys/kernel/debug/steer` prints the index (one line
per region and migratetype with a free buddy, counts by order; the region number is zone-relative)
and an exact in-kernel check that walks every free list under `zone->lock` and compares
(`index_check ok buddies N outside 0 bad_slots 0`). The check was `ok` at boot, after a burst, and
at every one of the 4 × (9 snapshots + 12 samples) of this run; at boot the per-type sums also
equalled `/proc/pagetypeinfo` row by row. The walk averaged 2 steps per pick on a freshly booted
guest and 57–80 over a whole aged run; `walk_miss` stayed 0.

What `08` predicted for this step: if the fresh claims disappear, the region count after the churn
should drop from 7 to 4 of 8 (boot regions 1, 3, 8 + one) and the 1 GiB probe should recover from
1/3 towards 3/3.

## 2. Results

### 2.1 Regions tainted: boot → after churn → after the capped storm → end

Steer label counters, non-movable-labelled blocks per `ZONE_NORMAL` region 4…8 (`ZONE_DMA` regions
1–3 stay at `37 0 48–51` in every run; `08`'s steer runs ended at `37 0 54–61`), claims into
tainted / fresh regions (cumulative; fresh = forced in every run at every snapshot), claims deferred
to a lower order:

| run | boot | after churn | after storm | end | claims tainted / fresh: churn end → run end | deferred |
|---|---|---|---|---|---|---|
| `steer4agecap/run1` | `0 0 0 0 230` | `2 10 1 2 289` | `2 208 1 2 327` | `2 284 1 2 327` | 447 / 11 → 604 / 11 | 3 |
| `steer4agecap/run2` | `0 0 0 0 234` | `26 0 1 0 281` | `214 0 1 0 319` | `292 0 1 0 319` | 404 / 8 → 557 / 8 | 7 |
| `steer4packagecap/run1` | `0 0 0 0 230` | `10 0 1 0 283` | `204 0 1 0 325` | `274 0 1 0 325` | 672 / 17 → 830 / 17 | 7 |
| `steer4packagecap/run2` | `0 0 0 0 232` | `12 1 0 0 280` | `180 1 0 0 348` | `256 1 0 0 348` | 683 / 6 → 840 / 6 | 2 |
| (`08` `steeragecap/run1`) | `0 0 0 0 234` | `5 1 29 9 256` | `55 1 109 85 286` | `63 1 119 107 292` | 452 / 5 → 593 / 5 | — |
| (`08` `steeragecap/run2`) | `0 0 0 0 234` | `12 6 10 19 259` | `98 6 52 111 269` | `110 6 78 121 269` | 469 / 4 → 609 / 4 | — |

Label-tainted regions of 8 after the churn: **7, 5, 5, 5** (`08`: 7 in all four steer runs). The
storm's survivors land in one region besides the boot region 8 (region 5 in `run1`, region 4 in the
other three), instead of three or four. Steals by non-movable requests: 0 everywhere.

Blocks with allocated non-movable pages per region (page_owner view; regions 4–8 `ZONE_NORMAL`,
1–3 `ZONE_DMA`, region 2 clean in every run and omitted):

| run | region | boot | after churn | after storm | end (p5-before) |
|---|---|---|---|---|---|
| `steer4agecap/run1` | 3 / 4 / 5 / 6 / 7 / 8 | 1 / 0 / 0 / 0 / 0 / 146 | 2 / 2 / 10 / 1 / 2 / 203 | 2 / 2 / 203 / 1 / 2 / 243 | 2 / 2 / 205 / 1 / 2 / 243 |
| `steer4agecap/run2` | 3 / 4 / 5 / 6 / 7 / 8 | 1 / 0 / 0 / 0 / 0 / 147 | 1 / 26 / 0 / 1 / 0 / 195 | 1 / 213 / 0 / 1 / 0 / 235 | 1 / 214 / 0 / 1 / 0 / 235 |
| `steer4packagecap/run1` | 3 / 4 / 5 / 6 / 7 / 8 | 1 / 0 / 0 / 0 / 0 / 144 | 2 / 10 / 0 / 1 / 0 / 197 | 2 / 202 / 0 / 1 / 0 / 241 | 2 / 215 / 0 / 1 / 0 / 241 |
| `steer4packagecap/run2` | 3 / 4 / 5 / 6 / 7 / 8 | 1 / 0 / 0 / 0 / 0 / 146 | 3 / 12 / 1 / 0 / 0 / 194 | 3 / 177 / 1 / 0 / 0 / 264 | 3 / 178 / 1 / 0 / 0 / 264 |
| **regions with such pages** | | 2 | **6, 4, 4, 4** (`08` steer: 6, 6; base: 6, 7) | 6, 4, 4, 4 | 6, 4, 4, 4 |

The content view (kpageflags, which also sees pcp-held and page_owner-less pages) still gives
7 of 8 regions after the churn in every run (6 at the end of `steer4agecap/run2`): the regions that
page_owner shows clean (5 and 7 in `run2`, 5–7 in the pack runs) carry 9–55 blocks of non-movable
content without a page_owner record, as they did in `08`.

### 2.2 Where the claims went (trace, `change_ownership=1`, non-movable requests)

| run | during the churn (3 h) | in {3, 8, first-opened} | during the capped storm |
|---|---|---|---|
| `steer4agecap/run1` | 3:103 4:11 5:101 6:5 7:4 8:161 (385) | 95 % | 5:99 8:20 (119) |
| `steer4agecap/run2` | 3:96 4:83 5:1 6:5 7:4 8:148 (337) | 97 % | 4:94 8:20 (114) |
| `steer4packagecap/run1` | 3:182 4:155 5:9 6:20 7:8 8:242 (616) | 94 % | 4:101 8:22 (123) |
| `steer4packagecap/run2` | 3:177 4:162 5:15 6:4 7:1 8:256 (615) | 97 % | 4:84 8:35 (119) |
| (`08` `steeragecap/run1`) | 3:137 4:7 5:5 6:80 7:10 8:143 (382) | 94 % | 4:25 6:40 7:38 8:15 (118) |
| (`08` `baseagecap/run1`) | 1:59 2:52 3:43 4:34 5:71 6:67 7:52 8:23 (401) | — | 4:14 5:29 6:30 7:24 8:19 (116) |

The storm — the part of the run the bound ⌈peak/K⌉ was written for — now lands in exactly two
regions on every run of both arms, against four on `08`'s steer kernel and five on v7.3. Note that
most of its claims go to the *second* region (84–101 of ≈ 120): region 8 had little free capacity
left after the churn, and rule 1 takes whichever tainted region has a buddy.

The fresh claims, from the trace (time from the start of the churn, fallback order of the buddy
taken, task; the kernel's `claim_fresh_forced` counter is the authoritative count, the trace
reconstructs the label state only through the claims themselves and over-counts by a few):

| run | first fresh claim | later fresh claims |
|---|---|---|
| `steer4agecap/run1` | region 5, **+3.4 s**, order 9, pthread stressor | regions 4 and 6 at +1221 s (one `stress-ng-vm`, order 9); region 7 at +8768 s; re-opens of 4 at +1571, +1811, +1860, +2740, +4548, +7133 s; of 6 at +2419, +4918 s; one pthread stressor re-opens 4, 6 and 7 together at +9323 s |
| `steer4agecap/run2` | region 4, **+1.3 s**, order 10, `dd` | region 5 at +935 s, 6 at +1942 s, 7 at +2134 s (all order 9); 7 again at +7950, +10307, +10680 s |
| `steer4packagecap/run1` | region 4, **+5.4 s**, order 10, pthread stressor | regions 5 and 6 at +208 s (order 10); 7 at +948 s; re-opens of 5 at +2130 s, of 6 at +3428, +3496, +7039 s |
| `steer4packagecap/run2` | region 4, **+2.7 s**, order 10, pthread stressor | region 7 at +79 s (order 10); 5 and 6 at +197 s |
| (`08` `steeragecap/run2`) | region 5, +0.6 s, order 10 | 6 at +0.6 s, 7 at +0.8 s, 4 at +1.3 s — then none for 3 h |

Every fresh claim of this run took an order-9 or order-10 buddy — a whole pageblock or two — and
was *forced*: at that instant no tainted region had a Movable or Reclaimable buddy of order 9 or 10
(with `ALLOC_NOFRAGMENT` in force for `ZONE_NORMAL`, those are the only orders a claim may take
there; `08` §1 and the README). The first-second burst of `08` is gone; what is left is a trickle,
6–17 over three hours, each at a moment of high-order exhaustion.

### 2.3 Free high-order Movable buddies per region at the 15-min samples (the index itself)

Order-9 / order-10 Movable buddies per `ZONE_NORMAL` region (4…8; 8 is the boot-tainted region)
and for the whole zone, `steer4agecap/run1` (the other runs are in the tables file, same shape):

| t (min) | region 4 | 5 | 6 | 7 | **8** | zone o9 / o10 | claims tainted / fresh |
|---|---|---|---|---|---|---|---|
| 0 | 0/9 | 0/12 | 0/9 | 0/10 | **0/8** | 3 / 48 | 111 / 1 |
| 15 | 0/0 | 0/0 | 0/0 | 0/0 | **0/0** | 0 / 0 | 161 / 1 |
| 30 | 16/6 | 7/0 | 2/2 | 2/0 | **1/0** | 28 / 8 | 195 / 4 |
| 45 | 1/0 | 0/0 | 0/0 | 1/0 | **0/0** | 2 / 0 | 228 / 5 |
| 60, 75 | 0/0 | 0/0 | 0/0 | 0/0 | **0/0** | 0 / 0 | 252, 281 / 5 |
| 91 | 11/23 | 2/22 | 11/14 | 6/7 | **2/1** | 32 / 67 | 320 / 6 |
| 106 | 1/65 | 0/54 | 0/56 | 0/32 | **0/1** | 1 / 212 | 329 / 6 |
| 121 | 105/44 | 99/41 | 101/37 | 87/32 | **24/6** | 416 / 160 | 351 / 7 |
| 136 | 0/0 | 0/0 | 0/0 | 0/0 | **0/0** | 0 / 0 | 376 / 7 |
| 151 | 23/4 | 24/3 | 33/3 | 21/7 | **9/0** | 110 / 17 | 396 / 8 |
| 166 | 0/0 | 0/0 | 0/0 | 0/0 | **0/0** | 0 / 0 | 427 / 11 |

Over the 48 samples of the four runs the zone has **no** free order-9 or order-10 buddy at all in
19; when it has some, the tainted region 8 holds 1–4 % of the order-10 ones (6 of 160, 1 of 212,
6 of 274, 3 of 321, 2 of 177) although it has 57 % of its blocks labelled non-movable — its other
≈ 220 blocks are full of page cache and anon pages. A claim that arrives in one of the many moments
when region 8 (and the one or two other tainted regions) have no whole free pageblock has, by rule 3,
nothing to do but open a clean region.

### 2.4 Residue and capability at the end

| medians of two runs (per run where they differ) | `baseagecap` (`08`) | `steeragecap` (`08`) | `steer4agecap` | `steer4packagecap` |
|---|---|---|---|---|
| page_owner non-movable pages: boot → after churn → end | 59.2 k → 61.6 k → 124.8 k | 59.3 k → 61.7 k → 100.8 k | 59.3 k → 61.2 k → 118.0 k | 59.3 k → 61.6 k → 136.4 k |
| blocks with such pages: boot → churn → storm → end | 147 → 218 → 454 → 456 | 148 → 222 → 452 → 453 | 146 → 221 → 451 → 452 | 145 → 210 → 445 → 452 |
| `U_po` after storm / end (p5-before) | 0.111 / 0.111 | 0.110 / 0.110 | 0.110 / 0.111 | 0.109 / 0.110 |
| `U_2M` end (p5-after-compact) / scatter | 0.175 / 2.2 | 0.188 / 2.7 | 0.186 / 2.4 | 0.173 / 2.0 |
| label-tainted regions after churn / end | — | 7 / 7 | **7, 5 / 7, 5** | **5, 5 / 5, 5** |
| 1 GiB regions with non-movable content (kpageflags), end | 7 of 8 | 7 of 8 | 7, 6 of 8 | 7, 7 of 8 |
| hugetlb 1 GiB got / asked at end | 1 / 3 | 1 / 3 | **1 / 3, 2 / 3** | 1 / 3, 1 / 3 |
| THP probe success / fault p99 | 1.000 / 76 µs | 1.000 / 77 µs | 1.000 / 116–127 µs | 1.000 / 117–135 µs |
| blocks labelled Unmovable / Reclaimable at end | 240 / 260 | 250 / 258 | 269 / 262 | 267 / 256 |
| non-movable-labelled blocks full / partly free / empty, end | — | 74 / 377 / 58 | 74 / 378 / 78 | 77 / 374 / 70 |
| steered picks; walk mean steps / misses | — | — | 595; 80 / 0 | 851; 57 / 0 |

The 1 GiB probe follows the content view: a region yields a page only when none of its blocks
holds non-movable content; `steer4agecap/run2` had two such regions at the end (2 in `ZONE_DMA`
and 5) and got 2 of 3, every other aged run of any kernel had one (region 2) and got 1 of 3. The
regions a forced claim opened and the churn then relabelled back keep 1–2 blocks with 300–700
allocated non-movable pages each (`run1`: regions 4, 6, 7) or a few tens of blocks of content
without a page_owner record (the pack runs' regions 5–7) — the residue of `09`, placed by the
forced claims.

## 3. Reading

### 3.1 The sampling failure is fixed, and the storm now meets the bound

In all four runs `claim_fresh` equals `claim_fresh_forced` at every snapshot: not one fresh claim
was made while a tainted region still had a buddy the claim could take. The burst that opened four
regions in the first three seconds of `08` is replaced by a single forced claim in the first 1–5 s
(the churn starts with four anon stressors, `dd` and the first compiles at once; the one tainted
region's whole free pageblocks are gone within a second). `claim_deferred` shows the index doing the
other half of its job: 2–7 times a claim that would have taken an order-10 buddy in a clean region
took an order-9 buddy in a tainted one instead.

The capped storm — the experiment the bound ⌈peak/K⌉ was stated for — lands in two regions on every
run (boot region 8 plus the region the churn opened first), against four on `08`'s steer kernel
and five on v7.3. That is boot + 1, as in the un-aged `07` §3c, but now on scrambled lists where
v7.3 scatters. The oracle term of `10` §2 (`misses`) reads zero in the kernel (`claim_fresh == claim_fresh_forced`,
`walk_miss` 0): `Complete` says the index makes it so, and the bounded walk that follows the index could
still miss and take the list head (`walk_miss`) — it did not in any run (erratum 2026-11-03: "is zero, as
`Complete` says it must be").

### 3.2 What remains is capacity, not observation

The region count after the churn did **not** drop to 4 of 8; it dropped to 5 (three runs) and 7
(one run). The 6–17 forced fresh claims per run are spread over the three hours and coincide, as far
as the 15-min samples can show, with the state the index reports most of the time: the tainted
region has no whole free pageblock, because its ≈ 220 Movable-labelled blocks are full of page cache
and anon pages (§2.3), and at 19 of 48 samples the entire zone has none. With `ALLOC_NOFRAGMENT`
the claim cannot take a smaller buddy in `ZONE_NORMAL`, so "a buddy in a tainted region" means a
free pageblock there, and K in ⌈peak/K⌉ is exactly that free capacity. This is the second gap of
`10` §3 (`MovableSide.movable_bound_fails`): one movable page can fill the last slot of the only
tainted region and force a fresh open under an exact oracle. The data says it is not a corner case
but the normal state of a ≤ 75 %-utilised aged guest, and that the movable-side rule R5 (a reserve
of free pageblocks per tainted region that movable allocations may not enter; `11`) is what decides
the region count from here on, not the pick.

The regions opened this way do not stay label-tainted: the churn's movable claims take the blocks
back within minutes (run2 ended with regions 5 and 7 label-clean after having been opened), so
`claim_fresh` (8) exceeds the regions opened (2 beyond boot) — the conservative bound
tainted ≤ boot + fresh claims of `10` §3c holds with room to spare — and the *equality* of the conservative
reading (`freeNever`) does not describe the kernel: the churn hands opened regions back, so `claim_fresh`
over-counts regions and the region count is the measured quantity (15 §7; note added 2026-11-03). What stays is the residue those
opened blocks leave behind (`09`): one or two blocks per region, enough to deny the 1 GiB page.

### 3.3 The 1 GiB probe moves from 1/3 to 1–2/3

One run recovered a second 1 GiB page because two regions (2 and 5) ended without any non-movable
content. In the others the forced claims and the churn residue they placed kept every `ZONE_NORMAL`
region occupied. Recovering regions after the fact is `09`'s question (pinned slab, no userspace
knob); keeping them clean in the first place needs the forced claims to go away, which is R5.

### 3.4 R3 packing changes nothing here either

`steer4packagecap` makes 60 % more claims during the churn (615–616 against 337–385; the best-fit
refill drains the typed pool's fuller blocks first, as in `08` §3.4), ends at the same `U_po`
(0.110), the same label histogram (77 / 374 / 70) and the same 1/3 probe. Its forced fresh claims
(17 and 6) bracket the plain arm's (11 and 8).

### 3.5 For the spec

* The kernel now has a `Complete` observation (`10` §2, `indexOracle_exact`): `walk_miss` 0 and
  `index_check ok` at 84 of 84 reads are the empirical side of that refinement. The sampled
  contract and its `misses` term can stay as the documented degraded mode.
* The measured taint is all `breaches` in the sense of `10` §3b: every fresh claim happened when the
  movable content of every tainted region had crossed the line "no free pageblock left". The
  reserve `r` of `Rules.reserve` has a concrete meaning here — free pageblocks per tainted region
  — and the samples suggest it must be enforced against page-cache and anon fills continuously,
  not only at claim time (the tainted region's free order-10 count sits at 0–6 for most of the run).

## 4. Limitations and next steps

* Two runs per arm, as before. The label counts and the forced-claim timing are consistent across
  the four runs; the region count after the churn (5 vs 7) and the probe (1/3 vs 2/3) depend on
  which blocks happen to hold the surviving residue.
* The trace shows *when* a forced claim happened and which buddy it took, and the counters show
  that the index was empty for the tainted regions, but the index itself is only sampled every
  15 min. A one-line dump of the per-region order-9/10 counts at each forced claim (a trace event
  or a ratelimited printk in rule 3) would settle how empty "empty" was — one buddy short or
  hundreds.
* The content-without-page_owner blocks (§2.1, 9–55 per cleaned region) are not explained; they
  decide the probe as much as the page_owner residue does.
* Next: (1) R5 on top of patch 4 and the same aged run (`11` has the pilot-mix results; the aged
  mix is the one where the storm is already at boot + 1 and the churn's forced claims are the only
  thing left); (2) the forced-claim dump above; (3) `09`'s residue question for the blocks the
  forced claims leave behind.

## 6. Addendum 2026-11-04: the forced-claim dump — how empty "every tainted region empty" was

**Patch 13** (`kernels/steer-wm/0013-*.patch`, on top of patch 12; build `linux-steer13`, whose `uname -r` still says
`00012-g41d265e-dirty` because it was built from the working tree a minute before the commit — the tree is the committed
one) adds two trace events in the `kmem` group, switched on from boot by the steer init so that the suite's existing reader
of `mm_page_alloc_extfrag` records them without a script change: `mm_steer_claim` for every buddy the steered pick hands to
a non-movable claim (region, rule 0 tainted / 1 fresh forced / 2 list head, fallback and minimum order, migratetypes, and
the requester's own free pool in the zone: pages and highest free order) and `mm_steer_claim_forced` at rule 3 with, per
region of the zone, the non-movable block count, the whole free claimable blocks (`steer_free_blocks`), the free pages and
the free Movable buddies of order 9 and 10 — plus one ratelimited `steer: forced fresh claim` line in the log (dmesg kept
1 + 1 + 3 + 1 of the 14 below, the ring buffer; the trace is the record). Both read the index under `zone->lock` on claims
only (≈ 70 counter reads per claim). Reader: `python3 -I host/steer_claims.py results ARM..`. Four runs on this kernel,
2026-11-04: the strict production form un-aged (`steer13caprsv32wmstrict/run1`: the capped storm 17 s after boot) and on
the memory-full pilot (`steer13pilotcaprsv32wmstrict/run1`), and steering without the reserve on a one-hour production churn
(`steer13agecap/run1`, `steer13packagecap/run1`; `08` §3.4 addendum). 14 forced fresh claims, every one with its dump:

| run | forced claim (t, order → region opened) | tainted region(s): typed blocks / whole free blocks / free pages / Movable o9 + o10 | whole free blocks in the clean regions |
|---|---|---|---|
| strict, un-aged storm | +24.9 s into the storm, o10 → 7 | 8: **512 / 0** / 6 901 (2.6 % of the region) / 0 | 366, 495, 512, 512 |
| strict, memory-full pilot | +1.2 s into the storm, o10 → 7 | 8: **420 / 0** / 36 535 (14 %) / 0 | 473, 479, 464, 426 |
| `steer13agecap`, churn | +130 s, o9 → 5 | 8: 296 / 0 / 30 660 / 0 | 0, 1, 0, 0 (the zone's one whole free block, taken) |
| | +217 s, o9 → 5 | 8: 299 / 0 / 13 569 / 0 | 1, 1, 0, 0 |
| | +1 200 s, o9 → 7 | 8: 297 / 0 / 12 339 / 0; 5: 3 / 0 / 11 648 / 0 | 0, –, 0, 1 |
| | +1 565 s, o10 → 7 | 8: 296 / 0 / 26 104 / 0; 5: 3 / 0 / 50 593 / 0 | 0, –, 0, 2 |
| | +1 748 s, o9 → 6 | 8: 296 / 0 / 68 172 / 0; 5: 5 / 0 / 109 790 / 0; 7: 2 / 0 / 109 245 / 0 | 0, –, 2, – |
| `steer13packagecap`, churn | +2.3 s, o10 → 4 | 8: 289 / 0 / 5 239 / 0 | 30, 0, 0, 0 (regions 5–7 at **0 free pages**: the fresh lists are consumed from the top of the zone) |
| | +178 s, o9 → 5 | 8: 290 / 0 / 20 120 / 0; 4: 7 / 0 / 13 562 / 0 | –, 1, 0, 0 |
| | +420 s, o9 → 5 | 8: 288 / 0 / 66 903 / 0; 4: 7 / 0 / 67 927 / 0 | –, 1, 0, 0 |
| | +746 s, o9 → 5 | 8: 289 / 0 / 25 504 / 0; 4: 7 / 0 / 48 417 / 0 | –, 1, 0, 0 |
| | +930 s, o9 → 7 | 8: 287 / 0 / 13 758 / 0; 4: 8 / 0 / 35 840 / 0 | –, 0, 0, 1 |
| | +1 117 s, o9 → 6 | 8: 286 / 0 / 10 710 / 0; 4: 7 / 0 / 1 591 / 0 | –, 0, 1, 0 |
| | +3 524 s, o9 → 5 | 8: 290 / 0 / 43 734 / 0; 4: 9 / 0 / 90 811 / 0 | –, 1, 0, 0 |

**Answer.** Not one buddy short: at every one of the 14 forced claims every tainted region had **zero** whole free
claimable blocks and zero free Movable buddies of order 9 or 10, while holding 5–110 k free pages (2–42 % of the region) in
buddies below pageblock order. And at 11 of the 12 churn-time claims the *zone* had one or two whole free blocks in all —
the claim took the last whole free pageblock(s) of `ZONE_NORMAL`, wherever they lay; the pick did not prefer a clean
region, there was no other place with a whole block. The strict storms differ only in degree: the storm consumes the
tainted region and its reserve (which non-movable requests may use) entirely — 512 of 512 blocks typed un-aged, 420 typed
and no whole free block after the pilot churn — while the clean regions hold 366–512 whole free blocks each, so the +1
of every strict run is ⌈peak/K⌉ with the storm's peak above the tainted region's remaining whole-block capacity, not an
observation miss. This settles §4's second item in favour of §3.2 and §3.5: `Complete` holds (`walk_miss` 0 in all four
runs, `index_check ok … bad_slots 0`), K is whole free blocks, the churn's fresh opens are capacity events at the moments
the zone has no whole free block to spare, and the reserve of `11`/`14` — not a better pick — is what removes them
(0 churn-time forced claims in every strict run of `14` §8). One detail the dump adds to `08` §3.2: the first forced claim
of a fresh boot comes within 2–130 s because the fresh free lists are consumed from the top of the zone — the highest
clean regions reach zero free pages before the tainted region 8 (at the bottom of the typed blocks' fragments) runs out of
whole blocks, and then every region is "empty" in whole blocks at once. TODO item ticked.

## 5. Reproduce

```bash
cd ~/workspace1/repos/MM-specs/experiments/quick-suite
# kernel: /raid/ziy/src/linux-steer at steer-oct2026 patch 4; /raid/ziy/build/linux-steer4 -> linux-steer
sg kvm -c 'ARMS="steer4agecap steer4packagecap" PORT0=2400 MAXT=16200 ./host/run-all.sh 2 1'   # ≈ 3 h 20 min
python3 -I host/summarize.py results 'run[12]'
python3 -I host/taint_table.py results steer4agecap steer4packagecap steeragecap
python3 -I host/age_series.py results steer4agecap steer4packagecap
python3 -I host/claim_regions.py results steer4agecap steer4packagecap steeragecap baseagecap
# smoke test of a new kernel: SUITE_ENV="AGE_T=180 AGE_SAMPLE=60" ./host/run-arm.sh steer4agecap smoke 0.1
```
