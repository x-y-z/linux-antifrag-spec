# 27 — Production form v2: the watermark accounting of patch 15 joins the form, re-baselined against the first form

Date: 2026-11-09 (runs 2026-11-09/10). Four host batches: V27P (two 8 GiB guests: both forms on the memory-full pilot), V27A (two
8 GiB guests: both forms on the 3 h production mix), P26b (three 64 GiB guests: both forms on the 64 GiB pilot, plus a second run of redirect + accounting), A27 (two
64 GiB guests: both forms on the 64 GiB production mix). Tables: `27-production-form-v2-tables.md`. Kernels: the first form on
`steer10` (patches 1–12 of `steer-wm`), v2 on `steer10rd` (`kernels/steer-rd/`: patch 15 on the patch-12 tip).

## 1. The question

The study's object is a bounded anti-fragmentation mechanism for the page allocator (`AGENTS.md`): a contract between the
allocator and the placement policy, and a proved bound on how far non-movable memory spreads — tainted regions ≤ boot +
⌈peak/r⌉ + misses + breaches, both error terms zero under the strict rules (`10`, `15` §3, `20`). The 1 GiB region is the unit of
measurement. The production form of `14` §5.1 (patches 1–12: steering, the exact index, the reserve of r = 32 whole pageblocks per
tainted region, the strict refusal, the kcompactd watermark, R4) holds the bound on every mix and guest size measured so far; its
remaining cost is the requester's side of the refusal, which `19` §5 and §8 made attributable at 64 GiB and `26` §1 restated. `26`
built patch 15 and measured its three parts in one 8 GiB batch and one 64 GiB batch; its §7 recommended that the **accounting**
(`vm.steer_wm_account = 1`, `vm.steer_refuse_kswapd = 1`) join the form and that the redirect not, and its §9 listed what one batch
could not say: the ratios wanted a second run, the production (aged) mix had not been run, and the accounting alone had never run
at 64 GiB. Zi decided on 2026-11-09 to adopt the accounting. This note does two things: it **defines production form v2** and
restates it where the form is stated, and it **re-baselines v2 against the first form** in same-batch runs on both mixes and both
geometries, to say whether `26` §7's recommendation survives a second run and the mix it had not seen.

## 2. Production form v2

**v2 = patches 1–12 of `steer-wm` + `steer-rd` patch 15, with `vm.steer_wm_account = 1` and `vm.steer_refuse_kswapd = 1`,
`vm.steer_redirect = 0`**, every other sysctl as in the first form: `vm.steer_nonmovable = 65545` (masks 1 + 8 + 65536: steer,
reserve, strict pick), `vm.steer_reserve = 32`, `vm.steer_wm_blocks = 32`, `vm.steer_reserve_strict = 1`, `vm.steer_r4 = 1`. The
series is not renumbered: patch 15 is applied on the patch-12 tip (`41d265e06db9`), and **patches 13 (claim trace events) and 14
(evacuation) are not part of the form** — 13 is instrumentation, 14 stays off by default after `23`. Build stem `steer10rd`;
suite arms `steer10rdagecaprsv32wmstrictacct` (production mix) and `steer10rdpilotcaprsv32wmstrictacct` (memory-full pilot), `-64g`
for the large guest (`guest/suite_wm26.sh`, `guest/suite_big26.sh`; `KERNEL=steer10rd` in the batch spec). `kernels/steer-rd/SERIES.md`
carries the reproduction note; the README, `14` §5.1, `15` §4 and §6, `00` and `AGENTS.md` are restated (§9).

### 2.1 What the accounting changes, and what it does not

Nothing in the contract or the model changes (`26` §8): the accounting is outside `KStep`, which has no reclaim event and no time.
What changes is what the slow path and the daemons see. In the first form the high-order loop of `__zone_watermark_ok()` was
satisfied by any whole free buddy, including a tainted region's reserve blocks that a movable caller may not take, so the zone that
refused a movable whole-block request in the fast path (`steer_mov_pick()` → `-ENOMEM`) looked balanced to `pgdat_balanced()`,
suitable to `compaction_suit_allocation_order()` and finished to `__compact_finished()`; kswapd slept, kcompactd's watermark pass
ran only when `avail` fell, and the requester paid in direct reclaim and direct compaction — at 64 GiB, where the boot region idled
164–172 whole free blocks above its reserve, `pageoutrun` was 0 over a whole memory-full run and 312 M pages were reclaimed directly
(`26` §6). With the accounting, for a caller without `ALLOC_STEER_NM` only a whole free buddy the caller may take — in a clean
region, or in a tainted region above its reserve — satisfies the order check, exactly as the kernel discounts CMA buddies for a
caller without `ALLOC_CMA` and highatomic buddies for one without `ALLOC_HIGHATOMIC`; `pgdat_balanced()`, the compaction tests and
`__compact_finished()` inherit it through the same function. A refusal that found no target wakes kswapd once per jiffy per zone.
The movable rule, the pick, the reserve, R4 and the non-movable side are untouched; the redirect stays off, so a refused request
still fails the zone, and no block of a tainted region is relabelled for movable content.

### 2.2 Lineage

The refusal is this study's rule (`Rules.reserve`, patch 9; `11`): a movable request whose only candidates are reserve blocks is
refused rather than let into the tainted region, which is what makes the breach term zero by enforcement (`ktrace_strict_exact`).
The watermark discount follows the kernel's own treatment of CMA and highatomic pages in `__zone_watermark_ok()` — a class of
free pages the caller may not take does not satisfy the caller's watermark. The kswapd side — hold the node unbalanced for a
whole-block request the movable side cannot serve, reclaim a compaction gap, hand the whole-block problem to kcompactd — is
Johannes Weiner's `defrag_mode` pattern (6.15) and the reclaim-storm fixes that followed it; patch 10 took that pattern for the
watermark (`14` §2), patch 15 takes it for the reserve's per-order view. Rik van Riel's type-follows-content rule is what the
redirect would have applied (claim a wholly free non-movable block for movable content), and it is what v2 does *not* adopt, for
the reason `26` §4 measured: the strict refusal keeps a tainted region's whole free blocks for the non-movable side, which is
Farach-Colton's density invariant inverted (`03`) enforced more strongly than the rule requires, and that extra packing is why the
first form stays far inside boot + ⌈peak/r⌉ (`24` §3: 0 opens in 12.9 h). What this study adds in patch 15 beyond the lineage is the
guard on every path a movable whole-block take has (`mov_guard_refused`), which `Refinement.lean` had assumed (`20` §5 note).

