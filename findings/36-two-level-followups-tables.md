# 36 — tables

Companion to `36-two-level-followups.md`: the bounded anti-fragmentation mechanism's two-level prototype (Rik van Riel's
region accounting and whole-run relabelling, on Johannes Weiner's migratetype hygiene, with the contract of this study at
two levels), its pageblock-size control, patches 23–25 and the constant-free-memory creep. Produced by
`experiments/quick-suite/host/f36_table.py` (`big`, `dry`, `extra`) and `host/creep34_table.py`; cost figures compare
within one batch only. v2 = production form v2 (`steer10rd`, 2 MiB pageblocks); C = v2 built with 64 KiB pageblocks and
no two-level logic (`steer10rdpb4`, `rsv1024 wm1024`); H = the prototype (`hier`, patches 20–22, profile A).

## §1 64 GiB pilot batch B1 (2026-12-09, run33; no control in this batch)

arms: v2 (results/steer10rdpilotcaprsv32wmstrictacct-64g/run33), H (results/hierpilotcaprsv32wmstrictacct-64g/run33)

#### containment, end of the suite (kernel counters)

| | v2 | H |
|---|---:|---:|
| claim_tainted_1 |  | 17993 |
| claim_fresh_1 |  | 702 |
| claim_tainted | 719 | 700 |
| claim_fresh | 3 | 2 |
| claim_fresh_forced | 3 | 2 |
| walk_miss_1 |  | 0 |
| walk_miss | 0 | 0 |
| fresh_reserve_miss_1 |  | 0 |
| fresh_reserve_miss | 0 | 0 |
| mov_breach | 0 | 0 |
| viol_1 |  | 0 |
| viol_2 |  | 0 |
| nm_partial_mixed |  | 0 |
| mov_frag_nm |  | 0 |
| pcp_stale_nm |  | 0 |
| pcp_stale_mov |  | 0 |
| relabel_ungated |  | 0 |
| nm_refused_strict_1 |  | 0 |
| nm_refused_strict | 0 | 0 |
| mov_refused_strict | 7808639 | 12144 |
| mov_refused_strict_1 |  | 193673 |
| steal_tainted | 0 | 0 |
| steal_fresh | 0 | 0 |
| labelled units |  | 61076 |
| labelled units_peak |  | 61844 |
| labelled blocks |  | 1910 |
| labelled blocks_peak |  | 1934 |
| labelled regions |  | 6 |
| labelled regions_boot |  | 4 |
| labelled tfree_units |  | 6895 |
| checks | index_check=ok | index_check=ok mid_check=ok |

#### clean units per level by page_owner (census_levels.py)

| | v2 | H |
|---|---:|---:|
| p0-boot: clean unit64k | 1005441 / 1048576 | 1005242 / 1048576 |
| p0-boot: clean block2m | 31013 / 32768 | 31034 / 32768 |
| p0-boot: clean region1g | 58 / 64 | 58 / 64 |
| p0-boot: non-movable pages / per tainted unit | 333907 / 15.93 | 333907 / 15.82 |
| pA-aged: clean unit64k | 1001368 / 1048576 | 1001086 / 1048576 |
| pA-aged: clean block2m | 30872 / 32768 | 30910 / 32768 |
| pA-aged: clean region1g | 57 / 64 | 58 / 64 |
| pA-aged: non-movable pages / per tainted unit | 342825 / 13.69 | 343623 / 13.6 |
| p5-after-compact: clean unit64k | 995951 / 1048576 | 996020 / 1048576 |
| p5-after-compact: clean block2m | 30774 / 32768 | 30910 / 32768 |
| p5-after-compact: clean region1g | 57 / 64 | 58 / 64 |
| p5-after-compact: non-movable pages / per tainted unit | 429430 / 14.1 | 420847 / 13.88 |

#### probes and THP

| | v2 | H |
|---|---:|---:|
| p5-before: hugetlb 1G got/asked | 3/31 | 31/31 |
| p5-before: hugetlb 2M got/asked | 3968/3968 | 3968/3968 |
| p5-before: THP success | 1.0 | 1.0 |
| p5-after-compact: hugetlb 1G got/asked | 31/31 | 31/31 |
| p5-after-compact: hugetlb 2M got/asked | 3968/3968 | 3968/3968 |
| p5-after-compact: THP success | 1.0 | 1.0 |
| whole run: thp_fault_alloc | 3840644 | 3412677 |
| whole run: thp_fault_fallback | 2715 | 6482 |

#### cost (same batch only)

| | v2 | H |
|---|---:|---:|
| phase A: allocstall_movable | 12881 | 19067 |
| phase A: pgscan_direct | 5691915 | 8929969 |
| phase A: pgsteal_kswapd | 657753197 | 541177112 |
| phase A: compact_stall | 171582 | 172694 |
| phase A: compact_fail | 27266 | 46038 |
| phase A: pgmigrate_success | 8402231 | 11762404 |
| phase A: kswapd0 CPU s | 68.5 | 63.7 |
| phase A: kcompactd0 CPU s | 10.7 | 16.6 |
| whole run: allocstall_movable | 12881 | 19067 |
| whole run: compact_stall | 171582 | 172694 |
| whole run: pgmigrate_success | 8421062 | 11768387 |
| loopback iperf3 Gbit/s | 180.0 | 168.3 |

## §1 64 GiB pilot batch B2 (2026-12-11, run36)

arms: v2 (results/steer10rdpilotcaprsv32wmstrictacct-64g/run36), C (results/steer10rdpb4pilotcaprsv1024wm1024strictacct-64g/run36), H (results/hierpilotcaprsv32wmstrictacct-64g/run36)

#### containment, end of the suite (kernel counters)

| | v2 | C | H |
|---|---:|---:|---:|
| claim_tainted_1 |  |  | 18976 |
| claim_fresh_1 |  |  | 710 |
| claim_tainted | 720 | 822 | 708 |
| claim_fresh | 3 | 2 | 2 |
| claim_fresh_forced | 3 | 2 | 2 |
| walk_miss_1 |  |  | 0 |
| walk_miss | 0 | 40 | 0 |
| fresh_reserve_miss_1 |  |  | 0 |
| fresh_reserve_miss | 0 | 0 | 0 |
| mov_breach | 0 | 0 | 0 |
| viol_1 |  |  | 0 |
| viol_2 |  |  | 0 |
| nm_partial_mixed |  |  | 0 |
| mov_frag_nm |  |  | 0 |
| pcp_stale_nm |  |  | 0 |
| pcp_stale_mov |  |  | 0 |
| relabel_ungated |  |  | 0 |
| nm_refused_strict_1 |  |  | 0 |
| nm_refused_strict | 0 | 0 | 0 |
| mov_refused_strict | 8522696 | 5877040 | 8238 |
| mov_refused_strict_1 |  |  | 194239 |
| steal_tainted | 0 | 0 | 0 |
| steal_fresh | 0 | 0 | 0 |
| labelled units |  |  | 60148 |
| labelled units_peak |  |  | 62063 |
| labelled blocks |  |  | 1881 |
| labelled blocks_peak |  |  | 1941 |
| labelled regions |  |  | 6 |
| labelled regions_boot |  |  | 4 |
| labelled tfree_units |  |  | 4808 |
| checks | index_check=ok | index_check=ok | index_check=ok mid_check=ok |

#### clean units per level by page_owner (census_levels.py)

| | v2 | C | H |
|---|---:|---:|---:|
| p0-boot: clean unit64k | 1005257 / 1048576 | 1005195 / 1048576 | 1005231 / 1048576 |
| p0-boot: clean block2m | 31015 / 32768 | 31013 / 32768 | 31034 / 32768 |
| p0-boot: clean region1g | 58 / 64 | 58 / 64 | 58 / 64 |
| p0-boot: non-movable pages / per tainted unit | 334022 / 15.8 | 334055 / 15.79 | 334161 / 15.82 |
| pA-aged: clean unit64k | 1001018 / 1048576 | 1001189 / 1048576 | 1000730 / 1048576 |
| pA-aged: clean block2m | 30867 / 32768 | 30874 / 32768 | 30939 / 32768 |
| pA-aged: clean region1g | 57 / 64 | 58 / 64 | 58 / 64 |
| pA-aged: non-movable pages / per tainted unit | 344081 / 13.56 | 345773 / 13.74 | 345000 / 13.47 |
| p5-after-compact: clean unit64k | 995364 / 1048576 | 995855 / 1048576 | 994864 / 1048576 |
| p5-after-compact: clean block2m | 30786 / 32768 | 30820 / 32768 | 30939 / 32768 |
| p5-after-compact: clean region1g | 57 / 64 | 58 / 64 | 58 / 64 |
| p5-after-compact: non-movable pages / per tainted unit | 427053 / 13.76 | 427574 / 14.02 | 435486 / 13.83 |

#### probes and THP

| | v2 | C | H |
|---|---:|---:|---:|
| p5-before: hugetlb 1G got/asked | 31/31 | 31/31 | 31/31 |
| p5-before: hugetlb 2M got/asked | 3968/3968 | 3968/3968 | 3968/3968 |
| p5-before: THP success | 1.0 | 1.0 | 1.0 |
| p5-after-compact: hugetlb 1G got/asked | 31/31 | 31/31 | 31/31 |
| p5-after-compact: hugetlb 2M got/asked | 3968/3968 | 3968/3968 | 3968/3968 |
| p5-after-compact: THP success | 1.0 | 1.0 | 1.0 |
| whole run: thp_fault_alloc | 3617479 | 3202484 | 3091873 |
| whole run: thp_fault_fallback | 1555 | 6035 | 8081 |

#### cost (same batch only)

| | v2 | C | H |
|---|---:|---:|---:|
| phase A: allocstall_movable | 8481 | 19520 | 20776 |
| phase A: pgscan_direct | 3625313 | 9188748 | 9397676 |
| phase A: pgsteal_kswapd | 549117220 | 442701386 | 389245552 |
| phase A: compact_stall | 142867 | 166799 | 156170 |
| phase A: compact_fail | 17616 | 48612 | 46448 |
| phase A: pgmigrate_success | 6717954 | 12144437 | 12861252 |
| phase A: kswapd0 CPU s | 64.6 | 61.6 | 55.3 |
| phase A: kcompactd0 CPU s | 9.9 | 22.2 | 22.2 |
| whole run: allocstall_movable | 8481 | 19520 | 20776 |
| whole run: compact_stall | 142867 | 166799 | 156170 |
| whole run: pgmigrate_success | 6746993 | 12146489 | 12866322 |
| loopback iperf3 Gbit/s | 172.7 | 159.1 | 171.0 |

## §1 64 GiB pilot batch B3 (2026-12-11, run37)

arms: v2 (results/steer10rdpilotcaprsv32wmstrictacct-64g/run37), C (results/steer10rdpb4pilotcaprsv1024wm1024strictacct-64g/run37), H (results/hierpilotcaprsv32wmstrictacct-64g/run37)

#### containment, end of the suite (kernel counters)

