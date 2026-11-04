# Triage of the Codex review of 2026-11-03

Four read-only passes (`pass-*.md` beside this file), 49 numbered issues. Every issue was checked against the
files or the raw results before a verdict; the "checked" column says what. Verdicts: **confirmed** (the issue is
real and was fixed or filed), **partly** (real in part; the part is named), **not an issue** (with the reason),
**needs a run** (filed in `TODO.md` with the arm and what the run must show). Fixes are in the commits of
2026-11-03 on `main`: the Lean restatement, kernel patch 11 (`kernels/steer-wm/0011-*.patch`, built as
`/raid/ziy/build/linux-steer11`, not run), and dated errata in `00`, `04`, `08`–`15`, the suite `README.md` and
`TODO.md`. Nothing under `experiments/quick-suite/{guest,host}/` was touched (another session's guests were
running them); the three script issues are filed. No guest was started: the host had six running.

Severity is Codex's; "verdict severity" is the author's after checking.

## Pass A — claims vs evidence (14)

| # | Codex | verdict | checked | action |
|---|---|---|---|---|
| A1 controls keep clean Normal regions | HIGH | **confirmed**, HIGH | `p5-before.taint.json` of every aged/pilot arm, regions with `po_nm_pages == 0` (region 2 absent = clean): `steer4agecap` 0, 2, 2 of 5; `steer7agecaprsv32` 3; both `steer10agecaprsv32wm` (soft) runs 3; v7.3 / patches 1–3 0 | 15 §6, §7; 00 headline 12; 13 §5.3 table (third `steer4agecap` run, watermark rows added) and prose |
| A2 "3 + ⌈3.7⌉ = 7 met with equality" | HIGH | **confirmed**, MEDIUM | 07 §2.1.1: one standalone 240 s storm on the steer kernel, warm pool; boot content at `p0-boot` = 232 MB (`po_nm_pages` sum), so the theorem's peak gives ⌈3.93⌉ = 4, still 7 | 15 §3 row and 00 headline 7 say "consistent with the bound, not measured in the suite" |
| A3 `claim_fresh` is not the `freeNever` quantity | HIGH | **confirmed**, HIGH | 12 §3.2: `claim_fresh` 8, regions opened 2, regions label-clean again; `gtrace_nrTainted_eq` needs `freeNever`, `gtrace_nrTainted_le` holds for any gate | 15 §3 lifetime row, §7; 00 line "holds with room to spare" now the inequality; 12 §3.2 note; TODO (refinement) |
| A4 breach term omits `fresh_reserve_miss` | HIGH | **confirmed**, HIGH | `steer10agecaprsv32wm/run1/snap/pA-aged.txt`: `fresh_reserve_miss 4`, `mov_breach 18053`; `openBreach` in `GStep.alloc`; `escape_breach_clean_full` is one direction | 15 §3 breach row (two counters, kernel crossings vs `movBreach`, how β = 0 follows); 14 §5.2 "exactly when" → "only when"; 00 |
| A5 the lone strict fresh claim is the storm's, not the probe's | HIGH | **confirmed**, MEDIUM (attribution only) | `suite.log`: phase 1 at `up=10843s` / 10885 s / 1539 s, phase 5 at 11868 s; first fresh claim in `extfrag.raw.gz` at 10845.36 / 10886.8 / 1541.0 s by `stress-ng-dentr` | 15 §5 both tables; 14 §3, §4, §5.5 |
| A6 "all were sampling misses" overstated | HIGH | **confirmed**, MEDIUM | `steeragecap/run1/snap/pA-aged.txt` has no forced counter; 08 §2.2 table: run 1 region-5 claim at +2570 s order 9 against §3.2's "within 0.5–3 s, all order 10" | 15 §5 row; 08 §3.2 erratum |
| A7 clean-region fallback counts migrated records | MEDIUM | **confirmed**, LOW | `probe1g_table.py` uses `nonmovable_alloc` without a taint file; `po.json` incl/excl differ only for `basecap` `p5-after-compact` (4 vs 3 regions → 4 vs 5 of 8); base/defrag runs 4–6 lack the excl field | 13 §5.2 note, README pitfall; TODO (host script, not editable now) |
| A8 cross-batch pilot cost ratios | HIGH | **confirmed**, MEDIUM | 14 §4 says the pilot controls and patch-9 runs ran "at other times"; 14-tables: patch-9 stalls 178 k–1.97 M, watermark-strict 241 k, so "3–8× below" fails for one run | 15 §6 and 14 §4 marked descriptive with the actual ranges; TODO same-batch pilot |
| A9 "< 1.5 %" overbroad; 11 §4 cells swapped | HIGH | **confirmed**, MEDIUM | 14-tables: compiles 127.8–131.3 k (±1.5 %), cache passes 26.1–27.0 k (3 %), tree cycles 2 836 vs 2 911–3 043 (+2.6–7.3 %); 11 table gives the control 137 k and strict 88 k, the raw logs the reverse | 15 §6, 00 headline 10, 14 §3; erratum block in 11 before §5 |
| A10 strict/soft CPU mixed; "0 s" for unmeasured | MEDIUM | **confirmed**, MEDIUM | 14-tables: strict 189.0 / 190.9 s, soft 198.5 / 212.8 s; patch-9 CPU "—"; pilot strict kcompactd 39.5 s + kswapd 52.2 s over 1 500 s × 8 vCPU = 0.33 % / 0.77 % | 15 §6 and tables ("not recorded"), 00 headline 13, 14 §4 and §5.3 |
| A11 THP-fallback denominators | MEDIUM | **confirmed**, MEDIUM | `pA-aged.txt`: 549 410 / 3 980 186 = 13.8 % of successes, 12.1 % of attempts; the pilot's 28–52 % already used attempts | 15 §5 column header and strict row (12.1–13.0 %), 14 §5.1 |
| A12 "exactly r at every sample" | MEDIUM | **confirmed**, LOW | age samples, `zone Normal region_free_blocks`: wm-strict 32T in 5–7 of 12 samples, 33–64t otherwise; patch-9 pilots dip to 29–31T (non-movable claims using the reserve, `mov_breach` 0) | 15 §6, 14 §4 |
| A13 08 arms have churn-phase data | MEDIUM | **confirmed**, LOW | `pgsteal_direct` p0 → pA: base 1.62 / 1.44 M, steer 1.77 / 1.78 M; `thp_fault_fallback` 2.8–2.9 k / 2.6–2.7 k of 5.1–5.3 M | 15 §5 rows for v7.3 and patches 1–3 |
| A14 sample-size caveats and "nothing visible" | MEDIUM | **confirmed**, LOW | pilot watermark arms have one run each; THP p99 is an end-of-run probe | 15 §5 caveat, §6 wording ("as far as the churn counters and the end-of-run probe show"); 00 headline 13; TODO churn-time latency |