## 3. Method

Four host batches, each with the first form as its control, same-batch comparisons only for cost (`AGENTS.md` rule 3; churn work
varies 2× between batches), containment as exact counts. Regions opened are the kernel's `claim_fresh` (forced); the headline is
clean regions by page_owner; breaches must read 0.

* **V27P** (`host/rd26_batch.sh V27P`, two 8 GiB / 8 vCPU guests 15 s apart, next to P26b's three large guests): `steer10pilotcaprsv32wmstrict/run27`
  vs `steer10rdpilotcaprsv32wmstrictacct/run2` on the memory-full pilot (1 500 s of anon rounds at 40–70 % of RAM with a
  3/8-of-RAM page-cache file). **V27A** (`host/rd26_batch.sh V27A`, two 8 GiB guests): `steer10agecaprsv32wmstrict/run27` vs
  `steer10rdagecaprsv32wmstrictacct/run1` on the 3 h production mix (`age`: 10 800 s of mixed churn at ≈ 25 % headroom, then the
  capped storm and phases 1–6). The four were planned as one batch; the host's cap (8 small-guest equivalents, P26b holding 6) fit a
  pair at a time, and each pair is its own same-batch comparison. All four on `suite_wm26.sh`, the control with patch 15's sysctls
  absent (it is the `steer10` binary).
* **P26b** (`host/big_batch.sh P26b`, three 64 GiB / 16 vCPU guests, launched 2026-11-09 21:55 by a sibling session of this study;
  this note reads its results): `steer10pilotcaprsv32wmstrict-64g/run4` (the control's fourth run on this geometry) vs
  `steer10rdpilotcaprsv32wmstrictacct-64g/run1` — **the accounting alone at 64 GiB, the run `26` §9 named** — plus
  `steer10rdpilotcaprsv32wmstrictrediracct-64g/run2`, a second run of the redirect + accounting arm of `26` §6, on `suite_big26.sh`.
* **A27** (`host/big_batch.sh A27`, two 64 GiB guests): `steer10agecaprsv32wmstrict-64g/run3` vs `steer10rdagecaprsv32wmstrictacct-64g/run1`
  on the 64 GiB production mix (`19` §3's scaling of the aged mix: 10 800 s, anon rounds of 25–50 % of 64 GiB, a 16 GiB page-cache
  file) — the geometry where the refusal's requester cost is attributable with headroom (`19` §5) and the mix `26` §9 could not run.

Host: V27A and A27 waited for room under the cap of 8 small-guest equivalents (P26b held 6, V27P 2); readers `host/rd26_table.py` (main, `--pick`,
`--series`), `host/scale_table.py` (`--main`, `--cost`, `--reserve`, `--probe`), `host/taint_table.py`, `host/probe1g_table.py`;
`host/v27_tables.sh` regenerates the tables file.

## 4. The 8 GiB memory-full pilot (batch V27P): the second run of `26`'s pair

Batch V27P, 2026-11-09 22:14–22:57 UTC, two 8 GiB guests 15 s apart next to P26b's three large guests (host at the cap of 8
equivalents). `26` §4–§5's pair (run26 / acct run1, batch P of 2026-11-06, three other guests on the host) is shown beside it; cost
ratios are within a batch only.

| | first form, run27 | **v2**, acct run2 | ratio | `26`: first form run26 → acct run1 (ratio) |
|---|---|---|---|---|
| fresh claims (forced): churn → end ; region 7 opened at | 0 → **1** ; +1 512 s (the storm) | 0 → **1** ; +1 510 s (the storm) | = | 0 → 1 ; 0 → 1 (+1 516 s) |
| regions label / page_owner: after churn → end, of 8 ; clean regions by page_owner, end (headline) | 3 / 2 → 4 / 3 ; **5** | 3 / 2 → 4 / 3 ; **5** | = | same ; 5 / 5 |
| breaches ; R4 refusals ; overrides ; guard refusals ; walk misses ; `index_check` | 0 ; 0 ; — ; — ; 0 ; ok | **0 ; 0 ; 0 ; 0 ; 0 ; ok** | = | 0 / 0 ; guard 0 |
| non-movable claims in the churn / storm / after, by region (extfrag trace) | 8: 60 / 7: 41 + 8: 73 / 7: 24 | 8: 54 / 7: 57 + 8: 57 / 7: 31 | ≈ | 55 into region 8 in the churn, both arms |
| region 8's whole free blocks at the ten samples | `32T` at 7 of 10, else 42–93 | `32T` at 7 of 10, else 38–67 | ≈ | `32T` at every sample, both |
| strict refusals ; kswapd wakes from refusals ; watermark denials | 202.6 M ; — ; — | 160.8 M ; 114.6 k ; 1.90 M | 0.79× | 178.1 M → 157.5 M ; 116.6 k ; 1.83 M |
| THP faults in the churn: fallback / allocated = share | 16.0 k / 644 k = **2.42 %** | 12.1 k / 655 k = **1.81 %** | **0.75×** | 2.73 → 1.70 % (0.62×) |
| direct reclaim in the churn, `pgsteal_direct` (M) ; `allocstall`, run | **80.0 ; 377.3 k** | **45.4 ; 248.0 k** | **0.57× ; 0.66×** | 72.5 → 43.6 (0.60×) ; 395.9 → 234.3 k (0.59×) |
| direct compaction in the churn: stalls / successes / failures (k) | 214.3 / 49.1 / **165.2** | 141.2 / 60.1 / **81.1** | 0.66× / 1.22× / **0.49×** | 188.8 / 47.0 / 141.8 → 136.0 / 57.5 / 78.4 (0.55×) |
| kswapd reclaim in the churn (M) ; `pageoutrun`, run ; kswapd held unbalanced by the watermark (k) | 410.0 ; 52.2 k ; 529.6 | 471.0 ; 60.4 k ; 471.9 | 1.15× ; 1.16× | 351.5 → 422.4 (1.20×) ; 45.3 → 55.3 k |
| kswapd / kcompactd CPU s in the churn ; kcompactd wakes ; watermark passes | 63.5 / 34.3 ; 11.1 k ; 3 423 | 62.4 / 34.1 ; 8.9 k ; 3 743 | **0.98× / 1.00×** | 69.8 / 35.9 → 66.7 / 35.9 (0.96× / 1.00×) |
| churn work: compiles / cache passes / tree cycles / anon rounds | 22 287 / 2 987 / 505 / 33 | 22 433 / 3 065 / 491 / 33 | +1 % / +3 % / −3 % / = | +0 % / +2 % / +2 % / = |
| THP probe p99 at the end ; 1 GiB probe got of 3 ; memcg OOM kills (phase 4, `oom_kill`) | 160 µs ; 1 ; 5 | 141 µs ; 1 ; 3 | | 82 → 80 µs ; 1 / 1 ; 16 / 16 |

**Containment: the same end state, reached the same way, on both arms and in both batches.** Regions 3, 7 and 8 hold non-movable
content by page_owner at the end, 5 of 8 regions are clean, the churn opens nothing (the 54–60 non-movable claims of the 1 500 s all
land in region 8, which sits at exactly r = 32 whole free blocks whenever the zone is tight), the storm's first order-10 claim opens
region 7 at +1 510–1 512 s on both arms, `mov_breach`, `fresh_reserve_miss`, `nm_refused_strict`, `walk_miss`, the override and the
guard counter all read 0, and `index_check` is `ok` in both zones at the end. The bound's instantiation is boot + 1 by page_owner on
every row, as in every strict run since `11`.

**Cost: the direction of `26` §5 reproduces, with ratios between 0.49× and 0.75× where `26` read 0.55–0.62×.** v2's requesters
reclaim 0.57× the pages directly, stall 0.66× as often, fall back on 1.81 % of THP faults against 2.42 % (0.75×; `26`: 0.62×), and
their direct compactions fail half as often (81 k vs 165 k) while succeeding more (60 k vs 49 k) — at kswapd and kcompactd CPU equal
to the control's (62.4 vs 63.5 s; 34.1 vs 34.3 s), with kswapd reclaiming 15 % more pages in 16 % more balance passes. The 1.90 M
watermark denials and 114.6 k kswapd wakes are the same counts as in run1 (1.83 M, 116.6 k). The THP fallback ratio is the one that
moved between the runs (0.62× → 0.75×): the control's own share moved too (2.73 → 2.42 %) and the arm's spread on this mix is
1.6–2.7 % over nine control runs (`26` §3), so the honest statement is "a quarter to two-fifths fewer fallbacks", not a fixed
ratio. Churn throughput is the same within 3 %. Phase 4's memcg kills (the cgroup's, not the allocator's: `19` §10) are fewer on
v2 in both batches (3 vs 5; 16 vs 16).

## 5. The 64 GiB pilot (batch P26b): the accounting alone engages kswapd without touching the boot region

Batch P26b, 2026-11-09 21:55–22:42 UTC, three 64 GiB / 16 vCPU guests within 40 s of each other (host otherwise idle at launch;
two 8 GiB guests of V27P joined at 22:14). This is the run `26` §6 and §9 named: the accounting alone on the geometry where the
boot-tainted region idles 160–220 whole free blocks above its reserve on the non-movable lists, unreachable by the movable pick.

| | first form (`steer10`, run4) | **v2** (accounting, run1) | redirect + accounting, run2 | first form run3 / redirect + accounting run1 (`26` §6) |
|---|---|---|---|---|
| fresh claims (forced): churn → end ; regions label / page_owner, end ; clean regions by page_owner (of 64, headline) | 3 (3) → 3 ; 7 / 5 ; **59** | 3 (3) → 3 ; 7 / 5 ; **59** | 3 (3) → 3 ; 7 / 5 ; **59** | 3 ; 7 / 5 ; 59 / same |
| breaches (`mov_breach`) ; R4 refusals (`nm_refused_strict` / `nm_walk_refused`) ; overrides ; guard refusals ; `index_check` | 0 ; 0 / 0 ; — ; — ; ok | **0 ; 0 / 0 ; 0 ; 0 ; ok** | 0 ; 0 / **35** ; 0 ; 0 ; ok | 0 ; 0 ; ok / 0 ; 0 ; ok |
| the boot region 61 (`nm_blocks` of 512), end ; its whole free blocks at the samples | 512 ; 159–187 above r | **512 ; 167–223 above r, untouched** | 351 ; relabelled for movable content | 512 / 347 |
| strict refusals ; kswapd wakes from refusals ; watermark denials (`wm_account_denied`) | 23.4 M ; — ; — | 6.1 M ; 19.7 k ; 783 k | 9.2 M ; 22.3 k ; 799 k | 17.2 M / 8.2 M |
| THP faults in the churn: fallback / allocated = share | 135.3 k / 3.12 M = **4.15 %** | 1.2 k / 3.71 M = **0.03 %** | 1.7 k / 3.76 M = 0.05 % | 4.80 % / 0.09 % |
| reclaim in the churn: direct / kswapd (M pages) ; `pageoutrun`, run | **300.9 / 0 ; 0** | **3.2** / 608.1 ; 14.4 k | 4.5 / 557.8 ; 12.6 k | 312.0 / 0 ; 0 / 6.1 / 572.3 ; 12.9 k |
| `allocstall`, run | **1.03 M** | **7.3 k (0.007×)** | 10.1 k | 1.10 M / 14.0 k |
| direct compaction in the churn: stalls / successes / failures (k) | 1 286 / **5.0** / 1 281 | 123 / **108** / 15 | 136 / 114 / 22 | 1 412 / 5.7 / 1 407 ; 157 / 127 / 29 |
| kswapd / kcompactd CPU s in the churn ; kcompactd wakes ; watermark passes ; kswapd held unbalanced by the watermark | 0.0 / 31.5 ; 0 ; 3 ; 18 | 61.0 / **10.1** ; 11.6 k ; 4 ; 4 | 60.0 / 13.7 ; 2.0 k ; 1 076 ; 37.1 k | 0 / 43.3 ; 0 ; 0 / 59.3 / 15.0 ; 1 334 |
| churn work: compiles / cache passes / tree cycles / anon rounds | 24 878 / 360 / 89 / 31 | 25 139 / 396 / 81 / 32 | 25 098 / 400 / 86 / 32 | 26 877 / 386 / 98 / 31 |
| THP probe p99 at the end ; 1 GiB probe got of 31: as is / drain / flush ; `oom_kill`, run | 65 µs ; 31 / 31 / 31 ; 1 | 64 µs ; 31 / 31 / 31 ; 1 | 67 µs ; 31 / 31 / 31 ; 1 | 126 µs ; 31 / 31 / 31 / 62 µs ; 21 / 21 / 31 |

**Containment is identical on the three arms and equal to the control's three earlier runs** (`19` §8, §10, `26` §6): the three forced
claims (the boot and first-round opens), 7 regions by label and 5 by page_owner, 59 of 64 clean, 0 breaches, `index_check ok` in both
zones. On v2 the boot region keeps all 512 of its non-movable blocks and its 167–223 idle whole free blocks sit on the non-movable
lists at every sample, as on the control: **nothing was relabelled, nothing was spent**. The redirect arm's second run relabels 161
of them (512 → 351), as its first run did (→ 347).

**The requester's bill on the first form is reproduced at its worst, and v2 removes nearly all of it.** The control's fourth run
reads as its third: `pageoutrun` 0 over the whole run, 301 M pages reclaimed directly, 1.03 M allocation stalls, 1.29 M direct
compactions of which 5.0 k succeed, THP fallback 4.15 % (run3: 4.80 %). With the accounting, the slow path's balance test is false
whenever the clean regions' whole blocks are gone — 783 k watermark checks found whole blocks only inside the reserve, kswapd was
woken 19.7 k times from refusals and ran 14.4 k balance passes, reclaiming 608 M pages where the control's kswapd reclaimed none
— and the requesters' side went from 301 M to 3.2 M pages reclaimed directly (0.011×), 1.03 M to 7.3 k stalls (0.007×), THP fallback
4.15 → 0.03 %, direct compaction stalls 0.10× with 108 k successes against 5.0 k. kcompactd's own CPU fell (31.5 → 10.1 s: the
11.6 k wakes from kswapd's balance passes replaced the proactive compaction the control was doing) and kswapd's rose from 0 to 61 s
over the 1 540 s churn — 0.25 % of the 16-vCPU guest. The watermark pass itself still barely ran (4 passes; `avail` stays above 32 on
this geometry, `19` §5): what engaged was kswapd's balance test and kcompactd's wake from it, which is the `defrag_mode` pattern. The
strict refusal count fell from 23.4 M to 6.1 M because the pick found clean whole blocks more often (head picks in clean regions
4.3 M → 6.2 M of 28.8 M → 14.1 M picks). Churn throughput is the same (+1 % compiles, +10 % page-cache passes).

**This is the prediction of `26` §6 confirmed**: the accounting alone reaches the end state the redirect + accounting arm reaches —
the same containment, THP fallback 0.03 % against 0.05 %, stalls 7.3 k against 10.1 k, direct reclaim 3.2 M against 4.5 M — without
converting a single block of the boot region. The redirect is not needed on large guests for the requester's bill, and what it costs
(the region's non-movable pool, `26` §4) is not paid.

**Two readings on the redirect arm's second run**, for the record: it reproduces its first (THP fallback 0.05 % vs 0.09 %, stalls
10.1 k vs 14.0 k, 277 redirected claims vs 125 + 267) and the 1 GiB probe's as-is pass is 31 of 31 this time (21 of 31 in run1), so
`26` §6's as-is drop was one run's reading. And its non-movable side's two-ended walk missed 35 times (`walk_miss` 35) — the first
non-zero reading of that counter on a strict arm — with every miss refused by R4 (`nm_walk_refused` 35, `fresh_reserve_miss` 0,
`claim_fresh` = `claim_fresh_forced` = 3): patch 12 doing what it was built for, the misses term held at zero by enforcement on the
one arm whose relabels reshuffle the non-movable lists. v2 and the control read 0 / 0.

## 6. The 8 GiB production mix (batch V27A): the mix `26` had not run

Batch V27A, 2026-11-09 22:45 – 2026-11-10 02:03 UTC, two 8 GiB guests 15 s apart next to A27's two large guests (host at 6 of 8
equivalents). The first form's cost on this mix was measured against the control in `14` §3 (THP fallback at the control's 0.05 %,
direct reclaim and stalls at or below the control's, kcompactd 189–191 s per 3 h); this is the accounting's first run on it, so
there is no earlier ratio to reproduce. The question is whether the accounting keeps the containment and dynamics of `14` §3.1 at
25 % headroom, where the slow path rarely serves a movable whole-block request, and what it does to the daemons there.