| | v2 | C | H |
|---|---:|---:|---:|
| claim_tainted_1 |  |  | 17405 |
| claim_fresh_1 |  |  | 698 |
| claim_tainted | 720 | 808 | 696 |
| claim_fresh | 3 | 2 | 2 |
| claim_fresh_forced | 3 | 2 | 2 |
| walk_miss_1 |  |  | 0 |
| walk_miss | 0 | 0 | 0 |
| fresh_reserve_miss_1 |  |  | 0 |
| fresh_reserve_miss | 0 | 0 | 0 |
| mov_breach | 0 | 0 | 0 |
| viol_1 |  |  | 0 |
| viol_2 |  |  | 0 |
| nm_partial_mixed |  |  | 0 |
| mov_frag_nm |  |  | 0 |
| pcp_stale_nm |  |  | 0 |
| pcp_stale_mov |  |  | 0 |
| relabel_ungated |  |  | 0 |
| nm_refused_strict_1 |  |  | 0 |
| nm_refused_strict | 0 | 0 | 0 |
| mov_refused_strict | 8049285 | 4954891 | 406942 |
| mov_refused_strict_1 |  |  | 0 |
| steal_tainted | 0 | 0 | 0 |
| steal_fresh | 0 | 0 | 0 |
| labelled units |  |  | 60404 |
| labelled units_peak |  |  | 61721 |
| labelled blocks |  |  | 1889 |
| labelled blocks_peak |  |  | 1931 |
| labelled regions |  |  | 6 |
| labelled regions_boot |  |  | 4 |
| labelled tfree_units |  |  | 6591 |
| checks | index_check=ok | index_check=ok | index_check=ok mid_check=ok |

#### clean units per level by page_owner (census_levels.py)

| | v2 | C | H |
|---|---:|---:|---:|
| p0-boot: clean unit64k | 1005367 / 1048576 | 1005272 / 1048576 | 1005341 / 1048576 |
| p0-boot: clean block2m | 31014 / 32768 | 31013 / 32768 | 31034 / 32768 |
| p0-boot: clean region1g | 58 / 64 | 58 / 64 | 58 / 64 |
| p0-boot: non-movable pages / per tainted unit | 334085 / 15.88 | 334158 / 15.85 | 333989 / 15.9 |
| pA-aged: clean unit64k | 1000922 / 1048576 | 1001913 / 1048576 | 1001008 / 1048576 |
| pA-aged: clean block2m | 30876 / 32768 | 30881 / 32768 | 30929 / 32768 |
| pA-aged: clean region1g | 57 / 64 | 58 / 64 | 58 / 64 |
| pA-aged: non-movable pages / per tainted unit | 345953 / 13.58 | 338760 / 13.86 | 345094 / 13.62 |
| p5-after-compact: clean unit64k | 995490 / 1048576 | 995461 / 1048576 | 996319 / 1048576 |
| p5-after-compact: clean block2m | 30789 / 32768 | 30815 / 32768 | 30929 / 32768 |
| p5-after-compact: clean region1g | 57 / 64 | 58 / 64 | 58 / 64 |
| p5-after-compact: non-movable pages / per tainted unit | 438147 / 14.17 | 433425 / 14.03 | 416296 / 13.86 |

#### probes and THP

| | v2 | C | H |
|---|---:|---:|---:|
| p5-before: hugetlb 1G got/asked | 11/31 | 31/31 | 31/31 |
| p5-before: hugetlb 2M got/asked | 3968/3968 | 3968/3968 | 3968/3968 |
| p5-before: THP success | 1.0 | 1.0 | 1.0 |
| p5-after-compact: hugetlb 1G got/asked | 31/31 | 31/31 | 31/31 |
| p5-after-compact: hugetlb 2M got/asked | 3968/3968 | 3968/3968 | 3968/3968 |
| p5-after-compact: THP success | 1.0 | 1.0 | 1.0 |
| whole run: thp_fault_alloc | 3403734 | 3142004 | 3161045 |
| whole run: thp_fault_fallback | 762 | 6098 | 4555 |

#### cost (same batch only)

| | v2 | C | H |
|---|---:|---:|---:|
| phase A: allocstall_movable | 5175 | 17232 | 14704 |
| phase A: pgscan_direct | 2312280 | 7928924 | 6587211 |
| phase A: pgsteal_kswapd | 494263885 | 367650180 | 394965832 |
| phase A: compact_stall | 94999 | 123384 | 156903 |
| phase A: compact_fail | 11448 | 37165 | 42031 |
| phase A: pgmigrate_success | 3931533 | 8446807 | 9823131 |
| phase A: kswapd0 CPU s | 57.0 | 49.9 | 58.7 |
| phase A: kcompactd0 CPU s | 8.3 | 20.8 | 22.2 |
| whole run: allocstall_movable | 5175 | 17232 | 14704 |
| whole run: compact_stall | 94999 | 123384 | 156903 |
| whole run: pgmigrate_success | 3945481 | 8449290 | 9824524 |
| loopback iperf3 Gbit/s | 207.3 | 168.1 | 170.5 |

## §2 The dry-zone bench (`guest/dry_bench36.sh`): batch D36 (6 rounds, iperf 10 s) and D37 (12 rounds, 20 s)

Counter columns are per measurement (means). `nodry` = the zone as booted; `dry` = ZONE_NORMAL with no wholly free 2 MiB block and no free page in a labelled unit; `drystamp` = dry with patch 22's stamp (`vm.steer_h = 31`); `drytime` = dry with `vm.steer_refuse_timing = 1`.


#### results/hier25drybench/run36 — 72 measurements; dry state: 2122 of 2560 blocks pinned; 2145 of 2560 blocks pinned; 2122 of 2560 blocks pinned …

| iperf (Gbit/s) | n | median (min–max) | against nodry | refused walks | requests refused in the zone | attempts / walk | stamp skips | ns / refused walk | pgalloc Normal : DMA |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| nodry | 6 | 232.6 (166.1–285.8) | +0.0 % | 0 | 0 | — | 0 | — | 6.99e+07 : 0 |
| dry | 6 | 202.9 (147.7–236.4) | -12.8 % | 5.75e+06 | 2.86e+06 | 5.00 | 0 | — | 3.22e+07 : 2.28e+07 |
| drystamp | 6 | 235.3 (169.5–275.8) | +1.2 % | 5.24e+03 | 4.49e+06 | 5.00 | 8.98e+06 | — | 3.35e+07 : 3.59e+07 |
| drytime | 6 | 220.7 (164.4–253.9) | -5.1 % | 5.54e+06 | 2.75e+06 | 5.00 | 0 | 371 | 3.95e+07 : 2.2e+07 |

| files (creates/s) | n | median (min–max) | against nodry | refused walks | requests refused in the zone | attempts / walk | stamp skips | ns / refused walk | pgalloc Normal : DMA |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| nodry | 6 | 9.944e+04 (9.439e+04–1.029e+05) | +0.0 % | 0 | 0 | — | 0 | — | 6.67e+04 : 0 |
| dry | 6 | 1.005e+05 (8.28e+04–1.063e+05) | +1.1 % | 2.91e+04 | 1.45e+04 | 5.00 | 0 | — | 8.18e+03 : 5.66e+04 |
| drystamp | 6 | 9.951e+04 (9.377e+04–1.144e+05) | +0.1 % | 397 | 1.47e+04 | 5.00 | 2.91e+04 | — | 8.25e+03 : 5.65e+04 |
| drytime | 6 | 1.083e+05 (1.033e+05–1.122e+05) | +8.9 % | 2.86e+04 | 1.43e+04 | 5.00 | 0 | 410 | 7.94e+03 : 5.68e+04 |

| files (unlinks/s) | n | median (min–max) | against nodry | refused walks | requests refused in the zone | attempts / walk | stamp skips | ns / refused walk | pgalloc Normal : DMA |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| nodry | 6 | 1.192e+05 (1.052e+05–1.245e+05) | +0.0 % | 0 | 0 | — | 0 | — | 6.67e+04 : 0 |
| dry | 6 | 1.228e+05 (9.478e+04–1.341e+05) | +3.1 % | 2.91e+04 | 1.45e+04 | 5.00 | 0 | — | 8.18e+03 : 5.66e+04 |
| drystamp | 6 | 1.198e+05 (1.101e+05–1.331e+05) | +0.5 % | 397 | 1.47e+04 | 5.00 | 2.91e+04 | — | 8.25e+03 : 5.65e+04 |
| drytime | 6 | 1.3e+05 (1.222e+05–1.35e+05) | +9.1 % | 2.86e+04 | 1.43e+04 | 5.00 | 0 | 410 | 7.94e+03 : 5.68e+04 |

| anon (faults/s) | n | median (min–max) | against nodry | refused walks | requests refused in the zone | attempts / walk | stamp skips | ns / refused walk | pgalloc Normal : DMA |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| nodry | 6 | 1.601e+06 (1.308e+06–1.647e+06) | +0.0 % | 0 | 0 | — | 0 | — | 6.63e+06 : 0 |
| dry | 6 | 1.452e+06 (1.079e+06–1.6e+06) | -9.3 % | 4.26e+03 | 2.12e+03 | 3.84 | 0 | — | 6.1e+06 : 2.15e+03 |
| drystamp | 6 | 1.458e+06 (1.354e+06–1.596e+06) | -9.0 % | 1.26e+03 | 2.21e+03 | 3.66 | 3.19e+03 | — | 6.36e+06 : 2.23e+03 |
| drytime | 6 | 1.348e+06 (1.241e+06–1.53e+06) | -15.8 % | 4.83e+03 | 2.4e+03 | 3.78 | 0 | 1740 | 5.98e+06 : 2.45e+03 |


#### results/steer10rddrybench/run36 — 36 measurements; dry state: 2141 of 2560 blocks pinned; 2182 of 2560 blocks pinned; 2171 of 2560 blocks pinned …

| iperf (Gbit/s) | n | median (min–max) | against nodry | refused walks | requests refused in the zone | attempts / walk | stamp skips | ns / refused walk | pgalloc Normal : DMA |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| nodry | 6 | 219.7 (184–264) | +0.0 % | 0 | 0 | — | 0 | — | 6.71e+07 : 0 |
| dry | 6 | 203.7 (158.8–223.4) | -7.3 % | 0 | 0 | — | 0 | — | 1.54e+07 : 4.51e+07 |

| files (creates/s) | n | median (min–max) | against nodry | refused walks | requests refused in the zone | attempts / walk | stamp skips | ns / refused walk | pgalloc Normal : DMA |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| nodry | 6 | 1.002e+05 (8.039e+04–1.122e+05) | +0.0 % | 0 | 0 | — | 0 | — | 6.69e+04 : 0 |
| dry | 6 | 9.674e+04 (9.11e+04–1.1e+05) | -3.5 % | 0 | 0 | — | 0 | — | 3.43e+04 : 3.06e+04 |

| files (unlinks/s) | n | median (min–max) | against nodry | refused walks | requests refused in the zone | attempts / walk | stamp skips | ns / refused walk | pgalloc Normal : DMA |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| nodry | 6 | 1.159e+05 (1.152e+05–1.224e+05) | +0.0 % | 0 | 0 | — | 0 | — | 6.69e+04 : 0 |
| dry | 6 | 1.177e+05 (1.031e+05–1.324e+05) | +1.6 % | 0 | 0 | — | 0 | — | 3.43e+04 : 3.06e+04 |

| anon (faults/s) | n | median (min–max) | against nodry | refused walks | requests refused in the zone | attempts / walk | stamp skips | ns / refused walk | pgalloc Normal : DMA |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| nodry | 6 | 1.48e+06 (1.376e+06–1.618e+06) | +0.0 % | 0 | 0 | — | 0 | — | 6.43e+06 : 0 |
| dry | 6 | 1.378e+06 (1.203e+06–1.429e+06) | -6.9 % | 0 | 0 | — | 0 | — | 5.9e+06 : 3.82e+03 |


