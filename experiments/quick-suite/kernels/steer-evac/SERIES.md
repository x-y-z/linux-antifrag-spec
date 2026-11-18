# steer-evac — evacuation (patch 14) under production form v2 (patch 15), with the index-driven scanner and gate (patch 17; findings/31)

Branch `steer-evac17` of `repos/linux` (worktree `/raid/ziy/src/linux-steer-wm17`) = `steer-wm` patches 1–14 (`kernels/steer-wm/0001`–`0014`:
the production form, the trace events of 13 and the evacuation worker of 14) + patch 15 cherry-picked onto the patch-14 tip (`0015-*.patch`
here: the same change as `kernels/steer-rd/0015`, with the three both-added conflicts against 13/14 resolved — the sysctl doc block, the
sysctl table, the debugfs header line) + patch 17 (`0017-*.patch`). Build stem `steer17` (`/raid/ziy/build/linux-steer17`, `.config` copied
from `linux-steer14`). Patch 16 is not in this branch (the redirect variants are findings/30's; the evacuation arms run with the redirect off).

Patch 17, one sysctl `vm.steer_evac_index` (default 0 = patch 14 as findings/23 ran it):

* scanner (23 §3.5): a sweep walks only Movable / CMA-labelled blocks that are not wholly free by patch 3's `block_free[]`, and
  non-movable-labelled blocks with a recorded residue; every 4th sweep of a region (`STEER_EVAC_DEEP_EVERY`) is a deep sweep that walks the
  non-movable-labelled blocks too and records per block the LRU pages it met (`steer_evac_seen[]`, one `unsigned short` per pageblock);
* gate (23 §5): the region's movable estimate adds that record over its non-movable-labelled blocks (debugfs `mixed_pages:` per region);
* counters: `evac_blocks_walked / skipped_free / skipped_nm`, `evac_deep_sweeps`, and the pages a migration round put back by the classes
  of findings/13 §4: `evac_fail_thp / anon / filepriv / file / other`.

    git worktree add /raid/ziy/src/linux-steer-wm17 -b steer-evac17 steer-wm      # the patch-14 tip dd4d5f88dda3
    cd /raid/ziy/src/linux-steer-wm17 && git am kernels/steer-evac/0015-*.patch kernels/steer-evac/0017-*.patch
    KSRC=/raid/ziy/src/linux-steer-wm17 KBUILD=/raid/ziy/build/linux-steer17 qemu-img/build-kernel.sh

Suite: `guest/suite_wm30.sh` (tokens `evac[<N>]`, `evidx`, `acct`; `KERNEL=steer17`); arms of findings/31: `steer17agecaprsv32wmstrictacct`
(v2), `…acctevac` (v2 + evacuation as 23), `…acctevacevidx` (both fixes), `steer17agecaprsv32wmstrict` (the first form, 23's control, same
binary with everything off). Driver: `host/f30_plan.sh R3`; tables: `host/f30_table.py --evac`, `host/evac_table.py`.
