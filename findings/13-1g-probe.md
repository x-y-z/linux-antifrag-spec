# 13 — The 1 GiB hugetlb probe: why it fails on clean regions, and the corrected capability metric

Date: 2026-10-31. Kernel for the diagnosis: `steer-r5` patches 5–9 (`steer9`, the strict reserve of `11`); for the
fix check: the same tree plus one patch (`probe-debug` branch, worktree `/raid/ziy/src/linux-probe`, build
`/raid/ziy/build/linux-probe`, `kernels/probe-debug/0001-*.patch`). Guest as always: 8 GiB / 8 vCPU arm64 QEMU,
`ZONE_DMA` = phys 1–4 GiB = 1 GiB regions 1–3, `ZONE_NORMAL` = regions 4–8. New tools: `guest/probe_1g.sh` +
`guest/probe_1g.py` (the 1 GiB probe with kprobes on the allocation path, one row per 1 GiB-aligned candidate
and attempt, in three passes), `host/probe1g_table.py` (the corrected capability table over every run).
Evidence: `results/p1g-debug/` (ad hoc guests, README there), `results/steer9pilotcaprsv32strict/run4` and
`results/steer9agecaprsv32strict/run2` (full suite runs with the new probe at phases 0 and 5).

> **Erratum, 2026-11-03** (review `review/codex-2026-11-03/triage.md`, A1, A7, D2–D4): the controls and escape arms do
> keep clean `ZONE_NORMAL` regions (§5.3 table and prose corrected; the `steer4agecap` row now has its third run and the
> watermark arms are added); page_owner-clean is a placement metric and the stop class of a probe candidate is read with
> the census, not alone (§5.2, §6.4); the fallback of `probe1g_table.py` for runs without a taint file counts migrated
> records (§5.2); the 158-of-158 equality is of a census taken after the probe (§5.1).

## 1. The question

Every aged run of every kernel ended with the hugetlb probe at 1 GiB page of 3 (`08` §3.3, `11` §4, `12`
§2.4), and so did every memory-full pilot run (`11` §3), including the strict-reserve runs whose regions 4–6 of
`ZONE_NORMAL` end with **no** allocated non-movable page at all (page_owner view, label view and the claim trace
agree). `11` §3.4 found that `test_pages_isolated` fired only for region 2 (`ZONE_DMA`): for regions 5 and 6 the
allocator never reached the isolation test, no userspace census showed anything unmovable in them, and the cause
stayed open (TODO; `11` §5.4). `12` §2.1 added that the regions page_owner shows clean still carry 9–55 blocks
of kpageflags "content" without a page_owner record. This note answers both and replaces the headline metric.

## 2. The allocation path and its checks (v7.3)

`echo 3 > nr_hugepages` for the 1 GiB size runs `set_max_huge_pages()` → `alloc_pool_huge_folio()` →
`alloc_gigantic_frozen_folio()` → (no `hugetlb_cma`) `alloc_contig_frozen_pages(262144, GFP_HIGHUSER_MOVABLE |
__GFP_RETRY_MAYFAIL | __GFP_NOWARN | __GFP_THISNODE, 0)`, once per page; the hugetlb loop stops at the first
attempt that fails.

`alloc_contig_frozen_pages()` (`mm/page_alloc.c`) walks the zonelist — `ZONE_NORMAL` first, `ZONE_DMA32` is
empty, `ZONE_DMA` last — and in each zone every `nr_pages`-aligned range the zone spans. With `start_pfn`
0x100000 and 0x140000 pages spanned (`/proc/zoneinfo`) the five `ZONE_NORMAL` candidates are exactly regions
4…8, the three `ZONE_DMA` ones regions 1…3: alignment is not an issue, and the candidates *are* the regions of
`region_taint.py`. For each candidate, **under `zone->lock` and before anything else**, `pfn_range_valid_contig()`
runs `page_is_unmovable()` (`mm/page_isolation.c`) over every page and refuses the whole range at the first page
that is

* `PageReserved`, or
* a compound page that is neither hugetlb nor on the LRU, or
* a page with `refcount > 0` that is not on the LRU and has no `movable_ops`;

free buddies (`refcount == 0`) are skipped by their order, LRU pages and hugetlb pages are accepted. Nothing is
traced or printed for a refusal. Only an accepted candidate goes to `alloc_contig_frozen_range()`:
`start_isolate_page_range()` (the same predicate, per pageblock), `drain_all_pages()`,
`__alloc_contig_migrate_range()` — which is where `lru_cache_disable()` drains the per-CPU LRU folio batches,
then `isolate_migratepages_range()` + `migrate_pages()` up to five rounds; `-EBUSY` here *falls through* — and
finally `test_pages_isolated()`, which requires every page of the range to be a free buddy and is the only step
with a tracepoint. So "the tracepoint fired only for region 2" means every `ZONE_NORMAL` candidate was refused
by `pfn_range_valid_contig()` (or by the isolation step) and never attempted.

