# gigablock-index — the exact free-buddy index inside Rik van Riel's GigaBlocks claim path (findings/17, patches 6–7: findings/29)

Seven patches (five of findings/17 on 2026-11-04, two of findings/29 on 2026-11-18) on top of `kernels/gigablock-2026-10-03/` (his 36 patches as applied on v7.3, head `5a7b3822471649463c9d77beccfe8af4bbc72122`),
branch `giga-index` of the worktree `/raid/ziy/src/linux-giga` (a worktree of `~/workspace1/repos/linux`), head
`3c6d1c0b05cf5f0755a94b388428669d3a47f5eb`. Built with the `steer10` config (`CONFIG_CONTIG_ALLOC`, `CONFIG_HUGETLB_PAGE`,
`CONFIG_ARCH_HAS_GIGANTIC_PAGE`, page_owner; `.config` identical to `linux-giga`) to `/raid/ziy/build/linux-gigaidx`
(`uname -r` = `7.3.0-kdev-00041-g3c6d1c0b05cf`; build log `/raid/ziy/build/linux-gigaidx-build.log`, no warnings). Quick-suite kernel
stem `gigaidx`; the stem `gigastrict` is the same build with `vm.gigablock_movable_strict=1` set by `guest/suite_gigaidx.sh`.

| patch | what | switch |
|---|---|---|
| 0001 | `zone->gigablock_free[gigablock][migratetype][order]`: free buddies headed in each gigablock, kept by `__add_to_free_list` / `move_to_free_list` / `__del_page_from_free_list` under `zone->lock` (the sites of patch 4 of `kernels/steer-oct2026/`), allocated in `gigablock_init()` before the first page reaches the buddy lists; debugfs `extfrag/gigablock_index` prints it (one line per gigablock and type, `NR_PAGE_ORDERS` counts) | always on |
| 0002 | `gigablock_find_block_indexed()` replaces the budgeted cursor scan in `gigablock_try()`: a gigablock whose movable counts from the request's order up are all zero is ruled out exactly and unscanned; otherwise the largest order with a buddy is taken, the buddy is found by a two-ended walk of that free list (cap 4096 entries), and one content scan of its block fills `claim_scan` as before, so `gigablock_claim_block()` is unchanged. A capped walk falls back to his scan. Counters `gigablock_claim_index_hit / _empty / _walk_miss / _stale`, `gigablock_index_walk_steps` | `vm.gigablock_index` (default 1; 0 = his scan) |
| 0003 | seeding and refill switch: `gigablock_claim_ahead_blocks()` returns at once | `vm.gigablock_claim_ahead` (default 1; token `noseed` = 0) |
| 0004 | strict refusal: a movable request gets NULL from `__rmqueue()` instead of claiming or stealing from the non-movable lists (steer-wm patch 9 on his tree); counter `gigablock_movable_refused` | `vm.gigablock_movable_strict` (default 0; stem `gigastrict` = 1) |
| 0005 | release from the poll: `gigablock_evacuation_useful()` (kcompactd's poll) runs one `nonmovable_release_excess()` pass under `zone->lock` whenever the watermark closes the evacuation gate; counter `gigablock_release_gate` | `vm.gigablock_release_gate` (default 0; token `relgate` = 1) |
| 0006 | whole-block requests through the index (findings/29 §2): `__rmqueue_gigablock()` no longer refuses `order >= pageblock_order` when the index is on — the huge zero folio's order-9 reallocations (the only such non-movable request of the mixes, ~160 per 3 h) are placed in the target gigablock by the same lookup, `gigablock_block_serves()` records the whole run and `gigablock_claim_run()` retypes and splits it; a capped walk still hands over to his scan. Counters `gigablock_claim_whole_tried / _placed` | `vm.gigablock_index_whole` (default 1; token `nowhole` = 0 restores the 5-patch behaviour) |
| 0007 | the strict refusal's watermark accounting (findings/29 §3; the port of `steer-rd` patch 15's accounting half, findings/26): `ALLOC_GIGABLOCK_NM` marks non-movable requests wherever `ALLOC_CMA` is decided; a caller without it (movable requests, kswapd's `pgdat_balanced()`, kcompactd's suitability test) has `zone->nr_free_nonmovable` counted as unusable in the order-0 check and only Movable (and CMA) buddies in the high-order loop of `__zone_watermark_ok()` — the CMA / highatomic discount pattern; `__compact_finished()` does not call a denied fallback buddy a success; a strict refusal marks the zone and `rmqueue()` wakes kswapd once the lock is dropped, once per jiffy per zone. Counters `gigablock_account_denied`, `gigablock_refuse_kswapd_wakes`. Nothing changes without `vm.gigablock_movable_strict` | `vm.gigablock_strict_account` (default 0; token `acct` = 1) |

Smoke test (2026-11-04, 8 GiB guest): index equal to `/proc/pagetypeinfo` in every zone, type and order at boot and on a quiet
guest (12 rows, 0 mismatches; consecutive reads on a busy guest differ at orders 0–3 as the free lists move between the two reads);
after a short slab + anon churn 40 index hits, 39 exact empties, 0 walk misses, 0 stale, 44 list entries walked in total, 0
partial scans; strict refused 1.37 M movable requests in a 40 s anon burst; the release pass ran 174 times from the poll and
returned 23 blocks (170 passes found no whole free block in the chosen gigablock). No warnings in dmesg.

Rebuild of 2026-11-18 (patches 6–7): branch `giga-index` head `09800c054b14`, built in place to `/raid/ziy/build/linux-gigaidx` (`uname -r` =
`7.3.0-kdev-00043-g09800c054b14`; log `/raid/ziy/build/linux-gigaidx-build2.log`, 0 warnings; the 5-patch Image is kept as
`/raid/ziy/build/linux-gigaidx/Image.p5`, `uname -r` `…-00041-g3c6d1c0b05cf`). Every run's `kernel.txt` carries the Image's sha256, so
the runs of `17` (5 patches) and `29` (7 patches) are told apart by it. Smoke test (8 GiB guest): both sysctls present; a 45 s
memory-full anon burst with `gigablock_movable_strict=1 gigablock_strict_account=1` gave 2 450 refusals, 1 337 kswapd wakes,
64 747 accounting denials, kswapd 46.9 M pages against 2.1 M direct, THP fallback 2.5 %, 0 warnings; the two order-9 zero-folio
requests of the boot went through the index (`claim_whole_tried 2 / placed 2`).

Reapply: `git worktree add /raid/ziy/src/linux-giga v7.3; git cherry-pick v7.3-rc1..riel/riel/gigablock-2026-10-03; git am kernels/gigablock-index/*.patch` (all seven); then `KSRC=/raid/ziy/src/linux-giga KBUILD=/raid/ziy/build/linux-gigaidx ~/workspace1/qemu-img/build-kernel.sh`.
