# Handover: host 0622 shut down (written 2026-12-26)

The study's goal is unchanged: a formalized, specified and bounded anti-fragmentation mechanism for the Linux page
allocator, measured at the 1 GiB region (see `AGENTS.md`). This note records where everything is now that the
measurement host and its `/raid` disk are gone.

## State at shutdown

- Findings 00–37 are committed; `findings/15-synthesis.md` is the entry point and `findings/00-overview.md` the index.
  The last wave: 32 (64-region cap removed, patch 19, 128 GiB next to Rik van Riel's tree), 33 (two-level prototype,
  patches 20–22), 34 (24 h unsteered control and growing creep), 35 and 37 (swap), 36 (prototype follow-ups, patches 23–25).
- No guest was running and no session was mid-task when this was written.
- `main` is pushed to both remotes (`origin` = GitLab, 5 MiB per-file limit; `github`, 100 MiB limit).
- Kernel branches: every `antifrag-2026/*` branch of `repos/linux` is on the `antifrag` remote, including `steer-hier`
  at `fa70ce91a05a` (patches 20–25). The exported patches under `experiments/quick-suite/kernels/` are the same content.

## Open items (`TODO.md`)

- Zi's own: review and send the reply to Rik's claiming series (refresh points a–e in the item, and findings 32–37 now
  give the 128 GiB same-batch result and the swap answer); sign and send the drain-first patch. Nothing was sent by a session.
- Six measurement items from findings 35 and 37 (128 GiB pilot with and without swap, a stressor without its own
  page-out, the W36a collapse, why v2's reclaim hits the resident set harder, the THP probe p99 on v2, a zswap pair with
  the working set). All need a host.

## What was on `/raid/ziy` and where it is now

Copied to `/home/scratch.ziy_research_1/workspace1/raid-backup/` (8.5 GiB, verified by size and, for the kernel images, byte for byte):

| was | now | what |
|---|---|---|
| `/raid/ziy/build/linux-<stem>/` | `raid-backup/build/linux-<stem>/` | for each of the 33 builds: `arch/arm64/boot/Image`, `.config`, `System.map`, `include/config/kernel.release`; plus all build logs. Object trees were not kept (154 GiB, rebuildable). |
| `/raid/ziy/mm-specs-raw-traces/` | `raid-backup/mm-specs-raw-traces/` | the raw extfrag traces removed from git history (over the remotes' file limits) |
| `/raid/ziy/vmrun/` | `raid-backup/vmrun/` | smoke-run consoles and the few overlays that were left |
| `/raid/ziy/mm-specs-rewrite/` | `raid-backup/mm-specs-rewrite/` | refs and remotes recorded before the 2026-11-21 history rewrite |

Not copied: `/raid/ziy/src/linux-*` (16 git worktrees of `repos/linux`, all clean, every head on the `antifrag`
remote), the uv caches, and the build object trees.

## To resume on a new host

1. The suite scripts default to `/raid/ziy/build/linux-<stem>/arch/arm64/boot/Image` and `/raid/ziy/vmrun`. Either copy
   `raid-backup/build` to that path on the new host or point the scripts' build-root and run-directory variables at
   another location (see `experiments/quick-suite/README.md`, "kernels" and `run-arm.sh`).
2. The images run as they are; to rebuild one, `git am` the series from `experiments/quick-suite/kernels/<series>/`
   onto v7.3 (or check out the `antifrag-2026/*` branch), use the saved `.config`, and build with `qemu-img/build-kernel.sh`.
3. `repos/linux/.git/worktrees/` still lists the 16 worktrees that lived on `/raid`; run `git worktree prune` there.
4. The guest base image and scripts are in `workspace1/qemu-img/` on scratch and were never on `/raid`.
5. The 64-region cap is lifted only in kernels with patch 19 (`steer19`, `hier*`); older `steer*` images switch steering
   off above 64 regions per zone.
6. Result files over 5 MiB are untracked and listed at the end of `.gitignore`; they exist only in this checkout on scratch.