| | first form, run27 | **v2**, acct run1 | ratio |
|---|---|---|---|
| fresh claims (forced): churn → end ; region 7 opened by | 0 → **1** ; the storm's first order-10 claim (`stress-ng-dentr`, +50 s) | 0 → **1** ; the storm's first order-10 claim (`jbd2/vda-8`, +42 s) | = |
| regions label / page_owner: after churn → end, of 8 ; clean regions by page_owner, end (headline) | 3 / 2 → 4 / 3 ; **5** | 3 / 2 → 4 / 3 ; **5** | = |
| breaches ; R4 refusals ; overrides ; guard refusals ; walk misses ; `index_check` | 0 ; 0 ; — ; — ; 0 ; ok | **0 ; 0 ; 0 ; 0 ; 0 ; ok** | = |
| non-movable claims in the churn / storm / after, by region (extfrag trace) | 8: 52 / 7: 39 + 8: 82 / 7: 12 | 8: 53 / 7: 29 + 8: 82 / 7: 14 | ≈ |
| region 8 at exactly r whole free blocks (`32T`) at the twelve samples ; otherwise | 6 of 12 ; 33–132 | 6 of 12 ; 33–93 | = |
| strict refusals ; share of movable whole-block picks ; kswapd wakes from refusals ; watermark denials | 253.3 M ; 95.2 % ; — ; — | 240.0 M ; 95.0 % ; 278.6 k ; 3.30 M | 0.95× |
| THP faults in the churn: fallback / allocated = share | 2 453 / 5.10 M = **0.048 %** | 289 / 5.15 M = **0.006 %** | **0.12×** |
| direct reclaim in the churn, `pgsteal_direct` (M) ; `allocstall`, run | 0.54 ; **3 739** | 0.57 ; **1 300** | 1.05× ; **0.35×** |
| direct compaction in the churn: stalls / successes / failures (k) | 21.0 / 17.5 / 3.46 | 20.2 / 17.7 / 2.47 | 0.96× / 1.01× / **0.71×** |
| kswapd reclaim in the churn (M) ; `pageoutrun`, run ; kswapd held unbalanced by the watermark (k) | 4.05 ; 561 ; 10.1 | **17.80 ; 2 355** ; 16.5 | **4.4× ; 4.2×** |
| kswapd / kcompactd CPU s in the churn ; kcompactd wakes ; watermark passes | 0.5 / 183.1 ; 71 ; 21 371 | 2.2 / 184.3 ; **1 309** ; 22 142 | 4.4× / **1.01×** |
| churn work: compiles / cache passes / tree cycles / anon rounds | 143 139 / 29 187 / 3 457 / 239 | 141 517 / 29 045 / 3 470 / 239 | −1 % / −0.5 % / +0.4 % / = |
| THP probe p99 at the end ; 1 GiB probe got of 3 ; memcg OOM kills (phase 4, `oom_kill`) | 79 µs ; 1 ; 10 | 87 µs ; 1 ; 17 | |

