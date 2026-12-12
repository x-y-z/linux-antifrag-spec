# steer-hier — the two-level prototype of the hierarchical contract (findings/25, findings/33)

Goal of the study: a formalized, specified and bounded anti-fragmentation mechanism for the Linux page allocator. This
branch is the prototype of the contract of `findings/25` at more than one contiguity unit: the same rules at the 64 KiB
pageblock, the 2 MiB block and the 1 GiB region, so that one mechanism serves the 2 MiB THP target and the 1 GiB target.

Branch `antifrag-2026/steer-hier` of `repos/linux` = `antifrag-2026/steer-rd` (production form v2: patches 1–12 + 15, tip
`caef0f79dac4`) with three patches on top. Numbers 16–19 are taken by `steer-rd16`, `steer-evac17` and `steer-rd19`; none of
those is under this branch.

| patch | commit | what |
|---|---|---|
| `0020` | `55328aea5f87` | the pcp layer (`25` §6.3): the block label is re-read when a page leaves a pcp list; a stale entry goes back to the buddy under its current label. `vm.steer_pcp_recheck` (1). Stolen refills are marked in `page->private` and let through. |
| `0021` | `bb71cd0aab25` | the middle level: per-2 MiB-block state under the region (`struct steer_mid`), bottom-up claim with whole-run relabelling, the movable up-chain check, the relabel gate, the merge rule, per-level watermarks as fractions, per-level counters. `vm.steer_h` (15), `vm.steer_reserve1` (32), `vm.steer_scan1` (64), `vm.steer_wm1_pct` (0), `vm.steer_wm2_pct` (0). |
| `0022` | `7c164feb09dc` | a per-zone, per-type jiffy stamp for a level-1 claim walk that found nothing under `ALLOC_NOFRAGMENT`: the next such request is refused at once until a unit becomes wholly free or a label changes (`steer_mid_set()` clears it). `vm.steer_h` bit 16, off by default (`hbits31`). Counters `dry1_set`, `dry1_skip`. Why: `findings/33` §5.3 — 105 M refused attempts and −8 % loopback throughput in the network phase of batch P1. |

Build: the two-level form needs a pageblock smaller than 2 MiB. On arm64 with 4 KiB pages:

    git worktree add /raid/ziy/src/linux-hier -b antifrag-2026/steer-hier antifrag-2026/steer-rd
    cd /raid/ziy/src/linux-hier && git am kernels/steer-hier/00*.patch
    # .config of linux-steer10rd with CONFIG_PAGE_BLOCK_MAX_ORDER=4  (pageblock = 64 KiB; v2 has 10, i.e. pageblock_order 9)
    KSRC=/raid/ziy/src/linux-hier KBUILD=/raid/ziy/build/linux-hier qemu-img/build-kernel.sh

Build stem `hier`. With `pageblock_order >= 9` (the v2 `.config`) no per-block state is allocated and `steer_h_on()` is
false; patch 20 is active on any build. Control with stock v7.3 and 64 KiB pageblocks: build stem `basepb4`.

Levels and what the kernel enforces at each (the reserve profile is decided in `findings/33` §1):

| level | unit | fan-out | reserve | index | rules enforced |
|---|---|---|---|---|---|
| 0 | 4 KiB page in a 64 KiB pageblock | K_0 = 16 | none (counted) | none (free-list order); with bit 32 the partial-unit maps of patch 25 | the label only: type-follows-content, patch 20; with bit 32 fullest-unit-first |
| 1 | 64 KiB unit in a 2 MiB block | K_1 = 32 | `vm.steer_reserve1` = 32 (a tainted block takes no movable content) | exact: `steer_mid_cand` bitmap + per-block free-unit bitmap | (i) bottom-up claim, (ii) fresh rule, (iii) movable check, relabel gate, merge rule |
| 2 | 2 MiB block in a 1 GiB region | K_2 = 512 | `vm.steer_reserve` = 32 | exact: v2's per-region index, now in 2 MiB blocks | v2's rules, R4 and R5 strict |

`vm.steer_h` bits: 1 non-movable side (claim + run relabel + level-1 fresh rule), 2 movable side (up-chain check),
4 relabel gate, 8 merge rule, 16 the dry stamp of patch 22 (not in the default 15). `vm.steer_h=0` on this build is "64 KiB pageblocks with the region rules only".

