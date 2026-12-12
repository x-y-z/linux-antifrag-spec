# Quick unmovable-fragmentation regression suite

Runs the quick suite of `findings/05-experiments.md` in the `qemu-img/` VM (v7.3 dev kernel, or a
patched build selected by the arm name) and aggregates the results. Results and interpretation:
`findings/06` (v7.3 base and `defrag_mode`), `07`–`14` (the prototype series), `15` (synthesis).
Every run is one fresh 8 GiB / 8 vCPU guest on its own qcow2 overlay; results land in `results/<arm>/run<N>/`.

## Kernels

Patches on v7.3 under `kernels/<series>/`; the builds live under `/raid/ziy/build/linux-<stem>` and are selected by the
arm's stem (`<stem>` = everything before the first token, other than `base`). Build with
`KSRC=/raid/ziy/src/linux-<wt> KBUILD=/raid/ziy/build/linux-<stem> qemu-img/build-kernel.sh` after `git am` of the patches
onto a v7.3 worktree.

| series | patches | stem(s) | what it is | findings |
|---|---|---|---|---|
| `tfc-oct2026` | 1–6 | `tfc` | Rik van Riel's 2026-10-06 "keep non-movable pages out of movable pageblocks" RFC + an arm64 build fixup | 06 |
| `steer-oct2026` | 1–4 | `steer` (patches 1–3), `steer4` (1–4; a symlink to the same build so that `results/steeragecap/` keeps the patch-1–3 runs) | region steering: per-zone, per-1 GiB-region non-movable block counters and a steered fallback pick (`vm.steer_nonmovable`, `/sys/kernel/debug/steer`); patch 3 = R3 best-fit refill with per-block free counts; patch 4 = exact per-region, per-migratetype, per-order index of free buddies (`zone->steer_free`, debugfs `index_check`, counters `claim_fresh_forced`, `claim_deferred`, `walk_miss`, `walk_steps`, `picks`; `vm.steer_scan` is the cap on the free-list walk, default 4096; debugfs region numbers are zone-relative, add `first_region`) | 07, 08, 12 |
| `steer-r5` | 1–9 | `steer5` (1–5), `steer7` (1–8), `steer9` (1–9) | R5 movable-side reserve: `vm.steer_reserve` pageblocks per tainted region (bit 8 of `vm.steer_nonmovable`), first in free pages (5), then as a watermark (`vm.steer_reserve_wm`, 6), in whole free pageblocks (7), compaction targets (8), strict refusal (`vm.steer_reserve_strict`, 9) | 11, 13 |
| `steer-wm` | 1–14 | `steer10` (1–10), `steer11` (1–11), `steer12` (1–12), `steer13` (1–13), `steer14` (1–14) | the reserve as a per-zone high-order watermark kept by kcompactd (`vm.steer_wm_blocks`; mask 65536 = strict pick; counters `wm_*` in debugfs `steer`); patch 11 (2026-11-03, review fixups; run 2026-11-03/04, findings/14 §8) = reserve counts only claimable (UNMOVABLE/MOVABLE/RECLAIMABLE) whole free buddies, order-sized compaction-target check repeated under `zone->lock`, OOM / no-watermark requests override the strict refusal (`mov_refused_override`), CMA lists after a refusal, kcompactd polls while the watermark is on, `CONFIG_COMPACTION=n` build, hotplug allocation, `steer_nm` widened, histogram bounds; patch 12 (2026-11-03; run 2026-11-03/04, findings/14 §8, both counters 0) = R4 on the non-movable side under the strict reserve: `vm.steer_r4` (default 1) refuses a non-movable claim or steal that would open a clean region below the reserve or whose walk missed (counters `nm_refused_strict`, `nm_walk_refused`); patch 13 (2026-11-04) = two trace events in the `kmem` group, on from boot: `mm_steer_claim` (every steered non-movable claim: region, rule tainted / fresh forced / list head, fallback and minimum order, the requester's own free pool in the zone at that instant) and `mm_steer_claim_forced` (at a forced fresh claim, per region: non-movable blocks, whole free claimable blocks, free pages, free Movable order-9/10 buddies; also one ratelimited `steer: forced fresh claim` line in dmesg); the suite's trace reader records them next to `mm_page_alloc_extfrag`, `host/steer_claims.py` reads them; patch 14 (2026-11-04) = R5 evacuation: `vm.steer_evacuate` (default 0; N = pageblocks of movable content a tainted region must hold) makes kcompactd move a tainted region's movable content into a clean region with an inverted scanner pair (migrate scanner over the tainted source, free scanner over the clean target; fragments, or whole clean blocks under a split guard; THP folios under the same guard; per-block resistance marks; bounded passes), closes two of the three inflow channels while on (no ordinary compaction target inside a tainted region, clean-first movable pick), counters `evac_*` and a per-zone `evac:` line in debugfs `steer` (findings/23) | 14, 23, `findings/review/codex-2026-11-03` |
| `steer-rd` | 15 (on `steer-wm` 1–12, the first production form; `SERIES.md` there; with `acct` it is the production form v2 of findings/27) | `steer10rd` | the strict refusal redirects instead of failing the zone (findings/26, 2026-11-06): `vm.steer_redirect` = a refused movable request goes on into the typed fallback under the reserve rule (`steer_mov_fallback_pick()`: fragments free, a whole block only where the tainted region keeps r — the boot-tainted regions' whole free blocks sit on the non-movable lists, where the pick never looked), the same guard on the plain fallback path that ran unguarded when the Movable lists were empty (`mov_guard_refused`); `vm.steer_wm_account` = the high-order part of `__zone_watermark_ok()` counts, for a caller without `ALLOC_STEER_NM`, only whole blocks it may take (CMA / highatomic style; reaches `pgdat_balanced()`, compaction's suitability and finish tests); `vm.steer_refuse_kswapd` = a refusal with no redirect target wakes kswapd from `rmqueue()`; all default 0; counters `mov_redirect_claim/_steal/_fail`, `mov_redirect_guard`, `mov_guard_refused`, `refuse_kswapd_wakes`, `wm_account_denied` | 26 |
| `steer-rd` patch 16 | 16 on 15 | `steer16` | redirect variants that keep the non-movable side's pool and the reserve as a fraction of the region (findings/30): `vm.steer_r_relabel` (relabel a tainted region's whole free non-movable block only above max(r, N)), `vm.steer_redirect_boot` (redirect confined to boot-tainted regions, `boot_nm:` debugfs line), `vm.steer_reserve_pct` / `vm.steer_wm_pct` (r / the watermark as a fraction of the region, written through to `vm.steer_reserve` / `vm.steer_wm_blocks`), counter `mov_guard_bulk` (the guard on a pcp bulk refill's continuation, split from `mov_guard_refused`); `kernels/steer-rd/SERIES.md` | 30 |
| `steer-rd` patch 18 | 18 on 16 | `steer18` | `vm.steer_redirect_whole` (findings/30 §4.2–§4.5): with the redirect on, a redirected refusal may take only a whole free non-movable block above the reserve (a `relabel` step of `KRules.strict`) — the kernel's half-free block claim at sub-pageblock orders (`try_to_claim_block()`) and the single-buddy steal, the path that empties the boot region's pool and that patch 16's variants never reached (`mov_relabel_held` / `mov_bootrd_held` 0), fail as the strict refusal did; counter `mov_whole_held`; `kernels/steer-rd/SERIES.md` | 30 |
| `steer-evac` | 14 + 15 + 17 | `steer17` | evacuation under v2: `steer-wm` 1–14, patch 15 cherry-picked onto the patch-14 tip, patch 17 = `vm.steer_evac_index` — the migrate scanner walks only the index's candidate blocks (Movable / CMA, not wholly free; non-movable-labelled with a recorded residue; every 4th sweep deep), the gate adds the residue the scanner recorded inside non-movable-labelled blocks (`mixed_pages:`), failures by class (`evac_fail_thp/anon/filepriv/file/other`); `kernels/steer-evac/SERIES.md` | 31 |
| `steer-bpf` | 1–13 (1–12 = `steer-wm` 1–12; its own patch 13, not `steer-wm`'s trace-event patch 13) | `steerbpf` (symlink `linux-steerbpf` → `linux-steer-bpf`) | the placement policy as a BPF `struct_ops` object (`struct steer_policy_ops`: `pick_tainted`, `pick_clean`, `pick_movable`, `pick_compact`; `include/linux/steer_policy.h`, `mm/steer_bpf.c`): the kernel builds the admissible candidate list of every decision from the exact index and enforces completeness, the reserve and R4 around the call, a program orders or refuses; the built-in policy is patches 4–12's rules as the same four callbacks; one policy attached at a time; `vm.steer_hook_timing` = per-callback log2-ns latency histogram; debugfs `steer` lines `policy`, `hook_<kind> calls/prog/refused/bad_return/differs`, `hook_<kind>_ns_hist`. Programs and loader in `bpf/` (findings/21) | 21 |
| `steer-wm/sweep` | 1 (on `steer-wm` 1–10, worktree `/raid/ziy/src/linux-steer10s`, branch `steer-wm-sweep`) | `steer10s` | patch 10's two constants as sysctls with patch 10's values as defaults: `vm.steer_wm_trigger` (pageblocks of free fragments a region needs before kcompactd works on it; 1) and `vm.steer_wm_defer_ms` (defer of a region after a pass that gained no block; 2000); header line gains `wm_trigger N wm_defer_ms N` | 18 |
| `probe-debug` | 1 (on `steer-r5`) | `probe` | `lru_add_drain_all()` at the top of `alloc_contig_frozen_pages()` — the 1 GiB probe fix | 13 |
| `walkhist-debug` | 1 each (`*.steer4.patch` on the `steer-oct2026` tip = the control; `*.steer10rd.patch` on the `steer-rd` tip = production form v2), branches `walkhist-steer4` / `walkhist-steer10rd` | `steer4wh`, `steer10rdwh` | debug instrumentation, not behaviour (findings/28 items 4 and 6): every steered pick's two-ended walk in a log2 histogram of steps split by found / cap hit and per bucket of the index's target count on the walked list (debugfs `steer` lines `walk_hist_found`, `walk_hist_missed`, `walk_targets`); on the v2 branch also the per-request strict-refusal counters `mov_refused_hi_ok` / `_hi_fail` (order ≥ pageblock order: THP faults) / `_lo_ok` / `_lo_fail` next to the per-attempt `mov_refused_strict`. Arms `steer4whagecap-64g`, `steer10rdwhagecaprsv32wmstrictacct-64g` with `KERNEL=` the stem (`host/big_batch.sh`) | 28 |
| `gigablock-2026-10-03` | 1–36 | `giga` | Rik van Riel's GigaBlocks prototype (branch `riel/gigablock-2026-10-03`, head 3848a6e73a44, 36 patches on v7.3-rc1) cherry-picked onto v7.3 without conflicts; on by default, `gigablocks=off` is the boot-time kill switch, no sysctl; observability in `/proc/vmstat` `gigablock_*`, `/proc/zoneinfo` `free_nonmovable`, debugfs `extfrag/gigablocks` and `extfrag/gigablock_contig` (see the series README) | 16 |
| `gigablock-index` | 1–7 (6–7 added 2026-11-18, findings/29; the build was replaced in place, `kernel.txt`'s sha256 tells the 5-patch runs of `17` from the 7-patch runs of `29`) | `gigaidx` | on the `giga` tree (Rik's 36 patches on v7.3): patch 1 = exact per-gigablock, per-type, per-order free-buddy index (`zone->gigablock_free`, maintained at the sites of `steer-oct2026` patch 4, `/sys/kernel/debug/extfrag/gigablock_index`); patch 2 = the lookup replaces the budgeted scan in his claim path (`vm.gigablock_index`, default 1; counters `gigablock_claim_index_hit/_empty/_walk_miss/_stale`, `gigablock_index_walk_steps`); patch 3 = `vm.gigablock_claim_ahead` (his seeding, token `noseed` = 0); patch 4 = `vm.gigablock_movable_strict` (strict refusal of movable fallback onto the non-movable lists, arm stem `gigastrict`, counter `gigablock_movable_refused`); patch 5 = `vm.gigablock_release_gate` (`nonmovable_release_excess()` from the kcompactd poll, token `relgate`, counter `gigablock_release_gate`); patch 6 = `vm.gigablock_index_whole` (default 1: `order >= pageblock_order` requests — the huge zero folio — go through the index to the target's order-9/10 movable buddies instead of the size-ordered search; token `nowhole` = 0; counters `gigablock_claim_whole_tried/_placed`); patch 7 = `vm.gigablock_strict_account` (token `acct` on a `gigastrict` arm: a movable caller's watermark view excludes the non-movable free pool at order 0 and counts Movable buddies only at high orders, compaction's finish test follows, a strict refusal wakes kswapd from `rmqueue()` once per jiffy — the port of `steer-rd` patch 15's accounting half; counters `gigablock_account_denied`, `gigablock_refuse_kswapd_wakes`) | 17, 29 |
| `steer-hier` | 20–21 (on the `steer-rd` tip = production form v2; branch `antifrag-2026/steer-hier`, worktree `/raid/ziy/src/linux-hier`; `.config` of `linux-steer10rd` with `CONFIG_PAGE_BLOCK_MAX_ORDER=4`, i.e. 64 KiB pageblocks) | `hier` | the two-level prototype of the hierarchical contract: 20 = the pcp label re-check, 21 = the 2 MiB middle level under the 1 GiB region (per-block state, bottom-up claim with whole-run relabelling, movable up-chain check, relabel gate, merge rule, per-level watermarks and counters); `kernels/steer-hier/SERIES.md`. Control with stock v7.3 and 64 KiB pageblocks: `basepb4` | 33 |
| `steer-hier` | 20–25 (the same branch at `fa70ce91a05a`; build `/raid/ziy/build/linux-hier25`) | `hier25` | patches 23–25 of findings/36: 23 = the level-1 watermark pick reads the block's movable pages (`vm.steer_wm1_count`, default 1), 24 = a refused level-1 claim counted per walk and per request and timed (`vm.steer_refuse_timing`), 25 = the level-0 packing rule (`vm.steer_h` bit 32, `vm.steer_scan0`; off by default) with `open_0` and the `l0_fill` line on every setting. The `hier` image stays at patch 22 | 36 |
| `steer-rd` + 64 KiB pageblocks | 1–12 + 15 (v2's source `caef0f79dac4` with the `hier` `.config`, `CONFIG_PAGE_BLOCK_MAX_ORDER=4`; no patch 20, no two-level logic) | `steer10rdpb4` | the pageblock-size control of the two-level prototype: run it with `rsv1024 wm1024` (64 MiB per tainted region, as v2's 32 blocks of 2 MiB) | 36 |

## Arm names and tokens

An arm is `<stem><tokens>[-<N>g]`, e.g. `steer10agecaprsv32wmstrict`, `tfcdefrag-3g`. The guest script reads the tokens
from the arm name (`run-arm*.sh` strips them to find the kernel). Masks of `vm.steer_nonmovable` (bit position in brackets): 1 steer [0], 2 nosteal [1], 4 pack [2],
8 reserve [3], 65536 strict pick [16]; the production form is 1 + 8 + 65536 = 65545.

| token | effect | since |
|---|---|---|
| `defrag` | `vm.defrag_mode = 1` | 06 |
| `-<N>g` | guest RAM N GiB (`-3g`: a single `ZONE_DMA`, where steals are visible) | 06 |
| `nosteal` | bit 2: no non-movable steal from Movable blocks | 07 |
| `pack` | bit 4: R3 best-fit refill (`vm.steer_pack_scan`) | 07 |
| `cap` | phase-1 storm inside a 512 MB memcg (peak ≈ 0.45 region, the placement test) | 07 §3c |
| `age` | phase A: 3 h of mixed churn before phase 1 (`AGE_T` = 10800 s, sample every `AGE_SAMPLE` = 900 s into `age/`); set `MAXT` ≈ 16200 | 08 |
| `pilot` | phase A is the memory-full mix instead (anon up to 70 % of RAM + 3/8-of-RAM file, `AGE_T` 1500 s, `AGE_SAMPLE` 150 s); `suite_pilot.sh` / `suite_wm.sh` only | 11 |
| `rsv<N>` | `vm.steer_reserve = N` whole pageblocks per tainted region, bit 8 | 11 |
| `strict` | `vm.steer_reserve_strict = 1` (and bit 16 in `suite_wm.sh`): refuse a movable request whose only candidates are reserve blocks | 11 (parsed by the scripts since 2026-10-31; `11`'s strict runs had it applied by hand — check `env.txt`) |
| `nowm` | `vm.steer_reserve_wm = 0` (patch 6's watermark form off); `suite_pilot.sh`, and `suite_wm.sh` since 2026-11-03 (before that its `*wm*` match read `nowm` as `wm` = 32); both record it in `env.txt` (`nowm=`, `vm.steer_reserve_wm`); not yet run under `suite_wm.sh` | 11 |
| `wm[<N>]` | `vm.steer_wm_blocks = N` (bare `wm` = 32): kcompactd keeps N whole free pageblocks per zone outside the reserve | 14 |
| `lat` | `suite_wm18.sh`: during phase A, every `LAT_SAMPLE` (300 s) a 128 × 2 MiB MADV_HUGEPAGE fault sample (`thp_probe.py 0.25`) into `age/thp_lat.txt` (churn-time THP latency, review A14); also in `suite_wm28.sh` (= `suite_wm26.sh` + `lat`, for the `steer10rd` arms: `steer10rdagecaprsv32wmstrictacctlat`, findings/28 item 6) | 18, 28 |
| `pc<N>` | `suite_wm18.sh`, pilot: phase A's page-cache set is four files of N/8 of RAM in all (read in turn) instead of one 3/8-of-RAM file — page cache to lose for kswapd | 18 |
| `trig<N>` / `defer<N>` | `suite_wm18.sh` on the `steer10s` kernel: `vm.steer_wm_trigger = N` / `vm.steer_wm_defer_ms = N` | 18 |
| `evac[<N>]` | `suite_wm23.sh` on the `steer14` kernel: `vm.steer_evacuate = N` (bare `evac` = 8); the census in samples and snapshots is `region_movable23.py` (movable split into THP / anon / file+buffers / file) | 23 |
| `long` | `suite_wm24.sh`: phase A runs `LONG_T` (86 400 s) instead of 10 800 s, sampled every 900 s; the sampler adds per sample the THP fault counters around the `thp_probe.py 0.25` probe (mix fallback share over the interval), `/proc/pagetypeinfo`, `blockscan.py` (pageblocks with any non-movable page by kpageflags), PSI, the live residents and the load average | 24 |
| `creep<N>` | `suite_wm24.sh`: during phase A, N (bare `creep` = 60) residents per hour (`creep_resident.c`: 512 MiB mapped and touched once per 2 MiB = 256 PTE pages, 400 small files kept open, 4 idle threads, lifetime uniform 1–5 h) — the slow non-movable creep of long uptime, Rik's buildup pattern at ≈ 1 % of blocks per hour; snapshot `pA-aged-live` before the residents are killed; env `CREEP_PERIOD`, `CREEP_MAP_MB`, `CREEP_FILES`, `CREEP_THREADS`, `CREEP_LIFE_MIN/MAX` | 24 |
| `grow<N>` | `suite_wm34.sh` (`34`): as `creep<N>` but the residents do not exit before the end of phase A (bare `grow` = 90 per hour), spawning stops at `GROW_MAX` (1400) live residents; the resident is `creep_resident34.c` with `ro` (read-touch: page-table pages only, ≈ 450 non-movable pages each); each sample adds a `## df` section. The live non-movable volume grows past one region's capacity several times |
| `fixed` / `alt` | `suite_bpf.sh` on a `steerbpf` kernel: attach `bpf/build/steer_policy.bpf.o` (the fixed policy as a program) / `bpf/build/steer_alt.bpf.o` (least-tainted first, never open a clean region, tainted regions first for movable content) before phase 0; `vm.steer_hook_timing = 1` on every `steerbpf` arm | 21 |
| `acct` (on a `gigastrict` arm) | `suite_gigaidx29.sh` on the rebuilt `gigaidx` kernel: `vm.gigablock_strict_account = 1` (patch 7 of `gigablock-index`) | 29 |
| `nowhole` | `suite_gigaidx29.sh`: `vm.gigablock_index_whole = 0` (patch 6 off — whole-block requests refused by his placement path again) | 29 |
| `swap` / `zswap` | `suite_swap35.sh` (= `suite_big29.sh` + these; large guests): a 16 GiB swap file (`SWAP_GB`) on the work disk, default `vm.swappiness` / the same with zswap enabled in front (no `CONFIG_ZRAM` in these kernels); whole `/proc/vmstat`, PSI and swap usage per snapshot (`snap/<tag>.vmstat.txt`, `.swap.txt`), a `## swap` sampler section, the anon stressor's bogo-ops in `age/anon-metrics.txt`. Pass the kernel stem in the spec (`host/swap35_plan.sh`). The stressor pages itself out by `madvise` (`guest/madv35_check.sh`): read `pgsteal_anon`, not `pswpout`, for reclaim | 35 |
| `wset` / `wsetm` / `wsetf` / `wsetl` | `suite_swap36.sh` (= `suite_swap35.sh` + these; findings/37): `guest/wset36.c` holds 25 % of RAM as a resident anonymous working set from before phase A to the end of phase 4 (20 % hot, re-touched every 20 s on average; 80 % cold, each page once per 300 s in a scattered order), `wset.log` / `wset.hist` / `wset-marks.txt` in the run directory / the pilot's anon rounds lowered by 15 points / cold period 100 s / 35 % of RAM |
| `-128g` | `host/big29_batch.sh` → `run-arm-big.sh` with `CPUS=32`: a 128 GiB / 32 vCPU guest, four small-guest equivalents | 29 |
| `redir` / `acct` / `kwake` | `suite_wm26.sh` (8 GiB) and `suite_big26.sh` (64 GiB) on the `steer10rd` kernel: `vm.steer_redirect = 1` / `vm.steer_wm_account = 1` + `vm.steer_refuse_kswapd = 1` / `vm.steer_refuse_kswapd = 1` alone; run with `host/rd26_batch.sh` or `host/big_batch.sh` (pass the kernel stem in the spec: the runner cannot strip these tokens). `acct` is the production form v2 (27) | 26, 27 |
| `relabel[<N>]` / `bootrd` / `pct<N>` | `suite_wm30.sh` (8 GiB) and `suite_big30.sh` (64 GiB) on the `steer16` kernel (patch 16): `vm.steer_r_relabel = N` (bare `relabel` = 3 × rsv: with the redirect on, a tainted region's whole free non-movable block is relabelled for MOVABLE only above N whole free blocks) / `vm.steer_redirect = 1` + `vm.steer_redirect_boot = 1` (the redirect confined to the regions boot tainted) / `vm.steer_reserve_pct = N` (r = ceil(N % of a region's pageblocks), after `rsv<N>`, which it overrides: `pct15` = 77 blocks). `suite_wm30.sh` also carries `evac[<N>]` and `evidx` (`vm.steer_evac_index = 1`, patch 17 on the `steer17` kernel) and the census of `suite_wm23.sh`. Run with `host/f30_batch.sh` (`host/f30_plan.sh` chains the batches of 30 and 31 and yields to another session's waiting batch); `KERNEL=` in the spec | 30, 31 |
| `whole` | `suite_wm30b.sh` (= `suite_wm30.sh` + this token; a new file because guests were running `suite_wm30.sh`) on the `steer18` kernel (patch 18): `vm.steer_redirect = 1` + `vm.steer_redirect_whole = 1` — the redirect takes whole free non-movable blocks above r only; `acctwhole`, `acctbootrdwhole` combine with v2's accounting and the boot confinement. Batch R4 through `host/f30_plan2.sh` (= `f30_plan.sh` + batch R4, a copy because `f30_plan.sh` was running) | 30 |
| `hbits<N>` / `lv1r<N>` / `w1p<N>` / `w2p<N>` / `norck` | `suite_hier.sh` (= `suite_wm28.sh` + these) on the `hier` kernel (pass `KERNEL=hier`): `vm.steer_h = N` (1 non-movable side, 2 movable up-chain check, 4 relabel gate, 8 merge rule; default 15, `hbits0` = 64 KiB pageblocks with the region rules only) / `vm.steer_reserve1 = N` (r_1, wholly free 64 KiB units a tainted 2 MiB block keeps; default 32 = no movable content) / `vm.steer_wm1_pct`, `vm.steer_wm2_pct` (per-level watermark fractions) / `vm.steer_pcp_recheck = 0`. The suite pins `vm.min_free_kbytes` to 45056 (`MINFREE`) on every kernel and adds the per-level clean-unit census (`census_levels.py`) to every snapshot and sample (findings/33) |
| `w1c0` / `rtime` / `sc0n<N>` / `bal` | `suite_hier36.sh` (= `suite_hier.sh` + the first three) on the `hier25` kernel: `vm.steer_wm1_count = 0` / `vm.steer_refuse_timing = 1` / `vm.steer_scan0 = N`; `hbits47` = the level-0 rule on, `hbits31` = the dry stamp on. `bal` (`suite_wm36.sh` = `suite_wm34.sh` + it, with `longgrow<RATE>`): a movable ballast (`creep_ballast36.c`, `BAL_MB`, `MIX_MB`) that shrinks as the creep's residents pin memory, so the memory left to the mix stays constant (findings/36 §7) |
| `peak<wl>` | `suite_peak.sh` on the `peak22` image (`host/run-arm-peak.sh`): `wl` = `web` (nginx + Python app tier + memcached under `wrk`), `kv` (memcached under `memcaslap`), `build` (v7.3 `make -j8` in 25-min boxes + source churn + gcc loop), `mix` (phase A production mix); 70 min of load (`PEAK_T`), page_owner census every `CENSUS` (120 s) by `peak_census.py`, 10 s sampler; `rsv<N>` / `wm[<N>]` / `strict` apply; `-<N>g` as usual (`basepeakbuild-32g`) | 22 |

Production form of R5, first form (`findings/14` §5.1): `…rsv32wmstrict` on the `steer10` kernel = `vm.steer_nonmovable` 65545 (masks 1 + 8 + 65536; "bits 1 + 8 + 16" before 2026-11-03 mixed positions and masks), reserve 32, watermark 32.
**Production form v2 (2026-11-09, `findings/27`)**: patches 1–12 plus `steer-rd` patch 15 with the accounting on — the same tokens plus `acct` on the `steer10rd` kernel, i.e. `steer10rdagecaprsv32wmstrictacct` (3 h production mix) and `steer10rdpilotcaprsv32wmstrictacct` (memory-full pilot), `-64g` for the large guest; run them with `host/rd26_batch.sh` / `host/big_batch.sh` and `KERNEL=steer10rd` in the spec (`guest/suite_wm26.sh`, `guest/suite_big26.sh`). `vm.steer_wm_account = 1`, `vm.steer_refuse_kswapd = 1`, `vm.steer_redirect = 0`; patches 13–14 are not part of the form (`kernels/steer-rd/SERIES.md`). The first form's arms are v2's controls.
**Patch 19 (2026-12-09, `findings/32`)**: `kernels/steer-rd/0019` on the v2 tip, build stem `steer19` — the per-region tables sized by the zone, no `STEER_MAX_REGIONS`; same tokens as v2 with `KERNEL=steer19` in the spec: `steer19{age,pilot}caprsv32wmstrictacct` (`host/rd26_batch.sh`), `steer19agecaprsv32wmstrictacct-128g` (`host/big29_batch.sh`; the v2 arm `steer10rdagecaprsv32wmstrictacct-128g` runs unsteered in `ZONE_NORMAL`, 29 §5.4). Tables: `host/cap32_tables.sh`. The builds `steer16`–`steer18`, `steerbpf` and `hier` still carry the cap of 64 regions per zone.

The GigaBlocks arms are `gigaagecap` and `gigapilotcap` (findings/16): the same mixes as `steer10agecaprsv32wmstrict` / `steer10pilotcaprsv32wmstrict` with no sysctl tokens, since Rik's design has none; run them with `host/run-arm-giga.sh` (guest suite `suite_giga.sh`).

The index arms (findings/17) are `gigaidxagecap` / `gigaidxpilotcap` with the optional tokens `noseed` / `relgate`, and `gigastrictagecap` / `gigastrictpilotcap`, all on the `gigaidx` kernel; run them with `host/run-arm-gigaidx.sh` (guest suite `suite_gigaidx.sh`, which sets the four sysctls from the tokens and adds the `## giga index` dump to every snapshot). `host/gigaidx_batch.sh` runs one four-guest batch after waiting for host room (running + 4 ≤ 8 small-guest equivalents), `host/gigaidx_driver.sh` queues the four batches, `host/gigaidx_index_check.sh` is the back-to-back index-versus-`/proc/pagetypeinfo` test (`results/gigaidx-index-check/`).

The findings/29 arms (2026-11-18, patches 6–7) run with `guest/suite_gigaidx29.sh` through `host/giga29_batch.sh` (SPEC `ARM:REP:PORT:MAXT:KERNEL[:SUITE]`, equivalents-based host count, a taken PORT stepped by 100) and `host/giga29_driver.sh` (batches P, E, F, then the 128 GiB batch G): `gigastrictpilotcapacct` (strict refusal + the accounting, token `acct`), the index arms `gigaidxagecap[noseed|relgate]` runs 2–3 on the 7-patch build (patch 6 on by default; token `nowhole` turns it off), `gigapilotcap` / `gigaagecap` controls from run5 and the v2 pilot `steer10rdpilotcaprsv32wmstrictacct` (run3, `suite_wm26.sh`) in the same batches. The 128 GiB / 32 vCPU guests (`gigaagecap-128g`, `steer10rdagecaprsv32wmstrictacct-128g`) run `guest/suite_big29.sh` (= `suite_big26.sh`, the mix scaling by RAM and vCPUs; 125 `ZONE_NORMAL` gigablocks, his visit budget of 64 can bind) through `host/big29_batch.sh`, which gives a guest of M GiB ceil(M/32) × 8 vCPUs, counts it ceil(M/32) equivalents (4) and launches only when no other guest runs on the host (12 h wait at most, logged in `results/logs/big29-<batch>.log`); `host/giga29_tables.sh` regenerates `findings/29-gigablock-opens-tables.md`.

## Scripts

Host side (`host/`), run from `experiments/quick-suite` with the `kvm` group (`sg kvm -c '…'`):

```
run-all.sh REPS SCALE           # arms in $ARMS (default "base defrag"); REP0, PORT0; one VM per (arm, rep), suite.sh in the guest
run-arm.sh ARM REP [SCALE]      # one VM on a private qcow2 overlay (/raid/ziy/vmrun), guest/suite.sh detached in the guest; env PORT, KERNEL, MAXT, SUITE_ENV
run-arm5.sh ARM REP [SCALE]     # as run-arm.sh but the guest runs $SUITE (default suite_pilot.sh) and strips pilot/rsv<N>; does NOT strip `strict`/`nowm` — pass KERNEL=
run-arm-wm.sh ARM REP [SCALE]   # as run-arm5.sh for suite_wm.sh; strips wm<N>/strict too (steer10agecaprsv32wmstrict -> linux-steer10);
                                #   writes host-start.txt / host-end.txt (host/host_record.sh: host load, memory, THP settings, the QEMU process's RSS and AnonHugePages, the other guests)
run-arm-giga.sh ARM REP [SCALE] # run-arm-wm.sh with guest/suite_giga.sh (gigablock capture + three-pass probe on every kernel); giga_batch.sh = the findings/16 batch (6 guests)
giga29_batch.sh BATCH ARM:REP:PORT:MAXT:KERNEL[:SUITE]..  # the batches of findings/29 (default SUITE=suite_gigaidx29.sh; the giga29_driver.sh queues P, E, F, G); big29_batch.sh = the 128 GiB batch (whole host only)
giga29_tables.sh                # regenerates findings/29-gigablock-opens-tables.md
run-arm-gigaidx.sh ARM REP [SCALE] # run-arm-giga.sh with guest/suite_gigaidx.sh; strips idx/strict/noseed/relgate too (gigaidxagecapnoseed -> linux-gigaidx); gigaidx_batch.sh BATCH = one four-guest batch of findings/17 (waits for host room), gigaidx_driver.sh queues them, gigaidx_index_check.sh = the back-to-back index check (17 §3.1), gigaidx_index_pairs.py its summary
run-arm-bpf.sh ARM REP [SCALE]  # run-arm-wm.sh with guest/suite_bpf.sh; strips fixed/alt too (steerbpfagecaprsv32wmstrictfixed -> linux-steerbpf); bpf_batch.sh = the findings/21 batches, two guests at a time
wm18_batch.sh BATCH ARM:REP:PORT:MAXT[:KERNEL[:SUITE]]..  # one host batch of findings/18: waits for room (other guests + batch <= 8), launches within a minute via run-arm-wm.sh
                                #   (SUITE= picks the guest script, KERNEL= the build stem), steps a taken PORT by 100, logs results/logs/wm18-<batch>.log
wm18_plan.sh                    # the batch plan of findings/18 (B, C | P1, P2, P3, then the alone run D when the host is empty)
rd26_batch.sh BATCH ARM:REP:PORT:MAXT[:KERNEL[:SUITE]]..  # evac_batch.sh for findings/26 (default SUITE=suite_wm26.sh, log results/logs/rd26-<batch>.log); rd26_table.py results ARM[/runN].. [--pick|--series] = its tables
f30_batch.sh BATCH ARM:REP:PORT:MAXT[:KERNEL[:SUITE]]..   # rd26_batch.sh for findings/30–31 (default SUITE=suite_wm30.sh, log results/logs/f30-<batch>.log); f30_plan.sh [R1 R3 R2 B2] runs the four batches in turn, yielding to another session's waiting batch; f30_table.py results ARM[/runN].. [--redirect|--evac|--series] = the columns the older readers lack (held / guard split / boot region / pfns per page / failures by class / mixed_pages); f30_plan2.sh [R4] = f30_plan.sh + batch R4 (patch 18, suite_wm30b.sh); f30_tables.sh writes findings/30 and 31's table files from R1 / R4 / R2 / B2 and R3
hier_batch.sh BATCH ARM:REP:PORT:MAXT[:KERNEL[:SUITE]]..  # rd26_batch.sh for findings/33 (default SUITE=suite_hier.sh, log results/logs/hier-<batch>.log, a 128 GiB guest counts 4); hier_table.py runs ARM/runN.. = the per-level tables,
                                #   hier_table.py fastpath results/hier-fastpath/<guest>.. = the fast-path table of guest/fastpath_bench.sh
f36_plan.sh STEP.. / f36_plan2.sh STEP..  # findings/36: drysmoke, dry (the dry-zone bench, two guests) / l0age, wm1, l0pilot (8 GiB batches with the 64 KiB control); creep36_plan.sh smoke|pair = the constant-free-memory creep pair
f36_table.py big|dry|extra|l0fp NAME=ARM/runN..  # tables of findings/36 (64 GiB batches, dry bench, patches 23–25 counters with the level census and cost, the level-0 fast-path bench)
                                #   (containment, the refusals and what became of them, the requester's and the daemons' bill, the pick's outcome counters, the sampler series); rd26_tables.sh regenerates findings/26-refusal-redirect-tables.md
evac_batch.sh BATCH ARM:REP:PORT:MAXT[:KERNEL[:SUITE]]..  # wm18_batch.sh for findings/23: counts running guests with `pgrep -c -f '^qemu-system-aarch64 '` and a 64 GiB guest as two,
                                #   default SUITE=suite_wm23.sh; evac_plan.sh = the two batches of findings/23 (A: 3 h aged mix, P: memory-full pilot), run23 of the steer10 arms as the control
thp24_batch.sh BATCH ARM:REP:PORT:MAXT[:KERNEL[:SUITE]]..  # evac_batch.sh with default SUITE=suite_wm24.sh and a host line (load, free memory, guests) every 15 min in
                                #   results/logs/thp24-host.log; thp24_plan.sh = the plan of findings/24: a 20-min smoke with an automatic sampler check, then the 24 h pair
creep34_plan.sh [gate smoke ctl grow]  # the plan of findings/34 (env RATE, GROW_MAX, LONG_T, PORT0): smoke, then batch c34-ctl (base, steer4, v2 under longcreep60) and c34-grow (steer4, v2 under longgrow<RATE>)
summarize.py results [glob]     # markdown tables (medians per arm/phase, probes, extfrag, page_owner, per-run spread); headline capability = clean 1G regions by page_owner
                                #   (as probe1g_table.py; since 2026-11-04), the hugetlb 1G got/asked column is the old content-view metric (13), kept as the secondary number
taint_table.py results ARM..    # per-1 GiB-region taint per run and snapshot (snap/<tag>.taint.json)
age_series.py results ARM..     # the phase-A sampler series of an age/pilot arm: tainted regions, claims, high-order free buddies over time
claim_regions.py results ARM..  # non-movable claims per 1 GiB region per phase from extfrag.raw.gz, and the fresh claims that opened each region (12)
steer_claims.py results ARM.. [--md]   # claims by cause (steer rule, the requester's pool at the claim), movable claim-backs of typed blocks, per-block ping-pong,
                                #   and the forced-claim dumps (mm_steer_claim* events of the steer13 kernel; the ping-pong part works on any extfrag trace) (08 §3.4, 12 §4)
r5_table.py results ARM.. [--summary|--series|--trace]   # R5 tables: reserve, breaches, refusals, per-region whole free blocks, claim trace (11)
r5_tables.sh                    # regenerates findings/11-movable-reserve-tables.md
wm_table.py results ARM.. [--cost|--series]              # watermark tables: containment, requester and daemon cost (schedstat), sampler series (14)
wm_tables.sh                    # regenerates findings/14-reserve-watermark-tables.md
wm18_extra.py results ARM.. [--sweep|--lat|--host]       # findings/18 tables: sweep summary per point (containment, THP fallback share, direct reclaim, daemon CPU, no-progress share),
                                #   the churn-time latency sampler (age/thp_lat.txt), the host record (host-start/end.txt)
walk28_table.py results ARM[/runN].. [--tags ..|--series]   # findings/28: the walk-length histogram of the steered pick (debug kernels steer4wh / steer10rdwh) per snapshot or per phase-A sample,
                                #   picks / walk_miss / walk_steps and steps per pick on any steering kernel, the per-request refusal counters where the kernel has them; w28_tables.sh regenerates findings/28-measurement-opens-tables.md
wm18_tables.sh                  # regenerates findings/18-watermark-sweep-tables.md
evac_tables.sh                  # regenerates findings/23-evacuation-tables.md (batches of evac_plan.sh)
probe1g_table.py results [ARM_REGEX] [--tags ..] [--md]  # the corrected capability table: old probe, clean regions (page_owner), clean ZONE_NORMAL, content-free, three-pass probe with stop classes (13)
giga_table.py results ARM.. [--main|--counters|--cost|--probe|--regions|--series]   # GigaBlocks comparison tables: his counters next to ours, breach proxy, probes (16); giga_tables.sh regenerates findings/16-gigablock-comparison-tables.md
                                #   --index adds the index, strict-refusal and release-gate counters (17); gigaidx_tables.sh regenerates findings/17-gigablock-index-tables.md
evac_table.py results ARM[/runN].. [--main|--evac|--series|--census]   # evacuation tables (23): containment with the census of movable pages inside the tainted regions, the evac_* counters and
                                #   kcompactd cost per block / per evacuated page, the sampler series, the end-of-run census per region; ARM/runN selects one run
thp24_table.py results ARM[/runN].. [--series|--cost|--csv|--creep] [--every N]   # long-horizon tables (24): per hour (or every N samples) the mix's THP fallback share, the probe's
                                #   success and latency, polluted pageblocks by page_owner / kpageflags / content, regions tainted, free order-9/10 supply, fresh claims; --cost the direct
                                #   compaction and reclaim, daemon CPU, watermark passes, residents and kernel memory per hour; --creep the resident population
creep34_table.py results ARM[/runN].. [--volume|--opens|--levels|--thp] [--every N] [--boot B] [--rsv R]   # findings/34: live volume against ⌈peak/K⌉ ; ⌈peak/(K−r)⌉ ; ⌈peak/r⌉, the opens, cost per tainted-region count, hourly THP and pollution side by side
bpf_table.py results ARM.. [--hook|--series]          # eBPF hook tables: policy, containment counters, index check, churn work; per-callback hook calls, program calls, refusals, differs-from-built-in, latency percentiles from the kernel histogram (21)
leak_analyze.py RESULTS/arm/runX > report.md             # for a run made with SUITE_ENV=LEAK=1: which non-movable pages sit in Movable-labelled blocks, migrated vs allocated in place
residue_run.sh NAME PORT        # boot a guest for the residue study (optional second disk DISK2=), residue_steps.sh NAME PORT MODE = the removal steps over ssh (09)
residue_classify.py BOOT.po.dump.gz STEP.po.dump.gz..    # classify every non-movable page_owner record by site category and block, diff dumps, which category would clean a block
residue_table.py results/residue/gN ; residue_sixruns.py results ARM..   # the step table of one guest; what the six aging runs' snapshots say
```

Guest side (`guest/`, reached through the 9p share at `/mnt/host`):

```
suite.sh ARM OUT [SCALE]        # phases p0–p6 (+ phase A with `age`); writes OUT/{suite.log,env.txt,snap/,probe/,age/,extfrag_events.txt,extfrag.raw.gz,
                                #   page_owner_agg.json,fragcg.txt,fio.json,iperf.json,slabtop.txt,dmesg.txt,DONE}
suite_pilot.sh                  # suite.sh + tokens pilot / rsv<N> / strict / nowm, region_movable.py in every snapshot (11)
suite_pilot_pin.sh              # suite_pilot.sh + test_pages_isolated tracepoint and pin_probe.py around the p5 probe (11 §3.4)
suite_wm.sh                     # suite_pilot.sh + tokens wm[<N>] / strict (bit 16), kswapd0/kcompactd0 CPU time (schedstat) in every snapshot and sample (14)
suite_wm18.sh                   # suite_wm.sh + tokens lat / pc<N> / trig<N> / defer<N> (18); suite_wm.sh itself untouched
suite_giga.sh                   # suite_wm.sh + Rik's gigablock_* vmstat counters, zoneinfo free_nonmovable, debugfs extfrag/gigablocks in every snapshot (snap/<tag>.giga.txt) and sample,
                                #   extfrag/gigablock_contig gzipped per snapshot, probe_1g.sh at p0-boot / p5-before / p5-after-compact (16)
suite_gigaidx.sh                # suite_giga.sh + tokens idx / noseed / relgate / strict -> vm.gigablock_{index,claim_ahead,release_gate,movable_strict}, the index dump in every snapshot (17);
                                #   gigaidx_index_check.sh = guest side of the back-to-back index check
suite_gigaidx29.sh              # suite_gigaidx.sh + tokens acct (vm.gigablock_strict_account) / nowhole (vm.gigablock_index_whole=0) of patches 6-7 (29)
suite_big29.sh                  # suite_big26.sh verbatim for the 128 GiB / 32 vCPU guests of findings/29 §5 (the mix scales by RAM and vCPUs)
suite_wm23.sh                   # suite_wm.sh + token evac[<N>] (vm.steer_evacuate) and the census region_movable23.py in every sample and snapshot (23)
suite_wm26.sh                   # suite_wm.sh + tokens redir / acct / kwake (vm.steer_redirect, vm.steer_wm_account + vm.steer_refuse_kswapd, the wake alone), the three sysctls in env.txt (26)
suite_wm28.sh                   # suite_wm26.sh + token lat (suite_wm18.sh's churn-time THP latency sampler) for the steer10rd arms (28)
suite_wm30.sh                   # suite_wm23.sh (census with the THP / anon / filepriv / file split, token evac) + the tokens of suite_wm26.sh + relabel / bootrd / pct<N> / evidx (30, 31); suite_big30.sh = suite_big26.sh + relabel / bootrd / pct<N> (30 at 64 GiB); suite_wm30b.sh = suite_wm30.sh + token whole (30 §4.5, patch 18 / steer18)
suite_swap35.sh                 # suite_big29.sh + tokens swap / zswap (35); host/swap35_plan.sh = its four 64 GiB pairs, host/swap35_table.py RESULTS ARM/runN.. [--swap|--series], host/swap35_tables.sh regenerates findings/35-swap-pressure-tables.md
suite_swap36.sh                 # suite_swap35.sh + token wset (37; the scripts keep 36 in their names); guest/wset36.c; host/swap36_plan.sh = its four 64 GiB pairs, host/wset36_table.py RESULTS ARM/runN.. [--main|--series], host/wset36_phase4.py, host/swap36_tables.sh regenerates findings/37-swap-in-working-set-tables.md
suite_hier.sh                   # suite_wm28.sh + tokens hbits<N> / lv1r<N> / w1p<N> / w2p<N> / norck, MINFREE pin, census_levels.py per snapshot and sample (33)
suite_hier36.sh / suite_dry36.sh (dry_bench36.sh, dry_pin36.c, dry_fill36.c) / suite_l0fp36.sh / suite_wm36.sh (creep_ballast36.c)  # findings/36: tokens above; the dry-zone bench (nodry / dry / drystamp / drytime, interleaved rounds); the level-0 fast-path bench (h15 / h47 / pack); the ballast creep
census_levels.py [--json]       # clean units per level by page_owner + kpageflags RESERVED: 64 KiB units, 2 MiB blocks, 1 GiB regions; pages per tainted unit, units per tainted block (33)
fastpath_bench.sh OUT [REPS]    # fault_bench.c (order-0 anon faults at 1 and 8 threads, file create/unlink) under configs off / pcp / full on the hier kernel, v2 elsewhere (33 §4)
suite_wm24.sh                   # suite_wm.sh + tokens long / creep<N> and the extended sampler (24); creep_resident.c is the resident it spawns (compiled in the guest)
suite_wm34.sh                   # suite_wm24.sh + the acct tokens of suite_wm26.sh + token grow<N> and a df section per sample (34); creep_resident34.c is its resident
suite_bpf.sh                    # suite_wm.sh + tokens fixed / alt (attach a steer_policy_ops program with bpf/build/steer_load), vm.steer_hook_timing, the program's own counters in every cost file and sample (21)
suite_peak.sh ARM OUTDIR        # the peak study (22): workload by token peak(web|kv|build|mix), census.jsonl (peak_census.py every CENSUS s: live non-movable pages by gfp type,
                                #   class, region, top sites; raw dumps at boot/peak/end/dropped), samples.jsonl (peak_sampler.py every SAMPLE s: meminfo, vmstat, sockstat, dentry/inode,
                                #   pagetypeinfo, steer counters); peak_app.py is the web arm's application tier
snap.sh, probe.sh               # one snapshot / one THP + hugetlb probe (probe.sh unchanged so that the old column stays comparable)
probe_1g.sh OUT TAG [N]         # the 1 GiB hugetlb probe with kprobes on the alloc_contig path, three passes (as is / after lru_add_drain_all / after a root-fs journal flush),
                                #   one row per 1 GiB candidate and attempt with the page that stopped it; probe_1g.py replays the trace (13); called by the suites at p0 and p5
blockscan.py                    # kpageflags block classifier (FREE / MOVABLE_ONLY / HAS_UNMOVABLE), --order 18 for 1 GiB
pageowner_agg.py                # page_owner dump → pages by (page type, block type), blocks/regions with non-movable, call sites
thp_probe.py                    # mmap N GiB + MADV_HUGEPAGE, fault timing, AnonHugePages
region_taint.py [--json]        # per-1 GiB-region taint on any kernel: kpageflags content view and page_owner view (migrated records excluded)
region_movable.py [--json]      # per-region census: free pages, movable content, other content, reserved; free pageblocks per region (11)
region_movable23.py [--json]    # the same plus the movable pages split into THP / anon / file+buffers (PG_private) / file — the classes that do or do not migrate (23)
pin_probe.py [--regions=..] [--lru]   # what alloc_contig_range would refuse per region, joined with page_owner; LRU census by migration-relevant flags (11 §3.4)
storm_probe.sh [SECONDS]        # the phase-1 storm standalone with a 1 s sampler (storm_sampler.py): slab, typed free pools, steer claims — the peak, not the survivors (07 §2.1.1)
residue_probe.sh snap|churn ..  # residue study: snapshot (region_taint + gzipped page_owner dump + meminfo/slabinfo/ps) or the phase-A churn for N seconds (09)
peak_census.py [DUMP.gz] [--dump OUT.gz]   # streaming page_owner classifier (22): non-movable = Unmovable/Reclaimable/HighAtomic gfp type, migrated records excluded
peak_table.py RESULTS ARM.. [--all]        # host: findings/22 tables (summary, classes, bound, cross-check against meminfo, series, regions)
peak_extrap.py RESULTS ARM.. [--sizes ..]  # host: the bound per machine size from a run's peak classes under the working-set / ram-filling scaling rules (22 §6)
```

Examples: `sg kvm -c 'ARMS="baseagecap steeragecap" MAXT=16200 ./host/run-all.sh 2 1'` (08);
`sg kvm -c 'PORT=2351 MAXT=16200 ./host/run-arm-wm.sh steer10agecaprsv32wmstrict 1'` (14; the runner derives `linux-steer10` from the arm);
`sg kvm -c 'PORT=2361 MAXT=16200 ./host/run-arm-giga.sh gigaagecap 1'` (16; `host/giga_batch.sh` runs the whole six-guest batch);
`sg kvm -c 'SUITE_ENV=LEAK=1 PORT=2222 ./host/run-arm.sh tfc-3g leak1 1'` (06 §3.7). Smoke test of a new kernel:
`SUITE_ENV="AGE_T=180 AGE_SAMPLE=60" ./host/run-arm.sh steer4agecap smoke 0.1`.
Peak study (22): `sg kvm -c 'PORT=2381 SUITE_ENV="PEAK_T=4200 TAIL_T=300 SAMPLE=10 CENSUS=120" ./host/run-arm-peak.sh basepeakweb 1'` (needs the `peak22` base image, 22 §10).
The guest is reached with `host/id_vmkey` (gitignored; the public key is in the image's `/root/.ssh/authorized_keys`).

BPF side (`bpf/`, findings/21): `steer_policy.bpf.c` (the fixed policy as a `steer_policy_ops` program), `steer_alt.bpf.c` (a different
admissible policy), `steer_policy_common.h` (per-CPU snapshot of the context, `for_each_cand` over `bpf_for`), `steer_load.c` (libbpf loader:
`steer_load OBJ` attaches and pins the link at `/sys/fs/bpf/steer_policy`, `-d` detaches, `-s` prints the program's counters), `Makefile`
(`make objs` needs clang + libbpf headers and `build/vmlinux.h` from the kernel's BTF — run it in a guest with `clang llvm bpftool libbpf-dev`
installed, or on a host that has them; `make loader` in the guest). `build/` is gitignored: rebuild the objects whenever the kernel's BTF changes.

## Reading the results

* **Three raw traces are not in git.** `results/gigapilotcap/run5/extfrag.raw.gz` (262 MiB), `results/gigapilotcap-64g/run1/extfrag.raw.gz` (169 MiB) and `results/gigapilotcap-64g/run2/extfrag.raw.gz` (100 MiB) exceed GitHub's 100 MiB file limit and were removed from the history on 2026-11-21 (gitignored since). They stay on the host at those paths and in `/raid/ziy/mm-specs-raw-traces/`; everything the findings cite from them is in the small siblings (`extfrag_events.txt`, `extfrag_by_region.json`, `page_owner_agg.json`), so only the trace readers (`claim_regions.py`, `r5_table.py --trace`, `steer_claims.py`) need the raw file.
* **On the `giga` kernel** the label view of taint is `extfrag/gigablocks` (`nonmovable_blocks > 0`; zone-relative gigablock numbers, DMA = regions 1–3, Normal = 4–8), there is no `claim_fresh`: regions opened are read from the label series and the extfrag trace (`host/claim_regions.py`), the misses term from `gigablock_claim_full_scan` / `_partial_scan` / `_scan_limit`, the breach proxy from page_owner's "Movable in Unmovable/Reclaimable block" pages and his `gigablock_movable_added_*` (findings/16).
* **Headline capability = clean regions** (1 GiB regions with no allocated non-movable page in the page_owner view,
  `probe1g_table.py`), not the hugetlb "got / asked" column: the old probe is refused by one in-flight page or one ext4 metadata
  buffer and equals the kpageflags content-free count (findings/13). Three views of taint are reported everywhere: label (steer
  counters), content (kpageflags, includes pcp-held and batch-held pages — over-counts), page_owner (allocated pages, migrated
  records excluded — the one to use).
* **Count regions opened, not residue pages**: the kernel's `claim_fresh` / `claim_fresh_forced` counters are what the bound is
  about (findings/09, 10 §3c, 12); `U_po` after the storm is the same in every aged arm.
* **Same-batch comparisons only** for cost figures (4–6 guests share the host; churn work varies 2× between batches); counts per
  unit of work are robust. Daemon cost from `/proc/<pid>/schedstat` (`suite_wm.sh`), not `pgsteal_*` (inflated by large folios).
* page_owner's page "type" is the allocation gfp's migratetype and travels with the record across migration, so "Unmovable in
  Movable block" includes LRU pages compaction moved there (`pageowner_agg.py` reports them separately; `leak_analyze.py`).

* The debugfs `steer` dump has two views of taint that do not add up to each other by design (`28` §3): `nm_blocks` is the **label**
  view per region and includes the memblock-reserved blocks `steer_init_reserved()` marks (`ZONE_DMA` reads 37 / 0 / 48 at boot with
  0 typed blocks); `nm_fill` is the **typed-block** histogram (Unmovable + Reclaimable blocks of the zone by free pages, pcp-held
  pages counted as allocated) and its bucket sum equals pagetypeinfo's typed-block count at every quiet snapshot. Compare each with
  its own kind.

## Pitfalls

* Never edit `guest/*.sh` while a VM is running it (bash reads the shared script incrementally; an edit garbles the parse mid-run
  and the suite dies silently until the timeout). Replace a guest script atomically (write `.new`, then `mv`) when other VMs may
  exec it, or add a new file (which is why `suite_pilot.sh`, `suite_wm.sh`, `run-arm5.sh`, `run-arm-wm.sh` exist).
* A `>(tee …)` process substitution makes bash 5.2's bare `wait` hang; `pkill -f` patterns must be anchored.
* `trace-cmd record` dies with a detached session (tracefs is read directly instead); a large `buffer_size_kb` is itself a
  scattered unmovable allocation (keep it small).
* `ALLOC_NOFRAGMENT` is implied for `ZONE_NORMAL` whenever a lower zone is populated (`-3g` arms avoid that), so a claim in
  `ZONE_NORMAL` takes order-≥ 9 buddies only — K and the reserve are whole free pageblocks (findings/11 §5.2).
* `gzip -c` on a debugfs file writes an empty archive — `cat` it through a pipe. The image has ~815 k free inodes.
* `KERNEL=` is a full Image path or (since 2026-11-04, `run-arm5.sh` and `run-arm-wm.sh`) a build stem: `KERNEL=steer11` means `$KBUILDS/linux-steer11/arch/arm64/boot/Image`;
  omit it and `run-arm-wm.sh` derives `linux-<stem>` from the arm name.
* Phase 2's `stress-ng --fork 4 --exec 2 --pthread 2 --vfork 1` still dies with SIGILL in `suite_pilot.sh` and `suite_wm.sh`: the
  2026-10-31 fix reached `suite.sh` only, so in every pilot / watermark run (and every `suite.sh` run before the fix) phase 2 was
  the gcc loop alone, after the churn. Port the fix when no VM is running (TODO, 2026-11-03).
* `probe1g_table.py`'s and `summarize.py`'s clean-region fallback for runs without a taint file uses `nonmovable_alloc_excl_migrated` where the
  aggregate has it, else `nonmovable_alloc` (migrated records included); the taint rule excludes them — one tag of one arm differs (`basecap`, `p5-after-compact`: 4 vs 5 of 8).
  The runs of `06` before the page_owner aggregate (`base`, `defrag`, `steer`, `steerpack`, the `-3g` arms, `tfc*`) have no clean-region value at all (`—`).
* Patches 1–3 as exported (`steer-oct2026/`, `steer-r5/`, `steer-wm/` 0001–0003) carry the original expressions `(steer_scan + 1) / 2` (patch 2) and
  `1L << 40` (patch 3, the pick score); patch 4 replaces both functions, so no build of the full series contains them (checked 2026-11-04 by
  `git grep` on `steer-wm` at patch 13; review item C13). They are harmless in the measured configuration (`vm.steer_scan` ≤ 4096, 64-bit `long`);
  a build that stops at patch 2 or 3 reused outside it should fix them in place.
* `run-arm5.sh` does not strip the `strict` / `nowm` tokens when deriving the kernel from the arm name (pass `KERNEL=`);
  `run-arm-wm.sh` strips `wm<N>` and `strict`. Until 2026-10-31 `suite_pilot.sh` did not parse `strict` / `nowm` — a "strict" run
  whose `env.txt` lacks `vm.steer_reserve_strict = 1` ran the escape form (one such run is re-filed as `results/steer9pilotcaprsv32/run1`).
* BPF objects (`bpf/`): compile them in a guest (the host has clang but no libbpf headers) against a `build/vmlinux.h` dumped from
  the *same* kernel build's BTF — a `vmlinux.h` from another build loads but the CO-RE relocations may silently read other fields.
  The verifier rejects variable-offset reads through the `struct_ops` context pointer (copy it with `bpf_probe_read_kernel()`) and
  runs out of its 1 M-instruction budget on unrolled loops over 64 candidates (use `bpf_for` and masked indices). Program-side
  counters read by `steer_load -s` and the kernel's `prog` counts are sampled at different instants and differ by a few calls.
* A `steer_policy` program that refuses is consulted once per order of the fallback loop on every allocation that reaches it
  (findings/21 §3.2: 194 M calls in a 120 s network phase): read `hook_clean calls` before blaming the workload.
* The suite snapshots the storm's survivors, not its peak; probe peaks with `storm_probe.sh` (findings/07 §2.1.1).
* `fsfreeze` in pass 3 of `probe_1g.sh` stalls the suite's background jobs for a few milliseconds; it is a diagnostic.
* Starting a guest churn twice through a hung ssh runs two loops on one tree (residue study).
* On a kernel with 64 KiB pageblocks (`hier`, `hier25`, `steer10rdpb4`, `basepb4`) the shared readers read the pageblock size since 2026-12-11 (findings/36 §1: `pageowner_agg.py`, `region_taint.py`, `blockscan.py`, `host/pbsize.py` for `probe1g_table.py`, `summarize.py`, `r5_table.py`, `leak_analyze.py`); a `po.json` or `.taint.json` written on such a kernel before that date counts 64 KiB pageblocks as "blocks" and its 1 GiB fields are wrong — use `census_levels.py` (`snap/*.levels.json`) for those runs. `blockscan.py` was always pfn-based. `vm.min_free_kbytes` follows the pageblock size (11369 against 45056 at 8 GiB): pin it (`suite_hier.sh` does).
