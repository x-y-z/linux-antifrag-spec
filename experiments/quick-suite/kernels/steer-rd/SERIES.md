# steer-rd — the production form plus patch 15 (findings/26)

Branch `steer-rd` of `repos/linux` = `steer-wm` patches 1–12 (the production form: `kernels/steer-wm/0001`–`0012`) with patch 15
on top. Patches 13 (trace events) and 14 (evacuation) are not part of the production form and are not in this branch.

Build stem `steer10rd` (`/raid/ziy/build/linux-steer10rd`, `.config` copied from `linux-steer12`):

    git worktree add /raid/ziy/src/linux-steer-rd -b steer-rd <steer-wm patch-12 commit>   # 41d265e06db9 at the time
    cd /raid/ziy/src/linux-steer-rd && git am kernels/steer-rd/0015-*.patch
    KSRC=/raid/ziy/src/linux-steer-rd KBUILD=/raid/ziy/build/linux-steer10rd qemu-img/build-kernel.sh

Sysctls (all default 0): `vm.steer_redirect`, `vm.steer_wm_account`, `vm.steer_refuse_kswapd`; suite tokens `redir`, `acct`
(account + refuse_kswapd), `kwake` (`guest/suite_wm26.sh`, `host/rd26_batch.sh`). Counters in `/sys/kernel/debug/steer`:
`mov_redirect_claim`, `mov_redirect_steal`, `mov_redirect_fail`, `mov_guard_refused`, `refuse_kswapd_wakes`, `wm_account_denied`.

## Production form v2 (2026-11-09, findings/27)

The production form of the mechanism is, since 2026-11-09, **patches 1–12 of `steer-wm` plus this patch 15, with the
accounting on**: `vm.steer_wm_account = 1` and `vm.steer_refuse_kswapd = 1`, `vm.steer_redirect = 0`, and the sysctls of the
first form unchanged (`vm.steer_nonmovable = 65545`, `vm.steer_reserve = 32`, `vm.steer_wm_blocks = 32`, `vm.steer_reserve_strict = 1`,
`vm.steer_r4 = 1`). Patch 15 is applied on the patch-12 tip (`41d265e06db9`); patches 13 (trace events) and 14 (evacuation) are not
part of the form and the series is not renumbered. The build stem stays `steer10rd`; the suite arms are
`steer10rd{age,pilot}caprsv32wmstrictacct` (`guest/suite_wm26.sh`, `guest/suite_big26.sh`; pass `KERNEL=steer10rd` to the runner).
To reproduce v2 from this directory: the recipe above, then the two sysctls at boot (the suite's `acct` token sets them).
The first form (patches 1–12, build `steer10`, arms `steer10…rsv32wmstrict`) remains the control of findings/27.

## Patch 16 (2026-11-18, findings/30): redirect variants that keep the non-movable pool, the reserve as a fraction

`0016-*.patch` applies on patch 15 (branch `steer-rd16` of `repos/linux`, worktree `/raid/ziy/src/linux-steer-rd16`, build stem
`steer16`, `/raid/ziy/build/linux-steer16`, `.config` copied from `linux-steer10rd`). Four sysctls, all default 0 (v2 unchanged until set):

* `vm.steer_r_relabel` — with the redirect on, a tainted region's whole free non-movable block is relabelled for MOVABLE only while
  the region keeps max(r, r_relabel) whole free blocks after it (findings/26 §7 item 3). Counter `mov_relabel_held`.
* `vm.steer_redirect_boot` — with the redirect on, the relabel is confined to the regions boot tainted (`steer_boot_nm[]`, the taint
  `steer_init_reserved()` left: memblock-reserved pages, never freed). Counter `mov_bootrd_held`; debugfs line `zone X boot_nm:`.
* `vm.steer_reserve_pct` / `vm.steer_wm_pct` — r (the watermark) = ceil(pct × pageblocks per region / 100), written through to
  `vm.steer_reserve` / `vm.steer_wm_blocks` (findings/22 §6, 19 §5). 15 % of a 1 GiB region of 2 MiB blocks = 77 blocks.
* `mov_guard_bulk` — the strict guard's refusals on a pcp bulk refill's continuation, split from `mov_guard_refused` (now the plain path only).

    git worktree add /raid/ziy/src/linux-steer-rd16 -b steer-rd16 steer-rd      # the patch-15 tip caef0f79dac4
    cd /raid/ziy/src/linux-steer-rd16 && git am kernels/steer-rd/0016-*.patch
    KSRC=/raid/ziy/src/linux-steer-rd16 KBUILD=/raid/ziy/build/linux-steer16 qemu-img/build-kernel.sh

`0018-*.patch` applies on patch 16 (same worktree and branch `steer-rd16`, commit 16b1d461421a; build stem `steer18`,
`/raid/ziy/build/linux-steer18`, `.config` copied from `linux-steer16`). One sysctl, default 0:

* `vm.steer_redirect_whole` — with the redirect on, a redirected refusal may take only a whole free non-movable block above the
  reserve (the `relabel` step of `KRules.strict`); the kernel's claim of a more-than-half-free block at buddy orders below the
  pageblock (`try_to_claim_block()`) and the single-buddy steal fail as the strict refusal did. The plain fallback (Movable lists
  empty at every order) keeps the kernel's rule. Counter `mov_whole_held`. Why: findings/30 §4.2 — batch R1 found that the
  redirect empties the boot region's non-movable pool through that half-free claim, which no whole-block rule (patch 15's guard,
  patch 16's two variants) reaches; `mov_relabel_held` and `mov_bootrd_held` read 0.

    cd /raid/ziy/src/linux-steer-rd16 && git am kernels/steer-rd/0018-*.patch
    KSRC=/raid/ziy/src/linux-steer-rd16 KBUILD=/raid/ziy/build/linux-steer18 qemu-img/build-kernel.sh

Suite token `whole` (`guest/suite_wm30b.sh`, `KERNEL=steer18`): arms of findings/30 §4.5 (batch R4, `host/f30_plan2.sh`):
`steer18pilotcaprsv32wmstrictacct` (v2), `…rediracct` (redirect as 26), `…acctwhole` (redirect of whole blocks only),
`…acctbootrdwhole` (boot-confined + whole only).

Suite tokens (`guest/suite_wm30.sh`, `guest/suite_big30.sh`; `KERNEL=steer16` in the batch spec): `relabel[<N>]` (bare = 3 × rsv),
`bootrd` (redirect + boot confinement), `pct<N>` (after `rsv<N>`, which it overrides). Arms of findings/30: `steer16pilotcaprsv32wmstrictacct`
(v2), `…rediracct` (redirect as 26), `…rediracctrelabel` (threshold 3r = 96), `…acctbootrd` (boot-confined); `steer16{age,pilot}caprsv32wmstrictacct[pct15]`
(r = 32 against 15 % = 77), `-64g` through `host/big_batch.sh` with `suite_big30.sh`. Driver: `host/f30_plan.sh`; tables: `host/f30_table.py`.