**Containment: identical, and the same as every strict run of this mix since `11`.** The 3 h churn opens nothing on either arm —
its 52–53 non-movable claims all land in region 8, which sits at exactly r whole free blocks at half the samples and is never taken
below it — the storm's first order-10 claim opens region 7 within its first minute on both (the +1 of boot + 1), 5 of 8 regions
have no non-movable content by page_owner at the end, `mov_breach`, `nm_refused_strict`, `walk_miss`, the override and the guard
counter read 0 and `index_check` is `ok` in both zones. Where region 8's whole free blocks go between r and 132 over the three
hours is the churn's own rhythm (the sampler catches the anon rounds at different points on the two guests); the floor is the same.

**Cost: at 25 % headroom the first form's requester bill is already small (`14` §3.2), and the accounting takes most of what is
left — by handing it to kswapd.** THP fault fallback 0.048 → 0.006 % (the control's own share on this mix is 0.05–0.09 %, `24` §3:
v2 is below the control), allocation stalls 0.35×, failed direct compactions 0.71× (successes equal), direct reclaim unchanged at
0.5–0.6 M pages. What pays is kswapd: 3.30 M watermark checks denied, 278.6 k wakes from refusals, 2 355 balance passes against
561, **17.8 M pages reclaimed by kswapd against 4.0 M (4.4×)** at 2.2 s of CPU against 0.5 over the 10 800 s churn — 0.003 % of the
8-vCPU guest — and kcompactd woken 1 309 times from those passes against 71, at kcompactd CPU unchanged (184 vs 183 s: on this mix
kcompactd's time is the watermark pass, 22.1 k against 21.4 k passes, `14` §3.3). This is the shape Johannes Weiner's `defrag_mode`
storm fixes were about — the balance test is false more often and kswapd reclaims a compaction gap each time — and the counters say
it stays bounded here: the passes are 4× the first form's, not 100×, the reclaimed pages are the churn's quarter-of-RAM page-cache
file, which the mix drops every round anyway, and throughput is the same within 1 %. The end-of-run THP probe reads 87 against 79
µs and phase 4's memcg kills (the cgroup's, not the allocator's: `19` §10) 17 against 10; both are one run's readings on a counter
with a wide spread (`19` §10: 17 kills in 3 h on the first form at 64 GiB, none on the control), and the kswapd ratio is the one
number of this pair that wants a second run before it is quoted (`TODO.md`).

## 7. The 64 GiB production mix (batch A27): `19` §5's attributable cost is gone

Batch A27, 2026-11-09 22:49 – 2026-11-10 02:20 UTC, two 64 GiB / 16 vCPU guests 15 s apart (host at 6 of 8 equivalents with V27A).
This is the geometry where `19` §5 made the first form's requester cost attributable with 16 GiB free: 2.96 M pages reclaimed
directly, 32 k failed direct compactions and 17 memcg kills in 3 h where the control had none, because the watermark's unit of 32
whole blocks is never crossed on a 61-region zone with headroom (0 passes), so neither the pass nor kswapd ever ran and the
refusal's -ENOMEM fell through to a slow path that saw a balanced zone.

| | first form, run3 | **v2**, acct run1 | ratio |
|---|---|---|---|
| fresh claims (forced): boot → churn → end ; opened beyond boot | 2 (2) → 2 → 2 ; **none** | 2 (2) → 2 → 2 ; **none** | = |
| regions label / page_owner, end, of 64 ; clean regions by page_owner: all / `ZONE_NORMAL` (headline) | 6 / 4 ; **60 / 58** | 6 / 4 ; **60 / 58** | = |
| non-movable claims in the churn / storm / after, by region (extfrag trace) | 61: 146 / — / — | 61: 146 / — / — | = |
| breaches ; R4 refusals ; overrides ; guard refusals ; walk misses ; `index_check` | 0 ; 0 ; — ; — ; 0 ; ok | **0 ; 0 ; 0 ; 0 ; 0 ; ok** | = |
| the boot region 61 (`nm_blocks` 512): whole free blocks above its reserve after the churn (uncapped − held, Normal) | 205 − 33 ≈ 172 | 206 − 33 ≈ 173 | = |
| strict refusals ; share of movable whole-block picks ; kswapd wakes from refusals ; watermark denials | 476.2 k ; 1.14 % ; — ; — | **8.3 k ; 0.02 %** ; 1 421 ; 211.8 k | **0.017×** |
| THP faults in the churn: fallback / allocated = share | 6 342 / 22.60 M = **0.028 %** | **9** / 22.62 M = **0.00004 %** | **0.001×** |
| direct reclaim in the churn, `pgsteal_direct` (M) ; `pgscan_direct` (M) ; `allocstall`, run | **1.68 ; 1.93 ; 10 003** | **0.017 ; 0.02 ; 76** | **0.010× ; 0.010× ; 0.008×** |
| direct compaction in the churn: stalls / successes / failures (k) | 27.3 / **0.42** / **26.9** | 13.2 / **12.7** / **0.46** | 0.48× / 30× / **0.017×** |
| kswapd reclaim in the churn (M) ; `pageoutrun`, run ; kswapd held unbalanced by the watermark | 0 ; 0 ; 0 | 5.90 ; 162 ; 0 | |
| kswapd / kcompactd CPU s in the churn ; kcompactd wakes ; watermark passes (`avail` after the churn, of 29.8 k blocks) | 0.0 / 18.1 ; 0 ; 0 (28 506) | 2.5 / 17.9 ; 155 ; 1 (28 813) | — / **0.99×** |
| `pgmigrate_success`, run (M) ; churn work: compiles / cache passes / tree cycles / anon rounds | 4.32 ; 189 916 / 4 382 / 561 / 232 | 4.24 ; 192 233 / 4 404 / 560 / 233 | +1 % |
| THP probe p99 at the end ; 1 GiB probe got of 31: as is / drain / flush ; memcg OOM kills, run | 62 µs ; 31 / 31 / 31 ; 3 | 64 µs ; 31 / 31 / 31 ; 1 | |

**Containment: identical, and equal to `19` §5's.** The two forced claims are boot's (`claim_fresh` reads 2 at the boot snapshot on
both and never moves); the trace shows 146 non-movable claims in 3 h, every one into the boot region 61, none in the storm or after;
6 regions by label and 4 by page_owner at the end, 60 of 64 clean, 58 of the 61 `ZONE_NORMAL` regions; zeros on every error counter,
`index_check ok`. The bound is instantiated at boot + 0 on both arms. Region 61 keeps ≈ 172 idle whole free blocks above its
reserve on the non-movable lists on both: nothing is relabelled, and the non-movable side's pool is as whole as the first form
keeps it.

**Cost: the bill `19` §5 attributed to the refusal is removed, and the watermark pass is not what removes it.** The first form's
third run reads as its first (`19` §5): 1.68 M pages reclaimed directly (then 2.96 M), 26.9 k failed direct compactions of 27.3 k
(then 32 k), 10.0 k stalls, THP fallback 0.028 %, 3 memcg kills (then 17), kswapd never run, 0 watermark passes with `avail` never
below 28.5 k of 29.8 k blocks. With the accounting the pass still does not run — one pass; the 32-block unit is still never
reached at this size, which is the open item of `19` §5 as stated — but the kernel's own balance test does: 211.8 k watermark
checks denied, 1 421 wakes from refusals, 162 balance passes reclaiming 5.9 M pages at 2.5 s of kswapd CPU over 10 800 s (0.001 %
of the 16-vCPU guest), 155 kcompactd wakes at kcompactd CPU unchanged (17.9 against 18.1 s). The requester's side then reads as the
control's: 17 k pages reclaimed directly (0.010×), 76 stalls (0.008×), 458 failed direct compactions (0.017×) with 12.7 k successes
against 422, 9 THP fallbacks in 22.6 M faults, one memcg kill. Strict refusals fall from 476 k to 8.3 k because the pick finds
clean whole blocks that kswapd and kcompactd made (clean-region head picks 32.0 → 32.2 M of 41.6 → 41.4 M picks; the refused share
1.14 → 0.02 %). Throughput +1 %; the 1 GiB probe takes 31 of 31 as is on both.

What this says about `TODO.md`'s "watermark's unit" item (`19` §5): the accounting makes the kernel's balance test carry the
reserve's per-order view on a zone where the pass's unit is never crossed, so the requester's bill no longer waits on that
decision; what is left of the item is whether kcompactd should keep a *share* of a large zone whole proactively, which is a
daemon-budget question, not a requester-cost one.

## 8. Reading and recommendation

1. **`26` §7's recommendation survives the second run and the mix it had not seen; production form v2 stands.** In four same-batch
   pairs — the memory-full pilot and the 3 h production mix, each at 8 GiB and at 64 GiB — v2 reaches the first form's end state by
   the first form's route: the same regions opened at the same moment by the same kind of request (region 7 at the 8 GiB storm's
   first order-10 claim; nothing beyond boot at 64 GiB), the same label, page_owner and clean-region counts (5 of 8; 59 and 60 of 64),
   `mov_breach` 0, `nm_refused_strict` 0, `mov_guard_refused` 0, `walk_miss` 0 on every v2 run, `index_check ok`. The bound's
   instantiation is unchanged: boot + 1 at 8 GiB, boot + 0 at 64 GiB, misses and breaches zero by enforcement.