#### results/hier25drybench/run37 — 144 measurements; dry state: 2094 of 2560 blocks pinned; 2104 of 2560 blocks pinned; 2125 of 2560 blocks pinned …

| iperf (Gbit/s) | n | median (min–max) | against nodry | refused walks | requests refused in the zone | attempts / walk | stamp skips | ns / refused walk | pgalloc Normal : DMA |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| nodry | 12 | 267.4 (204.3–306) | +0.0 % | 0 | 0 | — | 0 | — | 1.6e+08 : 0 |
| dry | 12 | 209.5 (148.4–250.8) | -21.7 % | 1.44e+07 | 7.17e+06 | 5.00 | 0 | — | 5.61e+07 : 5.74e+07 |
| drystamp | 12 | 251.1 (196–292.5) | -6.1 % | 4.89e+03 | 1.37e+07 | 5.00 | 2.74e+07 | — | 3.89e+07 : 1.1e+08 |
| drytime | 12 | 228.9 (156.1–264.6) | -14.4 % | 1.35e+07 | 6.71e+06 | 5.00 | 0 | 346 | 6.67e+07 : 5.37e+07 |

| files (creates/s) | n | median (min–max) | against nodry | refused walks | requests refused in the zone | attempts / walk | stamp skips | ns / refused walk | pgalloc Normal : DMA |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| nodry | 12 | 1.127e+05 (1.033e+05–1.196e+05) | +0.0 % | 0 | 0 | — | 0 | — | 6.57e+04 : 0 |
| dry | 12 | 1.098e+05 (8.229e+04–1.203e+05) | -2.5 % | 3.16e+04 | 1.58e+04 | 5.00 | 0 | — | 6.12e+03 : 5.86e+04 |
| drystamp | 12 | 1.13e+05 (9.839e+04–1.224e+05) | +0.2 % | 390 | 1.56e+04 | 5.00 | 3.08e+04 | — | 6.34e+03 : 5.84e+04 |
| drytime | 12 | 1.106e+05 (8.887e+04–1.191e+05) | -1.9 % | 3.03e+04 | 1.51e+04 | 5.00 | 0 | 330 | 6.65e+03 : 5.81e+04 |

| files (unlinks/s) | n | median (min–max) | against nodry | refused walks | requests refused in the zone | attempts / walk | stamp skips | ns / refused walk | pgalloc Normal : DMA |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| nodry | 12 | 1.37e+05 (1.184e+05–1.547e+05) | +0.0 % | 0 | 0 | — | 0 | — | 6.57e+04 : 0 |
| dry | 12 | 1.377e+05 (1.044e+05–1.542e+05) | +0.5 % | 3.16e+04 | 1.58e+04 | 5.00 | 0 | — | 6.12e+03 : 5.86e+04 |
| drystamp | 12 | 1.46e+05 (1.226e+05–1.569e+05) | +6.6 % | 390 | 1.56e+04 | 5.00 | 3.08e+04 | — | 6.34e+03 : 5.84e+04 |
| drytime | 12 | 1.407e+05 (1.042e+05–1.519e+05) | +2.7 % | 3.03e+04 | 1.51e+04 | 5.00 | 0 | 330 | 6.65e+03 : 5.81e+04 |

| anon (faults/s) | n | median (min–max) | against nodry | refused walks | requests refused in the zone | attempts / walk | stamp skips | ns / refused walk | pgalloc Normal : DMA |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| nodry | 12 | 1.666e+06 (1.53e+06–1.717e+06) | +0.0 % | 0 | 0 | — | 0 | — | 7.05e+06 : 0 |
| dry | 12 | 1.58e+06 (1.455e+06–1.641e+06) | -5.1 % | 9.06e+03 | 4.52e+03 | 3.79 | 0 | — | 6.76e+06 : 4.56e+03 |
| drystamp | 12 | 1.609e+06 (1.108e+06–1.665e+06) | -3.4 % | 1.88e+03 | 4.09e+03 | 3.76 | 6.32e+03 | — | 6.67e+06 : 4.14e+03 |
| drytime | 12 | 1.562e+06 (1.252e+06–1.658e+06) | -6.3 % | 1.02e+04 | 5.11e+03 | 3.84 | 0 | 1269 | 6.49e+06 : 5.15e+03 |


#### results/steer10rddrybench/run37 — 72 measurements; dry state: 2125 of 2560 blocks pinned; 2206 of 2560 blocks pinned; 2143 of 2560 blocks pinned …

| iperf (Gbit/s) | n | median (min–max) | against nodry | refused walks | requests refused in the zone | attempts / walk | stamp skips | ns / refused walk | pgalloc Normal : DMA |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| nodry | 12 | 241.3 (217.7–302.9) | +0.0 % | 0 | 0 | — | 0 | — | 1.5e+08 : 0 |
| dry | 12 | 233.5 (172.6–287.3) | -3.2 % | 0 | 0 | — | 0 | — | 2.15e+07 : 1.18e+08 |

| files (creates/s) | n | median (min–max) | against nodry | refused walks | requests refused in the zone | attempts / walk | stamp skips | ns / refused walk | pgalloc Normal : DMA |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| nodry | 12 | 1.059e+05 (8.559e+04–1.181e+05) | +0.0 % | 0 | 0 | — | 0 | — | 6.59e+04 : 0 |
| dry | 12 | 1.092e+05 (8.451e+04–1.24e+05) | +3.1 % | 0 | 0 | — | 0 | — | 4.2e+04 : 2.28e+04 |

| files (unlinks/s) | n | median (min–max) | against nodry | refused walks | requests refused in the zone | attempts / walk | stamp skips | ns / refused walk | pgalloc Normal : DMA |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| nodry | 12 | 1.32e+05 (9.695e+04–1.51e+05) | +0.0 % | 0 | 0 | — | 0 | — | 6.59e+04 : 0 |
| dry | 12 | 1.313e+05 (1.058e+05–1.582e+05) | -0.5 % | 0 | 0 | — | 0 | — | 4.2e+04 : 2.28e+04 |

| anon (faults/s) | n | median (min–max) | against nodry | refused walks | requests refused in the zone | attempts / walk | stamp skips | ns / refused walk | pgalloc Normal : DMA |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| nodry | 12 | 1.647e+06 (1.389e+06–1.707e+06) | +0.0 % | 0 | 0 | — | 0 | — | 6.94e+06 : 0 |
| dry | 12 | 1.491e+06 (1.228e+06–1.679e+06) | -9.5 % | 0 | 0 | — | 0 | — | 6.47e+06 : 5.21e+03 |


## §3 8 GiB production mix, 3 h, five arms in one batch (L36a, 2026-12-11/12, run36): the level-0 rule and the control

H = `hier25` (patches 20–25, `steer_h` 15); Hpack = the same with the `pack` token; HL0 = `steer_h` 47 (level-0 rule on); v2; C = `steer10rdpb4`.

arms: H (results/hier25agecaprsv32wmstrictacctlat/run36), Hpack (results/hier25agecappackrsv32wmstrictacctlat/run36), HL0 (results/hier25agecaprsv32wmstrictacctlathbits47/run36), v2 (results/steer10rdagecaprsv32wmstrictacctlat/run36), C (results/steer10rdpb4agecaprsv1024wm1024strictacctlat/run36)

#### level-1 watermark pass (patch 23) — end of phase A (last churn sample)

| | H | Hpack | HL0 | v2 | C |
|---|---:|---:|---:|---:|---:|
| wm1_runs | 0 | 0 | 0 |  |  |
| wm1_units | 0 | 0 | 0 |  |  |
| wm1_noprogress | 0 | 0 | 0 |  |  |
| wm1_skip_nogain | 0 | 0 | 0 |  |  |
| wm1_expect | 0 | 0 | 0 |  |  |
| wm1_mov_pages | 0 | 0 | 0 |  |  |
| no-progress share of passes |  |  |  |  |  |

#### refused level-1 claim (patch 24) — end of phase A (last churn sample)

| | H | Hpack | HL0 | v2 | C |
|---|---:|---:|---:|---:|---:|
| nm_refused_strict_1 | 0 | 0 | 0 |  |  |
| nm_ref1_walks | 0 | 0 | 0 |  |  |
| nm_ref1_req | 0 | 0 | 0 |  |  |
| nm_ref1_req_served | 0 | 0 | 0 |  |  |
| dry1_set | 0 | 0 | 0 |  |  |
| dry1_skip | 0 | 0 | 0 |  |  |
| nm_ref1_walk_ns | 0 | 0 | 0 |  |  |
| nm_claim_walks | 0 | 0 | 0 |  |  |
| nm_claim_walk_ns | 0 | 0 | 0 |  |  |
| attempts per refused walk |  |  |  |  |  |
| ns per refused walk |  |  |  |  |  |

#### level 0 (patch 25) and the error terms — end of phase A (last churn sample)

| | H | Hpack | HL0 | v2 | C |
|---|---:|---:|---:|---:|---:|
| claim_tainted_1 | 4959 | 5376 | 5981 |  |  |
| claim_fresh_1 | 157 | 155 | 158 |  |  |
| open_0 | 2434663 | 2489503 | 2735127 |  |  |
| l0_picks | 0 | 0 | 257202993 |  |  |
| l0_served | 0 | 0 | 197661379 |  |  |
| l0_cache_hits | 0 | 0 | 187718550 |  |  |
| l0_scans | 0 | 0 | 13445277 |  |  |
| l0_scan_blocks | 0 | 0 | 856517523 |  |  |
| l0_scan_empty | 0 | 0 | 3502448 |  |  |
| scan0_cap | 0 | 0 | 13312839 |  |  |
| nm_partial_mixed | 0 | 0 | 0 |  |  |
| mov_frag_nm | 0 | 0 | 0 |  |  |
| walk_miss_1 | 0 | 0 | 0 |  |  |
| fresh_reserve_miss_1 | 0 | 0 | 0 |  |  |
| viol_1 | 0 | 0 | 0 |  |  |
| viol_2 | 0 | 0 | 0 |  |  |
| walk_miss | 0 | 0 | 0 | 0 | 0 |
| fresh_reserve_miss | 0 | 0 | 0 | 0 | 0 |
| mov_breach | 0 | 0 | 0 | 0 | 0 |
| claim_fresh | 0 | 0 | 0 | 0 | 8 |
| claim_fresh_forced | 0 | 0 | 0 | 0 | 8 |
| pcp_stale_nm | 0 | 0 | 0 |  |  |
| pcp_stale_mov | 0 | 0 | 0 |  |  |
| relabel_ungated | 0 | 0 | 0 |  |  |
| units opened at level 0 (claim_tainted_1 + claim_fresh_1 + open_0) | 2439779 | 2495034 | 2741266 |  |  |
| labelled units | 12445 | 12333 | 12445 |  |  |
| labelled units_peak | 12445 | 12333 | 12445 |  |  |
| labelled blocks | 390 | 387 | 390 |  |  |
| labelled blocks_peak | 390 | 387 | 390 |  |  |
| labelled regions | 3 | 3 | 3 |  |  |
| labelled tfree_units | 1694 | 1796 | 1639 |  |  |
| labelled units, Normal: full | 4387 | 4377 | 4704 |  |  |
| labelled units, Normal: under 1/4 free | 224 | 100 | 271 |  |  |
| labelled units, Normal: under 1/2 free | 139 | 116 | 246 |  |  |
| labelled units, Normal: 1/2 free or more | 453 | 476 | 101 |  |  |
| labelled units, Normal: wholly free | 1890 | 1912 | 1771 |  |  |
| labelled units, Normal: free pages | 35001 | 36458 | 31209 |  |  |
| labelled units, Normal: candidate blocks | 139 | 133 | 127 |  |  |
| allocated pages per labelled unit in use, Normal (kernel view, of 16) | 15.08 | 14.84 | 15.46 |  |  |
| checks | index_check=ok mid_check=ok l0_check=ok | index_check=ok mid_check=ok l0_check=ok | index_check=ok mid_check=ok l0_check=ok | index_check=ok | index_check=ok |

