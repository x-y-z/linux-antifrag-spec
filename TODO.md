# TODO

> **2026-12-26: host 0622 and `/raid` are gone.** See `HANDOVER.md` for the state at shutdown, what was copied to scratch, and how to resume.

Follow-ups noticed while running experiments; check off or move into a findings note when done.
Reconciled 2026-11-02 with `findings/13` §8, `findings/14` §6 and `findings/15` §8; the batch
`DONE` markers under `results/logs/` are run bookkeeping, not items here.

## From the aging run (`findings/08-aging-run.md`, 2026-10-30)

- [x] **Per-region free-buddy index in `steer_pick`.** (patch 4, commit c0ade5c, `steer4` arms, `findings/12`) The 64-entry sample of the order-10 free list
  misses the tainted region within 0.5–3 s of load and the fresh rule then opens every clean region once
  (4–5 fresh claims per run, none later). Replace the sample by per-region free lists or a per-region
  count of free order-≥9 buddies, rerun `steeragecap`; expected: fresh claims disappear, regions after
  the churn drop from 7 to 4 (boot + 1), 1 GiB probe recovers from 1/3.
  Result: unforced fresh claims 0, storm at boot + 1 on aged lists; the churn still opens regions for lack of capacity (R5).
- [x] **Movable-side rule (R5).** (`steer-r5` patches 5–9, `findings/11-movable-reserve.md`, 2026-10-30) Keep movable allocations out of tainted regions while clean ones have
  room, then rerun the memory-full pilot mix (`results/steerpackagecap/pilot-pressure`: anon up to 70 %
  + 3/8-of-RAM file), where even an exact pick has no free buddy in the tainted region to take.
  Result: only the strict form (refuse) holds the bound; the escape form ties the control; the cost is THP and direct reclaim.
- [x] **Residue lifetime.** (`findings/09-churn-residue.md`, commit 910f930: slab pages pinned by live objects + vmalloc bookkeeping, 5–14 sites per block; no userspace knob and no site rule recovers a region — only not opening it) Identify the ≈ 70 blocks / ≈ 10 MB of churn residue that taint four regions
  on every kernel (`page_owner_stacks.txt`; candidates: `__getblk_slow` buffer pages, kernfs/proc inodes,
  `alloc_slab_obj_exts`) and test whether a lifetime-aware `pick_tainted` (H5) changes the region count.
- [x] **Spec gaps (`Proposal.lean`, `BinModel.lean`).** (`ModelGaps.lean`, commit 016cf2b, `findings/10-model-gaps.md`) State the taint bound for an exact oracle and make
  the sampled pick a refinement obligation (a bounded sample is an oracle error the bound does not
  budget for); model movable allocations so that K = *free* capacity of a tainted region and R5 is what
  preserves "a tainted region with capacity exists".
- [x] **Why does the 1 GiB hugetlb probe fail on regions with no non-movable content?** (`findings/13`, 2026-10-31: `pfn_range_valid_contig()` → `page_is_unmovable()` refuses a whole 1 GiB candidate on one page held in a per-CPU LRU folio batch — a reference and no `PG_lru`, invisible to every userspace census — before `alloc_contig_range()` would have drained it; a second class, ext4 metadata buffer pages the journal references, fails migration after isolation. Fix: `guest/probe_1g.sh` three-pass probe with per-candidate kprobe report, `host/probe1g_table.py`, headline = clean regions by page_owner; kernel patch `kernels/probe-debug/0001-*.patch` drains first.) (`findings/11` §3.4) After the
  suite's phases 1–4 the strict-reserve runs end with regions 5 and 6 free of any non-movable allocation and the probe
  still gets 1 of 3; `test_pages_isolated` fires only for the `ZONE_DMA` region, so `alloc_contig_pages()` refuses or
  fails those ranges before the isolation test, and no userspace per-page census shows why. Instrument the return path of
  `alloc_contig_range()` and fix the probe; until then read the region counts, not the probe.
- [x] **R5 as a high-order watermark instead of a refusal.** (done 2026-10-31, `findings/14`: as a complement to the refusal, yes — requester cost gone, kcompactd pays ≈ 0.25 % of the guest; as a replacement, no — the soft form breaches and ties the control when memory is full) (`findings/11` §5.3, §6) The strict reserve holds the bound but
  costs 12 % THP fallbacks, ~100× direct reclaim with kswapd idle and 25–35 % of the churn's throughput at 25 % headroom,
  because the mixes exhaust whole free blocks rather than free memory. Let kswapd/kcompactd balance on whole free blocks
  outside the tainted regions' reserve so that background compaction, not the requester, pays.
  (The throughput figure was a cross-batch artefact, `findings/14` §5.6; the other costs were real and are what patch 10 removes.)
- [x] **Confirm the fresh-claim mechanism directly.** (superseded by patch 4: `claim_fresh == claim_fresh_forced` at every snapshot, `findings/12` §3.1; the remaining question is how empty the index was at each forced claim, `12` §4 — see the open item below) A debugfs dump of the order-10 Movable list by
  region at the first fresh claim (the trace only shows that no tainted candidate was in the sample).
- [x] **Suite: phase 2 `stress-ng --exec` dies with SIGILL after 0.5 s** (fixed 2026-10-31 in `suite.sh` only: `--exec` dropped, shell exec loop added; `suite_pilot.sh` and `suite_wm.sh` still carry it — every pilot and watermark run had phase 2 = the gcc loop; see the 2026-11-03 section) on this guest in every run
  (`stressor terminated with unexpected signal 4`), taking the fork/pthread stressors down with it; the
  gcc loop still provides the churn. Drop `--exec` or replace it with a shell exec loop (phase A already
  avoids it).
