# 1 GiB probe on plain v7.3 + `contig-drain-first` (2026-11-04)

Kernel: v7.3 + the one patch of branch `contig-drain-first` (`lru_add_drain_all()` at the top of
`alloc_contig_frozen_pages()`; `drafts/linux-mm/0001-*.patch`), built from the working tree before the commit
(`uname -r` 7.3.0-kdev-dirty, same diff). Guest: 8 GiB / 8 vCPU arm64, overlay `/raid/ziy/vmrun/contig-drain.qcow2`,
cmdline `page_owner=on transparent_hugepage=madvise`, no steering sysctls (plain v7.3 placement). `guest-env.txt`: zones.

| tag | when | as is / after drain / after flush | refusals (all at `pfn_range_valid_contig`) |
|---|---|---|---|
| `boot` | 1 min after boot, idle | 3 / 3 / 3 of 3 | region 4: slab compound page at pfn 0x100002 |
| `p4` | after a 60 s copy of suite phase 4 (fio randread 2048 × 64 KiB in a 3 GiB memcg + `stress-ng --vm 2` at 90 % of it), `rm -rf` of the files, `sync`, 10 s idle | 2 / 2 / 2 of 3 | regions 4, 7: slab; 1, 3, 8: reserved; 6: order-0 `GFP_KERNEL` page from `__rb_allocate_pages` (the probe's own trace-instance ring buffer) |

No class-A (batched folio) refusal in either probe, and the as-is pass equals the drain pass in both
(`findings/13` §5.2 expectation). One run; not a full suite run.