Counters in `/sys/kernel/debug/steer` — level 1: `claim_tainted_1` (64 KiB unit opened in a tainted block), `claim_fresh_1`
(2 MiB block opened), `walk_miss_1`, `fresh_reserve_miss_1`, `nm_refused_strict_1`, `mov_picks_1`, `mov_redirect_1`,
`mov_deferred_1`, `mov_refused_strict_1`, `mov_claimback_refused_1`, `viol_1`; level 2: v2's `claim_tainted` (block opened in
a tainted region), `claim_fresh` (region opened), `walk_miss`, `fresh_reserve_miss`, plus `viol_2`; gate: `relabel_ok_1/2`,
`relabel_refused_1/2`, `relabel_ungated`, `merge_taint_refused`, `merge_cleared`; pcp: `pcp_stale_nm`, `pcp_stale_mov`;
watermarks: `wm1_runs`, `wm1_units`, `wm1_noprogress`. Lines per zone: `levels:` (labelled units / blocks / regions: current,
peak, boot), `mid_fill:` (fill histogram of tainted blocks), `mid_check` (per-block state against the pageblock bitmap and the
free lists; must read `ok`). The refusal counters count attempts, not requests (one request tries several orders).

Suite: `guest/suite_hier.sh` (tokens `hbits<N>`, `lv1r<N>`, `w1p<N>`, `w2p<N>`, `norck`; pins `vm.min_free_kbytes` to the
2 MiB-pageblock value), `host/hier_batch.sh` (pass `KERNEL=hier`), `guest/census_levels.py` (clean units per level by
page_owner), `guest/fastpath_bench.sh` + `guest/fault_bench.c` (fast-path cost). Results: `findings/33`.

Patches 23–25 (2026-12-11, `findings/36`; tip `fa70ce91a05a`, build stem `hier25`, `KBUILD=/raid/ziy/build/linux-hier25`; the
`hier` image stays at patch 22 for the repeats of `findings/33`):

| patch | what | switch | counters |
|---|---|---|---|
| 23 | the level-1 watermark pick predicts, from the per-unit free counts, how many units packing a block's movable pages can empty, and skips blocks where the answer is none | `vm.steer_wm1_count` (1; 0 = patch 21's pick) | `wm1_skip_nogain`, `wm1_expect`, `wm1_mov_pages` |
| 24 | a refused level-1 claim counted per walk and per request, and timed | `vm.steer_refuse_timing` (0) | `nm_ref1_walks`, `nm_ref1_req`, `nm_ref1_req_served`, `nm_ref1_walk_ns`, `nm_claim_walks`, `nm_claim_walk_ns` |
| 25 | level-0 packing rule and index: a non-movable request below the pageblock order takes its page from the fullest partly free labelled unit of its type (per-block `part` bitmap, per-zone candidate bitmap, a cache of 8 units per type, scan capped) | `vm.steer_h` bit 32 (off in the default 15), `vm.steer_scan0` (64) | `open_0` (on every setting: a wholly free labelled unit takes its first non-movable page), `l0_picks`, `l0_served`, `l0_cache_hits`, `l0_scans`, `l0_scan_blocks`, `l0_scan_empty`, `scan0_cap`; per zone `l0_fill:` and `l0_check` |

Suite for these: `guest/suite_hier36.sh` (= `suite_hier.sh` + tokens `w1c0`, `rtime`, `sc0n<N>`); level 0 is switched with
`hbits47`. The dry-zone bench: `guest/dry_bench36.sh` with `guest/dry_pin36.c`. Tables: `host/f36_table.py`.

Control for the pageblock size alone: production form v2 (`/raid/ziy/src/linux-steer-rd` at `caef0f79dac4`, no patch 20) built
with this branch's `.config` (`CONFIG_PAGE_BLOCK_MAX_ORDER=4`), build stem `steer10rdpb4`; its reserve and watermark count
pageblocks, so the arm carries `rsv1024 wm1024` (64 MiB per tainted region, the bytes of `rsv32` at 2 MiB).

Not in this branch: the per-cpu pageblock
cache of Johannes Weiner's RFC (it would replace patch 20), a level-1 form of the redirect (patches 16/18).

Builds: batches F, P1 and M1 of `findings/33` ran the image of commit `bb71cd0aab25` (patches 20–21); the image was then rebuilt in
place at `7c164feb09dc` (patch 22; with `vm.steer_h = 15` the stamp is never set or read), which later batches ran — `kernel.txt` in
each result directory has the image's sha256 and `env.txt` the `uname`.

The 64 GiB pair of `findings/33` §5.5, run 2026-12-09 (two guests of 64 GiB = 4 small-guest equivalents; the script waits for room under 8):

    host/hier_big_batch.sh B1 steer10rdpilotcaprsv32wmstrictacct-64g:33:<port>:18000:steer10rd \
                              hierpilotcaprsv32wmstrictacct-64g:33:<port>:18000:hier
