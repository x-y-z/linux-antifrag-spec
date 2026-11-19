# 19 — Scaling: the production form, the control and Rik van Riel's tree on a 64 GiB / 16 vCPU guest

Date: 2026-11-04/05. Two runs per arm and mix (§10: the second batch reproduces every term; the pilot's second run adds the watermark pass and his evacuation gate opening).

## 1. The question

The study's object is a bounded anti-fragmentation mechanism for the page allocator (`AGENTS.md`): a contract between the
allocator and the placement policy, and a proved bound on how far non-movable memory spreads — tainted regions ≤ boot +
⌈peak/r⌉ + misses + breaches, the two error terms zero under the strict rules (`10`, `15` §3, `20`). The 1 GiB region is the unit
of measurement, not the goal: it is the contiguity unit that can be counted exactly. Every number so far comes from one guest of
8 GiB with five regions in `ZONE_NORMAL`. On that guest the bound is tight by construction — boot takes one region, the capped
storm's peak takes ⌈0.45⌉ = 1 more, and there are only three regions left to be wrong about. This note asks whether the terms of
the bound and the costs of the contract behave as the model says when the zone has 61 regions instead of 5, by running the three
kernels of `14` and `16` on a guest eight times larger (64 GiB, 16 vCPUs, 64 regions):

* **the bound's terms.** `boot` is whatever the kernel allocates before the policy runs — it grows with RAM (the struct-page array
  alone is 1 GiB here) and is measured, not bounded; `⌈peak/r⌉` is a per-region quantity and must not change with N; `misses` is
  zero on our tree by the exact index (`steer4`, `12`) and on Rik's tree is the term his budgeted scan pays — `16` §6 expected
  his 64-gigablock visit budget to start binding on a large zone; `breaches` is zero under strict refusal and on his tree is his
  movable fallback. The question for each term is whether it is independent of N (then the bound is a property of the
  mechanism) or grows with it (then it is a property of the 8 GiB guest).
* **the contract's cost.** r = 32 whole free pageblocks per tainted region is 6 % of a region but, as a share of the zone, falls
  with N (`15` §8 item 7); the kcompactd watermark pass (`14`) visits tainted regions one at a time — does its CPU grow with the
  number of tainted regions (the mechanism's cost) or with the size of the zone (a scan cost the contract did not intend)? THP
  fallback and direct reclaim are the requester's side of the same question.
* **the comparison.** Rik's GigaBlocks tree is the practical basis the series replaces in two places (budgeted scan → exact
  index, movable fallback → strict reserve); Farach-Colton's density invariant, inverted, says the taint should pack into few
  regions whatever the array's size; Johannes Weiner's flurry objection is answered by a bound that does not depend on how many
  regions a flurry could reach. 64 regions is the first guest on which these three readings can be told apart from the geometry of
  a small guest.

What this note does not ask: how many 1 GiB pages the guest can hand out. The 1 GiB probe is kept as the exact instrument of
`13` (clean regions by page_owner is the headline view; the probe confirms that a clean region is usable), and `probe_1g` asks
for MemTotal/2 pages on every guest for the same reason.

## 2. Geometry of the large guest