2. **The requester's remaining bill, re-baselined** (v2 / first form, each pair within its batch):

   | pair | THP fault fallback share | direct reclaim | `allocstall` | failed direct compactions | kswapd reclaim | kswapd CPU | kcompactd CPU |
   |---|---|---|---|---|---|---|---|
   | 8 GiB memory-full pilot (V27P; `26` §5's pair, second run) | 2.42 → 1.81 % (0.75×; `26`: 0.62×) | 0.57× (`26`: 0.60×) | 0.66× (0.59×) | 0.49× (0.55×) | 1.15× | 0.98× | 1.00× |
   | 64 GiB memory-full pilot (P26b) | 4.15 → 0.03 % | 0.011× | 0.007× | 0.012× | 0 → 608 M | 0 → 61 s | 0.32× |
   | 8 GiB production mix (V27A) | 0.048 → 0.006 % (0.12×) | 1.05× | 0.35× | 0.71× | 4.4× | 0.5 → 2.2 s | 1.01× |
   | 64 GiB production mix (A27) | 0.028 → 0.00004 % | 0.010× | 0.008× | 0.017× | 0 → 5.9 M | 0 → 2.5 s | 0.99× |

   At 8 GiB the pilot's ratios moved between the runs (0.55–0.62× → 0.49–0.75×) and the production mix's bill was small to begin
   with; at 64 GiB, on both mixes, the bill the first form had been paying for the refusal — the one `19` §5 and §8 made
   attributable — is gone to two decimals, with the boot region's pool untouched. The honest statement for the small guest is "a
   quarter to half fewer stalls, fallbacks and failed compactions"; for the large guest it is "the control's requester side".
3. **Where the work went, and the storm question.** On every pair kswapd's balance passes rose (pilot 1.16× at 8 GiB, 0 → 14.4 k at
   64 GiB; production mix 4.2× at 8 GiB, 0 → 162 at 64 GiB) and kcompactd's CPU did not (1.00×, 0.32×, 1.01×, 0.99×). kswapd's CPU is
   the first form's on the 8 GiB pilot and 2–61 s per run elsewhere, 0.003–0.25 % of the guest. This is Johannes Weiner's
   `defrag_mode` territory — a balance test that stays false while the daemons cannot make a compaction gap is what his reclaim-storm
   fixes bounded — and the data here are the bound holding: the passes scale with the denials, the reclaim is the churn's page cache
   (the production mix drops its quarter-of-RAM file every round), and throughput is equal within 1–3 % on every pair. The one
   number that wants a second run is the 8 GiB production mix's 4.4× kswapd reclaim; it is 17.8 M pages in 3 h at 2.2 s of CPU.