#### level-1 watermark pass (patch 23) — end of the suite

| | H | Hpack | HL0 | v2 | C |
|---|---:|---:|---:|---:|---:|
| wm1_runs | 0 | 0 | 0 |  |  |
| wm1_units | 0 | 0 | 0 |  |  |
| wm1_noprogress | 0 | 0 | 0 |  |  |
| wm1_skip_nogain | 0 | 0 | 0 |  |  |
| wm1_expect | 0 | 0 | 0 |  |  |
| wm1_mov_pages | 0 | 0 | 0 |  |  |
| no-progress share of passes |  |  |  |  |  |

#### refused level-1 claim (patch 24) — end of the suite

| | H | Hpack | HL0 | v2 | C |
|---|---:|---:|---:|---:|---:|
| nm_refused_strict_1 | 3079693 | 3001573 | 2061919 |  |  |
| nm_ref1_walks | 635043 | 626079 | 436230 |  |  |
| nm_ref1_req | 317315 | 312647 | 217881 |  |  |
| nm_ref1_req_served | 410 | 783 | 465 |  |  |
| dry1_set | 0 | 0 | 0 |  |  |
| dry1_skip | 0 | 0 | 0 |  |  |
| nm_ref1_walk_ns | 0 | 0 | 0 |  |  |
| nm_claim_walks | 0 | 0 | 0 |  |  |
| nm_claim_walk_ns | 0 | 0 | 0 |  |  |
| attempts per refused walk | 4.85 | 4.79 | 4.73 |  |  |
| ns per refused walk |  |  |  |  |  |

#### level 0 (patch 25) and the error terms — end of the suite

| | H | Hpack | HL0 | v2 | C |
|---|---:|---:|---:|---:|---:|
| claim_tainted_1 | 18604 | 19127 | 19475 |  |  |
| claim_fresh_1 | 380 | 377 | 370 |  |  |
| open_0 | 14593827 | 13751712 | 11652102 |  |  |
| l0_picks | 0 | 0 | 335570453 |  |  |
| l0_served | 0 | 0 | 230726884 |  |  |
| l0_cache_hits | 0 | 0 | 217552283 |  |  |
| l0_scans | 0 | 0 | 19341872 |  |  |
| l0_scan_blocks | 0 | 0 | 1232662827 |  |  |
| l0_scan_empty | 0 | 0 | 6167271 |  |  |
| scan0_cap | 0 | 0 | 19181574 |  |  |
| nm_partial_mixed | 0 | 0 | 0 |  |  |
| mov_frag_nm | 0 | 0 | 0 |  |  |
| walk_miss_1 | 0 | 0 | 0 |  |  |
| fresh_reserve_miss_1 | 0 | 0 | 0 |  |  |
| viol_1 | 0 | 0 | 0 |  |  |
| viol_2 | 0 | 0 | 0 |  |  |
| walk_miss | 0 | 0 | 0 | 0 | 0 |
| fresh_reserve_miss | 0 | 0 | 0 | 0 | 0 |
| mov_breach | 0 | 0 | 0 | 0 | 0 |
| claim_fresh | 0 | 0 | 0 | 1 | 8 |
| claim_fresh_forced | 0 | 0 | 0 | 1 | 8 |
| pcp_stale_nm | 0 | 0 | 0 |  |  |
| pcp_stale_mov | 0 | 0 | 0 |  |  |
| relabel_ungated | 0 | 0 | 0 |  |  |
| units opened at level 0 (claim_tainted_1 + claim_fresh_1 + open_0) | 14612811 | 13771216 | 11671947 |  |  |
| labelled units | 19520 | 19392 | 19232 |  |  |
| labelled units_peak | 19551 | 19405 | 19246 |  |  |
| labelled blocks | 610 | 606 | 601 |  |  |
| labelled blocks_peak | 611 | 607 | 602 |  |  |
| labelled regions | 3 | 3 | 3 |  |  |
| labelled tfree_units | 5767 | 4528 | 5419 |  |  |
| labelled units, Normal: full | 4656 | 4012 | 4322 |  |  |
| labelled units, Normal: under 1/4 free | 576 | 1269 | 601 |  |  |
| labelled units, Normal: under 1/2 free | 521 | 699 | 775 |  |  |
| labelled units, Normal: 1/2 free or more | 1956 | 3107 | 2601 |  |  |
| labelled units, Normal: wholly free | 2968 | 2134 | 3594 |  |  |
| labelled units, Normal: free pages | 76606 | 77652 | 95460 |  |  |
| labelled units, Normal: candidate blocks | 263 | 280 | 300 |  |  |
| allocated pages per labelled unit in use, Normal (kernel view, of 16) | 12.22 | 11.21 | 11.43 |  |  |
| checks | index_check=ok mid_check=ok l0_check=ok | index_check=ok mid_check=ok l0_check=ok | index_check=ok mid_check=ok l0_check=ok | index_check=ok | index_check=ok |

#### clean units per level by page_owner (census_levels.py)

| | H | Hpack | HL0 | v2 | C |
|---|---:|---:|---:|---:|---:|
| boot: clean unit64k | 122672 / 131072 | 122672 / 131072 | 122681 / 131072 | 122658 / 131072 | 122688 / 131072 |
| boot: clean block2m | 3817 / 4096 | 3817 / 4096 | 3817 / 4096 | 3806 / 4096 | 3805 / 4096 |
| boot: clean region1g | 5 / 8 | 5 / 8 | 5 / 8 | 5 / 8 | 5 / 8 |
| boot: tainted unit64k by page_owner | 3841 | 3841 | 3832 | 3863 | 3827 |
| boot: non-movable pages | 59174 | 59325 | 59273 | 59291 | 59260 |
| boot: pages per tainted unit (page_owner) | 15.41 | 15.45 | 15.47 | 15.35 | 15.48 |
| end of phase A: clean unit64k | 121456 / 131072 | 121285 / 131072 | 121237 / 131072 | 121169 / 131072 | 121308 / 131072 |
| end of phase A: clean block2m | 3737 / 4096 | 3738 / 4096 | 3735 / 4096 | 3730 / 4096 | 3681 / 4096 |
| end of phase A: clean region1g | 5 / 8 | 5 / 8 | 5 / 8 | 5 / 8 | 4 / 8 |
| end of phase A: tainted unit64k by page_owner | 5057 | 5228 | 5276 | 5352 | 5207 |
| end of phase A: non-movable pages | 68202 | 67985 | 70716 | 73329 | 68610 |
| end of phase A: pages per tainted unit (page_owner) | 13.49 | 13.0 | 13.4 | 13.7 | 13.18 |
| end of suite: clean unit64k | 118216 / 131072 | 116880 / 131072 | 117803 / 131072 | 114961 / 131072 | 116395 / 131072 |
| end of suite: clean block2m | 3514 / 4096 | 3511 / 4096 | 3512 / 4096 | 3493 / 4096 | 3421 / 4096 |
| end of suite: clean region1g | 5 / 8 | 5 / 8 | 5 / 8 | 4 / 8 | 4 / 8 |
| end of suite: tainted unit64k by page_owner | 8297 | 9633 | 8710 | 11560 | 10120 |
| end of suite: non-movable pages | 95949 | 104360 | 96044 | 132752 | 112724 |
| end of suite: pages per tainted unit (page_owner) | 11.56 | 10.83 | 11.03 | 11.48 | 11.14 |
| max over churn samples: tainted unit64k | 5411 | 5444 | 5426 | 5454 | 5453 |
| min over churn samples: clean block2m | 3735 | 3738 | 3735 | 3723 | 3663 |

#### cost (same batch only)

| | H | Hpack | HL0 | v2 | C |
|---|---:|---:|---:|---:|---:|
| phase A: allocstall_movable | 2671 | 2294 | 2513 | 1036 | 8629 |
| phase A: allocstall_normal | 0 | 0 | 0 | 0 | 0 |
| phase A: pgscan_direct | 856866 | 620804 | 729376 | 473419 | 2212980 |
| phase A: pgsteal_direct | 840429 | 610223 | 726734 | 471544 | 2183903 |
| phase A: pgscan_kswapd | 24161304 | 22513082 | 25166789 | 17562589 | 25417260 |
| phase A: pgsteal_kswapd | 23969869 | 22389184 | 24989463 | 17457541 | 25253300 |
| phase A: compact_stall | 30795 | 30583 | 33031 | 17118 | 55669 |
| phase A: compact_fail | 5523 | 4745 | 4980 | 1910 | 11722 |
| phase A: compact_success | 25272 | 25838 | 28051 | 15208 | 43947 |
| phase A: pgmigrate_success | 18374061 | 18144728 | 18058740 | 43984809 | 7377626 |
| phase A: thp_fault_alloc | 4211964 | 4147876 | 4133077 | 4251573 | 4177955 |
| phase A: thp_fault_fallback | 1072 | 1022 | 1086 | 181 | 4531 |
| phase A: oom_kill | 0 | 0 | 0 | 0 | 0 |
| phase A: kswapd0 CPU s | 3.6 | 3.3 | 3.8 | 2.1 | 4.0 |
| phase A: kcompactd0 CPU s | 124.3 | 124.4 | 120.1 | 181.3 | 16.6 |
| loopback iperf3 Gbit/s | 141.5 | 130.4 | 121.9 | 129.3 | 134.6 |
| churn sampler: THP success mean / min | 1.000 / 1.000 | 1.000 / 1.000 | 1.000 / 1.000 | 1.000 / 1.000 | 0.993 / 0.814 |

## §4 8 GiB memory-full pilot mix, five arms in one batch (L36p, 2026-12-12, run36)

arms: H (results/hier25pilotcaprsv32wmstrictacctlat/run36), Hpack (results/hier25pilotcappackrsv32wmstrictacctlat/run36), HL0 (results/hier25pilotcaprsv32wmstrictacctlathbits47/run36), v2 (results/steer10rdpilotcaprsv32wmstrictacctlat/run36), C (results/steer10rdpb4pilotcaprsv1024wm1024strictacctlat/run36)

#### level-1 watermark pass (patch 23) — end of phase A (last churn sample)

| | H | Hpack | HL0 | v2 | C |
|---|---:|---:|---:|---:|---:|
| wm1_runs | 0 | 0 | 0 |  |  |
| wm1_units | 0 | 0 | 0 |  |  |
| wm1_noprogress | 0 | 0 | 0 |  |  |
| wm1_skip_nogain | 0 | 0 | 0 |  |  |
| wm1_expect | 0 | 0 | 0 |  |  |
| wm1_mov_pages | 0 | 0 | 0 |  |  |
| no-progress share of passes |  |  |  |  |  |

