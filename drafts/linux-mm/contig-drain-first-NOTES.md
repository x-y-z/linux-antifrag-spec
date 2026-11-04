# Notes on `0001-mm-page_alloc-drain-LRU-batches-before-scanning-for-.patch`

Status: **draft, not sent, not signed.** The patch has **no `Signed-off-by:`**. Zi adds their own before
sending (`git commit --amend -s` on the branch, or by hand in the exported file). `checkpatch.pl --strict`
reports exactly one error, "Missing Signed-off-by", and nothing else. A copy with a Signed-off-by added
passes with 0 errors, 0 warnings, 0 checks.

* Branch `contig-drain-first` of `~/workspace1/repos/linux`, worktree `/raid/ziy/src/linux-contig`, one commit
  `16925605911944f2ade44549af2e424d9419492f` on `v7.3` (`c03c1a14507d`), `mm/page_alloc.c` +11 lines.
* Build: `KSRC=/raid/ziy/src/linux-contig KBUILD=/raid/ziy/build/linux-contig ~/workspace1/qemu-img/build-kernel.sh`,
  clean (no warnings), Image `7.3.0-kdev-00001-g169256059119`.
* `scripts/get_maintainer.pl`: Andrew Morton, Vlastimil Babka, Suren Baghdasaryan, Michal Hocko, Brendan Jackman,
  Johannes Weiner, Zi Yan, linux-mm, linux-kernel. Probably also worth Cc'ing David Hildenbrand and Oscar Salvador
  (page isolation / memory hotplug) and Kefeng Wang (author of 9a8e0c31b312).

## Placement: top of `alloc_contig_frozen_pages()` (kept from `probe-debug`)

The request has three gates, in order:

1. the scan, `pfn_range_valid_contig()` → `page_is_unmovable()`, under `zone->lock`, in
   `alloc_contig_frozen_pages()`;
2. isolation, `start_isolate_page_range()` → `set_migratetype_isolate()` → `has_unmovable_pages()` →
   the same `page_is_unmovable()`, in `alloc_contig_frozen_range()`;
3. migration, `__alloc_contig_migrate_range()`, which calls `lru_cache_disable()` (a forced
   `__lru_add_drain_all(true)`) before `isolate_migratepages_range()`, then `test_pages_isolated()`.

A batched folio (refcount > 0, no `PG_lru`) is refused at gate 1. The existing drain sits at gate 3,
and placing a drain "just before the first `test_pages_isolated()`/`isolate_migratepages_range()` pass"
puts it there too. That is where it already is, two gates too late. Only a drain before gate 1
helps, and a drain before gate 1 also covers gate 2 for the range chosen. A drain at gate 2 alone
(before `start_isolate_page_range()` in `alloc_contig_frozen_range()`) would help direct
`alloc_contig_range()` callers (CMA, virtio-mem), but not `alloc_contig_pages()`/hugetlb, whose
ranges never get past gate 1. Precedent: `offline_pages()` already calls `lru_cache_disable()`
*before* `start_isolate_page_range()` (`mm/memory_hotplug.c:2019`).

**The cheaper form (drain only when the first refusal is a class-A page) is not justified:**

* `page_is_unmovable()` cannot tell a batched folio from a page table, a kernel stack or a driver page
  (all are refcount > 0, not LRU, no movable_ops). A "drain on refusal" fallback would therefore fire
  on almost every refused range of a fragmented zone, and it would add a second scan, under the zone lock, of a
  zone whose scan is already the expensive part of a 1 GiB request (Kefeng Wang's 9a8e0c31b312 profile:
  87 % of `alloc_contig_frozen_pages()` in the scan before his optimisation).
* `lru_add_drain_all()` is already conditional. It queues work only on CPUs whose batches are non-empty
  (`cpu_needs_drain()`), and it returns early if another drain generation started meanwhile. With
  nothing batched the cost is a local drain, a mutex and one pass over the online CPUs.
* No new context restriction: every caller (hugetlb gigantic, kfence late init, debug_vm_pgtable,
  powernv memtrace, TDX PAMT) already sleeps on this path through `lru_cache_disable()` (the same mutex,
  plus `synchronize_rcu_expedited()`) as soon as any range passes the scan.

## History checked

* `git log -S lru_add_drain_all -- mm/page_alloc.c`: `cef4c7d29d77` (Minchan Kim, 2021) removed a
  *post*-migration `lru_add_drain_all()` from `alloc_contig_range()` as pointless. `d479960e44f2` /
  `361a2a229fa3` replaced `migrate_prep()` with `lru_cache_disable()` inside `__alloc_contig_migrate_range()`.
  No earlier attempt to drain before the scan or the isolation was found.