4. **What v2 does not change.** The redirect stays off (`26` §7 item 2 and §6.1; §5 here: the accounting alone reaches the better
   state at 64 GiB without spending the boot region). The region count, the contract and the model are the first form's (`26` §8;
   §2.1 here). `19` §5's "watermark's unit" item stays open as a daemon-budget question (§7), and `26` §7 item 3's redirect variants
   stay filed.
5. **For the model.** Nothing changes (`26` §8): the accounting and the kswapd wake are outside `KStep`, which has no reclaim event
   and no time. What the five v2 runs add is that `KRules.strict`'s coverage of the fallback path, which `Refinement.lean` had
   assumed, is enforced by the guard on every path and read 0 refusals on every run (`20` §5 note, 2026-11-09) — the `mov_breach 0`
   of the first form was the truth, not only the counter's view.

## 9. What was restated, and where

The production form is stated in six places; each now carries v2 with a 2026-11-09 date, the first form kept as its control:

* `repos/AGENTS.md`, Deliverables: the series is patches 1–15; v2 = 1–12 + 15 with the accounting on; 13–14 not part of the form.
* `findings/14` §5 item 1 (the first statement of refusal + watermark): a dated addendum defining v2 and its re-baseline.
* `findings/15` §4 (a row for patch 15 in the prototype table), §6 (a dated addendum), §8 item 19 (adopted as v2).
* `findings/00-overview.md`: headline 13 amended; a row for this note in "Where each piece lives".
* `experiments/quick-suite/README.md`: the production-form paragraph (first form, then v2 with its arms, drivers and sysctls); the
  `redir` / `acct` / `kwake` token row and the `steer-rd` kernel row.
