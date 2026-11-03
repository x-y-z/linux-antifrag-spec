# 09 — Churn residue: what the ≈ 70 blocks are, why they survive, and what (if anything) removes them

Date: 2026-10-30. Answers item (3) of `08-aging-run.md` §4. Data: the six aging runs of `08`
(`results/{baseagecap,steeragecap,steerpackagecap}/run{1,2}`, snapshots `p0-boot` → `pA-aged`, the
`mm_page_alloc_extfrag` trace, the 15-min sampler) and two fresh 8 GiB / 8 vCPU v7.3 guests
(`results/residue/g1`, `g2`) in which a 15-minute copy of the phase-A churn was run and the residue
then attacked step by step, with a full `page_owner` dump after every step. New tools, all
additive: `guest/residue_probe.sh` (snapshot = `region_taint.py` + gzipped `page_owner` dump +
meminfo/slabinfo/ps; the churn; the leftover-process list), `host/residue_run.sh` (boot a guest,
optional second disk), `host/residue_steps.sh` (the removal steps over ssh), `host/residue_classify.py`
(classifies every non-movable, non-migrated `page_owner` record by site category and block,
diffs dumps, and asks which category would have to go for a block to be clean), `host/residue_table.py`
(step table), `host/residue_sixruns.py` (what the six runs' snapshots say). Outputs:
`results/residue/sixruns.md`, `results/residue/g*/classify.md`, `results/residue/g*/snap/`.

## 1. The question

After three hours of mixed churn at ≤ 75 % utilisation, every kernel in `08` ends with ≈ 70
extra pageblocks holding ≈ 2.4–2.7 k non-movable pages (≈ 10 MB), in four of the five
`ZONE_NORMAL` 1 GiB regions, and the 1 GiB hugetlb probe drops from 3/3 to 1/3. The storm that
follows does not change the region count; the churn's residue set it. So: which allocations are
the residue, why do they survive `drop_caches`, and can reclaim, shrinkers, a different drop
order, process teardown or a plausible kernel-side segregation of sites bring the region count
back toward boot? If not, placement (which region a non-movable fallback opens) is the only lever
left, and that is the proposal of `04`.

## 2. What the six aging runs' own snapshots say

The runs kept no full `page_owner` dumps (only the top-40 site list and the per-region counts per
snapshot), so site × region attribution for them is not possible; the guest experiment of §3
supplies it. What they do give (`results/residue/sixruns.md`, `host/residue_sixruns.py`):

**Per region, `p0-boot` → `pA-aged`, `ZONE_NORMAL` (regions 4–8), page_owner view:**

| run | Δ pages | Δ blocks | new blocks labelled Unmovable / Reclaimable | regions with non-movable pages |
|---|---|---|---|---|
| `baseagecap/run1` | +2440 | +69 (5:19 6:14 7:23 8:6, 4:+7) | 48 / 21 | 1 → 5 |
| `baseagecap/run2` | +2380 | +70 (5:14 6:20 7:17 8:3, 4:+16) | 46 / 24 | 1 → 5 |
| `steeragecap/run1` | +2360 | +70 (4:5 5:1 6:29 7:9, 8:+26) | — | 1 → 5 |
| `steeragecap/run2` | +2374 | +75 (4:12 5:6 6:10 7:19, 8:+28) | — | 1 → 5 |
| `steerpackagecap/run1` | +2641 | +58 (4:1 5:7 6:12 7:23, 8:+15) | — | 1 → 5 |
| `steerpackagecap/run2` | +2629 | +62 (4:8 5:10 6:6 7:23, 8:+15) | — | 1 → 5 |

The residue is the same size on every kernel (2.4–2.6 k pages, 58–75 blocks) and the same shape:
15–30 blocks per region in the regions the churn opened, two thirds of them labelled Unmovable
and one third Reclaimable, and only 7–28 of the new blocks in the boot-tainted region. The content
(kpageflags) view adds 230–320 more "tainted" blocks per run, almost all of them pcp-held free
pages (region 8 of base gains 150–170 content blocks with 3–6 page_owner blocks); §3 confirms
that compaction's pcp drain removes them.

**Standing population, not accumulation.** The 15-min sampler (`08-aging-run-tables.md`, age
series) shows the in-flight non-movable pages per newly opened region flat from the first sample
to the last (base run1, region 5: 2.1–2.8 k pages at every sample over 3 h; region 6: 1.0–1.9 k;
region 7: 2.3–3.5 k), and the residue after the final `drop_caches` is about half of that.
Three hours produce the same residue as fifteen minutes (§3.6 tests this directly).

**Sites (top-40 lists, so a site that leaves the top 40 reads as 0).** Gains consistent across all
six runs, median pages: bdev page cache allocated without `__GFP_MOVABLE` by ext4's inode-table
read-ahead (`__getblk_slow` ← `ext4_sb_breadahead_unmovable`) +863; task-related slabs and
kernel stacks (`copy_process` +622, `alloc_vmap_area` ← `copy_process` +454, SVE state buffers
`sve_alloc` +448, vmalloc page tables +267, maple-tree sheaf `mas_preallocate` +172);
`page_owner`'s own stack depot +521 (an observer cost); ext4 buffer heads (+239, +235) and their
memcg object extensions (+228); bio slabs (+198, +144). Losses are kernfs inodes and boot-time bh
slabs leaving the top 40, not necessarily freed.

**Who opened the blocks.** Of the 380–840 non-movable claims during phase A, 80–87 % were made by
`stress-ng` workers (the `--vm`, `--fork`, `--pthread` stressors: kernel stacks, task structs,
page tables, SVE state at their bursts), 5–12 % by the `bash` of the file-tree loop, the rest by
`dd`, `cat`, the compiler tools and `jbd2`. The claims are what opens a block; what stays in it is
a different question, answered below.

## 3. The guest experiment

### 3.1 Protocol

Two v7.3 guests (`page_owner=on transparent_hugepage=madvise`, as the suite), snapshot `s0-boot`,
then the phase-A mix of `guest/suite.sh` verbatim for 900 s (`residue_probe.sh churn`: anon
rounds up to 50 % of RAM alternating `MADV_HUGEPAGE`, `stress-ng --fork 2 --pthread 1`, the gcc
loop, the 20 k-file tree, the 2 GiB page-cache file with `drop_caches` every fourth pass), ending
with `pkill -x stress-ng`, removal of the tree and `sync` but — unlike the suite — no final
`drop_caches`, so that the drop variants could be measured one at a time. `g1` churned on the root
filesystem like the suite; `g2` on a separate 6 GiB ext4 on `/dev/vdb` so that it could be
unmounted. Every step below is "act, wait 3 s, snapshot"; a snapshot is `region_taint.py`, a
gzipped `page_owner` dump, meminfo/vmstat/buddyinfo/pagetypeinfo, slabinfo and the process list.
"New blocks" = pageblocks with allocated non-movable, non-migrated pages in the snapshot that had
none at `s0-boot` (`host/residue_classify.py`).

### 3.2 `g1`: the steps and what they removed

| snapshot | po non-movable pages | po blocks | new blocks (per `ZONE_NORMAL` region) | regions with po pages | content blocks in `ZONE_NORMAL` | Slab / SUnreclaim / KernelStack kB |
|---|---|---|---|---|---|---|
| `s0-boot` | 54915 | 146 | 0 | 2 of 4 | 280 | 43396 / 26960 / 2112 |
| `s1-churned` (stressors gone, tree removed, `sync`) | 57276 | 201 | 56 (4:6 5:10 6:13 7:22 8:5) | 6 of 8 | 915 | 46540 / 37044 / 2096 |
| `s2-drop1` (`echo 1`) | 55303 | 201 | 56 | 6 of 7 | 814 | 46356 / 37040 / 2096 |
| `s3-drop2` (`echo 2`) | 55157 | 200 | 55 (7:21) | 6 of 7 | 771 | 45824 / 36492 / 2096 |
| `s4-drop3` (`echo 3` = the suite's `pA-aged`) | 55142 | 200 | 55 | 6 of 7 | 754 | 45604 / 36500 / 2080 |
| `s5-idle6m` (6 min idle: idle kworkers reaped; `echo 3`) | 55079 | 200 | 55 | 6 of 7 | 666 | 45376 / 36476 / 2064 |
| `s6-killnew` (kill user processes new since boot: there were **0**; `echo 3`) | 55039 | 200 | 55 | 6 of 7 | 601 | 45220 / 36352 / 2064 |
| `s7-pressure` (anon allocation to MemAvailable − 200 MB for 40 s: global reclaim + shrinkers; `echo 3`) | 55004 | 200 | 55 | 6 of 8 | 556 | 45076 / 36312 / 2064 |
| `s8-compact` (`compact_memory`) | 54461 | 200 | 55 | 6 of 7 | 457 | 45076 / 36312 / 2064 |
| `s9-slabshrink` (`echo 1 > /sys/kernel/slab/*/shrink`: flush per-cpu partial slabs and sheaves, free empty slabs; `echo 3`) | 52731 | 200 | 55 | 6 of 7 | 365 | 36084 / 28416 / 2048 |
| `s10-fsfreeze` (`fsfreeze -f / ; -u`: jbd2 checkpoint; `echo 3`) | 52972 | 200 | 55 | 6 of 7 | 360 | 36852 / 29152 / 2080 |
| `s11-compact` | 52416 | 199 | 54 (8:4) | 6 of 7 | 359 | 36900 / 29196 / 2080 |

Fifteen minutes reproduce the aging runs: 55 new blocks over regions 5–8 (plus 6 more in the
boot region 4), 1.8 k non-movable pages in them after `echo 3`, every `ZONE_NORMAL` region
tainted. Then **ten removal steps clean one block**. Page counts do move — the steps together free
≈ 2.5 k of the 2.4 k pages the churn had added, so by page count the churn is undone — but the
pages that go are spread so that no block empties:

* `echo 1` freed 1 975 pages: 1 713 of them the unmovable-typed ext4 inode-table buffer cache
  (`__getblk_slow`, down to 2 pages) plus 160 directory-block buffers. It cleaned no block.
* `echo 2` then freed only 147 pages net: it dropped 513 pages of exec/argv-time kernel
  allocations and 141 of stack-related pages, but the inode eviction it triggers **re-read 466
  pages of inode-table blocks** into the unmovable bdev cache (dirty inodes are written back on
  eviction, which reads their table block). This is the order inside `echo 3` (page cache first,
  slab second), and it is why the suite's `pA-aged` still shows 1 750 pages of `__getblk_slow`
  buffers: they are the re-read, journal-pinned inode-table blocks, and later `echo 3`s did not
  free them (`s4`–`s7`: +32, 0, 0, 0). Doing `echo 2` before `echo 1` would avoid the re-read,
  but only for pages that pin no block of their own (below).
* idle 6 min, killing leftovers (nothing was left: the churn's processes all exit on their own)
  and global memory pressure: 62, 49 and 30 pages; no block.
* `compact_memory` (−545 pages in the page_owner view) **migrated the inode-table buffer pages
  out** (they are LRU page cache with buffers; `buffer_migrate_folio` moves them whatever their
  allocation gfp said) and drained the pcp lists, which took the content view of `ZONE_NORMAL`
  from 556 to 457 blocks and, after the slab shrink, to 359 — the content view's excess over the
  page_owner view is pcp-held free pages, as `08` assumed.
* the SLUB sysfs shrink was the largest single step, −1 718 pages (task-struct/mm/signal/files
  slabs −577, generic kmalloc −354, bio/request −312, ext4 extent/jinode −167, kernfs −163,
  jbd2 −116, SVE state −104, vma/maple −74 …; `Slab` 45 → 36 MB): the per-cpu partial lists and
  sheaves held ≈ 9 MB of slabs with no live object. It cleaned **no block** either: every new
  block kept at least one slab page with a live object in it.
* the journal checkpoint (`fsfreeze`) freed nothing (+231: its own bios); the final compaction
  moved the re-read inode-table pages again and emptied one block in region 8.

### 3.3 What the residue blocks contain

After `echo 3` (`s4-drop3`, the suite's state): 55 new `ZONE_NORMAL` blocks, 2–101 pages each
(median 30), each holding **1–14 site categories (median 7)**. One block holds a single category
(a socket-inode slab page). By category, pages in new blocks / blocks touched:

| category (allocation site) | pages in new blocks at `s4-drop3` | blocks | after all steps (`s11`) pages / blocks | what pins it |
|---|---|---|---|---|
| task_struct / mm / signal / files / cred slabs (`copy_process`) and kernel stacks | 321 | 27 | 124 / 15 | slab pages shared by dead stress-ng threads and live long-lived tasks (kworkers, sshd, shells); the 16-entry per-cpu stack cache |
| buffer_head slab (+ its memcg obj_ext) | 146 | 25 | 138 / 25 | bh of live metadata buffers (journal, superblock, group descriptors, inode tables of in-core inodes) |
| ext4 inode slab | 144 | 8 | 104 / 7 | in-core inodes of files still open or recently used (systemd, journald, the share) |
| SVE state (`sve_alloc`, kmalloc) | 136 | 12 | 80 / 8 | kmalloc slabs shared with live tasks' SVE buffers (glibc uses SVE, so every process has one) |
| bio / request / mempool slabs | 103 | 20 | 73 / 16 | mempool reserves and partially used bio slabs |
| ext4 extent-status / mballoc / jinode | 103 | 32 | 26 / 17 | extent cache of in-core inodes |
| `page_owner` stack depot (observer) | 96 | 17 | 96 / 17 | permanent; would not exist without `page_owner=on` |
| ext4 inode-table bdev cache (`__getblk_slow`, unmovable gfp) | 89 | 29 | 0 / 0 | journal-pinned until checkpoint; **movable content**, compaction moves it |
| vma / maple-tree slabs and sheaves | 82 | 26 | 45 / 20 | vmas of live processes, RCU sheaves |
| `vmap_area` slab | 82 | 35 | 79 / 34 | one `vmap_area` per live vmalloc (every kernel stack, every module/BPF area) |
| inode slabs: sockets, 9p, debugfs | 81 | 11 | 49 / 6 | live sockets (sshd), the 9p share |
| dentry slab | 61 | 23 | 38 / 16 | dentries of live paths; negative dentries go with `echo 2` |
| jbd2 journal heads / revoke | 58 | 16 | 6 / 4 | checkpoint list; `fsfreeze` releases |
| proc / nsfs inodes and dentries | 57 | 11 | 57 / 11 | `/proc/self/ns/*` stashed inodes pinned by the namespaces |
| xarray / radix-tree nodes | 56 | 11 | 52 / 10 | page-cache and idr trees of live inodes |
| vmalloc page tables (kernel PTE pages) | 53 | 17 | 53 / 17 | **permanent**: a PTE page for every 2 MB of vmalloc space ever mapped |
| other (network, workqueue, exec-time, vfs, user page tables) | 70 | — | 23 / — | |

(`host/residue_classify.py` full tables, including the per-block list, in
`results/residue/g1/classify.md`.) The allocating task is recorded by `page_owner`: 70–90 % of
the task-related pages were allocated by `stress-ng-pthre`/`stress-ng-fork` workers that no longer
exist. The pages survive because a slab page is freed only when its *last* object goes, and the
churn's bursts filled slabs with a mixture of short-lived objects (thousands of threads, 20 k
inodes and dentries a cycle) and the handful of long-lived ones that were created in the same
second (a kworker spawned for the load, an `sshd` session, journald's files, the share's inodes).
Objects do not move in SLUB, so these pages are pinned for the life of the long-lived object, and
`drop_caches`, the shrinkers, memory pressure and even the sysfs shrink (which does free every
*empty* slab) cannot touch them. The remainder — `vmap_area`s and the vmalloc PTE pages, the stack
cache, the stack depot — is permanent bookkeeping that grows once and never shrinks.

### 3.4 Would a site-level kernel rule help?

`residue_classify.py` asks, for every new block, which category would have to be absent for the
block to be clean, greedily. At `s4-drop3` **no single category cleans more than one block** (after every step,
`s11`, 8 of the 54 blocks are single-category — vmalloc bookkeeping 5, other-inode slab 1, vma/maple 1, stack depot 1 —
so one category cleans at most 5; `15` §7 said "no single category cleans a block", corrected 2026-11-03); the
remaining 54 blocks each need 2–7 categories removed at once (`{task slabs, vma slabs}`,
`{bh, dentry, ext4 inode, ext4 extent, jbd2, proc}`, …). This is the geometry of the fallback:
a non-movable claim takes a whole 2 MB block and the block then serves *every* non-movable request
from *every* site on *every* CPU until the typed pool is refilled, so each block ends up with
a cross-section of the whole kernel's slab traffic. A rule such as "allocate buffer heads and
kernfs/proc inodes from the reclaimable pool" would change the label of a few blocks, not their
number: the Reclaimable-labelled new blocks already hold the reclaimable sites and are just as
pinned (ext4 inode slabs of live inodes, live bh). Segregating sites cannot bring back a region.

What would is **not opening the region**: all 55 blocks sit in regions 5–8 because the claims
that opened them (80–87 % by the stress-ng bursts, §2) took whatever order-10 buddy was first on
the Movable list. Their contents, 1.1–1.8 k pages after the drops, would fit in 3–4 blocks if
packed, or ≈ 8 at the 50 % fill the typed pools run at — i.e. in the boot region, which had 360
free blocks. That is the proposal's placement rule (`04` §3.2) with an exact oracle, the fix
`08` §3.2 asks for; the residue's composition says the rule has to be per region, not per site.

### 3.5 `g2`: unmounting the churned filesystem

`g2` ran the same 900 s churn with the tree, the compile loop and the page-cache file on a freshly
made ext4 on `/dev/vdb` mounted at `/mnt/churn` (the anon and fork/pthread stressors touch no
filesystem), so that the churned filesystem could be unmounted — the one teardown the suite cannot do
on its root filesystem, and the one that releases every ext4 object at once (inodes, dentries,
buffer heads, the journal's pinned buffers, the buddy cache):

| snapshot | po non-movable pages | po blocks | new blocks (per `ZONE_NORMAL` region) | regions with po pages | content blocks `ZONE_NORMAL` |
|---|---|---|---|---|---|
| `s0-boot` (vdb mounted) | 55883 | 146 | 0 | 2 of 4 | 279 |
| `s1-churned` | 57893 | 217 | 72 (4:8 5:18 6:21 7:19 8:6) | 6 of 8 | 915 |
| `s2-drop3` | 56864 | 216 | 71 (6:20) | 6 of 7 | 850 |
| `s3-umount /mnt/churn` | 55244 | 216 | 71 | 6 of 7 | 803 |
| `s4-drop3b` | 55223 | 215 | 70 (4:7) | 6 of 7 | 784 |
| `s5-remount` (+ `echo 3`) | 55685 | 215 | 70 | 6 of 7 | 729 |
| `s6-compact` | 55058 | 215 | 70 | 6 of 7 | 562 |

The unmount freed 1 623 pages — 1 198 pages of unmovable-typed inode-table buffers and 370 of
directory blocks that `echo 3` had *not* freed (journal-pinned until the unmount's checkpoint),
plus 27 pages of buffer heads — and cleaned **no block**; the `echo 3` after it cleaned one (in
the boot region). The remount re-read 384 pages of directory blocks and 96 of buddy cache into
the Unmovable pool, compaction moved them again. With the whole churned filesystem gone, the 70
blocks still hold 2–104 pages each (median 23): task slabs (335 pages, 30 blocks), buffer heads
of the *root* filesystem (130 / 36), SVE state (120 / 11), ext4 extent/jinode slabs (120 / 46),
bio (93 / 13), stack depot (92 / 16), socket/9p inode slabs (91 / 20), dentries (88 / 36),
vma/maple (70 / 30), jbd2 (62 / 23), `vmap_area` (60 / 27), vmalloc PTE pages (54 / 20) … — the
same picture as `g1`. The filesystem side of the churn is the one part that *can* be torn down
completely from userspace, and tearing it down recovers no region.

### 3.6 A second churn does not add blocks

After the eleven steps `g1` was churned again for 300 s with the same mix, then `echo 3`, then
the SLUB shrink and a compaction:

| snapshot | po non-movable pages | po blocks | new blocks since boot (per region) | content blocks `ZONE_NORMAL` |
|---|---|---|---|---|
| `s11-compact` (end of §3.2) | 52416 | 199 | 54 (4:6 5:10 6:13 7:21 8:4) | 359 |
| `s12-churn2` (300 s churn, no drop) | 56902 | 214 | 69 (4:8 5:17 6:14 7:24 8:6) | 1386 |
| `s13-drop3b` | 55062 | 210 | 65 | 880 |
| `s14-shrink-compact` | 52223 | 209 | 64 (4:7 5:16 6:12 7:24 8:5) | 583 |

Of the 64 blocks, 53 are the blocks of the first churn (one was emptied by the second cycle) and
11 are brand new; the second churn's 15 transient blocks were given back by the drops. The second
churn therefore mostly *reused* the first one's residue blocks: they sit on the Unmovable and
Reclaimable free lists with ≈ 480 free pages each, and the typed pools are refilled by a claim only
when they run dry at a burst peak. That is the standing population of §2 with a slow drift — 55
blocks after 15 min, 64 after 20, 58–75 after 3 h in the six aging runs — and the region count
does not move at all, because the first second of the first churn already opened every region.

## 4. Reading

1. **The residue is slab internal fragmentation plus permanent vmalloc bookkeeping, not page
   cache.** Of the ≈ 1.8 k pages per 55 blocks after `drop_caches`, the only page-cache part
   (ext4's unmovable-gfp inode-table read-ahead, ≈ 90 pages in 29 blocks) is journal-pinned and
   *movable in content*: compaction moves it. Everything else is slab pages pinned by a live
   object or vmalloc/stack-depot bookkeeping that never shrinks.
2. **Nothing short of a kernel change recovers a region.** `echo 1/2/3`, drop order, waiting out
   the idle-worker timeout, killing processes, global reclaim with shrinkers, journal checkpoint,
   SLUB shrink and compaction together removed 2.5 k pages and 1 block of 55. The region count
   stayed 7 of 8 (content) / 6 of 8 (page_owner) throughout, as in every aged run of `08`.
3. **Site segregation would not help either; placement would.** Each residue block is a
   cross-section of 5–14 sites; the only common factor is the region the claim landed in.
   Steering every non-movable claim of the churn into the boot region (exact oracle, `08` §3.2)
   would have left the 1 GiB capability at boot level. Alternatively (or additionally), a kernel
   that keeps the typed pools from running dry during bursts — a larger `MIGRATE_UNMOVABLE`
   reserve refilled from one region — attacks the same point: the claim, not the content.
4. **The content view and the observer.** Half of the content-view block count after churn is
   pcp-held free pages; compaction or any pcp drain removes them and the page_owner view is the one
   to use for residue. `page_owner` itself adds ≈ 100 pages in 17 of the 55 blocks (its stack
   depot grows with every new stack); no block is *only* stack depot, so the block and region
   counts stand, but the per-block page counts are inflated by ≈ 5 %.
5. **For the spec.** H5 (residue = what survives) holds at object granularity: the kernel's unit
   of survival is the slab page, and a block's lifetime is the maximum over its ≈ 500 pages of the
   maximum over each page's objects. `BinModel` treats a block as free once its allocations are
   freed; a faithful model needs a "pinned until an unrelated long-lived object dies" step, or
   must assume that every claimed block is permanent (the conservative reading, under which the
   bound of `04` is exactly the number of claims into distinct regions).

## 5. Limitations

* One churn on each of two guests, 15 min each; the six 3 h runs give the same block and
  page counts, and §3.6 shows the population is standing, so a longer churn would not change the
  classification. The category regexes are hand-written over `page_owner` stacks (first match
  wins); the per-site table has ± 10 % slack where a stack fits two categories (buffer heads
  allocated from `__getblk_slow`, `alloc_inode` reached through nsfs), the block and region counts
  do not depend on it.
* The experiment ran with `page_owner=on` like the suite; the stack depot is 5 % of the residue
  pages and the stacks' own slab/vmalloc traffic is not separable.
* Deleting a category from the mixed layout (§3.4) is not the experiment of allocating that category apart from
  the start; the segregation question was answered only in the first form, and the categories are the page's
  allocation site, not the identity of the object that keeps the slab page alive (added 2026-11-03).
* `g1`'s steps ran in one order; `echo 2` was always after `echo 1`. The re-read of inode-table
  blocks by inode eviction was seen once (466 pages), but the suite's identical `__getblk_slow`
  count after `pA-aged` in all six runs (1 748–1 760 pages) makes it systematic.
* The kill step had nothing to kill: the suite's churn leaves no user process behind, so "process
  teardown" was tested only through the natural exit of ≈ 200 k processes during the churn.

## 6. Reproduce

```bash
cd ~/workspace1/repos/MM-specs/experiments/quick-suite
python3 -I host/residue_sixruns.py results baseagecap steeragecap steerpackagecap > results/residue/sixruns.md
sg kvm -c './host/residue_run.sh g1 2260' &                 # root-fs churn guest (DISK2=6G ... g2 2261 for the umount guest)
S="ssh -i host/id_vmkey -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -p 2260 root@localhost"
$S 'bash /mnt/host/guest/residue_probe.sh snap /mnt/host/results/residue/g1 s0-boot'
$S 'nohup setsid bash /mnt/host/guest/residue_probe.sh churn /mnt/host/results/residue/g1 900 /var/tmp/fragwork > /mnt/host/results/residue/g1/churn.log 2>&1 < /dev/null &'
./host/residue_steps.sh g1 2260 root; ./host/residue_steps.sh g1 2260 root2      # g2: mkfs/mount /dev/vdb on /mnt/churn, churn there, mode disk2
python3 -I host/residue_table.py results/residue/g1
python3 -I host/residue_classify.py results/residue/g1/snap/s0-boot.po.dump.gz results/residue/g1/snap/s{1,2,...}.po.dump.gz > results/residue/g1/classify.md
```
