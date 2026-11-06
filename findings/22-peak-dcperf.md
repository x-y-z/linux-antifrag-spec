# 22 — `peak` under datacenter-like workloads: what the bound promises per machine size

Date: 2026-11-06. Kernel: v7.3 (`base`, `/raid/ziy/build/linux`), optional production form `steer10` (patches 1–12,
`vm.steer_nonmovable=65545 vm.steer_reserve=32 vm.steer_wm_blocks=32`, strict refusal, arm tokens `rsv32wmstrict`).
Guests: arm64 QEMU/KVM, 8 GiB / 8 vCPU (1 GiB regions 1–8), `page_owner=on`, `transparent_hugepage=madvise`.
Scripts: `experiments/quick-suite/guest/{suite_peak.sh,peak_census.py,peak_sampler.py,peak_app.py}`,
`host/{run-arm-peak.sh,peak_table.py,peak_extrap.py}`. Results: `experiments/quick-suite/results/basepeak{web,kv,build,mix}/run1/`
(and `steer10peak…rsv32wmstrict/run1/` where run). Tables: `22-peak-dcperf-tables.md`. TODO item: "Quantify `peak` under
DCPerf-like workloads" (04 §8 item 4, 15 §8).

**The goal of the series is a formalized, specified and bounded anti-fragmentation mechanism for the page allocator**
(`AGENTS.md`); the 1 GiB region is the unit of measurement, not the feature. The bound (15 §3) is

> tainted regions ≤ boot + ⌈peak / K⌉ (`BinModel.taint_bound`, exact placement, no movable content in tainted regions),
> tainted regions ≤ boot + ⌈peak / r⌉ (+ misses + breaches, both 0 in the strict kernel: `Combined.taint_bound_general`,
> `Refinement.ktrace_strict_exact`) with r the per-region reserve of whole free pageblocks (`vm.steer_reserve`, 32 in the production form).

Every term except `peak` is either a constant of the machine (boot taint, K = 512 whole pageblocks per 1 GiB region) or a
kernel-enforced counter (misses, breaches). `peak` — the peak live non-movable volume over the run — is the one parameter the
workload supplies. Until now it was known for one artificial storm (07: 3.7 GiB of reclaimable slab, 15 §3). This finding
measures it under four datacenter-like workloads, says what the bound then promises on this guest and, under stated scaling
assumptions, on 256 GiB and 765 GiB nodes, and puts that next to Rik van Riel's observation that motivated GigaBlocks: 0 of
754 ranges free after 53 days with the median range 13 % non-movable (`research/linux-mm-patchsets.md` B.3.1).

Lineage: the measurement instrument is the page_owner census of 08/11 (gfp type travels with the folio, migrated records
excluded — the same rule as `region_taint.py`); the workloads follow `research/workloads.md` §1 (DCPerf's TaoBench,
DjangoBench and Mediawiki stand-ins) and §4; the "build and filesystem work" of Rik's node has no DCPerf analogue and gets a
kernel-build arm; the suite's own aged production mix (14, 18) is the reference. What this study adds is the number itself
and the reading of the bound at scale — including where the production reserve r = 32 is too small for the bound to say
anything, and what r would have to be.

## 0. Summary

- **`peak` measured** (page_owner census, excl. the observer, 8 GiB / 8 vCPU, 70 min of load, steady state reached in
  every arm): web tier **92,873 pages = 363 MB = 4.6 % of RAM**; key-value store **25,705 = 100 MB = 1.3 %**; build host
  **183,845 = 718 MB = 9.1 %**; the suite's production mix **31,593 = 123 MB = 1.6 %**. The peak is within 4–12 % of
  the steady level; the 10 s sampler saw no spike the 120 s census missed except in the mix (fork bursts: ≈ 2 %).
- **Composition**: what differs between a 1.3 % and a 9 % workload is reclaimable cache — dentries, inodes, buffer
  heads, extent-status entries and ext4 metadata buffers allocated non-movable by `__getblk_slow` (a class
  `/proc/meminfo` files under `Buffers`). Reclaimable share of the peak: build 87 %, web 58 %, mix 25 %, kv 23 %. The
  irreducible remainder (boot tables, sockets and other unreclaimable slab, page tables, stacks) is 1.0–1.9 % of RAM in
  every arm. A reclaim-before-claim rule works on the share, not on the remainder.
- **The bound on this guest**: ⌈peak/K⌉ = 1 for every arm — boot + 1 = 3 of 8 regions under exact placement, where the
  `base` kernel tainted 8 of 8 (web, build), 6 of 8 (mix), 2 of 8 (kv) with the same content. ⌈peak/r⌉ with the
  production reserve r = 32 blocks: kv and mix 4 of 8, web 8 of 8, build 14 — vacuous. The volume term is never the
  problem; placement and the reserve's size are.