## 3. Instrumentation: `guest/probe_1g.sh`

The probe defines kprobes/kretprobes (tracefs, `$argN` in return probes) in their own trace instance on
`alloc_contig_frozen_pages_noprof` (entry: nr/gfp/nid; return: page), `alloc_contig_frozen_range_noprof`
(entry: start/end; return: ret), `start_isolate_page_range` (entry/return), `set_migratetype_isolate` (entry:
page and pfn of the same pageblock — the vmemmap calibration that turns `struct page` pointers into pfns),
`isolate_migratepages_range` and `migrate_pages` (returns), `page_is_unmovable` (return, filtered to `ret != 0`,
with the page pointer and the page's `flags`, `mapping` and `_refcount` fetched at that instant) and the
`test_pages_isolated` tracepoint. It then asks for N pages and frees them, three times:

| pass | what differs | removes |
|---|---|---|
| `asis` | exactly what `probe.sh` does | — (the old metric) |
| `drain` | `lru_add_drain_all()` right before the request, from one process without a fork in between (userspace trigger: `posix_fadvise(DONTNEED)` on a dirty page, `mm/fadvise.c`) | class A below |
| `flush` | a journal flush of the root fs (`FIFREEZE` + `FITHAW` → `ext4_freeze` → `jbd2_journal_flush`), then the drain | the transient part of class B |

`probe_1g.py` replays the trace into one row per candidate and attempt: the stage reached
(`pfn_range_valid_contig` / `isolate` / `migrate` / `test_pages_isolated` / `allocated`), the return codes, and
the page that stopped it — pfn, the kernel's flags/refcount/mapping at that instant, its `/proc/kpageflags` now,
its page_owner record. `probe_1g.sh` is called by `suite.sh` and `suite_pilot.sh` after the `p0-after-probe`,
`p5-before` and `p5-after-compact` snapshots, so the old probe and the snapshots are taken exactly as before.

## 4. What stops the candidates: four classes

### 4.1 Class A — pages held in a per-CPU LRU folio batch (the cause of `11` §3.4)

`mm/folio.c`: `__folio_batch_add_and_move()` takes a reference on the folio; for every batch but `lru_add` it
also clears `PG_lru` (`folio_test_clear_lru`, line 171; `folio_activate` line 313), and a folio in the
`lru_add` batch is a new folio that is not on the LRU yet. A batch holds up to 31 folios and is flushed when it
fills, on a local `lru_add_drain()` (reclaim, migration, mlock, …) or on `lru_add_drain_all()` (compaction,
memory offline, `lru_cache_disable()`). **A CPU that goes idle keeps its batches as they are**, so after a burst
of work the last ≤ 31 folios each CPU touched — anon pages of processes that have since exited (the batch holds
the last reference), new page-cache folios, folios activated by a second access — sit with `refcount ≥ 1` and no
`PG_lru` in whatever region the allocator had given them. To `page_is_unmovable()` each of them is an
unmovable page, and one is enough to refuse a 1 GiB candidate before the allocator reaches the step that would
have drained them.

Evidence (`results/p1g-debug/probe/`, steer9 kernel, idle guest a few minutes after boot — `boot.p1g.trace`):

```
acfp_e: nr=262144 gfp=0x342cc2 nid=0
piu_r:  (alloc_contig_frozen_pages_noprof+0x1b0 <- page_is_unmovable) page=0xfffffdffc32f4540 ret=1
        flags=0xbfffe000002080c mapping=0xffff0001efe84361 refc=1          -> pfn 0x10bd15, region 4
acfr_e: start=1310720 end=1572864                                           -> region 5 attempted instead
```

`flags` = referenced, uptodate, owner_2 (anon-exclusive), swapbacked — **no `PG_lru`**; `mapping` with the
low bit set = anon; refcount 1. Candidate region 4 was refused on that one anon page and the first page came
from region 5. Over the 14 probes of the debug guest the refusing page was always of this shape: an anon page
with refcount 1 or 2 (mapped + batch reference, or batch reference alone) and no `PG_lru`, which `kpageflags`
read a second later shows as an ordinary `LRU MMAP ANON` page — or as a free buddy (`e1`, `e2`: region 5,
pfn 0x17b811 / 0x17f800, refcount 1, "now BUDDY, no page_owner record": the batch held the last reference of a
page of an exited process and freed it on the next drain). The pfn changes from probe to probe when the pages
belong to live short-lived processes (the probe's own shell) and stays when the CPU is idle.

Why the censuses of `11` §3.4 could not see this: `/proc/kpagecount` is a *mapcount*, not a refcount;
`kpageflags` marks these pages `ANON`/`SWAPBACKED` (or plain page cache) and `region_taint.py`, `pin_probe.py`
and `blockscan.py` all treat those as movable content, which by label they are. The refusal is decided by a bit
(`PG_lru`) and a count (`_refcount`) that only the kernel sees at the instant of the scan.

Why regions 5 and 6 of the strict runs: they end the run as the regions with the most free memory, so the last
allocations of phase 4 (fio, `stress-ng --vm`, the `rm -rf` of the files, the snapshot's own python) are served
from them, and the CPUs that ran those last keep a batch each. `p5-after-compact` fails the same way for a
second reason: `compact_nodes()` does drain all batches first, but then every migrated destination folio goes
through `folio_add_lru(dst)` on the compacting CPU, so compaction *refills* that CPU's `lru_add` batch with up to
31 folios that lie in the free pages it migrated into — the clean regions.

### 4.2 Class B — ext4 metadata buffer pages: movable by label, pinned in practice

With class A removed (pass 2, or the kernel fix of §5.2) a second class appears, which the old probe could never
reach because class A stopped the scan first. Block-device page-cache pages that carry ext4 metadata buffers
(`__getblk` → `grow_dev_folio`, allocated `GFP_NOFS | __GFP_MOVABLE | __GFP_NOFAIL`, mask 0x148c48, page_owner
type Movable, `PG_private`) are on the LRU, so `page_is_unmovable()` and isolation accept them; the bdev
`migrate_folio` is `buffer_migrate_folio_norefs()`, which refuses a folio whose buffer heads have `b_count != 0`.
jbd2 holds `b_count` through the journal head for every buffer of a running, committing or *checkpointed-but-
not-yet-released* transaction, and ext4 holds the superblock and group-descriptor buffers for the life of the
mount. `migrate_pages()` then leaves that one page in five rounds (`mp_r` returns `1,1,1,1,1`),
`__alloc_contig_migrate_range()` returns `-EBUSY`, the code falls through and `test_pages_isolated()` fails at
that pfn (`ret=fail fin_pfn=…`).

Evidence (`f1`, fixed kernel, right after a 60 s phase-4 mix): regions 4, 5 and 7 fail at `test_pages_isolated`
on pfns 0x101467, 0x160aee, 0x1ca055 — each `REFERENCED [DIRTY] LRU PRIVATE`, mapcount 0, page_owner order 0
Movable 0x148c48 — and the probe gets 2 of 3 (regions 6 and 2). After `fsfreeze -f / ; fsfreeze -u /`
(`jbd2_journal_flush`: every transaction checkpointed, every journal head dropped) regions 5 and 7 allocate (`f3`,
3 of 3); region 4's page 0x101467 stays pinned in every probe since boot: it is one of the buffers ext4 holds for
the mount. This class is invisible to *every* label-based view (movable gfp, Movable block, on the LRU) and it is
not what the study is about — it is a filesystem reference, not a placement decision — but on this guest it costs
one `ZONE_NORMAL` region permanently and one or two more for as long as the journal has not checkpointed.

### 4.3 Class C — reserved pages

Region 1 (pfn 0x40200: the kernel image and memblock reservations at the start of RAM) and region 3
(pfn 0xfa000) are refused on `PageReserved`; they were never counted, and they are also the regions the boot
leaves tainted (`06` §3.5).

### 4.4 Class D — non-movable content

Slab, page tables, kernel stacks, vmalloc and the other allocations the study counts: refused as "compound page
not on LRU" (slab folios) or "refcount > 0, not on LRU" — region 8 in every probe (boot taint), and the regions
the churn opened. This is the class the region counts measure, and the only one placement can change.

## 5. The corrected metric

### 5.1 What the old number measured

The old probe asked for 3 pages and reported how many it got; a candidate counted only if it had no page of
class A, B, C **or** D at the instant of the scan. In every run with a kpageflags snapshot the number of pages
it got equals the number of *content-free* regions of `blockscan.py`'s 1 GiB view — in **158 of 158** snapshots
(180 of 180 with the runs added since, re-checked 2026-11-03; the census is taken right after the probe's
allocate-and-free, so it describes the state the probe left, which for a refused region is the state it found)
(`p5-before` and `p5-after-compact` of every run that has both files; `host/probe1g_table.py` column "content-free":
regions with no block whose pages are anything but free or LRU/anon) — the view that
counts pcp-held and batch-held pages as content, which `12` §2.1 reported as "content without a page_owner
record" (9–55 blocks per cleaned region: pcp lists hold up to ≈ 1 100 pages per CPU per zone on this guest, the
LRU batches ≤ 31 folios per CPU; neither is an allocation). The old probe therefore tracked the *content* view
and was blind to the difference between a region nothing non-movable was ever placed in and a region a stale
batch happened to touch. Its one reliable page, region 2, is the `ZONE_DMA` region no process ever gets pages
from (the zone is used only when `ZONE_NORMAL` is exhausted), so no batch and no buffer ever lands there.

### 5.2 The headline now, and the probe as the secondary number

* **Headline: clean regions** — 1 GiB regions with zero allocated non-movable pages in the page_owner view
  (`snap/<tag>.taint.json`, `po_nm_pages == 0`; for the runs of `06`/`07` without a taint file, `8 −
  nonmovable_alloc.regions_1g` of `snap/<tag>.po.json` — that fallback counts migrated records too, unlike the
  taint file; it differs in one tag of one arm, `basecap` at `p5-after-compact`, 4 against 5 of 8 — TODO), of 8, and the same over the five `ZONE_NORMAL` regions.
  This is the quantity the proposal's bound is about, it is derived from the same census the region counts of
  `08`–`12` use, and it does not depend on what the last process to exit left in a per-CPU batch.
* **Secondary: the probe, three ways** — got as is (= the old number), after `lru_add_drain_all()`, and after a
  journal flush plus drain, each with the per-candidate stop class. "After drain" is what the allocator *would*
  get if it drained before scanning (§5.3); "after flush" is the capability net of the transient journal pins.
* The kernel-side fix is one call: `lru_add_drain_all()` at the top of `alloc_contig_frozen_pages()`
  (`kernels/probe-debug/0001-*.patch`, 11 lines). With it the debug guest shows **zero** class-A refusals in
  seven probes after phase-4-like load (`f0`–`g1`), and the as-is pass equals the drain pass in every one of
  them; what remains are classes B–D. It is cheap (one IPI round per gigantic page; `alloc_contig_range()` does it
  anyway a moment later) and it is a candidate for upstream. It does not help against pages that are being
  allocated *during* the scan by a live reader (§6.3): only a quiet guest does.

### 5.3 Every earlier run re-read (`python3 -I host/probe1g_table.py results --tags p5-before --md`)

Old probe = got / asked; clean = regions with no page_owner non-movable page; clean Normal = of the five
`ZONE_NORMAL` regions; the full table, including `p5-after-compact`, is produced by the tool.

| arm (findings) | runs | old probe at the end | **clean regions of 8** | **clean `ZONE_NORMAL` of 5** | content-free of 8 |
|---|---|---|---|---|---|
| `base`, `defrag`, `steer`, `steerpack` (`06`, `07`) | 3–6 each | 1 / 3 in every run | 2 / 8 (regions 1, 2) | 0 (regions 4–8 all hold boot or storm residue) | 1 / 8 |
| `basecap`, `steerpackcap` (`07` §3c, capped storm) | 3 each | 3 / 3 | 5 / 8 | — (no taint file; `blocks1g` says 2 of 5 Normal content-free, plus region 2) | 3 / 8 |
| `steercap` (`07` §3c) | 3 | **3, 1, 1 / 3** | 5 / 8 in all three | — | 3, 1, 1 / 8 |
| `baseagecap`, `steeragecap`, `steerpackagecap` (`08`) | 2 each | 1 / 3 | 2, 1 / 8 ; 2 / 8 ; 2 / 8 | **0 / 5** in every run | 1 / 8 |
| `steer4agecap` (`12`, run 3 from `14`) | 3 | 1, 2, 1 / 3 | 2, 4, 4 / 8 | **0, 2, 2 / 5** | 1, 2, 1 / 8 |
| `steer5*`, `steer7*` escape forms (`11`) | 1–2 each | 1 / 3 | 1–3 / 8 (`steer7agecaprsv32`: 5 / 8) | 0–1 / 5 (`steer7agecaprsv32`: 3 / 5) | 1 / 8 |
| **`steer9*` strict** (`11`), r = 32 / 128 | 2 + 2 + 1 | 1 / 3 in every run | **5 / 8** (regions 1, 2, 4, 5, 6) | **3 / 5** in every run | 1 / 8 |
| `steer10agecaprsv32wm`, soft watermark (`14`; added 2026-11-03) | 2 | 1 / 3 | 5 / 8 (1, 2, 5, 6, 7 ; 1, 2, 4, 5, 6) | **3 / 5** — after 5 and 11 fresh opens the churn gave back | 1 / 8 |
| **`steer10agecaprsv32wmstrict`** (`14`; added 2026-11-03) | 2 | 1 / 3 | **5 / 8** (1, 2, 4, 5, 6) | **3 / 5** | 1 / 8 |
| `steer9pilotcaprsv32strict/run4`, `steer9agecaprsv32strict/run2` (§6.2, §6.5, new probe) | 1 + 1 | 1 / 3 ; new probe after flush 3 / 3 and 2 / 3 (3 / 3 after compaction) | 5 / 8 | 3 / 5 | 1 / 8 |
| `steer9pilotcaprsv8strict` (`11`) | 2 | 1 / 3 | 4, 5 / 8 | 2, 3 / 5 | 1 / 8 |

Two things the old column hid: the strict reserve ends every run with three of the five `ZONE_NORMAL` regions
free of any non-movable allocation, against zero for the aged controls of `08` and the pilot escape runs of `11`
on the same mixes, 0–2 for the exact-index control `steer4agecap`, and 3 for the aged escape run `steer7agecaprsv32`
and both soft-watermark runs of `14` — arms that opened regions and had them given back by the churn, so the
end-of-run count does not separate strict from them; their fresh-claim and breach counts do (erratum 2026-11-03:
this sentence said "zero for every control and escape arm", against the table above), and
`steercap` of `07` was not "3 / 3 in every arm": two of its three runs got 1 / 3 with the same five clean regions
as the run that got 3 / 3 — class A, already then. The capped-storm runs of `07` (`basecap`, `steerpackcap`,
3 / 3 with 5 / 8 clean) and the un-aged runs in general got their three pages because on a freshly booted guest
the three high `ZONE_NORMAL` regions are *entirely* free (free lists still in pfn order, nothing was ever
allocated there), so no batch or buffer page can lie in them; after a churn that has spread free memory over
every region the same batches land in the clean regions as readily as anywhere else.

## 6. The full suite with the new probe (2026-10-31)

### 6.1 A run with truly tainted regions: `steer9pilotcaprsv32/run1` (escape form)

This run was launched as `steer9pilotcaprsv32strict/run4`, but `suite_pilot.sh` did not parse the `strict` token
(the strict runs of `11` had the sysctl applied from the host by hand), so `vm.steer_reserve_strict` stayed 0 and
the run is the escape/watermark form on the steer9 kernel: 77 forced fresh opens, every `ZONE_NORMAL` region
tainted (page_owner 71 / 26 / 334 / 15 / 285 blocks in regions 4–8; `RENAMED.txt` in the run directory;
`suite_pilot.sh` now parses `strict` and `nowm`). It is the control case for the probe: the old probe got 1 / 3,
clean regions 1 / 8, and `probe_1g` got **1 / 3 as is, 1 / 3 after drain, 1 / 3 after flush** at both `p5-before`
and `p5-after-compact`, with every `ZONE_NORMAL` candidate refused by `pfn_range_valid_contig()` on **class D**:
order-2 reclaimable slab folios (`compound page not on LRU`, `GFP_NOWAIT|__GFP_RECLAIMABLE…` / `__GFP_RECLAIMABLE|
__GFP_IO|__GFP_FS…`, `alloc_slab_page`) in regions 4, 5, 6 and a page-table page (`GFP_KERNEL|__GFP_ZERO`,
`PGTABLE`) in regions 7 and 8; region 1 and 3 on reserved and slab pages; region 2 allocated. When a region
really holds non-movable content the three passes agree and the stopping page is the content — the new probe
reports what the census reports.

### 6.2 The strict pilot, `steer9pilotcaprsv32strict/run4` (strict in effect: 1 fresh claim, regions 4–6 clean)

`11` §3.4 reproduced with the answer attached. End state as in `11`: `nm_blocks 0 0 0 184 429` for regions 4–8,
page_owner 0 / 0 / 0 / 126 / 345 blocks, clean regions **5 / 8**, clean `ZONE_NORMAL` **3 / 5**; old probe **1 / 3**
at `p5-before`. The traced probe at `p5-before`:

| pass | got | regions 4, 5, 6 — attempt 1 | attempt 2 | regions 7, 8 |
|---|---|---|---|---|
| as is | 1 / 3 | each refused by `pfn_range_valid_contig()` on **one anon page, refcount 1–2, no `PG_lru`** (class A; `kpageflags` a second later: `LRU MMAP ANON`, mapcount 1) | all three pass the scan (the first allocation's `lru_cache_disable()` had drained the batches), isolate and migrate, then fail `test_pages_isolated()` on **one ext4 bdev buffer page** each (`DIRTY PRIVATE`, mask 0x148c48; class B) → hugetlb stops | slab folio / slab folio (class D; region 7 is the storm's open) |
| after drain | 1 / 3 | the same, on other anon pages (the drain was undone within the ≈ 40 ms of the request by the live processes: the suite's background `rm -rf` of the phase-4 files and the probe's own interpreter) | the same class-B pages | — |
| after flush | **3 / 3** | refused on anon pages that are free buddies a second later | region 4 allocated; region 5 fails on a fresh class-B page; **region 6 allocated**; region 2 as always | — |

At `p5-after-compact`, 30 s later with the `rm` finished, the old probe and all three passes got **3 / 3** (regions 4,
6, 2; region 5 still on one class-B page). The strict runs 1–3 of `11` got 1 / 3 at both points; whether the
background work is still running when the probe fires decides it. So the regions were clean exactly as `11`
said, and what cost the two pages was one in-flight anon page per region at the first scan and one journal-pinned
metadata buffer per region at the second — both transient, both movable by label, neither a placement decision.

### 6.3 The same pilot on the fixed kernel, `probefixpilotcaprsv32strict/run1`

Same end state (`nm_blocks 0 0 0 222 415`, clean 5 / 8, `ZONE_NORMAL` 3 / 5). At `p5-before` the old probe and all
three passes got **1 / 3** — but the stopping pages are now **file pages in flight**: refcount 2, `uptodate
mappedtodisk` and no `PG_lru` (one of them `locked` with waiters, i.e. under read IO), a different pfn at every
scan, one per region 4, 5, 6. The in-allocator `lru_add_drain_all()` empties the batches, but a reader that is
allocating page cache at that moment (the background `rm`, the probe's own interpreter start on a guest whose
page cache the churn evicted) refills the `lru_add` batch of its CPU within microseconds, and every new folio
comes from the free regions. Class A is therefore two things: *stale* batches on idle CPUs, which the patch
removes (every probe of the debug guest, §5.2), and *live* allocation during the scan, which no drain can remove
and only a quiet guest avoids. At `p5-after-compact` the as-is pass got 3 / 3 (the old probe 2 / 3, a few
seconds earlier).

### 6.4 What the probe should do, then

The number to report is the clean-region count (§5.2). For the probe itself the three passes plus the stop
classes are enough to read any result: a candidate that fails on an anon or file page with no `PG_lru`, or on an
ext4 buffer page, is — when the page_owner census of the same snapshot shows no non-movable allocation in it — a
clean region that was busy: the stop class names the first obstacle in the range, not what lies behind it, so it is
read together with the census, never alone (erratum 2026-11-03); a candidate that fails on a slab folio, a page
table or a reserved page is a tainted one. The aged strict run (§6.5) completes the picture for the 3 h mix.

### 6.5 The aged strict run, `steer9agecaprsv32strict/run2` (3 h mix, strict in effect)

`env.txt`: `vm.steer_reserve = 32`, `vm.steer_reserve_wm = 1`, `vm.steer_reserve_strict = 1`; `fresh_reserve_ok 1`,
`fresh_reserve_miss 0`. End state as in `11` §5 and as in run 1 of this arm (strict applied by hand there):
`nm_blocks 0 0 0 114 447` for regions 4–8, page_owner regions 1, 2, 4, 5, 6 clean → clean regions **5 / 8**, clean
`ZONE_NORMAL` **3 / 5**; old probe **1 / 3** at `p5-before`, **2 / 3** at `p5-after-compact` (run 1: 1 / 3 at both).
The traced probe (request time 67–95 ms at `p5-before`, 15 ms at `p5-after-compact`):

| tag | pass | got | region 4 | region 5 | region 6 | regions 7, 8 / 1, 3 |
|---|---|---|---|---|---|---|
| `p5-before` | as is | 1 / 3 (region 2) | att. 1 anon page, refcount 1, no `PG_lru` (A); att. 2 `test_pages_isolated` on bdev buffer page 0x10335b (B) | A, then B on 0x1490b3 | A, then B on 0x19a852 | slab folio (order 3, Reclaimable) at the first pfn of each (D) / reserved (C) |
| | after drain | 1 / 3 | att. 1 anon page, refcount 2, no `PG_lru` (live); att. 2 B on 0x10335b | B on 0x1490b3 already at att. 1 (the scan passes: the batches were drained) | B on 0x19a852 at att. 1 | D / C |
| | after flush | **2 / 3** (6, 2) | att. 1 a buffer page in flight (refcount 3, `private`, a free buddy a second later); att. 2–3 B on a *new* page 0x1103bb | B on a new page 0x17b014 at every attempt | **allocated** (8 migration rounds) | D / C |
| `p5-after-compact` | as is | **2 / 3** (6, 2) | att. 1 anon page (a buddy a second later); then B on 0x1103bb (`DIRTY`) | B on 0x17b014 (`DIRTY ACTIVE`) | allocated | D / C |
| | after drain | 2 / 3 | B on 0x1103bb | B on 0x17b014 | allocated | D / C |
| | after flush | **3 / 3** (5, 6, 2) | B on 0x1103bb (clean again, still pinned) | **allocated** | allocated | D / C |

The same two classes as in the pilot (§6.2), in the same order per candidate, with one difference that the 3 h
mix makes: class B does not go away with one flush. The region-4 and region-5 pins that the flush at `p5-before`
removed (0x10335b, 0x1490b3) were replaced within the same request by new ones (0x1103bb, 0x17b014) that were
`DIRTY` 30 s later — metadata buffers of transactions that the still-running background deletion of the
phase-4 files opened after the checkpoint; the flush at `p5-after-compact`, with the deletion finished, released
0x17b014 and the probe got its three pages. 0x1103bb stayed pinned across both flushes, clean, with a reference:
one of the buffers ext4 keeps referenced for the life of the mount (§4.2). So on the 3 h mix the strict reserve's
three clean `ZONE_NORMAL` regions yield two gigantic pages while the guest is still writing metadata and three
once it is quiet, against one for the old probe at the same instant — and zero clean `ZONE_NORMAL` regions, and
therefore no second page from `ZONE_NORMAL` at any instant, for the aged controls of `08`. The `fio` memcg OOM
kills in `dmesg-issues.txt` are the capped storm's, as in every `cap` run.

## 7. What this changes in the earlier notes

* `06` §3.5 / H1, `07` §3c, `08` §3.3, `11` §3.4 / §4 / §5.4, `12` §2.4: every "1 GiB hugetlb got / asked"
  figure is the content view of §5.1; read "clean regions" (page_owner) instead — the tables of `08`, `11` and
  `12` already carry that count as "regions label / page_owner". The conclusions drawn from region counts and
  the claim trace stand; the sentence of `08` §3.3 that aging "costs the 1 GiB pages" is true for the control
  kernels (0 of 5 `ZONE_NORMAL` regions clean) and false as a statement about the probe's mechanism.
* `11` §3.4's three diagnostics were right that nothing non-movable was in regions 5 and 6, and the trace was
  right that no attempt was made; the missing piece was that `page_is_unmovable()` is stricter than any
  label-based census (a reference and the LRU bit), and that the step which repairs that (`lru_cache_disable()`)
  comes *after* the check.
* `12` §2.1's content-without-page_owner blocks are pcp lists and LRU batches: free or in-flight pages, not
  allocations; they are the reason the content view (and the old probe) over-count taint, and they do not need
  a lifetime explanation.
* `09`'s conclusion ("only not opening a region saves it") gets a second, unrelated pin on the same regions:
  ext4's permanently referenced metadata buffers are movable-labelled, unmovable in practice and placed wherever
  the page cache allocator put them at mount time; on this guest they cost one `ZONE_NORMAL` region in every
  configuration, and a gigantic-page user would have to move the root filesystem's metadata (or mount with the
  journal elsewhere) to get it back. That is a filesystem matter, not a placement one.

## 8. Limitations and next steps

* The kernel fix is checked on the debug guest after short phase-4-like loads (seven probes) and in the suite
  runs of §6 only indirectly (pass 2 emulates it from userspace; §6.3 is the one full run on the fixed kernel); a full suite run on the `probe-debug` kernel
  would confirm that the as-is pass matches the drain pass at the end of a real run.
* `suite_pilot.sh` now parses the `strict` and `nowm` tokens (`vm.steer_reserve_strict=1`, `vm.steer_reserve_wm=0`) and
  records both sysctls in `env.txt`; `11`'s strict runs had them applied by hand (note at `11` §7), and a "strict" run whose
  `env.txt` lacks `vm.steer_reserve_strict = 1` ran the escape form (§6.1).
* `probe.sh` is unchanged so that the old column stays comparable; the headline table now comes from
  `host/probe1g_table.py`. `host/summarize.py` was not touched (VMs of other sessions were running the suite).
* The `fsfreeze` of pass 3 freezes the root filesystem for a few milliseconds; the suite's background jobs at
  phase 5 (`rm -rf` of the fio files) stall for that long. It is a diagnostic, not something the metric relies on.
* The remaining class-B pins are ext4's; whether `buffer_migrate_folio_norefs()` could migrate a buffer whose
  only reference is a journal head on the checkpoint list (jbd2 could be asked to checkpoint it) is a kernel
  question outside this study.

## 9. Reproduce

```bash
cd ~/workspace1/repos/MM-specs/experiments/quick-suite
# ad hoc guest on the steer9 kernel, probe at boot and after a 60 s phase-4 mix (results/p1g-debug/README.md)
cd ~/workspace1/qemu-img && qemu-img create -q -f qcow2 -b $PWD/debian-trixie-arm64.img -F raw /raid/ziy/vmrun/probe-debug.qcow2
sg kvm -c "MEM=8G IMG=/raid/ziy/vmrun/probe-debug.qcow2 SHARE=$HOME/workspace1/repos/MM-specs/experiments/quick-suite SSH_PORT=2291 \
  ./run.sh /raid/ziy/build/linux-steer9/arch/arm64/boot/Image page_owner=on transparent_hugepage=madvise"
ssh -i host/id_vmkey -p 2291 root@localhost 'bash /mnt/host/guest/probe_1g.sh /root/out boot'
# the fixed kernel
git -C /raid/ziy/src/linux-steer worktree add -b probe-debug /raid/ziy/src/linux-probe steer-r5   # + kernels/probe-debug/0001-*.patch
make -C /raid/ziy/src/linux-probe O=/raid/ziy/build/linux-probe ARCH=arm64 -j64 Image
# full suite with the new probe (strict pilot and aged arms; the arm token "strict" is not stripped by run-arm5.sh, hence KERNEL=)
sg kvm -c 'KERNEL=/raid/ziy/build/linux-steer9/arch/arm64/boot/Image SUITE=suite_pilot.sh PORT=2292 ./host/run-arm5.sh steer9pilotcaprsv32strict 4'
python3 -I host/probe1g_table.py results 'steer9' --md
```

## 10. Addendum 2026-11-04: a full aged run on the `probe-debug` kernel — the as-is pass equals the drain pass

Run `results/probeagecaprsv32strict/run1`: the protocol of §6.5 exactly (`suite_pilot.sh`, tokens `age cap rsv32 strict`;
`env.txt`: `vm.steer_nonmovable 9`, `vm.steer_reserve 32`, `vm.steer_reserve_wm 1`, `vm.steer_reserve_strict 1`), kernel
`probe-debug` (`steer-r5` patches 1–9 plus `kernels/probe-debug/0001-*.patch`, `7.3.0-kdev-00010-g59354f28fbf8`), one of
eight guests on the host, 02:50–06:08. End state as in §6.5 and `11` §5: `nm_blocks 0 0 0 124 475` for regions 4–8,
`claim_fresh 1` (`fresh_reserve_ok 1`, `fresh_reserve_miss 0`), `mov_breach 0`, clean regions **5 / 8** (1, 2, 4, 5, 6),
clean `ZONE_NORMAL` **3 / 5**, old probe 1 / 3 at both end-of-run tags (`python3 -I host/probe1g_table.py results probeage --md`).

| tag | as is | after drain | after flush | regions 4, 5, 6 stop on |
|---|---|---|---|---|
| `p0-boot` | 3 / 3 | 3 / 3 | 3 / 3 | region 4: `test_pages_isolated` on the mount's bdev buffer page (B), as in every boot probe |
| `p5-before` | **1 / 3** | **1 / 3** | 1 / 3 | every attempt of every pass: `pfn_range_valid_contig` on a **file page, refcount 2, no `PG_lru`**, page_owner mask `0x152c4a` (`GFP_NOFS\|__GFP_MOVABLE\|__GFP_NORETRY\|…`, order 0: page-cache readahead), a different pfn at every scan, `kpageflags` empty a second later (a free buddy by then) |
| `p5-after-compact` | **1 / 3** | **1 / 3** | 1 / 3 | as is / after drain: the same live file pages (one attempt per region reached the isolation step and was stopped there by the same class); after flush: all three candidates pass the scan, isolate and migrate, then fail `test_pages_isolated` on one ext4 bdev buffer page each (B, `0x148c48`; pfns `0x11cb60`, `0x15bbb1`, `0x1a7879`) |

**Answer to the open item.** Yes: with `lru_add_drain_all()` at the top of `alloc_contig_frozen_pages()` the as-is pass
equals the drain pass at the end of a real run — the same count at both tags and the same stopping class, attempt by attempt
(twelve candidate attempts over regions 4–6 at the two tags, none differing between the two passes). What the fix removes is
visible by its absence: the *stale* half of class A (§4.1) — an anon page of an exited process held in an idle CPU's batch,
the first obstacle of every `ZONE_NORMAL` candidate in §6.2 and §6.5 on the unfixed kernel — does not appear once. What
remains is the *live* half (§6.3): the suite's background `rm -rf` of the phase-4 files and the probe's own interpreter
allocate page cache during the scan, every new folio enters the allocating CPU's `lru_add` batch for up to 31 folios, and the
free regions are where new folios come from. No drain inside the allocator can remove a page that is allocated after the
drain, and the userspace drain of pass 2 cannot either, which is why the two passes agree. The journal flush of pass 3 then
exposes class B exactly as in §6.5; in this run the deletion was still writing metadata at both tags, so the flush pass got
no second page (§6.5's unfixed run got 2 / 3 and 3 / 3 after the flush because its deletion had finished by the second
probe — a matter of when the probe fires, not of the kernel).

So the one-line fix is confirmed as a correctness improvement for the allocator (it no longer refuses a range for a page
that its own next step would have freed) and as making pass 2 of `probe_1g.sh` redundant; it does not change the headline,
which stays the clean-region count (§5.2): a clean region yields a gigantic page when the guest is quiet, and the end of a
suite run is not quiet. `summarize.py` now leads with that count (its hugetlb 1G column is the old content-view metric,
kept as the secondary number; README). TODO item ticked.
