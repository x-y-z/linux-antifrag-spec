# Quick unmovable-fragmentation regression suite

Runs the quick suite of `findings/05-experiments.md` in the `qemu-img/` VM (v7.3 dev kernel, or a
patched build selected by the arm name) and aggregates the results.
The `tfc` kernel is Rik van Riel's 2026-10-06 "keep non-movable pages out of movable pageblocks" RFC
(branch `tfc-oct2026` of repos/linux, worktree /raid/ziy/src/linux-tfc, build /raid/ziy/build/linux-tfc;
`KSRC=/raid/ziy/src/linux-tfc KBUILD=/raid/ziy/build/linux-tfc qemu-img/build-kernel.sh`). Results and interpretation: `findings/06-quick-suite-results.md`.

```
host/run-all.sh REPS SCALE      # arms in $ARMS (default "base defrag"); REP0, PORT0.  Arm = [<kernel>][defrag][-<N>g]:
                                #   <kernel> picks /raid/ziy/build/linux-<kernel>/.../Image (e.g. tfc), defrag = vm.defrag_mode=1, -3g = 3 GiB guest
host/run-arm.sh ARM REP [SCALE] # one VM on a private qcow2 overlay (/raid/ziy/vmrun), suite detached in the guest
host/summarize.py results [glob]# markdown tables (medians per arm/phase, probes, extfrag, page_owner, per-run spread)
guest/suite.sh ARM OUT [SCALE]  # phases p0–p6; writes OUT/{suite.log,snap/,probe/,extfrag_events.txt,extfrag.raw.gz,
                                #   page_owner_agg.json,fragcg.txt,fio.json,iperf.json,slabtop.txt,dmesg.txt,DONE}
guest/snap.sh, probe.sh         # one snapshot / one THP+hugetlb probe
guest/blockscan.py              # kpageflags block classifier (FREE / MOVABLE_ONLY / HAS_UNMOVABLE), --order 18 for 1 GiB
guest/pageowner_agg.py          # page_owner dump → pages by (page type, block type), blocks/regions with non-movable, call sites
guest/thp_probe.py              # mmap N GiB + MADV_HUGEPAGE, fault timing, AnonHugePages
```
The guest is reached with `host/id_vmkey` (gitignored; the public key is in the image's
`/root/.ssh/authorized_keys`). Needs the `kvm` group (`sg kvm -c ...`).

Pitfalls met while building it: a `>(tee …)` process substitution makes bash 5.2's bare `wait` hang;
`trace-cmd record` dies with a detached session (tracefs is read directly instead); the image has
~815 k free inodes; a large `buffer_size_kb` is itself a scattered unmovable allocation (keep it small);
`ALLOC_NOFRAGMENT` is implied for `ZONE_NORMAL` whenever a lower zone is populated (`-3g` arms avoid that).
