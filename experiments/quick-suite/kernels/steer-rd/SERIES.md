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