Recorded on the `steer10` kernel with `guest/geom_big.sh` (`results/steer10agecaprsv32wmstrict-64g/rungeom/geometry.txt`, snapshot
and boot probe next to it) and on the `giga` kernel by the smoke run of the new suite (`results/gigaagecap-64g/runsmoke/`). Same
disk image as every earlier run (one overlay per run), `-m 64G -smp 16`, hugepage-backed as before (`host_record.sh`: ≈ 94 % of
the guest's RAM in THPs on the host). Kernels: `steer10` Image `c783d4d34e3c82ba…`, `steer4` `bc86c0845d1aa927…`, `giga`
`abc7f01f8a126278…` — the binary `16` ran (built Nov 3 18:08; the four later commits in `/raid/ziy/src/linux-giga` belong to the
exact-index experiment and are built as `linux-gigaidx`, not used here).

| | 8 GiB guest (`14`, `16`) | 64 GiB guest |
|---|---|---|
| MemTotal | 7 907 MB | 65 689 736 kB (64 150 MB) |
| `ZONE_DMA` | pfn 0x40000–0x100000, regions 1–3, 2.9 GiB managed | the same (regions 1–3, 756 176 pages managed) |
| `ZONE_NORMAL` | pfn 0x100000–0x240000, regions 4–8 (5 regions) | pfn 0x100000–0x1040000, regions 4–64 (**61 regions**, 15 666 247 pages = 59.8 GiB managed) |
| `ZONE_DMA32`, `ZONE_MOVABLE` | empty | empty |
| regions in all | 8 | 64 (`STEER_MAX_REGIONS` is 64: per-zone, so 61 fit) |
| `vm.min_free_kbytes` | 45 056 | 45 056 — unchanged: THP's recommended minimum dominates the sqrt rule on both sizes, so the low watermark is 8× smaller as a share of the zone |
| 1 GiB probe asks for (`MemTotal/2`) | 3 | 31 |
| THP probe size (`MemTotal/4`) | 1 GiB | 15 GiB |

**Boot taint.** Memblock's reserves are the same on every kernel: region 1 holds 13 872 reserved pages (kernel image), region 3
the CMA area (4 blocks) plus 16 384 reserved pages, and the top of `ZONE_NORMAL` holds the struct-page array — 262 009 reserved
pages fill region 64 and 62 528 more sit in region 63 (`memmap` for 16.7 M pages at 64 bytes is 1 GiB; on 8 GiB it was 128 MB
inside region 8). Where the kernel's own early allocations land differs between the trees, as it did on 8 GiB (`16` §2):

| kernel | label view at boot (`ZONE_NORMAL`) | page_owner view | census (kpageflags) |
|---|---|---|---|
| `steer10` | `nm_blocks` 158 / 512 / 511 / 512 in regions 61 / 62 / 63 / 64 (1 693 blocks; `region_free_blocks` `359t[423] 0T[215] 0T[148] 0T[0]`); DMA `37 0 48` as on 8 GiB | regions 61 (45 407 pages, 153 blocks: Unmovable 134, Reclaimable 19), 62 (151 782, 512), 63 (122 550, 388); region 64 has **no** page_owner record — its 512 blocks are memblock reserves — so the label view says 4 tainted Normal regions, page_owner 3 | regions 61–63 `other` 45 785 / 152 507 / 122 704 pages; regions 63–64 `reserved` 62 528 / 261 998; region 4 holds 74 content blocks (21 452 `other` pages) that neither label nor page_owner call non-movable |
| `giga` | his `nonmovable_blocks` 512 / 512 / 32 in gigablocks 0 / 1 / 2 = regions 4 / 5 / 6 (1 056 blocks = pagetypeinfo's 1 034 Unmovable + 22 Reclaimable blocks); gigablocks 3–60 and the two memblock regions 0 | regions 4 (163 118 pages, 512 blocks), 5 (159 029, 512), 6 (9 941 pages, 29 blocks) | regions 4–6 `other` 161 281 / 160 813 / 31 507 pages |

So the steering kernels put the boot allocations at the top of the zone (free lists are filled in pfn order at boot and
allocation takes the head, i.e. the highest pfns; `16` §2 said the same for region 8), his tree at the bottom (his target
gigablock is the lowest one). Both trees now carry ≈ 1.3 GiB of boot-time non-movable content (320 k pages by page_owner on
`steer10`, 332 k on `giga`) against ≈ 0.6 GiB on 8 GiB — the struct-page array and the kernel's per-CPU and per-node tables
grow with RAM and CPUs. In regions: boot taints 3 of 61 Normal regions by page_owner on either tree (4 of 61 in our label view,
which counts the memblock region; `16`'s rule that the label views are not comparable at boot and page_owner is the headline view
holds here as well). On 8 GiB it was 1 of 5 (`steer10`: region 8 with 232 blocks; `giga`: gigablock 0 = region 4 with 146).

**Bookkeeping at 64 regions.** `/sys/kernel/debug/steer` lists all 61 Normal regions (`nm_blocks`, `region_free_blocks`,
`index_check ok … bad_slots 0` in both zones); his `extfrag/gigablocks` lists all 64 gigablocks (3 DMA + 61 Normal, zone-relative
numbering as before) and `gigablock_contig` all blocks. The suite's own readers assumed eight regions in several places
(`host/wm_table.py` "of 8", `host/giga_table.py` `NREG = 8` and a fixed `ZONE_FIRST`, `host/r5_table.py`, `host/claim_regions.py`'s
boot-region fallback); none of them is edited (other sessions' guests run their suites) — the tables of this note come from a new
region-count-agnostic reader, `host/scale_table.py`, which takes the geometry from the snapshot's `.geom.txt` (new in
`suite_big.sh`: `guest/zone_geom.py` writes zoneinfo's spans as regions per zone) and falls back to `env.txt`'s `geom` lines.
`probe1g_table.py` already took the region count from `blocks1g.json` and works unchanged (its per-region stop lists are
unwieldy at 64 regions; `scale_table.py --probe` summarises them). Guest-side cost of the page_owner census at 64 GiB: the
page_owner text is 155.7 MB at boot (read in 2.2 s), `region_taint.py` 9.0 s, `region_movable.py` 6.1 s, `blockscan.py` 2.6 s,
`pageowner_agg.py` 4.0 s — at boot, with the guest idle; during an anon round of 32 GiB the page_owner text runs to tens of
millions of records, which is why the aging sampler of the large suite reads kpageflags only (§3). The boot 1 GiB probe gets
31 of 31 on both kernels in all three passes.

## 3. The mix at 64 GiB

`guest/suite_big.sh` is `suite_giga.sh` (gigablock capture and the three-pass 1 GiB probe on every kernel) plus the `suite_wm.sh`
fixes of Nov 3 (phase 2 without `stress-ng --exec`, `nowm` token, `vm.steer_reserve_wm` / `vm.steer_r4` and the script hash in
`env.txt`), generated by a script so that nothing else differs; the header of the file records the same list. What was already a
share of RAM scales by itself: the anon rounds (25–50 % of RAM aged, 40–70 % pilot, every other round `MADV_HUGEPAGE`), the
page-cache file (1/4 of RAM = 16 GiB aged, 3/8 = 24 GiB pilot; `drop_caches` every 4th pass), the THP probe (1/4 of RAM) and the
1 GiB probe (`MemTotal/2` pages). What was fixed in absolute terms, and what was done with it:

| item | 8 GiB | 64 GiB | why |
|---|---|---|---|
| file-tree slab churn (phase A) | 40 directories × 500 files per cycle (20 k files) | `TREE_DIRS = 40 × MemTotal / 8 GiB` = 313 directories (156 k files per cycle) | keeps the slab residue per GiB of the 8 GiB mix (`09`: the residue is what pins blocks after the churn) |
| anon stressor workers (phase A) | 4 | `nproc / 2` = 8 | keeps the churn rate per vCPU; with 4 workers on 16 vCPUs the rounds would be 2× slower in wall time |
| phase-1 storm memcg cap (`cap` token) | 512 MB | **512 MB, unchanged** | the storm's peak of ≈ 0.45 region is a per-region quantity and the region is still 1 GiB; "boot + 1" stays the target. The storm's own counts (200 × 1 000 files, 4 × 50 k dentries) fit the cap as before |
| phase-4 memcg (page-cache churn under pressure) | 70 % of RAM capped at 3 GiB → 3 GiB | 3 GiB, unchanged | phase 4 follows the churn and never moved the region set on 8 GiB (`14` §8.3); it is a fixed-size pressure test, not a share of RAM |
| churn headroom | peak ≈ 50 % anon + 25 % file = 75 % of RAM | the same shares, 75 % of 64 GiB | 25 % headroom kept; the memory-full form is the pilot arm |
| work directory `/var/tmp/fragwork` | on the 16 GiB root image | a fresh ext4 on a second virtio disk (`/dev/vdb`, 3 × RAM sparse qcow2, `run-arm-big.sh`) | the page-cache file alone no longer fits the root image; pass 3 of the 1 GiB probe (`probe_1g_big.sh`) freezes and thaws this filesystem as well as `/` |
| aging sampler (every 15 min) | `region_taint.py` + `region_movable.py` (page_owner + kpageflags) | `region_census_big.py`: one kpageflags pass (content blocks, free / movable / other / reserved pages per region) | page_owner is read in the snapshots only (§2); the per-region content view is the same quantity the old `content` column gave |
| snapshots | `snap.sh` | `snap.sh` + `.movable.json`, `.content.json`, `.geom.txt` | the per-region tables need the geometry next to the data |
| guest | 8 GiB, 8 vCPUs, `qemu-img/run.sh` | 64 GiB, 16 vCPUs, qemu invoked directly by `host/run-arm-big.sh` (`-smp 16 -m 64G`, two virtio-blk drives, same kernel command line, `page_owner=on`, `transparent_hugepage=madvise`) | `run.sh` has no knob for a second disk |
| aging time, sample period, phase durations | 10 800 s, 900 s, `dur()` | unchanged | the comparison is per 3 h of churn |

Arm names carry a `-64g` suffix (`steer10agecaprsv32wmstrict-64g`, `steer4agecap-64g`, `gigaagecap-64g`; pilots
`steer10pilotcaprsv32wmstrict-64g`, `steer4pilotcap-64g`, `gigapilotcap-64g`); `run-arm-big.sh` strips the suffix and the tokens
to find the kernel. Sysctls as in `14` §5.1: `vm.steer_nonmovable 65545`, `vm.steer_reserve 32`, `vm.steer_wm_blocks 32` on
`steer10` (strict), nothing on `steer4` and `giga`. The batch rule of the host (`host/big_batch.sh`): a 64 GiB / 16 vCPU guest
counts two small-guest equivalents, the three guests of a batch start within a minute of each other and only when the host has
room for them (running + 6 ≤ 8 equivalents, re-checked every 10 min), never more than three large guests at once; cost figures are
compared only within a batch. A 12-minute smoke run of the suite at `SCALE 0.1` (`gigaagecap-64g/runsmoke`, 5-minute aging) went
through every phase and probe without an error and is the giga geometry record of §2; its numbers are not used below.
## 4. Production mix at 64 GiB: the bound's terms

One batch of three large guests (`big-aged`, started 15:31 UTC on Nov 4 after a nine-hour wait for host capacity, all three
`DONE` at 18:51–18:53; 3 h of churn then phases 1–6; the second batch is §10). Full tables: `19-scaling-64g-tables.md`; the
8 GiB references there are the runs of `14` and `16` re-read by the same reader. Regions are counted over the whole guest (N = 64)
and for `ZONE_NORMAL` (61); "label" is our `nm_blocks` or his `nonmovable_blocks`, "page_owner" the allocated non-movable pages.

| | `steer10` production form (strict r = 32, wm 32) | `steer4` control (patches 1–4) | `giga` (Rik's tree) |
|---|---|---|---|
| tainted regions, label / page_owner: boot → after churn → end | 6 / 4 → 6 / 4 → **6 / 4** | 6 / 4 → 6 / 4 → **36 / 34** | 3 / 4 → 18 / 19 → **18 / 19** |
| … of which `ZONE_NORMAL` (61 regions) | 4 / 3 throughout (61–64; 64 is the memblock region) | 4 / 3 → 4 / 3 → 34 / 33 | 3 / 3 → 18 / 18 → 18 / 18 |
| clean Normal regions by page_owner at the end (headline) | **58 of 61** | 28 of 61 | 43 of 61 |
| regions opened beyond boot: in the churn / in the run | 0 / 0 | 0 / **30** (all in phase 1, 28 of them within 2 s) | **15** / 15 (all at uptime 70–72 s, the first anon round) |
| `claim_fresh` (forced) at end; `walk_miss` | 2 (2) — the two boot claims; 0 | 32 (2): 30 unforced; **51** | — (his: 119 `partial_scan`, 0 `scan_limit`, 0 `full_scan` in the churn) |
| breaches: `mov_breach` ; soft fallbacks ; breach proxy at end | 0 ; 0 ; 0 pages | — ; — ; 0 | his LRU adds into non-movable blocks 3.40 M pages in the run; proxy 2 pages |
| strict refusals (`mov_refused_strict`) ; deferrals | 536 k ; 9.14 M | — | — |
| blocks of non-movable content in the opened regions, end | — | 102 blocks over 30 regions (2–10 each) | 58 blocks over 15 regions (1–9 each) |
| 1 GiB probe at the end, as is / drain / flush ; after compaction (of 31) | 31 / 31 / 31 ; 31 | 22 / 22 / 28 ; 28 | 31 / 31 / 31 ; 31 |
| same at 8 GiB (`14`, `16`; of 8 regions, Normal 5) | 3 / 2 → 3 / 2 → 4 / 3; +1 region (the storm); clean Normal 3 of 5 | 3 / 2 → 5–7 / 4–6 → 5–7 / 4–6; +2 to +4 in the churn, fresh claims all forced, `walk_miss` 0; clean Normal 0–2 | 1 / 2 → 4–5 / 5–6; +5 to +6 in the first seconds; clean Normal 1 |

**The bound holds on all three, and its terms moved as the model says a mechanism's terms should — except one.** tainted ≤ boot +
⌈peak/r⌉ + misses + breaches:

* `boot` is 4 label / 3 page_owner regions of 61 on the steering kernels and 3 of 61 on his (§2). It grew with RAM in absolute
  terms and shrank as a share (1 of 5 → 3–4 of 61). It is measured, not bounded, and it is now the whole of the production form's
  taint.
* `⌈peak/r⌉` = 1 on both guests (the storm's peak is ≈ 0.45 region, r = 32 blocks is per region). On 8 GiB the storm spent that
  one region (region 7 opened in phase 1 on every strict run). On 64 GiB it did not: region 61 — the boot region that is not
  full — had 200 whole free blocks after the churn and the storm's 128 blocks of page_owner content went into blocks region 61
  already held (its label count stayed at 446 through phase 1). The term is an upper bound and was paid 0 here, 1 there; it did
  not grow with N.
* `misses` is the term that scaled, and on the **control**, not on his tree. The control opened 30 regions in two seconds of the
  phase-1 storm with 399 whole free blocks standing in region 61, and its counters say why: `walk_miss` went 0 → 51 in that phase
  while the exact index was right every time (`index_check ok` in both zones). Patch 4's index knows that region r has a free
  buddy of the order asked for; finding it on the free list is a walk from both ends capped at `vm.steer_scan` = 4096 entries,
  and a miss falls back to the list head, which is a fresh claim counted as *unforced* (`12` §3 — on 8 GiB there were none).
  At 64 GiB the free lists are eight times longer (the order-10 Movable list alone has 14 k entries at boot), the mean walk was
  383 entries per pick (280 930 steps / 734 picks) against 87 on the production form (58 260 / 673), and 51 of the roughly 60
  picks of phase 1 hit the cap. This is the sampled-oracle miss of `10` §2 / `ModelGaps.Sampled`, as a kernel counter, with a
  cause that is a property of the guest's size: an absolute scan budget over lists whose length grows with the zone. The
  production form ran the same storm on the same geometry with **0** misses: with the R5 reserve on (bit 3) the movable side
  does not split the tainted regions' whole free blocks below r and defers to other buddies (9.14 M `mov_deferred`), and the
  non-movable pick found a region-61 buddy within 87 steps on average — the reserve keeps what the walk is looking for where the
  walk looks. (Whether that is because the deferred buddies end up at the list ends or because the reserve keeps them at
  pageblock order is not settled by these counters; a `walk_steps` histogram would settle it, §11.) Either way: the control's
  bound is 4 + 0 + 30 (≤ 51) + 0 = 34 Normal regions, which is what it has; the production form's is 4 + 0 + 0 + 0 = 4, which is
  what it has. The refinement form of `20` (tainted ≤ boot + ⌈peak/r⌉ + 2·unforced + `fresh_reserve_miss` + viol) gives 65 for
  the control and 5 for the production form: both hold, the former loosely.
* `breaches` is 0 on the production form (strict refusal: 536 k refusals, no `mov_breach`, no soft fallback, 0 Movable-gfp
  pages in non-movable blocks at the end) and is his movable fallback on the giga tree: 3.40 M LRU pages added into non-movable
  blocks over the run (12 M on 8 GiB, where memory was tight), 2 pages left in them at the end.

What this says about Johannes Weiner's objection — "a flurry of short-lived unmovable allocations might explode the unmovable
blocks": the control shows the flurry at scale (30 regions in 2 s, 102 blocks of content), the production form on the same
flurry opens nothing, and the difference is the reserve rule, not the index. The bound names the term (`misses`) and the strict
rules make it zero; a larger zone made the term visible, as the model said a larger zone would do to a sampled oracle.

*Addendum 2026-11-19 (`28` §4.2, `27` §10.1).* The production form's 0 misses were three runs' luck, not the reserve rule's doing.
Its fourth 64 GiB run on this mix (`steer10agecaprsv32wmstrict-64g/run4`, batch A28) missed 13 times and opened 11 regions in the
storm: the first anon round had taken region 61's typed whole free blocks down to the reserve (448 → 310 typed blocks in the first
15 min; the pass ran 337 times), so the storm's 37 whole-block picks had to find region 61's Movable-labelled buddies on the
14.6 k-entry list — 2 825 steps per pick, 13 at the cap — and `steer10` (patches 1–10) takes the list head on a miss. The bound
holds, 4 + 0 + 13 ≥ 15, with the `misses` term paid. The exact index removes the choice error, not the find error; the find error is
the capped walk's at this zone size, on the first form as on the control. What sets the term to zero by construction is patch 12
(R4 on the non-movable side: a miss is refused, not taken blind), which is in production form v2's kernel and not in `steer10`; v2's
two runs in the same batches kept 0 picks in the storm because the accounting's kswapd left region 61's typed free space intact.
"The difference is the reserve rule, not the index" above should read: the difference is the reserve rule *and* R4 on the
non-movable side; the reserve rule alone leaves the miss term to the storm's demand.

**The headline at 64 GiB.** Clean Normal regions by page_owner at the end: 58 of 61 for the production form, 43 for Rik's
tree, 28 for the control. The 1 GiB probe asks for 31 pages and gets 31 on the production form and on his tree in every pass;
the control gets 22 as is and 28 after the journal flush or the end-of-run compaction. At 8 GiB the probe discriminated the
kernels (3 of 5 vs 0–1 vs 0–1); here it saturates for two of them because N = 31 is below their clean-region counts — the
clean-region count is the measurement, the probe only confirms that the regions it counts are usable.

## 5. The contract's cost at 64 GiB

Cost figures within the batch only. Churn = the 10 828–10 839 s of phase A; the guest has 16 vCPUs.

| | `steer10` production form | `steer4` control | `giga` | `steer10` at 8 GiB (2 runs) | control / `giga` at 8 GiB |
|---|---|---|---|---|---|
| THP faults in the churn: fallbacks / allocations | 5.9 k / 22.6 M = **0.026 %** | 0 / 22.8 M | 0 / 22.7 M | 2.5–2.9 k / 4.8–4.9 M = 0.052–0.059 % | 0.052–0.061 % / 0.048–0.049 % |
| direct reclaim in the churn: `pgsteal_direct` / `pgscan_direct` | **2.96 M / 3.21 M** | 0 / 0.04 M | 0 / 0.01 M | 1.13–1.27 M / 1.14–1.29 M | 1.29–1.66 M / 1.33–1.96 M |
| kswapd reclaim in the churn (`pgsteal_kswapd`) | 0 | 0.42 M | 0.19 M | 3.9–4.7 M | 16–20 M / 18–20 M |
| `allocstall_movable`, run | 12 728 | 170 | 135 | 4 835–5 571 | 6.4–8.6 k |
| direct compaction in the churn: stalls / success / fail | 33.0 k / 0.8 k / **32.2 k** | 7.8 k / 7.0 k / 0.8 k | 7.0 k / 6.3 k / 0.7 k | 22.6–24.6 k / 17–18 k / 5.4–6.3 k | 46 k / 35 k / 11 k ; 59–62 k / 45 k / 14–16 k |
| memcg OOM kills, run (all in phase 4's `fragcg`) | 17 (run2: 1) | 1 (run2: 10) | 1 (run2: 10) | 10–11 | — / 1–17 |
| kcompactd CPU in the churn ; share of the guest | **23.1 s ; 0.013 % of 16 vCPUs** | 14.9 s ; 0.009 % | 23.7 s ; 0.014 % | 189–191 s ; 0.22 % of 8 vCPUs | — / 1.2 s |
| watermark passes (`wm_runs`) ; wakeups ; blocks compacted | **0** ; 5 128 ; 0 | — | — | thousands of passes (the whole 189 s) | — |
| `compact_daemon_wake` in the churn | 0 | 4 | 6 | 80–99 | 377–407 / 514–607 |
| kswapd CPU, churn | 0.0 s | 0.3 s | 0.3 s | 0.5–0.7 s | — / 2.2–2.4 s |
| pages migrated, run | 5.23 M | 3.85 M | 4.33 M | 51 M | 2.5–2.7 M / 3.5 M |
| THP probe p99 fault latency at the end | 69 µs | 64 µs | 61 µs | 73–88 µs | 124–128 / 71–76 µs |
| reserve: nominal tainted × r, share of `ZONE_NORMAL` blocks ; held (Σ min(whole free, r)) | 4 × 32 = 128 blocks = **0.41 %** of 31 232 ; held 33 (regions 62–64 have no whole free block, `T` since boot) | — | — | 32–64 blocks = 1.4–3.0 % of 2 560 ; held 32 | — |
| `ZONE_DMA` reserve | 2 × 32 = 64 of 1 536 blocks (4.2 %), held 64 | — | — | the same | — |

**What scaled as `15` §8 item 7 expected.** The reserve's share of the zone fell with N (3 % → 0.4 % of `ZONE_NORMAL`; in blocks it
is still r per tainted region, and three of the four tainted regions cannot hold one because boot filled them). The THP cost
fell with it, though not in proportion: 0.026 % of faults fall back against 0.052–0.059 % on 8 GiB — the refusals per THP fault
halved (536 k refusals over 22.6 M faults vs 215–218 k over 4.9 M), not fell sevenfold, because what a THP fault meets is not
the reserve's share of the zone but how often the block at the head of its list is one the rule protects. The THP probe's p99
at the end is 69 µs against the control's 64 µs (73–88 vs 124–128 µs on 8 GiB, where the control was *slower* because its
regions were a mess).

**What did not scale the way the item put it: kcompactd.** `15` asked whether the daemon's cost grows with the number of tainted
regions or with the zone. At 64 GiB it is neither: the watermark pass **never ran** (`wm_runs` 0 after 5 128 wakeups), because
the watermark is `vm.steer_wm_blocks` = 32 whole free blocks outside the tainted regions' reserve, an absolute count, and the
zone never had fewer than ≈ 13 GiB free (28 k whole free blocks `avail` at the snapshots). On 8 GiB the same 32 blocks were 64 MB
of a zone that was regularly down to its last few hundred MB, so the pass ran continuously and cost 189–191 s per 3 h — the
whole of the daemon cost `14` reported. The 23.1 s the daemon used here is proactive compaction (`compaction_proactiveness` 20;
`compact_daemon_wake` 0), and the control and his tree paid 14.9 and 23.7 s for the same thing. So the daemon side of the
contract costs nothing until the zone is near the watermark; its cost is a function of how often the zone is there, which on
8 GiB with 25 % headroom was always and on 64 GiB with the same 25 % headroom (16 GiB) was never. The pilot mix (§8) is where the
large guest is pushed to the watermark.

**What is new at scale: the strict refusal's direct reclaim.** The production form reclaimed 2.96 M pages directly during the
churn with 13–43 GiB free and kswapd idle (0 pages), 12.7 k `allocstall_movable`, 32.2 k failed direct compactions and 17
memcg OOM kills in phase 4 — the control and his tree had none of this (0 / 0.01 M direct, 170 / 135 stalls, 1 kill). On 8 GiB
the control reclaimed as much as the strict form (memory was tight for everyone), so `14` could write "direct reclaim at the
control's"; the large guest separates the two and attributes the reclaim to the refusal: the strict pick returns `-ENOMEM` (536 k
times), the request fails the fast path, and the slow path reclaims and compacts directly — without waking kswapd, which never ran a
balance pass in the whole run (`pageoutrun` 0; the control's ran 9 567 in the pilot) because the zone is above its watermarks and
only the block the rule wanted was protected. It is reclaim of file pages that need not have been reclaimed. In pages it is 0.011 % of the churn's 25.9 G page allocations, in CPU it does not show in the daemons;
but it is the requester paying for the reserve, and it should be a redirect to an unprotected block, not a slow-path round. That is
a kernel-side item (§11), and the memcg kills — a 3 GiB cgroup whose anon working set is 90 % of its limit meets a refusal and
cannot reclaim inside the cgroup — looked like its sharpest form (10–11 on 8 GiB, 17 here, against 1 for the others). The
second batch withdrew that reading (§10): 1 kill on the production form against 10 on each of the others, so the kills are
phase 4's cgroup at its limit on whichever arm, not the refusal's; the reclaim and the stalls remain the refusal's.

## 6. Rik's tree at 64 GiB

* **The visit budget never binds** — and cannot on this guest. `GIGABLOCK_CLAIM_GIGABLOCK_LIMIT` is 64 visits per claim and
  `GIGABLOCK_BACKGROUND_GIGABLOCKS` 64 per evacuation cycle; `ZONE_NORMAL` has 61 gigablocks, and his loop is bounded by the
  zone's gigablock count as well, so the limit is unreachable (there is no counter for it; it would need a zone of more than
  65 GiB). `16` §6 expected the visit budget to start binding on a larger zone; the guest would have to be larger still. What his
  claim *does* pay at 64 GiB is the same budget as on 8 GiB: `gigablock_claim_partial_scan` 119 in the churn (8 GiB: 73–97), all
  of them in the first seconds of the first anon round, and 0 `scan_limit`. (Correction to `16`, which called `partial_scan` "the
  256-block budget": in the source `partial_scan` fires when the 4-walk budget `GIGABLOCK_CLAIM_PAGE_SCAN_LIMIT` is exhausted —
  four Movable blocks page-walked per claim; the 256-block budget is `GIGABLOCK_CLAIM_BLOCK_SCAN_LIMIT`, whose counter is
  `scan_limit`, and it was never hit here.)
* **The misses term on his tree is a function of the load's first seconds, not of N.** 15 regions were opened at uptime 70–72 s —
  the moment the first 16 GiB anon round started and the kernel's page tables, slab and per-CPU structures for 8 workers were
  allocated faster than his 4-walk scan could place them — and not one more region in the remaining 3 h: the opened regions
  carried 1–9 blocks each (58 blocks in all, 0.11 region of content) and he filled them "tainted first" afterwards (claims from
  tainted gigablocks 408 free + 11 used blocks, from mixed 172; target tried 221, served 150). On 8 GiB the same happened in the
  first seconds and opened 4–5 of the 7 available regions; on 64 GiB 15 of 58. In share of the zone his taint went from 5–6 of 8
  to 18 of 61; in regions it grew with the size of the flurry, which grows with the vCPUs and the anon round.
* **Evacuation never ran.** `gigablock_evac_request` 0, `evac_scanned` 0; the gate counter `gigablock_evac_gate_wmark` 60 says the
  background worker found the zone above its free-memory gate every time it looked. On 8 GiB it ran 24–93 times per run and
  recovered blocks, never regions (`16` §4); here there was nothing for it to do by its own rule, and the 15 opened regions stayed
  open. His tree's taint at 64 GiB is therefore the first-seconds flurry, undone by nothing.
* **His costs vanished with the headroom, as ours did.** kswapd reclaim 0.19 M pages (18–20 M on 8 GiB: the "4× kswapd" of `16`
  was the tight guest), THP fallback 0, direct reclaim 0, kcompactd 23.7 s — the same proactive compaction as everyone's.
  `free_nonmovable` in `ZONE_NORMAL` ended at 230 735 pages (≈ 450 blocks' worth of free space inside his non-movable gigablocks)
  against 135–156 k on 8 GiB.

## 7. What scaled and what did not

| quantity | 8 GiB (5 Normal regions) | 64 GiB (61 Normal regions) | reading |
|---|---|---|---|
| `boot` term | 1 region of 5 (region 8, 232 blocks; his: region 4, 146) | 4 label / 3 page_owner of 61 on ours (61–64, 1 693 blocks, the top of the zone), 3 of 61 on his (4–6, 1 056 blocks, the bottom) | grows with RAM (struct pages, per-CPU and per-node tables), shrinks as a share; measured, not bounded; where it lands is the tree's placement rule |
| `⌈peak/r⌉` term | 1, paid (region 7 opens in the storm) | 1, not paid (the storm fits region 61's free blocks) | per-region, independent of N, as the model says |
| `misses` term, our trees | 0 on both (`walk_miss` 0; the control's fresh claims all forced) | **control 49–51 misses → 30 unforced opens in the storm's first 3–4 s, both runs; production form 0 in both** | the control's bounded free-list walk (`vm.steer_scan` 4096, absolute) fails on lists eight times longer; the reserve rule keeps the production form's walk short — the term is a property of the guest's size on the control and zero on the production form |
| `misses` term, his tree | 4–5 regions opened in the first seconds (`partial_scan` 73–97) | 15–16 regions in the first 2–3 s of load (`partial_scan` 115–119); visit budget never binds (61 < 64), block budget never hit | the 4-walk budget misses once per claim of the first flurry, and the flurry is bigger (16 vCPUs, 16 GiB round); not a function of N as such |
| `breaches` term | 0 on strict; his 12–17 M LRU adds | 0 on strict (372–536 k refusals); his 2.9–3.4 M LRU adds | zero by enforcement on strict; his term shrank with the pressure |
| tainted at the end, Normal: production / control / his | 3 / 4–6 / 4–5 of 5 | 3 (page_owner) / 33 / 14–18 of 61, both runs | the production form's taint is boot and nothing else at both sizes |
| clean Normal regions by page_owner (headline) | 3 / 0–2 / 1 of 5 | 58 / 28 / 43–48 of 61 | |
| reserve as share of `ZONE_NORMAL` blocks | 1.4–3.0 % (32–64 of 2 560) | 0.41 % nominal (128 of 31 232), 33 held | falls with N as expected; three boot regions have nothing to hold |
| THP fallback share, production form | 0.052–0.059 % (control 0.05–0.06 %) | 0.008–0.026 % (control 0) | halved, not ÷7: it follows refusals per fault, not the reserve's share |
| direct reclaim, production form vs control | 1.1–1.3 M vs 1.3–1.7 M pages (not attributable) | **2.9–3.0 M vs 0–0.01 M**, both runs (attributable: the refusal's slow path) | the refusal's requester cost, visible only when the control has none |
| kcompactd, production form | 189–191 s per 3 h, 0.22 % of 8 vCPUs, watermark passes continuous | 22.9–23.1 s, 0.013 % of 16 vCPUs, **0 watermark passes** in both runs (control 14.9–22.7 s, his 23.7–28.5 s: proactive compaction) | the daemon costs nothing while the zone is above an absolute watermark of 32 blocks; grows with neither tainted regions nor zone size — with time spent at the watermark |
| 1 GiB probe at the end (of MemTotal/2) | 3 / 0–2 / 0–1 of 3 | 31 / 19–28 / 31 of 31 | saturates below the clean-region count; the count is the measurement |
| his evacuation | 24–93 requests per run, recovers blocks | 0 (gate closed: `evac_gate_wmark` 60) | gated on pressure the large guest never had |
| his kswapd reclaim (`16`'s "4×") | 18–20 M pages | 0–0.19 M | the tight guest's number |
| pilot (memory-full), tainted Normal at the end: production / control / his | 2 / 4–5 / 5 of 5 | 5 / 45–46 / 31–35 of 61 (clean 57 / 17–19 / 27–30) | boot + 1 for the production form at both sizes; the control pays forced claims *and* walk misses; his flurry is 36 regions in 18 s |
| pilot, THP fallback: production vs control | 1.9–2.6 % vs 1.6–2.0 % | **3.4–3.8 % vs 0.44–0.51 %** | the refusal's slow path (direct reclaim 231–278 M pages, 1.02–1.14 M failed direct compactions, kswapd never woken) — the cost that scaled badly |
| pilot, his evacuation | 97–122 requests | 0 in run1 (gate: wmark 187, share 3, epoch 2); 2 requests, 14.5 k pages in run2 | his worker runs for seconds at full memory and does not change the end state (§10) |

Three things carry over from 8 GiB unchanged in kind: the production form's taint is its boot set; its THP cost is a refusal
cost at the requester, now with the direct-reclaim side visible; his tree's taint is set in the first seconds and his
evacuation does not take it back. Two things are new: the control's free-list walk is the sampled oracle the model warned
about, and it misses on a large guest; and the daemon side of the contract is idle on a large guest with 25 % headroom. One
thing could not be tested here: whether his visit budget binds — it needs a zone of more than 64 gigablocks. And one thing
scaled the wrong way: the strict refusal's requester cost at full memory (§8), which 8 GiB hid inside everyone's reclaim.

## 8. Memory-full pilot at 64 GiB

Batch `big-pilot` (18:54–19:42 UTC, the three guests within 40 s of each other): 1 500 s of the pilot churn (anon rounds of 40–70 %
of RAM, page-cache file 3/8 of RAM = 24 GiB, 150 s samples), then phases 1–6. The mix is memory-full at both sizes (MemFree
fell to 1.65 GB on the production form and 2.2 GB on the control between samples). 8 GiB references: `14` §6 / `16` §5.

| | `steer10` production form | `steer4` control | `giga` | 8 GiB: production / control / `giga` (2 runs each) |
|---|---|---|---|---|
| tainted regions, label / page_owner: boot → churn → end | 6 / 4 → 7 / 5 → **7 / 5** | 6 / 4 → 17 / 26 → **42 / 43** | 3 / 4 → 31 / 32 → **31 / 32** | 3 / 2 → 4 / 3 ; 3 / 2 → 5–6 / 6–7 ; 1 / 2 → 6–7 / 7–8 (of 8) |
| `ZONE_NORMAL` label / page_owner at the end (of 61) | 5 / 4 (60–64) | 46 / 42 | 31 / 31 | 2 / 2 ; 4–5 / 4–5 ; 5 / 5 (of 5) |
| clean Normal regions by page_owner (headline) | **57 of 61** | 19 of 61 | 30 of 61 | 3 / 0 / 0 of 5 |
| regions opened beyond boot: churn / run; when | 1 / 1: region 60 at +79 s, forced (`claim_fresh` 3, all forced) | 33 / 46; 48 regions first claimed between +458 s and +1 602 s in clusters of 4–9 within a second; `claim_fresh` 88 (46 forced, 42 unforced), `walk_miss` 59 | 36 / 36: 36 regions at +67 to +85 s (the first anon round), 2 more at +458 / +524 s; `partial_scan` 313, `scan_limit` 0 | 1 / 1 (region 7) ; 4 / 4, 64–77 fresh claims all forced ; 7 / 7 incl. the DMA regions |
| strict refusals ; breaches | 16.67 M ; 0 (`mov_breach` 0, proxy 0) | — | his LRU adds into non-movable blocks 4.55 M pages; proxy 11 | 132–138 k ; 0 — ; — — ; 15–17 M |
| his evacuation: requests ; gate open / wmark / share / epoch | — | — | **0** ; 0 / 187 / 3 / 2 | — ; — ; 97–122 requests, 43–59 k pages migrated |
| 1 GiB probe at the end, as is / drain / flush ; after compaction (of 31) | 31 / 31 / 31 ; 31 | 14 / 14 / 19 ; 19 | 11 / 11 / 29 ; 29 | 1–3 / 3 ; 1 / 3 ; 0 / 3 |
| THP faults in the churn: fallbacks / allocations | 104.6 k / 3.00 M = **3.37 %** | 16.7 k / 3.24 M = 0.51 % | 28.1 k / 3.27 M = 0.85 % | 1.9–2.6 % / 1.6–2.0 % / 2.4–2.6 % |
| reclaim in the churn: direct / kswapd (pages) ; `pageoutrun` | **278 M / 0 ; 0** | 26.8 M / 388 M ; 9 567 | 41.4 M / 338 M ; 15 061 | 51–59 M / 260–299 M ; 4.5–5.5 M / 112–140 M ; 23–25 M / 319–338 M |
| `allocstall_movable`, run | **854 549** | 56 465 | 86 050 | 241–278 k / 31–34 k / 78 k |
| direct compaction in the churn: stalls / success / fail | **1 144.6 k / 4.1 k / 1 140.5 k** | 216.9 k / 108.6 k / 108.4 k | 289.5 k / 128.7 k / 160.8 k | 142–176 k / 41–48 k / 101–127 k ; 66–67 / 31 / 35–36 k ; 129–131 / 50–51 / 78–82 k |
| kswapd / kcompactd CPU s in the churn ; kcompactd share | 0.0 / 50.2 ; 0.21 % of 16 vCPUs | 50.8 / 13.1 ; 0.05 % | 49.7 / 18.4 ; 0.08 % | 52–79 / 40–53 ; 0.33–0.44 % of 8 vCPUs ; — ; 81–83 / 18–20 |
| watermark passes ; wakeups ; min `avail` seen | **0** ; 77 749 ; 86 whole free blocks | — | — | passes continuous |
| `compact_daemon_wake` in the churn | 0 | 1 132 | 6 343 | 7.5–8.6 k / 9.9–14 k / 42–52 k |
| churn work: compiles / cache passes / tree cycles / anon rounds | 22 745 / 325 / 83 / 31 | 23 519 / 370 / 83 / 31 | 23 050 / 365 / 78 / 31 | 14–17 k / 1.7–2.2 k / 247–447 / 33 ; 7.7–8.6 k ; 18 k |
| reserve: nominal, share of Normal blocks ; held | 5 × 32 = 160 = 0.51 % ; 65 (regions 60, 61 hold 32 each; 62–64 `T`) | — | — | 2 × 32 = 2.5 % ; 32 |
| memcg OOM kills (phase 4) ; THP probe p99 at the end | 1 ; 63 µs | 1 ; 67 µs | 1 ; 61 µs | 10–15 ; 96–179 µs / 1 ; 196–382 / 13–15 ; 125 |

**Containment at full memory scales as on 8 GiB.** The production form pays the ⌈peak/r⌉ region this time — region 60 opens at
+79 s, when the first 70 % anon round takes region 61's last whole free block (its index goes `0T` in sample 1) and the third
forced claim of the run lands next to it — and then nothing for 25 minutes of memory-full churn and 5 phases: 5 label / 4
page_owner Normal regions of 61 tainted, 57 clean, 16.67 M refusals, 0 breaches. The bound: 4 + 1 + 0 + 0 = 5. On 8 GiB it was
2 + 1 + 0 + 0 = 3 of 5 (region 7); same terms, same values, one more region in the boot set.

**The control shows both of its terms.** 46 of 88 fresh claims were forced — the pilot's non-movable demand (8 workers' page
tables, slab, the file tree's 156 k inodes) outgrows the tainted regions' free blocks and the index can only say so, as on 8 GiB
where all 64–77 claims were forced — and 42 were unforced, the walk misses of §4 (`walk_miss` 59), now spread over the whole
churn (clusters at +458, +521, +760, +834, +937, +1 105, +1 285, +1 602 s: each anon round's start) rather than one storm. 46 Normal
regions tainted by label, 19 clean.

**Rik's tree opens its regions in the first 18 s and his worker never comes.** 36 regions were first claimed between +67 and
+85 s — the first 40 % round's flurry on 16 vCPUs — with 313 `partial_scan` budget exhaustions over the run and no `scan_limit`;
two more regions at +458 and +524 s. His background evacuation, which on 8 GiB ran 97–122 times per pilot and migrated 43–59 k
pages, ran **0** times: the gate counters say it was refused by the free-memory watermark 187 times, by the share test 3 times and
by the epoch 2 times. 31 of 61 Normal regions tainted, 30 clean. His 1 GiB probe gets 11 of 31 as is and 29 after the journal
flush (the per-CPU LRU batches of `13` on 16 vCPUs), ours 31 in every pass.

**The contract's cost at full memory is the refusal's slow path, and it scaled badly.** The production form's THP fallback share is
3.37 % against the control's 0.51 % — 6.6× — where on 8 GiB the two were 1.9–2.6 % and 1.6–2.0 %. Its direct reclaim is 278 M
pages against 26.8 M, its direct compaction stalls 1.14 M (1 140 k of them failures) against 217 k, its `allocstall` 855 k
against 56 k, and its churn did 3 % fewer compiles and 12 % fewer page-cache passes in the same 1 500 s. kswapd did not run a
single balance pass (`pageoutrun` 0, as in the aged run) while the control's ran 9 567: the refusal returns `-ENOMEM` from the
fast path (`steer_mov_pick`, `refuse:` in patch 9), the request enters the slow path, and the slow path's wakeup finds the zone
*balanced* — free memory is above the kernel's watermarks, only the block the rule wanted was protected — so it does not wake
kswapd and reclaims and compacts directly instead. On 8 GiB the zone really was at its watermarks, kswapd ran (52–79 s), and
the refusal's own share of the slow path was hidden in everyone's reclaim; on 64 GiB the zone is "balanced" with 1.6–48 GiB free
and the refusal is the only reason the slow path runs. The watermark pass, meanwhile, never ran here either: `avail` never fell
below 86 whole free blocks (floor 32), 77 749 wakeups, 0 runs; kcompactd's 50 s is proactive compaction. So at scale the
daemon side of the contract is idle and the requester side pays for the reserve in the slow path — the opposite of 8 GiB, where
the daemon paid (189 s) and the requester was at the control's cost. The fix is in §11: a refusal must pick an unprotected buddy,
not fail the zone.


## 9. Record

* Runs: `results/steer10agecaprsv32wmstrict-64g/run1`, `results/steer4agecap-64g/run1`, `results/gigaagecap-64g/run1`
  (batch `big-aged`, host 15:31–18:54 UTC Nov 4, logs `results/logs/big-aged.log`, `results/logs/<arm>-run1.log`); pilots
  `results/{steer10pilotcaprsv32wmstrict,steer4pilotcap,gigapilotcap}-64g/run1` (batch `big-pilot`, from 18:54 UTC); second
  runs `run2` of all six arms (batches `big-aged2` 23:03–02:26 UTC and `big-pilot2` 02:26–03:15 UTC Nov 4–5, logs
  `results/logs/big-{aged2,pilot2}.log`, `results/logs/big-chain*.log`, `results/logs/<arm>-run2.log`); geometry
  records `results/steer10agecaprsv32wmstrict-64g/rungeom` (geometry.txt, boot snapshot and probe) and
  `results/gigaagecap-64g/runsmoke` (the suite at `SCALE 0.1`, 5-minute churn, not a data run). Guests and overlays removed after
  every run (`run-arm-big.sh`'s trap; `/raid/ziy/vmrun` checked).
* New files (all additions, no shared script edited while guests ran): `guest/suite_big.sh` (the 64 GiB suite, §3),
  `guest/geom_big.sh` (geometry only), `guest/zone_geom.py` (zoneinfo → regions per zone), `guest/region_census_big.py`
  (one-pass kpageflags census), `guest/probe_1g_big.sh` (pass 3 flushes the work filesystem too), `host/run-arm-big.sh` (qemu
  direct, `-smp 16 -m 64G`, second disk), `host/big_batch.sh` (capacity-gated batch of ≤ 3 large guests), `host/scale_table.py`
  (region-count-agnostic reader, modes `--main --counters --cost --probe --regions --series --reserve`; takes `ARM` or
  `ARM/runX`), `host/scale_tables.sh` (regenerates `19-scaling-64g-tables.md`). The README was being edited by another session
  and is not touched; the one-line descriptions above are the README material.
* Bookkeeping at 64 regions (§2): the kernel's debugfs on both trees lists every region; the suite's older readers assume
  eight and are left as they are; `probe1g_table.py` works unchanged.
* Host rule followed: a 64 GiB / 16 vCPU guest counted as two small-guest equivalents, batches launched only when running +
  batch ≤ 8 (the aged batch waited from 06:20 to 15:31 UTC behind other sessions' guests), never more than three large guests,
  cost compared within a batch only.
* Cosmetic: `run-arm-big.sh` logs "suite finished in 0s" although the wait loop ran for hours (the same expression works in a
  mock); the suite's own timestamps are the record of the durations (churn 10 828–10 839 s).

## 10. Second runs

Both second batches have landed: `aged2` (host 23:03 UTC Nov 4 – 02:26 UTC Nov 5, the three aged arms' `run2`) and `pilot2`
(02:26 – 03:15 UTC, the three pilots' `run2`), launched under the same capacity rule with two small-guest equivalents already
running; `host/scale_tables.sh` has folded them into the tables. Every term of the bound and every cost reading of §4–§8
reproduces; two things that did not happen in the first batch happened in the second, both on the pilot, and both are
recorded below. Batch effect to keep in mind: six 8 GiB guests of other sessions ran alongside the second aged batch, and
every arm did ≈ 25 % less churn work than in the first (compiles 148–150 k against 194–198 k; the pilots 20.1–20.7 k against
22.7–23.5 k), which is why cost is compared within a batch only.

Production mix, run1 → run2:

| arm | tainted of 64 (label / page_owner), boot → end | regions opened beyond boot (when) | fresh claims (forced) ; `walk_miss` | strict refusals ; breaches | clean Normal of 61 | THP fallback share | direct / kswapd reclaim (M pages), `pageoutrun` | kcompactd s (wm passes) | probe before → after |
|---|---|---|---|---|---|---|---|---|---|
| production form | 6 / 4 → 6 / 4 ; **same** | 0 ; **0** | 2 (2) ; 0 → 2 (2) ; 0 | 536 k ; 0 → 372 k ; 0 | 58 → **58** | 0.026 % → 0.008 % | 2.96 / 0, 0 → 2.87 / 0, 0 | 23.1 (0) → 22.9 (0) | 31/31 → 31/31 |
| control | 6 / 4 → 36 / 34 ; **same** | 30 (22+4+2 at the storm's first 3 s, 2 at +104 s) → **30** (11+15+2+2 at the storm's first 4 s) | 32 (2) ; 51 → 32 (2) ; 49 | — | 28 → **28** | 0 → 0 | 0 / 0.42, 0 → 0.01 / 0.58, 14 | 14.9 → 22.7 | 22→28 → 19→28 |
| his tree | 3 / 4 → 18 / 19 → 3 / 4 → 13 / 14 | 15 (uptime 70–72 s) → 16 (uptime 68–71 s, one more at 10 548 s whose content was released again) | — | LRU adds 3.40 M → 2.93 M ; `partial_scan` 119 → 115 ; evacuation 0 → 0 (gate wmark 60 → 35) | 43 → 48 | 0 → 0 | 0 / 0.19, 0 → 0.15 / 0, 0 | 23.7 → 28.5 | 31/31 → 31/31 |

Memory-full pilot, run1 → run2:

| arm | tainted (label / page_owner), end | opened (when) | fresh (forced) ; `walk_miss` | clean Normal | THP fallback share | direct / kswapd reclaim (M), `pageoutrun` | allocstall ; failed direct compactions (k) | kcompactd s (wm passes) | probe before → after |
|---|---|---|---|---|---|---|---|---|---|
| production form | 7 / 5 → **7 / 5** | 1 (region 60, forced) → **1 (region 60, forced)** | 3 (3) ; 0 → 3 (3) ; 0 | 57 → **57** | 3.37 % → 3.78 % | 278 / 0, 0 → 231 / 0, 0 | 854.5 k ; 1 140.5 → 809.9 k ; 1 023.5 | 50.2 (0) → 21.3 (**11**) | 31/31 → 31/31 |
| control | 42 / 43 → 46 / 45 | 46 (33 in the churn) → 45 (20 in the churn; 6 at 170 s, 22 in the last anon round at 1 603–1 605 s, the rest in phases 1–4) | 88 (46) ; 59 → 59 (17) ; 67 | 19 → 17 | 0.51 % → 0.44 % | 26.8 / 388, 9 567 → 23.9 / 323, 7 945 | 56.5 k ; 108.4 → 50.0 k ; 96.5 | 13.1 → 12.3 | 14→19 → 16→17 |
| his tree | 31 / 32 → 34 / 35 | 36 (uptime 67–85 s) + 2 → 37 (38 touched at 68–87 s, 5 more at 450–1 336 s, some released) | — ; `partial_scan` 305 → 324 | 30 → 27 | 0.85 % → 0.47 % | 41.4 / 338, 15 061 → 25.5 / 322, 11 656 | 86.1 k ; 160.8 → 53.1 k ; 97.4 | 18.4 → 16.0 | 11→29 → 18→26 |

What the second runs add:

* **The bound's terms are the same numbers twice.** The production form's taint is its boot set in both aged runs and boot + 1
  in both pilots, with zero misses and zero breaches each time; the control opens 30 regions in the first seconds of the storm
  in both aged runs (49–51 misses), and its pilot pays forced claims *and* 42 unforced ones in both; his tree's taint is set
  in the first anon round in all four of his runs. The clean-region headline is 58 / 28 / 43–48 (aged) and 57 / 17–19 / 27–30
  (pilot) of 61. Nothing in §4, §6 or §8 rests on a single run any more.
* **The watermark pass ran once at 64 GiB** — the production pilot's second run: 10 passes by the 247 s census and an eleventh
  by 556 s, all in the first anon rounds, 151 blocks compacted on the tainted side (region 60 and the boot regions), 0 on the
  clean side, one no-progress pass, 86 830 wakeups, 5 153 kswapd-unbalanced reports. So the absolute floor of 32 whole blocks
  *is* reached at full memory on a 64 GiB guest, in the worst minutes; it refilled the reserve and stopped. Its cost is
  invisible: kcompactd took 21 s in this run against 50 s in the first (proactive compaction, not the pass), and THP fallback
  was 3.78 % against 3.37 % — within the two runs' spread of the control (0.44–0.51 %) and his tree (0.47–0.85 %). §5's reading
  stands: the daemon's cost tracks time at the watermark, and that time is minutes per 25-minute pilot, zero per 3 h aged run.
* **His evacuation gate opened twice**, also in the pilot's second run and also in the first anon rounds: 2 requests, 64 blocks
  scanned, 2 cleared, 14 510 pages migrated, then shut for the rest of the run (gate wmark 171, share 12, epoch 4). It took
  back nothing visible (34 label / 35 page_owner tainted at the end against 31 / 32 in the first run, 27 clean against 30);
  §6's "never runs on the large guest" becomes "runs for seconds at full memory and does not change the end state".
* **The strict refusal's slow-path cost reproduces** in kind and size: aged 2.87 M directly reclaimed pages against the
  control's 0.01 M and kswapd never woken (`pageoutrun` 0 in all four production runs); pilot 231 M against 23.9 M, 810 k
  allocation stalls against 50 k, 1.02 M failed direct compactions against 97 k. The memcg kills of §5 did not: 1 in the second
  aged run against 17 in the first (the control and his tree had 10 each this time, 1 each the first time), so the kills are
  phase 4's memcg at its limit, not the refusal's — §5's attribution of the kills is withdrawn; the reclaim and the stalls are
  the refusal's.
* **Probe and churn-work noise**: the control's aged probe was 22 → 28 then 19 → 28, the pilots' 14 → 19 then 16 → 17 (control)
  and 11 → 29 then 18 → 26 (his); the production form's 31 / 31 in all four. The probe is bounded above by the clean-region
  count and reaches it only on the production form.

## 11. Follow-ups

* **The control's walk cap is a scan budget like Rik's** and it misses on long lists. Options: make `vm.steer_scan` scale with
  the list length, keep the indexed region's buddies reachable (a per-region free list, or the reserve rule's list placement
  made explicit), or accept that the control is a control. The production form does not need it, but the *reason* it does not
  should be pinned down: a `walk_steps` histogram per pick (new counter) on both kernels in one batch.
* **Strict refusal should redirect, not fail**: 2.9–3.0 M directly reclaimed pages and 16–32 k failed direct compactions
  in 3 h with 16 GiB free (§5), and at full memory 3.4–3.8 % THP fallback against the control's 0.44–0.51 %, 231–278 M pages reclaimed
  directly and kswapd never woken (§8), are the refusal's slow-path cost: `steer_mov_pick` returns `-ENOMEM` and the zone is
  "balanced" as far as the slow path can tell. The rule has what it needs to pick an unprotected buddy of
  the same order from a clean region instead of returning NULL from the fast path; the fix is a kernel patch and a same-batch
  A/B.
* **The watermark's unit**: 32 whole free blocks is a floor the large guest never reached. Whether that is right (the reserve is
  the contract; the watermark only refills it) or whether kcompactd should also keep a *share* of the zone whole is a design
  question for `14`'s successor; the pilot numbers (§8) are the first data.
* **His visit budget**: untestable below 65 gigablocks per zone; a 128 GiB guest (two equivalents more) would do it.
* **The 8 GiB readers**: `wm_table.py`, `giga_table.py`, `r5_table.py`, `claim_regions.py` assume eight regions; `scale_table.py`
  replaces the first three for any N; `claim_regions.py` (fresh opens from the trace, with timings) still needs the port.
* **Second runs are in** (§10) and change no reading. A third pilot run would tell whether the watermark pass firing and his
  evacuation gate opening are the rule or the exception at full memory; neither changes a default.
