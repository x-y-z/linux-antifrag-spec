# 23 — Evacuation: moving a tainted region's movable content out (steer-wm patch 14)

Date: 2026-11-04. Kernel: `steer-wm` patches 1–13 + patch 14 (`experiments/quick-suite/kernels/steer-wm/0014-*.patch`,
worktree `/raid/ziy/src/linux-steer-wm`, build `/raid/ziy/build/linux-steer14`, arm stem `steer14`). Suite:
`guest/suite_wm23.sh` (= `suite_wm.sh` + token `evac[<N>]` + the census `region_movable23.py`), `host/evac_batch.sh`,
`host/evac_table.py`. Tables: `23-evacuation-tables.md`. Model: `MStep.evacuate` / `GStep.evacuate` of
`specs/MMSpecs/MMSpecs/ModelGaps.lean` (10 §3b), the step that keeps every invariant and whose liveness role is not
proved. Background: 04 §3.4 (R5: keep usable capacity inside tainted regions by keeping movable content out and
evacuating what is there), 14 (patch 10: the watermark kept by intra-region passes), 18 §10 (the watermark holds
nothing, the refusal does; kcompactd's cost is migration per block cleaned), 16 §2 / `research/linux-mm-patchsets.md`
§B.3.4 (Rik van Riel's evacuation worker), 09 and 13 (the pages that never move).

**Where this sits in the study.** The goal is a formalized, specified and bounded anti-fragmentation mechanism for the
page allocator (`AGENTS.md`); 1 GiB regions are the unit of measurement, not the feature. The contract bounds how far
non-movable memory spreads (tainted ≤ boot + ⌈peak/r⌉ + misses + breaches, both error terms zero under the strict
rules) and says nothing about *how much room* a tainted region keeps for the next non-movable burst; that is R5's
second half (04 §3.4) and the liveness side of the model, where `MStep.evacuate` is proved safe and nothing is proved
live. Evacuation is also the study's instance of Farach-Colton's reallocation bound (03): some migration per update is
unavoidable, so the question is the budget — what a bounded worker buys per page it moves, measured against patch 10's
intra-region passes, which already pay 1.7–1.8 ms of kcompactd per block (18 §10). Lineage: the worker's shape —
kcompactd, credits / a gate, cursors that resume, resistance records for pages that do not move — is Rik van Riel's
GigaBlocks evacuation (§B.3.4, 16 §2); what this study adds is the *contract* it runs under (obligations (i)–(iii), a
clean target, never a label change, the split guard), the fact that the source is a *region* chosen by an exact index
rather than a mixed pageblock found by a budgeted scan, and the measurement of what is left behind by class (§5).

## 1. Design

### 1.1 What is missing after patch 10

After 3 h of the production mix the strict production form (`steer10agecaprsv32wmstrict`) leaves the boot-tainted
`ZONE_NORMAL` region 8 in this state (run3, sample at 10 013 s): 332 of 512 blocks labelled non-movable, 51 whole free
blocks (the reserve r = 32 plus 19), 74 further pageblocks' worth of free fragments, **64 k movable pages (125
pageblocks' worth, 250 MB)** — anon, page cache and THP that the churn allocated there or that compaction moved there —
and 84 k pages of non-movable content. The reserve stops movable allocations from taking the region below r whole
blocks; nothing removes the movable content that is already inside. Patch 10's kcompactd passes compact *within* a
region (both scanners pinned inside it, 14 §2): they assemble the region's fragments into whole blocks and pack its
movable content into its other blocks, which is "produce a block inside a tainted region" but not `MStep.evacuate`.
Three channels keep refilling the tainted region with movable content, and patch 10 closes none of them:

1. **whole-block movable picks**: `steer_mov_pick()` accepts the list head whenever its region is clean *or* tainted with
   the reserve intact (`steer_mov_ok`), so a THP fault takes the tainted region's blocks above r whenever the free list
   happens to present one;
2. **compaction's free scanner**: every ordinary compaction pass (direct THP compaction, proactive, kcompactd's
   order-9 work) starts its free scanner at the top of the zone, i.e. in region 8, and migrates the clean regions'
   movable content *into* it — patch 8 only keeps it above r;
3. **order-0 movable allocations** take the smallest buddy on the list, which is a fragment of whatever region; the
   tainted region's 74 blocks of fragments are such buddies.

Evacuation is the mechanism of 04 §3.4 that the series never built: a kcompactd pass whose migration source is the
movable content *of a tainted region* and whose targets are free pages *of a clean region* — the inverse of patch
10's intra-region pass and of ordinary compaction's bottom-to-top direction. Patch 14 builds it, closes channels 1 and
2 while it is on, leaves channel 3 open (an order-0 region policy is a different change) and measures the residue.

What it can and cannot buy, by whole-block arithmetic, before any run. Evacuating the region-8 content above into
clean regions consumes clean free space one page per page moved and frees the source blocks it empties. Where the
targets are a clean region's fragments, the zone's whole-block count rises by the source's fragments consolidated —
the same gain the intra-region pass gets. Where the targets are a clean region's whole blocks (split for the
purpose), one clean whole block is traded for one tainted whole block: the zone's count of blocks a movable request
may take (clean, plus tainted above r) is unchanged, so **the strict refusal's frequency, which is decided by that
count against movable whole-block demand, should not change** — the requester-side cost question (§6 Q1) is expected
to come out "no", and the run is the test of that expectation. What changes is where the free capacity sits: the
tainted region gains up to 125 + 74 ≈ 200 whole blocks, which is what R5 wants — the next storm's non-movable claims
fit inside it. The capped storm (peak ≈ 0.45 region ≈ 230 blocks, 07 §3c) opens one fresh region in every strict run
because region 8 offers it 51 whole blocks; with region 8 evacuated the prediction is **boot + 0 at the end instead of
boot + 1**, i.e. `claim_fresh` 0 → 0 and 6 of 8 clean regions by page_owner instead of 5. For the soft form the
arithmetic is the same: evacuation moves capacity, it does not create it, so a breach (every clean region full,
`clean_full_movable_demand`) is not prevented by it; the soft + evacuation arm tests Rik's assumption that
evacuation alone can hold the bound (§6 Q2; 16 §5.2 argued it cannot, from his counters).

### 1.2 The inverted scanner pair

A pass is a `compact_zone()` run with `cc->steer_evac` set, order −1 (no target order; `is_via_compact_memory`, so
no `compaction_suitable` gate), `MIGRATE_SYNC_LIGHT`, skip hints ignored and not set (as patch 10):