* `experiments/quick-suite/kernels/steer-rd/SERIES.md`: the v2 reproduction note (patch 15 on `41d265e06db9`, stem `steer10rd`, arms,
  `KERNEL=steer10rd`).
* `findings/20-model-refinement.md`: a dated note that the relabel-clause coverage item is closed by code (`26` §8), the Lean sources
  unchanged. `TODO.md`: "Make the accounting the default" closed; the second-run note and the "watermark's unit" annotation filed.

## 10. Limitations

* One run per pair for V27A, A27 and the accounting alone on the 64 GiB pilot (P26b); the 8 GiB pilot pair is the second run of
  `26` §5's. Cost ratios are same-batch; the 8 GiB production mix's kswapd 4.4× and its 17 against 10 memcg kills are single
  readings.
* The four 8 GiB guests were planned as one batch and ran as two pairs under the host's cap (V27P beside P26b's three large guests,
  V27A beside A27's two); each pair is a same-batch comparison, the two pairs are not one. P26b was launched by a sibling session of
  this study and is read here from the shared results tree; its interpretation in `26` §6.1 is that session's and agrees with §5.
* The redirect + accounting arm's second run (P26b) is reported in §5 for the record only; it is not part of v2. Its `walk_miss` 35
  is the first non-zero reading of that counter on a strict arm, each miss refused by R4.
