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
