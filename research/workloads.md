# Workloads and measurement methodology for page-allocator anti-fragmentation

Scope: survey of workloads, metrics and an experiment plan for a project whose goal is to
increase availability of 2M/1G physically contiguous memory under datacenter-like load, by
reducing fragmentation caused by unmovable kernel pages.

Conventions: facts marked **(verified: local)** were read from clones under
`/home/ziy/workspace1/repos/` (DCPerf, mmtests) or from the v7.3 kernel tree at
`/home/scratch.ziy_research_1/workspace1/repos/linux`. Facts marked **(web)** come from
fetched pages, linked inline. Anything not checked is marked **UNVERIFIED**.

Environment assumed: 72-core aarch64 host, 494 GB RAM, Ubuntu 24.04, host kernel is a 64K
page kernel (`7.0.0-1019-nvidia-64k`, `hpage_pmd_size` = 512 MiB, THP `madvise`,
`vm.defrag_mode=0`); experiments run in a QEMU/KVM Debian 13 arm64 guest (8 vCPU / 8 GB
default) on a custom v7.3 kernel. Host has `stress-ng 0.17.06`, `perf`, `trace-cmd`
installed; `pdftotext` and `python3` exist, no `pip` (verified: local).

Important arm64 page-size note: the guest kernel must be built with 4K base pages so that
"2M" = PMD order 9 = pageblock order 9 and "1G" = PUD order 18. On a 64K kernel the PMD
is 512 MiB and the pageblock is 512 MiB, which does not model the x86-style 2M/1G problem
(verified: local, `/sys/kernel/mm/transparent_hugepage/hpage_pmd_size` on the host).

---

## 1. DCPerf (Meta) — https://github.com/facebookresearch/DCPerf

Clone: `/home/ziy/workspace1/repos/DCPerf` (shallow, main, cloned 2026-10-29).

### 1.1 Framework facts (verified: local, `README.md`, `README_mini.md`)

* Driver is `benchpress_cli.py` (`install`, `run`, `report score`, `system_check`,
  `list`, `info`). Jobs are defined in `benchpress/config/jobs*.yml` (39 jobs in `jobs.yml`).
* System requirements: x86_64 **or aarch64**; CentOS Stream 8/9 or Ubuntu 22.04; must run
  as root; internet access; `ulimit -n` >= 1,000,000. Python >= 3.7 with `click`,
  `pyyaml`, `tabulate`, `pandas`, `packaging` (README installs them via pip; on Debian 13
  without pip use `apt install python3-click python3-yaml python3-tabulate python3-pandas
  python3-packaging` — UNVERIFIED that the Debian versions satisfy benchpress).
* No container/Docker workflow is documented anywhere in the tree (grep of all READMEs for
  docker/podman/container returns nothing). Benchmarks are plain userspace processes, so
  they run in a VM; several need root sysctl/ulimit changes (`run_standalone.py` rewrites
  `net.ipv4.ip_local_port_range` and raises `ulimit -n`), SELinux disabled (Mediawiki), and
  some use systemd cgroups (GAPBS multi-instance).
* `system_check` reports THP status and the `perf` hook records `HugePages_Total/Free` and
  `Mapped` from `/proc/meminfo` at an interval (`benchpress/plugins/hooks/perf_monitors/README.md`).
  DCPerf has no fragmentation metric of its own.
* Stated limitation: "DCPerf benchmarks generally exert less memory bandwidth and capacity
  pressure on the test machines than the actual production workloads".
* Score = geomean of TaoBench, FeedSim, DjangoBench, Mediawiki, SparkBench; VideoTranscode
  not yet in the score.
* **DCPerf Mini** (`README_mini.md`): short versions for emulators/simulators. Measured on
  16 cores on six x86 and Arm platforms:

| Mini job | Full job | Runtime | Peak anon memory |
|---|---|---|---|
| `tao_bench_v1_mini` | `tao_bench_autoscale` | 26 s | 0.9–1.0 GiB + 2.25 GiB `/dev/shm` cache file |
| `tao_bench_v2_mini` | `tao_bench_autoscale_v2_beta` | 36–47 s | 1.0–1.2 GiB + 2.25 GiB file |
| `feedsim_dlrm_mini` | `feedsim_dlrm` | 28–29 s | 6.8–7.2 GiB (0.33 GB/thrift thread; 8 threads ≈ 3.3 GB) |
| `django_workload_mini` | `django_workload_default` | 114–125 s | 14–15.4 GiB (0.57 GB/uWSGI worker; 2 workers ≈ 3.8 GB) |
| `oss_performance_mediawiki_mini` | `oss_performance_mediawiki` | 171–184 s | 1.0–1.1 GiB |
| `spark_standalone_remote_mini` (1 GB dataset) | `spark_standalone_remote` | 25–40 s | 9.5–10.6 GiB (8 cores/8 GB worker ≈ 4 GB) |
| `video_transcode_bench_svt_mini` | `video_transcode_bench_svt` | 19–50 s | 6.6–7.5 GiB (0.4–0.5 GiB/encoder) |

### 1.2 Per-benchmark table (verified: local package READMEs unless noted)

Column "frag paths" = which kernel allocation paths that produce unmovable pages the
benchmark exercises (socket buffers/skb page frags, slab for dentries/inodes/sockets,
page tables and kernel stacks from process churn, page-cache churn feeding reclaim, THP).

