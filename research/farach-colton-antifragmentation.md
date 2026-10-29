# Farach-Colton et al. on contiguous allocation, reallocation and anti-fragmentation: a literature survey for a Lean 4 page-allocator specification

Compiled 2026-10-29. Scope: the two lines of work by Martin Farach-Colton and collaborators (Bender, Porter, Johnson, Kuszmaul, Conway, Jannen, Fekete, Fineman, Gilbert, Demaine, Hu, Sheffield, Westover, ...) that bear on contiguous allocation and fragmentation: (1) file-system aging / BetrFS, and (2) algorithmic contiguous allocation and reallocation (PMAs, storage reallocation, memory reallocation, list labeling, fragmented allocation).

Conventions used below:

- "Full text: yes (local)" means the PDF was downloaded to `/home/ziy/workspace1/repos/MM-specs/research/papers/` and read via `pdftotext`. "Full text: no" means only abstracts / citing papers were available.
- Anything I could not confirm from a primary source is marked **UNVERIFIED**.
- Theorem numbers refer to the numbering in the cited version of the paper.
- Notation: `ε` is the free-space fraction (load factor `1-ε`); `N`/`n` number of items; `B` cache-line / block size in elements; `M` memory size in slots (or volume high-water mark, depending on the paper, stated per section); `Δ` largest object size.

Local PDFs (all under `research/papers/`):

| file | paper |
|---|---|
| `betrfs-fast15.pdf` | Jannen et al., BetrFS, FAST '15 (UNC mirror) |
| `aging-fast17.pdf`, `aging-fast17-unc.pdf` | Conway et al., "File Systems Fated for Senescence?...", FAST '17 (USENIX + UNC copies) |
| `login-2017-conway.pdf` | Conway et al., "How to Fragment Your File System", ;login: Summer 2017 |
| `aging-hotstorage19.pdf` | Conway et al., "Filesystem Aging: It's more Usage than Fullness", HotStorage '19 |
| `fs-aging-tos24-arxiv2401.08858.pdf` | Conway et al., "File System Aging", arXiv 2401.08858 (journal-length version) |
| `cob-trees-sicomp05.pdf` | Bender, Demaine, Farach-Colton, "Cache-Oblivious B-Trees", SICOMP 2005 |
| `apma-tods07.pdf` | Bender, Hu, "An Adaptive Packed-Memory Array", TODS 2007 |
| `hi-pma-pods16.pdf` | Bender et al., "Anti-Persistence on Persistent Storage", PODS 2016 |
| `contiguous-objects-arxiv1101.5407.pdf` | Bender, Fekete, Kamphans, Schweer, "Maintaining Arrays of Contiguous Objects", FCT 2009 |
| `cost-oblivious-talg17.pdf`, `cost-oblivious-arxiv1404.2019.pdf` | Bender, Farach-Colton, Fekete, Fineman, Gilbert, "Cost-Oblivious Storage Reallocation", PODS 2014 / TALG 2017 |
| `memory-reallocation-arxiv2405.12152.pdf` | Farach-Colton, Kuszmaul, Sheffield, Westover, "A Nearly Quadratic Improvement for Memory Reallocation", SPAA 2024 |
| `jin-memory-reallocation-arxiv2602.15417.pdf` | Jin, "Memory Reallocation with Polylogarithmic Overhead", STOC 2026 |
| `tight-bounds-mem-alloc-arxiv2608.28462.pdf` | Bender, Conway, Farach-Colton, Komlós, Kuszmaul, Wein, "Tight Bounds for Memory Allocation With and Without Request Fragmentation", arXiv Aug 2026 |
| `online-list-labeling-arxiv2203.02763.pdf` | Bender, Conway, Farach-Colton, Komlós, Kuszmaul, Wein, "Online List Labeling: Breaking the log² n Barrier", FOCS 2022 |
| `nearly-optimal-list-labeling-arxiv2405.00807.pdf` | Bender, Conway, Farach-Colton, Komlós, Koucký, Kuszmaul, Saks, "Nearly Optimal List Labeling", FOCS 2024 |

---

## Part A. Line 1: file-system aging and BetrFS

### A.1 BetrFS: A Right-Optimized Write-Optimized File System (FAST '15)

**Citation.** William Jannen, Jun Yuan, Yang Zhan, Amogh Akshintala, John Esmet, Yizheng Jiao, Ankur Mittal, Prashant Pandey, Phaneendra Reddy, Leif Walsh, Michael Bender, Martin Farach-Colton, Rob Johnson, Bradley C. Kuszmaul, Donald E. Porter. *BetrFS: A Right-Optimized Write-Optimized File System.* Proc. 13th USENIX FAST, Santa Clara, Feb 2015, pp. 301-315. URL: https://www.usenix.org/conference/fast15/technical-sessions/presentation/jannen (PDF mirror: https://www.cs.unc.edu/~porter/pubs/fast15-final.pdf). Full text: yes (local).

**Model / system.** Not a formal paper. BetrFS is the first in-kernel file system built on a write-optimized index (WOI), specifically Tokutek's Bε-tree implementation (TokuDB / Fractal Tree). Two Bε-trees: a metadata index keyed by full path, and a data index keyed by `(full path, block number)` with 4 KiB blocks as values; thus a recursive directory scan or a file read is a *range query* over sorted keys. The paper's §2 explicitly frames the aging problem for B-trees: "As a B-tree ages, leaves become scattered across the disk due to node splits from insertions and node merges from deletions. In an aged B-tree, there is little correlation between the logical and physical order of the leaves"; the fix is large leaves, which B-trees cannot afford because of write amplification, but Bε-trees can.

**Key parameters (verbatim from §2.2).** A Bε-tree with node size `B` has fanout `B^ε` (0 < ε ≤ 1), height `O(log_{B^ε} N) = O((1/ε) log_B N)`; each flush moves at least `(B − B^ε)/B^ε ≈ B^{1−ε}` elements per I/O, so amortized insert cost is `O((log_B N)/(ε B^{1−ε}))` I/Os versus `O(log_B N)` for a B-tree, while point queries stay `O((1/ε) log_B N)` (same as B-tree for constant ε) and range queries `O(log_B N + k/B)`. In practice "B-trees use 4 KB or 64 KB nodes, compared to 4 MB nodes in [TokuDB]" with fanout (`B^ε`) between 4 and 16. Upserts (message `(k,(f,Δ))`) avoid read-before-write.

**Results relevant here.** Microdata ops (small file creation, metadata updates, small writes into large files) up to 4x (and up to two orders of magnitude on a small-write microbenchmark) faster than ext4/XFS; recursive directory traversals (find, recursive grep) ~an order of magnitude faster; in-place rsync of the Linux source 1.6-22x faster. Weak spots acknowledged: deletes, directory renames, large sequential writes (addressed in the FAST '16 follow-up "Optimizing Every Operation in a Write-Optimized File System", which introduced *zones*, default 512 KiB, see A.2).

**Mapping to Linux page allocator.** The transferable idea is architectural: BetrFS avoids aging not by cleverer placement at first write but by *batching and periodically rewriting* data in large (2-4 MiB) units so that logically adjacent data stays physically adjacent. The analog is compaction/migration done in bulk at pageblock (2 MiB) granularity rather than per-page, with the "write amplification" budget being the number of pages migrated. The specific Bε-tree machinery (buffers, messages) does not transfer.

### A.2 File Systems Fated for Senescence? Nonsense, Says Science! (FAST '17)

**Citation.** Alex Conway, Ainesh Bakshi, Yizheng Jiao, Yang Zhan, Michael A. Bender, William Jannen, Rob Johnson, Bradley C. Kuszmaul, Donald E. Porter, Jun Yuan, Martin Farach-Colton. *File Systems Fated for Senescence? Nonsense, Says Science!* Proc. 15th USENIX FAST, Feb 27-Mar 2, 2017, pp. 45-58. URL: https://www.usenix.org/conference/fast17/technical-sessions/presentation/conway. Full text: yes (local). Companion magazine article: Conway et al., *How to Fragment Your File System*, ;login: 42(2), Summer 2017 (local `login-2017-conway.pdf`; aging scripts open-sourced at betrfs.org; claims the git-based scheme "can simulate a year of aging in under an hour").

**Model (informal but precise).**

- *Aging* = performance decline over time caused by fragmentation; *fragmentation* = logically contiguous file blocks (blocks of one large file, or small files of one directory) becoming scattered on disk. Two kinds: *intra-file* and *inter-file*.
- *Natural transfer size (NTS)*: the amount of sequential data per I/O needed to reach a fixed fraction (50% or 90%) of peak device bandwidth. Measured: **~4 MiB for both their HDD and SSD** (Fig. 1). Reads of ≥ NTS run near bandwidth. "In order to avoid aging, [a file system must avoid] breaking large files into pieces smaller than the NTS" and must group logically related small files into clusters of NTS size.
- *Framework (§3.2)*, by data-structure family:
  - B-tree-based (Btrfs): "The aging profile of a B-tree depends on the leaf size. If the leaves are much smaller than the NTS, the B-tree will age as the leaves are split and merged, and thus moved around"; B-trees must use small leaves to bound write amplification, so they are expected to age. (The paper notes PMAs could in principle keep leaves in logical order, but no B-tree does this.)
  - Write-once / update-in-place (ext4, XFS, ZFS, F2FS): maintaining sequential order without moving data is "quite brittle" (write two files, then create files that logically belong between them); delayed allocation only helps within the few-seconds dirty window.
  - Bε-tree (BetrFS): nodes of 4 MiB ≈ NTS, rewritten copy-on-write in batches; write amplification is asymptotically lower than a B-tree's so large nodes are affordable; hence "we expect BetrFS not to age". Same expectation for LSMs provided node size ≈ NTS, schema reflects logical order, and writes are batched.
- *Metrics (§3.3)*: (i) **recursive grep test** = wall-clock time of `grep -r` over the root, normalized per GiB (`du`), run cold-cache; captures both intra- and inter-file locality. (ii) **Dynamic layout score** = fraction of logical block requests issued during a workload (captured with `blktrace`) that are contiguous with the previous request; extends Smith & Seltzer's static layout score (fraction of a file's blocks placed consecutively) to the actual I/O stream including metadata. Known weakness: does not weight the size of a discontiguity.
- *Methodology*: run the aging workload; periodically pause and run the grep test on the aged file system and on a fresh copy of the same contents (the "unaged" baseline); the difference is attributed to aging. Workloads: (a) **git-replay aging**: 10,000 `git pull`s of the Linux kernel history starting from the initial commit, grep test every 100 pulls, with git gc on and off; (b) Dovecot mail-server benchmark; (c) intra-file microbenchmark (10 files, 4 KiB round-robin appends up to 400 KiB each, fsync after each write to defeat delayed allocation); (d) inter-file microbenchmark (TensorFlow repo tree with every file replaced by 4 KiB random data, copied with the first n% of files in a random permutation).