* `9a8e0c31b312` ("mm: page_alloc: optimize pfn_range_valid_contig()", v7.0-rc1, Reviewed-by: Zi Yan)
  switched the scan from `PageReserved()` to `page_is_unmovable()`, which moved the refusal of batched
  folios from gate 2 to gate 1. It did not create the refusal: before it, `has_unmovable_pages()` at gate 2
  refused the same pages, still before `lru_cache_disable()` (checked in `c83109e95c9d^:mm/page_isolation.c`).
  So there is **no `Fixes:` tag**, and the commit message says why. Zi should confirm that judgement.

## Correction to `findings/13` §4.1 (not edited; another session's note)

`findings/13` §4.1 says every batch except `lru_add` clears `PG_lru` when the folio is added. In v7.3
`mm/folio.c` that is not so. `__folio_batch_add_and_move()` only takes a reference, and `folio_batch_move_lru()`
clears `PG_lru` at *drain* time (line 171). Line 313 is the `!CONFIG_SMP` `folio_activate()`. So on SMP only
`lru_add` batches hold folios without `PG_lru`. Activate/deactivate/move-tail batches hold LRU folios
with an extra reference, which `page_is_unmovable()` accepts. The observed refusing pages, anon with
refcount 1, no `PG_lru`, last reference held by the batch, are `lru_add` batch folios. The commit message
says `lru_add` only.

## Evidence cited in the commit message

* `findings/13` §4.1: "Over the 14 probes of the debug guest the refusing page was always of this shape".
  These are tags `boot`, `boot2`, `boot3`, `p4a`–`p4d`, `e0`–`e2` in `experiments/quick-suite/results/p1g-debug/probe/`,
  on the steer9 kernel (v7.3 + steering patches 1–9), which is why the message says "a v7.3-based tree carrying an
  unrelated page placement series".
* `findings/13` §5.2: "zero class-A refusals in seven probes after phase-4-like load (`f0`–`g1`), and the as-is pass
  equals the drain pass in every one of them", on `probe-debug` (steer-r5 + the same hunk). **Check:** the result
  directory has six tags, `f0`–`f4` and `g1`. The "7" is `findings/13`'s count, and it is copied as written.
* **New run, this session (2026-11-04)**, plain v7.3 + this patch (Image built from the working tree before the
  commit, `uname -r` `7.3.0-kdev-dirty`; the diff is the committed one), one 8 GiB / 8 vCPU guest, `page_owner=on`,
  `guest/probe_1g.sh`. Results in `experiments/quick-suite/results/p1g-contig/`:
  * `boot` (idle, 1 min after boot): **3 / 3 as is, 3 / 3 after drain, 3 / 3 after flush**. One scan refusal, a slab
    page at the first pfn of region 4.
  * `p4` (after a 60 s copy of suite phase 4: fio randread of 2048 × 64 KiB files in a 3 GiB memcg plus
    `stress-ng --vm 2` at 90 % of the limit, then `rm -rf` of the files, `sync`, 10 s idle): **2 / 3 as is, 2 / 3 after
    drain, 2 / 3 after flush**. Every refusal is at the scan, and none is class A: slab compound pages (regions 4, 7),
    `PageReserved` (regions 1, 3, 8), and in region 6 an order-0 `GFP_KERNEL` page from `__rb_allocate_pages`. That
    last one is the ring buffer of the probe's own trace instance (`instances/p1g`), allocated by the probe itself
    (an artefact of the instrument, worth knowing for anyone rerunning it).
  This is what the task asked for, "as-is pass equals the drain pass" at boot and after churn, and the commit
  message cites it. It is one run. The full-suite run on a drain kernel (`findings/13` §8 item 1) remains pending.

## Not in the patch, possible follow-ups

* The same drain-before-isolation for direct `alloc_contig_range()` callers (CMA's `cma_alloc()` retries over other
  ranges on `-EBUSY`; virtio-mem). It needs its own justification and numbers. Mentioned in the commit message as
  "left alone here".
* Live refills (class A "live", `findings/13` §6.3): a `lru_cache_disable()` held across the scan would stop
  new folios from being batched during it, but at the cost of a `synchronize_rcu_expedited()` per request. Not proposed.
* Class B (jbd2-pinned ext4 metadata buffers) is a filesystem matter, `findings/13` §4.2 / §8.
