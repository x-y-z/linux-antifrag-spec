# Quick unmovable-fragmentation regression suite

Runs the quick suite of `findings/05-experiments.md` in the `qemu-img/` VM (v7.3 dev kernel, or a
patched build selected by the arm name) and aggregates the results.
The `tfc` kernel is Rik van Riel's 2026-10-06 "keep non-movable pages out of movable pageblocks" RFC
(branch `tfc-oct2026` of repos/linux, worktree /raid/ziy/src/linux-tfc, build /raid/ziy/build/linux-tfc;
`KSRC=/raid/ziy/src/linux-tfc KBUILD=/raid/ziy/build/linux-tfc qemu-img/build-kernel.sh`). Results and interpretation: `findings/06-quick-suite-results.md`.
The `steer` kernel is the region-steering prototype of `findings/04` §3.2 (branch `steer-oct2026`, worktree
/raid/ziy/src/linux-steer, build /raid/ziy/build/linux-steer; patches in `kernels/steer-oct2026/`): non-movable
fallbacks are steered into the 1 GiB region that already holds the most non-movable blocks (`vm.steer_nonmovable`,
`/sys/kernel/debug/steer`); the `nosteal` arm token sets bit 2 (no non-movable steal from Movable blocks); `pack` sets bit 4
(R3 best-fit refill). `findings/07`. Patch 4 (`findings/09`) replaces the sampled pick by an exact per-region, per-migratetype,
per-order index of free buddies (`zone->steer_free`; debugfs lines `zone <z> region <r> <mt> free_buddies: <counts by order>` and
`zone <z> index_check ok|MISMATCH ...`; the region number in these lines is zone-relative, add `first_region`), plus the counters `claim_fresh_forced`, `claim_deferred`, `walk_miss`, `walk_steps`, `picks`;
`vm.steer_scan` is now the cap on the free-list walk, default 4096). Arms of the patch-4 kernel use the stem `steer4`
(`/raid/ziy/build/linux-steer4` is a symlink to the `linux-steer` build), so that `results/steeragecap/` keeps the patch-1–3 runs of `findings/08`. The `cap` token runs the phase-1 storm in a 512 MB memcg; the `age` token inserts a
"phase A" of mixed churn (default `AGE_T=10800` s: anon alloc/free cycles of varying size, fork/pthread + compile loop, file-tree
slab churn, page-cache fill + `drop_caches`, a taint sample every `AGE_SAMPLE=900` s into `age/`) before phase 1, so that the
free lists no longer sit in pfn order when the storm starts (`findings/08`; set `MAXT` accordingly, e.g. 16200).