* `vm.steer_refuse_kswapd` was never run alone; v2 carries both sysctls, and nothing here separates their shares.
* Churn-time latency was not measured (end-of-run THP probe only); phase 2 still runs without `stress-ng --exec` (`14` §8.3).

### 10.1 Addendum 2026-11-19 — the second same-batch pairs of the production mix (`28` §7.1)

Batch V28A (8 GiB: first form `run28`, v2 `run2`, v2 + `lat` sampler `run1`, 02:49–06:07 UTC) and batch A28 (64 GiB: first form
`run4`, v2 `run2`, 04:54–08:16 UTC) repeat §6 and §7 in one host batch each; the tables file carries both pairs in its V27A and A27
sections, and `28` §7.1 has the side-by-side rows.

* **v2's containment is identical on all three new v2 runs**: 8 GiB 0 → 1 forced claim, 3 of 8 by page_owner, 5 clean; 64 GiB
  2 forced boot claims, 6 / 4 of 64, 60 clean; 0 breaches, 0 R4 and guard refusals, `walk_miss` 0, `index_check ok`. The redirect
  arm's `walk_miss` 35 = `nm_walk_refused` 35 (§5, `26` §9) does not recur on any v2 run; it was the redirect's.
* **The first form's 64 GiB run is not identical to its first**: `run4` opened 11 regions in the storm (`claim_fresh` 2 → 13, all unforced,
  `walk_miss` 13; 49 clean of 64 at the end against 60). The first anon round had taken region 61's typed whole free blocks down
  to the reserve, the storm's 37 whole-block picks had to find region 61's Movable-labelled buddies on a 14.6 k-entry list through the
  4096-step walk, 13 missed, and `steer10` (patches 1–10) takes the list head on a miss. The bound holds (4 + 0 + 13 ≥ 15); the
  term is `misses`, the one patch 12 (in v2's kernel, not in `steer10`) sets to zero by refusing. `28` §4.2 traces it; `19` §4 is
  amended. The first form's three earlier 64 GiB runs at 0 opens were the case where the storm's demand fit the typed free space.
* **The readings §10 named as single**: kswapd reclaim **3.1×** (17.8 → 19.5 M pages in 3 h on v2 against 4.0 → 6.2 M; 15.2 M on the `lat`
  run; 2.2–2.6 s of CPU) — the ratio is 3–4× and v2's absolute volume stable: the accounting's balance test at work, not noise.
  Phase 4's memcg kills **15 against 11** (17 against 10): same direction on three v2 runs (13–17) against two first-form runs (10–11), a
  wide-spread counter of the cgroup's, not the allocator's. The requester's bill repeats: 8 GiB THP fallback 0.10× (0.12×), stalls
  0.27× (0.35×), failed direct compactions 0.40× (0.71×); 64 GiB THP fallback 0.03×, stalls 0.04×, direct reclaim 0.05×, failed
  compactions 0.06× (0.008–0.017× in the first pair: `run4` is the first form's worst 64 GiB run on the direct path, v2's `run2`
  slightly worse than its `run1`). kcompactd CPU 0.91× and 0.82× (1.01×, 0.99×); churn throughput equal within 2 %.
* **Against v2, one reading**: the 64 GiB end-of-run hugetlb probe got 24 of 31 before the compaction pass (31 after; `run1` 31 / 31
  before) — seven candidates held a page `test_pages_isolated` could not move at that instant; the clean-region count by page_owner,
  the headline, is 60 as before.
* The `lat` sampler under v2 (36 × 128 huge-page faults during the churn): THP success 1.000 in every sample, 0 sampler fallbacks,
  worst 128-fault total 39 ms — within the first form's `18` §8 envelope (34 ms; control 168 ms with 52 fallbacks), not one batch with
  it. §10's "churn-time latency was not measured" no longer holds for v2.

## 11. Reproduce

```
# kernels: first form = patches 1–12 of kernels/steer-wm/ on v7.3 (stem steer10); v2 = the same + kernels/steer-rd/0015-*.patch
#          on the patch-12 tip 41d265e06db9 (kernels/steer-rd/SERIES.md), stem steer10rd; KERNEL=<stem> in each batch spec
cd experiments/quick-suite
# V27P — 8 GiB memory-full pilot, both forms (2026-11-09 22:14)
sg kvm -c './host/rd26_batch.sh V27P steer10pilotcaprsv32wmstrict:27:2403:7200:steer10:suite_wm26.sh steer10rdpilotcaprsv32wmstrictacct:2:2404:7200:steer10rd:suite_wm26.sh'
# V27A — 8 GiB production mix, both forms (22:45)
sg kvm -c './host/rd26_batch.sh V27A steer10agecaprsv32wmstrict:27:2401:16200:steer10:suite_wm26.sh steer10rdagecaprsv32wmstrictacct:1:2402:16200:steer10rd:suite_wm26.sh'
# P26b — 64 GiB memory-full pilot: first form, v2, redirect + accounting (21:55, sibling session)
sg kvm -c './host/big_batch.sh P26b steer10pilotcaprsv32wmstrict-64g:4:2395:7200:steer10:suite_big26.sh steer10rdpilotcaprsv32wmstrictacct-64g:1:2396:7200:steer10rd:suite_big26.sh steer10rdpilotcaprsv32wmstrictrediracct-64g:2:2397:7200:steer10rd:suite_big26.sh'
# A27 — 64 GiB production mix, both forms (22:49)
sg kvm -c './host/big_batch.sh A27 steer10agecaprsv32wmstrict-64g:3:2405:18000:steer10:suite_big26.sh steer10rdagecaprsv32wmstrictacct-64g:1:2406:18000:steer10rd:suite_big26.sh'
# tables
./host/v27_tables.sh            # → findings/27-production-form-v2-tables.md
python3 -I host/claim_regions.py results steer10agecaprsv32wmstrict steer10rdagecaprsv32wmstrictacct   # claims per region, per phase
```