#### refused level-1 claim (patch 24) — end of phase A (last churn sample)

| | H | Hpack | HL0 | v2 | C |
|---|---:|---:|---:|---:|---:|
| nm_refused_strict_1 | 0 | 0 | 0 |  |  |
| nm_ref1_walks | 0 | 0 | 0 |  |  |
| nm_ref1_req | 0 | 0 | 0 |  |  |
| nm_ref1_req_served | 0 | 0 | 0 |  |  |
| dry1_set | 0 | 0 | 0 |  |  |
| dry1_skip | 0 | 0 | 0 |  |  |
| nm_ref1_walk_ns | 0 | 0 | 0 |  |  |
| nm_claim_walks | 0 | 0 | 0 |  |  |
| nm_claim_walk_ns | 0 | 0 | 0 |  |  |
| attempts per refused walk |  |  |  |  |  |
| ns per refused walk |  |  |  |  |  |

#### level 0 (patch 25) and the error terms — end of phase A (last churn sample)

| | H | Hpack | HL0 | v2 | C |
|---|---:|---:|---:|---:|---:|
| claim_tainted_1 | 4323 | 4695 | 4043 |  |  |
| claim_fresh_1 | 147 | 162 | 164 |  |  |
| open_0 | 342496 | 369595 | 393715 |  |  |
| l0_picks | 0 | 0 | 59036515 |  |  |
| l0_served | 0 | 0 | 49792540 |  |  |
| l0_cache_hits | 0 | 0 | 47670573 |  |  |
| l0_scans | 0 | 0 | 2665731 |  |  |
| l0_scan_blocks | 0 | 0 | 169502855 |  |  |
| l0_scan_empty | 0 | 0 | 543764 |  |  |
| scan0_cap | 0 | 0 | 2632854 |  |  |
| nm_partial_mixed | 0 | 0 | 0 |  |  |
| mov_frag_nm | 0 | 0 | 0 |  |  |
| walk_miss_1 | 0 | 0 | 0 |  |  |
| fresh_reserve_miss_1 | 0 | 0 | 0 |  |  |
| viol_1 | 0 | 0 | 0 |  |  |
| viol_2 | 0 | 0 | 0 |  |  |
| walk_miss | 0 | 0 | 0 | 0 | 0 |
| fresh_reserve_miss | 0 | 0 | 0 | 0 | 0 |
| mov_breach | 0 | 0 | 0 | 0 | 0 |
| claim_fresh | 0 | 0 | 0 | 0 | 1 |
| claim_fresh_forced | 0 | 0 | 0 | 0 | 1 |
| pcp_stale_nm | 0 | 0 | 0 |  |  |
| pcp_stale_mov | 0 | 0 | 0 |  |  |
| relabel_ungated | 0 | 0 | 0 |  |  |
| units opened at level 0 (claim_tainted_1 + claim_fresh_1 + open_0) | 346966 | 374452 | 397922 |  |  |
| labelled units | 12093 | 12585 | 12621 |  |  |
| labelled units_peak | 12093 | 12585 | 12621 |  |  |
| labelled blocks | 379 | 395 | 396 |  |  |
| labelled blocks_peak | 379 | 395 | 396 |  |  |
| labelled regions | 3 | 3 | 3 |  |  |
| labelled tfree_units | 1413 | 2031 | 1529 |  |  |
| labelled units, Normal: full | 4570 | 3867 | 3863 |  |  |
| labelled units, Normal: under 1/4 free | 406 | 180 | 113 |  |  |
| labelled units, Normal: under 1/2 free | 77 | 410 | 368 |  |  |
| labelled units, Normal: 1/2 free or more | 207 | 569 | 864 |  |  |
| labelled units, Normal: wholly free | 1481 | 2207 | 2061 |  |  |
| labelled units, Normal: free pages | 26598 | 43233 | 44585 |  |  |
| labelled units, Normal: candidate blocks | 118 | 146 | 137 |  |  |
| allocated pages per labelled unit in use, Normal (kernel view, of 16) | 15.45 | 14.42 | 13.77 |  |  |
| checks | index_check=ok mid_check=ok l0_check=ok | index_check=ok mid_check=ok l0_check=ok | index_check=ok mid_check=ok l0_check=ok | index_check=ok | index_check=ok |

#### level-1 watermark pass (patch 23) — end of the suite

| | H | Hpack | HL0 | v2 | C |
|---|---:|---:|---:|---:|---:|
| wm1_runs | 0 | 0 | 0 |  |  |
| wm1_units | 0 | 0 | 0 |  |  |
| wm1_noprogress | 0 | 0 | 0 |  |  |
| wm1_skip_nogain | 0 | 0 | 0 |  |  |
| wm1_expect | 0 | 0 | 0 |  |  |
| wm1_mov_pages | 0 | 0 | 0 |  |  |
| no-progress share of passes |  |  |  |  |  |

#### refused level-1 claim (patch 24) — end of the suite

| | H | Hpack | HL0 | v2 | C |
|---|---:|---:|---:|---:|---:|
| nm_refused_strict_1 | 6508172 | 4104214 | 17187039 |  |  |
| nm_ref1_walks | 1310791 | 831297 | 3446839 |  |  |
| nm_ref1_req | 638880 | 415370 | 1578326 |  |  |
| nm_ref1_req_served | 33023 | 556 | 289982 |  |  |
| dry1_set | 0 | 0 | 0 |  |  |
| dry1_skip | 0 | 0 | 0 |  |  |
| nm_ref1_walk_ns | 0 | 0 | 0 |  |  |
| nm_claim_walks | 0 | 0 | 0 |  |  |
| nm_claim_walk_ns | 0 | 0 | 0 |  |  |
| attempts per refused walk | 4.97 | 4.94 | 4.99 |  |  |
| ns per refused walk |  |  |  |  |  |

#### level 0 (patch 25) and the error terms — end of the suite

| | H | Hpack | HL0 | v2 | C |
|---|---:|---:|---:|---:|---:|
| claim_tainted_1 | 17408 | 17173 | 16223 |  |  |
| claim_fresh_1 | 375 | 379 | 386 |  |  |
| open_0 | 13267850 | 10526681 | 9191418 |  |  |
| l0_picks | 0 | 0 | 120935869 |  |  |
| l0_served | 0 | 0 | 60729900 |  |  |
| l0_cache_hits | 0 | 0 | 57532927 |  |  |
| l0_scans | 0 | 0 | 6738502 |  |  |
| l0_scan_blocks | 0 | 0 | 428540975 |  |  |
| l0_scan_empty | 0 | 0 | 3541529 |  |  |
| scan0_cap | 0 | 0 | 6675405 |  |  |
| nm_partial_mixed | 0 | 0 | 0 |  |  |
| mov_frag_nm | 0 | 0 | 0 |  |  |
| walk_miss_1 | 0 | 0 | 0 |  |  |
| fresh_reserve_miss_1 | 0 | 0 | 0 |  |  |
| viol_1 | 0 | 0 | 0 |  |  |
| viol_2 | 0 | 0 | 0 |  |  |
| walk_miss | 0 | 0 | 0 | 0 | 0 |
| fresh_reserve_miss | 0 | 0 | 0 | 0 | 0 |
| mov_breach | 0 | 0 | 0 | 0 | 0 |
| claim_fresh | 0 | 0 | 0 | 1 | 1 |
| claim_fresh_forced | 0 | 0 | 0 | 1 | 1 |
| pcp_stale_nm | 0 | 0 | 0 |  |  |
| pcp_stale_mov | 0 | 0 | 0 |  |  |
| relabel_ungated | 0 | 0 | 0 |  |  |
| units opened at level 0 (claim_tainted_1 + claim_fresh_1 + open_0) | 13285633 | 10544233 | 9208027 |  |  |
| labelled units | 19384 | 19552 | 19680 |  |  |
| labelled units_peak | 19384 | 19556 | 19682 |  |  |
| labelled blocks | 606 | 611 | 615 |  |  |
| labelled blocks_peak | 606 | 612 | 616 |  |  |
| labelled regions | 3 | 3 | 3 |  |  |
| labelled tfree_units | 4224 | 4951 | 2704 |  |  |
| labelled units, Normal: full | 3932 | 4274 | 4784 |  |  |
| labelled units, Normal: under 1/4 free | 1275 | 931 | 820 |  |  |
| labelled units, Normal: under 1/2 free | 763 | 640 | 923 |  |  |
| labelled units, Normal: 1/2 free or more | 2812 | 2348 | 3076 |  |  |
| labelled units, Normal: wholly free | 1575 | 2452 | 562 |  |  |
| labelled units, Normal: free pages | 65640 | 72856 | 50222 |  |  |
| labelled units, Normal: candidate blocks | 252 | 263 | 249 |  |  |
| allocated pages per labelled unit in use, Normal (kernel view, of 16) | 11.40 | 11.90 | 11.71 |  |  |
| checks | index_check=ok mid_check=ok l0_check=ok | index_check=ok mid_check=ok l0_check=ok | index_check=ok mid_check=ok l0_check=ok | index_check=ok | index_check=ok |

#### clean units per level by page_owner (census_levels.py)

| | H | Hpack | HL0 | v2 | C |
|---|---:|---:|---:|---:|---:|
| boot: clean unit64k | 122649 / 131072 | 122657 / 131072 | 122649 / 131072 | 122670 / 131072 | 122680 / 131072 |
| boot: clean block2m | 3817 / 4096 | 3817 / 4096 | 3817 / 4096 | 3805 / 4096 | 3805 / 4096 |
| boot: clean region1g | 5 / 8 | 5 / 8 | 5 / 8 | 5 / 8 | 5 / 8 |
| boot: tainted unit64k by page_owner | 3864 | 3856 | 3864 | 3851 | 3835 |
| boot: non-movable pages | 59176 | 59379 | 59240 | 59164 | 59278 |
| boot: pages per tainted unit (page_owner) | 15.31 | 15.4 | 15.33 | 15.36 | 15.46 |
| end of phase A: clean unit64k | 121034 / 131072 | 121389 / 131072 | 121115 / 131072 | 121053 / 131072 | 120999 / 131072 |
| end of phase A: clean block2m | 3743 / 4096 | 3732 / 4096 | 3742 / 4096 | 3725 / 4096 | 3698 / 4096 |
| end of phase A: clean region1g | 5 / 8 | 5 / 8 | 5 / 8 | 5 / 8 | 4 / 8 |
| end of phase A: tainted unit64k by page_owner | 5479 | 5124 | 5398 | 5468 | 5516 |
| end of phase A: non-movable pages | 73543 | 71323 | 73175 | 73896 | 71845 |
| end of phase A: pages per tainted unit (page_owner) | 13.42 | 13.92 | 13.56 | 13.51 | 13.02 |
| end of suite: clean unit64k | 116384 / 131072 | 116952 / 131072 | 114609 / 131072 | 117763 / 131072 | 114536 / 131072 |
| end of suite: clean block2m | 3505 / 4096 | 3500 / 4096 | 3497 / 4096 | 3501 / 4096 | 3423 / 4096 |
| end of suite: clean region1g | 5 / 8 | 5 / 8 | 5 / 8 | 4 / 8 | 4 / 8 |
| end of suite: tainted unit64k by page_owner | 10129 | 9561 | 11904 | 8758 | 11979 |
| end of suite: non-movable pages | 108499 | 102640 | 131038 | 96301 | 131934 |
| end of suite: pages per tainted unit (page_owner) | 10.71 | 10.74 | 11.01 | 11.0 | 11.01 |
| max over churn samples: tainted unit64k | 5479 | 5260 | 5427 | 5497 | 5586 |
| min over churn samples: clean block2m | 3741 | 3727 | 3741 | 3725 | 3684 |