- **At scale** (256 GiB / 64 cpu and 765 GiB / 128 cpu, classes scaled by stated rules, §6): if the caches follow the
  working set, every arm is < 0.7 % of RAM and both readings hold with room (≤ 8 tainted by K, ≤ 68 by r = 32 on 765
  regions). If the caches grow with RAM — the 53-day build host — the build arm reaches 8 % and Rik van Riel's node 13 %:
  the K bound still leaves **701 and 661 of 765 regions 1 GiB-capable**, the **r = 32 bound is vacuous** (978 and 1,607 >
  765). The reserve that keeps ⅛ of the node capable under full movable pressure is **r* ≈ 77 blocks = 154 MiB = 15 % of a
  region**, at either node size, because `peak` and the region count both scale with RAM: the reserve should be a
  fraction of the region, not a constant 32 blocks (the same conclusion as 19's for the kcompactd watermark).
- **Against Rik's 0 of 754**: his 13.1 % is 101 regions' worth of content spread over all 754 — placement, as he said;
  the same spread at guest scale is the base kernel's 8 of 8 for 1 region's worth here. Exact placement bounds his node
  at 104 tainted; 87 % of a build host's volume is reclaimable; what the loopback stand-ins cannot show is the
  networking share of his 13 % (Contiguitas: > 73 % of unmovable allocations on Meta's fleet).
- **32 GiB point**: the build arm on a 32 GiB guest peaks at 259,996 pages (1,016 MB, 3.2 % of RAM) — ×1.41 for ×4 RAM,
  peak ∝ RAM^0.25: the reclaimable slab follows the working set (×1.14), only the ext4 metadata buffer cache fills memory
  and only up to the file system's metadata (×2.7, then flat). The 8 % / 13 % levels of the ram-filling scenario are
  accumulation over weeks and cores, not a per-RAM property of a build; at 32 GiB the r = 32 bound is already
  non-vacuous for the build arm (19 of 31 tainted, 12 capable; `base` tainted 11 of 31).
- **Production form** (`steer10`, r = 32, strict, watermark) under the web and build arms (§8): web — 0 regions opened
  in 70 min, non-movable content in the 2 boot regions only (`base`: 8 of 8), the K reading realized, at the cost of 15.5 M
  strict refusals and 2.2 M directly reclaimed pages; build — 4 regions opened (3 below the reserve, `fresh_reserve_miss`:
  the miss term of the bound, first time non-zero in a strict run), 6 of 8 tainted, bound vacuous as predicted.

## 1. Measurement: what "live non-movable pages" means here

**Primary instrument — page_owner census** (`peak_census.py`, every 120 s, streamed from `/sys/kernel/debug/page_owner`
in 40–60 s on a loaded 8 GiB guest). One record per allocated folio head; a record counts `1 << order` pages. A page is
*non-movable* when its gfp migratetype is `Unmovable`, `Reclaimable` or `HighAtomic` and the record is not marked
"Page has been migrated" (a migrated folio was movable). This is the kernel's own classification of the allocation — exactly
what `__rmqueue_fallback` and the steer kernel's placement see — not the pageblock label, so a 4 KiB non-movable page in a
`Movable` block counts once, and a `Unmovable` block with no live non-movable page counts zero. Each record is classed by
its stack (first match in order): `page_owner-observer` (the stack depot and page_ext of page_owner itself: ≈ 37 k pages,
present only because the instrument is on — every "excl." figure removes it), `boot-static` (large system hashes, mempools,
BTF, ftrace, cma, initcalls), `slab` → `slab-reclaimable` / `slab-unreclaimable` by type, `pagetable-kernel`, `pagetable`
(user page tables, including the pte table a THP fault deposits), `kernel-stack`, `percpu`, `net-pagefrag` (skb data, page
frags, page pool, virtio-net), `pipe`, `bdev-cache` (block-device page cache allocated without `__GFP_MOVABLE` by
`__getblk_slow`: ext4 metadata buffers), `vmalloc`, `hugetlb-cma-contig`, `filemap-unmovable` (file/shmem folios allocated
without the movable flag), else `other`. Per census the script also records the non-movable pages per 1 GiB region, the
number of 2 MiB blocks that hold at least one such page, and the top 30 sites.

**Cross-check — the kernel's own accounting** (`peak_sampler.py`, every 10 s): `/proc/meminfo` Slab, SReclaimable,
SUnreclaim, KernelStack, PageTables, SecPageTables, Percpu, VmallocUsed; the `/proc/vmstat` slab, page-table and stack
counters, reclaim and compaction counters; `/proc/net/sockstat`; dentry and inode counts; `/proc/pagetypeinfo` block labels;
the steer debugfs counters where present. The "kernel sum" compared with the census is
Slab + PageTables + SecPageTables + KernelStack + Percpu + max(0, VmallocUsed − KernelStack), in pages.

**Where the two differ, by construction.** The census counts pages the kernel's accounting does not: `boot-static`, the
observer, `net-pagefrag` (page frags are not in any meminfo line), `pipe`, `bdev-cache` (meminfo files it under
`Buffers`/`Cached` — movable-looking, allocated non-movable), unmovable file pages, and the slab *pages* behind partially
used slabs (meminfo counts the same pages, so slab agrees to within the per-cpu slab partials). The accounting counts things
the census cannot see as non-movable: vmalloc'd pages are in the census under `vmalloc` / `kernel-stack` by their allocation
site, but `VmallocUsed` also counts address space with no page. The tables report both and the difference per run.

**Steady vs peak.** *Peak* is the maximum census value over the run (excl. observer). *Steady* is the median of the load
censuses in the second half of the load window. The 10 s sampler gives the time series between censuses; the census
cadence is what bounds the resolution of the peak (a spike shorter than ~2 min between two censuses is seen only by the
sampler's kernel sum, and the tables say whether the sampler's maximum exceeds the census peak).

**The theorem's `peak` also contains the start state** (`Refinement.ktrace_start_le_peak`, 15 §3): the boot census is part of
every peak reported here, so no separate boot term is added when the bound is evaluated — only the boot *taint* (regions
tainted at boot, 2–3 on this guest depending on where the DMA zone content lands) is added, as the theorem says.

## 2. Workloads and what each stands in for

All four run 70 min of load (`PEAK_T=4200`) on the `base` kernel after a fresh boot, then stop, idle 5 min with censuses,
then `drop_caches` with a final census; loaders and servers run on the loopback of the same guest (DCPerf's standalone
mode). Installed from Debian trixie arm64 (`research/workloads.md` §4b: the closest installable tools):

| arm | stands in for | what runs | why it is the stand-in |
|---|---|---|---|
| `peakweb` | DCPerf **DjangoBench** (uWSGI workers behind nginx + memcached) and **Mediawiki** (HHVM + nginx): the web-serving tier | nginx (8 workers, open-file cache, access log rotated every 5 min) serving 50 k small files in 100 directories; 8 Python application processes of 320 MB anon each behind nginx, each request touching its heap and a memcached get/set; memcached 1 GiB; `wrk` with 256 keep-alive connections on static files, 128 connections with `Connection: close` (socket churn, TIME_WAIT), 192 connections on the application path; the application tier is restarted every 15 min ("deploy") | many processes and threads, thousands of sockets, small files, log rotation — the slab / socket / page-table mix of a web tier; the loaders are Python and nginx rather than Cinder/uWSGI or HHVM, which changes the user-side anon (movable), not the kernel-side classes measured here |
| `peakkv` | DCPerf **TaoBench** (memcached fork under TLS load from memtier) | memcached with half of RAM (`-m 3953`, 8 threads, 8192 connections, 4 MB items), `memcaslap` (libmemcached) 8 threads × 48 connections, 20–60 B keys and 64–4096 B values, 10 % sets, plus a second `memcaslap` of 4 × 256 connections for many-connection pressure; `memcstat` every minute | large anon (movable) plus the kernel side of ~2.8 k TCP connections: socket buffers, skb page frags, TIME_WAIT. `memtier_benchmark` is not in trixie; `memcaslap` is the libmemcached loader. TLS is missing (memcached has `-Z`, the loader has none): TLS adds per-connection OpenSSL buffers on the *user* side and changes nothing in the kernel's non-movable classes, so the peak measured here is a lower bound for TaoBench's socket count, not its class mix |
| `peakbuild` | no DCPerf analogue; Rik van Riel's "53 days of build and filesystem work" (B.3.1) | `make -j8 defconfig Image modules` of v7.3 in 25-min boxes (tree re-extracted each time), a parallel source-tree churn (extract the 90 k-file tree, `stat` and `cat` it, remove it), a `gcc` hello-world loop | dentries, inodes, buffer heads, extent-status entries, page tables of short-lived compiler processes, ext4 metadata buffers: the reclaimable-slab-heavy profile of a build host |
| `peakmix` | the suite's own aged production mix (phase A of `suite_wm.sh`, 14/18) — the reference every earlier finding was measured against | anon rounds at 25–50 % of RAM, `stress-ng --fork --pthread`, compile loop, a 20 k-file tree churned, a quarter-RAM page-cache file with `drop_caches` every fourth pass | puts the earlier findings' `peak` on the same scale as the datacenter-like arms |

Not covered (and why): FeedSim (FBThrift/Folly: not installable), SparkBench (needs 64 GB and nvme-tcp), VideoTranscode
(weak non-movable footprint by construction, `workloads.md` §1). TLS as said. A 32 GiB guest was allowed for one workload if 8
GiB were unrepresentative; §6 says what was done about scaling instead.

## 3. Results on the 8 GiB guest

Tables `22-peak-dcperf-tables.md` §1 (per run), §5 (census series), §6 (per-region). All figures are pages of 4 KiB
*excluding* the page_owner observer (≈ 37 k pages that exist only because the instrument is on); the "all" column of the
tables has the raw count. The guest has 2,024,352 pages (7,907 MB) of RAM.

| arm | boot | steady (median, 2nd half of load) | **peak** | peak / RAM | peak MB | when | after load stopped (idle) | after `drop_caches` | sampler's max kernel sum |
|---|---|---|---|---|---|---|---|---|---|
| `peakweb` (DjangoBench / Mediawiki stand-in) | 17,885 | 88,767 | **92,873** | **4.59 %** | 363 | load n=23, 65 min | 31,996 | 24,729 | 86,340 |
| `peakkv` (TaoBench stand-in) | 17,976 | 25,507 | **25,705** | **1.27 %** | 100 | load n=17, 46 min | 21,127 | 18,016 | 19,761 |
| `peakbuild` (Rik's build host) | 17,851 | 164,211 | **183,845** | **9.08 %** | 718 | load n=12, 30 min | 84,810 | 22,114 | 151,858 |
| `peakmix` (suite production mix, reference) | 17,979 | 29,969 | **31,593** | **1.56 %** | 123 | load n=22, 48 min | 21,282 | 18,711 | 31,828 |

**Steady state is reached in every arm**, and the peak is within 4–12 % of the steady level — the arms have no ramp that
the 70 min window cuts off. Web reaches its level after the first deploy cycle (15 min) and then oscillates ± 10 % with the
5-min access-log rotation (reclaimable slab 60–78 k as nginx reopens 50 k files' dentries); its peak is the last rotation
before the end. KV is flat from the second census on (memcached's slab is user memory; the kernel side is ≈ 2.8 k TCP
connections' socket buffers and page tables for 4 GiB of anon). Build saturates at the end of the first `make` box (30 min)
when the tree, its 275 k dentries and 249 k inodes and the ext4 metadata of 1,280 objects are all live; the next boxes
re-extract the tree and return to the same level, so the peak is the first box's. The production mix is the smallest of
the three "real" arms because its anon rounds are THP-backed (`madvise`: 1 pte page deposited per 2 MiB) and its file tree is
20 k files.

**The sampler saw no spike the census missed** in web, kv and build: the maximum of the 10 s kernel sum over each run lies
within 4 % of the kernel sum at the census peak (web 86,340 vs 85,493; kv 19,761 vs 19,703; build 151,858 vs 146,136).
The mix is the exception: its stress-ng fork phases raise page tables and kernel stacks for tens of seconds, and the
sampler's maximum kernel sum (31,828) is 45 % above the kernel sum at the census peak (21,911). Taking the sampler's
maximum plus the classes the kernel does not count (boot-static, bdev, net: ≈ 8 k pages) the mix's true peak is ≈ 40 k
pages (2 % of RAM) rather than 31.6 k; the bound's value (§5) does not change.

**What the base kernel did with that volume** (tables §6: non-movable pages per 1 GiB region at each census). Web's 182
whole blocks of non-movable content were spread over 7 of 8 regions from the first census and 8 of 8 at the peak; build's
360 blocks over all 8 regions from the first census; the mix's 62 blocks over 6 of 8; only the kv arm, whose kernel-side
footprint barely grows after boot, stayed in the boot regions (2 of 8). In 2 MiB blocks the spread is 1.5–1.6× the
volume (web 376 blocks hold 182 blocks' worth of pages; build 630 for 360; kv 192 for 51; mix 209 for 62). This is Rik's
observation at guest scale — *"the problem is placement, not the amount of non-movable memory"* (B.3.1): 1.3–9 % of RAM
taints 6–8 of 8 regions on the stock allocator.

## 4. Composition and the reclaimable share

Tables §2 (per class at boot, steady and peak; top 15 sites). The peak's classes, in pages:

| class | web | kv | build | mix | scales with (§6) |
|---|---|---|---|---|---|
| slab-reclaimable (dentries, inodes, buffer heads, extent status, xarray nodes) | 53,465 (58 %) | 4,469 (17 %) | 126,882 (69 %) | 6,441 (20 %) | working set of files; RAM when caches are never reclaimed |
| bdev-cache (`__getblk_slow`: ext4 metadata buffers, allocated without `__GFP_MOVABLE`) | 4 | 1,431 (6 %) | 32,539 (18 %) | 1,548 (5 %) | as reclaimable slab |
| slab-unreclaimable (sockets, files, inode jinodes, memcg obj_exts, task structs, kernfs) | 23,405 (25 %) | 7,934 (31 %) | 15,160 (8 %) | 8,705 (28 %) | connections, processes, open files (constant in the extrapolation) |
| boot-static (system hashes, mempools, BTF, cma, bpf) | 6,171 (7 %) | 6,165 (24 %) | 6,142 (3 %) | 6,106 (19 %) | RAM (hash tables), CPUs (percpu areas) |
| pagetable (user, incl. the deposited pte page of a THP fault) | 2,823 (3 %) | 3,162 (12 %) | 999 (1 %) | 4,051 (13 %) | mapped memory = RAM |
| kernel-stack | 2,156 (2 %) | 732 (3 %) | 816 (0.4 %) | 3,200 (10 %) | threads (CPUs) |
| net-pagefrag (skb data, page frags) | 3,937 (4 %) | 898 (4 %) | 146 | 146 | connections / NIC (CPUs) |
| percpu + vmalloc + pagetable-kernel + pipe + other | 912 | 762 | 1,161 | 1,388 | CPUs |
| **reclaimable share** (recl. slab + bdev cache) | **58 %** | **23 %** | **87 %** | **25 %** | |
| **irreducible remainder** (peak − reclaimable) | 39,404 (1.9 % RAM) | 19,805 (1.0 %) | 24,424 (1.2 %) | 23,604 (1.2 %) | |

Three readings:

1. **The reclaimable caches are the variable.** The irreducible remainder — what reclaim cannot touch — is 1.0–1.9 % of
   RAM in every arm, 20–39 k pages, and its largest components (boot-static 6 k, unreclaimable slab 8–23 k, user page
   tables 1–4 k) differ by at most 3× between a key-value store and a web tier. What separates the build host's 9 % from
   the key-value store's 1.3 % is 159 k pages of dentries, inodes, buffer heads and ext4 metadata buffers, all of it
   reclaimable. This is the class a *reclaim-before-claim* rule — shrink the reclaimable slab before `claim_fresh` opens a
   clean region; not in the series yet, a candidate for the hook's policy — could recover: 87 % of the build peak, 58 % of the web peak, a quarter of the
   kv and mix peaks. `drop_caches` at the end of each run shows the recoverable volume directly: build 84,810 → 22,114,
   web 31,996 → 24,729.
2. **`bdev-cache` is a class the kernel's accounting hides.** 32.5 k pages (127 MB) of ext4 metadata buffers at the build
   peak — a sixth of the non-movable volume — sit in `Buffers` of `/proc/meminfo`, look like movable page cache, and are
   allocated `GFP_NOFS` without `__GFP_MOVABLE` by `__getblk_slow`. They are the second-largest contributor to the
   census − kernel-sum difference (§1): build census 183,845 vs kernel sum 146,136, the gap is bdev 32.5 k + boot-static
   6.1 k − the vmalloc/percpu address space the kernel counts without pages (≈ 1 k). Web's gap (92,873 vs 85,493) is
   boot-static 6.2 k + page frags 3.9 k; kv's (25,705 vs 19,703) boot-static + bdev + page frags. Within the classes
   both see, slab agrees to within 1 % at every census (table §4), page tables differ by 25–40 % (the census counts the
   pages allocated by the page-table sites; `PageTables` also counts pages the fault path allocated for other purposes
   and later used as tables), kernel stacks by ± 15 % (vmalloc'd stacks are partly in `VmallocUsed`).
3. **Networking is small on loopback.** `net-pagefrag` is 3.9 k pages at the web peak (4 %) and 0.9 k in kv with 2.8 k
   connections — both ends of every socket in one guest, no NIC ring, no page pool. Contiguitas' fleet measurement has
   networking at > 73 % of unmovable allocations (`workloads.md` §2.5, by allocation count, not resident pages); this
   is the class the loopback stand-ins understate (§9.3), and it scales with the NIC, not with RAM.

## 5. The bound on this guest: ⌈peak/K⌉ and ⌈peak/r⌉

Tables §3. `peak` in whole pageblocks is ⌈pages / 512⌉; the boot taint is the 2 regions the boot census found
non-movable content in (region 4 holds the kernel image, memmap and the observer; region 3 one 2 MiB CMA block).

| arm | peak blocks | ⌈peak/K⌉, K = 512 | **boot + ⌈peak/K⌉** | ⌈peak/r⌉, r = 32 | **boot + ⌈peak/r⌉** | measured on `base` |
|---|---|---|---|---|---|---|
| web | 182 | 1 | **3 of 8** | 6 | **8 of 8** | 8 of 8 regions, 376 blocks |
| kv | 51 | 1 | **3 of 8** | 2 | **4 of 8** | 2 of 8, 192 blocks |
| build | 360 | 1 | **3 of 8** | 12 | 14 ≥ 8: **vacuous** | 8 of 8, 630 blocks |
| mix | 62 | 1 | **3 of 8** | 2 | **4 of 8** | 6 of 8, 209 blocks |

The two readings of the bound are two contracts (15 §3). ⌈peak/K⌉ is `BinModel.taint_bound`: *exact placement* — every
tainted region is filled before a clean one is opened and the movable side never occupies what the non-movable side will
need. Under it every arm's peak fits in one region above boot: 3 of 8 tainted, 5 capable, for a 9 % build host as for a
1.3 % key-value store. ⌈peak/r⌉ is the production form's contract (`Combined.taint_bound_general`, strict refusal, misses
= breaches = 0): the movable side must leave r = 32 whole free blocks (64 MiB) in each tainted region and may fill the
rest, so the kernel only *guarantees* 64 MiB of non-movable capacity per tainted region, and the theorem charges one
region per 64 MiB of peak. That is 8 of 8 for the web tier (its 363 MB peak is 5.7 reserves) and nothing at all for the
build host. The gap between the two columns is the movable content in tainted regions: the production form reaches the K
column when the movable side happens to leave the tainted regions alone (24: 1 region opened in 24 h under a creep of ≈ 80 k
pages — the K reading realized), and the r column is its worst case under full movable pressure (07, 15 §3: the storm's
3.7 GiB of reclaimable slab is 7,400 blocks, ⌈/32⌉ = 232 regions — vacuous on 8 GiB as well).

So on this guest: **the volume term is never the problem — ⌈peak/K⌉ = 1 in every arm.** The problem is (i) the base
kernel's placement, which turns 1 region's worth of content into 6–8 tainted regions, and (ii) the size of the reserve,
which decides whether the production form's guarantee says anything once the movable side fills the tainted regions.
§6 shows (ii) is the question at scale.

## 6. Extrapolation to 256 GiB and 765 GiB nodes

Tables `22-peak-dcperf-tables.md` §7 (`peak_extrap.py`). Each class of the measured peak is scaled by a stated rule and the
bound re-evaluated at M GiB / C cpus with K = 512, r = 32 and a boot taint of 3 regions (19 §2: boot taints 3 of 61 regions
by page_owner at 64 GiB; the DMA zone and memmap grow with RAM but stay in a handful of regions). Two scenarios:

- **working-set**: the caches follow the *workload's* working set, not the machine — reclaimable slab, bdev cache,
  unreclaimable slab, pipes and `other` stay at their measured size; user page tables and boot-static tables scale with
  RAM (a machine with 32× the memory maps 32× the pages and sizes its hash tables by RAM); kernel stacks, percpu,
  vmalloc, kernel page tables and network page frags scale with cpus (connections ∝ cpus). This is a node running the
  same service with 32× the memory for *movable* content (a bigger memcached, more page cache) and the per-core file and
  connection working set the stand-in measured.
- **ram-filling**: as above, but the reclaimable caches (reclaimable slab, bdev cache, unmovable file pages) also scale
  with RAM — the "caches grow until something reclaims them" reading, which is what 53 days of build work on a machine
  that never meets its watermarks look like. For the build arm this makes dentries, inodes and buffer heads 95 % of the
  peak at 765 GiB.

| machine | arm | scenario | peak | % RAM | blocks | **tainted ≤ boot + ⌈peak/K⌉** (capable) | **tainted ≤ boot + ⌈peak/r⌉, r = 32** (capable) | r* so that ⅛ of the regions stay free |
|---|---|---|---|---|---|---|---|---|
| 256 GiB / 64 cpu | web | working-set | 423 k | 0.6 % | 828 | 5 (251 of 256) | 29 (227) | 4 blocks |
| | web | ram-filling | 2.1 M | 3.1 % | 4,054 | 11 (245) | 130 (126) | 19 blocks (38 MiB) |
| | kv | ram-filling | 0.5 M | 0.8 % | 1,015 | 5 (251) | 35 (221) | 5 blocks |
| | build | working-set | 424 k | 0.6 % | 828 | 5 (251) | 29 (227) | 4 blocks |
| | **build** | **ram-filling** | **5.5 M** | **8.3 %** | **10,839** | **25 (231)** | **342 ≥ 256: vacuous (0)** | **50 blocks (100 MiB, 10 % of a region)** |
| | mix | ram-filling | 0.6 M | 0.9 % | 1,215 | 6 (250) | 41 (215) | 6 blocks |
| 765 GiB / 128 cpu | web | working-set | 0.9 M | 0.5 % | 1,770 | 7 (758 of 765) | 59 (706) | 3 blocks |
| | web | ram-filling | 6.1 M | 3.0 % | 11,919 | 27 (738) | 376 (389) | 18 blocks (36 MiB) |
| | kv | ram-filling | 1.5 M | 0.8 % | 2,969 | 9 (756) | 96 (669) | 5 blocks |
| | build | working-set | 0.9 M | 0.4 % | 1,770 | 7 (758) | 59 (706) | 3 blocks |
| | **build** | **ram-filling** | **16.0 M** | **8.0 %** | **31,185** | **64 (701)** | **978 ≥ 765: vacuous (0)** | **47 blocks (94 MiB, 9 % of a region)** |
| | mix | ram-filling | 1.8 M | 0.9 % | 3,533 | 10 (755) | 114 (651) | 6 blocks |
| 765 GiB | **Rik's 13.1 %** | as measured | 26.3 M | 13.1 % | 51,311 | **104 (661)** | **1,607 ≥ 765: vacuous (0)** | **77 blocks (154 MiB, 15 % of a region)** |

(Full table with all arms × scenarios in the tables file; the r* column is the smallest reserve for which
boot + ⌈peak/r*⌉ ≤ ⅞ M.) Under the working-set scenario every arm is below 0.7 % of RAM at either size — boot-static
tables and user page tables, the two RAM-scaling classes, make up 80–90 % of it — and both readings of the bound are far
from vacuous: ≤ 8 tainted regions by K, ≤ 68 by r = 32, on a 765-region node. The ram-filling scenario is where the arms
separate: web stays at 3 % and the r = 32 bound still leaves half the node capable; **the build host at 8 % and Rik's
measured 13 % make the r = 32 bound vacuous at both sizes while the K bound keeps 701 and 661 of 765 regions capable.**

**The 32 GiB point (§6a).** The build arm was run once more on a 32 GiB / 8 vCPU guest (`basepeakbuild-32g`, 31 regions,
census every 300 s, same `-j8`, same tree, same 70 min): RAM ×4.05, cpus and working set unchanged — the direct test of
which scenario the caches follow.

| | 8 GiB | 32 GiB | ratio | reading |
|---|---|---|---|---|
| RAM pages | 2,024,352 | 8,193,922 | 4.05× | |
| **peak** (excl. observer) | **183,845 (9.08 %)** | **259,996 (3.17 %)** | **1.41×** | ∝ RAM^0.25: between the scenarios, far nearer working-set |
| steady | 164,211 | 235,728 | 1.44× | |
| slab-reclaimable | 126,882 | 144,247 | 1.14× | working set (the +14 % is reclaim pressure removed: free memory never fell below 23 GB) |
| bdev-cache (`__getblk_slow`) | 32,539 | 87,836 | 2.70× | ram-filling *up to the file system's metadata size*: grew monotonically 24 k → 88 k over 55 min, then flat for the last 15 min and unchanged through the idle tail — the metadata of the 16 GB root file system, all of it cached once nothing reclaims |
| slab-unreclaimable | 15,160 | 16,762 | 1.11× | constant |
| boot-static | 6,142 | 8,827 | 1.44× | sub-linear in RAM (the system hashes are capped) |
| page tables, stacks, percpu, vmalloc, frags | 2,461 | 1,701 | — | constant (same processes) |
| reclaimable share | 87 % | 89 % | | |
| regions / blocks with non-movable content at the peak (`base`) | 8 of 8 / 630 | 11 of 31 / 1,532 | | the stock allocator spread 508 blocks' worth over 11 regions (1.9×), 8 of them within 5 min, 11 within 17 min |
| boot taint (census) | 2 regions | 3 regions | | the observer alone is 148 k pages (577 MB) at 32 GiB — scaled out of every figure here |
| bound: boot + ⌈peak/K⌉ | 3 of 8 | 4 of 31 | | |
| bound: boot + ⌈peak/r⌉, r = 32 | 14 ≥ 8, vacuous | 19 of 31 (12 capable) | | the reserve's absolute size starts to suffice as the region count grows faster than this working set |
| sampler's max kernel sum vs kernel sum at the census peak | 151,858 / 146,136 | 166,715 / 165,389 | | no spike missed |

So for a fixed working set the reclaimable *slab* does not grow with RAM and the *bdev cache* grows only up to the
file system's metadata — neither fills the machine: fitting both points, peak ∝ RAM^0.25, which puts a 765 GiB node
running this `-j8` build at ≈ 0.6 M pages (2.2 GB, 0.3 % of RAM) — the working-set row of the table above (0.25–0.44 %).
What the ram-filling row needs is a working set that grows: with the machine's cores (a 128-core build host runs
`-j128`, sixteen times the trees, objects and compiler processes — scaling the two reclaimable classes by cpus gives
3.7 M pages = 14 GiB = 1.9 % of 765 GiB: boot + ⌈15⌉ = 18 tainted by K, 230 tainted by r = 32 with 535 capable), and
with time (53 days of distinct trees, object files and metadata on a node that never meets its watermarks: the ram-filling
row's 8 %, Rik's 13 %). The 32 GiB point therefore says the ram-filling scenario is a statement about *accumulation*, not
about the per-RAM size of a build's caches — which is why §7 reads Rik's 13 % as 53 days of unreclaimed cache growth and
why a reclaim-before-claim rule, not a bigger machine, is what changes it.

**Why r = 32 fails at scale and what r must be.** The reserve is an absolute 32 blocks (64 MiB) per tainted region — 6 %
of a region on an 8 GiB guest and the same 6 % on a 765 GiB node, but the node has 95× the regions and the build host's
caches 95× the volume. The worst-case guarantee of the production form is r blocks of non-movable capacity per tainted
region, so r × M blocks for the whole machine: 765 × 64 MiB = 48 GiB, less than half of Rik's 100 GB of non-movable
content. For the guarantee to leave F regions free the reserve must satisfy r ≥ peak_blocks / (M − boot − F): at 13.1 %
with F = ⅛ M that is 77 blocks (154 MiB, 15 % of a region) on either node size — the same fraction, because `peak` and M
both scale with RAM. The reserve's *cost* at the bound is r × tainted regions withheld from the movable side, which at
the bound equals `peak` itself: a reserve sized for a 13 % build host costs the movable side 13 % of the machine only
when the worst case (every tainted region filled to its reserve by movable content) is realized. The practical form is a
reserve stated as a fraction of the region, or a reserve that grows with the measured non-movable rate, rather than a
constant 32 — the same conclusion 19 reached for the kcompactd watermark (an absolute 32-block floor the 64 GiB zone
never reached).

**Assumptions the extrapolation rests on**, in the order they matter: (1) which classes follow RAM (page tables,
boot-static hashes; the caches only in the ram-filling scenario) and which follow cpus or connections (stacks, percpu,
page frags) — the 32 GiB run tests the first for the build arm; (2) the 8 GiB stand-ins' per-core connection and file
counts carry to a 64- or 128-core node with the same service (DCPerf sizes its loaders per core, so this is DCPerf's own
assumption); (3) 70 min of load reaches the level that 53 days would, except for the cache growth the ram-filling scenario
models; (4) loopback networking (§9.3) — a NIC's page pool and receive rings add a cpu-scaled class the stand-ins do not
have; (5) a boot taint of 3 regions; (6) 4 KiB pages and 2 MiB pageblocks (K = 512; a 64 KiB-page arm64 kernel has
512 MiB pageblocks and the region *is* the pageblock — a different study).

## 7. Against Rik van Riel's 0 of 754 and 13 %

Rik's node (B.3.1): 765 GB, 53 days of build and filesystem work, 13.1 % of the machine non-movable, the median 1 GiB
range 13.0 % non-movable, 0 of 754 ranges free of non-movable pageblocks; a 253 GB host: 251 of 254 mixed in 9.2 h.

- **The volume is consistent with the build arm's ram-filling scenario** — 8 % here after 70 min with `-j8` on 8 GiB
  scaled to 765 GiB, 13 % there after 53 days — and far above any working-set reading (0.4–0.6 %). What fills a build
  host is reclaimable: dentries, inodes, buffer heads and metadata buffers that nothing reclaims while free memory lasts.
  Our composition says 87 % of that volume is reclaimable slab plus bdev cache; a reclaim-before-claim rule that shrinks
  a tainted region's caches before opening a clean region works on 87 % of the build host's peak and on 58 % of the web
  tier's. The irreducible 1–2 % of RAM (boot tables, sockets, page tables) is ⌈peak/K⌉ ≈ 8–15 regions on his node.
- **0 of 754 is the stock allocator's placement, not the volume.** 13.1 % of RAM is 101 of 765 regions' worth of
  content; exact placement (the K bound) caps the taint at boot + 101 = 104 regions and leaves 661 capable. The 8 GiB
  guest shows the same ratio: 9 % of RAM (build) is 1 region's worth and taints 8 of 8 on `base` (§3). The "median range
  13.0 % non-movable" is the signature of uniform spreading — every region at the machine's average — which the exact
  index and fill-tainted-first replace by a few full regions and many empty ones (17: 359 of 360 claims placed in the
  target gigablock; 24: 3 of 8 tainted after 24 h against the control's 6 of 8).
- **The production form's reserve does not cover his node.** At his 13.1 %, ⌈peak/r⌉ with r = 32 is 1,604 > 765: the
  strict-refusal guarantee says nothing, and only the exact-placement reading (K) does. GigaBlocks' own answer is the
  evacuation worker (movable content moved out of tainted gigablocks) plus a fill-tainted-first claim with a budgeted
  scan; ours is the reserve plus the exact index. The number that reconciles the two is r* = 77 blocks (15 % of a
  region): a reserve of that size guarantees ⅛ of his node 1 GiB-capable under full movable pressure, with evacuation
  (23) as the way to recover the regions the movable side filled past the reserve.
- **What this guest cannot say.** Whether his caches would have stopped growing (the ram-filling assumption is that they
  did not for 53 days — his 13 % after 53 days vs 9.2 h for 99 % of the 253 GB host's ranges suggests the *placement*
  saturated in hours and the *volume* kept growing), and how much of his 13 % was networking (Contiguitas' 73 %) that
  loopback stand-ins cannot show.

## 8. The production form under the same workloads

Both arms that stress the reserve were run once on `steer10` in the production form (`steer10peak{web,build}rsv32wmstrict`:
`vm.steer_nonmovable=65545`, reserve 32 whole blocks, strict refusal, kcompactd watermark 32), one host batch of two
guests, 19:26–20:43 UTC. Tables §1–§3, §6 (the steer counters per census).

| | web, `base` | **web, production form** | build, `base` | **build, production form** |
|---|---|---|---|---|
| peak (excl. observer) | 92,873 (4.59 %) | **94,048 (4.65 %)** | 183,845 (9.08 %) | **221,290 (10.9 %)** |
| peak in whole blocks / ⌈peak/r⌉, r = 32 | 182 / 6 | 184 / 6 | 360 / 12 | 433 / 14 |
| bound: boot + ⌈peak/r⌉ (+ misses + breaches) | 8 of 8 | 2 + 6 = 8 | 14: vacuous | 2 + 14 + 3 + 0: vacuous |
| **regions opened** (`claim_fresh`, all forced) | — (no counter) | **0** | — | **4** (`fresh_reserve_miss` 3, `walk_miss` 0, `mov_breach` 0) |
| **regions with non-movable content at the end** | 8 of 8 | **2 of 8** (the boot regions 3 and 8) | 8 of 8 | **6 of 8** (regions 4, 5, 6 hold 0.3–8 k pages each) |
| blocks with non-movable content at the peak / scatter | 376 / 1.5× | 310 / 1.2× | 630 / 1.5× | 755 / 1.5× |
| `mov_refused_strict` (movable requests refused the non-movable lists) | — | 15.5 M | — | 1.07 G |
| `allocstall_movable` / `pgsteal_direct` (pages) | 199 / 16 k | 32,075 / 2.21 M | 334 / 2.3 k | 6,721 / 401 k |
| `compact_stall` (fail) | 815 (284) | 13,864 (13,556) | 943 (484) | 1,105 (818) |
| kcompactd / kswapd CPU over the run | 2.6 s / 9.8 s | 3.5 s / 4.7 s | 2.5 s / 3.2 s | 43.7 s / 4.0 s |
| workload throughput (orientation only: different host batches) | wrk 145 k / 25.5 k / 5.7 k req/s (static / close / app) | 116 k / 21.3 k / 5.4 k | 4 builds in 64 min (16 min each) | 3 in 48 min (15–17.5 min each) + 1 cut by the window |

- **Web: the K reading realized, with no region opened.** The production form put the web tier's 184 blocks of
  non-movable content into the two boot regions and opened none in 70 min (`claim_fresh` 0, 177 claims into tainted
  blocks); the `base` kernel spread the same content over 8 of 8. The bound's worst case, 2 + ⌈184/32⌉ = 8, was not
  approached: the movable side never filled the boot regions to the reserve line, because nginx's page cache and the
  application heaps found room in the six clean regions. The cost is the strict refusal's: 15.5 M movable requests
  refused the non-movable lists, 32 k direct-reclaim stalls and 2.2 M pages reclaimed directly (base: 199 and 16 k),
  13.9 k compaction stalls of which 13.6 k failed — the 19 pilot's "the refusal fails the zone from the fast path and the
  slow path reclaims" at 8 GiB. The throughput column is from different batches and only says the arm did not collapse.
- **Build: four regions opened for 433 blocks of peak, three of them below the reserve.** The build fills the guest
  (4–5 GB of page cache, 0.5–3 GB free), so the production form's claim path found, three times, no clean region with 32
  whole free blocks and opened one anyway (`fresh_reserve_miss` 3: the non-movable-side miss term that patch 11 left
  reported rather than enforced, 0 in every earlier strict run). Six of 8 regions hold non-movable content at the end;
  three of them (4, 5, 6) only the few hundred to 8 k pages of those forced opens. The bound is vacuous here as it was
  on `base` (2 + 14 ≥ 8), so the run is consistent with it and measures nothing about it; what it measures is the
  reserve's absolute size again — 32 blocks is 7 % of the build's own peak, and on a guest whose working set is 10 % of
  RAM the claim path runs out of clean regions that have 32 free blocks. The peak itself is 20 % higher than on `base`
  (221 k vs 184 k pages): the difference is `bdev-cache`, 67 k vs 32 k — ext4 metadata buffers the base kernel's
  reclaim had been trimming under the same pressure and the production form's did not (its reclaim ran on the movable
  side's refusals, 401 k pages direct, and kcompactd's watermark pass ran 5,763 times for 43.7 s of CPU against 2.5 s on
  `base`). The build itself ran at the same pace (15–17.5 min per build vs 16).
- **What this says for the series.** The web tier is the case the production form is designed for and it does what the
  K reading promises — content packed into boot + 0 regions at 4.6 % of RAM. The build host is the case §6 predicts
  the reserve cannot cover: ⌈peak/r⌉ ≥ regions on this guest, and the kernel's miss counter fires where the theorem's
  term says it may. Both are the same conclusion as §6: r must scale with the region (or the non-movable rate), and a
  reclaim-before-claim step belongs before `claim_fresh` for the 87 % of a build host's peak that is cache.

## 9. Limitations

1. **Stand-ins, not DCPerf.** The web tier is nginx + Python + memcached driven by `wrk`, not Cinder/uWSGI (DjangoBench) or
   HHVM (Mediawiki); the key-value tier is memcached + `memcaslap` without TLS (TaoBench runs TLS through a memcached fork
   and memtier). What changes is the user side (anon, movable, outside `peak`) and the connection count (TLS handshakes cost
   CPU, so TaoBench runs fewer connections per core than a plaintext loader); the kernel-side classes are the same code paths.
   FeedSim, SparkBench and VideoTranscode are not represented (§2).
2. **70 minutes is not 53 days.** The arms reach their steady level inside the window (the series in the tables show it),
   but the slow growth of the reclaimable caches on a machine that never meets reclaim — Rik's node — is what the
   *ram-filling* scenario of §6 assumes rather than measures; the 32 GiB run (§6) is one point on that curve, not the curve.
3. **Loopback.** Both ends of every socket are in the guest; with a real NIC, page-pool and driver receive buffers
   (`net-pagefrag`) are larger and longer-lived (Contiguitas: networking > 73 % of unmovable allocations on Meta's fleet,
   `workloads.md` §2.5). Here the class is a few MB; the fleet number says it is the first class to re-measure on hardware.
4. **The census is a 40–60 s sweep**, not an instant; the kernel-sum cross-check at the same moment differs by the amount
   the slab moves in that time (visible in the web arm, whose slab oscillates with the 5-min log rotation). The 10 s sampler
   bounds what a census can miss: its maximum kernel sum is reported next to the census peak in every run.
5. **Boot taint is a constant of this guest** (2 regions at the boot census, 3 after the DMA-zone content settles in the
   earlier findings); the extrapolation keeps it at 3 and says so. On a real node the kernel image, memmap, percpu areas and
   the DMA zone put the boot content into a handful of regions as well; the count is machine-specific and small.
6. **One run per arm** (three for build: 8 GiB, 32 GiB, production form; two for web: `base` and production form). The arms differ by 4–10× in `peak`, the question is the order of
   magnitude per class and what the bound promises at scale; a second run per arm would tighten the steady levels, not the
   conclusion.
7. **`other`** is what no regex matched (< 1 % of every peak); the top-sites table of each run lists what it was.

## 10. Reproduce

```
cd ~/workspace1/repos/MM-specs/experiments/quick-suite
# a base image with the tools: start a guest on the Debian trixie image, apt-get install nginx memcached libmemcached-tools wrk
# flex bison bc libssl-dev libelf-dev; copy a `git archive --prefix=linux/ v7.3 | gzip -1` tarball to /root/linux-v7.3.tar.gz;
# power off; PEAKBASE=/raid/ziy/vmrun/peak22-base.qcow2 is that image (the runner makes an overlay per arm)
sg kvm -c 'PORT=2381 SUITE_ENV="PEAK_T=4200 TAIL_T=300 SAMPLE=10 CENSUS=120" ./host/run-arm-peak.sh basepeakweb 1'
sg kvm -c 'PORT=2382 SUITE_ENV="PEAK_T=4200 TAIL_T=300 SAMPLE=10 CENSUS=120" ./host/run-arm-peak.sh basepeakkv 1'
#   likewise basepeakbuild, basepeakmix; basepeakbuild-32g with CENSUS=300; steer10peak<wl>rsv32wmstrict for the production form
python3 -I host/peak_table.py results basepeakweb basepeakkv basepeakbuild basepeakmix basepeakbuild-32g --all
python3 -I host/peak_extrap.py results basepeakweb basepeakkv basepeakbuild basepeakmix
```

Per run: `census.jsonl` (one JSON per census: totals, by type, by class, per region, top sites), `census/NNN.{txt,movable.json,err}`,
`slab/NNN.slabinfo`, `samples.jsonl` (10 s), `boot/peak/end/dropped.dump.gz` (raw page_owner at those censuses; `peak` is the census with
the largest `nm_pages`), `wl/*.txt` (loader output), `env.txt`, `vmstat-{start,end}.txt`, `page_owner_stacks.txt`, `dmesg.txt`,
`host-{start,end}.txt`, `console.log`. The census tool runs on a saved dump as well: `python3 -I guest/peak_census.py peak.dump.gz`. The raw dumps (`*.dump.gz`, 1–52 MB
each) are not committed; they stay in the results directories on the host. Everything the tables read is committed.