## Pass B — proofs vs prose (11)

| # | Codex | verdict | checked | action |
|---|---|---|---|---|
| B1 strict kernel does not enforce `Rules.reserve.openFresh` | HIGH | **confirmed**, MEDIUM | patch 5 (`fresh_reserve_miss` then the old rule), patch 7 (whole blocks, escape kept), patch 9 (movable pick only); `fresh_reserve_miss 0` in every strict run (14 §3, 11) | 15 §3 ("read zero, not forced to zero"), 11 §5.1, 04 §9; TODO R4 on the non-movable side |
| B2 page slot → block slot is not a refinement | HIGH | **partly**: the mapping is informal and the prose said more | `MState` slots vs patch 7's fragment cost 0; 12 §3.1 "as `Complete` says it must be" | 15 §3 states the assumed mapping and that no refinement exists; 12 §3.1 reworded; TODO refinement |
| B3 `mov_breach` counts a different crossing than `movBreach` | HIGH | **confirmed**, MEDIUM | kernel: free whole blocks from ≥ r to < r by a movable alloc = a violation of `Rules.reserve.mov` (`live + mov + 1 + r ≤ K`); Lean `movBreach`: `mov` crossing `K − r`, weaker; both per crossing | 15 §3: the kernel counter is a crossing of rule (i), zero crossings ⇒ `Rules.reserve` trace ⇒ β = 0; in escape runs an upper proxy |
| B4 walk miss after an exact index | HIGH | **confirmed**, MEDIUM | patch 4 `steer_pick`: `walk_miss` then `get_page_from_free_area`, `*forced = false`; `walk_miss 0` in every run (00, 12) | 15 §3 sampled row, 12 §3.1, 04 §9, 11 §5.1; TODO (defer instead) |
| B5 peak includes the start state's content | HIGH | **confirmed**, LOW (number unchanged) | `Bounded.total_le_peak` on `s₀`; boot content 232 MB | 15 §3 row, 00 headline 7 |
| B6 no-free equality promoted to a counter bound | HIGH | **confirmed** (= A3) | as A3 | as A3 |
| B7 compaction check advisory | MEDIUM | **confirmed**, MEDIUM | patch 8: unlocked, after `ignore_block_suitable`, not order-sized | **patch 11**: check before the bypass, order-sized, repeated under `zone->lock` in `isolate_freepages_block()` (not for `alloc_contig`); 11 §5.1 |
| B8 `TypeFollowsContent.Step` is not "Linux.Step with two rules replaced" | HIGH | **confirmed**, HIGH (for the docstring and 00's claim; the proved theorem was true of the relation as stated) | the `base` guard excludes `claimBig` from a Movable list for non-movable requests and admits the old `claimBlock` for movable ones | **Lean**: the relation is now spelled out as `Linux.Step` with exactly `claimBlock` and `steal` replaced (`pcpBulk` refills through the patched `__rmqueue`); the goal theorem re-proved by cases; `lake build` clean; 00 proof-status row |
| B9 `hygiene_invariant` is one-step from `WF` | MEDIUM | **confirmed**, MEDIUM | the statement takes `WF z`; `WF` ignores `pcp`; no `WF` preservation theorem exists | `LinuxHygiene.lean` header rewritten to say exactly this; 00 proof-status row; TODO trace-level hygiene |
| B10 "exactly when" / "by exactly that number" | MEDIUM | **confirmed**, LOW | `escape_breach_clean_full` is an implication; `escape_bound_fails` is a witness | `taint_bound_escape` docstring; 10 §3b; 14 §5.2 |
| B11 stale hygiene header | LOW | **confirmed** | header said "proved for the non-merging case" | header rewritten |

## Pass C — kernel patches (13)

| # | Codex | verdict | checked | action |
|---|---|---|---|---|
| C1 debugfs histogram writes past `hist[6]` | HIGH | **confirmed**, MEDIUM (debugfs read, not on this config: pageblock order 9 → index ≤ 4) | `1 + f / 128` with `pageblock_nr_pages` 1024 gives 8 | **patch 11**: buckets by quarters of `pageblock_nr_pages` |
| C2 hotplug calls `__init` memblock; growth not resized | HIGH | **confirmed**, MEDIUM (`CONFIG_MEMORY_HOTPLUG=y` in the kdev config, never exercised) | `init_currently_empty_zone` is `__meminit`, called from `move_pfn_range_to_zone`; `memblock_alloc_or_panic` is `__init` | **patch 11**: `__ref` helper, atomic slab allocation after boot, NULL disables; growth documented as unsupported |
| C3 strict mode keeps the `fresh_reserve_miss` and walk-miss escapes | HIGH | **confirmed** (= B1, B4) | as B1/B4 | prose; TODO R4 |
| C4 reserve counts HIGHATOMIC/CMA/ISOLATE buddies | HIGH | **confirmed**, MEDIUM (`CONFIG_CMA=y`; region 3 carries a CMA block; the Normal zone had none) | `steer_free_adjust` ignores `mt` for `steer_free_blocks`; `index_check` recounts the same way | **patch 11**: `mt < MIGRATE_PCPTYPES` in both; effect on the runs: can only lower a tainted region's reading, to be confirmed by the `steer11` run (TODO) |
| C5 compaction check not atomic, not sized, bypassed at min priority | HIGH | **confirmed**, MEDIUM | as B7; `fast_isolate_freepages` `continue` before the limit check | **patch 11** (B7) + rejected entries count against the fast scanner's limit (C7) |
| C6 strict refusal before CMA; no emergency exemption | MEDIUM | **confirmed**, MEDIUM; the livelock was not established by Codex nor by me (retries are bounded; the refusal is invisible to `should_reclaim_retry`, which sees the reserve as unusable via patch 6's deduction and so declares no progress → OOM rather than spin) | `__rmqueue` NORMAL case | **patch 11**: `ALLOC_OOM`/`ALLOC_NO_WATERMARKS` retry without the refusal (`mov_refused_override`), CMA lists tried after a refusal |
| C7 rejected fast-scanner entries bypass the scan limit | MEDIUM | **confirmed**, LOW | loop structure | **patch 11** |
| C8 kcompactd sleeps forever with proactiveness 0; wake rate limit racy | MEDIUM | **confirmed**, LOW (guest default proactiveness 20) | `timeout = MAX_SCHEDULE_TIMEOUT` when proactiveness is 0; back-off expiry wakes nothing | **patch 11**: poll at the default interval while the watermark is on; the race is documented (one spurious wake) |
| C9 `wm_blocks_*` are inventory deltas; walk-miss escape uncounted; "agree by construction" | MEDIUM | **confirmed**, LOW | patch 10 `before`/`after` around `compact_zone` + `drain_all_pages`; the walk-miss soft path | **patch 11** counts the walk-miss escape; 14 §5.4 reworded |
| C10 `steer_nm` width; boot scan without a zone check; initial labels | MEDIUM | **partly**: width and zone check real (not on this config); the initial-label case only matters with `page_group_by_mobility_disabled`, where steering is meaningless | code | **patch 11**: `unsigned int`, `page_zone()` check; mobility-disabled left as is |
| C11 `CONFIG_COMPACTION=n` build failure | MEDIUM | **confirmed** (by reading; `kcompactd_wait` is under `#ifdef CONFIG_COMPACTION`) | `mmzone.h` | **patch 11**: `steer_wm_wake()` body under `#ifdef CONFIG_COMPACTION` |
| C12 README mixes bit positions and masks; `nowm` not in `suite_wm.sh` | MEDIUM | **confirmed**, MEDIUM | README line 44 "bits 1 + 8 + 16"; `suite_wm.sh` `*wm*` matches `nowm` → 32, no `steer_reserve_wm` in `env.txt` | README (masks, `nowm` note), 15 §6, 00 headline 13; script change filed (TODO) |
| C13 intermediate patches' arithmetic | MEDIUM | **confirmed**, LOW (not reachable in the measured configuration) | `(steer_scan + 1) / 2`, `1L << 40` | TODO note; history left as is |

Path-coverage table of pass C: agreed on every row; the "claims/type changes" row was the one I had doubted (buddies
staying listed under an old key after a label change) and the base tree deletes/moves them before relabelling.

## Pass D — methodology (11)

| # | Codex | verdict | checked | action |
|---|---|---|---|---|
| D1 "zero clean Normal regions for every control" | HIGH | **confirmed** (= A1) | as A1 | as A1 |
| D2 page_owner-clean ≠ allocatable | HIGH | **confirmed**, MEDIUM | `steer9agecaprsv32strict/run2/probe/p5-after-compact.p1g.flush.txt`: region 4 fails `test_pages_isolated` on a journal buffer, regions 5, 6, 2 allocated | 15 §6, §7 and 00 headline 12 call it a placement metric and name which clean regions take a page |
| D3 stop class ≠ census of the region | HIGH | **confirmed**, LOW | `probe_1g.py` keeps the first stopping record | 13 §6.4: read with the census, never alone |
| D4 158/158 equality: census after the probe | MEDIUM | **partly**: the equality is reproducible (Codex: 180/180 on the present files); the causal reading needs the caveat | `suite.sh` runs `probe.sh` before `snap.sh` | 13 §5.1 caveat; the diagnosis rests on the kprobe trace, not on the equality |
| D5 `--exec` fix never reached the pilot/wm suites | HIGH | **confirmed**, MEDIUM (identical for all arms; after the churn) | `suite_pilot.sh:127`, `suite_wm.sh:133` still `--exec 2`; SIGILL in every `suite.log` of every aged/pilot arm | 15 §5 caveat, README pitfall, TODO item amended + script change filed (not editable while guests run them) |
| D6 residue conclusions overstated | HIGH | **confirmed**, MEDIUM | `residue/g1/classify.md`: 1 single-category block at `s4`, 8 at `s11` (vmap_area 5); 09 §5: `echo 2` always after `echo 1` | 15 §7 ("no single category cleans more than 5 of 49–55 blocks", "2 after 1", segregation tested by deletion only); 09 §3.4 and §5 |
| D7 allocation-site categories ≠ object identity; observer effect | MEDIUM | **partly**: 09 §5 already says the stack depot is 5 % and not separable; the object-identity point is right | 09 §5 | 09 §5 bullet added |
| D8 `KERNEL=steer10` is a path, not a stem | MEDIUM | **confirmed**, LOW (the runs were made without `KERNEL=`: `kernel.txt` shows the derived path) | `run-arm-wm.sh:31–37` | 15 §9, 14 §7, README; 11 §7 commands get the full path (`run-arm5.sh` does not strip `strict`) |
| D9 "realistic churn" | MEDIUM | **confirmed**, LOW | `research/workloads.md` application tier vs `suite_wm.sh` phase A | 15 §1 "mixed synthetic churn" |
| D10 host THP backing / scheduling not recorded | MEDIUM | **needs a run** (nothing in the record settles it) | `run.sh` has no backing option | 15 §5 caveat; TODO host record per run |
| D11 van Riel quote drops "of non-movable pageblocks"; "head of a free list"; RFC staging | MEDIUM | **confirmed**, LOW | `research/mail/B7-…txt:25–31`; `linux-mm-patchsets.md:1559–1578` | 15 §1 (quote restored, allocator rule stated), 00 headline 6 (stage 1 of the plan) |

## Summary

| severity (Codex) | raised | confirmed or partly | not an issue | needs a run only |
|---|---|---|---|---|
| HIGH | 22 | 22 | 0 | 0 |
| MEDIUM | 25 | 24 | 0 | 1 (D10) |
| LOW | 2 | 2 | 0 | 0 |

After checking, 3 of the 22 HIGHs stay HIGH (A1, A3/B6, B8), the rest are MEDIUM or LOW: real, but the containment
result — zero fresh opens during the churn and boot + 1 at the end in every strict run, zero breaches by the two
counters, the watermark removing the refusal's requester cost within its batch — stands as stated. What changed is
the strength of the surrounding claims: the controls keep 0–3 clean `ZONE_NORMAL` regions, the end-of-run clean
count does not separate strict from the soft watermark (the claim and breach counters do), the theorem is
instantiated per run by counters the kernel reports and does not enforce, the conservative "tainted = boot + fresh
claims" is an assumption the kernel contradicts (it shows the inequality), and the pilot's cost ratios are
cross-batch. Fixed without a run: the Lean restatement (B8–B11), kernel patch 11 (C1, C2, C4–C11, B7), 50-odd prose
corrections. Waiting on a run (TODO): the `steer11` pair, the same-batch pilot, the suite-script fixes and their
control pair, R4 on the non-movable side, churn-time THP latency, the host record, the refinement proof.

## Runs of 2026-11-03/04 (added 2026-11-04)

The items filed above as "needs a run" were run once the host was free (21:41 UTC 2026-11-03 – 01:00 UTC 2026-11-04;
findings/14 §8 and its tables file carry the numbers). Per item, what the triage said the run had to show, and what it showed:

| item | arm(s) | had to show | showed | verdict |
|---|---|---|---|---|
| patch 11 (`steer11`), C1–C11, B7 | `steer11agecaprsv32wmstrict/run1` + `steer10…strict/run4` same batch; `steer11pilotcaprsv32wmstrict/run1` | `index_check ok … bad_slots 0`, `claim_fresh 0 → 1`, `mov_breach 0`, `fresh_reserve_miss 0`, `mov_refused_override 0`, `compact_refused` counted, kcompactd CPU within the batch's spread, no OOM | all of it: `index_check ok`, `bad_slots 0` at every snapshot in both zones; 0 → 1 (forced, phase 1); breaches 0; misses 0; override 0; `compact_refused` 29 162 (production) / 71 936 (pilot); kcompactd 166.9 s against 169.5 / 165.2 s in the batch; no global OOM, no allocation failure (memcg kills inside `fragcg` only, as always); 5 regions with no non-movable content, same as `steer10` | **confirmed: containment unchanged**, as predicted |
| C4 reserve counted HIGHATOMIC/CMA/ISOLATE buddies | same runs | the fix can only lower a tainted region's reading | `ZONE_DMA` region 3 (carries the CMA block): `479t[479]` under patch 10, `456t[478]` under patch 11, `464t[479]` under patch 12 — 15–22 blocks below the whole-block total, the CMA block's 15 free whole buddies among them; clean regions unchanged | **confirmed**, effect as predicted |
| R4 on the non-movable side (B1, B4, C3), patch 12 | `steer12agecaprsv32wmstrict/run1`, `steer12pilotcaprsv32wmstrict/run1` | `fresh_reserve_miss` and `walk_miss` still 0, no failed non-movable allocation, containment unchanged | `nm_refused_strict 0`, `nm_walk_refused 0`, `fresh_reserve_miss 0`, `walk_miss 0` at every reading; `allocstall_normal` 0 (production) / 29 (pilot); no allocation failure in `dmesg`; 0 → 1 claims, 0 breaches, 5 clean regions; kcompactd 165.2 s | **confirmed**: the strict kernel now enforces `Rules.reserve` on both sides, and the enforcement was never exercised on these mixes — the "read zero, not forced to zero" caveat of 15 §3 is closed for patch 12 |
| suite-script fixes (D5, D8, C12, A7) and their control | all ten runs through the fixed `suite_wm.sh` | phase 2 does not move the region counts | tainted-region set identical at the phase-1 and phase-2 snapshots in all ten runs; phase 2 adds 4–22 non-movable blocks inside the already-tainted region | **confirmed** (expected: no change). `nowm` is parsed and recorded but was not run |
| A8 cross-batch pilot cost ratios | wave 2: `steer4pilotcap/run3`, `steer9pilotcaprsv32strict/run5`, `steer10pilotcaprsv32wm/run2`, `steer10pilotcaprsv32wmstrict/run4`, side by side | the pilot's cost ratios in one batch | strict watermark vs control: allocstall 4.9× (323 k vs 65 k), direct compaction 1.5×, direct reclaim 6.6×, kswapd reclaim 1.05×, kswapd CPU 0.74×, kcompactd CPU 2.1×, THP fallback 2.4 % vs 3.4 %; vs patch 9 strict: 5.7× fewer stalls, 20× fewer fallbacks (2.4 % vs 99.5 %), same containment | **resolved**: 14 §4's "7×" is 4.9×, "direct compaction ≈ 2×" is 1.5×, "kswapd reclaim ≈ 2×" is 1.05× in the same batch; the direction of every statement holds |
| D10 host THP backing / scheduling | `host-start.txt` / `host-end.txt` in every run (`host/host_record.sh`) | the host side of each run | guest RAM THP-backed on the host in every run (7 680 MB `AnonHugePages` of 8.4 GB QEMU RSS at the end); host load 1–24 at the starts, 14–49 at the ends, 1–7 guests | **recorded**; the alone-vs-concurrent pair of the strict production arm remains in `TODO.md` |

Not run: the churn-time THP latency probe (A14), the refinement proof (B2–B6), the trace-level hygiene invariant (B9),
`nowm`. After these runs the three HIGHs that stayed HIGH are unchanged (A1 controls keep clean Normal regions — the
control's pilot run again kept 2; A3/B6 the model's relation to the kernel; B8 the Lean relation, restated). The
"instantiated per run by counters the kernel reports and does not enforce" clause of the summary above now applies to
patches 5–11; patch 12 enforces both sides and reports the refusals.