#### cost (same batch only)

| | H | Hpack | HL0 | v2 | C |
|---|---:|---:|---:|---:|---:|
| phase A: allocstall_movable | 23367 | 21317 | 23194 | 173974 | 23344 |
| phase A: allocstall_normal | 1 | 0 | 2 | 13 | 0 |
| phase A: pgscan_direct | 6335667 | 5772176 | 6461087 | 32407180 | 6767605 |
| phase A: pgsteal_direct | 6212144 | 5662714 | 6350932 | 31994019 | 6641281 |
| phase A: pgscan_kswapd | 345636011 | 351148254 | 344360005 | 289205047 | 318450058 |
| phase A: pgsteal_kswapd | 342240536 | 348022876 | 341049419 | 287505700 | 315698868 |
| phase A: compact_stall | 80979 | 82924 | 80728 | 104657 | 85874 |
| phase A: compact_fail | 21226 | 20679 | 20419 | 55976 | 23028 |
| phase A: compact_success | 59753 | 62245 | 60309 | 48681 | 62846 |
| phase A: pgmigrate_success | 14605381 | 15232221 | 14202255 | 15102043 | 13729622 |
| phase A: thp_fault_alloc | 539932 | 538567 | 538278 | 544248 | 539000 |
| phase A: thp_fault_fallback | 4497 | 4859 | 4458 | 9489 | 6901 |
| phase A: oom_kill | 0 | 0 | 0 | 0 | 0 |
| phase A: kswapd0 CPU s | 76.6 | 69.6 | 70.8 | 58.4 | 62.1 |
| phase A: kcompactd0 CPU s | 31.0 | 30.2 | 30.6 | 38.6 | 23.9 |
| loopback iperf3 Gbit/s | 142.7 | 129.4 | 114.5 | 134.8 | 136.2 |
| churn sampler: THP success mean / min | 0.946 / 0.729 | 0.995 / 0.977 | 0.960 / 0.822 | 0.935 / 0.783 | 0.995 / 0.985 |

## §5 Level-0 fast-path bench (F36, `guest/suite_l0fp36.sh`, one guest, 9 interleaved rounds)

h15 = `steer_h` 15, h47 = level-0 rule on, pack = h15 with the pack rule.

#### results/hier25l0fp/run36 — 81 measurements, configs h15, h47, pack; ratios are per round against h15

| files (creates/s) | n | median (min–max) | paired ratio: median (quartiles) | rounds above 1 | open_0 / run | l0_picks / run | l0_served / run | blocks scanned / run |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| h15 | 9 | 1.018e+05 (9.132e+04–1.072e+05) | — | — | 2.7e+03 | 0 | 0 | 0 |
| h47 | 9 | 9.91e+04 (9.445e+04–1.085e+05) | 1.012 (0.974–1.046) | 5 / 9 | 3.1e+03 | 2.12e+04 | 1.1e+04 | 6.53e+04 |
| pack | 9 | 1.034e+05 (9.433e+04–1.077e+05) | 1.046 (0.955–1.099) | 6 / 9 | 3.14e+03 | 0 | 0 | 0 |

| files (unlinks/s) | n | median (min–max) | paired ratio: median (quartiles) | rounds above 1 | open_0 / run | l0_picks / run | l0_served / run | blocks scanned / run |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| h15 | 9 | 1.206e+05 (1.055e+05–1.293e+05) | — | — | 2.7e+03 | 0 | 0 | 0 |
| h47 | 9 | 1.14e+05 (1.095e+05–1.179e+05) | 0.964 (0.894–1.018) | 2 / 9 | 3.1e+03 | 2.12e+04 | 1.1e+04 | 6.53e+04 |
| pack | 9 | 1.164e+05 (1.137e+05–1.218e+05) | 1.008 (0.927–1.049) | 5 / 9 | 3.14e+03 | 0 | 0 | 0 |

| iperf (Gbit/s) | n | median (min–max) | paired ratio: median (quartiles) | rounds above 1 | open_0 / run | l0_picks / run | l0_served / run | blocks scanned / run |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| h15 | 9 | 215.3 (197.1–248.6) | — | — | 1.9e+06 | 0 | 0 | 0 |
| h47 | 9 | 203.4 (195–213.6) | 0.914 (0.867–1.008) | 2 / 9 | 1.34e+06 | 6.6e+06 | 2.29e+06 | 5.09e+07 |
| pack | 9 | 212.1 (200.2–222.2) | 1.005 (0.921–1.029) | 5 / 9 | 1.65e+06 | 0 | 0 | 0 |

| anon (faults/s) | n | median (min–max) | paired ratio: median (quartiles) | rounds above 1 | open_0 / run | l0_picks / run | l0_served / run | blocks scanned / run |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| h15 | 9 | 1.582e+06 (1.55e+06–1.638e+06) | — | — | 1.09e+03 | 0 | 0 | 0 |
| h47 | 9 | 1.551e+06 (1.495e+06–1.624e+06) | 0.980 (0.972–1.000) | 2 / 9 | 873 | 2.76e+04 | 1.33e+04 | 8.88e+04 |
| pack | 9 | 1.574e+06 (1.545e+06–1.606e+06) | 1.000 (0.973–1.012) | 5 / 9 | 1.09e+03 | 0 | 0 | 0 |


## §6 Level-1 watermark pass with and without the movable-page count (W36, 8 GiB pilot mix, 2026-12-12, run36)

C0 = pass on, `vm.steer_wm1_count=0` (token `w1c0`); C1 = pass on, count on (patch 23 default); OFF = no level-1 pass.

arms: C0 (results/hier25pilotcaprsv32wmstrictacctlatlv1r8w1p25w1c0/run36), C1 (results/hier25pilotcaprsv32wmstrictacctlatlv1r8w1p25/run36), OFF (results/hier25pilotcaprsv32wmstrictacctlatlv1r8/run36)

#### level-1 watermark pass (patch 23) — end of phase A (last churn sample)

| | C0 | C1 | OFF |
|---|---:|---:|---:|
| wm1_runs | 15330 | 7939 | 0 |
| wm1_units | 1928 | 2538 | 0 |
| wm1_noprogress | 14322 | 6577 | 0 |
| wm1_skip_nogain | 0 | 121964 | 0 |
| wm1_expect | 0 | 10379 | 0 |
| wm1_mov_pages | 0 | 1734153 | 0 |
| no-progress share of passes | 93.4 % | 82.8 % |  |

#### refused level-1 claim (patch 24) — end of phase A (last churn sample)

| | C0 | C1 | OFF |
|---|---:|---:|---:|
| nm_refused_strict_1 | 0 | 0 | 0 |
| nm_ref1_walks | 0 | 0 | 0 |
| nm_ref1_req | 0 | 0 | 0 |
| nm_ref1_req_served | 0 | 0 | 0 |
| dry1_set | 0 | 0 | 0 |
| dry1_skip | 0 | 0 | 0 |
| nm_ref1_walk_ns | 0 | 0 | 0 |
| nm_claim_walks | 0 | 0 | 0 |
| nm_claim_walk_ns | 0 | 0 | 0 |
| attempts per refused walk |  |  |  |
| ns per refused walk |  |  |  |

#### level 0 (patch 25) and the error terms — end of phase A (last churn sample)

| | C0 | C1 | OFF |
|---|---:|---:|---:|
| claim_tainted_1 | 4997 | 4371 | 4479 |
| claim_fresh_1 | 195 | 187 | 212 |
| open_0 | 493109 | 478739 | 427760 |
| l0_picks | 0 | 0 | 0 |
| l0_served | 0 | 0 | 0 |
| l0_cache_hits | 0 | 0 | 0 |
| l0_scans | 0 | 0 | 0 |
| l0_scan_blocks | 0 | 0 | 0 |
| l0_scan_empty | 0 | 0 | 0 |
| scan0_cap | 0 | 0 | 0 |
| nm_partial_mixed | 0 | 0 | 0 |
| mov_frag_nm | 0 | 0 | 0 |
| walk_miss_1 | 0 | 0 | 0 |
| fresh_reserve_miss_1 | 0 | 0 | 0 |
| viol_1 | 0 | 0 | 0 |
| viol_2 | 0 | 0 | 0 |
| walk_miss | 0 | 0 | 0 |
| fresh_reserve_miss | 0 | 0 | 0 |
| mov_breach | 0 | 0 | 0 |
| claim_fresh | 0 | 0 | 0 |
| claim_fresh_forced | 0 | 0 | 0 |
| pcp_stale_nm | 0 | 0 | 0 |
| pcp_stale_mov | 0 | 0 | 0 |
| relabel_ungated | 0 | 0 | 0 |
| units opened at level 0 (claim_tainted_1 + claim_fresh_1 + open_0) | 498301 | 483297 | 432451 |
| labelled units | 12129 | 12025 | 12385 |
| labelled units_peak | 12286 | 12220 | 12800 |
| labelled blocks | 419 | 411 | 430 |
| labelled blocks_peak | 422 | 414 | 441 |
| labelled regions | 3 | 3 | 3 |
| labelled tfree_units | 1409 | 1652 | 1499 |
| labelled units, Normal: full | 3657 | 3931 | 5217 |
| labelled units, Normal: under 1/4 free | 611 | 338 | 29 |
| labelled units, Normal: under 1/2 free | 447 | 242 | 112 |
| labelled units, Normal: 1/2 free or more | 528 | 569 | 69 |
| labelled units, Normal: wholly free | 1534 | 1593 | 1606 |
| labelled units, Normal: free pages | 33342 | 33477 | 26872 |
| labelled units, Normal: candidate blocks | 171 | 164 | 110 |
| allocated pages per labelled unit in use, Normal (kernel view, of 16) | 14.32 | 14.43 | 15.78 |
| checks | index_check=ok mid_check=ok l0_check=ok | index_check=ok mid_check=ok l0_check=ok | index_check=ok mid_check=ok l0_check=ok |

#### level-1 watermark pass (patch 23) — end of the suite

| | C0 | C1 | OFF |
|---|---:|---:|---:|
| wm1_runs | 25523 | 9624 | 0 |
| wm1_units | 2284 | 3017 | 0 |
| wm1_noprogress | 24296 | 7984 | 0 |
| wm1_skip_nogain | 0 | 223523 | 0 |
| wm1_expect | 0 | 12562 | 0 |
| wm1_mov_pages | 0 | 1963172 | 0 |
| no-progress share of passes | 95.2 % | 83.0 % |  |

#### refused level-1 claim (patch 24) — end of the suite