* **Source** = one tainted region `[steer_lo, steer_hi)`: the migrate scanner starts at the region's saved cursor
  (`zone->steer_evac_cursor[r]`, the pfn where the previous pass stopped; the region start after a completed sweep)
  and `isolate_migratepages()` iterates to `steer_hi` instead of to the free scanner. `suitable_migration_source()`
  accepts every block type for background compaction already, so the movable content of the region's non-movable
  blocks (fallback landings, Rik's "mixed" blocks) is isolated along with that of its Movable blocks.
* **Target** = one clean region `[evac_dst_lo, evac_dst_hi)` of the same zone: the free scanner starts at
  `pageblock_start_pfn(evac_dst_hi − 1)` and `isolate_freepages()` scans down to `evac_dst_lo` instead of to the
  migrate scanner; when it runs out of the range it marks the pass's target exhausted (`cc->evac_free_done`).
  `fast_isolate_freepages()` is already off for order ≤ 0, `fast_find_migrateblock()` for `ignore_skip_hint`.
* **Termination** (`steer_evac_finished()`, checked where `__compact_finished()` would test whether the scanners
  met — with the source above the target in `ZONE_NORMAL` the pfn comparison would end the pass at once): the pass is
  complete when the migrate scanner reaches `steer_hi` (one **sweep** of the region done, cursor reset, region epoch
  +1), partial when the target is exhausted, when the per-pass budget of isolated pages is spent
  (`STEER_EVAC_PASS_PAGES` = 4 pageblocks = 2048 pages: a bounded unit of work, as patch 10's one region per pass), or
  when the target region has become tainted in the meantime (a claim opened it; the pass stops rather than fill a
  tainted region — obligation (i) below). `migrate_pages()` returning `-ENOMEM` (no target page for a folio) ends
  the pass as target-exhausted instead of `COMPACT_CONTENDED`.
* **Which free pages may be targets** (`suitable_migration_target()` / `isolate_freepages_block()` in evac mode): the
  target region's *fragments* always (a block that is not wholly free; movable content may go anywhere in a clean
  region, 10 §3b); a *whole free block* of the target region only under the **split guard**: the region keeps more
  than r + 1 whole free blocks after the split and, with the watermark on, the zone stays above `vm.steer_wm_blocks` +
  1 whole blocks outside the reserves (`steer_evac_split_ok()`, re-read per block without the lock, advisory like
  patch 10's reads). Section 1.1's sample says this is the normal case: kcompactd's watermark passes keep the clean
  regions at 1–3 blocks of fragments, so most targets are split whole blocks and the trade is one clean whole block
  for one tainted whole block.
* **THP folios**: compaction never isolates a folio of `pageblock_order` or larger (`skip_isolation_on_order()`),
  so a THP inside the tainted region would stay. In evac mode a folio of exactly `pageblock_order` is isolated when
  the split guard holds at the start of the pass (`cc->evac_thp`); its target is a whole free block of the target
  region, isolated by the free scanner under the same guard, and `compaction_alloc()` hands it over at that order.
  Larger folios are not touched.

### 1.3 The gate and the work bound

`vm.steer_evacuate` = N (default 0 = off): evacuation is **due** for a zone when the reserve is on
(`steer_reserve_on()`), the zone is not backed off, and some tainted region holds at least N pageblocks' worth of
movable content as the kernel can estimate it without walking pages:

> `mov_est(r)` = Σ over the region's Movable- and CMA-labelled blocks of (`pageblock_nr_pages` − `block_free[b]`)
> − the reserved pages that sat in such blocks at boot (`steer_evac_rsv[r]`, counted once by `steer_init_reserved()`).

It is a lower bound on the model's `mov i` (movable pages that landed in non-movable-labelled blocks are not in it)
and an exact count of what the region's Movable blocks hold; the per-block free counts are patch 3's, exact under
the zone lock, read without it. The **source** is the tainted region with the largest `mov_est` ≥ N·512 that is not
deferred; the **target** is the clean region (`steer_nm == 0`, not the source) with the most free pages — fragments
counted in full, whole blocks only when the split guard holds; a zone with a source and no target counts
`evac_no_target` and backs off. The arm token `evac` sets N = 8 (16 MB; 1.6 % of a region); the sweep ends when the
region's remaining movable content is below that or does not move.

**When it runs.** In kcompactd, after patch 10's watermark work: `kcompactd_work_requested()` is true while a zone
has evacuation due, so the daemon runs from the allocator's wake or at the latest on its 500 ms poll (patch 11's
polling applies when either mechanism is on). A wake does at most 8 passes per zone (the watermark's bound), each at
most 2048 isolated pages, so a wake moves at most 64 MB per zone. A pass that migrates nothing and frees no block
defers its source for 2 s (`STEER_WM_REGION_DEFER`); a sweep that migrated nothing at all defers the region 30 s
(`STEER_EVAC_RESIST_DEFER`; Rik's 32 s probe escape) and counts `evac_sweeps_stuck`; a zone with nothing to do backs
off exponentially 0.5 → 4 s (`steer_wm_zone_backoff`'s constants). `drain_all_pages()` after each pass, as patch 10,
so that the emptied source pages coalesce before the whole-block count is read.

**Priority against the watermark.** The watermark pass is cheaper per whole block gained (it never consumes a clean
block), so it keeps the first claim on kcompactd. With evacuation on, `steer_wm_pick_region()` prefers *clean*
regions (most fragments) over tainted ones: patch 10's tainted-first rule existed to produce blocks inside a tainted
region, and the evacuation pass does that job while also moving the content out; a tainted region is still compacted
in place when no clean region has fragments.

### 1.4 What it must respect: 10 §3b (i)–(iii)

* **(i)** No movable allocation, evacuation target or compaction target takes a tainted region below r whole free
  blocks. Evacuation targets lie in a clean region by construction; a pass whose target becomes tainted stops
  (`evac_target_tainted`); patch 8's `steer_compact_target_ok()` still guards every other compaction target. Over and
  above (i), while evacuation is on **no compaction target of an ordinary pass lies in a tainted region at all**
  (`steer_evac_target_ok()`: channel 2 of §1.1; patch 10's intra-region pass over a tainted region is exempt, it must
  use that region's own fragments) — a liveness rule, not a bound rule: the bound does not need it.
* **(ii)** A clean region is opened only with ≥ r whole free blocks. Evacuation never opens a region (no label
  changes; the only writer of labels on this path is the free-list code), and the split guard keeps the target region
  above r + 1 whole free blocks, so a fresh claim can still open it under (ii) after an evacuation pass — the brief's
  "never takes a clean region's free blocks below r". Fragments cost no whole block.
* **(iii)** Non-movable requests may use the reserve: unchanged (the claim path is not touched), and the whole blocks
  evacuation produces inside the tainted region above r are claimable by non-movable requests — the capacity R5 is
  about.
* **The pick (channel 1).** With evacuation on, `steer_mov_pick()` prefers a clean region's buddy when the head's
  region is tainted even if the reserve is intact there: the index says whether a clean region has a buddy at this
  order (redirect after a bounded walk, `evac_pick_clean`; walk miss → the head, `evac_pick_clean_miss`) or only at a
  higher order (defer to that order, `evac_pick_clean_defer`); when no clean region has one, the tainted head above r
  is taken as before. Without this the daemon and the allocator ping-pong the same blocks. The strict refusal is not
  touched: it fires in the same situation as before (no acceptable buddy at any order), so the arms differ in where
  movable content sits, not in when a request is refused.
* **Watermark.** `steer_avail_blocks()` counts tainted whole blocks above r, so blocks evacuation produces in the
  tainted region raise the watermark's reading; the split guard keeps the pass from taking it below the mark.

### 1.5 Accounting

Counters in `/sys/kernel/debug/steer` (`evac_*`), zeroed at boot: `evac_passes`, `evac_sweeps` (migrate scanner
reached the region end), `evac_sweeps_stuck` (sweeps that migrated no page), `evac_isolated` / `evac_migrated` /
`evac_failed` (pages: isolated by the migrate scanner, migrated, isolated but put back), `evac_blocks_freed` (whole
free blocks the source region gained over a pass, inventory delta as `wm_blocks_*`), `evac_noprogress`, `evac_backoff`,
`evac_no_source` (due by the poll, nothing to do by the pick), `evac_no_target`, `evac_target_exhausted`,
`evac_target_split` (whole clean blocks the free scanner split under the guard), `evac_target_tainted`,
`evac_target_refused` (ordinary compaction targets refused inside tainted regions, channel 2), `evac_resist_marked` /
`evac_resist_skipped` (blocks whose isolated pages all failed to migrate; blocks skipped for that), `evac_pick_clean` /
`evac_pick_clean_defer` / `evac_pick_clean_miss` (channel 1), `evac_migrate_scanned` / `evac_free_scanned`. Per zone:
`zone X evac: on … threshold … mov_blocks: <per region, mov_est in pageblocks> cursor_blocks: <per region> resist_blocks
N backoff_ms next_in_ms`. Outside the kernel: the census `region_movable23.py` (kpageflags per region: free, movable
split into THP / anon / file / file-with-buffers (`PRIVATE`), other, reserved) in every sampler record and snapshot, the
schedstat CPU time of kcompactd0 and kswapd0 (`suite_wm.sh`'s `kcost`), and the usual containment counters.

**Resistance.** A block is marked (`zone->steer_evac_resist[b]` = region epoch + 1, one byte per pageblock) when a
migration round isolated pages from it and migrated none; it is skipped by the migrate scanner while fewer than 4
sweeps have passed since, and cleared by any successful migration out of it. Rik's record (§B.3.4) is a per-pageblock
(actionable-page count, cycle) pair, skipped while younger than 4 cycles and equal in count: the same idea with a
cheaper key (no recount; ours re-isolates after 4 sweeps regardless), because the pages that do not move here are
not a count but a class — jbd2-held buffer pages and pages a CPU's LRU batch references (13 §4), which no recount
distinguishes from movable ones. The stuck-sweep counter and the census together say what is left (§5).

### 1.6 The Lean step and what the design meets

`MStep.evacuate (s) (i j) : 0 < s.live i → 0 < s.mov i → s.live j = 0 → s.mov j < cfg.K → MStep R s ⟨s.live,
update (update s.mov i (s.mov i − 1)) j (s.mov j + 1), s.peak⟩` (the `GStep` form carries tags (0, 0, 0): no miss,
no breach, no fresh claim). It requires the source tainted, the source holding movable content, the target clean, and
the target with room; it moves exactly one movable page; it leaves `live` and `peak` alone; it needs no `R.mov`
permission (movable content may go anywhere in a clean region). `reserveInv_steps` / `ginv_step` show it preserves
`ReserveInv` and `GInv`, hence every taint bound; `gstep_nrTainted_eq` that it changes no tainted count.

| hypothesis | how the kernel pass meets it |
|---|---|
| `0 < live i` — source tainted | source chosen with `steer_nm[i] > 0` (label view; the same quantity the bound's counters use) |
| `0 < mov i` — source holds movable content | gate `mov_est(i) ≥ N·512`, a lower bound on `mov i`, strictly stronger than `0 <` |
| `live j = 0` — target clean | target chosen with `steer_nm[j] == 0`; the pass stops when that stops holding (`evac_target_tainted`) |
| `mov j < K` — target has room | target has a free page: fragments, or a whole block under the split guard |
| one page moves, `live`/`peak` unchanged | `migrate_pages()` allocates the target, copies, frees the source page; no label changes, no non-movable allocation |

Two places where the kernel is outside the step. (a) *Granularity*: the model's slot is a page; the kernel's bound
counts whole pageblocks (11 §5.2, 15 §8 item 5), and the split guard is a condition on blocks that the model cannot
state — it is a liveness choice (keep the target openable under (ii), keep the watermark), not a bound condition.
(b) *Failure*: the model has no failed move; a page that cannot be migrated is a `mov i` that stays, which every
theorem allows and which is exactly the unproved liveness. What the model would need to state liveness is a
fairness assumption on which movable pages are migratable, i.e. the class structure of 13 §4; the counters of §1.5
and the census are the empirical form of that assumption (§5).

### 1.7 Arms

| arm | kernel | sysctls | role |
|---|---|---|---|
| `steer14agecaprsv32wmstrictevac` / `steer14pilotcaprsv32wmstrictevac` | `steer14` | production form (65545, r 32, wm 32) + `vm.steer_evacuate = 8` | evacuation on |
| `steer14agecaprsv32wmstrict` / `steer14pilotcaprsv32wmstrict` | `steer14` | production form, `vm.steer_evacuate = 0` | same binary, evacuation off |
| `steer14agecaprsv32wmevac` / `steer14pilotcaprsv32wmevac` | `steer14` | soft watermark (no refusal) + evacuation | the escape form with a worker: can evacuation alone hold the bound |
| `steer10agecaprsv32wmstrict` run23 / `steer10pilotcaprsv32wmstrict` run23 | `steer10` | production form | batch control (14's kernel) |

All four through `guest/suite_wm23.sh` in one host batch per mix, 3 h aged mix (`MAXT` 16200) then the 25 min
memory-full pilot (`MAXT` 7200). Compared within the batch only (15 §5's caveat).

## 2. What was built, and the smoke test

Patch 14 (`0014-mm-R5-evacuation-*.patch`, 703 lines over `mmzone.h`, `mm_init.c`, `internal.h`, `page_alloc.c`,
`compaction.c`) implements §1 as written: `vm.steer_evacuate`; `steer_region_mov_est()` over patch 3's per-block free
counts with the boot-time reserved pages of Movable blocks subtracted (`steer_init_reserved()` now counts them);
`steer_evac_pick()` (source / target), `steer_evac_kcompactd()` (the pass loop, 8 per wake), the `cc->steer_evac` mode
of `compact_zone()` (cursor start, target-pinned free scanner, source-pinned migrate scanner, the evac termination in
`__compact_finished()`, `-ENOMEM` as target-exhausted, per-round accounting and resistance marks), the split guard in
`suitable_migration_target()`, the THP allowance at the two `skip_isolation_on_order()` sites, `steer_evac_target_ok()`
at the three target sites of ordinary compaction, the clean-first pick in `steer_mov_pick()` (`steer_evac_pick_clean()`,
`steer_walk_clean()`), the clean-first preference of `steer_wm_pick_region()`, `kcompactd_work_requested()` and the
daemon's poll. Nothing on the allocation fast path changes unless `vm.steer_evacuate > 0`; with it at 0 the kernel is
patches 1–13 (the only code reached is one `steer_evacuate > 0` test per movable whole-block pick whose head lies in
a tainted region and per compaction target). Build `/raid/ziy/build/linux-steer14` (`uname -r` says
`00013-g4732edbca2a9-dirty`: built from the tree a minute before the commit).

**Smoke run** (`steer14agecaprsv32wmstrictevac/runsmoke`, 2026-11-04 19:00: the production form + `evac` = 8, 15 min
of the production churn with a 60 s sampler, then the suite at scale 0.2, one guest beside seven others on the host).
At +4 min: no warning, BUG or stall in `dmesg`; `index_check ok … bad_slots 0` in both zones; `claim_fresh 0`,
`mov_breach 0`. The worker was running: 425 passes, 172 sweeps of which 22 stuck, 531 k pages isolated, 489 k migrated,
42 k put back, 1 057 whole blocks gained by the source regions over the passes (an inventory delta: the churn takes
them back and the next pass frees them again), 179 whole clean blocks offered under the split guard, 58 passes that
exhausted their target, 18 wakes with a source but no target, 0 target-tainted; 2 852 resistance marks and 8 510 skips;
the clean-first pick redirected 116 k whole-block picks and deferred 77 k to a higher order with 0 walk misses; ordinary
compaction had 5.1 k targets refused inside tainted regions. The tainted `ZONE_NORMAL` region 8 stood at **95 whole free
blocks** (`95t[140]`) where the strict runs of 14 and 18 show `32T` at every churn sample, with a movable estimate of 108
blocks and 20 blocks under a fresh mark; the census read 45 k movable pages in it, **39 k of them THP** (76 huge pages),
2.7 k anon, 3.6 k file — against 64 k (and 32 whole blocks) in the strict run of 14 at a comparable point. In `ZONE_DMA`
the boot-tainted regions 1 and 3 were down to 10 k and 5.8 k movable pages (both THP) and clean region 2 held the 45 k
pages that had been moved there. kcompactd had used 7.6 s of CPU in 4 min, about twice patch 10's rate (the 3 h runs of
§3 give the real figure). What the smoke run already says about liveness: the residue in a tainted region under
evacuation is THP, and the THP path depends on a whole clean block being available to the free scanner at the moment
the folio is isolated (§1.2); the 22 stuck sweeps and the resistance marks are the pages of 13 §4 (§5).

**End of the smoke run** (`DONE` at 19:20, 1 225 s; nothing in `dmesg`, `index_check ok` at every snapshot). Over the
15 min churn: 1 259 passes, 512 sweeps (64 stuck), 1.50 M pages isolated, 1.38 M migrated, 117 k put back, 574 whole clean
blocks offered under the split guard, 121 k ordinary targets refused inside tainted regions, 7.8 k resistance marks /
23 k skips, 354 k clean-first redirects, 239 k defers, 0 misses; `claim_fresh 0`, `mov_breach 0`, strict refusals
15.5 M. At the `pA-aged` snapshot (the churn's memory freed) region 8 stood at **201 whole free blocks, movable estimate
0** — every Movable block of the region wholly free, against `51t[125]` for the strict form after 3 h in 14 — and 108
further blocks' worth of free fragments inside its 324 non-movable-labelled blocks (the residue of 09: those fragments
feed the storm's typed lists but cannot become whole blocks). The capped storm then claimed 188 whole blocks in region 8
(label 324 → 512) and **still opened region 7 with one forced fresh claim** (`fresh_reserve_ok 1`, the same single
claim as every strict run), 13 blocks of it at `p1-slab`, 20 by page_owner at the end (88 by label after phase 4's
typed-pool growth) against 110–128 in 14's runs: the storm's claims exceed the ≈ 200 whole blocks evacuation can make
available in region 8 by roughly a tenth, so the end state is boot + 1 as before, with the opened region a tenth as
full. The 3 h runs (§3) say whether that holds with three hours of residue.

## 3. Production mix, 3 h: batch A

One host batch (`host/evac_batch.sh A`, four 8 GiB guests launched 03:15–03:16 on 2026-11-05 beside two other small
guests, 3 h churn at ≈ 25 % headroom, then the capped storm and phases 1–6). Full tables:
`23-evacuation-tables.md`; the rows below are the same-batch comparison. `dmesg` clean in all four, `index_check ok`
at every snapshot, `bad_slots 0`.

| arm | fresh claims (forced): churn → end | breaches ; soft fallbacks ; strict refusals | tainted regions label / page_owner, end | clean regions (page_owner), end | kcompactd CPU s, churn | pgsteal direct (M) ; allocstall, churn | THP fallback share, churn |
|---|---|---|---|---|---|---|---|
| production form + evacuation (`steer14…wmstrictevac`) | 0 → **1 (1)** | 0 ; 0 ; 228.0 M | 4 / 3 | 5 of 8 | **257.7** | 1.84 ; 6.4 k | 0.05 % |
| production form, same binary, evacuation off (`steer14…wmstrict`) | 0 → 1 (1) | 0 ; 0 ; 228.3 M | 4 / 3 | 5 of 8 | 191.5 | 1.36 ; 5.3 k | 0.05 % |
| soft watermark + evacuation (`steer14…wmevac`) | **30 (30) → 31 (31)** | **8 002 ; 283 k** ; 0 | 4 / 3 | 5 of 8 | 275.2 | 0.62 ; 2.7 k | 0.03 % |
| patch-10 production form, batch control (`steer10…wmstrict/run23`) | 0 → 1 (1) | 0 ; 0 ; 238.3 M | 4 / 3 | 5 of 8 | 200.9 | 1.18 ; 4.8 k | 0.04 % |

### 3.1 What evacuation did to the tainted region

The census (`region_movable23.py`, every 15 min of the churn, `ZONE_NORMAL` region 8 = the one region the aging
taints beyond boot) and the kernel's own index agree:

| arm | movable pages in region 8 at the 12 churn samples (k) | THP part of the last sample (k) | region 8 whole free blocks at the samples | at `pA-aged` (churn memory freed): whole free blocks ; movable pages ; movable estimate (blocks) |
|---|---|---|---|---|
| + evacuation (strict) | 44, 80, 90, 45, 0, 43, 7, 0, 14, 0, 64, **13** | 8.5 | 171, 56, 32T, 93, 32T, 93, 157, 169, 35, 32T, 124, 44 | **211 ; 1.8 k ; 0** |
| evacuation off (strict) | 0, 0, 0, 53, 0, 0, 74, 94, 77, 59, 0, **73** | 51.1 | 42, 32T ×5, 57, 32T ×3, 54, 55, 32T | 161 ; 15.4 k ; 23 |
| + evacuation (soft) | 60, 0, 0, 55, 0, 52, 46, 0, 81, 67, 62, **83** | 81.1 | 112, 0T, 0T, 104, 3T, 0T, 115, 176, 29T, 0T, 68, 63 | 208 ; 1.8 k ; 0 |
| control (patch 10, strict) | 89, 71, 89, 81, 0, 88, 63, 0, 0, 23, 0, **84** | 63.1 | 34, 94, 32T, 67, 32T, 30T, 41, 32T, 37, 115, 38, 32T | 156 ; 14.1 k ; — |

The census oscillates with the anon rounds in every arm (a 50 % round puts 60–90 k movable pages into the tainted
region's free blocks above `r` in all of them: that is channel (1) of §1.1, the whole-block picks that the contract
allows). What evacuation changes is the state *between* rounds: the strict arm without it sits at the reserve floor
(`32T`) at nine of twelve samples and never above 57 whole free blocks, because the content that a round leaves
behind stays; with it the region returns to 93–171 whole free blocks within a sample period and ends the churn at
**211 whole free blocks with a movable estimate of 0** — every Movable-labelled block of the region wholly free —
against 161 / 23 blocks of residue on the same binary and 156 on patch 10. The residual 1.8 k movable pages at
`pA-aged` (0 THP, 17 anon, 1.8 k file) sit inside the 328 non-movable-labelled blocks of the region, where the
movable estimate cannot see them (§5). Over the 3 h the worker ran 15 218 passes in 6 778 sweeps (781 stuck),
isolated 17.0 M pages, migrated **15.3 M** and put 1.7 M back; the whole-block inventory of the source rose by 34 794
blocks over the passes (the churn takes them back and the next pass frees them again, so this is work, not a state);
6 851 whole clean blocks were offered under the split guard; 592 wakes found a source and no target; **0 passes had
their target region turn tainted**; 1.55 M ordinary-compaction targets were refused inside tainted regions; the
clean-first pick redirected 4.5 M whole-block movable picks, deferred 3.0 M to a higher order and never missed.

### 3.2 The storm: 50 more blocks fit, the region still opens

The capped storm (phase 1, 240 s, memcg 512 MiB) is the event the bound is measured on. Under evacuation region 8
went 328 → **512** blocks by label and `211t` → `0T[209]` by the index: the storm took **every whole free block the
region had, 211**, the 184 Movable-labelled ones by claim and the 27 wholly free non-movable-labelled ones directly,
the reserve included (obligation (iii)). On the same binary without evacuation the region offered 161 whole free
blocks (326 → 459 by label), on patch 10 156 (336 → 463). The remaining demand opened region 7 in all four arms with
**one forced fresh claim** (`fresh_reserve_ok 1`): **26** blocks of region 7 at `p1-slab` with evacuation, **76**
without, 68 on patch 10; by the end of the run (phase 4's typed-pool growth) 92 / 136 / 152 by label, and 3 tainted
regions by page_owner (migrated pages excluded) in each. The storm's whole-block demand is the same ≈ 237 blocks in
the two steer14 arms (211 + 26, 161 + 76; 224 on patch 10); evacuation raised what the tainted region could absorb
from 161 to 211, and the shortfall of 26 is what opened region 7. The end state is **boot + 1 tainted regions in all
four arms, 5 clean regions of 8 by page_owner, the 1 GiB hugetlb probe 1 of 3** (region 2 is the one content-free
region in every arm, as in 14 and 18). So on the production mix evacuation does not change the headline count; it
changes how full the opened region is (a third of the blocks at the storm, two thirds at the end) and what the
tainted region holds between storms. The arithmetic of §1.1 predicted this within its margin: the storm needs more
whole blocks than one region can hold once the fragments of 09 are in it (328 non-movable-labelled blocks with
60 k pages of residue hold 108 blocks' worth of free fragments that the storm's typed lists use but its whole-block
claims cannot), and the 25 blocks that are left over are the difference between boot + 0 and boot + 1.

### 3.3 The requester side: strict refusals unchanged, reclaim slightly up

**Strict refusals are the same with and without evacuation**: 228.0 M against 228.3 M on the same binary (238.3 M on
patch 10). This is the whole-block arithmetic of §1.1 made visible: evacuation moves content from the tainted region
into clean regions, so the number of whole blocks a movable request may take (clean regions' whole blocks plus the
tainted region's above `r`) is unchanged, and a request that would have been refused at the reserve still is. What
changed is where the free whole blocks are: with evacuation the clean regions carry the evacuated content and go to
`0c` at the anon peaks (samples 2, 4, 9: all four clean regions at 0 whole free blocks, the tainted region at `32T`),
and the sampled cost moved the wrong way on this mix — direct reclaim 1.84 M against 1.36 M pages, `allocstall`
6.4 k against 5.3 k, `compact_fail` 8.5 k against 6.3 k, `pgmigrate_fail` 1.55 M against 0.31 M (evacuation's own
put-backs). THP fallback share is 0.05 % in both. kswapd is idle in all four (0.6–0.8 s). So on the production mix
the answer to the brief's first question is **no**: evacuation does not reduce the requester-side cost of the strict
refusal; it adds ≈ 35 % kcompactd time and a little direct reclaim. The pilot (§4) asks the same question with no
headroom.

### 3.4 Soft watermark + evacuation: the bound holds by measurement, not by the theorem

The soft arm has **30 forced fresh claims in the churn (27 with the reserve intact, 3 misses), 8 002 breaches of the
reserve and 283 k soft fallbacks**, where the soft-watermark arm of 18 (patch 10, no evacuation, three runs) had 5–11
claims, 8–18 k breaches and 311–644 k fallbacks. Evacuation under the soft rule makes the opening *more* frequent,
not less: the clean regions fill with evacuated content, the anon peaks exhaust every whole free block in the zone
(samples 1, 2, 4, 9 show `0c 0c 0c 0c 0T`, `reserved_free 0` — the reserve itself breached), and the next
non-movable whole-block request opens a clean region. Yet the index shows `nm_blocks: 0 0 0 0 <286–305>` at every one
of the twelve samples — **no sample ever saw a tainted region beyond boot** — and the end state is the same 4 / 3 of 8 as
the strict arms, because each opened block was short-lived and returned to whole-free (and to the Movable label)
before the next sample. This is Johannes's flurry in the data: thirty openings, no lasting spread. The theorem
(`tainted ≤ boot + ⌈peak/r⌉ + misses + breaches`) is satisfied trivially with `breaches = 8 002` and says nothing; the
measured count stayed at boot + 1 because the openings were transient, which is a property of this workload, not of
the rule. The brief's second question — does soft + evacuation hold the bound or still breach — has the answer
**it breaches (30 claims, 8 k breaches) and the count did not grow**; the strict form is the one for which the count
is a theorem. Its cost side is the best of the four (direct reclaim 0.62 M, `allocstall` 2.7 k, THP fallback 0.03 %),
which is what the soft fallbacks buy.

### 3.5 Cost: kcompactd time per block

| arm | kcompactd CPU s, churn | wm passes ; blocks tainted / clean | evacuation: passes ; blocks (inventory delta) ; pages migrated | ms per block (wm + evac) | µs per evacuated page | daemon migrate / free scanned (M) |
|---|---|---|---|---|---|---|
| + evacuation (strict) | 257.7 | 19 754 ; 4 043 / 116 630 | 15 218 ; 34 794 ; 15.3 M | 1.7 | 16.9 | 1 666 / 2 075 |
| evacuation off (strict) | 191.5 | 21 551 ; 14 306 / 111 006 | — | 1.5 | — | 291 / 1 306 |
| + evacuation (soft) | 275.2 | 19 829 ; 4 726 / 96 371 | 17 792 ; 44 291 ; 20.0 M | 1.9 | 13.8 | 1 682 / 2 263 |
| control (patch 10, strict) | 200.9 | 21 709 ; 14 179 / 115 863 | — | 1.5 | — | 271 / 1 395 |

Evacuation adds **66 s of kcompactd CPU in 3 h** on the strict form (+35 %; 0.6 % of one CPU) for 15.3 M pages
moved: **1.9 ms per block of whole-block inventory gained** (66 s / 34 794), against patch 10's 1.5–1.8 ms per block
of the intra-region pass in 14 and 18, and 4.3 µs of marginal CPU per page moved (the 16.9 µs column charges the
whole daemon to the evacuated pages). The intra-region pass had less to do with evacuation running (4.0 k blocks
tainted against 14.3 k), which is why the per-block figure of the two together stays at 1.7 ms. The scanning is where
the budget goes: the daemon scanned 1.67 G pfns on the migrate side against 0.29 G without — ≈ 90 pfns scanned per
page moved — because every sweep walks the source region's 512 blocks (6 778 sweeps × 262 144 pfns ≈ 1.78 G) and
only the resistance marks and the buddy checks shorten it. The per-block index of patch 3 knows which blocks of the
region are Movable-labelled and not wholly free; walking only those is the obvious next cut (§6).

## 4. Memory-full pilot: batch P

The same four arms on the 25 min memory-full mix (`pilot`: the churn at 0 % headroom, kswapd awake throughout),
launched 06:34–06:35 in one batch right after batch A. `dmesg` clean, `index_check ok`, OOM kills all memcg
(phase 4's). Full tables in `23-evacuation-tables.md`.

| arm | fresh claims (forced): churn → end | breaches ; soft fallbacks ; strict refusals | tainted regions label / page_owner, end | clean regions, end | THP fallback share, churn | pgsteal direct (M) ; allocstall (k), churn | kswapd / kcompactd CPU s, churn |
|---|---|---|---|---|---|---|---|
| production form + evacuation | 0 → 1 (1) | 0 ; 0 ; 154.3 M | 4 / 3 | 5 of 8 | **2.46 %** | 60.3 ; 269.5 | 69.6 / **54.7** |
| production form, evacuation off | 0 → 1 (1) | 0 ; 0 ; 139.6 M | 4 / 3 | 5 of 8 | 2.68 % | 61.4 ; 296.3 | 68.1 / 42.2 |
| soft watermark + evacuation | **80 (80)** → 80 | **6 839 ; 629 k** ; 0 | **6 / 7** | **1 of 8** | **8.20 %** | 7.9 ; 95.8 | 96.4 / 84.6 |
| patch-10 production form, control | 0 → 1 (1) | 0 ; 0 ; 177.1 M | 4 / 3 | 5 of 8 | 2.58 % | 67.1 ; 344.3 | 63.6 / 41.0 |

### 4.1 Strict + evacuation on a full machine is a treadmill

With no headroom the worker runs (3 437 passes, 1 062 sweeps, 111 stuck, 3.9 M pages migrated, 10.1 k blocks of
inventory, 2 037 clean blocks offered under the split guard, 284 wakes with no target), and the region it empties
is refilled at once: region 8 stands at `32T` at seven of ten samples with evacuation, as it does without, and the
census inside it reads **84–92 k movable pages of which 70–82 k are THP** at those samples (against 72–86 k / 22–49 k
without). What happens is the whole-block arithmetic of §1.1 under full memory: every whole block evacuation frees
in region 8 above `r` is a whole block a THP fault may take, the clean regions have none to offer (`0c` at most
samples), so the next THP fault takes it, and the worker moves it out again on the next pass. The quiet point shows
the difference the work makes — at `pA-aged` region 8 holds **311 whole free blocks and 430 movable pages** against
263 / 17 k on the same binary and 267 / 15.8 k on patch 10 — and the storm then packs **183** whole blocks into it
(328 → 511 by label) and opens region 7 with **20** blocks, against 95 and 106 without evacuation and 110 and 102
on patch 10; by the end region 7 is at 96 / 174 / 172 blocks by label, and its movable content is **505 pages**
with evacuation (the opened region became a source as soon as it was tainted and was emptied: 505 of 512 blocks
wholly free at `p5-after-compact`) against 28.9 k and 32.3 k. The headline is unchanged: **boot + 1, 5 clean of 8,
hugetlb 1 of 3** in the three strict arms.

### 4.2 The requester side: within the arm's spread, in the right direction

The brief's first question is answered here. Strict + evacuation against the same binary without: THP fallback
share **2.46 % against 2.68 %**, `allocstall` **269.5 k against 296.3 k**, direct reclaim 60.3 M against 61.4 M
pages, kswapd 69.6 against 68.1 s; strict refusals **154.3 M against 139.6 M** (more refusals: the region has more
whole blocks above `r` for longer, so more picks reach the reserve test). The six earlier runs of the patch-10
strict pilot span **1.7–2.7 %** THP fallback and **241–365 k** stalls (14, 18, and run23 here at 2.58 % / 344 k), so a
9 % drop in stalls and 0.2 points of THP fallback in one same-batch pair is inside the run-to-run spread. The honest
reading: **evacuation does not measurably reduce the requester-side cost of the strict refusal on the memory-full
mix.** It cannot: that cost is paid when a movable whole-block request finds every clean region without a whole
free block and the tainted region at `r` (19 §5's fast-path refusal), and evacuation moves content from the tainted
region *into* the clean regions — on a full machine it makes the clean regions fuller, not emptier, and the
refused request still has nowhere to go. The fix for that cost is the redirect of 19's first TODO item (fail the
pick, not the zone), not a worker.

### 4.3 Soft + evacuation on a full machine loses the bound outright

The soft arm opened **80 regions in 25 min** (1 with the reserve intact, 156 reserve misses — a fresh claim retried
against regions that had no `r` whole blocks either), breached the reserve 6 839 times, fell back 629 k times, and
ended with **6 of 8 regions tainted by label, 7 by page_owner, 1 clean (region 2) and the THP fallback share at
8.2 %** — three times the strict arms', and worse than 18's soft pilot without evacuation (84–123 claims, 5–6 of 8
tainted, 1–2 clean, THP fallback 2.5–3.3 %). The samples show 4–5 of the 5 `ZONE_NORMAL` regions tainted from the
first minute (`nm_blocks: 3 5 0 3 293`, `0 0 4 10 226`, …) with every whole free block gone (`0T 0T 0T 0T 0T`,
`reserved_free 0`). The worker could not help: a source needs a clean target with room (`live j = 0 ∧ mov j < K` in
`MStep.evacuate`), the one clean region was full, and 688 wakes found no target; what it did move (6.9 M pages)
went into the last clean region and filled it. Under the soft rule on a full machine evacuation makes the escape
form worse: it concentrates the movable content into the few clean regions, the non-movable side opens the rest,
and nothing closes them. The strict refusal is what keeps the count at boot + 1 here, and it does so with the
worker off.


## 5. Liveness: what never moves, and what the counters say

The Lean step `MStep.evacuate` requires a source with movable content and a clean target with room; the proof
obligations it discharges are the invariants (§1.6). Liveness — that the content *does* move — is not proved and is
the question this section answers from the counters.

* **Movable pages inside non-movable-labelled blocks are invisible to the gate.** The movable estimate is the used
  pages of the region's Movable- and CMA-labelled blocks less the boot reservation; a movable page that an order-0
  fallback placed in an Unmovable or Reclaimable block (channel (3) of §1.1, left open by design) is not in it. At
  `pA-aged` region 8's estimate is **0** while the census finds 1.8 k movable pages (1.8 k file, 17 anon, 0 THP) —
  all of them in the 328 non-movable-labelled blocks; at the end of the run, with region 8 entirely non-movable by
  label (512 blocks), the census finds **25.7 k** movable pages (25.5 k file, 154 anon, 0 THP) that phase 4's page
  cache placed into the region's fragments, and the worker will never pick the region. The same residue is 51.9 k
  (3.8 k THP, 5.3 k anon, 42.7 k file) on the strict form without evacuation and 50.5 k on patch 10. Those pages are
  the pages of 09 §4 (fragments of a non-movable block are typed-list capacity, not whole-block capacity) and they
  bound nothing: the region is tainted anyway. They would matter only if the mechanism tried to make a tainted region
  *clean* again, which it does not.
* **THP in the tainted region moves.** The strict form without evacuation ends its churn with 51 k THP pages in
  region 8 (the class the smoke run worried about); with evacuation the last sample has 8.5 k and `pA-aged` 0. The
  whole-block THP path (§1.2: a huge folio is isolated only when a whole clean block is available to the free scanner)
  works when the clean regions have room; at the anon peaks they do not (`0c` everywhere), which is when the THP part
  of the census rises (47.6 k at sample 10) and falls again by the next sample.
* **Stuck sweeps and resistance.** 781 of 6 778 sweeps (11.5 %) isolated nothing over a full pass and deferred the
  region 30 s; 107 k resistance marks were set and 320 k block visits skipped on them; region 8 carried 108 marked
  blocks at `pA-aged` (the marks expire). Against Rik's resistance records (research §B.3.4: per-page records with a
  retry budget), the per-block mark with a time horizon is coarser and costs one byte per block; the counters show it
  does the job it was given — the worker does not spin on the pages it cannot move — but not *which* pages those
  are. The candidates from 13 §4 are per-CPU LRU batch pages (class A: a `drain_all_pages` precedes every pass, and the
  1.7 M put-backs are mostly `-EAGAIN` on pages whose refcount moved under the scanner) and buffer-head pages of the
  block device (class B); the census's PRIVATE-flag column reads 0 in every arm, so kpageflags does not separate class
  B from plain page cache on this kernel, and the file residue cannot be split further from this data.
* **What the counters cannot say.** `evac_blocks_freed` is an inventory delta over passes, not a count of distinct
  blocks (the churn refills them); `evac_migrated` counts pages, and a page moved twice counts twice. A liveness
  statement in the model's terms — every movable page of a tainted region reaches a clean region in bounded sweeps
  unless it is pinned — needs a per-page record (Rik's) or the page_owner migration trace of 13, and neither is in this
  batch. What this batch shows is the weaker, measured statement: on the production mix a tainted region's
  Movable-labelled blocks are wholly free at the quiet points, within one sample period of each round.

## 6. Reading: the three answers and the cost

**What evacuation is, in the series.** Patch 10's intra-region pass assembles a tainted region's whole blocks from
its own fragments; patch 14 moves the region's movable content out into clean regions. The first keeps the reserve
`r` available for the next non-movable claim (the watermark); the second keeps the region's *Movable-labelled* blocks
wholly free, so a storm that needs more than `r` whole blocks packs further into the region before it opens
another. It is R5's liveness piece in Rik's sense (the worker that runs when the gate opens) under this study's
contract (never a tainted target below `r`, never a clean region opened, the non-movable side may use the reserve),
and it kept every one of those in 48 M pages moved (five runs, the smoke run included): `evac_target_tainted` 1 in five runs (one pass whose target was
tainted by a concurrent claim between pick and migrate, terminated at once), `mov_breach` 0 under the strict rule,
`claim_fresh` only the storm's one.

1. **Does evacuation reduce the requester-side cost of the strict refusal on the memory-full mix?** **No, not
   measurably.** THP fallback 2.46 % against 2.68 %, stalls 270 k against 296 k, direct reclaim 60 M against 61 M
   in one same-batch pair, inside the 1.7–2.7 % / 241–365 k spread of the six earlier strict pilot runs; strict
   refusals 154 M against 140 M. On the production mix the direction is the other way (direct reclaim 1.84 M against
   1.36 M, stalls 6.4 k against 5.3 k) and the refusal count is identical (228 M). The refusal's cost is paid when no
   clean region has a whole free block; evacuation moves content into the clean regions and cannot create one. What
   it does buy is the tainted region's state between storms (211 / 311 whole free blocks against 161 / 263 at the
   quiet point) and 50 more blocks of the next storm packed into it — not enough to turn boot + 1 into boot + 0 on
   either mix, because the storm's whole-block demand (≈ 237 on the aged mix, ≈ 203 on the pilot) exceeds what a
   region with 09's fragments in it can offer (211, 183).
2. **Does soft + evacuation hold the bound or still breach?** **It breaches on both mixes, and on the full machine it
   loses the count too.** Aged: 30 forced opens, 8 002 breaches, yet no sample saw more than the boot regions
   tainted and the end is boot + 1 — openings that did not persist, the flurry Johannes described, held by the
   workload and not by the rule. Pilot: 80 opens, 6 839 breaches, 6–7 of 8 regions tainted, 1 clean, THP fallback
   8.2 % — worse than the soft form without the worker. Evacuation needs a clean target with room; under the soft
   rule on a full machine there is none (688 no-target wakes), and the worker's own output fills the last one. The
   count is a theorem only under the strict refusal; the escape form gets no liveness from the worker.
3. **What does evacuation cost in kcompactd time per block, against patch 10's intra-region passes?** Aged: **+66 s
   per 3 h** (+35 %, 258 against 192 s; 0.6 % of one CPU), 15.3 M pages moved, 34.8 k blocks of whole-block inventory
   gained over the passes — **1.9 ms per block** against patch 10's 1.5 ms here and 1.5–1.8 ms in 14 and 18, 4.3 µs
   of marginal CPU per page moved. Pilot: **+12.5 s per 25 min** (+30 %), 3.9 M pages, 10.1 k blocks, 1.2 ms per
   block. With the worker on, the intra-region pass does a quarter of its work (4.0 k against 14.3 k blocks tainted),
   so the two together stay at 1.7 ms per block. The budget goes to scanning, not copying: 1.67 G migrate-side pfns
   against 0.29 G (≈ 90 scanned per page moved), because every sweep walks the source region's 512 blocks; the
   per-block index already knows which blocks are Movable-labelled and not wholly free, and walking only those is
   the next cut. The soft arm pays more for less (275 s, 20 M pages).

**What this says for the proposal (04 §3.4 / 15).** R5's evacuation is now prototyped, specified (§1.4) and kept
its obligations; it is not part of the production form. On the production mix it improves the tainted region's
state and the storm's packing at +35 % daemon CPU without changing the count; on the memory-full mix it is a
treadmill; under the escape rule it is harmful. The Farach-Colton reallocation bound says some migration per
update is unavoidable; what this batch adds is that the migration worth paying for is the one that creates a whole
block where a non-movable claim will need it (patch 10's), not the one that moves movable content between regions
when every region is full. Keep `vm.steer_evacuate = 0` as the default; the case for turning it on is a machine
with headroom whose storms are just over what one tainted region holds — the 26-block shortfall of §3.2 is that
case's measure, and a smaller boot taint (the 42 k reserved pages and 328 non-movable blocks of region 8 are 70 % of
the region) would close it before a worker does.

**Follow-ups filed in `TODO.md`:** walk only the index's candidate blocks in the migrate scanner; a per-page
resistance record (or the page_owner migration trace of 13) for a liveness statement in the model's terms; the
movable estimate should count movable pages inside non-movable-labelled blocks if a tainted region is ever to be
*cleaned*; a `Live` predicate for `MStep.evacuate` in Lean (progress under the gate's preconditions) — the
preconditions themselves were met in 5 of 6 runs and absent exactly where the pilot's soft arm failed.

## 7. Reproduce

* Kernel: the `steer-wm` tree at patch 14 (`experiments/quick-suite/kernels/steer-wm/0001-*.patch` … `0014-*.patch` on
  v7.3), built with the `linux-steer-wm` config to `/raid/ziy/build/linux-steer14`
  (`make -C /raid/ziy/src/linux-steer-wm O=/raid/ziy/build/linux-steer14 -j64 Image`). The same binary runs the
  evacuation-off arms: `vm.steer_evacuate` defaults to 0 and the worker is not scheduled while it is 0.
* Sysctls of the production form + evacuation: `vm.steer_nonmovable=65545`, `vm.steer_reserve=32`,
  `vm.steer_wm_blocks=32`, `vm.steer_reserve_strict=1`, `vm.steer_evacuate=8` (the gate: a tainted region is a source
  when its movable estimate is ≥ 8 whole pageblocks' worth of pages). Debugfs `steer` prints `evacuate N`, the
  `evac_*` counters and a per-zone `evac:` line (movable estimate per region, cursors, sweep epochs, resisting blocks).
* Batches: `./host/evac_plan.sh` from `experiments/quick-suite` runs batch A then batch P through `./host/evac_batch.sh
  NAME ARM:REP:PORT:MAXT:KERNEL ...` (waits until other guests + 4 ≤ 8 small-guest equivalents, a 32/64 GiB guest
  counting 2; launches 20 s apart under `sg kvm`; log `results/logs/evac-NAME.log`). The control is `run23` of the
  existing `steer10…` arms, so the older tables' globs will list it if they are regenerated.
* Guest side: `guest/suite_wm23.sh` = `suite_wm.sh` + the `evac[<N>]` token (sets `vm.steer_evacuate`, records it in
  `env.txt`) and the per-region census `guest/region_movable23.py` (adds the THP / anon / file-with-buffers / file split
  of the movable pages, from kpageflags). `suite_wm.sh` and `region_movable.py` are unchanged.
* Tables: `./host/evac_tables.sh` writes `findings/23-evacuation-tables.md`; by hand
  `python3 -I host/evac_table.py results ARM[/runN].. [--main|--evac|--series|--census]`,
  `python3 -I host/wm_table.py results ARM.. --cost`, `python3 -I host/probe1g_table.py results REGEX --md`.
