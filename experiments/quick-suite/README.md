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
| `steer-wm` | 1–10 | `steer10` | the reserve as a per-zone high-order watermark kept by kcompactd (`vm.steer_wm_blocks`; bit 16 = strict pick; counters `wm_*` in debugfs `steer`) | 14 |
| `probe-debug` | 1 (on `steer-r5`) | `probe` | `lru_add_drain_all()` at the top of `alloc_contig_frozen_pages()` — the 1 GiB probe fix | 13 |

## Arm names and tokens

An arm is `<stem><tokens>[-<N>g]`, e.g. `steer10agecaprsv32wmstrict`, `tfcdefrag-3g`. The guest script reads the tokens
from the arm name (`run-arm*.sh` strips them to find the kernel). Bits of `vm.steer_nonmovable`: 1 steer, 2 nosteal, 4 pack,
8 reserve, 65536 (bit 16) strict pick.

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
| `nowm` | `vm.steer_reserve_wm = 0` (patch 6's watermark form off) | 11 |
| `wm[<N>]` | `vm.steer_wm_blocks = N` (bare `wm` = 32): kcompactd keeps N whole free pageblocks per zone outside the reserve | 14 |

Production form of R5 (`findings/14` §5.1): `…rsv32wmstrict` on the `steer10` kernel = bits 1 + 8 + 16, reserve 32, watermark 32.

## Scripts

Host side (`host/`), run from `experiments/quick-suite` with the `kvm` group (`sg kvm -c '…'`):

```
run-all.sh REPS SCALE           # arms in $ARMS (default "base defrag"); REP0, PORT0; one VM per (arm, rep), suite.sh in the guest
run-arm.sh ARM REP [SCALE]      # one VM on a private qcow2 overlay (/raid/ziy/vmrun), guest/suite.sh detached in the guest; env PORT, KERNEL, MAXT, SUITE_ENV
run-arm5.sh ARM REP [SCALE]     # as run-arm.sh but the guest runs $SUITE (default suite_pilot.sh) and strips pilot/rsv<N>; does NOT strip `strict`/`nowm` — pass KERNEL=
run-arm-wm.sh ARM REP [SCALE]   # as run-arm5.sh for suite_wm.sh; strips wm<N>/strict too (steer10agecaprsv32wmstrict -> linux-steer10)
summarize.py results [glob]     # markdown tables (medians per arm/phase, probes, extfrag, page_owner, per-run spread); its hugetlb column is the old metric (13)
taint_table.py results ARM..    # per-1 GiB-region taint per run and snapshot (snap/<tag>.taint.json)
age_series.py results ARM..     # the phase-A sampler series of an age/pilot arm: tainted regions, claims, high-order free buddies over time
claim_regions.py results ARM..  # non-movable claims per 1 GiB region per phase from extfrag.raw.gz, and the fresh claims that opened each region (12)
r5_table.py results ARM.. [--summary|--series|--trace]   # R5 tables: reserve, breaches, refusals, per-region whole free blocks, claim trace (11)
r5_tables.sh                    # regenerates findings/11-movable-reserve-tables.md
wm_table.py results ARM.. [--cost|--series]              # watermark tables: containment, requester and daemon cost (schedstat), sampler series (14)
wm_tables.sh                    # regenerates findings/14-reserve-watermark-tables.md
probe1g_table.py results [ARM_REGEX] [--tags ..] [--md]  # the corrected capability table: old probe, clean regions (page_owner), clean ZONE_NORMAL, content-free, three-pass probe with stop classes (13)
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
snap.sh, probe.sh               # one snapshot / one THP + hugetlb probe (probe.sh unchanged so that the old column stays comparable)
probe_1g.sh OUT TAG [N]         # the 1 GiB hugetlb probe with kprobes on the alloc_contig path, three passes (as is / after lru_add_drain_all / after a root-fs journal flush),
                                #   one row per 1 GiB candidate and attempt with the page that stopped it; probe_1g.py replays the trace (13); called by the suites at p0 and p5
blockscan.py                    # kpageflags block classifier (FREE / MOVABLE_ONLY / HAS_UNMOVABLE), --order 18 for 1 GiB
pageowner_agg.py                # page_owner dump → pages by (page type, block type), blocks/regions with non-movable, call sites
thp_probe.py                    # mmap N GiB + MADV_HUGEPAGE, fault timing, AnonHugePages
region_taint.py [--json]        # per-1 GiB-region taint on any kernel: kpageflags content view and page_owner view (migrated records excluded)
region_movable.py [--json]      # per-region census: free pages, movable content, other content, reserved; free pageblocks per region (11)
pin_probe.py [--regions=..] [--lru]   # what alloc_contig_range would refuse per region, joined with page_owner; LRU census by migration-relevant flags (11 §3.4)
storm_probe.sh [SECONDS]        # the phase-1 storm standalone with a 1 s sampler (storm_sampler.py): slab, typed free pools, steer claims — the peak, not the survivors (07 §2.1.1)
residue_probe.sh snap|churn ..  # residue study: snapshot (region_taint + gzipped page_owner dump + meminfo/slabinfo/ps) or the phase-A churn for N seconds (09)
```

Examples: `sg kvm -c 'ARMS="baseagecap steeragecap" MAXT=16200 ./host/run-all.sh 2 1'` (08);
`sg kvm -c 'KERNEL=steer10 PORT=2351 MAXT=16200 ./host/run-arm-wm.sh steer10agecaprsv32wmstrict 1'` (14);
`sg kvm -c 'SUITE_ENV=LEAK=1 PORT=2222 ./host/run-arm.sh tfc-3g leak1 1'` (06 §3.7). Smoke test of a new kernel:
`SUITE_ENV="AGE_T=180 AGE_SAMPLE=60" ./host/run-arm.sh steer4agecap smoke 0.1`.
The guest is reached with `host/id_vmkey` (gitignored; the public key is in the image's `/root/.ssh/authorized_keys`).

## Reading the results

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
* `run-arm5.sh` does not strip the `strict` / `nowm` tokens when deriving the kernel from the arm name (pass `KERNEL=`);
  `run-arm-wm.sh` strips `wm<N>` and `strict`. Until 2026-10-31 `suite_pilot.sh` did not parse `strict` / `nowm` — a "strict" run
  whose `env.txt` lacks `vm.steer_reserve_strict = 1` ran the escape form (one such run is re-filed as `results/steer9pilotcaprsv32/run1`).
* The suite snapshots the storm's survivors, not its peak; probe peaks with `storm_probe.sh` (findings/07 §2.1.1).
* `fsfreeze` in pass 3 of `probe_1g.sh` stalls the suite's background jobs for a few milliseconds; it is a diagnostic.
* Starting a guest churn twice through a hung ssh runs two loops on one tree (residue study).