| | C0 | C1 | OFF |
|---|---:|---:|---:|
| nm_refused_strict_1 | 4913 | 0 | 1 |
| nm_ref1_walks | 1635 | 0 | 0 |
| nm_ref1_req | 816 | 0 | 0 |
| nm_ref1_req_served | 3 | 0 | 0 |
| dry1_set | 0 | 0 | 0 |
| dry1_skip | 0 | 0 | 0 |
| nm_ref1_walk_ns | 0 | 0 | 0 |
| nm_claim_walks | 0 | 0 | 0 |
| nm_claim_walk_ns | 0 | 0 | 0 |
| attempts per refused walk | 3.00 |  |  |
| ns per refused walk |  |  |  |

#### level 0 (patch 25) and the error terms — end of the suite

| | C0 | C1 | OFF |
|---|---:|---:|---:|
| claim_tainted_1 | 17512 | 16006 | 15265 |
| claim_fresh_1 | 413 | 396 | 425 |
| open_0 | 13582601 | 13460742 | 13847015 |
| l0_picks | 0 | 0 | 0 |
| l0_served | 0 | 0 | 0 |
| l0_cache_hits | 0 | 0 | 0 |
| l0_scans | 0 | 0 | 0 |
| l0_scan_blocks | 0 | 0 | 0 |
| l0_scan_empty | 0 | 0 | 0 |
| scan0_cap | 0 | 0 | 0 |
| nm_partial_mixed | 0 | 0 | 0 |
| mov_frag_nm | 0 | 0 | 0 |
| walk_miss_1 | 0 | 0 | 0 |
| fresh_reserve_miss_1 | 0 | 0 | 0 |
| viol_1 | 0 | 0 | 0 |
| viol_2 | 0 | 0 | 0 |
| walk_miss | 0 | 0 | 0 |
| fresh_reserve_miss | 0 | 0 | 0 |
| mov_breach | 0 | 0 | 0 |
| claim_fresh | 1 | 1 | 1 |
| claim_fresh_forced | 1 | 1 | 1 |
| pcp_stale_nm | 0 | 0 | 0 |
| pcp_stale_mov | 0 | 0 | 0 |
| relabel_ungated | 0 | 0 | 0 |
| units opened at level 0 (claim_tainted_1 + claim_fresh_1 + open_0) | 13600526 | 13477144 | 13862705 |
| labelled units | 19656 | 19361 | 19723 |
| labelled units_peak | 19664 | 19361 | 19723 |
| labelled blocks | 632 | 619 | 642 |
| labelled blocks_peak | 633 | 619 | 642 |
| labelled regions | 4 | 4 | 4 |
| labelled tfree_units | 1775 | 3752 | 4710 |
| labelled units, Normal: full | 6248 | 4246 | 3977 |
| labelled units, Normal: under 1/4 free | 805 | 1124 | 917 |
| labelled units, Normal: under 1/2 free | 1980 | 962 | 1127 |
| labelled units, Normal: 1/2 free or more | 3390 | 3985 | 3668 |
| labelled units, Normal: wholly free | 1846 | 3692 | 4682 |
| labelled units, Normal: free pages | 76050 | 109026 | 127361 |
| labelled units, Normal: candidate blocks | 386 | 380 | 403 |
| allocated pages per labelled unit in use, Normal (kernel view, of 16) | 12.26 | 11.16 | 10.59 |
| checks | index_check=ok mid_check=ok l0_check=ok | index_check=ok mid_check=ok l0_check=ok | index_check=ok mid_check=ok l0_check=ok |

#### clean units per level by page_owner (census_levels.py)

| | C0 | C1 | OFF |
|---|---:|---:|---:|
| boot: clean unit64k | 122655 / 131072 | 122667 / 131072 | 122663 / 131072 |
| boot: clean block2m | 3817 / 4096 | 3817 / 4096 | 3817 / 4096 |
| boot: clean region1g | 5 / 8 | 5 / 8 | 5 / 8 |
| boot: tainted unit64k by page_owner | 3858 | 3846 | 3850 |
| boot: non-movable pages | 59270 | 59214 | 59249 |
| boot: pages per tainted unit (page_owner) | 15.36 | 15.4 | 15.39 |
| end of phase A: clean unit64k | 121336 / 131072 | 121301 / 131072 | 121095 / 131072 |
| end of phase A: clean block2m | 3710 / 4096 | 3711 / 4096 | 3697 / 4096 |
| end of phase A: clean region1g | 5 / 8 | 5 / 8 | 5 / 8 |
| end of phase A: tainted unit64k by page_owner | 5177 | 5212 | 5418 |
| end of phase A: non-movable pages | 71870 | 71124 | 73832 |
| end of phase A: pages per tainted unit (page_owner) | 13.88 | 13.65 | 13.63 |
| end of suite: clean unit64k | 114055 / 131072 | 116165 / 131072 | 116795 / 131072 |
| end of suite: clean block2m | 3491 / 4096 | 3500 / 4096 | 3478 / 4096 |
| end of suite: clean region1g | 4 / 8 | 4 / 8 | 4 / 8 |
| end of suite: tainted unit64k by page_owner | 12458 | 10348 | 9718 |
| end of suite: non-movable pages | 151978 | 114923 | 102380 |
| end of suite: pages per tainted unit (page_owner) | 12.2 | 11.11 | 10.54 |
| max over churn samples: tainted unit64k | 5492 | 5437 | 5528 |
| min over churn samples: clean block2m | 3707 | 3710 | 3694 |

#### cost (same batch only)

| | C0 | C1 | OFF |
|---|---:|---:|---:|
| phase A: allocstall_movable | 24494 | 22151 | 29097 |
| phase A: allocstall_normal | 1 | 0 | 1 |
| phase A: pgscan_direct | 7448864 | 6553221 | 8375606 |
| phase A: pgsteal_direct | 7317317 | 6441615 | 8218790 |
| phase A: pgscan_kswapd | 432175721 | 418936211 | 447058467 |
| phase A: pgsteal_kswapd | 428703039 | 415947229 | 443075662 |
| phase A: compact_stall | 96110 | 94616 | 94746 |
| phase A: compact_fail | 24588 | 23892 | 24722 |
| phase A: compact_success | 71522 | 70724 | 70024 |
| phase A: pgmigrate_success | 16145065 | 15711307 | 16418140 |
| phase A: thp_fault_alloc | 583006 | 583989 | 586127 |
| phase A: thp_fault_fallback | 5180 | 5502 | 5419 |
| phase A: oom_kill | 0 | 0 | 0 |
| phase A: kswapd0 CPU s | 66.8 | 62.9 | 77.9 |
| phase A: kcompactd0 CPU s | 34.0 | 30.3 | 27.8 |
| loopback iperf3 Gbit/s | 163.5 | 161.5 | 163.6 |
| churn sampler: THP success mean / min | 0.991 / 0.969 | 0.895 / 0.519 | 0.922 / 0.612 |

## §7 The growing creep at constant free memory (C36, 2026-12-11/12, 18 h, v2, `host/creep34_table.py --levels --opens --volume`)

H = 8 GiB guest, ballast 2.6 GiB shrinking to zero; L = 11 GiB guest, ballast 3 GiB shrinking to 0.45 GiB, the mix sized for 8 GiB.

#### `steer10rdagecaprsv32wmstrictacctlonggrow90bal/run1` — cost per tainted-region count (boot = 2)

| regions opened (tainted = boot + opened) | h from–to (hours counted) | residents | kcompactd CPU s/h | kswapd CPU s/h | direct reclaim, pages scanned /h | allocation stalls /h | direct compaction stalls /h (success %) | mix THP faults /h ; fallback share % | probe THP success, mean % (samples < 100 %) | wm blocks /h, tainted / clean | strict refusals /h |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 0 (2) | 0.0–0.3 (0.3) | 24–24 | 90.7 | 182.8 | 321.39 M | 2872.6 k | 466.0 k (33.9) | 1.80 M ; 6.442 | 69.8 (1 of 1) | 16783 / 15832 | 1169.9 M |
| 1 (3) | 0.5–6.1 (5.6) | 70–551 | 94.3 | 195.0 | 308.13 M | 2556.5 k | 424.8 k (32.5) | 1.73 M ; 5.832 | 67.4 (13 of 22) | 19916 / 12308 | 1017.7 M |
| 2 (4) | 6.4–12.5 (6.1) | 596–1121 | 112.8 | 221.8 | 305.75 M | 2587.4 k | 405.5 k (33.3) | 1.66 M ; 6.324 | 66.1 (13 of 24) | 19636 / 10861 | 965.3 M |
| 3 (5) | 12.8–17.9 (5.1) | 1167–1450 | 120.3 | 256.6 | 399.85 M | 3658.9 k | 502.3 k (33.5) | 1.94 M ; 7.858 | 69.7 (12 of 20) | 22204 / 8629 | 1208.3 M |

#### `steer10rdagecaprsv32wmstrictacctlonggrow90bal/run1` — the opens

| open # (cumulative claim_fresh) | between h | residents | live volume, pages (blocks' worth) | region whose label count left zero | label counts per ZONE_NORMAL region before → after | free whole blocks per ZONE_NORMAL region before | fresh_reserve_ok / miss after |
|---|---|---|---|---|---|---|---|
| 1–1 | 0.26–0.52 | 24 → 47 | 83273 (163) → 93821 (184) | 4 | 0 0 0 0 338 → 46 0 0 0 275 | 0c[100] 3c[89] 0c[1] 0c[0] 16T[57] | 1 / 92 |
| 2–2 | 6.14–6.39 | 551 → 574 | 321089 (628) → 333242 (651) | 5 | 504 0 0 0 275 → 479 22 0 0 275 | 23T[81] 0c[0] 0c[0] 0c[0] 0T[0] | 2 / 92 |
| 3–3 | 12.52–12.78 | 1121 → 1144 | 581899 (1137) → 593895 (1160) | 6 | 481 512 0 0 277 → 479 484 58 0 276 | 6T[7] 3T[36] 0c[0] 0c[0] 2T[3] | 3 / 310 |

#### `steer10rdagecaprsv32wmstrictacctlonggrow90bal/run1` — 71 samples, 17.9 h of churn; boot = 2 regions, K = 512, r = 32