**Empirical findings (numbers as stated in the paper).**

- All five production file systems (Btrfs, ext4, F2FS, XFS, ZFS) age on both HDD and SSD. Git workload: **>50x slowdown on HDD, 2-5x on SSD**; mail server **4-30x on HDD**.
- Aging is fast: "ext4 shows over a 2x slowdown after 100 git pulls; Btrfs and ZFS slow down similarly after 300 pulls"; "performing a thousand pulls can reduce performance by up to a factor of 30".
- End of git workload on HDD: all four production file systems took **>8 min to grep 1 GiB**, two took >25 min; **BetrFS took 10 s**. On HDD, every FS but BetrFS dropped 3x-15x vs. its own unaged copy and all were ≥15x worse than BetrFS; F2FS aged most. On SSD, Btrfs and XFS "converge to a fully aged configuration after only about 1,000 pulls", traditional FSs are 2-4x slower than BetrFS, and *aged BetrFS on HDD outperforms all other aged file systems on SSD*.
- Inter-file: with only 10% of files created out of directory order, Btrfs/ext4/F2FS/XFS/ZFS cannot exceed 5 MiB/s; fully out of order only XFS significantly exceeds 1 MiB/s; BetrFS holds ~50 MiB/s. Creation-order sensitivity: **15-175x** slowdowns depending on FS.
- Intra-file (4 KiB round-robin appends): Btrfs and F2FS 10x lower read throughput than sequential writes; ext4/XFS stable but eventually 2x; ZFS low but flat; BetrFS flat at ~2/3 of bandwidth.
- Correlation of dynamic layout score with grep time: intra-file HDD −0.93; SSD with read-ahead disabled −0.67; git HDD −0.41 (moderate), git SSD −0.79; git gc-off SSD −0.78, HDD −0.54; mail server −0.83 (HDD).
- **Btrfs node-size trade-off (§6, Fig. 8)**: with metadata node size 4K/8K/16K/32K/64K, read performance after the git workload "consistently improves as we increase the node size all the way to 64 KiB", while the number of 4 KiB blocks written per 100 pulls grows with node size (64 KiB writes the most). I.e., aging is inversely related to the node (leaf) size, and the price is write amplification. This is the paper's direct experimental validation of the "unit of relocation should approach the NTS" thesis.
- git's own `gc` (packing loose objects into a pack file) is identified as an application-level anti-aging measure: turning it off makes aging "even more pronounced".
- BetrFS "exhibits essentially no aging"; "aged BetrFS even outperforms the unaged versions of these file systems, excepting Btrfs". Features credited (Table 1 bottom): rewriting for locality, batching writes to reduce amplification, node size ≈ NTS (2-4 MiB), plus zones (512 KiB default) keeping a directory's or file's key range contiguous.
- Conclusion §: "writing data only once creates a tension between the logical ordering of the file system's current state and the potential to make modifications without disrupting the future order. Rewriting data multiple times allows the file system to maintain locality." BetrFS may write data a logarithmic number of times and still beats unaged ext4. Also: NTS on rotating disks grows with bandwidth at fixed seek time, so the problem gets worse with newer hardware.

**Mapping to Linux page allocator.**

- *NTS ↔ pageblock / huge-page size.* The claim "the unit you keep contiguous should match the unit the hardware rewards" maps to pageblock_order (2 MiB on x86-64 with 4 KiB pages) for THP and to 1 GiB for gigantic pages. The Btrfs node-size experiment is an empirical argument that making the *relocation/grouping unit* larger monotonically reduces fragmentation at a cost in copy traffic, which is exactly the compaction trade-off.
- *Dynamic layout score ↔ a fragmentation metric for physical memory.* The analog is not spatial contiguity of a file but "fraction of pageblocks whose migratetype is pure / fraction of free memory that is in order-≥9 blocks", i.e. Linux's `extfrag_index`/"unusable free space index" (Mel Gorman). The paper's insight that the metric must be *dynamic* (measured on the access stream, including metadata) suggests measuring fragmentation on the *allocation request stream* (how often does an order-9 request fall back / steal / trigger compaction), not on a static snapshot.
- *git-replay aging ↔ a reproducible fragmentation workload for mm.* The methodology (replay a realistic history; periodically pause; measure cost of a canonical large-contiguity operation such as allocating all possible THPs; compare to a "fresh boot with the same resident set") transfers directly and is cheap.
- *"Write once" is brittle ↔ "place once, never migrate" is brittle.* Update-in-place file systems age because they never move data; unmovable kernel allocations in Linux are precisely the data that can never be moved, so the FAST '17 argument predicts that any placement heuristic for unmovable pages will eventually fail unless the *rate of creation of new unmovable-contaminated pageblocks* is bounded by construction (see Part D ideas).
- *Does not transfer*: the Bε-tree schema, full-path keys, and the specific 4 MiB NTS value (the memory analog is dictated by TLB reach / page-table levels, not device bandwidth).

### A.3 Filesystem Aging: It's more Usage than Fullness (HotStorage '19)

**Citation.** Alex Conway, Eric Knorr, Yizheng Jiao, Michael A. Bender, William Jannen, Rob Johnson, Donald Porter, Martin Farach-Colton. *Filesystem Aging: It's more Usage than Fullness.* Proc. 11th USENIX HotStorage, Renton WA, July 2019. URL: https://www.usenix.org/conference/hotstorage19/presentation/conway (PDF https://www.usenix.org/system/files/hotstorage19-paper-conway.pdf). Full text: yes (local). I found **no** SPAA/APOCS paper on SplinterDB/BetrFS *aging* by this group; SplinterDB (Conway et al., USENIX ATC '20) is a Bε-tree-flavoured key-value store but is not an aging paper (UNVERIFIED whether any later SplinterDB paper measures aging).

**Model.** Adds a third fragmentation type to the FAST '17 taxonomy:

- *Intrafile*, *Interfile* (together: "read aging"), and **free-space fragmentation** (fragmentation of unused blocks). Free space is not read during scans, so free-space fragmentation affects reads only *indirectly*: when free space is fragmented the FS must either (a) scatter new data into the free fragments (turning free-space fragmentation into read aging, and splitting one write into several I/Os) or (b) migrate old data to coalesce free space (write amplification). Either way *write* performance drops. Coalescing cost "is inversely proportional to the fraction of free space available" (citing [7]); deleting fragmented files produces fragmented free space (feedback loop).
- *Experimental design*: "full" partition (small; workload keeps it above a target fullness, 95% on 5 GB) vs. "empty" partition (50 GB, ≤10% full) replaying the *exact same sequence of logical operations*, vs. "unaged" (fresh copy of the current state). Read metric: grep test (sec/GiB). Write metric: wall-clock latency of creating each new directory of files. Free-space fragmentation measured directly only on ext4 via `e2freefrag`.
- *FSFB microbenchmark*: 1000 random directories; files of 1-150 KiB created out of directory order ("pre-aged") until target fullness; then 500 "replacement rounds", each deleting 5% of files by size at random and recreating the same total size in a new random directory. *Git full-disk benchmark*: git aging benchmark modified to keep the disk near full as the repo grows.

**Findings.**

- FSFB on HDD: all full file systems slower than empty by **1.5-4x** by the end; but **XFS and Btrfs are 7x slower *empty* than unaged** (usage-aging dominates fullness-aging); ext4 "only loses read performance under space pressure".
- FSFB on SSD: full vs empty shows no discernible read slowdown; empty is 25-50% slower than unaged.
- FSFB write aging, HDD: on an empty drive no write aging after initial construction; full disk: ext4 +40%, Btrfs +25%, XFS unchanged — "an order of magnitude less than read aging on an empty disk". SSD: ext4 +25%, Btrfs loses half its write performance when full, F2FS erratic, XFS slightly faster when full.
- Git benchmark: fullness degrades reads by only **~20% for ext4 on HDD**, negligible for Btrfs and XFS on HDD and for all FSs on SSD.
- Conclusion: "normal usage will erode performance before space pressure and the resulting free-space fragmentation has the opportunity"; free-space fragmentation is "best described as accelerating the filesystem aging process". Open question posed: is space pressure more of a problem on a file system that resists usage-aging (BetrFS)?

**Mapping to Linux page allocator.** This is the most directly relevant empirical lesson: *fragmentation is driven by the operation sequence, not by how full memory is*. In mm terms, pageblock contamination by unmovable pages (the analog of read aging, because it permanently destroys the ability to form a 2 MiB block) is caused by the allocation/free pattern of kernel objects and happens at low memory utilization; "fullness" (low free memory) mainly accelerates it because fallbacks (`__rmqueue_fallback`, stealing a pageblock of another migratetype) become more frequent. Thus a spec should bound contamination as a function of the *request sequence* (e.g. number of unmovable allocations and frees, their sizes) with memory fullness entering only as the `ε` parameter of the reallocation problems in Part B. The caveat that *free-space* fragmentation hurts *writes* (allocation latency, migration traffic) rather than reads maps to: free-space fragmentation hurts allocation latency / compaction cost, while contaminated pageblocks hurt the THP/hugetlb hit rate.

### A.4 File System Aging (arXiv 2401.08858, Jan 2024; journal-length version)

**Citation.** Alex Conway, Ainesh Bakshi, Arghya Bhattacharya, Rory Bennett, Yizheng Jiao, Eric Knorr, Yang Zhan, Michael A. Bender, William Jannen, Rob Johnson, Bradley C. Kuszmaul, Donald E. Porter, Jun Yuan, Martin Farach-Colton. *File System Aging.* arXiv:2401.08858 [cs.OS], submitted 16 Jan 2024, 36 pages, 12 figures; the arXiv comment states it "extends Conway et al.'s FAST 17 and HotStorage 19 papers". URL: https://arxiv.org/abs/2401.08858. Full text: yes (local).

**Venue: UNVERIFIED.** The task description refers to an "ACM Transactions on Storage 2024 article on aging". The arXiv record lists no journal reference, and web searches (ACM DL blocked; dblp blocked by anti-bot) did not surface a TOS record. This arXiv paper is almost certainly the journal version in question (14 authors = union of the FAST '17 and HotStorage '19 author lists plus Bhattacharya and Bennett; sections 1-7 are FAST '17 re-run with updated numbers and section 8 "Full Disk Aging" is HotStorage '19), but I could not confirm that it appeared in TOS, nor its volume/issue. Note: DOI 10.1145/3611386 "Filesystem Fragmentation on Modern Storage Systems" that a search surfaced is by Park and Eom (SKKU, FragPicker), published in ACM TOCS (Dec 2023), and is *not* by this group.