| Benchmark | Models | Stack / deps | Memory | Duration | arm64 | VM/8 GB guest? | frag paths |
|---|---|---|---|---|---|---|---|
| **TaoBench** | Meta TAO look-through cache | memcached fork + memtier client, Folly, OpenSSL 3.3.2 (TLS), gflags 2.2.2 | `memsize` defaults to MemTotal; Mini uses 3 GB (`memsize`) | Full: warmup tens of minutes + `test_time` (README example: warmup 3840 s, test 720 s); Mini prep 6 min once/boot then 26–47 s | yes: `install_tao_bench_aarch64.sh`; ARM needs `iommu.passthrough=1` if IOMMU on | yes (standalone mode = server+clients on one box); needs port range + ulimit | **strong**: TCP/TLS socket buffers (skb, page frags), slab (sockets, memcached items are user anon), many threads |
| **FeedSim** | news-feed aggregation/ranking leaf node | C++ oldisim, FBThrift/Folly/wangle/fizz, jemalloc, zlib/lz4/snappy | one thrift thread/core, 0.33 GB each | converges on QPS at p95 <= 700 ms, final 5 min phase; ~30 min total; install ~30 min | yes: `install_feedsim_aarch64*.sh`; "high-performance ARM cores" need `depth=2` | yes with `thrift_threads=8` (~3.3 GB) | medium: RPC sockets, jemalloc purge churn (anon, movable), slab |
| **DjangoBench** | Instagram web tier | Python/Cinder (+JIT on x86 and AArch64 since 2026-04), uWSGI, Cassandra (JVM), memcached, siege/wrk | one worker/core at 0.57 GB + Cassandra heap (Mini uses 1536M) | `duration=5M` x `iterations=7` ≈ 35 min + warmup; Mini 2 min but needs DB built by a full run | yes: `install_django_workload_aarch64*.sh`, Ubuntu 22/24 variant | tight: 2 workers ≈ 3.8 GB + JVM; standalone role exists | medium: HTTP sockets, JVM GC (anon), page cache from Cassandra files, forked workers |
| **Mediawiki** | Facebook web serving | HHVM 3.30 (prebuilt tarballs for CentOS and Ubuntu x86_64/aarch64), nginx, MySQL/MariaDB, memcached, wrk/siege | one HHVM/core; Mini ≈ 1 GiB | `duration` 10 m (`_mlp` 11 m) + warmup; Mini 3 min; ARM warmup "may be stuck for several hours" (use `--skip-warmup` variants) | yes (CentOS 9 / Ubuntu 22.04 aarch64 listed) | yes (smallest footprint), SELinux must be off | medium: sockets, MySQL page cache, JIT code pages, many processes |
| **SparkBench** | data warehouse / query engine | Apache Spark, OpenJDK/GraalVM 17, dataset from `DCPerf-datasets` | full: >= 26 cores, 64 GB, 500 GB NVMe-over-TCP storage nodes; Mini 1 GB dataset ≈ 10 GiB, 8c/8 GB worker ≈ 4 GB | full: long (database build + queries); Mini 25–72 s | yes (prebuilt 6.4 kernels listed for aarch64) | Mini only; full requires `nvme-tcp` kernel modules and storage nodes | medium-strong: heavy page cache churn + shuffle files (reclaim), JVM anon; nvme-tcp socket buffers in full mode |
| **VideoTranscodeBench** | video encoding | ffmpeg, SVT-AV1, libaom, x264; ~42 GB CDVL clips (free registration) | 0.4–0.5 GiB/encoder; Mini 7 GiB at 16 procs | "tens of minutes", low levels "hours"; Mini 19–50 s | aarch64 branch hard-codes `-march=armv9-a` (`-mtune=neoverse-v2`); UNVERIFIED on armv8.x cores | yes with `procs=8` and a smaller clip sample; disk for dataset | weak: mostly user CPU; page cache for clips |
| **Halcyon** | local/paired distributed storage | io_uring, Folly, FBThrift, RocksDB; Ubuntu 22.04/24.04, CentOS 9/10 | needs >= 85 GB free per mount (78.8 GiB fileset) | 60 s warmup + 600 s | "both modes support x86_64 and aarch64" | not in 8 GB default guest (disk); host OK | strong: io_uring buffers, RocksDB block cache, page cache, sockets in paired mode |
| **HealthCheck** | sanity check | mm-mem (x86) / ARM `loaded-latency` (aarch64), network lat/bw to `clients`, syscall throughput, CPU freq estimate (aarch64 only); plus `sleep` job to wrap external workloads with the perf hook | small | minutes | yes | yes | none (useful to validate the rig) |
| **GAPBS multi** | graph analytics for large/tiered memory (CXL) | gapbs, OpenMP, systemd cgroups; default Kronecker-30 graph ≈ 350 GB, needs 500 GB free | huge by default | long | builds on arm64 (plain C++) UNVERIFIED | host only | weak for unmovable; large anon |
| **AdSim**, **AI_WDL** (FBGEMM, rebatch, deser, chm, pytorch GEMM dispatch) | ads inference | Folly/FBThrift/FBGEMM | varies | minutes | FBGEMM installer has arm branches | mostly | weak |
| **WDLBench**, **Schbench**, **Syscall** | micro-benchmarks (folly/zstd/openssl; scheduler; getpid/nanosleep/tcp) | small | small | seconds–minutes | yes | yes | Syscall tcp variants touch socket paths lightly |
| **Silo**, **Graph500** | internal (not public jobs) | — | — | — | — | — | — |

Takeaways for this project:

1. TaoBench is the single most relevant DCPerf component: it is a memcached-style server
   under TLS network load, and Meta attributes >73 % of unmovable pages to networking
   buffers (Contiguitas, see 2.5). In a VM with loopback clients it still exercises skb
   and socket-buffer slab allocation, but not NIC RX-ring/page_pool pages; those need a
   real NIC (host-scale plan, section 4c).
2. Mini jobs fit the 8 GB guest only with reduced worker counts; the full jobs are
   host-scale. The Mini jobs are too short (< 1 min) to *age* a system; use them as
   probes/load bursts inside a longer harness, or loop them.
3. DCPerf collects nothing about fragmentation; the instrumentation in section 3 must run
   alongside (the `sleep` job + perf hook pattern is a convenient wrapper).

---

## 2. Workloads used in the kernel community for fragmentation / compaction / THP

### 2.1 mmtests (Mel Gorman) — https://github.com/gormanm/mmtests
Clone: `/home/ziy/workspace1/repos/mmtests` (verified: local).