| h | residents | live non-movable volume (page_owner): pages (blocks' worth) ; peak blocks | polluted blocks (po) | label non-movable blocks per ZONE_NORMAL region | regions tainted (po) | regions opened: claim_fresh (forced) | ⌈peak/K⌉ ; ⌈peak/(K−r)⌉ ; ⌈peak/r⌉ | boot + ⌈peak/(K−r)⌉ | walk miss ; reserve miss ; breaches |
|---|---|---|---|---|---|---|---|---|---|
| 0 | 1 | 71272 (140) ; 140 | 227 | 0 0 0 0 320 | 2 / 7 | 0 (0) | 1 ; 1 ; 5 | 3 | 0 ; 0 ; 0 |
| 1 | 93 | 116771 (229) ; 229 | 342 | 104 0 0 0 275 | 3 / 8 | 1 (1) | 1 ; 1 ; 8 | 3 | 0 ; 92 ; 0 |
| 2 | 185 | 156629 (306) ; 306 | 429 | 184 0 0 0 275 | 3 / 8 | 1 (1) | 1 ; 1 ; 10 | 3 | 0 ; 92 ; 0 |
| 3 | 276 | 201754 (395) ; 395 | 505 | 262 0 0 0 275 | 3 / 8 | 1 (1) | 1 ; 1 ; 13 | 3 | 0 ; 92 ; 0 |
| 4 | 368 | 242877 (475) ; 475 | 586 | 338 0 0 0 275 | 3 / 7 | 1 (1) | 1 ; 1 ; 15 | 3 | 0 ; 92 ; 0 |
| 5 | 460 | 281078 (549) ; 549 | 667 | 424 0 0 0 275 | 3 / 7 | 1 (1) | 2 ; 2 ; 18 | 4 | 0 ; 92 ; 0 |
| 6 | 528 | 311012 (608) ; 608 | 717 | 478 0 0 0 275 | 3 / 7 | 1 (1) | 2 ; 2 ; 19 | 4 | 0 ; 92 ; 0 |
| 7 | 619 | 354023 (692) ; 692 | 829 | 479 86 0 0 275 | 4 / 8 | 2 (2) | 2 ; 2 ; 22 | 4 | 0 ; 92 ; 0 |
| 8 | 711 | 396078 (774) ; 774 | 906 | 479 160 0 0 275 | 4 / 8 | 2 (2) | 2 ; 2 ; 25 | 4 | 0 ; 92 ; 0 |
| 9 | 802 | 438159 (856) ; 856 | 969 | 479 228 0 0 275 | 4 / 7 | 2 (2) | 2 ; 2 ; 27 | 4 | 0 ; 92 ; 0 |
| 10 | 893 | 476481 (931) ; 931 | 1058 | 479 312 0 0 275 | 4 / 8 | 2 (2) | 2 ; 2 ; 30 | 4 | 0 ; 92 ; 0 |
| 11 | 985 | 520966 (1018) ; 1018 | 1156 | 479 406 0 0 275 | 4 / 8 | 2 (2) | 2 ; 3 ; 32 | 5 | 0 ; 92 ; 0 |
| 12 | 1076 | 564143 (1102) ; 1102 | 1229 | 479 484 0 0 275 | 4 / 8 | 2 (2) | 3 ; 3 ; 35 | 5 | 0 ; 92 ; 0 |
| 13 | 1167 | 603122 (1178) ; 1178 | 1334 | 479 484 64 0 278 | 5 / 8 | 3 (3) | 3 ; 3 ; 37 | 5 | 0 ; 310 ; 0 |
| 14 | 1258 | 643118 (1257) ; 1257 | 1426 | 479 484 158 0 278 | 5 / 8 | 3 (3) | 3 ; 3 ; 40 | 5 | 0 ; 310 ; 0 |
| 15 | 1349 | 687060 (1342) ; 1342 | 1499 | 479 484 218 0 298 | 5 / 8 | 3 (3) | 3 ; 3 ; 42 | 5 | 0 ; 310 ; 0 |
| 16 | 1441 | 727707 (1422) ; 1422 | 1570 | 479 484 256 0 334 | 5 / 8 | 3 (3) | 3 ; 3 ; 45 | 5 | 0 ; 310 ; 0 |
| 17 | 1450 | 732660 (1431) ; 1431 | 1586 | 479 484 256 0 344 | 5 / 8 | 3 (3) | 3 ; 3 ; 45 | 5 | 0 ; 310 ; 0 |
| 18 | 1450 | 731440 (1429) ; 1431 | 1583 | 479 484 258 0 360 | 5 / 8 | 3 (3) | 3 ; 3 ; 45 | 5 | 0 ; 310 ; 0 |

#### `steer10rdagecaprsv32wmstrictacctlonggrow90bal-11g/run1` — cost per tainted-region count (boot = 2)

| regions opened (tainted = boot + opened) | h from–to (hours counted) | residents | kcompactd CPU s/h | kswapd CPU s/h | direct reclaim, pages scanned /h | allocation stalls /h | direct compaction stalls /h (success %) | mix THP faults /h ; fallback share % | probe THP success, mean % (samples < 100 %) | wm blocks /h, tainted / clean | strict refusals /h |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 0 (2) | 0.0–0.5 (0.5) | 24–47 | 50.8 | 1.3 | 0.26 M | 0.6 k | 8.0 k (87.9) | 1.79 M ; 0.006 | 100.0 (0 of 2) | 2398 / 31323 | 84.8 M |
| 1 (3) | 0.8–7.2 (6.4) | 93–644 | 61.3 | 1.0 | 0.26 M | 0.6 k | 7.7 k (84.6) | 1.81 M ; 0.007 | 100.0 (0 of 25) | 7435 / 30539 | 91.4 M |
| 2 (4) | 7.4–14.1 (6.7) | 690–1261 | 54.0 | 1.3 | 0.37 M | 0.9 k | 10.0 k (83.4) | 1.92 M ; 0.008 | 100.0 (0 of 26) | 7268 / 29476 | 97.8 M |
| 3 (5) | 14.3–17.9 (3.6) | 1307–1450 | 45.2 | 1.5 | 0.48 M | 1.2 k | 12.8 k (83.4) | 2.07 M ; 0.011 | 100.0 (0 of 14) | 11885 / 23102 | 110.4 M |

#### `steer10rdagecaprsv32wmstrictacctlonggrow90bal-11g/run1` — the opens

| open # (cumulative claim_fresh) | between h | residents | live volume, pages (blocks' worth) | region whose label count left zero | label counts per ZONE_NORMAL region before → after | free whole blocks per ZONE_NORMAL region before | fresh_reserve_ok / miss after |
|---|---|---|---|---|---|---|---|
| 1–1 | 0.52–0.77 | 47 → 70 | 105688 (207) → 120023 (235) | 7 | 0 0 0 0 0 0 0 422 → 0 0 0 14 0 0 0 422 | 105c[114] 68c[135] 50c[144] 16c[190] 22c[26] 0c[1] 0c[2] 11T[65] | 1 / 6514 |
| 2–2 | 7.17–7.43 | 644 → 667 | 379870 (742) → 390370 (763) | 8 | 0 0 0 511 0 0 0 430 → 0 0 0 511 14 0 0 434 | 36c[67] 40c[68] 30c[60] 9T[48] 38c[66] 0c[3] 0c[0] 1T[3] | 2 / 8307 |
| 3–3 | 14.08–14.34 | 1261 → 1284 | 660957 (1291) → 670942 (1311) | 9 | 0 0 0 511 512 0 0 465 → 0 0 0 511 512 42 0 467 | 46c[143] 30c[145] 44c[168] 0T[0] 8T[52] 31c[149] 3c[14] 2T[7] | 3 / 8307 |

#### `steer10rdagecaprsv32wmstrictacctlonggrow90bal-11g/run1` — 71 samples, 17.9 h of churn; boot = 2 regions, K = 512, r = 32

| h | residents | live non-movable volume (page_owner): pages (blocks' worth) ; peak blocks | polluted blocks (po) | label non-movable blocks per ZONE_NORMAL region | regions tainted (po) | regions opened: claim_fresh (forced) | ⌈peak/K⌉ ; ⌈peak/(K−r)⌉ ; ⌈peak/r⌉ | boot + ⌈peak/(K−r)⌉ | walk miss ; reserve miss ; breaches |
|---|---|---|---|---|---|---|---|---|---|
| 0 | 1 | 87855 (172) ; 172 | 254 | 0 0 0 0 0 0 0 383 | 2 / 8 | 0 (0) | 1 ; 1 ; 6 | 3 | 0 ; 0 ; 0 |
| 1 | 93 | 130793 (256) ; 256 | 323 | 0 0 0 30 0 0 0 424 | 3 / 10 | 1 (1) | 1 ; 1 ; 8 | 3 | 0 ; 6514 ; 0 |
| 2 | 185 | 170612 (334) ; 334 | 411 | 0 0 0 126 0 0 0 424 | 3 / 10 | 1 (1) | 1 ; 1 ; 11 | 3 | 0 ; 6514 ; 0 |
| 3 | 277 | 216425 (423) ; 423 | 489 | 0 0 0 194 0 0 0 424 | 3 / 10 | 1 (1) | 1 ; 1 ; 14 | 3 | 0 ; 6514 ; 0 |
| 4 | 369 | 254941 (498) ; 498 | 564 | 0 0 0 272 0 0 0 426 | 3 / 11 | 1 (1) | 1 ; 2 ; 16 | 4 | 0 ; 6514 ; 0 |
| 5 | 460 | 297281 (581) ; 581 | 652 | 0 0 0 348 0 0 0 426 | 3 / 10 | 1 (1) | 2 ; 2 ; 19 | 4 | 0 ; 6514 ; 0 |
| 6 | 529 | 326393 (638) ; 638 | 710 | 0 0 0 410 0 0 0 426 | 3 / 10 | 1 (1) | 2 ; 2 ; 20 | 4 | 0 ; 6514 ; 0 |
| 7 | 621 | 369579 (722) ; 722 | 786 | 0 0 0 488 0 0 0 426 | 3 / 10 | 1 (1) | 2 ; 2 ; 23 | 4 | 0 ; 6514 ; 0 |
| 8 | 712 | 410446 (802) ; 802 | 874 | 0 0 0 511 58 0 0 438 | 4 / 10 | 2 (2) | 2 ; 2 ; 26 | 4 | 0 ; 8307 ; 0 |
| 9 | 804 | 454142 (887) ; 887 | 947 | 0 0 0 511 126 0 0 440 | 4 / 10 | 2 (2) | 2 ; 2 ; 28 | 4 | 0 ; 8307 ; 0 |
| 10 | 895 | 493149 (964) ; 964 | 1029 | 0 0 0 511 202 0 0 448 | 4 / 10 | 2 (2) | 2 ; 3 ; 31 | 5 | 0 ; 8307 ; 0 |
| 11 | 987 | 535377 (1046) ; 1046 | 1115 | 0 0 0 511 294 0 0 448 | 4 / 11 | 2 (2) | 3 ; 3 ; 33 | 5 | 0 ; 8307 ; 0 |
| 12 | 1079 | 578047 (1129) ; 1129 | 1199 | 0 0 0 511 372 0 0 452 | 4 / 10 | 2 (2) | 3 ; 3 ; 36 | 5 | 0 ; 8307 ; 0 |
| 13 | 1170 | 617673 (1207) ; 1207 | 1292 | 0 0 0 511 448 0 0 458 | 4 / 10 | 2 (2) | 3 ; 3 ; 38 | 5 | 0 ; 8307 ; 0 |
| 14 | 1261 | 660957 (1291) ; 1291 | 1362 | 0 0 0 511 512 0 0 465 | 4 / 11 | 2 (2) | 3 ; 3 ; 41 | 5 | 0 ; 8307 ; 0 |
| 15 | 1353 | 701048 (1370) ; 1370 | 1437 | 0 0 0 511 512 72 0 471 | 5 / 11 | 3 (3) | 3 ; 3 ; 43 | 5 | 0 ; 8307 ; 0 |
| 16 | 1421 | 731547 (1429) ; 1429 | 1491 | 0 0 0 511 512 132 0 473 | 5 / 10 | 3 (3) | 3 ; 3 ; 45 | 5 | 0 ; 8307 ; 0 |
| 17 | 1450 | 744547 (1455) ; 1459 | 1525 | 0 0 0 511 512 164 0 475 | 5 / 10 | 3 (3) | 3 ; 4 ; 46 | 6 | 0 ; 8307 ; 0 |
| 18 | 1450 | 746342 (1458) ; 1459 | 1524 | 0 0 0 511 512 166 0 475 | 5 / 10 | 3 (3) | 3 ; 4 ; 46 | 6 | 0 ; 8307 ; 0 |
