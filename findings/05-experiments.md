# Experiment plan

Details, commands and feasibility notes: `research/workloads.md` (DCPerf and
mmtests are cloned under `~/workspace1/repos/`). Environment: Debian 13 arm64
guest (`~/workspace1/qemu-img/run.sh`), custom v7.3 kernel with 4 KB pages
(`pageblock_order = 9`, PUD order 18), `page_owner=on`.

## Hypotheses to test

| id | hypothesis | metric | pass criterion |
|---|---|---|---|
| H1 | v7.3 base: pollution grows roughly linearly with unmovable churn, independent of fullness | blocks with unmovable pages (kpageflags classifier), `nr_free_pages_blocks` | growth even at <50 % utilisation |
| H2 | `defrag_mode=1` removes steal pollution but does not bound the number of tainted 1 GB regions | tainted-region count over time | plateau in polluted blocks, no plateau in tainted regions |
| H3 | type-follows-content RFC (Oct 2026) cuts polluted blocks by >10× at equal unmovable volume | polluted blocks @ round 8 | matches 43–154 vs 1674–2131 in the author's test |
| H4 | superpageblock steering keeps `tainted ≤ ⌈peak/K⌉` with K ≈ 60–90 % of region | tainted regions vs computed bound from `/proc/vmstat` + kpageflags | bound never violated; slack < 2 regions |
| H5 | a lifetime-aware `pick_tainted` hook reduces *peak*-driven residue after churn ends | tainted regions 10 min after load stops | fewer than fullness-only policy |

## Suites

1. **Quick regression (<30 min, 8 GB guest)**: dentry/slab storm, fork/exec/pthread
   churn + kernel build, iperf3/memcached (skb, socket buffers), fio 64 KiB file churn
   under a memcg limit, then a THP + hugetlb 2M/1G probe before and after
   `compact_memory`; page_owner attribution of unmovable pages. ≥ 5 fresh boots per arm.
2. **Aging run (4–12 h)**: git-checkout churn, pgbench, memcached, periodic builds;
   non-destructive probes every 15 min; hourly forced compaction; arms: base,
   defrag_mode, type-follows-content, superpageblock series (apply RFCs to v7.3 in
   a branch of `repos/linux`).
3. **Host-scale**: DCPerf TaoBench/FeedSim/Django on the 72-core host or a large
   guest; Contiguitas-style partial-fragmentation protocol; record the same metrics.

## Instrumentation

* `/proc/pagetypeinfo`, `/proc/buddyinfo`, `/sys/kernel/debug/extfrag/*`,
  `/proc/vmstat` (`compact_*`, `pgmigrate_*`, `thp_fault_alloc/fallback`,
  `nr_free_pages_blocks`), `kmem:mm_page_alloc_extfrag` tracepoint (claim vs pollute
  vs steal table), `/proc/kpageflags` classifier (FREE / MOVABLE_ONLY / HAS_UNMOVABLE
  per block and per 1 GB region), page_owner for attribution.
* Derived: unmovable-block fraction `U_2M`, `U_1G`, hugepage availability now vs
  after perfect compaction, decay slope across repeated runs, and the bound check
  for H4: `tainted_regions ≤ ⌈peak_nonmovable_pages / K⌉` with
  `peak_nonmovable_pages` tracked from `nr_slab_*`, `nr_page_table_pages`,
  `nr_kernel_stack`, network memory and page_owner.