* **thpchallenge** (`configs/config-workload-thpchallenge-{kernel-build,fio,none}`,
  `shellpack_src/src/thpchallenge/thpchallenge.c`): N threads each fault a region of
  `THPCHALLENGE_THP_WSETSIZE/N` (default 80 % of MemTotal), optionally with
  `MADV_HUGEPAGE`; records per-fault latency, whether the fault got a huge page, and NUMA
  locality. Background "challenge" is either a kernel build (`-j NCPU`, memory limited to
  24 GB) or `fio-random-reader-inefficient` (4 fio threads, sync engine, random reads over
  many **64 KiB files** totalling 1.5x MemTotal, memory limited to 16 GB/node). Monitors:
  all `compaction:*` tracepoints plus `kmem:mm_page_alloc_extfrag`, and
  `proc-vmstat`, `proc-buddyinfo`, `proc-pagetypeinfo`, `mpstat` sampled every second.
  This is the successor of the 2018 **thpscale** / **thpfioscale** tests: the current tree
  only mentions those names in `CHANGELOG` and `bin/compare-kernels.sh` (verified: local).
  Mel described thpfioscale as "fio of many small files (64K)" on XFS to mix slab and page
  cache fragmentation with THP allocation in parallel, and thpscale as "creates a file,
  punches holes in it to create a very light form of fragmentation and then tries THP
  allocations using madvise, measuring latency and success rates"
  ([LKML Dec 2018](https://lkml.org/lkml/2018/12/5/512), web). Headline from the
  "Fragmentation avoidance improvements" series: on a 1-socket Skylake running
  thpfioscale on XFS, "extfrag events < order 0" fell from 71227 (4.19) to 548
  ([lore v3 thread](https://lore.kernel.org/lkml/20181107183822.15567-1-mgorman@techsingularity.net/t/),
  web; body not fetched, 403).
  Feasibility in the 8 GB VM: yes. Set `THPCHALLENGE_THP_WSETSIZE` to ~4–5 GB, fio
  working set ~10 GB on a virtio disk, kernel build `-j8`. Each thread-count step is a
  separate full fault pass; budget 10–20 min.
* **stutterp** (`configs/config-pagereclaim-stutterp`, `shellpack_src/src/stutterp/`):
  fio 1 MiB random writers sized to `dirty_ratio` % of RAM + a random reader over 32 x
  100 MB files + anonymous memory hogs filling the rest (total = MemTotal x
  (100+dirty_ratio)/100) + one `mmap-latency` thread; 300 s per thread count; THP is
  disabled by the config. It measures reclaim-induced latency stutter, not fragmentation,
  but is a good "page-cache + dirty writeback + anon pressure" aging background.
  Feasible in the VM (needs a test disk 1.25x the working set).
* **usemem-stress-numa-compact** (`config-workload-usemem-stress-numa-compact`): usemem
  anon 80 % of RAM, THP `defrag=always`, 60 loops x 7 iterations, 1–4 threads, with the
  compaction/extfrag tracepoints. Pure anon; useful as a compaction-cost benchmark.
* **Extfrag post-processing**: `bin/lib/MMTests/MonitorFtraceextfrag.pm` parses
  `mm_page_alloc_extfrag` lines and counts `page_alloc_extfrag`, `_bad` and `_unmovable`
  (verified: local). `monitors/watch-extfrag.sh` calls a `record-extfrag` helper that is
  not present in this checkout (verified: local) — UNVERIFIED whether it exists elsewhere.
* **stress-highalloc** (older mmtests, used by Vlastimil Babka): kernel builds in the
  background while a kernel module repeatedly attempts order-9 (or configurable)
  allocations; success rate reported in three phases (1–2 under load, 3 idle). Babka's
  methodology notes: 5 repeats per config because "the extfrag stats are quite volatile";
  post-process `mm_page_alloc_extfrag` to count how often pages are stolen per migratetype
  and which types serve as fallbacks; for kcompactd work he used `GFP_NOWAIT|__GFP_HIGH|
  __GFP_COMP` order-9 so that only background reclaim/compaction could help
  ([page stealing tweaks, 2014](https://lkml.iu.edu/hypermail/linux/kernel/1412.1/04398.html),
  [kcompactd, 2016](https://lkml.iu.edu/hypermail/linux/kernel/1602.1/01360.html),
  [reduce fragmenting fallbacks, 2017](https://lkml.iu.edu/hypermail/linux/kernel/1702.1/05361.html), web).
  The highalloc module is not in the current mmtests checkout (verified: local) — treat
  as UNVERIFIED/legacy; a userspace hugetlb `nr_hugepages` probe is the modern substitute.

### 2.2 Johannes Weiner (Meta) test setups
* **2023 RFC "mm: reliable huge page allocator" (26 patches, v6.2 base)**
  ([lore](https://lore.kernel.org/lkml/20230418191313.268131-1-hannes@cmpxchg.org/),
  [LWN mirror](https://lwn.net/Articles/929492/), web). Fleet motivation: on Meta's 64G
  webservers ~20 % of cycles handle TLB misses; unmovable allocations are < 7 % of memory
  but occupy 34 % of 2M blocks; servers fragment "within the first hour". Two tests:
  (a) *block typing*: a 20-minute kernel build under moderate pressure, then after the
  system is idle count pageblocks by type and "movable blocks holding non-LRU pages"
  (vanilla: 701 movable / 50 unmovable / 149 reclaimable, 77 movable blocks with non-LRU
  pages; patched: 457/65/159 + 219 free, 0 polluted); (b) *allocation reliability*:
  kernel build under moderate-to-high memory pressure + a concurrent process repeatedly
  faulting THPs via `madvise` — THP fault fallback 1947 → 223 (-88 %), fail rate 9.8 % →
  1.1 %, direct compaction success 7 % → 57 %, swap-out +220 %.
* **2025 "mm: reliable huge page allocator" (5 patches) → `vm.defrag_mode`**
  ([cover](https://lkml.indiana.edu/2503.1/08043.html),
  [patch 3/5](https://lkml.iu.edu/hypermail/linux/kernel/2503.1/08046.html), web; merged,
  `defrag_mode` is in v7.3 `mm/page_alloc.c`, verified: local). Test: "kernel build test,
  with additional concurrent bursts of THP allocations on a memory-constrained system",
  **15 runs**. Reported rows: Hugealloc time mean/stddev (52.7 ms → 28.9 ms, -45 %),
  kbuild real/user/sys, THP fault alloc (+35 %), THP fault fallback (-75 %), direct
  compact fail/success/rate, compact daemon/direct scanned migrate/free, alloc stall,
  kswapd/direct pages scanned/reclaimed, swap in/out, file refaults. The commit message
  of patch 3/5 adds a per-migratetype **claimer / pollute / steal** breakdown derived from
  `mm_page_alloc_extfrag` (vanilla: `pollute[movable from reclaimable]` 147136,
  `pollute[movable from unmovable]` 38835; defrag_mode=1: all pollute/steal = 0) and shows
  vanilla `thp_fault_alloc` decaying from ~62k to ~33k across the 15 runs while
  defrag_mode stays flat. This "decay over repeated runs" is the simplest aging metric.
* **2026 "mm: fix reclaim storms in defrag_mode" v2**
  ([cover](https://lkml.iu.edu/2607.2/13336.html), web): production-only evaluation (OOM
  kill rate restored to the !defrag_mode baseline after weeks on an affected workload).
  Lesson: defrag_mode shifts cost to reclaim; record PSI and swap alongside fragmentation.
* **2026 RFC "pcp buddy allocator"** ([patchew](https://patchew.org/linux/20260403194526.477775-1-hannes@cmpxchg.org/),
  web): per-CPU caches claim whole pageblocks; evaluated with kernel builds on a 32-way
  32 GB machine (-3–4 % sys time) and a synthetic alloc-on-many/free-on-few test (+1 %).
  Its "partially used blocks are remembered on drain and queued last" is a hygiene idea
  relevant here.

### 2.3 Zi Yan / Rik van Riel / 1 GB work
* Zi Yan's ">0 order folio memory compaction" (2023–24): correctness tested by mmap'ing
  files of various sizes, triggering global compaction via sysctl, and re-reading
  physical addresses; Luis Chamberlain pointed at Mel's 2018 fio-on-XFS recipe and Zi Yan
  agreed "a fragmentation metric would be useful"
  ([thread](https://lkml.iu.edu/hypermail/linux/kernel/2309.2/04968.html), web).
* Zi Yan (2026, in the "Reserved THP" RFC thread) proposed "super pageblocks" (N
  consecutive pageblocks) so anti-fragmentation works at ~1 GB granularity
  ([lkml](https://lkml.iu.edu/2606.3/12822.html), web).
* Rik van Riel, "[RFC PATCH 00/40] mm: reliable 1GB page allocation" (May 2026, on top of
  the PCP-buddy series): PUD-sized superpageblocks, steer unmovable/reclaimable/highatomic
  into already-"tainted" superpageblocks, kernel allocations fall back to small pages
  rather than taint a clean 1 GB block, a free threshold below which movable allocations
  are evacuated. Cover letter gives no workload/hardware; only "compaction 'always'
  succeeds, with a success rate of 99.96% seen in traces" and a note that compaction blows
  out PCP lists via `lru_add_drain()` ([patchew](https://patchew.org/linux/20260520150018.2491267-1-riel@surriel.com/), web).
  The lack of a published test for 1 GB reliability is a gap this project can fill.

### 2.4 Yu Zhao — TAO (THP Allocator Optimizations)
* LSF/MM 2024 topic + patch set (Feb 2024): policy zones overlaid on physical zones,
  THP shattering (reverse of collapse), THP HVO; partition 4K and THP memory so "4KB page
  allocations are fairly penalized because they are the source of fragmentation"
  ([cover](https://lore.kernel.org/linux-mm/20240229183436.4110845-1-yuzhao@google.com/),
  [LWN 964097](https://lwn.net/Articles/964097/), [LWN 974636](https://lwn.net/Articles/974636/), web).
* LPC 2024 slides (`pdftotext` of
  [LPC24_TAO.pdf](https://lpc.events/event/18/contributions/1779/attachments/1657/3473/LPC24_TAO.pdf),
  web): "Preliminary results" slide shows ChromeOS tab-switch time 111 ms (4 KB) / 105 ms
  (32 KB) / 95 ms (32 KB + TAO=30 %) and an Android (OPPO) column; related Google work:
  DEFRAG (pageblock-based allocator rewrite) and **Tetris** — estimating lifetimes of
  unmovable allocations by sampling allocation site + timestamp at alloc and computing
  lifetime at free. Tetris is directly relevant to any "group unmovable pages by expected
  lifetime" design. LWN notes the 99 % 2 MB success figure quoted in that session came
  from Weiner's series, not TAO. No server benchmark methodology is published.
* Barry Song (mTHP reliability, 2024): phones see large-folio allocation success drop to
  ~2 % after hours (from a search snippet of his LSF/MM proposal — UNVERIFIED); in a TAO
  simulation he reported >50 % fallback with a 15 % THP "virtzone"
  ([lkml](https://lkml.indiana.edu/2406.3/01490.html), web).

### 2.5 Contiguitas (CMU + Meta, ISCA 2023) — fleet methodology
Paper text extracted with `pdftotext` from
[pdl.cmu.edu](https://www.pdl.cmu.edu/ftp/associated/KZhao-Contiguitas.pdf) (web).
* Fleet study: randomly sample tens of thousands of 64 GB production servers, full scan of
  physical memory; report CDF of contiguity as % of free memory at 2 MB / 4 MB / 32 MB /
  1 GB. 23 % of servers lack a single free 2 MB region; 59 % lack 32 MB; dynamic 1 GB is
  "practically impossible". Median server: unmovable 4 KB pages = 7.6 % of pages but 34 %
  of 2 MB blocks contain one. Pearson correlation of free-2M count with uptime = 0.00286;
  servers fragment within the first hour. Sources of unmovable allocations (by
  backtracing all unmovable allocations): networking > 73 %, slab 12 %, filesystems
  (compression buffers), page tables, others ~4 %.
* Evaluation: Cooper Lake 1S 64 GB, Linux 5.12; three production services (Web, Cache A,
  Cache B = memcached fork) under live traffic with A/B load testing; metric = RPS under
  latency SLA; THP `always`, Web also allocates 2 MB and 1 GB hugetlb directly. Two
  setups: **Full Fragmentation** (run a fragmentation process before deploying) and
  **Partial Fragmentation** (run the same workload, then restart it — mimics code
  deploys). Unmovable-2MB-% profiled every 15 min from fresh boot; it "increases
  drastically within the first hour and then plateaus" (Linux 19–42 %, avg 31 %;
  Contiguitas max 9 %, avg 7 %). "Potential contiguity" metric: regions of 2M/32M/1G that
  a hypothetically perfect compaction could form. Gains 2–9 % (partial) and 7–18 % (full).
* Follow-up upstream RFC by Kaiyang Zhao (2024): confine unmovable allocations to
  non-movable zones, resize `ZONE_MOVABLE` through hotplug driven by per-type reclaim
  scan counters; based on 6.4 ([lkml](https://lkml.iu.edu/hypermail/linux/kernel/2403.2/03319.html), web).

### 2.6 Google and Meta production papers
* **Temeraire** (OSDI'21, hugepage-aware TCMalloc): fleet-wide 6 % fewer TLB-miss stalls
  and "26% reduction in memory wasted due to fragmentation"; metric = hugepage coverage of
  the heap ([usenix](https://usenix.org/conference/osdi21/presentation/hunter), web).
* **Adaptive Hugepage Subrelease** (ISMM'21): introduces a "realized fragmentation" metric
  to decide when to break huge pages when returning memory; ~1 % fleet throughput
  ([research.google](https://research.google/pubs/adaptive-hugepage-subrelease-for-non-moving-memory-allocators-in-warehouse-scale-computers/), web).
  Both are userspace-allocator views of fragmentation; useful mainly as a reminder that
  user allocators (jemalloc/TCMalloc purge) generate the movable-side churn.
* **TMO** (ASPLOS'22) / Senpai: PSI-driven proactive reclaim across millions of servers
  ([engineering.fb.com](https://engineering.fb.com/2022/06/20/data-infrastructure/transparent-memory-offloading-more-memory-at-a-fraction-of-the-cost-and-power/), web).
  Not about fragmentation, but proactive reclaim (`memory.reclaim`) is a realistic
  background that changes how often the allocator falls back; include it as a variable.
* A Meta engineering-blog post specifically on THP at scale / fragmentation was **not
  found** in searches (UNVERIFIED that one exists); the public record is the LKML series
  above and Contiguitas.

### 2.7 Generic stressors and services
| Workload | Stresses | How to run (VM) | Footprint | 8 GB VM |
|---|---|---|---|---|
| stress-ng vm class (host 0.17.06 lists: bigheap brk malloc mmap mmapfork mmaphuge mmapmany pagemove mremap vm vma …; verified: local) | anon faults, mmap/munmap churn, pcp/zone lock; `--pagemove` exercises mremap | `stress-ng --vm 4 --vm-bytes 50% --vm-keep -t 300` ; `--mmapfork 4` for fork+pagetable churn | tunable | yes |
| stress-ng kernel-object stressors | unmovable: `--sock`/`--sockmany`/`--udp` (skb, socket slab), `--dentry`/`--inode-flags`/`--getdent` (dentry/inode slab), `--fork`/`--exec`/`--pthread` (page tables, kernel stacks, mm_structs), `--epoll`, `--pipe` | `stress-ng --sock 4 --dentry 4 --dentries 200000 --fork 4 --pthread 2 -t 300` | small | yes (Debian 13 `stress-ng` ≥ 0.19 UNVERIFIED exact version) |
| fio page-cache churn (Mel's recipe) | page cache + inode/dentry slab from tens of thousands of 64 KiB files, reclaim | `[global] ioengine=sync rw=randread bs=4k direct=0 … nrfiles=N filesize=64k numjobs=4 time_based runtime=300`, total size 1.2–1.5x RAM | disk = 1.5x RAM | yes (10–12 GB virtio disk) |
| kernel compile | page cache, dentry/inode slab, thousands of short-lived processes (page tables, stacks), pipes | `make -j8 defconfig && make -j8 vmlinux modules` (time-boxed) | ~2–4 GB | yes |
| memcached + memtier_benchmark / redis + redis-benchmark | anon (movable) + TCP socket buffers (unmovable); TaoBench core | `memcached -m 2048 -t 4`; `memtier_benchmark -s 127.0.0.1 -p 11211 -P memcache_binary -t 4 -c 50 --test-time=300` | 2–3 GB | yes (Debian packages `memcached`, `redis`, `memtier-benchmark` — UNVERIFIED in trixie) |
| PostgreSQL + pgbench | shared buffers (shmem), WAL/page cache writeback, one backend process per connection (page tables), VACUUM churn | `pgbench -i -s 50; pgbench -c 32 -j 8 -T 600` | 1–3 GB + DB on disk | yes (`postgresql` + `postgresql-contrib`) |
| iperf3 loopback / virtio-net | skb and socket buffer allocation at high rate (orders 0–3 page frags), softirq | `iperf3 -s & iperf3 -c 127.0.0.1 -P 8 -t 120` | tiny | yes; NIC-ring pages only with a real NIC (host) |
| kernel selftests `tools/testing/selftests/mm/` (`transhuge-stress.c`, `compaction_test.c`, `khugepaged.c`, `split_huge_page_test.c`; verified: local) | THP fault/split loops; `compaction_test` checks that ≥ 1/4 of RAM can be obtained as hugetlb after compaction | build in the kernel tree, run in guest | small | yes |

---

## 3. Metrics and instrumentation (kernel v7.3, verified: local unless noted)

### 3.1 Static snapshots
* `/proc/buddyinfo`: free pages per order per zone. `/proc/pagetypeinfo`: free pages per
  **migratetype** per order, block counts per migratetype; counts are capped at 100000
  per cell (web: metricbeat docs; kernel prints `%6lu` with a cap). With `page_owner=on`
  it adds a "Number of mixed blocks" row (`pagetypeinfo_showmixedcount`, `mm/vmstat.c`).
  Migratetypes in v7.3: Unmovable, Movable, Reclaimable, HighAtomic, CMA, Isolate
  (`include/linux/mmzone.h`).
* `/sys/kernel/debug/extfrag/unusable_index` (per zone, per order):
  `(free_pages - free_blocks_suitable << order) * 1000 / free_pages` — share of free memory
  that cannot satisfy an order-N request (0 = none unusable, 1000 = all).
  `/sys/kernel/debug/extfrag/extfrag_index`: -1000 if a suitable block exists, else
  `1000 - (1000 + free_pages*1000/2^order) / free_blocks_total` (→0 lack of memory, →1000
  fragmentation). `vm.extfrag_threshold` (default 500) gates compaction on this index
  (`mm/vmstat.c`, `Documentation/admin-guide/sysctl/vm.rst`).
* `/proc/vmstat` counters present on this kernel: `nr_free_pages`,
  **`nr_free_pages_blocks`** (free memory held in whole free pageblocks — a direct
  "2M availability" number, added with the defrag_mode kswapd/kcompactd watermarks commit
  a211c6550efc), `nr_slab_{reclaimable,unreclaimable}`, `nr_page_table_pages`,
  `nr_kernel_stack`, `nr_anon_transparent_hugepages`, `nr_file_hugepages`,
  `pgmigrate_{success,fail}`, `thp_migration_{success,fail,split}`,
  `compact_{migrate_scanned,free_scanned,isolated,stall,fail,success,daemon_wake,daemon_migrate_scanned,daemon_free_scanned}`,
  `thp_fault_alloc`, `thp_fault_fallback`, `thp_fault_fallback_charge`,
  `thp_collapse_alloc{,_failed}`, `thp_file_alloc`, `thp_file_fallback`,
  `thp_split_page`, `thp_deferred_split_page`, `thp_underused_split_page`,
  `thp_split_pmd`, `thp_split_pud`, `htlb_buddy_alloc_{success,fail}`. Per-size mTHP
  stats: `/sys/kernel/mm/transparent_hugepage/hugepages-<size>kB/stats/anon_fault_alloc`,
  `anon_fault_fallback`, … (`Documentation/admin-guide/mm/transhuge.rst`).
  There is **no** `extfrag` vmstat counter; external-fragmentation *events* exist only as
  the tracepoint below.
* Sysctls/knobs: `vm.defrag_mode` (0/1; "recommended to enable right after boot"),
  `vm.compaction_proactiveness`, `vm.compact_unevictable_allowed`, `vm.extfrag_threshold`,
  `/proc/sys/vm/compact_memory` (write 1 = full compaction), THP `enabled`/`defrag`,
  `/sys/kernel/mm/hugepages/hugepages-{2048,1048576}kB/nr_hugepages` (1 GB uses
  `alloc_contig_range`, needs `CONFIG_CONTIG_ALLOC`).

### 3.2 Tracepoints
* `kmem:mm_page_alloc_extfrag` fields: `pfn alloc_order fallback_order alloc_migratetype
  fallback_migratetype change_ownership`; the printk adds `pageblock_order` and
  `fragmenting = fallback_order < pageblock_order` (`include/trace/events/kmem.h`). A
  fallback event with `alloc_migratetype == MIGRATE_UNMOVABLE(0)` and `fragmenting=1`
  into a Movable(1) block is the "pollution" event that creates long-lived mixed blocks.
  Migratetype numbers: 0 unmovable, 1 movable, 2 reclaimable, 3 highatomic.
* `compaction:*` (`mm_compaction_begin/end`, `_migratepages`, `_isolate_*`,
  `_try_to_compact_pages`, `_suitable/_finished`, `_defer*`, `_kcompactd_wake/_sleep`),
  `migrate:mm_migrate_pages{,_start}`, `thp:*` (`include/trace/events/*.h`).
* `page_owner`: `CONFIG_PAGE_OWNER` + boot `page_owner=on`. `/sys/kernel/debug/page_owner`
  dumps "Page allocated via order N, mask …, pid, tgid (comm), ts" + "PFN … type <mt>
  Block <n> type <mt>" + stack for every allocated page; `page_owner_stacks/show_stacks`
  (with `count_threshold`) aggregates by stack; `tools/mm/page_owner_sort`,
  `page_owner_filter` (`Documentation/mm/page_owner.rst`). The documented example stack
  (`sk_prot_alloc → sk_alloc → inet_create`) is exactly the networking-slab attribution we
  want. Overhead: page_ext memory per page + stack capture on every allocation; do not
  use it in runs that score DCPerf, use it in attribution runs.

### 3.3 Snippets

Periodic snapshot (run in the guest as root; `python3 -I` for the scanner below):

```sh
#!/bin/sh
# frag-snap.sh OUTDIR INTERVAL
out=$1; iv=${2:-10}; mkdir -p "$out"
while :; do
  t=$(date +%s)
  { echo "### $t"; cat /proc/buddyinfo; cat /proc/pagetypeinfo;
    cat /sys/kernel/debug/extfrag/unusable_index /sys/kernel/debug/extfrag/extfrag_index;
    grep -E '^(nr_free_pages|nr_free_pages_blocks|nr_slab_|nr_page_table_pages|nr_kernel_stack|nr_anon_transparent|nr_file_hugepages|pgmigrate_|compact_|thp_fault_|thp_collapse_|htlb_buddy_)' /proc/vmstat;
    cat /proc/pressure/memory; grep -E 'HugePages_(Total|Free)|AnonHugePages' /proc/meminfo;
  } >> "$out/snap.log"; sleep "$iv"; done
```

Free 2M-block count straight from `/proc/pagetypeinfo` (4K kernel, pageblock order 9):

```sh
# rows look like: "Node    0, zone   Normal, type      Movable   169 152 ... (one column per order)"
awk '$1=="Node" && $5=="type" { mt=$6; n=0
       for (i=7; i<=NF; i++) { ord=i-7; if (ord>=9) n += $i * 2^(ord-9) }
       tot[mt]+=n }
     END { for (m in tot) printf "%-12s free_2M_blocks=%d\n", m, tot[m] }' /proc/pagetypeinfo
```

Extfrag event capture and pollution breakdown (what mmtests and Weiner's commit do):

```sh
trace-cmd record -e kmem:mm_page_alloc_extfrag -e compaction:mm_compaction_begin \
   -e compaction:mm_compaction_end -o "$out/trace.dat" -- sleep "$DURATION"
trace-cmd report "$out/trace.dat" | awk '/mm_page_alloc_extfrag/ {
  for (i=1;i<=NF;i++) { split($i,kv,"="); v[kv[1]]=kv[2] }
  key = (v["fragmenting"]==1 ? "pollute" : "claim") "[" v["alloc_migratetype"] "<-" v["fallback_migratetype"] "]";
  c[key]++ } END { for (k in c) print k, c[k] }'
```

Compaction latency: `perf trace -e compaction:mm_compaction_begin,compaction:mm_compaction_end`
or, with bpftrace in the guest (`apt install bpftrace`, UNVERIFIED on Debian 13 arm64),
`bpftrace -e 'kprobe:compact_zone { @s[tid]=nsecs } kretprobe:compact_zone /@s[tid]/ { @lat=hist(nsecs-@s[tid]); delete(@s[tid]) }'`.
THP fault latency is best measured in the probe program itself (thpchallenge-style:
timestamp around the first touch of each 2 MB-aligned region, then check
`/proc/self/smaps` `AnonHugePages` or `/proc/self/pagemap` + `/proc/kpageflags` THP bit).

Pageblock classification scan (the "movable blocks holding non-LRU pages" analysis;
needs `CONFIG_PROC_PAGE_MONITOR`; flags per `Documentation/admin-guide/mm/pagemap.rst`):

```python
#!/usr/bin/env python3 -I
# blockscan.py: classify each pageblock as FREE / MOVABLE_ONLY / HAS_UNMOVABLE
import struct, re
PB_ORDER = 9                       # 4K kernel: 2 MiB pageblocks; use 18 for 1 GiB regions
LRU, SLAB, BUDDY, MMAP, ANON, SWAPBACKED, NOPAGE, PGTABLE = 5, 7, 10, 11, 12, 14, 20, 26
MOVABLE_MASK = (1<<LRU)|(1<<ANON)|(1<<SWAPBACKED)|(1<<MMAP)
zones = re.findall(r'start_pfn:\s+(\d+)[\s\S]*?spanned\s+(\d+)', open('/proc/zoneinfo').read())
f = open('/proc/kpageflags', 'rb'); tot = {'FREE':0, 'MOVABLE_ONLY':0, 'HAS_UNMOVABLE':0}
for s, n in ((int(a), int(b)) for a, b in zones):
    for pb in range(s >> PB_ORDER, (s + n) >> PB_ORDER):
        f.seek((pb << PB_ORDER) * 8); raw = f.read(8 << PB_ORDER)
        if len(raw) < 8 << PB_ORDER: break
        flags = struct.unpack('%dQ' % (len(raw)//8), raw)
        if all(fl & (1<<BUDDY) for fl in flags): tot['FREE'] += 1
        elif all(fl & ((1<<BUDDY)|MOVABLE_MASK) or fl & (1<<NOPAGE) for fl in flags): tot['MOVABLE_ONLY'] += 1
        else: tot['HAS_UNMOVABLE'] += 1
print(tot)
```

Caveat: kpageflags cannot see non-LRU-movable pages (balloon, zsmalloc, migratable slab
is not a thing) or pinned LRU pages, so MOVABLE_ONLY is an upper bound on "compactable";
confirm by running `echo 1 > /proc/sys/vm/compact_memory` and re-probing. Cross-check with
`page_owner` which records the allocation-time migratetype and gfp flags per page.

### 3.4 Proposed fragmentation scores
Record all of the following per snapshot; they answer different questions.

1. **Unmovable-block fraction** `U_2M = HAS_UNMOVABLE / total pageblocks` (and `U_1G` with
   `PB_ORDER=18`). This is Meta's "7 % of pages → 34 % of 2M blocks" metric (Contiguitas,
   Weiner 2023). It is the *permanent* part of fragmentation and the primary target of
   this project. Report also the ratio `U_2M / (unmovable pages / total pages)`, the
   "scatter factor" (ideal = 1).
2. **Hugepage availability** `A_2M(t) = (FREE + MOVABLE_ONLY) / total` = Contiguitas's
   "potential contiguity after perfect compaction"; `A_2M^now = free 2M blocks / total`
   (= `nr_free_pages_blocks` / pages-per-block, or the pagetypeinfo sum above) is the
   instantaneous, no-compaction availability. Plot both against time ("hugepage
   availability over time") and report the time to reach a plateau (Contiguitas: < 1 h).
3. **Kernel indices**: `unusable_index[order 9]` and `[order 18]` per zone, i.e. the share
   of *free* memory that is useless for 2M/1G (Mel Gorman's original metric).
4. **Dynamic pollution rate**: count of `mm_page_alloc_extfrag` events with
   `fragmenting=1` per minute, split by `alloc<-fallback` migratetype pair (Weiner's
   claim/pollute/steal table; Babka's steal counts). Unmovable←Movable pollution events
   are the ones that raise `U_2M` permanently.
5. **Probe outcome**: THP success rate = Δ`thp_fault_alloc` / (Δ`thp_fault_alloc` +
   Δ`thp_fault_fallback`) during a fixed madvise-THP fault pass, with per-fault latency
   p50/p99 (thpchallenge); hugetlb probe = pages actually obtained after
   `echo N > nr_hugepages` for 2 MB and 1 GB (`htlb_buddy_alloc_fail` delta), both
   before and after a forced `compact_memory`; compaction cost = Δ`compact_*scanned`,
   Δ`pgmigrate_success`, and `compact_zone` latency histogram.
6. **Repeat-run decay** (cheap aging score): slope of the THP probe success across k
   consecutive identical runs without reboot (Weiner's 62k → 33k example over 15 runs).

---

## 4. Proposed experiment matrix

Common kernel configuration for the v7.3 guest kernel: 4K pages, `CONFIG_TRANSPARENT_HUGEPAGE`,
`CONFIG_COMPACTION`, `CONFIG_PAGE_OWNER` + `CONFIG_PAGE_EXTENSION`, `CONFIG_DEBUG_FS`,
`CONFIG_PROC_PAGE_MONITOR`, `CONFIG_HUGETLBFS`, `CONFIG_CONTIG_ALLOC`, `CONFIG_FTRACE` +
`CONFIG_TRACEPOINTS`, `CONFIG_BPF_SYSCALL`/`CONFIG_KPROBES` (for bpftrace), `CONFIG_PSI`,
`CONFIG_MEMCG`. Boot params for attribution runs:
`page_owner=on transparent_hugepage=madvise` (or `always` for THP-heavy variants);
`trace_event=kmem:mm_page_alloc_extfrag` to catch boot-time fallbacks; set
`vm.defrag_mode={0,1}` via sysctl immediately at boot for the two baseline arms. For
performance-scoring runs drop `page_owner=on`. Always record `uname -r`, `/proc/cmdline`,
`sysctl vm`, THP sysfs, `/proc/zoneinfo` (watermarks, `min_free_kbytes`), and the
blockscan at t=0 right after boot (fresh-boot baseline; Contiguitas showed uptime is not
a predictor, so every run must start from a reboot or a documented state).

### 4a. Quick regression suite (8 vCPU / 8 GB guest, < 30 min, run ≥ 5 times per kernel)
Fresh boot → `frag-snap.sh` every 10 s + `trace-cmd record` of extfrag for the whole run.

| # | Phase (time) | Command sketch | Fragmentation mechanism targeted |
|---|---|---|---|
| 0 | baseline (1 min) | blockscan, THP+hugetlb probe (2 MB: ask 1024; 1 GB: ask 2), then free | reference availability |
| 1 | slab/dentry storm (4 min) | `stress-ng --dentry 4 --dentries 300000 --getdent 2 -t 240` in parallel with `find / -xdev -exec stat {} +` and `tar xf linux.tar` into tmpfs-backed-by-disk then `rm -rf` | dentry/inode/xattr slab (reclaimable + unmovable), negative dentries |
| 2 | process churn + build (5 min) | `stress-ng --fork 4 --exec 2 --pthread 2 -t 300` plus `timeout 300 make -j8` of a defconfig kernel | page tables, kernel stacks, mm/vma slabs, pipes (unmovable) + page cache |
| 3 | network buffers (3 min) | `iperf3 -c 127.0.0.1 -P 8 -t 90`; `memcached -m 1024 -t 4` + `memtier_benchmark … --test-time=90`; `stress-ng --sock 4 --sockmany 1 -t 60` | skb heads/frags (order 0–3), socket/TCP slab, memcached anon |
| 4 | page-cache churn under pressure (5 min) | fio 64 KiB-file randread over 10 GB (1.25x RAM) + `stress-ng --vm 2 --vm-bytes 40% --vm-keep -t 300` + a `memory.max`-limited cgroup to force reclaim | reclaim-driven fallbacks, movable/reclaimable mixing (Mel's thpfioscale recipe) |
| 5 | probe (2 min) | THP probe 4 GB `MADV_HUGEPAGE` with per-fault latency; hugetlb 2 MB/1 GB probe; blockscan; then `compact_memory` and repeat the probes | compactable vs permanent loss |
| 6 | attribution (1 min) | `page_owner_stacks/show_stacks` with `count_threshold` ~ 1000; `page_owner_filter`/`page_owner_sort -m` on the full dump; `slabtop -o` | which stacks own pages in HAS_UNMOVABLE blocks |

Record per run: scores 1–6 of section 3.4 at phase boundaries, extfrag event table, PSI
`some/full` for memory, kbuild/fio/memtier throughput (to detect regressions in the
workload itself), and the kernel log. Pass/fail is defined on medians across runs,
e.g. "U_2M after phase 4 must not exceed baseline kernel by more than X points, 1 GB probe
after compaction must obtain ≥ N pages". Optional variants: THP `always`; `defrag_mode=1`;
`page_owner` off (perf arm). A looped `tao_bench_v1_mini` (after one 6-min prep) can
replace the memcached/memtier line once DCPerf is installed in the guest.

### 4b. Aging run (hours; inspired by file-system aging work)
Conway et al. (FAST'17) aged file systems by replaying git pulls (hundreds to thousands);
Geriatrix (ATC'18) ages with profile-driven file create/delete patterns and then measures
with Filebench ([FAST'17](https://www.usenix.org/conference/fast17/technical-sessions/presentation/conway),
[ATC'18](https://usenix.org/conference/atc18/presentation/kadekodi), web). Translate to
memory: the "age" is produced by realistic, continuous churn and the "measurement" is a
non-destructive probe on a fixed cadence.

* Duration 4–12 h in a 8–16 GB guest (also run one 24 h instance). THP `always` and
  `madvise` arms; `defrag_mode` 0/1 arms; optional Senpai-like proactive reclaim arm
  (`echo 256M > memory.reclaim` every minute in the service cgroup).
* Continuous background: memcached + memtier at ~30 % CPU; PostgreSQL `pgbench -T` at low
  rate with hourly `VACUUM FULL`; nginx or Mediawiki Mini served by `wrk` at low rate.
* Periodic churn (cron-like): every 10 min `git checkout` of a different Linux tag in a
  working tree on ext4 or xfs (file create/delete storms = dentry/inode/page cache);
  every 30 min a time-boxed `make -j8` of a subsystem; every 20 min 2 min of iperf3; every
  15 min a short `stress-ng --fork/--sock` burst; log rotation (`logrotate`-style
  truncate/compress) to create reclaimable slab churn.
* Measurement every 15 min (Contiguitas cadence): snapshot, blockscan, THP probe (1 GB
  region, latency), hugetlb 2 MB/1 GB probe then release; every hour a forced
  `compact_memory` followed by the same probes (separates recoverable from permanent).
  At the end, `page_owner` stack attribution for pages inside HAS_UNMOVABLE blocks.
* Outputs: `A_2M(t)`, `A_1G(t)`, `U_2M(t)`, time-to-plateau, extfrag pollution rate per
  hour, probe success/latency over time, and workload throughput/latency over time.

### 4c. Host-scale DCPerf plan (72-core, 494 GB)
Two options: (i) boot the host into the custom v7.3 kernel (4K page build — DCPerf and
the metrics then see real NIC/page_pool buffers; needs a client machine on the same
network for TaoBench's recommended three-node setup, or standalone mode); or (ii) a large
guest (e.g. 64 vCPU / 256 GB, virtio-net multiqueue with vhost) running the server roles
while the host runs the client roles. Option (i) is more representative of the 73 %
networking share of unmovable pages; option (ii) keeps the host kernel untouched.

1. Install prerequisites (DCPerf is validated on Ubuntu 22.04; Ubuntu 24.04 is only
   explicitly handled by the Halcyon and Django `ubuntu22_24` installers — UNVERIFIED for
   the rest). `./benchpress_cli.py system_check`, then `health_check` (ARM
   `loaded-latency` memory bw/latency, syscall, network to the client).
2. Order of runs, each on a fresh boot and each with `frag-snap.sh` (30 s), extfrag
   trace, and the 15-min probe/blockscan cadence; use the `sleep` job's perf hook
   (`memstat` with `HugePages_Total`, `HugePages_Free`, `Mapped`) as the wrapper:
   * `tao_bench_autoscale` (standalone if no client; `memsize` 128–256 GB; TLS on);
   * `feedsim_dlrm` (set `depth=2` per the ARM note);
   * `django_workload_default -r standalone` (Cinder JIT on AArch64);
   * `oss_performance_mediawiki_mlp` with `--skip-warmup` fallback if ARM warmup stalls;
   * `video_transcode_bench_svt` (dataset 42 GB; `-march` flag may need editing for the
     host's core — UNVERIFIED);
   * `spark_standalone_remote_mini` 5 GB dataset (full SparkBench needs nvme-tcp storage
     nodes; skip unless available).
3. Partial-fragmentation protocol (Contiguitas): run a benchmark to completion, restart
   it, and score the second run; compare to a fresh-boot run. Record both the DCPerf
   score and `U_2M`, `A_2M`, `A_1G` before/after each benchmark, plus the 2 MB/1 GB
   hugetlb probe after the benchmark exits (with and without `compact_memory`).
4. Kernel arms: baseline v7.3, v7.3 + `defrag_mode=1`, project kernel; THP `madvise`
   (DCPerf default expectation) and `always`. Five repetitions for TaoBench and FeedSim
   (highest variance from network), three for the rest; report medians and the
   `report score --all` stdev.
5. Attribution on the host: one extra TaoBench run with `page_owner=on` to produce the
   stack breakdown of unmovable pages (expect `sk_alloc`/`page_frag`/`page_pool`,
   slab, page tables); this run is excluded from scoring.

### 4d. What to record (all tiers)
Per run directory: `cmdline`, `config.gz`, sysctls, THP sysfs, `zoneinfo` at start;
`snap.log` (section 3.3); `trace.dat` + pollution table; blockscan JSON at each probe
point; probe CSV (timestamp, requested, obtained, p50/p99 fault latency, pre/post
compaction); `vmstat` deltas per phase; PSI; workload metrics (kbuild wall time, fio
IOPS, memtier QPS/p99, DCPerf JSON); `page_owner` stacks at end; dmesg. Keep raw files so
that scores can be recomputed when the definition changes.

---

## 5. Open items / UNVERIFIED list
* Debian 13 arm64 package versions for `stress-ng`, `fio`, `memtier-benchmark`,
  `bpftrace`, `postgresql`; whether `python3-pandas` etc. satisfy benchpress without pip.
* DCPerf on Ubuntu 24.04 host and on Debian 13 guest (only CentOS 8/9 and Ubuntu 22.04
  are documented); VideoTranscodeBench's hard-coded `-march=armv9-a` on non-V2 cores.
* Mel Gorman's thpscale/thpfioscale exact job files (removed from current mmtests; only
  described in 2018 mail); `record-extfrag` helper missing from the checkout.
* Barry Song's "2 % after a few hours" phone figure (search snippet only).
* Existence of a Meta engineering-blog post on THP/fragmentation (none found).
* Contiguitas "fragmentation process" used for the Full Fragmentation setup is not
  described in the paper text we extracted.
