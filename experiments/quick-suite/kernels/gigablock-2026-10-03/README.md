# Rik van Riel's GigaBlocks prototype, rebased onto v7.3

Source: https://github.com/rikvanriel/linux branch `riel/gigablock-2026-10-03`, head commit
`3848a6e73a44a06b7504df83760beaee3ca4b44b` ("mm/page_alloc: count the outcome of each range a contiguous alloc tries"),
36 patches on v7.3-rc1 (merge-base `v7.3-rc1`). Design doc: https://linux-mm.org/GigaBlocks rev 6; announcement
`<20261004013657.03a63c4c@fangorn>` on linux-mm (research/linux-mm-patchsets.md §B.3).

The 36 patches were cherry-picked onto `v7.3` (tag, c03c1a14507d) without a single conflict; `git range-diff` against the
original branch shows all 36 as identical (`=`). The rebased branch is `gigablock-v7.3` of `~/workspace1/repos/linux`
(worktree `/raid/ziy/src/linux-giga`, head `5a7b3822471649463c9d77beccfe8af4bbc72122`), these files are
`git format-patch v7.3..gigablock-v7.3`. So the suite's `giga` kernel is Rik's series on the same v7.3 base as every other
kernel in `kernels/`, not on v7.3-rc1.

Build: `/raid/ziy/build/linux-giga` with the `steer10` build's `.config` (copied from `/raid/ziy/build/linux-steer-wm/.config`,
`olddefconfig` changed nothing: the series adds no Kconfig symbol). `CONFIG_CONTIG_ALLOC`, `CONFIG_HUGETLB_PAGE`,
`CONFIG_ARCH_HAS_GIGANTIC_PAGE` and `CONFIG_PAGE_OWNER` are set as in every suite kernel, so `GIGABLOCK_CAPABLE` is true
and tracking is on by default (`gigablocks=off` is the boot-time kill switch; there is no sysctl). Built 2026-11-03 with
`KSRC=/raid/ziy/src/linux-giga KBUILD=/raid/ziy/build/linux-giga ~/workspace1/qemu-img/build-kernel.sh` (no warnings).

Interfaces the suite captures (`guest/suite_giga.sh`, `snap/<tag>.giga.txt`, `snap/<tag>.gigablock_contig.txt.gz`,
`age/sample-*.txt` section `## giga`):
* `/proc/vmstat` counters `gigablock_*`, `highatomic_free_to_movable`, `contig_frozen_range_*` (46 counters);
* `/proc/zoneinfo` `free_nonmovable` per zone (exact free pages on the Unmovable + Reclaimable lists);
* debugfs `extfrag/gigablocks` (per zone and gigablock: `nonmovable_blocks`, `nonmovable_seen`, `total_blocks`;
  gigablock numbers are zone-relative, as in our `steer` file) and `extfrag/gigablock_contig` (per gigablock: how many
  pageblocks are absent / reserved / huge / in use, and the in-use pages by class slab / pgtable / kmalloc / offlru / other);
* `extfrag/gigablock_evacuate` is write-only (0200): writing a block count runs one evacuation pass by hand; nothing to read.

Geometry on the 8 GiB guest: a zone is tracked when its 1 GiB-aligned span covers >= 2 gigablocks (`GIGABLOCK_MIN_PER_ZONE`);
`ZONE_DMA` (1–4 GiB) spans 3 and `ZONE_NORMAL` (4–9 GiB) spans 5, so both are tracked (confirmed from `extfrag/gigablocks`
at boot, findings/16 §2).