**What is new relative to FAST '17 + HotStorage '19 (all from the local text).**

- Experiments were re-run (newer hardware, five production file systems); headline numbers changed: "on ext4 and ZFS, a few thousand git pull operations can reduce read performance by a factor of 2, and performing 10000 pulls can reduce performance by up to a factor of 8"; creation-order sensitivity "2-10x on hard disks" (was 15-175x); git workload **>62x slowdowns on HDDs and 2-6x on SSDs**; mail server 3-10x on HDD; "ext4 shows over a 2x slowdown after 1200 git pulls; Btrfs and ZFS slow down similarly after 1300 and 1600 pulls"; BetrFS "exhibits essentially no aging for a few thousand git pulls" (weaker claim than FAST '17); end of git workload on HDD, all five production FSs are 2-31x worse than BetrFS; SSD aged slowdowns 1.3-2.3x over BetrFS.
- Intra-file microbenchmark scaled to 100 files: XFS and ZFS realize **31-40x lower** read throughput than writing whole files; F2FS 11x; ext4 and Btrfs 1.5x; BetrFS stable.
- Mail server (Dovecot) on HDD: ext4 degrades 4.75x and is 33x slower than aged BetrFS; XFS 10x; Btrfs 12.5x. On SSD: BetrFS 2.6x, Btrfs 2.33x, XFS 2.49x (i.e. BetrFS does age somewhat here).
- §2.3-2.4 give the cleanest statement of the group's *design prescription*: "for a file-system to avoid aging and maximize long-term performance, it should dynamically rewrite and group related data, and when doing so, it should minimize write amplification and avoid fragmenting free space." NTS is "typically several MiB" for commodity HDDs and SSDs.
- Warm-cache git experiments (Fig. 6) show that once the working set exceeds RAM the aged-vs-unaged gap reappears, i.e. caching does not hide aging.

**Mapping to Linux page allocator.** Same as A.2/A.3. The quantitative lesson that matters for a spec is the *shape* of the aging curve: slowdowns grow roughly monotonically with the number of operations and saturate (SSD: ~1000 pulls); the saturation level depends on the relocation unit size. For mm, this suggests the right theorem shape is "after any sequence of k unmovable alloc/free operations, the number of contaminated pageblocks is at most f(k, ε) and is eventually bounded by g(ε) independent of k" rather than per-operation competitive ratios.

---

## Part B. Line 2: algorithmic contiguous allocation and reallocation

### B.1 Packed-memory arrays: Bender, Demaine, Farach-Colton, "Cache-Oblivious B-Trees" (FOCS 2000; SICOMP 2005)

**Citation.** Michael A. Bender, Erik D. Demaine, Martin Farach-Colton. *Cache-Oblivious B-Trees.* SIAM J. Comput. 35(2):341-358, 2005 (prelim. FOCS 2000, pp. 399-409). DOI 10.1137/S0097539701389956. URL: https://erikdemaine.org/papers/CacheObliviousBTrees_SICOMP/. Full text: yes (local). PMA section is §2.3.

**Model.** Maintain `N` elements *in a prescribed order* in an array of `P = cN` cells (`c > 1` constant), supporting insert-after-element, delete, and scan. Cost: amortized number of element moves and, in the cache-oblivious model with block size `B`, memory transfers. Two "contradictory" goals: `S` consecutive elements must occupy `O(S)` cells (so scans cost `O(1+S/B)`), yet enough gaps must remain to absorb inserts. The authors note (§2.3) that the structure "closely follow[s] Itai, Konheim, and Rodeh [1981]" (sparse table), adding **lower-bound density thresholds**; deamortized by Willard.

**Mechanism (density thresholds).** Divide the array into segments of `Θ(lg P)` cells (a power-of-two count), build an implicit perfect binary tree over segments; node `u` has `capacity(u)` = size of its subarray and `density(u)` = elements / capacity. Fix constants `0 < ρ_d < ρ_0 < τ_0 < τ_d = 1` (root depth 0, leaves depth `d`). For a node at depth `k`:

```
τ_k = τ_0 + (τ_d − τ_0)·k/d      (upper threshold; larger windows must be sparser)
ρ_k = ρ_0 − (ρ_0 − ρ_d)·k/d      (lower threshold; larger windows must be denser)
0 < ρ_d < ρ_{d−1} < ... < ρ_0 < τ_0 < τ_1 < ... < τ_d = 1
node u at depth k is "within threshold" iff ρ_k ≤ density(u) ≤ τ_k
```

Insert `x`: find leaf `w`; if it has room, redistribute `w` evenly; else walk up to the first ancestor `u` within threshold and *rebalance* `u` by evenly spreading all its elements across its subarray. Delete symmetric. If the root goes out of threshold, rebuild into an array of size `cN'`.

**Theorem 2.5.** For any `c > 1`, the PMA maintains `N` elements in an array of size `cN` and supports insertions and deletions in `O(1 + (log² N)/B)` amortized memory transfers and scanning `S` consecutive elements in `O(1 + S/B)` memory transfers. (Equivalently `O(log² N)` amortized element moves per update.) Proof sketch: after rebalancing `u` at depth `k`, every child `v` is within `u`'s thresholds `[ρ_k, τ_k]`; before `v` can again violate its own threshold `τ_{k+1}` at least `(τ_{k+1} − τ_k)·capacity(v) = Θ(capacity(v)/log N)` inserts (resp. `(ρ_k − ρ_{k+1})·capacity(v)` deletes) must land in `v`; charging the `O(capacity(u))` rebalance to them gives `O(log N)` per level, `O(log² N)` over the `O(log N)` levels.

**Mapping to Linux page allocator.** The PMA is the canonical answer to "how do I keep free space *spread* so that any local insertion can be absorbed by a *local* rebalance whose cost is charged to the slack consumed since the last rebalance". Transferable ideas: (i) hierarchical density thresholds over nested windows (page → pageblock → section/zone) with *tighter* bounds for larger windows; (ii) a rebalance scope chosen as the smallest window that is still within threshold; (iii) an amortization argument that charges migration to the slack consumed. Not transferable as-is: the PMA keeps elements in a *fixed order* (that is why it needs `log² N` moves; an allocator does not need order, cf. B.4-B.6), and PMA elements are unit-size and all movable.

### B.2 Bender & Hu, "An Adaptive Packed-Memory Array" (PODS 2006; TODS 2007)

**Citation.** Michael A. Bender, Haodong Hu. *An Adaptive Packed-Memory Array.* ACM Transactions on Database Systems 32(4), Article 26, Nov 2007 (prelim. PODS 2006). DOI 10.1145/1292609.1292616. PDF: https://www3.cs.stonybrook.edu/~bender/newpub/BenderHu07-TODS.pdf. Full text: yes (local).

**Model.** Same as B.1 (array of `cN` cells, order maintained, cost = element moves and memory transfers), plus a *predictor* (an `O(log N)`-size structure tracking recent insertion points) that permits *uneven* rebalancing: instead of spreading elements uniformly in the rebalance window, leave more gaps near where inserts are predicted.

**Thresholds (TODS §2, eqs. (1)-(4)).** Let `h` be the tree height, `ℓ` the node height (leaves `ℓ = 0`):

```
D_min = ρ_0 < ... < ρ_h < τ_h < ... < τ_0 = D_max                      (1)
τ_ℓ = τ_h + (τ_0 − τ_h)(h − ℓ)/h                                       (2)
ρ_ℓ = ρ_h − (ρ_h − ρ_0)(h − ℓ)/h                                       (3)
2ρ_h < τ_h                                                             (4)
hence τ_{ℓ−1} − τ_ℓ = O(ρ_ℓ − ρ_{ℓ−1}) = O(1/log N)
```

Example given: segment max density 1.0, whole-array max 0.5, whole-array min 0.2, segment min 0.1. Condition (4) is needed so that after a halving/doubling resize the array is within threshold.

**Theorems.**

- *Theorem 1 (rebalance property).* Define a rebalance to satisfy the *rebalance property* if afterwards every node `u_ℓ` in the rebalanced subtree (except its root) has density within its *parent's* thresholds. If every rebalance satisfies this property, inserts and deletes take `O(log² N)` amortized element moves and `O(1 + (log² N)/B)` amortized memory transfers. (Generalizes B.1 to any rebalance scheme, uniform or not.)
- *Theorem 2.* Rebalancing a node unevenly costs `O(Cap(u_ℓ))` operations and `O(1 + Cap(u_ℓ)/B)` transfers.
- *Theorem 3.* Sequential inserts (always at the front): APMA does `O(log N)` amortized element moves, `O(1 + (log N)/B)` transfers.
- *Theorem 5.* Hammer inserts (always after the same element): `O(log N)` amortized moves.
- *Theorem 7* (Itai et al. 1981; Bender et al. 2004): random inserts, `O(log N)` amortized moves (also for ordinary PMA).
- *Theorem 8.* Bulk inserts, `f(N) = N^α` elements at a random location for `0 ≤ α ≤ 1`: `O(log N)` amortized moves.
- Worst case stays `O(log² N)`. TODS §1 states the motivating aging claim verbatim: "since the elements are maintained strictly in sorted order, these structures do not suffer from aging unlike most file systems and databases ... traditional B-trees age".

**Mapping to Linux page allocator.** The APMA shows that *workload-adaptive* gap placement (leave free space where allocations are predicted to land) buys a `log N` factor in the common cases without hurting the worst case. The mm analog: keep free pages near the pageblocks/zones where unmovable allocations have recently landed (per-CPU / per-node hot pageblocks), which is roughly what "grouping by mobility" plus per-cpu lists already do informally, but here it comes with a charging argument (Theorem 1's rebalance property is the invariant a proof needs).

### B.3 History-independent PMA: Bender, Berry, Johnson, Kroeger, McCauley, Phillips, Simon, Singh, Zage, "Anti-Persistence on Persistent Storage: History-Independent Sparse Tables and Dictionaries" (PODS 2016)

**Citation.** Michael A. Bender, Jonathan W. Berry, Rob Johnson, Thomas M. Kroeger, Samuel McCauley, Cynthia A. Phillips, Bertrand Simon, Shikha Singh, David Zage. *Anti-Persistence on Persistent Storage: History-Independent Sparse Tables and Dictionaries.* PODS 2016, San Francisco. DOI 10.1145/2902251.2902276. PDF: https://www.cs.williams.edu/~shikha/hi-pma.pdf. Full text: yes (local). (The exact title is "Sparse Tables", not "Sparse Arrays"; author list verified.)

**Model.** PMA as in B.1 (`Θ(N)` array, ordered, `O(1)` gaps between consecutive elements) with the additional requirement of *weak history independence* (WHI): the distribution of the memory representation depends only on the current logical state (set + order), not on the operation sequence. Operations: `Query(i,j)`, `Insert(i,x)` (by rank), `Delete(i)`.

**Results.**

- *Theorem 1.* There is a weakly history-independent PMA on `N` elements with `O(log² N)` amortized element moves per insert/delete **with high probability**, `O(N)` space, `O((log² N)/B + log_B N)` amortized I/Os whp, and range queries of `k` elements in `O(1 + k/B)` I/Os. Matches non-HI PMAs asymptotically.
- *Observation 1 / Remark 1.* No **strongly** history-independent dynamic array (hence no SHI PMA) can achieve `o(N)` amortized resize cost per operation with high probability: an adversary alternating around a random boundary `ℓ ∈ [k,2k]` forces an `Ω(N)` resize with probability ≥ 1/k per operation. This is why the paper settles for WHI.
- Mechanism: array size chosen by the HI dynamic-array strategy; layout defined recursively by a randomly chosen "balance" element drawn from a *candidate set* of `Θ(N_S/log N_S)` elements around the median rank, so that subarray densities are a function of the set only; rebuilds charged to ranges.
- Experiments: random inserts into HI PMA vs regular PMA show the practical overhead of HI is "not too large".

**Mapping to Linux page allocator.** History independence is attractive for a *specification* because it collapses the state space: the layout (which pageblocks hold unmovable pages) would be a function of the current live set (plus randomness), making invariants state-based rather than trace-based and making "aging" impossible by definition (the layout after k operations is distributed identically to a fresh layout of the same set). The lower bound (Observation 1) and Kuszmaul's FOCS '23 lower bound (B.7) say strong HI costs at least `Ω(log ε⁻¹ / log log ε⁻¹)` overhead per operation and precludes whp bounds; so an mm design would want WHI at most, or HI only for the *unmovable* subset.

### B.4 Bender, Fekete, Kamphans, Schweer, "Maintaining Arrays of Contiguous Objects" (FCT 2009)

**Citation.** Michael A. Bender, Sándor P. Fekete, Tom Kamphans, Nils Schweer. *Maintaining Arrays of Contiguous Objects.* Proc. 17th Int. Symp. Fundamentals of Computation Theory (FCT 2009), LNCS 5699, pp. 14-25. DOI 10.1007/978-3-642-03409-1_3. arXiv:1101.5407. Full text: yes (local). **Correction to the task statement:** the authors are Bender, Fekete, Kamphans, Schweer, *not* Bender, Farach-Colton, Fekete, Fineman, Gilbert (that is the author list of B.5, which cites this paper as "Bender et al. 2009" for constant reallocation cost).

**Model (§2).** Array `A` of `|A|` cells; module `M_i` of size `m_i` occupies `m_i` consecutive cells; a *free space* is a maximal empty subinterval. A module may be *moved* to another subarray of the same size only if the target is entirely empty and **does not overlap** the source (modules move one at a time; FPGA motivation: the module must be stopped, copied, restarted). Moves are *shifts* (no module in between) or *flips*. Cost functions linear in size: `c_1(m_i) = 1` (count moves) or `c_2(m_i) = m_i` (moved mass). Problems: *Offline defragmentation* (given a configuration, create a maximum free space); *Online storage allocation* (modules arrive online, stay for an unknown duration, must wait if no contiguous free space; minimize makespan and total move cost).

**Results.**

- *Theorem 1.* Offline defragmentation (maximize the largest free space) is strongly NP-hard; moreover the maximum achievable free space cannot be approximated within any constant unless P = NP.
- *Theorem 2.* If the total free space can be connected at all, Algorithm 1 does it with at most `2n` moves (shifting to one side with flips when needed); connecting is always possible when module density is low enough (Theorem 3 gives the condition).
- *Theorem 4.* Sorting modules by size may require `Ω(n²)` moves (even with ample free space); `O(n²)` suffices.
- *Theorem 5 (AlwaysSorted).* Keeping modules sorted by size is sufficient to maintain one connected free space and achieves optimal makespan with `O(n)` moves per insertion (worst case).
- *DelayedSort*: `O(1)` moves per insert in most steps but may fall back to an `O(n²)` sort at high density.
- *Theorem 6 (ClassSort).* Assume the largest module is at most half the array. Round each size up to a power of two; keep classes `C_0..C_a` (`a = ⌈lg(|A|/2)⌉`), class `C_i` holding modules of rounded size `2^i` plus 0, 1, or 2 *buffers* (free gaps) of size `2^i`; classes stored in decreasing level order. The buffer counts form a *regular redundant binary number* (Brodal's counter; digits in {0,1,2}, between two 2's a 0 and between two 0's a 2), so an insert/delete corresponds to subtracting/adding `2^i` with `O(1)` carries, each carry being a split or merge of a buffer which moves `O(1)` modules. **ClassSort performs `O(1)` moves per insertion or deletion in the worst case, and amortized cost `O(m_i · lg m̂)` for a module of size `m_i` under any linear cost `c`, where `m̂` is the largest module size.** Alternating insert/delete of the same size costs nothing extra (buffers are split/merged "imaginarily").
- Experiments compare FirstFit/BestFit (fewest moves, worst makespan), LocalShift (k-neighborhood shifting), AlwaysSorted, DelayedSort, ClassSort.

**Mapping to Linux page allocator.** This is the paper closest to the *physical* constraints of page migration: fixed array, contiguous objects, non-overlapping moves of one object at a time, and an online arrival model with unknown lifetimes. ClassSort is essentially a *buddy system with relocation*: power-of-two size classes, exactly 0-2 free buddies per class, and a counter invariant that makes every allocation `O(1)` migrations. The NP-hardness of offline defragmentation (Theorem 1) is a useful negative result: a spec should not ask for an "optimal" compaction plan, only for invariant-preserving local moves. Not transferable: the single-array / single-size-class-order layout (Linux has zones, nodes, per-cpu lists), and all modules are movable (no unmovable class); the model also has no notion of a *cost-free* move (Linux migration always copies).

### B.5 Bender, Farach-Colton, Fekete, Fineman, Gilbert, "Cost-Oblivious Storage Reallocation" (PODS 2014; TALG 2017)

**Citation.** Michael A. Bender, Martín Farach-Colton, Sándor P. Fekete, Jeremy T. Fineman, Seth Gilbert. *Cost-Oblivious Storage Reallocation.* ACM Transactions on Algorithms 13(3), Article 38, May 2017, 20 pp. DOI 10.1145/3070693. Extended abstract: PODS 2014, pp. 278-288, DOI 10.1145/2594538.2594548. arXiv:1404.2019. Full text: yes (local, both). Related: Bender, Farach-Colton, Fekete, Fineman, Gilbert, *Reallocation Problems in Scheduling*, SPAA 2013 (unit jobs with release times/deadlines), and *Cost-Oblivious Reallocation for Scheduling and Planning*, SPAA 2015 (sum-of-allocation-cost objective). Motivation stated: TokuDB/TokuMX "block translation layer" (logical block name → physical address, so blocks can move).

**Model (TALG §1 "Formalization").**

- Address space: an arbitrarily large one-dimensional array. Online request sequence of `⟨INSERTOBJECT, name, length⟩` and `⟨DELETEOBJECT, name⟩`; integral lengths; `Δ` = longest object. After each request the reallocator outputs an allocation (disjoint intervals) of the *active* objects.
- *Footprint* = largest allocated address. `V_t` = total volume of active objects after request `t`; optimal footprint is `V_t` (up to rounding), so the footprint competitive ratio is footprint / `V_t`.
- *Cost*: allocating or moving a size-`w` object costs `f(w)` for an **unknown** monotonically increasing **subadditive** `f` (`f(x+y) ≤ f(x) + f(y)`; covers `f(w) = w` for RAM, `f(w) = 1` for seek-dominated disk, and concave mixtures). Reallocation cost of request `p` = sum of `f` over objects moved. A reallocator is `(f, a, b)`-competitive if footprint ≤ `a ×` optimal always and total reallocation cost ≤ `b ×` the sum of allocation costs of all objects inserted so far. It is *cost-oblivious* w.r.t. a class `C` if it does not depend on (and learns nothing about) `f ∈ C`; here `C = F_sa`.
- Database constraints added in §3: moves must be *non-overlapping*; freed space may not be reused until the next *checkpoint* (translation table flushed); desire for bounded *worst-case* per-request cost.

**Results.**

- *Theorem 2.1.* For any constant `0 < ε ≤ 1/2` there is a cost-oblivious storage-reallocation algorithm that is `(1 + ε, O((1/ε) log(1/ε)))`-competitive w.r.t. `F_sa`: footprint always ≤ `(1+ε)V_t`, and a size-`w` object has amortized reallocation cost `O(f(w)·(1/ε) log(1/ε))`. For constant `ε` this is within a constant factor of optimal (every object must be allocated once).
- *Theorem 2.7 (defragmenter).* Given a comparison function and objects of total volume `V` occupying `(1+ε)V` space, one can sort them in place using at most `(1+ε)V + Δ` space at any time, with total cost `O((1/ε) log(1/ε))` times the cost of allocating all objects. The extra `Δ` is unavoidable (an object of size `Δ` can only move to a non-overlapping target).
- *Checkpointing (§3.2, Lemmas 3.1-3.3).* With `O(Δ)` extra space, each operation completes within `O(1/ε)` checkpoints.
- *Deamortization (§3.3, Lemma 3.6).* Worst-case reallocation cost of a size-`w` update is `O((1/ε)·w·f(1) + f(Δ))` without hurting the amortized bound or footprint. *Lemma 3.7*: `Ω(f(Δ))` worst-case is unavoidable for any algorithm keeping footprint `(3/2)V`, even offline (insert one size-`Δ` object, then `Δ` unit objects, then delete the big one).
- Intuition results: for linear `f`, "logging and compressing" (append; compact when footprint reaches `2V_t`) is `(2,2)`-competitive; for constant `f`, the power-of-two class scheme of B.4 is `O(1)` amortized but only `(2, Θ(log Δ))` under linear cost; sparse tables/PMAs solve the problem but pay more because they also preserve order.

**Mechanism (§2).** Size classes `i`: objects with `2^{i−1} ≤ w < 2^i` (`log Δ + 1` classes). The array is split into regions, one per class in increasing size order; region `i` = *payload segment* (only class-`i` objects, kept compact) followed by *buffer segment* (objects of class `≤ i`), plus an *overflow segment* at the end used only during flushes. Invariant 2.2 lists these. Insert of a class-`i` object: append to the earliest buffer `j ≥ i` with room (never a smaller class's buffer, so **small objects can trigger moves of larger objects, never the reverse**, which is what makes it safe for all subadditive `f`: per unit volume, large objects are the cheapest to move). When no buffer fits, a *buffer flush* moves all buffered objects in some suffix of classes into their payload segments and recomputes region boundaries (sizes `(1+Θ(ε))V(i)`). Deletes leave holes (tombstones) in payload segments; the flush drops them. Amortization: a flush of classes `≥ i` is charged to the `Θ(ε)` fraction of buffered volume accumulated since the last flush of those classes.

**Mapping to Linux page allocator.**

- The *cost model* is the most useful import: a migration cost `f(w)` that is unknown but subadditive is exactly right for page migration (per-page copy cost plus per-operation TLB-shootdown / rmap-walk overhead; moving a 2 MiB folio is cheaper than 512 separate 4 KiB migrations). An mm spec can adopt "`(a,b)`-competitive w.r.t. all subadditive `f`" as the success criterion, i.e. compaction traffic ≤ `b ×` allocation traffic while keeping free memory usable (`≤ (1+ε)` overhead in usable space).
- *Size classes with buffers* map onto the buddy orders with per-order "slack" regions; the "small may push large, never the reverse" rule maps to "a small unmovable allocation may trigger migration of large movable folios out of its pageblock, but a huge allocation must never trigger scattering of small objects".
- *Footprint* has no direct physical-memory analog (RAM is not a growable prefix); the analog of "footprint ≤ (1+ε)V" is "the number of pageblocks that are not fully free and not fully movable ≤ (1+ε) × (unmovable volume / pageblock size)".
- The checkpoint constraint (cannot reuse freed space until a checkpoint) resembles RCU grace periods / deferred frees; the result that `O(1/ε)` checkpoints suffice per operation is suggestive for bounding how many grace periods a compaction step may span.
- Does not transfer: unbounded address space, sorting objects by size class across the whole array (Linux cannot relocate unmovable pages at all, so the "payload segment" for unmovable objects must be a *reservation*, not a compaction target).

### B.6 Farach-Colton, Kuszmaul, Sheffield, Westover, "A Nearly Quadratic Improvement for Memory Reallocation" (SPAA 2024)

**Citation.** Martin Farach-Colton, William Kuszmaul, Nathan Sheffield, Alek Westover. *A Nearly Quadratic Improvement for Memory Reallocation.* Proc. 36th ACM SPAA, Nantes, June 2024. DOI 10.1145/3626183.3659965. arXiv:2405.12152 (20 May 2024). Full text: yes (local).

**Model (§1-§2, "Memory Reallocation Problem with free-space parameter ε").**

- Memory is the real interval `[0,1]` (Jin's later version: `M` integer slots). A dynamic set of items with sizes `x_i ∈ (0,1]`; a valid allocation assigns disjoint intervals of length `x_i`. Memory starts empty; an **oblivious adversary** issues inserts and deletes online with the single constraint that the total size of live items never exceeds `1 − ε` (load factor ≤ `1−ε`).
- The allocator may rearrange any items on each update. **Cost (overhead) of an update** of size `k` that moves total size `L` is `L/k` (Jin's formulation adds 1 for the updated item itself). Guarantees are *worst-case expected* per update (expectation over allocator randomness, every update) unless stated amortized.
- *Resizable* allocator: if `L` is the total live size, all items lie in `[0, L + ε]` (so the structure also works as a growable footprint à la B.5). All allocators in this paper and in Kuszmaul '23 / Jin '26 are resizable.
- Motivation stated: with `O(s)` time to move size `s`, overhead `O(c)` means total move time ≤ `O(c) ×` alloc/free time; important with many parallel readers because moved items must be locked.
- *Folklore algorithm* (deterministic): to insert size `k`, by averaging there is an interval of length `O(k/ε)` containing `k` free space; compact that interval. Overhead `O(1/ε)`; deletes free. Classical no-move allocators cannot exceed load factor `O(1/log n)` (Robson; Luby-Naor-Orda).

**Results.**

- *Theorem 3.1 (SIMPLE).* For items with sizes in `[ε, 2ε)`, a resizable allocator with **amortized** update cost `O(ε^{−2/3})` — already disproving Kuszmaul's FOCS '23 conjecture that `Ω(1/ε)` is necessary for sizes in `(ε, 2ε)`.
- *Theorem 4.1 (GEO).* For items of size ≥ `ε^5`, a randomized resizable allocator with worst-case expected update cost `Õ(ε^{−1/2})`.
- *Corollary 4.10.* Combining GEO with Kuszmaul's allocator for tiny items (`< ε^4`), a resizable allocator for **arbitrary** item sizes with expected update cost `O(ε^{−1/2} polylog ε^{−1})`.
- *Theorem 5.1 (lower bound).* There exist sizes `s_1, s_2 ∈ Θ(ε^{1/2})` and an update sequence using only these two sizes on which **any resizable allocator, even offline (knowing the sequence), has amortized update cost `Ω(log ε^{−1})`**. First non-trivial lower bound for the problem.
- *Theorem 6.1 (RSUM, stochastic).* For `δ = poly(ε)`, on *δ-random-item sequences* (fill memory with sizes uniform in `[δ, 2δ]`, then alternate deleting a random item and inserting a random-size item) there is a resizable allocator with worst-case expected update cost `O(log ε^{−1})`; decision time `O(ε^{−1/2})` per update via a subset-sum lemma for random sets.
- Corollary noted in the conclusion (made explicit as Jin's Proposition 1.5): with only `k` distinct sizes all in `[μ, 2μ]`, expected overhead `O(k log(M/(kμ)))`.

**Mechanism sketch.** *Covering set / responsibility*: keep a small set of items as a suffix of memory, each "responsible" for many items in the main region. SIMPLE: partition `[ε, 2ε)` into `⌈ε^{−1/3}⌉` size classes of width `ε^{4/3}`; every `⌊ε^{−1/3}⌋` updates do a *rebuild* that compacts everything and moves the `min(x_i, ⌊ε^{−1/3}⌋)` smallest items of each class to the suffix (covering set). Inserts append after the covering set. Deleting a main-region item `I`: take a covering-set item `I'` of the same class with `|I'| ≤ |I|`, place it where `I` started, and *logically inflate* it to `|I|` (waste ≤ `ε^{4/3}` per delete, ≤ `ε` per rebuild period); then compact the covering set. GEO generalizes with geometrically nested levels, "huge" items (≥ `ε^{1/2}/100`) kept compacted at the front and fully rearranged on huge insert/delete, and items of a given size allowed only in certain levels. The lower-bound sequence uses two sizes near `√ε` and forces repeated boundary crossings.

**Mapping to Linux page allocator.** This is the cleanest formal model of "compaction as reallocation with migration cost": `ε` = fraction of memory kept free; update cost = pages migrated per page allocated/freed. The results say (i) `O(1/ε)` migration per allocation is trivially achievable with a purely *local* compaction window of size `O(size/ε)` — this is a provable version of Linux's direct compaction scanning a bounded region; (ii) randomization plus structured "covering sets" can reduce this to `Õ(ε^{−1/2})` (and to polylog by Jin, B.8); (iii) no scheme can beat `Ω(log 1/ε)`. Caveats: all items are movable (no unmovable class); the adversary is oblivious; costs are in expectation only (Jin shows whp bounds are impossible in general, B.8). For Linux the natural reinterpretation is: items = unmovable allocations *viewed at pageblock granularity*, memory = the set of pageblocks, "moving an item" = migrating the *movable* pages around it to free/fill a pageblock; see Part D.

### B.7 Kuszmaul, "Strongly History-Independent Storage Allocation: New Upper and Lower Bounds" (FOCS 2023)

**Citation.** William Kuszmaul. *Strongly History Independent Storage Allocation: New Upper and Lower Bounds.* Proc. 64th IEEE FOCS 2023, pp. 1822-1841. DOI 10.1109/FOCS57990.2023.00111. Full text: **no** — no arXiv version was found (searched arXiv, the author's site, IEEE CSDL; CSDL blocked). The statements below are reconstructed from how FKSW '24 (B.6), Jin '26 (B.8) and the cell-probe paper arXiv:2306.02253 (§9.2) cite it; treat exact constants as **UNVERIFIED**.

**Model.** Same Memory Reallocation problem (memory of `M` slots or `[0,1]`, load factor ≤ `1−ε`, overhead = size moved / size updated), with the added requirement of *strong history independence* (SHI): the allocation of a set `S` of (labelled) objects depends only on `S` and the allocator's random bits (so it is "stateless"/memoryless; cf. arXiv:2306.02253 §9.2 "expected switching cost").

**Results (as cited).**

- Upper bound, tiny objects: if every object has size ≤ `ε^4 M`, a randomized SHI allocator achieves `O(log ε^{−1})` expected overhead per update, "based on a variant of uniform probing with strong history independence" (Jin §1); FKSW cite it as `O(log ε^{−1})` for items smaller than `ε^4`. Jin notes it is time-efficient.
- Upper bound, power-of-two sizes: `O(log ε^{−1})` expected overhead (Jin §1), and in fact `O(log(1/ε))` with high probability in `1/ε` (Jin §6).
- Lower bound: even for **unit-size** objects, a strongly history-independent allocator must incur expected reallocation overhead `Ω(log ε^{−1} / log log ε^{−1})`, nearly matching the `O(log ε^{−1})` upper bound of Berger, Kuszmaul, Polak, Tidor, Wein (ICALP 2022, "Memoryless Worker-Task Assignment with Polylogarithmic Switching Cost") (Jin §1.3).
- Conjecture (disproved by B.6): for general sizes, in particular sizes in `(ε, 2ε)`, the folklore `O(1/ε)` is optimal.

**Mapping to Linux page allocator.** SHI/stateless allocation is the formal counterpart of "the placement of unmovable allocations should be a function of the current live set, not of history" — i.e. zero aging by construction. The lower bound says this costs at least `≈ log(1/ε)` migrations per allocated unit even for unit sizes, which for `ε = 10%` is a small constant — cheap. Power-of-two sizes (the buddy allocator's native size set) are a case where `O(log 1/ε)` is achievable whp. UNVERIFIED whether the construction extends to objects with a *no-move* flag.

### B.8 Jin, "Memory Reallocation with Polylogarithmic Overhead" (STOC 2026)

**Citation.** Ce Jin. *Memory Reallocation with Polylogarithmic Overhead.* arXiv:2602.15417 (17 Feb 2026), "to appear at STOC '26". Full text: yes (local). Not a Farach-Colton paper, but it settles the question raised in B.6 and gives the cleanest formal statement of the model, so it is included.

**Model (§1, verbatim structure).** Memory slots `{0,…,M−1}`; objects `x` with integer size `μ(x)`; allocation map `φ` with `[φ(x), φ(x)+μ(x))` disjoint; online inserts/deletes from `X = ∅`; load factor `1−ε` means `Σ_{x∈X} μ(x) ≤ (1−ε)M` at all times (known in advance; the variant `⌊(1−ε)M⌋+1` is equivalent up to constants, Observation 2.1). Overhead of an update of `x`: `1 + (1/μ(x)) Σ_{y moved} μ(y)`. Worst-case expected overhead against an oblivious adversary. Resizable: live objects always within prefix `[0, (1/(1−ε)) Σ μ(x))`.

**Results.**

- *Theorem 1.1.* A randomized resizable allocator with worst-case expected overhead `O(log⁴ ε^{−1} · (log log ε^{−1})²)`. Tool: Erdős-Sárközy equal-sum disjoint subsets (via the sunflower lemma) to find substitutes whose size *exactly* matches a deleted object, eliminating FKSW's `O(ε^{1/2})` relative waste per substitution.
- *Corollary 1.2.* When memory may be completely full, overhead `O(log⁴ M (log log M)²)`.
- *Theorem 1.3.* Any allocator (not necessarily resizable, online) has worst-case expected overhead `Ω(log ε^{−1})`.
- *Theorem 1.4.* The worst-case expected **squared** overhead is `Ω(ε^{−1/7})` even when all objects have size `Θ(ε^{3/7} M)`; consequently no allocator achieves subpolynomial overhead with high probability: if each update has overhead ≤ `f` with probability ≥ `1−δ`, then `f ≥ Ω(ε^{−1/14})` or `δ ≥ Ω(ε^{5/7})`. Expensive periodic rebuilds are therefore *necessary*, not an artifact.
- *Proposition 1.5* (from FKSW): `k` distinct sizes in `[μ, 2μ]` → `O(k log(M/(kμ)))` expected overhead.
- Open (§6): close the `log⁴` vs `log` gap (conjecture: `log`); time-efficient implementation; whp polylog for tiny objects (conjectured); best deterministic/whp exponent `α` with `O(ε^{−α})` overhead is between `1/14` and `1`; memory reallocation under the cost-oblivious model (B.5) or request-fragmentation model (B.9).

**Mapping to Linux page allocator.** Theorem 1.4 is a warning for any spec that promises per-allocation migration bounds: a *worst-case* (or whp) bound per allocation forces `poly(1/ε)` cost; only amortized/expected bounds can be polylogarithmic. Linux already lives with this (kcompactd/proactive compaction do the bulk "rebuilds"; direct compaction is the per-request path), so a spec should state two theorems: an amortized/expected polylog bound overall, and a separate, weaker worst-case bound (`O(1/ε)` via the folklore local window) for the latency-sensitive path.

### B.9 Bender, Conway, Farach-Colton, Komlós, Kuszmaul, Wein, "Tight Bounds for Memory Allocation With and Without Request Fragmentation" (arXiv Aug 2026)

**Citation.** Michael A. Bender, Alex Conway, Martín Farach-Colton, Hanna Komlós, William Kuszmaul, Nicole Wein. *Tight Bounds for Memory Allocation With and Without Request Fragmentation.* arXiv:2608.28462 (28 Aug 2026), comments "in submission"; Kuszmaul's publication list says SODA 2027 (to appear) — **UNVERIFIED**. Full text: yes (local). Included because it is the group's only paper that models the *page-table/virtual-memory* form of fragmentation explicitly.

**Model.** Classical online memory allocation **without moves**: requests of size `s` need `s` consecutive free slots in an unbounded array; frees release them. `M(W)` = volume high-water mark of workload `W` (max over time of total live size, equal up to constants to the optimal offline high-water mark); `S(A,W)` = memory high-water mark of algorithm `A`; competitive ratio `S/M`. **k-aggregate request fragmentation**: the allocator may split requests into fragments placed non-contiguously, provided the all-time maximum number of simultaneously live fragments is ≤ `k ×` the all-time maximum number of simultaneously live requests (`Q(W)`) — this models page-table size, "determined by the maximum number of fragments ever in the system". **k-per-request fragmentation**: each request may be split into at most `k` fragments. The paper explicitly says the OS is "the most famous application of request fragmentation": a request is split into pages/huge pages and the page table hides it.

**Results (Table 1).**

| fragmentation | parameter | optimal competitive ratio | notes |
|---|---|---|---|
| none | — | `Θ(log M)` | upper: Robson 1971 (First Fit); **new lower bound `Ω(log M)` for randomized algorithms** (Cor. 4.4), closing Luby-Naor-Orda's `log log M` gap: randomization does not help classical allocation |
| k-per-request | `k ≥ 1` | `Θ(log_k M)` | Thm 4.3 / Cor. 4.2; only a `1/log k` factor gain |
| k-aggregate | `k ≥ 2`, `M` known upper bound | `Θ(log_k log M)` | Thm 3.5 (simple deterministic, need not know `M`) / Thm 3.3 (randomized lower bound) |
| (1+ε)-aggregate | `ε ∈ (0,1)` | `Θ(log log M + log ε^{−1})` | Thm 3.6 / Cor. 3.4; even `k = 1 + 1/polylog M` collapses the ratio |
| k-aggregate, `M ∈ [M_min, M_max]`, `R = M_max/M_min` | `k ≥ 2` / `k ∈ (1,2)` | `Θ(1 + log_k log R)` / `Θ(log log R + log (k−1)^{−1})` | eq. (2); for `R = 1`, `k = Θ(1)`: `O(1)` |

Footnote 5: for a 32 GB RAM measured in 64-bit words, `M ≈ 2^32`, so with `k = 3`, `log_k log M ≈ 3.1`.

**Mapping to Linux page allocator.** This paper is about *virtual* contiguity (the page table absorbs fragmentation) and is the formal justification for why the kernel can run at high utilization at all. For *physical* contiguity (THP, hugetlb, DMA, 1 GiB pages) the relevant parameter is the number of fragments *per huge-page-sized request*; the k-per-request result says splitting a 2 MiB region into `k` pieces buys only a `log k` factor, i.e. partial contiguity (e.g. mTHP of 64 KiB inside a fragmented 2 MiB region) is not a substitute for real contiguity in the worst case. The `(1+ε)`-aggregate result quantifies how little slack in the *number of mappings* (TLB entries / page-table leaves) is needed to escape Robson's bound — a useful way to think about the cost of letting THPs be split (`split_huge_page`) under pressure.

### B.10 Related work kept short: list labeling and other allocation-adjacent papers

- **Online List Labeling: Breaking the log² n Barrier.** Bender, Conway, Farach-Colton, Komlós, Kuszmaul, Wein. FOCS 2022; arXiv:2203.02763. Full text: yes (local). Model: `n` items in sorted order in `m = (1+ε)n` slots, cost = items moved per insert/delete (this is the PMA problem with order). Result: randomized `O(log^{3/2} n)` expected cost in the linear regime, `O(ε^{−1} log^{3/2} n)` for `m = (1+ε)n`; the solution is history independent, and for HI algorithms `Θ(ε^{−1} log^{3/2} n)` is tight for `n^{−1/3} ≤ ε ≤ c`. First improvement on Itai-Konheim-Rodeh's 1981 `O(log² n)`.
- **Layered List Labeling.** Bender, Conway, Farach-Colton, Komlós, Kuszmaul. PODS 2024 (Proc. ACM Manag. Data 2(2), Art. 101). Full text: no. Studies simultaneous optimization of several list-labeling cost metrics (UNVERIFIED details).
- **Nearly Optimal List Labeling.** Bender, Conway, Farach-Colton, Komlós, Koucký, Kuszmaul, Saks. FOCS 2024; arXiv:2405.00807. Full text: yes (local). The *See-Saw Algorithm*: `O(log n polyloglog n)` amortized expected cost in the linear regime, against three lower bounds that rule this out for deterministic, smooth, and HI algorithms. Together with the `Ω(log n)` lower bound this nearly settles the 1981 question. Relevance: order-preserving relocation (what a PMA / sorted layout needs) is inherently `≈ log n` per operation, whereas order-free reallocation (B.6-B.8) is `polylog(1/ε)` independent of `n` — a spec for physical pages should *not* require order preservation.
- **Berger, Kuszmaul, Polak, Tidor, Wein, "Memoryless Worker-Task Assignment with Polylogarithmic Switching Cost", ICALP 2022.** Full text: no. Cited by Jin as the `O(log ε^{−1})` upper bound for SHI unit-size allocation that Kuszmaul '23 nearly matches from below.
- **Bender, Farach-Colton, Fekete, Fineman, Gilbert, "Reallocation Problems in Scheduling", SPAA 2013** and **"Cost-Oblivious Reallocation for Scheduling and Planning", SPAA 2015** (PDF https://www.cs.stonybrook.edu/~bender/newpub/2015-BenderFaFe-SPAA-scheduling-reallocation.pdf). Full text: no. Same reallocation framework applied to interval scheduling / multiprocessor planning; the 2015 paper addresses the *sum* of allocation costs objective (TALG §1 says so).
- **PMA engineering papers by others (not Farach-Colton/Bender):** Wheatman, Burns, Buluç, Xu, *CPMA: An Efficient Batch-Parallel Compressed Set Without Pointers*, PPoPP 2024, arXiv:2305.05055; Wheatman & Xu, *Packed Compressed Sparse Row* (HPEC 2018) and *A Parallel Packed Memory Array to Store Dynamic Graphs* (ALENEX 2021); De Leo & Boncz, *Fast Concurrent Reads and Updates with PMAs* (GRADES-NDA 2019) and *Packed Memory Arrays - Rewired* (ICDE 2019). I found **no** 2023-2025 PMA paper co-authored by Bender or Kuszmaul; the "batch-parallel PMA" line is Wheatman/Xu (UNVERIFIED that none exists; searches were negative).
- **Slab / "mitigating fragmentation in slab allocators" by this group:** none found (UNVERIFIED negative). The closest is B.9's discussion of OS-level request fragmentation.
- **Older allocation lower bounds** referenced throughout: Robson 1971/1974 (deterministic `Θ(log M)`), Luby-Naor-Orda 1996 (randomized `Ω(log M / log log M)`, now improved to `Ω(log M)` by B.9), Naor-Teague 2001 (HI allocation).

---

## Part C. Formal problems and bounds, in a form suitable for Lean 4

Each row gives: state, operations (adversary), allocator moves, cost, invariant/objective, theorem. `ℝ≥0`/`ℕ` chosen to match the source paper; the Lean formalizer may discretize `[0,1]` to `Fin M` (Jin shows the two are equivalent up to constant factors in `ε`, Observation 2.1).

| # | Problem (source) | State | Adversary operations | Allocator freedom | Cost model | Invariant / objective | Theorem(s) |
|---|---|---|---|---|---|---|---|
| P1 | Packed-memory array / sparse table (B.1, B.2) | array `Fin (c·N) → Option Elem`, implicit binary tree over segments of `Θ(log N)` cells; densities `density(u) ∈ [0,1]` per node | `insert x after y`, `delete x` (order-preserving), `scan y L` | may rewrite any window of the array, but must keep the elements' relative order | `moves(op)` = #elements whose cell changes; `IO(op)` = `O(1 + moves/B)` for contiguous windows | *Density invariant*: for node `u` at depth `k`, `ρ_k ≤ density(u) ≤ τ_k` with `τ_k = τ_0 + (1−τ_0)k/d`, `ρ_k = ρ_0 − (ρ_0−ρ_d)k/d`; *scan property*: any `S` consecutive elements occupy `O(S)` cells | Thm 2.5 (B.1): amortized moves `O(log² N)`, IO `O(1 + log² N / B)`, scan `O(1+S/B)`. Thm 1 (B.2): same bound for any rebalance satisfying the *rebalance property* (children end within parent's thresholds). Thms 3,5,7,8 (B.2): `O(log N)` for sequential/hammer/random/bulk inserts with the predictor |
| P2 | Online list labeling (B.10) | `n` elements in sorted order in `m = (1+ε)n` slots | insert by rank, delete | reposition any elements (order preserved) | #elements moved | sortedness | FOCS'22: `O(ε^{−1} log^{3/2} n)` expected, HI; HI lower bound `Ω(ε^{−1} log^{3/2} n)`. FOCS'24: `O(log n polyloglog n)` expected amortized. Lower bound `Ω(log n)` randomized, `Ω(log² n)` deterministic/smooth |
| P3 | History-independent PMA (B.3) | as P1, plus random seed `r` | as P1 | as P1 | moves, IO | *WHI*: `Pr_r[layout]` is a function of the current (set, order) only; density invariant | Thm 1: `O(log² N)` amortized moves **whp**, `O(N)` space, range query `O(1+k/B)` IO. Obs. 1: no SHI dynamic array has `o(N)` amortized resize cost whp |
| P4 | Maintaining arrays of contiguous objects (B.4) | array `Fin |A| → Option ModuleId`; modules `M_i` of size `m_i` occupy intervals | online arrivals of `(m_i)` with unknown lifetimes; removals | move one module at a time to a *fully free, non-overlapping* interval of the same size | `c_1 = 1` per move or `c_2 = m_i` per move | connected free space (so any fitting module can be placed); makespan | Thm 1: offline max-free-space is strongly NP-hard, not constant-approximable. Thm 4: sorting by size may need `Ω(n²)` moves. Thm 5 (AlwaysSorted): `O(n)` moves/insert, optimal makespan. Thm 6 (ClassSort, `m̂ ≤ |A|/2`): `O(1)` moves per insert/delete worst case; amortized cost `O(m_i log m̂)` under any linear `c` |
| P5 | Cost-oblivious storage reallocation (B.5) | unbounded array; active objects with integer lengths; allocation = disjoint intervals; `V_t` total volume; `Δ` max length | `INSERT(name, len)`, `DELETE(name)` online | move any object, non-overlapping moves (DB variant); may not reuse space freed since last checkpoint (DB variant) | `f(w)` per allocation/move of size `w`, `f` unknown, monotone, **subadditive** | *Footprint*: `max address ≤ (1+ε) V_t`; `(f,a,b)`-competitive: footprint ≤ `a·OPT` and total realloc cost ≤ `b · Σ_{inserted} f(len)`; *cost-oblivious*: algorithm independent of `f` | Thm 2.1: `(1+ε, O((1/ε) log(1/ε)))`-competitive for all subadditive `f`, `0<ε≤1/2`. Thm 2.7: in-place defragmenter in `(1+ε)V + Δ` space, same cost factor. Lemma 3.6: worst case per size-`w` update `O((1/ε) w f(1) + f(Δ))`, `O(1/ε)` checkpoints. Lemma 3.7: `Ω(f(Δ))` worst-case unavoidable |
| P6 | Memory reallocation (B.6, B.7, B.8) | memory `Fin M` (or `[0,1]`); live objects `X` with sizes `μ : X → ℕ+`; allocation `φ : X → Fin M` with disjoint `[φ x, φ x + μ x)` | oblivious adversary: `insert x` / `delete x` with `Σ μ ≤ (1−ε)M` always; `X₀ = ∅` | arbitrary new `φ'` on each update | `overhead(op) = 1 + (1/μ x) Σ_{y ∈ X∩X', φ y ≠ φ' y} μ y`; evaluated worst-case-expected (over allocator randomness) or amortized | optional *resizable*: `range φ ⊆ [0, Σμ/(1−ε))`; optional *SHI*: distribution of `φ` depends only on `X` and seed | Folklore: deterministic `O(1/ε)` worst case. Kus23 (UNVERIFIED exact statement): SHI, `μ ≤ ε⁴M` → `O(log 1/ε)` expected; power-of-two sizes → `O(log 1/ε)` (whp); SHI lower bound `Ω(log(1/ε)/log log(1/ε))` even unit sizes. FKSW Thm 3.1: sizes in `[ε,2ε)`, amortized `O(ε^{−2/3})`; Thm 4.1: sizes ≥ `ε⁵`, expected `Õ(ε^{−1/2})`; Cor. 4.10: all sizes `Õ(ε^{−1/2})`; Thm 5.1: resizable (even offline) `Ω(log 1/ε)` amortized; Thm 6.1: δ-random sequences `O(log 1/ε)`. Jin Thm 1.1: `O(log⁴(1/ε)(log log 1/ε)²)` expected, resizable; Thm 1.3: any online allocator `Ω(log 1/ε)` expected; Thm 1.4: expected squared overhead `Ω(ε^{−1/7})` ⇒ no whp subpolynomial bound; Prop 1.5: `k` sizes in `[μ,2μ]` → `O(k log(M/(kμ)))` |
| P7 | Classical online allocation, no moves (B.9) | unbounded array; live requests with sizes; `M(W)` volume high-water mark; `Q(W)` request-count high-water mark | request `s`, free `id` | placement only (never move); with *k-aggregate fragmentation*: may split requests so that `max_t #fragments ≤ k·Q(W)`; with *k-per-request*: each request into ≤ `k` pieces | none per op; objective is `S(A,W)` = memory high-water mark | competitive ratio `S(A,W)/M(W)` | none: `Θ(log M)` det. (Robson) and rand. (Cor. 4.4). k-per-request: `Θ(log_k M)`. k-aggregate `k≥2`: `Θ(log_k log M)`; `(1+ε)`: `Θ(log log M + log 1/ε)`; with `M ∈ [M_min, R·M_min]`: `Θ(1 + log_k log R)` |
| P8 | File-system aging (A.2-A.4) — empirical, no theorem | block device `Fin D → Option (file, blockno)`; workload trace | create/append/delete/rename files (git replay, mail server, FSFB) | place new blocks; optionally rewrite (BetrFS); cost = bytes written (write amplification) | *grep cost* (sec/GiB, cold cache) and *dynamic layout score* = `#contiguous requests / #requests` in the blktrace of the scan | design rule: relocation/grouping unit ≈ NTS (≈4 MiB); "rewrite in batches" | Empirical only: slowdowns 2-62x HDD, 2-6x SSD after 10k pulls for ext4/XFS/Btrfs/ZFS/F2FS; BetrFS ≈ none; fullness adds ≤ 20% (ext4, git) vs usage-aging |

Suggested Lean skeleton for P6 (the most relevant), to be refined by the formalizer:

```
structure ReallocState (M : ℕ) where
  live  : Finset ObjId
  size  : ObjId → ℕ            -- μ, positive on live
  pos   : ObjId → ℕ            -- φ
  disjoint : ∀ x y ∈ live, x ≠ y → (pos x + size x ≤ pos y ∨ pos y + size y ≤ pos x)
  inRange  : ∀ x ∈ live, pos x + size x ≤ M

inductive Op | insert (x : ObjId) (s : ℕ+) | delete (x : ObjId)

def loadOK (ε : ℚ) (M : ℕ) (st : ReallocState M) : Prop :=
  (∑ x in st.live, st.size x : ℚ) ≤ (1 - ε) * M

def overhead (st st' : ReallocState M) (x : ObjId) : ℚ :=
  1 + (∑ y in st.live ∩ st'.live, if st.pos y ≠ st'.pos y then st.size y else 0) / st.size x

def resizable (ε : ℚ) (st : ReallocState M) : Prop :=
  ∀ x ∈ st.live, (st.pos x + st.size x : ℚ) ≤ (∑ y in st.live, st.size y) / (1 - ε)

-- Theorem shape (Jin 1.1 / FKSW 4.10): ∃ randomized allocator A, ∀ oblivious sequence ops with loadOK,
--   ∀ i, E[overhead (A.run ops i)] ≤ C · polylog (1/ε), and resizable holds at every step.
-- Lower bound shape (Jin 1.3): ∀ A, ∃ ops with loadOK, ∃ i, E[overhead] ≥ c · log (1/ε).
-- Folklore (deterministic, worst-case): ∀ ops, overhead ≤ C/ε.
```

For the Linux variant add `movable : ObjId → Bool`, forbid `pos` changes on unmovable objects, and change the objective to pageblock purity (Part D).

---

## Part D. Open questions and top ideas for unmovable-page fragmentation in Linux

### D.1 How the Linux problem differs from every model above

- *Two object classes.* Linux has movable (page cache, anon, migratable folios), reclaimable (slab caches that can be shrunk), and **unmovable** pages. None of the formal models (P1-P7) has objects that can *never* move; the closest are P7 (nothing moves) and P4/P5/P6 (everything moves). The needed hybrid: unmovable objects are placed once (P7 rules), while movable objects are reallocatable at cost (P6 rules), and the objective is contiguity of *free + movable* space at pageblock granularity rather than footprint.
- *Granularity.* The unit of contiguity that matters is the pageblock (`pageblock_order`, 2 MiB on x86-64/4K) and 1 GiB gigantic pages; the unit of cost is one migrated 4 KiB page (or one folio). A pageblock "ages" the moment one unmovable page lands in it and that page outlives its neighbours; this is the analog of FAST '17's inter-file fragmentation created by one out-of-order file.
- *Current Linux mechanisms in these terms.* Grouping by mobility = size-class/region separation à la P5 (payload segments per migratetype); `__rmqueue_fallback` / `steal_suitable_fallback` = the moment a region boundary is violated (P5 "buffer flush" but without the move); direct/kcompactd/proactive compaction = P6 reallocation with the folklore `O(1/ε)` local window (`compact_zone` scans a bounded range) plus periodic "rebuilds" (proactive compaction), with the extra constraint that unmovable pages are immovable obstacles; `extfrag_index` / unusable free space index = static layout score; `MIGRATE_HIGHATOMIC` and CMA = reservations (P5 payload segments) for special classes.

### D.2 Open questions (for the research / Lean project)

1. **Memory reallocation with immovable objects.** Define P6' where a fraction of objects is flagged immovable at insert time (adversarially), and the objective is: number of "contaminated" windows (pageblocks containing ≥1 immovable object and <100% immovable) ≤ `(1+ε)·(immovable volume)/W` for window size `W`. What overhead is achievable? Lower bound: the P7 `Ω(log M)` footprint bound suggests that without any control over immovable placement, contamination can be `Θ(log)` factor worse than optimal; but the allocator *chooses* where immovables go (P7 upper bound, First Fit), and may move movables out of the way (P6). Conjecture: contamination `O(1)`-competitive with `polylog(1/ε)` expected migration per allocated page, as long as immovable allocations are placed by a P7-optimal rule *within* a reserved region whose size is adapted online. UNVERIFIED; nothing in the surveyed literature states this.
2. **Lifetime-oblivious vs lifetime-aware.** All models are lifetime-oblivious. Linux knows coarse lifetime classes (slab caches, page tables, kernel stacks vs. temporary buffers). Does a two-lifetime-class adversary (long/short) admit better contamination bounds? (FAST '17's "creation order" sensitivity suggests lifetime mixing is the main failure mode.)
3. **Cost-oblivious migration.** Page-migration cost is subadditive (per-folio overhead + per-page copy) and hardware dependent (NUMA distance, CXL). Does P5's cost-oblivious framework extend to P6-style overhead bounds (Jin lists this as open)?
4. **High-probability latency bounds.** Jin's Theorem 1.4 says whp polylog overhead is impossible in general; what is the best whp exponent for power-of-two sizes (buddy orders) with immovable objects? For Linux this is the direct-compaction latency question.
5. **History independence for the unmovable subset only.** Can the placement of unmovable pages be made WHI (layout a function of the live unmovable set) at `O(log 1/ε)` migration of *movable* pages per unmovable allocation, giving aging-freedom by construction? Kuszmaul '23's SHI lower bound applies only if the *unmovable* layout itself must be SHI, which is impossible (they cannot move); the question is what WHI/SHI even means when some objects are pinned.
6. **An aging benchmark for mm.** The git-replay methodology (A.2) has no mm counterpart in the surveyed literature; define "THP availability after k operations vs. fresh boot with same resident set" as the metric and check whether `extfrag_index` correlates with it the way dynamic layout score correlates with grep cost (−0.4 to −0.9).
7. **Does fullness matter?** Test HotStorage '19's thesis in mm: replay the same kernel-object alloc/free trace in a large and a small memory; the prediction is that unmovable contamination is mostly a function of the trace, with fullness accelerating it through fallback stealing.

### D.3 Top 5 ideas from this literature to apply to unmovable-page fragmentation

1. **PMA-style per-window density thresholds for unmovable pages (from B.1/B.2).** Treat the zone as an implicit tree: page (leaf) ⊂ pageblock ⊂ 2^k pageblocks ⊂ zone. Maintain upper density thresholds `τ_k` on the fraction of *unmovable* pages per window that *decrease* with window size (e.g. a single pageblock may be 100% unmovable, but any run of 64 pageblocks at most 50%, the zone at most the configured unmovable budget), and lower thresholds that keep unmovable pages *packed* rather than spread (the opposite of a PMA's goal, because for unmovables we want concentration, not slack). An allocation that would violate a threshold triggers a rebalance of the smallest enclosing window that is within threshold, where "rebalance" = migrate movable pages out of the target pageblock so the unmovable page lands in an already-contaminated block. The rebalance-property charging argument (B.2 Thm 1) gives an `O(log² N)`-style amortized migration bound; the APMA predictor suggests keeping the "next unmovable target" near recent unmovable activity. Key design inversion: PMAs keep *free* space spread for movable/insert-heavy data; for unmovables, keep *contamination* concentrated and *free+movable* space spread.
2. **Bound migration cost per allocation explicitly, with a folklore worst case and a polylog expected case (from B.6/B.8).** Specify two guarantees: (a) worst case, any allocation of size `s` migrates at most `O(s/ε)` pages, found in a window of size `O(s/ε)` (this is provable for the local compaction scan and matches `compact_zone`'s bounded scanning); (b) in expectation/amortized over the trace, `polylog(1/ε)` pages migrated per page allocated, achieved by periodic bulk rebuilds (proactive compaction) plus substitution (when an unmovable page is freed inside a mostly-movable pageblock, fill that hole with another unmovable page of the same order from the "covering set" — the newest unmovable pageblock — instead of leaving the contamination). Because unmovable pages themselves cannot be migrated, substitution must happen at *allocation* time: record holes left by freed unmovable pages in otherwise-movable pageblocks and route the next unmovable allocation of matching order into such a hole before touching any clean pageblock. This is FKSW's substitution/"logical inflation" trick applied prospectively, and Jin's exact-size matching is automatic because buddy orders are powers of two — the case for which `O(log 1/ε)` overhead with high probability is known (B.7/B.8).
3. **Extent-size / natural-transfer-size threshold rule for unmovable allocations (from A.2's NTS and Btrfs node-size experiment).** FAST '17 shows aging is inversely related to the grouping unit and that the unit should match the hardware's reward unit. For mm: never satisfy an unmovable request from a pageblock that is currently fully free or fully movable if *any* contaminated pageblock has room (strict preference ordering, already partially in `find_suitable_fallback`); and when a new pageblock must be contaminated, pick one adjacent to existing contaminated blocks so that contamination forms large *extents* (1 GiB-aligned runs), preserving gigantic-page-capable regions elsewhere. Equivalently, apply ClassSort/AlwaysSorted (B.4) at pageblock granularity: keep contaminated pageblocks sorted to one end of each zone/section so free+movable space stays connected. B.4's Thm 2 (connect all free space with ≤ 2n moves) is the relevant primitive.
4. **Size-class regions with buffers and "small may displace large, never the reverse" (from B.5).** Reserve per-migratetype *payload* regions sized `(1+Θ(ε))×` the current volume of that type, with *buffer* pageblocks between them; an unmovable allocation may spill into a buffer of its own or a larger class; a *flush* (bulk migration) is triggered only when the buffer fills, and its cost is charged to the `Θ(ε)` volume of allocations since the last flush. This yields the P5 bound (`O((1/ε) log(1/ε))` migration cost relative to allocation cost) for *any* subadditive migration-cost function, which matters because migration cost per page differs across NUMA/CXL tiers and folio sizes. It also formalizes why `MIGRATE_HIGHATOMIC`-style reservations should be sized proportionally to recent demand rather than fixed.
5. **History independence as the specification of "no aging" (from B.3/B.7 and the list-labeling HI results).** State the top-level anti-aging theorem as a (weak) history-independence property: the distribution of the pageblock contamination map after any trace is a function of the current multiset of live unmovable allocations (plus random seed), not of the trace. This makes "aging" formally impossible and makes the Lean invariant state-based. Realistic version: WHI for the *pageblock-level* map only (not page positions within a block), achieved by randomized placement into a canonical set of contaminated pageblocks whose cardinality is `⌈(1+ε)·U/W⌉` for live unmovable volume `U` and pageblock size `W`, with migration of movable pages to maintain the canonical set as `U` changes. Expected migration per unmovable allocation is then the P6-SHI cost, `Θ(log 1/ε)` for power-of-two sizes — a small constant for `ε ≈ 5-10%`.

Supporting empirical guidance to carry into the design (A.2-A.4): (i) measure aging dynamically on the request stream, not statically; (ii) expect aging to saturate, and design the bulk "rebuild" (proactive compaction) rate so that the saturation level, not the initial slope, is acceptable; (iii) fullness is a second-order effect — budget `ε` for reallocation slack, but do not expect low utilization alone to prevent contamination; (iv) rewriting data multiple times (write amplification ≈ log factor in BetrFS) is an acceptable price for locality — the mm analog is that migrating a page `O(log 1/ε)` times over its life is the expected cost of a fragmentation-free layout.

---

## Appendix: verification status summary

| Item | Status |
|---|---|
| BetrFS FAST '15, FAST '17, HotStorage '19 papers, ;login: article | full text obtained and read |
| "File System Aging" arXiv 2401.08858 (Jan 2024) | full text obtained; **venue (ACM TOS 2024?) UNVERIFIED** |
| SplinterDB/BetrFS aging at SPAA/APOCS | **none found (UNVERIFIED negative)** |
| Cache-Oblivious B-Trees SICOMP 2005 (PMA origin) | full text obtained |
| Adaptive PMA TODS 2007 | full text obtained |
| "Anti-Persistence..." PODS 2016 (HI PMA) | full text obtained; title is "...Sparse Tables and Dictionaries"; author list confirmed |
| "Maintaining Arrays of Contiguous Objects" FCT 2009 | full text obtained; **authors are Bender, Fekete, Kamphans, Schweer** (not Farach-Colton et al.) |
| Cost-Oblivious Storage Reallocation PODS 2014 / TALG 2017 | full text obtained (TALG + arXiv) |
| FKSW "Nearly Quadratic Improvement for Memory Reallocation" SPAA 2024 | full text obtained |
| Kuszmaul FOCS 2023 SHI storage allocation | **full text not obtained**; bounds quoted from citing papers; exact statements UNVERIFIED |
| Jin STOC 2026 (follow-up) | full text obtained |
| Bender et al. "Tight Bounds for Memory Allocation With and Without Request Fragmentation" arXiv 2608.28462 | full text obtained; SODA 2027 venue UNVERIFIED |
| Online List Labeling FOCS 2022; Nearly Optimal List Labeling FOCS 2024 | full text obtained (abstract/intro read) |
| Layered List Labeling PODS 2024; Berger et al. ICALP 2022; SPAA 2013/2015 reallocation-scheduling | metadata only |
| 2023-2025 PMA papers by Bender/Kuszmaul (batch-parallel etc.) | **none found**; batch-parallel/CPMA line is Wheatman, Xu et al. |
| Bender/Farach-Colton/Kuszmaul papers on slab-allocator fragmentation | **none found** |