```
host/run-all.sh REPS SCALE      # arms in $ARMS (default "base defrag"); REP0, PORT0.  Arm = [<kernel>][defrag][-<N>g]:
                                #   <kernel> picks /raid/ziy/build/linux-<kernel>/.../Image (tfc, steer), defrag = vm.defrag_mode=1,
                                #   nosteal = vm.steer_nonmovable=3 (steer kernel), -3g = 3 GiB guest
host/run-arm.sh ARM REP [SCALE] # one VM on a private qcow2 overlay (/raid/ziy/vmrun), suite detached in the guest
host/summarize.py results [glob]# markdown tables (medians per arm/phase, probes, extfrag, page_owner, per-run spread)
host/taint_table.py results ARM..  # per-1 GiB-region taint tables per run and snapshot (from snap/<tag>.taint.json, region_taint.py --json)
host/age_series.py results ARM..   # the phase-A sampler series of an `age` arm: tainted regions, claims, high-order free buddies over time
host/claim_regions.py results ARM..# non-movable claims per 1 GiB region (churn / storm / rest) from extfrag.raw.gz, and the fresh claims that
                                #   opened each boot-clean region (time, fallback order, task) (findings/12)
guest/suite.sh ARM OUT [SCALE]  # phases p0–p6; writes OUT/{suite.log,snap/,probe/,extfrag_events.txt,extfrag.raw.gz,
                                #   page_owner_agg.json,fragcg.txt,fio.json,iperf.json,slabtop.txt,dmesg.txt,DONE}
guest/snap.sh, probe.sh         # one snapshot / one THP+hugetlb probe
guest/probe_1g.sh OUT TAG [N]   # the 1 GiB hugetlb probe with kprobes on the alloc_contig path, one row per 1 GiB-aligned candidate and
                                #   attempt (stage reached, the page that stopped it: pfn, kernel flags/refcount, kpageflags, page_owner), in
                                #   three passes: as is / after lru_add_drain_all / after a root-fs journal flush (findings/13); called by
                                #   suite.sh and suite_pilot.sh after the p0-after-probe, p5-before and p5-after-compact snapshots
host/probe1g_table.py results [ARM_REGEX] [--tags ..] [--md]   # the corrected capability table: old probe, clean regions (page_owner),
                                #   clean ZONE_NORMAL regions, content-free regions, and the three-pass probe with stop classes (findings/13)
guest/blockscan.py              # kpageflags block classifier (FREE / MOVABLE_ONLY / HAS_UNMOVABLE), --order 18 for 1 GiB
guest/pageowner_agg.py          # page_owner dump → pages by (page type, block type), blocks/regions with non-movable, call sites
guest/thp_probe.py              # mmap N GiB + MADV_HUGEPAGE, fault timing, AnonHugePages
guest/region_taint.py [--json]  # per-1 GiB-region taint on any kernel: kpageflags content view and page_owner view (migrated records excluded)
guest/storm_probe.sh [SECONDS]  # the phase-1 storm standalone with a 1 s sampler (storm_sampler.py): slab, typed free pools,
                                #   steer claims — the suite snapshots only the storm's survivors, this shows its peak (findings/07 §2.1.1)
host/leak_analyze.py RESULTS/arm/runX > report.md   # for a run made with SUITE_ENV=LEAK=1 (relabel kprobe trace with
                                #   stacks + raw page_owner dumps in po/): which non-movable pages sit in Movable-labelled
                                #   blocks, migrated vs allocated in place, label history of each block
```
Example: `sg kvm -c 'SUITE_ENV=LEAK=1 PORT=2222 ./host/run-arm.sh tfc-3g leak1 1'` (findings/06 §3.7, "The leak").
The guest is reached with `host/id_vmkey` (gitignored; the public key is in the image's
`/root/.ssh/authorized_keys`). Needs the `kvm` group (`sg kvm -c ...`).

Pitfalls met while building it: never edit `guest/*.sh` while a VM is running it (bash reads the shared script
incrementally and an edit garbles the parse mid-run); a `>(tee …)` process substitution makes bash 5.2's bare `wait` hang;
`trace-cmd record` dies with a detached session (tracefs is read directly instead); the image has
~815 k free inodes; a large `buffer_size_kb` is itself a scattered unmovable allocation (keep it small);
`ALLOC_NOFRAGMENT` is implied for `ZONE_NORMAL` whenever a lower zone is populated (`-3g` arms avoid that);
page_owner's page "type" is the allocation gfp's migratetype and travels with the record across migration, so
"Unmovable in Movable block" includes LRU pages compaction moved there (look for "last migrate reason";
`pageowner_agg.py` reports them separately); `gzip -c` on a debugfs file writes an empty archive — `cat` it through a pipe;
the 1 GiB hugetlb probe (`probe.sh`) is refused for a whole 1 GiB candidate by a single page held in a per-CPU LRU folio
batch or an ext4 metadata buffer the journal references, neither of which any userspace census shows — read the clean-region
counts, and `probe_1g.sh` for why a candidate failed (findings/13); the arm token `strict` is not stripped by `run-arm5.sh`
when it derives the kernel build from the arm name (pass `KERNEL=`).