- [x] **Suite: R3 pack arm makes 2× the claims during churn** *(done 2026-11-04, findings/08 §3.4 addendum, one-hour same-batch pair on `steer13` with the per-claim pool trace: the extra claims are made with an empty requester pool — best-fit refill drains the other typed blocks to empty, movable high-order requests take them back (378 vs 243 hand-backs), the next burst claims again; harmless — same forced claims, boot + 1 regions, same requester cost in the batch, ≈ 240 extra block relabels per hour; the one open figure is kswapd reclaim 2.4× in this pair, inside the 3 h pairs' spread; `nm_fill` histogram reads only 10 blocks on this tree — follow-up)* (784–842 vs 382–398 in `08`; 615–616 vs 337–385 in `12`) with no end-of-run
  difference — check whether best-fit refill drains the typed pool's fuller blocks and empties it more
  often, or whether it is relabelling traffic worth avoiding.
- [x] **Forced-claim dump** (`findings/12` §4): *(done 2026-11-04, steer-wm patch 13 + `host/steer_claims.py`, findings/12 §6: at every one of 14 forced claims every tainted region had zero whole free blocks and zero order-9/10 buddies, 5–110 k free pages in fragments; at 11 of 12 churn-time ones the whole zone had 1–2 whole free blocks; the strict storms consume the tainted region entirely while clean regions hold 366–512 whole blocks)* a trace event or ratelimited printk in rule 3 of the steered claim with the
  per-region order-9/10 counts at each forced fresh claim, to show how empty "every tainted region empty" was — one buddy
  short or hundreds. The 15-min sampler cannot resolve it.

- [x] **`nm_fill` fullness histogram of patch 3 on the `steer-wm` tree** (2026-11-04) *(done 2026-11-19, `28` §3: the histogram counts every typed block — its bucket sum equals pagetypeinfo's Unmovable + Reclaimable count in 1315 of 1322 recorded zone-snapshots and in 5 of 5 of a live smoke boot, the other 7 within the read skew of a storm snapshot; "10 of 581" compared the `ZONE_DMA` line with a label count, and the zeros are `ZONE_DMA` with 0 typed blocks — the label view `nm_blocks` includes the memblock-reserved Movable-labelled blocks of `steer_init_reserved()`, the histogram does not; reader unchanged, unit stated in the README)*: debugfs reads only 10 blocks of 581 typed in `steer13packagecap` and all zeros without the pack bit; either `block_free` is no longer maintained for every typed block or the histogram loop skips most of them — check before using it as evidence.

## From the 1 GiB probe (`findings/13` §8, 2026-10-31)

- [x] **Full suite run on the `probe-debug` kernel** *(done 2026-11-04, `results/probeagecaprsv32strict/run1`, findings/13 §10: as is = after drain at both end-of-run tags, 1 / 3 each, same stopping class attempt by attempt — live page-cache pages of the background deletion, no stale anon page any more; after the journal flush class B on regions 4–6; end state identical to the steer9 strict runs, 5 / 8 clean, 3 / 5 Normal)* (`lru_add_drain_all()` at the top of `alloc_contig_frozen_pages()`): confirm that
  the as-is pass of `probe_1g.sh` equals the drain pass at the end of a real run (checked so far on the debug guest after short
  loads, seven probes, and in one full pilot run, `probefixpilotcaprsv32strict/run1`, where live readers refilled the batches).
- [x] **`host/summarize.py` headline column.** *(done 2026-11-04: the probe table's first columns are now clean 1G regions by page_owner (of all, and of the five `ZONE_NORMAL`), computed as `probe1g_table.py` does, with the hugetlb 1G got/asked kept after them as the old content-view metric; the per-run table carries clean p5-before / p5-after; the `summarize.py` sections of `06`, `08` and `12`'s table files were regenerated after checking that every existing number was unchanged — the only difference was the added columns; `steer-3g` in `06` left as it was, a sort tie between two zero rows.)* It still reports the old hugetlb "got / asked" (the kpageflags content view, `13` §5.1);
  the clean-region count by page_owner (`host/probe1g_table.py`) should be the headline there too. Not changed while other
  sessions' VMs were running the suite.
- [x] **Class-B pins** *(recorded 2026-11-18: a kernel question outside this study, `09`/`13`/`23` §5 carry the record; one `ZONE_NORMAL` region on this guest in every configuration)* (ext4 metadata buffers referenced by jbd2 or the mount): whether `buffer_migrate_folio_norefs()` could migrate
  a buffer whose only reference is a journal head on the checkpoint list is a kernel question outside this study; on this
  guest it costs one `ZONE_NORMAL` region permanently in every configuration. Record, do not pursue here.
- [x] **`suite_pilot.sh` parses `strict` / `nowm`** (2026-10-31) and records `vm.steer_reserve_wm` / `vm.steer_reserve_strict` in
  `env.txt`; `11`'s strict runs had the sysctl applied by hand (note at `11` §7). A "strict" run whose `env.txt` lacks
  `vm.steer_reserve_strict = 1` ran the escape form (`13` §6.1, re-filed as `results/steer9pilotcaprsv32/run1`).

## From the watermark form (`findings/14` §6, 2026-10-31)

- [x] **Parameter sweep of the watermark.** *(done 2026-11-04, findings/18 §3–§5: `vm.steer_wm_blocks` 8 / 16 / 64 against 32 on both mixes — containment identical, kcompactd CPU monotonic (−16 % … +19 %), requester side within one arm's spread; trigger 4 / 16 and defer 8 s as sysctls on the sweep kernel `steer10s` — the no-progress passes are cheap, the defer saves CPU by cleaning fewer blocks; every default stays)* 32 blocks, 0.5–4 s zone back-off, 2 s region defer, ≤ 8 region passes per wake and the
  "≥ 1 block of fragments" trigger were set once from the smoke A/B; 43–50 % of passes gain no block in a memory-full zone, and
  `wm_blocks = reserve` was a convenience. Sweep `vm.steer_wm_blocks` (smaller: less kcompactd CPU for the same containment if the
  reserve is what matters; larger: THP supply) and the trigger.
- [x] **Third runs before changing any default** *(done 2026-11-04, findings/18 §6: soft watermark run3 and patch-9 strict run3 on the production mix, soft pilot run3, each with a control in the batch — all repeat runs 1–2; no default changed)* (two per watermark arm, two patch-9 strict production runs, one per watermark arm on the
  pilot). The arm differences are 10–100× or exact; the within-arm spread is small; a third run is still the normal step.
- [x] **kswapd interaction in memory-full mixes.** *(done 2026-11-04, findings/18 §7: pilot with 6/8 of RAM of page cache in four files (`pc6`, `suite_wm18.sh`), strict vs control in one batch — kswapd CPU 0.64× the control's from schedstat; the bill is the requesters' direct reclaim 8.2× and stalls 5.6×, THP fallback 4.6 % vs 3.8 %; one pair)* `pgdat_balanced()` keeps the node unbalanced below the watermark: a quarter of the
  control's kswapd reclaim at 25 % headroom, twice the control's when memory is full. Not isolated; a mix with page cache to
  lose could pay more. Daemon cost from `/proc/<pid>/schedstat` (`suite_wm.sh` records it), not from `pgsteal_*` (inflated by
  large folios).
- [x] **Evacuation (`MStep.evacuate`) never prototyped** (→ `23`, 2026-11-05: `steer-wm` patch 14, kcompactd's inverted scanner pair under
  10 §3b's obligations, `vm.steer_evacuate` off by default; one batch per mix. Aged: tainted region's Movable-labelled blocks wholly free at
  the quiet points, storm packs 50 more blocks, still boot + 1, strict refusals identical, kcompactd +35 %; pilot: a treadmill, requester
  side inside the arm's spread; soft + evacuation loses the count on the pilot. Default stays off.) Patch 10's intra-region passes assemble
  a tainted region's blocks from its own fragments; moving the tainted region's *movable* pages out into clean regions (04 §3.4) needed
  an inverted scanner pair. The model says it keeps every invariant; liveness is still not stated in Lean (`10` §4, `23` §5).
- [x] **Evacuation's migrate scanner walks the whole source region** (`23` §3.5): 1.67 G pfns scanned for 15.3 M pages moved (≈ 90 per
  page), 6 778 sweeps × 512 blocks. The per-block index (patch 3's `block_free[]`, the labels) knows which blocks are Movable-labelled
  and not wholly free; walk only those. *(done 2026-11-19, `31` §4.2: patch 17's `vm.steer_evac_index` walks only blocks the index says can hold movable content — 48 % of block visits skipped, pfns per page moved 91 → 31 — at **unchanged kcompactd CPU** (254 s both arms, 17 µs per page moved): the cost was migration, not the walk; same containment, 1 % more pages moved.)*
- [x] **The evacuation gate cannot see movable pages inside non-movable-labelled blocks** (`23` §5): the movable estimate counts used
  pages of Movable/CMA-labelled blocks only, and at the end of every run that is all of the tainted region's movable residue (1.8 k
  pages at the quiet point, 25–30 k after phase 4). Harmless for the bound (the region is tainted anyway); needed only if a tainted
  region is ever to be made clean. Count them from the per-block free counts and the label, or give up on cleaning regions. *(done 2026-11-19, `31` §4.3, §5: the scanner records the LRU folios it meets inside non-movable-labelled blocks (`mixed_pages`, refreshed every deep sweep) and the gate adds them — it now counts 1 161 of the 1 780 residue pages, 2.3 blocks under the 8-block threshold, all file pages; the storm-opened region ends at 101 movable pages, 0 THP and 0 anon left. The movable content can be removed; the label is kept by non-movable content (the relabel gate of `25` §6.2), not by the worker.)*
- [x] **A liveness statement for `MStep.evacuate`** (`23` §5–§6): in Lean, a `Live` predicate (progress under the gate's preconditions —
  a source with movable content and a clean target with room — in bounded sweeps unless pinned); in the kernel, a per-page resistance
  record (Rik's, research §B.3.4) or the page_owner migration trace of `13` to say *which* pages never move. The counters show 11 % stuck
  sweeps and 107 k resistance marks per 3 h, not the pages behind them; kpageflags' PRIVATE bit reads 0 on this kernel, so the census
  cannot separate bdev buffer pages from plain page cache. *(done 2026-11-19, `31` §2.2, §4.4, §6: `Liveness.lean` — `Live p s i j` with the pinned pages `p` explicit, `evacuate_progress`, `evacuate_drains` in exactly `mov i − p` steps, composed with `ReserveInv` and the tagged trace, `sweeps_bounded`; `lake build` clean, standard axioms. Kernel: patch 17 counts the put-backs by class — file with buffers (`PG_private`, class B) 73–78 %, anon 17–20 %, plain file 5–6 %, THP 0, non-LRU 0 — per attempt and transient: no class stays behind for the run. A distinct-page record was not added (the class question is answered without it).)*
- [x] **Scaling** (→ `19`, 2026-11-04: 64 GiB / 16 vCPU, 61 Normal regions; reserve 0.4 % of the zone, THP fallback 0.026 %, watermark pass never runs, refusal's direct reclaim attributable, the control's walk misses at scale). Was: Single node, 8 GiB, two zones, 1 GiB regions, 4 K pages, arm64; r = 32 is 6 % of a region here. On a large node the
  same rule reserves a smaller fraction and the THP cost should scale with the share of order-9 demand that finds no clean whole
  block — not measured. `ZONE_DMA`'s regions were under the same watermark but its series was not inspected.
- [x] **Same-batch controls** *(a standing rule since 2026-11-04, `AGENTS.md` rule 3; closed as an item 2026-11-18).* Only same-batch comparisons of cost are meaningful (4–6 guests shared the host; churn work varies 2×
  between batches). Any new arm needs a control in the same batch.

## From the Codex review (2026-11-03, `findings/review/codex-2026-11-03/triage.md`)

- [x] **Run patch 11 (`steer11`).** *Done 2026-11-03/04 (findings/14 §8.1): run against a fresh `steer10` strict pair in one batch, every required reading met, containment unchanged.* `kernels/steer-wm/0011-*.patch` builds (`/raid/ziy/build/linux-steer11`) and has not run. Arms
  `steer11agecaprsv32wmstrict` + `steer4agecap` control in one batch (3 h), then `steer11pilotcaprsv32wmstrict` (25 min); must show
  `index_check ok … bad_slots 0`, `claim_fresh 0 → 1`, `mov_breach 0`, `fresh_reserve_miss 0`, `mov_refused_override 0`, the
  tainted region's free-block reading ≥ 32 by a movable allocation, `compact_refused` counted, kcompactd CPU within the batch's spread,
  and no OOM in `dmesg`. Expected: containment unchanged (the reserve now excludes HIGHATOMIC/CMA/ISOLATE buddies, which only
  lowers the reading; the locked compaction recheck only refuses).
- [x] **Suite scripts** *(done 2026-11-03, commit 412b35a; the phase-2 control is in all ten runs of the review batch: the tainted set does not move over phase 2 — 14 §8.3; `nowm` parsed, not yet run)* (when no VM is running; `pgrep -af qemu-system` = 1 line):** port the `--exec` fix of `suite.sh` to
  `suite_pilot.sh` / `suite_wm.sh`; implement `nowm` in `suite_wm.sh` and record `vm.steer_reserve_wm` in `env.txt`; write a hash of the
  guest script into `env.txt`; `probe1g_table.py` fallback → `nonmovable_alloc_excl_migrated`; `summarize.py` headline (above). Then one
  same-batch control pair to show phase 2 does not move the region counts (expected: no change — phase 2 follows the churn).
- [x] **R4 on the non-movable side, strict mode** *(done: patch 12, `vm.steer_r4`, run 2026-11-03/04 on both mixes — both counters 0 at every reading, no failed non-movable allocation, containment unchanged; 14 §8.1)* (triage B1, B4, C3): refuse (or defer to a lower order) instead of opening a clean
  region below r free blocks (`fresh_reserve_miss`) and instead of taking the list head after a walk miss (`walk_miss`), so that the
  strict kernel *enforces* `Rules.reserve` and `Complete` rather than reporting them per run. Run: strict production + pilot; must show
  both counters still 0, no failed non-movable allocation (`dmesg`, `allocstall`), containment unchanged.
- [x] **Same-batch pilot** (A8) *(done 2026-11-03 wave 2, 14 §8.2: allocstall 4.9× the control's, direct compaction 1.5×, direct reclaim 6.6×, kswapd reclaim 1.05×, kcompactd 2.1×; 5.7× fewer stalls than patch 9 strict)*: control + patch-9 strict + watermark strict + soft side by side, to turn the pilot's cost ratios
  (kswapd reclaim ≈ 2×, direct compaction ≈ 2×, stalls 0.24 M vs 32–35 k vs 0.18–1.97 M) from descriptive into results.
- [x] **Host record per run** (D10) *(done 2026-11-19: the alone run `steer10agecaprsv32wmstrict/run6` ran 2026-11-18 22:14–01:32 UTC — alone for 11 min, then 1–6 companions and a 48-way build for 50 min, then four 8 GiB companions at load ≈ 40 for the last two churn hours, logged every 5 min; containment identical to the ten concurrent runs, direct-path stalls the arm's lowest (allocstall 3337 vs 3739–6263, THP fallback 0.03 %), kcompactd 172 s against 156–201 s with the pass count 21–22.5 k everywhere — the watermark worker's cost is time-driven, the host's share is within ± 15 %; `18` §9.1, `28` §7. The record is in place since 2026-11-03, `host/host_record.sh` → `host-start.txt` / `host-end.txt`; the guest RAM is THP-backed on the host in every run of the review batch — 14 §8.3; still open: the matched alone-vs-concurrent pair — 2026-11-04 the plan of findings/18 waited 6 h for an empty host (36 checks, 4–8 other guests at each) and filed it, §9 there; run `host/wm18_batch.sh D steer10agecaprsv32wmstrict:6:2671:16200` when `pgrep -af qemu-system | wc -l` is 1)*: QEMU `smaps` AnonHugePages of the guest RAM, host load and the other guests of the batch, into
  `results/<arm>/run<N>/host.txt`; a matched alone-vs-concurrent pair of the strict production arm.
- [x] **Churn-time THP latency** (A14) *(done 2026-11-04, findings/18 §8: `lat` token in `suite_wm18.sh`, 36 samples of 128 huge-page faults per run, strict + control in one batch — median faults equal, no sampler fallback vs 52, worst 128-fault sample 34 vs 168 ms)*: the end-of-run probe cannot support "no requester-visible cost" during the churn; sample
  `thp_probe.py` (or fault latency from the sampler) every `AGE_SAMPLE` in one strict + one control run of the same batch.
- [x] **Formal refinement kernel → model** (B2, B3, B5, B6) *(done 2026-11-04, `Refinement.lean`, `findings/20` §1: `ktrace_bound`, `ktrace_strict_exact`; `mov_breach` is not an upper proxy of β — `movBreach_not_proxy`; 15 §3 corrected by addendum)*: state the mapping of 15 §3 (slot = whole pageblock, `live` / `mov` as
  blocks, fragments, relabelling, the start state's content in `peak`, `claim_fresh` vs fresh claims under a lifetime gate other than
  `freeNever`) and prove that the kernel's events simulate `GStep`; or restate the kernel claims as the counter conditions they are.
- [x] **Lean, trace-level hygiene** (B9) *(done 2026-11-04, `LinuxReach.lean`, `findings/20` §2: `PcpOK`, `step_wf_pcp`, `reachable_wf_hygiene`; `NotOnPcp` guard added to three constructors)*: a pcp consistency invariant (entries are allocated, aligned, disjoint ranges) and `WF`
  preservation, so that `hygiene_invariant` lifts from one step to reachable states.
- [x] **Intermediate builds** (C13): patches 1–3 compute `(steer_scan + 1) / 2` (overflows at `INT_MAX`) and `1L << 40` (32-bit `long`);
  harmless in the measured configuration, to fix if those builds are reused outside it. *(checked 2026-11-04: neither expression exists in the
  final tree — patch 4 replaced both functions (`git grep` on `steer-wm` at patch 13 finds nothing), so there is nothing to patch at the top of the
  series; the exported patches 0001–0003 carry the original expressions, noted in the kernels README.)*

## Model and design (`findings/10` §4, `04` §8, `15` §8)

- [x] **Block granularity and the pcp layer** in the bin model (04 §8 items 2–3) *(done 2026-11-04, `BlockModel.lean` + `PcpHazard.lean`, `findings/20` §3: `flurry_explodes`, `pack_bound`, `pack_region_bound`; D.14 as `pcp_stale_can_pollute`; ownership with pcp-level merging still not modelled)*: the reviewers' scenario of 04 §7 as a theorem, and
  pcp ownership together with partly-used block conversion. `11` §5.2 measured the block-granularity gap (K is whole free
  pageblocks under `ALLOC_NOFRAGMENT`); it is not in Lean.
- [x] **The eBPF hook surface** (built 2026-11-04, `steer-bpf` patch 13, `findings/21`: `struct steer_policy_ops`, four callbacks over kernel-built candidate lists, completeness / reserve / R4 enforced in the kernel, built-in = the fixed rules; the fixed-policy program reproduces the built-in call for call, the alt program differs with the counters unchanged; verification batches and cost in 21 §3–§4) (04 §4) was not built; the prototype's policy was fixed C. The hook would receive the per-region index
  (`zone->steer_free`), taint counts (`steer_nm`), whole-free-block counts and r; its candidate list must be `Complete` (10 §2) and
  the kernel around it must enforce 10 §3b (i)–(iii). `15` §8 item 8.
- [x] **A bound that charges movable demand directly** instead of the breach count (10 §4) *(done 2026-11-04, `MovableDemand.lean`, `findings/20` §4: `taint_bound_total_demand` (true, vacuous at full memory), `taint_bound_escape_demand` (β = 0 below the threshold), `movable_peak_not_determining` (above it the breach count is the parameter, as expected))*: was not written; the breach count is the honest
  parameter since the same movable peak breaches 0 or many regions depending on when frees happen.
- [x] **Quantify `peak` under DCPerf-like workloads** (04 §8 item 4) to turn the bound into an expected number of 1 GB ranges per
  machine size *(done 2026-11-06, `findings/22`: web 4.6 % / kv 1.3 % / build 9.1 % / mix 1.6 % of RAM on 8 GiB, 87 % of the build peak
  reclaimable; ⌈peak/K⌉ = 1 everywhere; at 765 GiB the K bound leaves 661 of 765 capable at Rik's 13.1 % and r = 32 is vacuous — r* ≈ 77
  blocks (15 % of a region) keeps ⅛ free; open from it: the reserve as a fraction of the region, a reclaim-before-claim step before
  `claim_fresh`, R4 on the non-movable side (`fresh_reserve_miss` = 3 in the strict build run), networking on a real NIC)*. *The reserve as a fraction: answered 2026-11-19, `30` §5–§7 — r = 77 (15 %) against r = 32 in three same-batch pairs (8 GiB both mixes, 64 GiB production mix): containment identical everywhere, the movable side pays (pilot THP fallback 1.39 → 2.11 %, stalls 1.41×; 64 GiB strict refusals 5.2×, phase-5 THP probe 82 % before compaction); r stays an absolute 32 blocks, `vm.steer_reserve_pct` stays a tool (0); the 765 GiB vacuity is the theorem's slack, a proof item. Filed: r = 16 on the pilot.*

## From the GigaBlocks comparison (`findings/16`, 2026-11-03)

- [x] **Run Rik van Riel's GigaBlocks prototype in the suite** (`kernels/gigablock-2026-10-03/`, kernel `giga`, arms `gigaagecap` /
  `gigapilotcap`, `host/giga_batch.sh`, findings/16): both zones tracked on the 8 GiB guest; 4–5 / 7–8 of 8 regions tainted on the
  production / pilot mix against our boot + 1; his partial-scan misses open regions within seconds of load, his movable fallback is
  the breach term; evacuation clears blocks, never regions; kcompactd 1 s vs our 156 s per 3 h, kswapd reclaim 4× ours.
- [x] **Prototype the exact index inside his claim path** (`gigablock_find_block` → a lookup in a per-gigablock, per-type, per-order
  free-buddy count) and rerun `gigaagecap` / `gigapilotcap`: expected `gigablock_claim_partial_scan` → 0 and the fresh opens of the
  first seconds gone, with his seeding still spreading the pool unless it is dropped too (16 §5.1). The patch is the material for the
  linux-mm reply. *(done 2026-11-04, `17` §2–4, `kernels/gigablock-index/` patches 1–3, kernel `gigaidx`: partial scans 106 → 0,
  359 of 360 claims placed in the target gigablock, first-seconds openings 4 → 1, index exact against `/proc/pagetypeinfo`; the count
  stays above boot + 1 because order-9 huge-zero-folio requests bypass his placement path and his breaches strip the kernel-side
  whole blocks; memory-full 48 exact empties at the storm start open regions, still 4 / 3 clean against his 7 / 0; seeding off
  (`noseed`) changes nothing with headroom and costs a region memory-full, where his seeding is the only reserve the tree has)*
- [x] **His release path never ran** (`gigablock_release_block` 0 / 2 in four runs with 2–3× the high watermark on the non-movable lists):
  check whether `nonmovable_release_excess()` is reachable outside the refill interval and whether that is intended. *(answered 2026-11-04, `17` §2.4 and §3.2: its only caller is `gigablock_refill_target()`, every 64th crossing claim with
  smaller-only buddies, and only when `claim_ahead_limit()` is 0 — an idle pool above high makes no claims, so the state its comment
  describes cannot reach it: an oversight. Run from the kcompactd poll instead (`relgate`, patch 5) it returned 240 blocks in
  23 556 passes and moved neither the region count nor the gate with headroom; memory-full 141 k passes for 35 blocks, which were
  the seeded reserve: every region opened, none clean)*
- [x] **Order ≥ pageblock_order through the index in his tree** (17 §3.1–3.2) *(done 2026-11-19, `29` §2 / §4, `kernels/gigablock-index/`
  patch 6 `vm.gigablock_index_whole` (default 1; token `nowhole` = 0), `gigaidx` rebuilt with patches 1–7: in six production runs the
  index placed 150–173 of the ~165 zero-folio reallocations per run in the target gigablock (`gigablock_claim_whole_placed`); the
  order-9 openings fell from ~20 fresh claims per run at +102 / +189 / +285–1 406 s to 3–12, the first at +11 s to +9 129 s, and those
  are the lookups that found the target without any whole free movable block — the ⌈peak/r⌉ term with his r = 0, not a miss; the
  breaches remain (838–1 089 whole blocks per run); `ZONE_NORMAL` ends at boot + 0 by page_owner, 6 clean regions of 8, 3 of 3
  gigantic pages after compaction)*. Was: `__rmqueue_gigablock` refuses `order >= pageblock_order`
  before any lookup, so the huge zero folio's reallocations (~160 per 3 h, the only order-9 non-movable request of the mixes) go to the
  size-ordered search and open regions at the same workload points in every index run; the index knows the target's order-9/10
  movable buddies, one condition routes them there. Expected: the order-9 openings gone; the breaches remain.
- [x] **Strict refusal spills into `ZONE_DMA` on his tree** (17 §4.1) *(done 2026-11-18, `29` §3, `kernels/gigablock-index/` patch 7
  `vm.gigablock_strict_account`, token `acct`: the port of our patch 15's accounting half (`26`) — a movable caller's watermark view
  excludes his non-movable free pool, compaction's finish test follows, a targetless refusal wakes kswapd; one memory-full batch with
  `giga`, `gigastrict` and our v2: all three DMA regions stay closed (DMA `free_nonmovable` 0), `ZONE_NORMAL` boot + 1, 5 clean regions,
  refusals 83 M → 65 k, THP fallback 40 % → 1.19 % (his 2.56 %, ours 1.72 %), direct reclaim 0.20×, stalls 0.03×, 2 of 3 gigantic pages;
  the one region opened at the storm is the missing reserve, not the refusal)*. Was: refused movable requests fall to the next zone and open all three
  DMA regions memory-full; the refusal should redirect inside the zone before the zonelist moves on — the item "strict refusal should
  redirect, not fail" below, seen from his tree.
- [x] **Repeat the index arms** (one run each, 17 §6) *(done 2026-11-19, `29` §4.4: runs 2–3 of `gigaidxagecap`, `…noseed`, `…relgate`
  with a `giga` control in each batch, on the 7-patch build (patch 6 on, said so in the note): with the order-9 request placed, the
  rule is `ZONE_NORMAL` at boot + 0 by page_owner (4 of 4 runs of the index and unseeded arms; boot + 1 by label where the worker
  emptied a region whose labels have not turned back) and boot + 1 by both views on the release arm (2 of 2: region 8, opened at +2 s
  of the churn by an order-10 `dd` claim and kept open because the release drains the target's whole blocks); `17`'s end states were
  the worker's timing behind the order-9 re-openings, which no longer exist)*. Was: the end state of the three production index runs differs by what his evacuation
  worker had cleared, not by seeding or the release; two more runs per arm would say whether `ZONE_NORMAL` at boot + 1 at the end is
  the rule.
- [x] **Upstream note on the release path** *(folded 2026-11-18 into "Send the reply to Rik's claiming series" below, point (e))* (17 §2.4): the reply to Rik's series should carry the reachability analysis, the one-line
  attachment to the poll and the measurement that it buys nothing on these mixes.
- [x] **A watermark-less strict reserve on his tree**: his evacuation gate plus our strict refusal (no kcompactd watermark) would show
  whether the gate alone can supply the THP demand the refusal denies — the cheapest hybrid to test. *(done 2026-11-04, `17` §3.1 / §4.1, patch 4, arms `gigastrict…`: his region count becomes ours (3 by label,
  5 clean regions, 3 in `ZONE_NORMAL`) at 96× the direct reclaim and 9.7 % THP fallback on the production mix, 36 % memory-full where
  the refused requests spill into `ZONE_DMA` and open all three DMA regions; the gate cannot supply the demand the refusal denies — the
  watermark of `14` is what makes strict refusal affordable)*
- [x] **Scale** (→ `19`, 2026-11-04: 64 GiB guest, 61 gigablocks per zone — his visit budget of 64 cannot bind below 65 gigablocks; he opens 15 regions in the first 2 s, evacuation never runs): both trees on a larger guest (32–64 GiB, more gigablocks per zone) so that his gigablock-visit budget and our r = 32 are
  exercised as they would be on his 256 GiB hosts.
- [x] **Strict refusal should redirect, not fail** *(done 2026-11-06, `26`: patch 15 on the production form, kernel `steer10rd`; one same-batch memory-full pilot of four 8 GiB guests and the 64 GiB pilot. The accounting half — `vm.steer_wm_account` + `vm.steer_refuse_kswapd`, a movable caller's watermark order check and kswapd's balance test count only whole blocks it may take — keeps containment and dynamics exactly and cuts THP fallback 2.73 → 1.70 %, direct reclaim 0.60×, stalls 0.59× at the control's daemon CPU → recommended for the production form. The redirect half — a refused request goes on into the typed fallback under the reserve rule — is correct (0 breaches) and cuts more (with the accounting: THP fallback 1.23 %, direct reclaim 0.24×, stalls 0.15×) but spends the tainted region's non-movable whole blocks on movable content down to r: the non-movable side crosses the reserve, is refused 12–13 k times by R4, claims 30× more blocks and opens the next region at +121 s instead of at the storm; not in the production form in this form.)* Was: (19 §5, 2026-11-04): on the 64 GiB guest the production form reclaims 2.96 M pages
  directly, fails 32 k direct compactions and takes 17 memcg kills in 3 h with 16 GiB free, the control none; memory-full (19 §8): THP
  fallback 3.37 % vs 0.51 %, 278 M pages reclaimed directly, 1.14 M failed direct compactions, kswapd never woken (`pageoutrun` 0) — the
  refusal returns -ENOMEM from the fast path (`steer_mov_pick`, patch 9) instead of picking an unprotected buddy from a clean region, and
  the slow path sees a balanced zone. Kernel patch + same-batch A/B on the 64 GiB guest. **First item before any default changes.**
- [x] **Make the accounting the default** (`26` §7, 2026-11-06) *(done 2026-11-09, `27`: production form v2 = patches 1–12 + patch 15 with `vm.steer_wm_account = 1`, `vm.steer_refuse_kswapd = 1`, redirect off; re-baselined against the first form in four same-batch pairs — 8 GiB pilot second run 0.49–0.75×, 64 GiB pilot ≈ 0.01×, 8 GiB production mix stalls 0.35× / THP fallback 0.12×, 64 GiB production mix ≈ 0.01× — containment identical on all, kcompactd CPU unchanged; restated in `14` §5, `15` §4 / §6, `00`, `AGENTS.md`, README, `kernels/steer-rd/SERIES.md`)*. Was: a second same-batch pilot and one aged batch with
  `vm.steer_wm_account = 1`, `vm.steer_refuse_kswapd = 1` against the production form, then `acct` joins the `…rsv32wmstrict` production
  arm (`14` §5.1, README). *(2026-11-09: the accounting alone on the 64 GiB pilot is done, `26` §6.1 — THP fallback 0.03 % against the
  control's 4.15 %, direct reclaim 0.011×, stalls 0.007×, kcompactd at a third of the control's CPU, the boot region untouched, 0 R4
  refusals; both parts' second run reproduces the first. What remains before the default moves: a second 8 GiB pilot batch and one aged
  batch with `acct`.)*
- [x] **Second runs of v2's production-mix pairs** (`27` §6, §10, 2026-11-10) *(done 2026-11-19, batches V28A and A28, `27` §10.1, `28` §7.1: v2's containment identical on all three new runs; kswapd reclaim 3.1× against 4.4× with v2's volume stable at 15–20 M pages per 3 h; memcg kills 15 vs 11 (same direction, wide spread); the requester's bill repeats at both sizes; the redirect arm's `walk_miss` 35 does not recur on v2. New: the first form's second 64 GiB run opened 11 regions in the storm through 13 walk misses — the miss term on the first form, `28` §4.2, `19` §4 amended)*: V27A and A27 are one run each. The 8 GiB production
  mix's kswapd reclaim 4.4× (4.0 → 17.8 M pages in 3 h at 2.2 s of CPU, 2 355 balance passes against 561) and its 17 against 10 memcg
  kills in phase 4 are single readings on counters with a wide spread; one more same-batch pair of each (`rd26_batch.sh`, `big_batch.sh`
  with `KERNEL=steer10rd`) before either is quoted. Also worth a line: the redirect + accounting arm's second 64 GiB pilot run read
  `walk_miss` 35 = `nm_walk_refused` 35 (`27` §5), the first non-zero walk miss on a strict arm, every miss refused by R4 — the relabels
  reshuffle the non-movable lists; v2 and the first form read 0.
- [x] **A redirect that keeps the non-movable side's pool** (`26` §7 item 3): at a refusal the only unprotected blocks are a tainted
  region's whole free non-movable blocks above r; `26`'s redirect takes them down to r and the non-movable side opens the next region
  early. Two one-line variants of `steer_mov_fallback_pick()` to run in one batch against `26`'s arms: a relabel threshold `r_relabel`
  above r (take only above 3r — the 64 GiB boot region idled 129–166 such blocks, the 8 GiB region never held more than ≈ 40), and a
  redirect confined to regions whose non-movable content is boot-reserved (never freed, never claimed back). Also split
  `mov_guard_refused` from the pcp bulk refill's claim / steal continuation (a `*mode == RMQUEUE_NORMAL` test at entry). *(done 2026-11-19, `30` §4: patch 16's `vm.steer_r_relabel` / `vm.steer_redirect_boot` and patch 18's `vm.steer_redirect_whole`, batches R1 and R4 on the memory-full pilot. Nothing to gain in containment — v2 is at boot + 1, 0 breaches, 5 clean regions in all eight arms — and the redirect's relief (THP fallback ≈ 0.6×, stalls ≈ 0.2×) comes entirely from the kernel's half-free block relabel at sub-pageblock orders, which no whole-block rule reaches: the held counters read 0, and the redirect confined to whole blocks is v2 in every number (0 claims in 124 M redirected refusals). Relief and pool loss are one event; no variant is a candidate; the redirect stays off. The `mov_guard_refused` split is in (plain 0–229 vs bulk 95–260 per run).)*
- [x] **The control's walk cap** (19 §4) *(decided 2026-11-19, `28` §4: the histogram on both kernels in one 64 GiB batch (W28) shows one
  walk distribution in the churn (≈ 370–400 steps, 0 misses) and all-or-nothing misses in the storm by the number of the chosen
  region's buddies on the walked list — 4–7 on the 14 k order-10 list: 89 of 89 at the cap on control and v2 alike; ≥ 8: 12 of 12
  found — so "87 vs 383" was boot's two-step walks against the control's capped storm walks, and the reserve rule does not keep the
  walk short; what zeroes the `misses` term is patch 12's refusal, which the first form's kernel `steer10` lacks (A28: 13 misses, 11
  regions, bound held). `vm.steer_scan` stays 4096, the control stays a control; a per-region free list is the design option if the
  walk's cost ever matters — 119 k steps per storm at 64 GiB, it does not)*: `vm.steer_scan` = 4096 is an absolute scan budget over free lists that grow with the zone;
  51 misses → 30 unforced opens in 2 s at 64 GiB (0 at 8 GiB). Pin down why the production form's walk stays short (87 vs 383 steps:
  a `walk_steps` histogram per pick), then decide: scale the cap, a per-region list, or leave the control a control.
- [x] **The watermark's unit** (19 §5) *(decided 2026-11-19, `28` §5: the unit stays r = 32 whole blocks, absolute, no proactive share — the watermark holds nothing of the bound, the unit is already proportional in the quantity that matters (one region's reserve), v2's accounting makes the kernel's own balance test react where a requester lacks a block, and `vm.compaction_proactiveness` is the share-based trigger already paid on every kernel; the floor was reached in the 64 GiB production mix's fourth first-form run, 337 passes at no extra kcompactd cost)*: 32 whole free blocks is never reached on a 61-region zone with 25 % headroom (0 passes, 23 s
  kcompactd vs 189 s on 8 GiB); decide whether kcompactd should also keep a share of the zone whole, with the 64 GiB pilot as the data. *(2026-11-09, `27` §7: with v2's accounting the kernel's balance test carries the reserve's per-order view where the pass's unit is never crossed — on the 64 GiB production mix the pass still runs once, `avail` ≈ 28.8 k of 29.8 k blocks, and the requester's bill is at the control's anyway; what is left of this item is whether kcompactd should keep a share of a large zone whole proactively, a daemon-budget question.)*
- [x] **His visit budget at > 64 gigablocks** *(done 2026-11-19, `29` §5: a 128 GiB / 32 vCPU guest (`ZONE_NORMAL` = 125 gigablocks,
  `guest/suite_big29.sh`, `host/big29_batch.sh`, the whole host after a 410-min wait) ran `giga` and our v2 on the production mix in one
  batch. The budget still does not bind: it is decremented only for mixed gigablocks and his tree mixed at most 55 of 125 (41 at the end,
  86 of 128 clean by page_owner); `gigablock_claim_partial_scan` 303 is the 4-walk budget as at every size, `gigablock_claim_full_scan` 0;
  50 regions open in the first 13 s of the churn (4 → 15 → 50 as N goes 8 → 61 → 125), 0 claims at the storm (the 41 regions' typed lists
  serve it), evacuation never ran. Binding it needs ≥ ~160 Normal gigablocks ≈ 192–256 GiB, 6–8 equivalents alone. Our v2 was **not**
  measured there — see the next item)*. Was: a 128 GiB guest (two more equivalents) is the smallest that can bind it.
- [x] **`STEER_MAX_REGIONS` = 64 switches the whole mechanism off above 64 regions per zone** *(done 2026-12-09, `32`: `steer-rd` patch 19
  sizes the four tables per zone and drops the cap; 8 GiB same-batch pair = v2; 128 GiB batch G19 next to `gigaagecap-128g`: 1 region
  opened against 51, 121 of 128 clean by page_owner against 79, misses 0, breaches 0, requester cost nil on both. Left: the side branches
  `steer-rd16`, `steer-evac17`, `steer-bpf` (hook ABI) and `steer-hier` still carry the cap; no memory-full pilot at 128 GiB)*
  (found 2026-11-19, `29` §5.4): `mm/mm_init.c`
  sets `steer_nregions = 0` for a zone that spans more than `STEER_MAX_REGIONS` 1 GiB regions, so on the 128 GiB guest (`ZONE_NORMAL` 125
  regions) v2 ran unsteered in `ZONE_NORMAL` — no index, reserve, watermark or refusal (`nregions 0` in debugfs `steer`, `claim_fresh` 1 340
  unforced, 57 of 128 regions with non-movable pages, 70 clean against his tree's 86). Size `steer_nm`, `steer_free_pages`,
  `steer_free_blocks` and `steer_wm_region_next` per zone (as `block_free` and the exact index already are), then rerun
  `steer10rdagecaprsv32wmstrictacct-128g` next to `gigaagecap-128g` in one batch (the whole host). The bound has no N in it; the kernel
  that enforces it must cover the zone.
- [ ] **linux-mm drafts for Zi to review and send** (2026-11-04, `drafts/linux-mm/`): the reply to Rik's claiming RFC, answering
  Johannes's "explode the unmovable blocks" on patch 3 with the breach/miss/cost numbers (`2026-11-reply-rik-claiming-series.md`, with
  a table-row reference list and placeholders `<URL-suite>` / `<URL-lean>`), and the drain-first fix as an unsigned upstream patch
  (`0001-mm-page_alloc-drain-LRU-batches-before-scanning-for-.patch`, branch `contig-drain-first`, notes in
  `contig-drain-first-NOTES.md`; boot + post-churn probe on plain v7.3 in `results/p1g-contig/`). Nothing sent; the suite and Lean
  sources need a public URL before the reply goes out.
- [ ] **Send the reply to Rik's claiming series** (marked 2026-11-18, Zi; `drafts/linux-mm/2026-11-reply-rik-claiming-series.md`):
  the draft of 2026-11-04 predates `22`, `26` and `27`, so before it goes out: (a) fill `<URL-suite>` / `<URL-lean>`; (b) restate the
  production form as v2 (`27`: patches 1–12 + 15 with the watermark accounting on) and answer the requester-cost side of the thread
  with `26` §6.1 / `27` §7 — same containment, THP fallback 4.15 → 0.03 % and allocation stalls 0.007× at 64 GiB, the kernel's own
  defrag_mode balance loop doing the work; (c) ~~state the reserve as a fraction of the region, not a constant~~ — superseded 2026-11-19 by
  `30` §7: keep r an absolute count of whole pageblocks (32); the 765 GiB vacuity of `22` §6 is the proved bound's slack (worst case
  one claim per r blocks across regions, which the fill-tainted-first pick never does), measured boot + 0 / + 1 at every size, and a
  2.4× reserve costs the movable side at both sizes for the same count; say so, and that a tighter refinement is the proof item;
  (d) mention the fallback path `26` §2.1 found unguarded (a movable request with empty Movable lists reached the typed fallback with
  no reserve check — the same class of hole his patch 4 closes on the non-movable side), now a property of the code and one fewer
  assumption in `Refinement.lean`; (e) the release-path note of `17` §2.4 — the reachability analysis, the one-line attachment to
  the poll, and that it buys nothing on these mixes. The drain-first patch goes separately and stays unsigned until Zi signs it. Nothing is sent by a
  session.

## From the hierarchical contract (`findings/25`, 2026-11-04) — two-level prototype in `findings/33` (2026-12-08)

- [x] **Decide the per-level reserve profile before any code** *(decided 2026-12-08, `33` §1: (r_0, r_1, r_2) = (K_0, K_1, 32), lower reserves at K; the mixing control r_1 = 8 measured in both mixes and no better on any containment count)*: the composed bound is the product of the reserves (`25` §6.1); with
  `r_0 = 4` of 16 and `r_1 = 4` of 32 a tainted 512 MiB unit is guaranteed only 2 MiB of non-movable peak against today's 64 MiB.
  Pick which per-level bound each target workload needs (2 MiB THP: the level-1 bound; 1 GiB: the level-2 bound) and set the
  lower reserves at `K` unless mixing below is wanted; the theorem says what each setting buys.
- [x] **A kernel prototype of the two-level form on v7.3** *(done 2026-12-08, `33` §3–§5: `steer-hier` patches 20–22, kernel `hier`; fast path measured first; 8 GiB pilot and 3 h production mix against v2 in one batch. The level-1 redirect was not a precondition in the event: a refused request spills to the next zone. The 64 GiB pair is not run — see the new item below)* (pageblock = 64 KiB as the smallest level, the 2 MiB block as the middle
  level, the 1 GiB region unchanged as the top): per-level `steer_nm[]` / wholly-free counters and a wholly-free-child bitmap per
  tainted unit, the bottom-up entry-level search, whole-run relabelling of the chain a claim opens (Rik's rule, `25` §4.2), and the
  up-chain movable check — riding on block ownership or on a cached per-unit flag (`25` §4.3). Measure the fast-path cost first,
  with the one-level production form in the same batch; "redirect, not fail" (above) is a precondition.
- [x] **The relabel gate** *(done 2026-12-08, `33` §3.4: bits 4 and 8 of `vm.steer_h`; `relabel_ok_j`, `relabel_refused_j`, `relabel_ungated`, `merge_taint_refused`, `merge_cleared`; exercised lightly — at most 6 relabels and 2 refusals per run)* (`25` §6.2): a tainted unit whose last non-movable content died stays labelled until its parent has slack
  or its movable content is evacuated; count the refusals (the analogue of `viol` per level).
- [x] **The pcp layer at 64 KiB** *(done 2026-12-08, `33` §2: patch 20, the label re-check on the pcp allocation path, chosen over drain-before-relabel on cost; `pcp_stale_* = 0` in every run)* (`25` §6.3): the stale-index hazard of `20` §3.2 at 32× the event rate — drain before relabel or a
  label re-check on the pcp allocation path, as a patch of its own, before any level above it.
- [x] **Per-level watermarks** *(done 2026-12-08, `33` §3.5, §5.6: `vm.steer_wm1_pct`, `vm.steer_wm2_pct`; the level-1 pass packs inside one block so it cannot touch the level-2 reserve. Level 2's fraction works; level 1's pass makes no progress in 96 % of its runs — new item below)* (`25` §4.5): `w_1` wholly free 64 KiB units per tainted block, `w_2` wholly free blocks per tainted top
  unit, as fractions of `K_j` rather than counts (`19` §5); a level-1 pass must not take a block below the level-2 reserve.
- [x] **Lean follow-ups** (`25` §8) *(done 2026-12-08, `33` §7: `HierarchyLiveness.lean`, `HierarchyVariant.lean`, `HierarchyFollowups.lean`; limits in the table's last column)*: liveness per level (not proved at one level either); the "clean and within its own reserve" variant
  of the free count (same theorems, `mixed` redefined, breaches of `11` §3.2 one level down); the converse lifting of a level-0
  `GStep` to an `HStep`; zone-boundary units as boot taint per level.
- [x] **Per-level counters for the measurement rules** *(done 2026-12-08, `33` §3.6: per-level claim, miss, breach and `viol_j` counters, `guest/census_levels.py` for the clean-unit census per level)*: `claim_fresh_j`, `walk_miss_j`, `fresh_reserve_miss_j`, `viol_j` per level, and
  the clean-unit census by `page_owner` per level as the headline (regions opened, not residue, at every level).
- [x] **The 64 GiB pair of the two-level prototype** *(done 2026-12-09, `33` §5.5, batch B1: error terms 0 at both levels; regions
  opened 3 (v2) / 2; clean regions at the end 57 / 58 of 64; clean 2 MiB blocks 30,774 / 30,910 of 32,768; cost +47 % movable
  allocation stalls, 2.4× THP fallbacks, −6.5 % loopback with no level-1 refusal)*.
- [x] **Repeats of the two-level pair at 64 GiB, with a 64 KiB-pageblock control** *(done 2026-12-12, `36` §2.1: three batches, two with the control `steer10rdpb4`; regions opened v2 3 / 3 / 3, prototype 2 / 2 / 2, control 2 / 2; the region, the 31 / 31 probe and the cost are the pageblock's; the middle level adds +119 / +114 clean 2 MiB blocks over the control and keeps the error terms at 0 (control: 40 walk misses once); the −6.5 % loopback is within v2's spread)* (`33` §5.5): one pair so far; the 1 GiB gain is
  one region; 31 / 31 gigantic pages before compaction against v2's 3 / 31 is unexplained; the −6.5 % loopback needs the
  level-1-off arm (and `basepb4`) at this size.
- [x] **A level-0 packing rule and index** *(done 2026-12-12, `36` §5, patch 25 (`vm.steer_h` bit 32): units opened at level 0 −20 % / −31 % over a run, tainted units, clean 2 MiB blocks and clean regions unchanged under profile A, loopback −9 % in a paired bench — not adopted, bit off; fill for the page-volume bound 15.1 of 16 (kernel), 13.5 (`page_owner`))* (`33` §6 item 5): non-movable pages fill labelled 64 KiB units in free-list order (11–14
  of 16 pages per labelled unit); the page-volume form of the level-1 bound carries that measured fill instead of K_0.
- [x] **The level-1 watermark pass needs a per-block movable-page count** *(done 2026-12-12, `36` §4, patch 23 (`vm.steer_wm1_count`): passes 15,330 → 7,939, no-progress share 93 % → 83 %, units freed 1,928 → 2,538, kcompactd 34.0 → 30.3 CPU s against 27.8 without the pass; the pass stays optional)* (`33` §5.6): 96 % of passes without progress, +35 %
  kcompactd CPU for 1,940 units.
- [x] **What a refused level-1 claim costs, and patch 22** *(done 2026-12-12, `36` §3, patch 24: 0.69 µs per refused request (2.0 walks of 346 ns, 5 attempts each); in a zone held dry loopback −18 %, with the stamp −12 % (+17 % over dry, 10 of 12 rounds): patch 22 stays, `vm.steer_h` = 31 recommended as the default. The level-1 redirect is still open)* (`33` §5.3, §5.6): 105 M refused attempts and −8 % loopback in one pilot
  run, 2.3–2.5 M in two others; the dry stamp answers 11 M walks in O(1) but no run yet shows the throughput effect. Count
  requests, not attempts. A level-1 form of the redirect (patches 16/18) would keep the request in its zone.
- [x] **The 64 KiB pageblock's own cost** *(done 2026-12-12, `36` §2 with the control `steer10rdpb4` (v2 at 64 KiB pageblocks, not stock `basepb4`): at 64 GiB the prototype's cost equals the control's (stalls about ×2 over v2); pilot mix at 8 GiB: stalls ÷7 in both; production mix at 8 GiB: control ×8.3 stalls and 8 forced region opens, prototype ×2.6 and 0)* (`33` §5.4): direct-reclaim stalls ÷10 in the pilot mix, ×2.3 in the production mix,
  direct compaction stalls ×2, migration ×0.39, with or without the level-1 rules; control = stock v7.3 with
  `CONFIG_PAGE_BLOCK_MAX_ORDER=4` (`basepb4`, built, not run). Ask it in the form of Johannes Weiner's per-cpu pageblock cache,
  which would also replace patch 20.
- [x] **Shared readers hard-code a 2 MiB pageblock** *(done 2026-12-11, `36` §1: `pageowner_agg.py`, `region_taint.py`, `blockscan.py` and four host readers read the pageblock size; no figure of `33` was affected)* (`region_taint.py`, `blockscan.py`, the snapshot summary): wrong on the `hier`
  kernel; only `census_levels.py` is per level.
- [x] **The unsteered control under the long creep** *(done 2026-12-11, `34` §3: pollution saturates at 9.5 % on `base` as on the steered arms, no THP decay at that level; regions tainted 8 / 6 / 2, clean at the end 0 / 2 / 5 of 8; the decay appears on `steer4` under the growing creep, onset at 20–28 % of blocks polluted, `34` §4.3)* (`24` §4 item 6): `base` (v7.3 unpatched) with the same `longcreep60` tokens, 24 h,
  in one batch with `steer4` — does pageblock pollution grow without bound when no steering packs it, and at what level does the
  THP rate fall (Rik's 74 % → 42 % comparison)? `24` could not separate the arms' THP rates because both carry steering.
- [x] **A growing creep** *(done 2026-12-11, `34` §4: token `grow90`, volume to 2.8 regions' worth; v2 opens ⌈peak/K⌉ = 3 regions, one per region's worth, breaches 0, 11 reserve misses refused; kcompactd 44.9 / 55.0 / 72.2 / 95.1 CPU s/h at 2 / 3 / 4 / 5 tainted regions; requester-side cost confounded with the creep pinning 35 % of memory — new item below)* (`24` §5): lifetimes of days or a rising arrival rate, so that the live non-movable volume keeps growing
  past one region's claimable capacity several times — the volume term taken repeatedly, and the production form's step cost per
  tainted region (`24` §3.5) measured at 3, 4, 5 regions.
- [x] **Step cost per tainted region at constant free memory** *(done 2026-12-12, `36` §7: `longgrow90` with a movable ballast that shrinks as the creep pins memory, two v2 guests, 18 h; no requester-side step per tainted region — unpressured, stalls 0.6–1.2 k/h and THP probe 100 % at 2–5 regions; under constant pressure flat from 2 to 4; kcompactd 50.8 / 61.3 / 54.0 / 45.2 CPU s/h unpressured, about +10 s/h per region under pressure; one pair, no repeat)* (`34` §6): the growing creep pins 35 % of an 8 GiB guest, so direct
  reclaim (0.35 M → 411 M pages/h) and the fallback share at 4–5 tainted regions mix the region count with memory pressure. Repeat
  `longgrow90` in a guest sized so that movable memory stays constant (or with a mix that shrinks with the creep), with repeats.
- [x] **The strict refusal's THP bursts** (`24` §3.2) *(decided 2026-11-19, `28` §6: per-request counters on a debug kernel — a refused
  task counted once at completion by order class and outcome — read 1 752 refused `hi` requests per hour on the 64 GiB production mix
  under v2, 70 per hour failing, of which at most 2 in 3 h were THP faults (vmstat; the rest large-folio page cache retrying smaller);
  no v2 run showed the burst (six 3 h churns, one under a 128-fault sampler every 300 s, THP success 1.000 in all 36 samples). A
  refused `MADV_HUGEPAGE` fault already runs direct compaction before falling back, by its gfp; the first form's faults came out
  empty because the suitability test saw the reserve's blocks, and v2's accounting (patch 15) is the fix — no new compaction step)*: one probe of 129 `MADV_HUGEPAGE` faults got 0 THPs with 2.6 GiB free; count
  such refusals per hour (`mov_refused_strict` is per attempt, not per fault) and decide whether a refused THP fault should fall to
  direct compaction before falling back.

## From the swap runs (`findings/35`, 2026-12-09)

- [x] **Does v2's extra kswapd reclaim become swapping and lost performance once the guest has swap?** (`35`: four same-batch 64 GiB
  pairs against Rik van Riel's tree. Memory-full pilot: +18 % / +36 % anon pages reclaimed, nothing swapped back in during the churn,
  churn work −5 % … +4 % with no consistent sign; aged mix: the extra reclaim stays on page cache; containment unchanged.)
- [x] **A resident, re-touched anonymous working set under v2 with swap** (`35` §6 item 1 → `37`: at 95 % peak anonymous demand v2
  swaps in ×1.8–2.1 as much as Rik's tree, the working set misses 1.4–2.4× as many cold touches, cold p99 1.5–5× higher; other
  work equal in two pairs, halved in one; nothing at 80 %; v2 58–59 clean regions of 64 against 7–20.)
- [x] **Phase 4's swap-in under v2** (`35` §4.4 → `37` §4.2: sixteen runs; the high-anon-share state of the memcg's limit reclaim
  occurs on both kernels, fio unchanged in the pilots. The size of the swap-in in that state on v2, 1.4 M and 2.6 M in two runs, is
  not explained.)
- [x] **Why reclaim scans no anon with zswap enabled** (`35` §4.2 → `37` §4.1, from `mm/vmscan.c`: the stressor's `MADV_PAGEOUT`
  completes synchronously under zswap and never reaches the reclaim counters; with a swap file reclaim finishes it and counts it as
  `pgsteal_anon`. Not confirmed by a dedicated run.)
- [ ] **The pilot at 128 GiB (patch 19), with and without swap** (`35` §2, `32`): needs the whole host; the `34` creep batches hold it
  until 2026-12-11.
- [ ] **A stressor without its own `madvise` page-out** (`35` §3) so that `pswpout` reads reclaim directly; kernels with
  `CONFIG_ZRAM` for a zram variant (zswap stood in).

## From the working-set swap runs (`findings/37`, 2026-12-11)

- [ ] **The W36a collapse** (`37` §3.2, §5 item 1): in one of three v2 runs at 95 % peak anonymous demand 11.5 M movable requests
  walked the whole region index (47 G steps) and found no eligible block; direct reclaim replaced kswapd and the churn's work halved.
  Repeat for its frequency, record per-region free counts at a walk miss, try a cached "no eligible block" verdict and an earlier
  kswapd wake on the reserve-excluded watermark.
- [ ] **Why v2's reclaim hits the resident set harder** (`37` §5 item 2) with fewer anonymous pages reclaimed in total: where the
  working set's pages sit when taken, and whether kswapd or post-refusal direct reclaim takes them.
- [ ] **THP probe p99 of 1.2 ms at the end on v2** in all four pairs of `37` (0.1 ms on Rik's tree and in `35`).
- [ ] **A zswap pair with the working set** (`37` §4.1) to confirm the page-out reading; more base pairs; a key-value store in place
  of the synthetic working set.
