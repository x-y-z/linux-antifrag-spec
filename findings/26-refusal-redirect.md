# 26 — The strict refusal redirects instead of failing the zone (steer-wm patch 15)

Date: 2026-11-06, §6.1 on 2026-11-09. One host batch of four 8 GiB guests on the memory-full pilot mix (§3–§5), two batches of three
64 GiB guests on the same mix (§6, §6.1); a boot smoke run of the new kernel (§2.4). Tables: `26-refusal-redirect-tables.md`. Kernel: `experiments/quick-suite/kernels/steer-rd/` (patch 15 on the
production form, patches 1–12 of `steer-wm`; build stem `steer10rd`).

## 1. The question

The study's object is a bounded anti-fragmentation mechanism for the page allocator (`AGENTS.md`): a contract between the
allocator and the placement policy, and a proved bound on how far non-movable memory spreads — tainted regions ≤ boot +
⌈peak/r⌉ + misses + breaches, both error terms zero under the strict rules of patches 9 and 12 (`10`, `15` §3, `20`). The 1 GiB
region is the unit of measurement. The production form (`14` §5.1) holds the bound on every mix and guest size measured so far,
and its remaining cost is on the requester's side of the movable rule: a movable request whose only candidates on the Movable
free lists are reserve blocks is **refused** — `steer_mov_pick()` returns `-ENOMEM`, `__rmqueue()` skips the typed fallback, the
request fails in the zone and enters the slow path. `19` §5 and §8 measured what that costs once the guest is large enough to
separate it from everyone's reclaim: at 64 GiB with 16 GiB free, 2.96 M pages reclaimed directly in 3 h and 32 k failed direct
compactions against none on the control; memory-full, THP fault fallback 3.4–3.8 % against the control's 0.44–0.51 %, 231–278 M
pages reclaimed directly, 1.14 M direct-compaction stalls of which 4 k succeeded, and kswapd never woken — `pageoutrun` 0 over the
whole run, because the slow path's balance test finds the zone balanced (`18` §7: `pgdat_balanced()` keeps the node balanced below
the reserve). `24` §3.5 saw the same cost step up when a third region was tainted, and one probe of 129 `MADV_HUGEPAGE` faults get
0 THPs with 2.6 GiB free. `19` §11 and `TODO.md` filed the fix: the refusal should redirect, not fail, and kswapd / kcompactd should
balance on whole free blocks the movable side may use.

The question of this note: **how much of the requester's bill does each half of that fix remove, with the contract intact** —
zero breaches, no clean region opened while a tainted one has a claimable block, and the region count unchanged.

## 2. What was built (patch 15)

### 2.1 What the refusal was refusing

The sampler data of `19` §8 says where the refused requests' admissible blocks were. Mid-churn in the 64 GiB pilot
(`results/steer10pilotcaprsv32wmstrict-64g/run1/age/sample-006.txt`), every one of the 56 clean `ZONE_NORMAL` regions sat at
`0c[0]` — no whole free block — while the boot-tainted region 61 held **150 whole free blocks above its reserve** (`150t[306]`;
129 at sample 3, 166 at the end), and the watermark's `avail` never fell below 86: the watermark pass never ran, kswapd never ran,
and 16.67 M refusals failed the zone. Region 61 is non-movable-labelled in all 512 of its blocks, so its whole free blocks sit on the
**Unmovable and Reclaimable free lists**. The pick (`steer_mov_pick()`, patch 5–9) looks only at the Movable list it was handed, and
`__rmqueue()` skipped the typed fallback after a refusal. The rule admits those blocks — `Rules.reserve` lets a movable take leave a
tainted region with r whole blocks, and a claim of a wholly free non-movable block for MOVABLE is type-follows-content, Rik van
Riel's rule — but the implementation could not reach them. On the 8 GiB pilot the situation at a refusal is different: `0c 0c 0c 0c
32T` — no admissible whole block anywhere (`results/steer10pilotcaprsv32wmstrict/run2/age/sample-005.txt`), so a redirect has no
target and only the slow path's behaviour can change.

A second thing the data could not show: when the Movable lists were **empty at every order ≥ the request's**, `__rmqueue_smallest()`
returned NULL without calling the pick, no refusal was raised, and `__rmqueue_claim()` / `__rmqueue_steal()` ran for the movable
request with no reserve check at all — a path that could take a reserve block without `mov_breach` seeing it (`mov_breach` is
counted inside the pick). `Refinement.lean` had made exactly this explicit: "whether the strict kernel's refusal in `__rmqueue()`
also covers that path is an assumption this file makes explicit, not a fact it proves" (`KRules.strict`, the `relabel` clause).

### 2.2 The patch

Three sysctls, all default 0, so that the production form is unchanged until they are set (`vm.steer_nonmovable` 65545,
`vm.steer_reserve` 32, `vm.steer_wm_blocks` 32, strict, as before):

* **`vm.steer_redirect` — the redirect.** A refused movable request goes on into the typed fallback — the kernel's own
  `__rmqueue_claim()` (whole blocks, and under `ALLOC_NOFRAGMENT` only those) and `__rmqueue_steal()` — under the reserve rule.
  `steer_mov_fallback_pick()` keeps a fragment (below pageblock order: no reserve cost) and a whole free buddy whose tainted region
  keeps r whole blocks after the take (`steer_mov_ok()`, the same test as the pick's); when the list head's region is below its
  reserve, the exact index (patch 4) names another region with such a buddy on this list — the tainted region with the most whole
  free blocks, as the pick chooses among tainted regions — and the two-ended walk finds it. The claim relabels the block MOVABLE
  (`try_to_claim_block()`, unchanged) and the remainder of the buddy goes back on the Movable list of that region, above its
  reserve. Nothing admissible: the strict rule refuses as before, the OOM / no-watermark override and the CMA lists of patch 11 after
  it. Counters `mov_redirect_claim`, `mov_redirect_steal`, `mov_redirect_fail` (refusals that found no target).
* **The guard runs on every movable fallback**, redirected or not, whatever `vm.steer_redirect` says: on the plain fallback path
  of §2.1 (Movable lists empty) a whole-block buddy below its region's reserve is now refused at that order (`mov_guard_refused`);
  on a redirected refusal the same refusal is counted as `mov_redirect_guard` (one per order the claim loop tries). The soft form
  (bit 16 off) takes the head and counts the breach, as the pick does.
* **`vm.steer_wm_account` — the accounting.** For a caller that is not non-movable (no `ALLOC_STEER_NM`), the high-order loop of
  `__zone_watermark_ok()` is satisfied only by a whole free buddy the caller may take — in a clean region, or in a tainted region
  above its reserve — the way the kernel discounts CMA buddies for callers without `ALLOC_CMA` and highatomic buddies for callers
  without `ALLOC_HIGHATOMIC`. Patch 6's free-page discount (`steer_reserved_free()`, `vm.steer_reserve_wm`) stays; what was missing
  was the order check, which the reserve blocks themselves satisfied. `pgdat_balanced()` (kswapd's balance test) and
  `compaction_suit_allocation_order()` call the same function, so a zone whose whole blocks are all reserve blocks is unbalanced for a
  whole-block request: kswapd reclaims a compaction gap, drops the order and wakes kcompactd — the `defrag_mode` pattern of Johannes
  Weiner's 6.15 series and its storm fixes, which patch 10's own balance hook already followed for the watermark — and
  `__compact_finished()` applies the same per-order test so that a pass is not finished on a block the caller may not take. With the
  redirect off only Movable-list buddies count, since the pick is all a refused request gets. Counter `wm_account_denied` (checks
  that found whole blocks only inside the reserve).
* **`vm.steer_refuse_kswapd` — the wake.** A refusal that found no redirect target sets a zone flag under the lock and `rmqueue()`
  wakes kswapd once the lock is dropped, at most once per jiffy per zone (`refuse_kswapd_wakes`). `wakeup_kswapd()` keeps its own
  balance test, so this does something only together with the accounting; it is separate because it was cheap to keep separate.

Suite tokens (`guest/suite_wm26.sh`): `redir` = redirect; `acct` = accounting + wake; `kwake` = the wake alone. Arms:
`steer10rdpilotcaprsv32wmstrict{redir,acct,rediracct}`. The non-movable side (patches 4 and 12) is untouched; `__rmqueue()`'s
refusal tail (override, CMA) is the same code moved into a helper.

### 2.3 What the three parts are to the lineage

The refusal itself is this study's rule (`Rules.reserve`, patch 9). The redirect takes what Rik van Riel's type-follows-content
series already does for a movable request that finds a wholly free non-movable block — claim it, relabel it — and puts the reserve
rule in front of it; it is the kernel's own fallback, guarded, not a new placement path. The watermark discount follows the kernel's
treatment of CMA and highatomic pages in `__zone_watermark_ok()`. The kswapd side — reclaim a compaction gap, hand the whole-block
problem to kcompactd — is the territory of Johannes's `defrag_mode` and the reclaim-storm fixes that followed it; patch 10 took it for
the watermark, patch 15 takes it for the reserve's per-order view. What the study adds is the guard on every path a movable
whole-block take has, which is what `KRules.strict` assumed.

### 2.4 Verification before the batch

Boot smoke run (`results/steer10rdpilotcaprsv32wmstrictrediracct/runsmoke/`, scale 0.1, 300 s of the pilot churn, both parts on):
no warning or BUG in the console, `index_check ok … bad_slots 0` in both zones at every read (the lock-held recount of the
per-region per-order index and of the whole-block sums against the free lists), `mov_breach` 0; the redirect took blocks (447 claims
and 296 steals by the third sample) and failed 11.2 M times — the 8 GiB geometry of §2.1 — while the accounting denied 225 k
watermark checks, woke kswapd 9.2 k times from refusals and held the node unbalanced 62 k times: kswapd reclaimed 67 M pages
against 2.8 M direct, where the production form's pilots had the ratio the other way round. That smoke binary lacked the split of
the guard counter (§2.2); the batch kernel has it.

## 3. Method

One batch of four guests (`host/rd26_batch.sh P`, 2026-11-06 20:11 UTC, three other guests on the host at launch — two of them
`steer10` runs of another session and this note's smoke run; all four within 40 s of each other): the production form on the
`steer10` kernel as the control (`steer10pilotcaprsv32wmstrict/run26`), and on the `steer10rd` kernel the redirect alone, the
accounting alone, and both. Memory-full pilot mix (`suite_wm26.sh`: `suite_wm.sh` verbatim plus the three tokens — 1 500 s of
anon rounds at 40–70 % of RAM with a 3/8-of-RAM page-cache file, 150 s samples, then phases 1–6 with the capped storm). Same-batch
comparisons only for cost; the headline is clean regions by page_owner; regions opened are the kernel's `claim_fresh`. Reader:
`host/rd26_table.py` (main, `--pick`, `--series`); `wm_table.py` works on these runs unchanged for the older columns.

The control of this batch is typical of the arm: its eight earlier pilots (`14` §4, §8.2, `18` §5–§6, `23`) read 0 → 1 fresh
claims, 5 clean regions, THP fallback 1.6–2.7 %, direct reclaim 51–68 M pages, 241–365 k allocation stalls; run26 reads 0 → 1,
5, 2.73 %, 72.5 M, 396 k — the upper end of its spread, as the whole batch ran next to three other guests.

## 4. Containment: the same end state, reached differently

| | control (production form, `steer10`) | redirect | accounting | both |
|---|---|---|---|---|
| fresh claims (forced): churn → end | 0 → **1** (the storm, +1 516 s) | **2** → 2 (+121 s, order 10, `cat`; the second a re-open of the same region) | 0 → **1** (the storm) | **3** → 3 (+132 s, +133 s, +379 s, +632 s: region 7 four times by the trace, three by the counter) |
| regions tainted, label / page_owner: after churn → end, of 8 | 3 / 2 → 4 / 3 | 4 / 3 → 4 / 3 | 3 / 2 → 4 / 3 | 4 / 3 → 4 / 3 |
| clean regions by page_owner, end (headline) | **5** | **5** | **5** | **5** |
| breaches (`mov_breach`) ; strict refusals ; walk misses ; overrides | 0 ; 178.1 M ; 0 ; 0 | 0 ; 109.3 M ; 0 ; 0 | 0 ; 157.5 M ; 0 ; 0 | 0 ; 98.2 M ; 0 ; 0 |
| redirect: claims / steals / failed | — | 2.6 k / 1.6 k / 109.3 M | — | 2.0 k / 1.3 k / 98.2 M |
| non-movable claims in the churn, by region (extfrag trace) | 55: region 8 | **1 725**: 7: 981, 8: 730, 3: 14 | 55: region 8 | **1 417**: 8: 794, 7: 603, 3: 20 |
| non-movable requests refused by R4 (`nm_refused_strict` = `fresh_reserve_miss`) | 0 | **11 675** | 0 | **13 035** |
| non-movable blocks, end: region 8 / region 7 / DMA region 3 | 431 / 134 / 48 | 306 / 245 / 69 | 448 / 110 / 48 | 247 / 307 / 65 |
| region 8's whole free blocks at the ten samples | `32T` at every sample | `32T` then `0T[10]`–`73t` | `32T` | `11T`, `16T`, `14T`, `30T`, `31T` … |
| `index_check` (both zones, end) | ok, `bad_slots 0` | ok | ok | ok |

**The end state is the same on all four arms**: regions 3, 7 and 8 hold non-movable content by page_owner, 5 of 8 regions are
clean, 4 are tainted by label (region 1 holds boot reserves with no page_owner record), and no movable allocation ever crossed a
reserve line — `mov_breach` 0 on every arm, and 0 overrides. The bound's instantiation is unchanged: 2 + 1 + 0 + 0 = 3 by page_owner.

**How it was reached is not the same.** On the control and on the accounting arm the churn opens nothing: the non-movable side
lives in region 8 for the whole 1 500 s (55 claims, all into region 8, region 8 pinned at exactly 32 whole free blocks at every
sample) and region 7 is opened by the storm, as in every earlier pilot (+1 516–1 527 s across eight runs). On the two redirect arms
region 7 is opened **at +121 s and +132 s** — by the non-movable side, forced (`claim_fresh_forced`), after 5–8 k R4 refusals
(`fresh_reserve_miss`: a clean region was wanted and had fewer than r whole free blocks) — and the churn makes 1 400–1 700
non-movable claims instead of 55. The sampler says why. In the first three minutes the redirect relabelled ≈ 70 of region 8's
non-movable blocks to MOVABLE (`nm_blocks` 317 → 242 on the redirect arm, 318 → 247 on both; the claims are wholly free
Unmovable / Reclaimable blocks above the reserve, taken for movable content — the one thing the strict refusal had been keeping
from happening), the non-movable side lost those blocks as its pool, exhausted its own typed lists, fell back to region 8's
Movable whole blocks and used the reserve, which the contract lets it do (rule (iii) of `10` §3b: `11T[42]` on the *both* arm at
sample 1, the reserve line crossed from the non-movable side), and then wanted a clean region. R4 refused it 5–8 k times, until a
drop-caches pass left region 7 with r whole free blocks (`fresh_reserve_ok` 1) and the forced claim opened it. From then on the
non-movable side ran in two regions and the redirect claimed in both (`34t`, `37t` on region 7), with the claim-back ping-pong of
`08` §3.4 at thirty times the control's rate: a non-movable block goes wholly free, the redirect takes it for movable content, the
next non-movable burst claims another. On the *both* arm the counter says region 7 was opened three times: twice its single
non-movable block went wholly free and was relabelled clean again — by the redirect — before the next opening.

So the redirect does not change the count at the end of this mix, and it does change the mechanism's behaviour: the strict refusal
was, de facto, keeping *every* whole free block of a tainted region for the non-movable side, which is what makes the production form
better than its bound (`24` §3: 0 opens in 12.9 h of the aged mix, where the bound allows ⌈peak/r⌉); the redirect spends those blocks
on movable content down to the reserve line, exactly as the model's `relabel` rule permits, and the non-movable side then opens the
next region when its own volume no longer fits — here within two minutes, because the pilot's non-movable volume (≈ 555 blocks at
the end, on every arm) does not fit one region anyway. On a mix whose non-movable peak does fit the tainted region's capacity, the
redirect would open a region the control never opens. That is Farach-Colton's density invariant inverted (`03`): pack the
non-movable content densely into few regions; the refusal was enforcing a stronger packing than the rule states, and the redirect
enforces only the rule.

## 5. Cost: what each part removes

Churn = the 1 500 s of phase A, same batch. Ratios against the control.

| | control | redirect | accounting | both |
|---|---|---|---|---|
| THP faults in the churn: fallback / allocated = share | 17.4 k / 621 k = **2.73 %** | 12.3 k / 631 k = 1.91 % (0.70×) | 11.0 k / 633 k = **1.70 %** (0.62×) | 7.9 k / 635 k = **1.23 %** (0.45×) |
| direct reclaim in the churn: `pgsteal_direct` (M) | **72.5** | 37.2 (0.51×) | 43.6 (**0.60×**) | 17.6 (**0.24×**) |
| kswapd reclaim in the churn: `pgsteal_kswapd` (M) | 351.5 | 393.5 (1.12×) | 422.4 (1.20×) | 434.0 (1.23×) |
| `allocstall`, run | **395.9 k** | 103.5 k (0.26×) | 234.3 k (**0.59×**) | 58.1 k (**0.15×**) |
| direct compaction in the churn: stalls / successes / failures (k) | 188.8 / 47.0 / **141.8** | 167.1 / 45.1 / 122.0 | 136.0 / 57.5 / 78.4 (0.72× / 1.22× / **0.55×**) | 113.1 / 52.1 / 61.0 (0.60× / 1.11× / **0.43×**) |
| kswapd CPU s in the churn ; `pageoutrun`, run | 69.8 ; 45.3 k | 93.3 (1.34×) ; 50.8 k | **66.7 (0.96×)** ; 55.3 k | 83.4 (1.19×) ; 56.0 k |
| kcompactd CPU s in the churn ; wakes ; watermark passes | 35.9 ; 12.0 k ; 3 423 | 44.2 (1.23×) ; 11.8 k ; 3 234 | **35.9 (1.00×)** ; 9.5 k ; 3 813 | 40.9 (1.14×) ; 10.4 k ; 3 297 |
| kswapd held unbalanced: by the watermark (`wm_kswapd_unbalanced`) ; by the accounting (`wm_account_denied`) ; wakes from refusals | 457 k ; — ; — | 473 k ; — ; — | 434 k ; **1.83 M** ; 117 k | 418 k ; 1.72 M ; 89 k |
| churn work: compiles / cache passes / tree cycles / anon rounds | 21 276 / 2 744 / 523 / 33 | 21 147 / 2 750 / 526 / 33 | 21 191 / 2 806 / 534 / 33 | 21 510 / 2 863 / 547 / 33 |
| THP probe p99 at the end ; 1 GiB probe got of 3 ; memcg OOM kills (phase 4) | 82 µs ; 1 ; 16 | 86 µs ; 2 ; 17 | 80 µs ; 1 ; 16 | 75 µs ; 1 ; 12 |

**The accounting removes about forty per cent of the requester's bill and costs the daemons nothing.** With the only change
being that the watermark check, kswapd's balance test and compaction's suitability and finish tests no longer count reserve
blocks as usable for a movable caller: THP fault fallback 2.73 → 1.70 %, direct reclaim 0.60×, allocation stalls 0.59×, failed
direct compactions 0.55× with more successes (57.5 k vs 47.0 k) — and kswapd's CPU is the control's (66.7 vs 69.8 s) while it
reclaims 20 % more pages in 10 k more balance passes, kcompactd's is identical (35.9 s). The 1.83 M denials are the watermark checks
that found whole blocks only inside the reserve; the 117 k kswapd wakes from refusals are the once-per-jiffy nudge. Containment,
dynamics and the non-movable side are those of the control (§4). Churn throughput is the same (+2 % page-cache passes). This is the
`defrag_mode` pattern doing what it was built for: the requester's reclaim became kswapd's, at kswapd's existing cost.

**The redirect removes more of the bill, and pays for it on the other side.** Alone, direct reclaim 0.51×, stalls 0.26×, THP
fallback 0.70×; with the accounting, 0.24×, 0.15× and 0.45×, the lowest requester cost any strict arm has shown on this mix. But it
adds 34 % to kswapd's CPU and 23 % to kcompactd's (14–19 % with the accounting), it refuses 12–13 k non-movable requests
(a slow-path round for a slab or page-table allocation, a cost the production form never had), it makes 1 400–1 700 non-movable
block claims instead of 55, and it opens the next region twelve minutes earlier than the storm does (§4). Its successful redirects
are few — 4.2 k claims and steals against 109 M refusals that found no target, since on this guest the tainted region rarely holds
a whole free block above r — but each claim converts a whole block (512 pages of movable allocations served from it afterwards) and
each steal switches the pcp refill into steal mode for the rest of its batch, so the pages that reached the requesters through the
redirect are many more than the counter's events.

**What the guard says about the old kernel.** `mov_guard_refused` — the plain fallback path (Movable lists empty at every order,
no refusal raised) finding a whole block below its region's reserve — reads **0** on the accounting arm over 25 min of the
memory-full mix: the path that the earlier strict kernels left unguarded was not hit in this run, and the production form's
`mov_breach 0` was the truth here, not only the counter's view. On the two redirect arms the same counter reads 34 k and 137 k,
but there it mostly counts the pcp bulk refill continuing a redirected refill in claim or steal mode (`rmqueue_bulk()` remembers where
it found pay dirt and skips the pick on the next call, so the per-cpu "redirecting" flag is clear), not the plain path; the two
cannot be told apart in this binary.

## 6. The 64 GiB pilot: where the redirect has targets

Batch `P26` (`host/big_batch.sh`, 20:55–21:42 UTC, three 64 GiB / 16 vCPU guests within 40 s of each other, launched as the 8 GiB
batch ended, two other guests on the host): the production form (`steer10pilotcaprsv32wmstrict-64g/run3`, the control's third run
on this geometry), the redirect alone and both parts, on `suite_big26.sh` (`suite_big.sh` plus the tokens; `19` §3's mix: 1 500 s
of anon rounds at 40–70 % of 64 GiB, a 24 GiB page-cache file, 150 s samples). The accounting alone was not run: four large guests
are eight equivalents and the host had two others. Full rows: tables file, "64 GiB pilot".

| | control (`steer10`, run3) | redirect | both | control runs 1–2 (`19` §8, §10) |
|---|---|---|---|---|
| fresh claims (forced): churn → end ; regions label / page_owner, end ; clean regions by page_owner (of 64) | 3 (3) → 3 ; 7 / 5 ; **59** | 3 (3) → 3 ; 7 / 5 ; **59** | 3 (3) → 3 ; 7 / 5 ; **59** | 3 → 3 ; 7 / 5 ; 59 |
| breaches ; R4 refusals of non-movable requests ; `index_check` | 0 ; 0 ; ok | 0 ; 0 ; ok | 0 ; 0 ; ok | 0 ; 0 |
| strict refusals ; redirect claims / steals / failed | 17.2 M ; — | 10.9 M ; 267 / 0 / 10.9 M | 8.2 M ; 125 / 0 / 8.2 M | 16.7 M, 7.2 M |
| the boot region 58 (`nm_blocks` of 512): after the churn → end ; its whole free blocks at the samples | 512 → 512 ; **164–172 above r at every sample, unreachable** | **264 → 358** ; 32–83 | **317 → 347** ; 34–126 | 512 |
| clean regions at 0 whole free blocks, samples 1–9 (of 56) | 56, 0, 56, 0, 0, 0, 0, 56, 0 | 0, 0, 56, 56, 0, 0, 0, 0, 0 | 0 at every sample | — |
| THP faults in the churn: fallback / allocated = share | 153.9 k / 3.05 M = **4.80 %** | 2.9 k / 3.80 M = **0.08 %** | 3.4 k / 3.83 M = **0.09 %** | 3.37 %, 3.8 % |
| reclaim in the churn: direct / kswapd (M) ; `pageoutrun`, run | **312.0 / 0 ; 0** | 71.5 / 472.4 ; 10.7 k | **6.1** / 572.3 ; 12.9 k | 278 / 0 ; 0 |
| `allocstall`, run | **1.10 M** | 143 k (0.13×) | **14.0 k (0.013×)** | 855 k |
| direct compaction in the churn: stalls / successes / failures (k) | 1 412 / **5.7** / 1 407 | 371 / 93 / 277 | 157 / **127** / 29 | 1 145 / 4.1 / 1 141 |
| kswapd / kcompactd CPU s in the churn | 0.0 / 43.3 | 47.3 / 19.5 | 59.3 / 15.0 | 0 / 50 |
| watermark passes ; kswapd held unbalanced by the watermark ; by the accounting ; kswapd wakes from refusals | **0** ; 0 ; — ; — | 1 610 ; 165 k ; — ; — | 1 334 ; 42 k ; 907 k ; 21 k | 0 ; 0 |
| churn work: compiles / cache passes / tree cycles / anon rounds | 26 877 / 386 / 98 / 31 | 27 539 / 447 / 98 / 32 | 27 480 / 445 / 91 / 32 | — |
| THP probe p99 at the end ; 1 GiB probe got of 31: as is / drain / flush ; after compaction | 126 µs ; 31 / 31 / 31 ; 31 | 62 µs ; 11 / 11 / 31 ; 31 | 62 µs ; 21 / 21 / 31 ; 31 | 63 µs ; 31 / 31 / 31 |

**The control's third run reproduces `19` §8 and is its worst reading**: the watermark pass never runs, kswapd never runs, 312 M
pages are reclaimed directly, 1.41 M direct compactions of which 5.7 k succeed, 4.80 % of THP faults fall back — while the boot
region 58 holds 164–172 whole free blocks above its reserve at every one of the ten samples, on the non-movable lists, and the 56
clean regions sit at 0 whole free blocks at four of them. This is the geometry §2.1 described: the production form's `avail` is
satisfied by blocks the movable side cannot reach, so nothing in the background ever starts, and every whole-block request pays in
the slow path.

**The redirect reaches them, and the background machinery starts for the first time on this guest.** 267 redirected claims
(order-10 buddies; 0 steals, `ALLOC_NOFRAGMENT`) converted ≈ 250 of region 58's 512 blocks to Movable during the churn (`nm_blocks`
512 → 264; the non-movable side had taken 94 back by the end), the movable content consumed them, `avail` fell below 32 and patch
10's watermark pass ran 1 610 times, kswapd was held unbalanced 165 k times and reclaimed 472 M pages where the control reclaimed
none — and the requester's bill fell by an order of magnitude: THP fallback 4.80 → 0.08 %, direct reclaim 0.23×, allocation stalls
0.13×, direct compaction successes 5.7 k → 93 k with a quarter of the stalls, THP probe p99 126 → 62 µs, and kcompactd's own CPU
*down* (43 → 20 s: the watermark passes replaced the proactive compaction the control was doing). With the accounting as well the
requester's side is nearly gone: direct reclaim 6.1 M pages (0.02×), 14 k stalls (0.013×), 127 k direct compaction successes of
157 k, THP fallback 0.09 %. Churn throughput +2–16 % (page-cache passes 386 → 445). And unlike the 8 GiB mix, **no price on the
non-movable side here**: 0 R4 refusals, the same three forced claims as the control (the boot and first-round opens of `19` §8),
the same 59 clean regions — the pilot's non-movable volume on this guest fits the tainted regions with room to spare, so the 250
blocks the redirect spent were not missed. They were spent, though: region 58 ended with 154 of its blocks relabelled Movable. On a
guest whose non-movable side needed them later, §4's mechanism would follow.

**The 1 GiB probe's as-is pass drops on the redirect arms** (11 and 21 of 31 against 31) and the flush pass gets all 31 on every arm,
with 59 clean regions by page_owner on every arm: it is `13` §4's stop class — ext4 metadata buffers the journal still references —
and there are more of them because kswapd turned 472–572 M pages of page cache over where the control's kswapd turned none; the
after-compaction pass is 31 everywhere. The headline (clean regions) is unchanged; the probe says, as in `13`, that a region clean by
page_owner is usable once the journal is flushed.

**What this batch could not say** was whether the accounting alone engages the background machinery on this geometry without
touching region 58. §6.1 ran it.

### 6.1 The accounting alone at 64 GiB (batch P26b, 2026-11-09)

Three large guests again, on an otherwise empty host (21:55–22:43 UTC, within 40 s of each other): the production form's fourth run
(`run4`), the accounting alone (`steer10rdpilotcaprsv32wmstrictacct-64g/run1`), and both parts a second time (`run2`) as the same-batch
reference.

| | control (`steer10`, run4) | **accounting alone** | both (run2) | §6's batch: control run3 / redirect / both run1 |
|---|---|---|---|---|
| fresh claims (forced) ; regions label / page_owner, end ; clean regions (of 64) ; breaches ; R4 refusals | 3 (3) ; 7 / 5 ; **59** ; 0 ; 0 | 3 (3) ; 7 / 5 ; **59** ; 0 ; **0** | 3 (3) ; 7 / 5 ; **59** ; 0 ; 0 | the same on all three |
| the boot region 58: `nm_blocks` after the churn → end ; its whole free blocks at the samples | 512 → 512 ; 141–187 | **512 → 512 ; 167–223, untouched** | 237 → 351 ; 32–67 | 512 ; 264 → 358 ; 317 → 347 |
| strict refusals ; redirect claims | 23.4 M ; — | **6.1 M** ; — | 9.2 M ; 329 | 17.2 M ; 10.9 M (267) ; 8.2 M (125) |
| THP faults in the churn: fallback / allocated = share | 135.3 k / 3.12 M = **4.15 %** | 1.2 k / 3.71 M = **0.03 %** | 1.7 k / 3.76 M = 0.05 % | 4.80 % / 0.08 % / 0.09 % |
| reclaim in the churn: direct / kswapd (M) ; `pageoutrun`, run | **300.9 / 0 ; 0** | **3.2** / 608.1 ; 14.4 k | 4.5 / 557.8 ; 12.6 k | 312 / 0 ; 71.5 / 472 ; 6.1 / 572 |
| `allocstall`, run | **1.03 M** | **7.3 k (0.007×)** | 10.1 k (0.010×) | 1.10 M ; 143 k ; 14.0 k |
| direct compaction in the churn: stalls / successes / failures (k) | 1 286 / **5.0** / 1 281 | 123 / **108** / 15 | 136 / 114 / 22 | 1 412 / 5.7 / 1 407 ; 371 / 93 / 277 ; 157 / 127 / 29 |
| kswapd / kcompactd CPU s in the churn ; kcompactd wakes | 0.0 / 31.5 ; 0 | 61.0 / **10.1** ; **11 566** | 60.0 / 13.7 ; 2 044 | 0 / 43 ; 47 / 20 ; 59 / 15 |
| watermark passes ; kswapd held unbalanced by the watermark ; denied by the accounting ; wakes from refusals | 3 ; 18 ; — ; — | **4 ; 4 ; 783 k ; 19.7 k** | 1 076 ; 37.1 k ; 799 k ; 22.3 k | 0 ; 0 — 1 610 ; 165 k — 1 334 ; 42 k |
| churn work: compiles / cache passes / tree cycles / anon rounds | 24 878 / 360 / 89 / 31 | 25 139 / 396 / 81 / 32 | 25 098 / 400 / 86 / 32 | — |
| THP probe p99 at the end ; 1 GiB probe got of 31: as is / drain / flush | 65 µs ; 31 / 31 / 31 | 64 µs ; **31 / 31 / 31** | 67 µs ; 31 / 31 / 31 | 126 ; 31 — 62 ; 11 / 11 / 31 — 62 ; 21 / 21 / 31 |

**The prediction held, and the accounting alone is the whole fix on this geometry.** Region 58 keeps all 512 of its non-movable
labels and its 167–223 idle whole free blocks are never touched; not one non-movable request is refused; and the requester's bill is
gone: THP fault fallback 4.15 → 0.03 % (the control's fourth run reproduces its third: 4.80 % → 4.15 %, 301 M pages reclaimed
directly, 1.03 M stalls, 5.0 k of 1.29 M direct compactions successful, kswapd never run), direct reclaim 0.011×, allocation stalls
0.007×, direct compactions 123 k with 108 k successes, strict refusals 23.4 → 6.1 M (the fast path finds whole blocks because
somebody made them), THP probe p99 65 → 64 µs, churn throughput +1–10 %. The machinery it engages is not the watermark pass — 4
passes, `avail` never low, since region 58's blocks still count as available to `steer_avail_blocks()` — but the kernel's own:
783 k watermark checks denied, kswapd woken 19.7 k times from refusals and otherwise by the slow path, 608 M pages reclaimed by
kswapd in 14.4 k balance passes at 61 s of CPU, and kcompactd woken **11 566** times for order-9 work (the control: 0) at 10.1 s —
a third of the control's 31.5 s of proactive compaction, and half of the redirect arms' watermark-pass CPU. This is exactly
Johannes's `defrag_mode` loop on the reserve's per-order view: reclaim a compaction gap, hand the whole-block problem to kcompactd,
sleep. The 1 GiB probe's as-is pass is 31 of 31 (the redirect arms' 11 and 21 of §6 do not recur on the *both* arm's second run
either: 31 / 31 / 31).

**Both parts a second time** reproduces §6's first run within a few per cent on every counter (THP fallback 0.05 %, direct reclaim
4.5 M, stalls 10.1 k, 329 redirected claims converting 275 of region 58's blocks, 1 076 watermark passes) and is not better than the
accounting alone on any requester-side number here — it is slightly worse on each, and it spends the boot region. So on the
geometry where the redirect has targets, the redirect is not what removes the cost; the accounting is, and it does so without
touching a tainted region's blocks.

## 7. Reading and recommendation

1. **The accounting joins the production form** (`vm.steer_wm_account = 1`, `vm.steer_refuse_kswapd = 1`): same containment in
   every view — regions opened, when, by whom; regions tainted by label and by page_owner; clean regions; breaches — at 0.6× the
   requester's direct reclaim and stalls and 0.62× the THP fallback share, for no daemon CPU. It is the part of `19` §11's fix that
   `18` §7 and `14` §5 item 3 asked for: the zone that "looks balanced" to the slow path because reserve blocks satisfy the order
   check now looks the way it looks to the pick. Its lineage is the kernel's own CMA / highatomic discount and Johannes Weiner's
   `defrag_mode` balance pattern; it adds no rule to the contract and nothing to the model (§8). One run; `14` §8.2's rule that a
   ratio wants a second run before it is quoted with confidence applies, but the direction is the one every counter agrees on and
   the mechanism is the one the data of `19` §8 named. §6.1 adds the large-guest run: on 64 GiB the accounting alone turns the
   production form's worst reading (THP fallback 4.15–4.80 %, 300 M pages reclaimed directly, kswapd and kcompactd never woken)
   into THP fallback 0.03 %, direct reclaim 0.011× and stalls 0.007×, with the boot region's labels untouched, no non-movable
   request refused, and kcompactd at a third of the control's CPU — a second batch on that geometry, the same direction on every
   counter.
2. **The redirect does not, in this form.** It is correct — zero breaches, every redirected claim admissible under `KRules.strict`,
   the index exact — and it buys the most requester-side relief of the four arms, but it changes what the mechanism does to a
   tainted region: it spends the region's whole free non-movable blocks on movable content down to r, where the refusal had kept all
   of them for the non-movable side. The region count did not move here because the pilot's non-movable volume exceeds one region
   on every arm; the earlier opening (+121 s vs +1 516 s), the 25–30× claim rate, the reserve crossed from the non-movable side and
   the 12–13 k R4 refusals say that on a mix whose non-movable peak fits a region the redirect would pay a region the production form
   does not. The bound still holds — this is the rule's own slack, boot + ⌈peak/r⌉ — but the production form's value has been that
   it stays far inside the bound, and the redirect gives that up for a cost the accounting removes more cheaply. At 64 GiB (§6)
   the redirect is what first lets the background machinery see the zone as it is — it converts the boot region's idle blocks,
   `avail` falls, the watermark pass and kswapd start, and the requester's bill falls by an order of magnitude at no region cost on
   that guest — and §6.1 shows the accounting alone reaching a better state without spending the boot region: on the geometry
   where the redirect has targets, it is not what removes the cost.
3. **What a redirect would have to be.** At a refusal there is, by construction, no whole free Movable block in a clean region
   (the pick would have taken it); the only unprotected blocks are a tainted region's, above its reserve, on the non-movable lists.
   A redirect that takes them is therefore always a trade against the non-movable side's packing. The variants worth a batch, filed
   in `TODO.md`: a second threshold for the relabel path (`r_relabel ≥ r`: take a tainted region's non-movable whole blocks only
   above, say, 3r — on the 64 GiB guest region 61 idled 129–166 such blocks for the whole churn while the 8 GiB region never had more
   than ≈ 40), and a redirect confined to regions whose non-movable content is boot-reserved (never freed, so never claimed back).
   Either is a line in `steer_mov_fallback_pick()`; neither was run.
4. **For the model.** Nothing changes in the theorem; the redirect's claims are `relabel` steps the strict rule already admits, the
   accounting is outside the model's events. What the measurement adds is a statement the model cannot make: between two kernels
   that both satisfy `KRules.strict`, the one that refuses the fallback keeps the non-movable side's pool whole and the one that
   redirects pays ⌈peak/r⌉ earlier. The difference is a liveness and placement property, not a safety one.

## 8. Lean

`specs/MMSpecs/MMSpecs/Refinement.lean` is unchanged. What it says about this patch, plainly:

* `KRules.strict` has three clauses. `take` (a movable allocation of a whole free block: `nm i = 0 ∨ r + 1 ≤ free i`) is what the
  pick enforces and what the guard now enforces on the fallback path too (`steer_mov_ok`: free − cost ≥ r, i.e. r + cost ≤ free, equal
  to the clause for cost 1 and stricter above). `relabel` (a movable request claiming a wholly free non-movable-labelled block:
  `nm i ≤ 1 ∨ r ≤ free i`) is the redirect's claim; the kernel's guard `r + cost ≤ free` implies `r ≤ free`, so every redirected claim
  is a `relabel` step of `KRules.strict`, and `strict_tags` / `ktrace_strict` / `ktrace_strict_exact` apply to the patch-15 kernel
  **with one fewer assumption than before**: the file's note that the refusal's coverage of the fallback path was assumed is now a
  property of the code. The file does not model what happened before patch 15 on that path (an unguarded take would have been a
  `movTake` outside the rule, i.e. a `viol`, which the kernel did not count — `ktrace_movBreach_le_viol` is exactly the statement that
  `mov_breach` can be below `viol`).
* The accounting and the kswapd wake are **outside the model**. They change when reclaim and compaction run, not which placements
  are admissible; `KStep` has no reclaim event and no time. Nothing in the Lean sources covers them, and this note does not claim it
  does. The theorem's bound is about the end state's region count, which §4 shows unchanged.
* The redirect's claim decrements `steer_nm[]` for a wholly free block (type follows content) — the `relabel` event — which is the
  reason `ktrace_nrTainted_eq` does not hold with relabels (`relabel_breaks_equality`, `12` §3.2): the label view may say "clean"
  for a region whose other blocks still hold non-movable content only if *every* non-movable block was relabelled, which a wholly
  free block's relabel cannot do on its own. `claim_fresh` over-counting regions is unchanged by this.

## 9. Limitations

* One run per arm, one host batch of four 8 GiB guests with three other guests on the host at launch; the cost ratios are same-batch
  and want a second batch before any is quoted with confidence (the containment readings are exact counts and do not).
* The 8 GiB geometry is the one where the redirect has almost no target (§2.1); §6 and §6.1 are the 64 GiB pilot, two batches of
  three large guests: the control twice, both parts twice, the redirect alone and the accounting alone once each.
* The accounting alone has one run per geometry (§5, §6.1), both against a same-batch control; the 8 GiB second batch has not been
  run.
* The production (aged, 25 % headroom) mix was not run: the refusal's cost there is at the control's level at 8 GiB (`14` §3.2) and
  attributable only at 64 GiB (`19` §5), which would need two large-guest batches more than the host had room for today.
* `mov_guard_refused` cannot separate the plain path from a redirected pcp refill's continuation (§5); the accounting arm's 0 is
  clean because it never redirects.
* `vm.steer_refuse_kswapd` was never run alone; its effect is folded into the accounting arm (it does nothing without it).
* Phase 2 still runs without `stress-ng --exec` in `suite_wm.sh` and its descendants (`14` §8.3).

## 10. Reproduce

```
# kernel: patches 1–12 of kernels/steer-wm/ plus kernels/steer-rd/0015-*.patch on v7.3 (kernels/steer-rd/SERIES.md), build stem steer10rd
cd experiments/quick-suite
./host/rd26_batch.sh P \
  steer10pilotcaprsv32wmstrict:26:2391:7200:steer10:suite_wm26.sh \
  steer10rdpilotcaprsv32wmstrictredir:1:2392:7200:steer10rd:suite_wm26.sh \
  steer10rdpilotcaprsv32wmstrictacct:1:2393:7200:steer10rd:suite_wm26.sh \
  steer10rdpilotcaprsv32wmstrictrediracct:1:2394:7200:steer10rd:suite_wm26.sh
python3 -I host/rd26_table.py results steer10pilotcaprsv32wmstrict/run26 steer10rdpilotcaprsv32wmstrictredir steer10rdpilotcaprsv32wmstrictacct steer10rdpilotcaprsv32wmstrictrediracct [--pick|--series]
./host/big_batch.sh P26 steer10pilotcaprsv32wmstrict-64g:3:2395:7200:steer10:suite_big26.sh \
  steer10rdpilotcaprsv32wmstrictredir-64g:1:2396:7200:steer10rd:suite_big26.sh steer10rdpilotcaprsv32wmstrictrediracct-64g:1:2397:7200:steer10rd:suite_big26.sh   # §6
./host/big_batch.sh P26b steer10pilotcaprsv32wmstrict-64g:4:2395:7200:steer10:suite_big26.sh \
  steer10rdpilotcaprsv32wmstrictacct-64g:1:2396:7200:steer10rd:suite_big26.sh steer10rdpilotcaprsv32wmstrictrediracct-64g:2:2397:7200:steer10rd:suite_big26.sh   # §6.1
python3 -I host/rd26_table.py results steer10pilotcaprsv32wmstrict-64g steer10rdpilotcaprsv32wmstrictredir-64g steer10rdpilotcaprsv32wmstrictacct-64g steer10rdpilotcaprsv32wmstrictrediracct-64g
python3 -I host/scale_table.py results <the three 64 GiB runs> --probe   # the three-pass 1 GiB probe
./host/rd26_tables.sh      # regenerates 26-refusal-redirect-tables.md
# smoke: SUITE=suite_wm26.sh KERNEL=steer10rd PORT=2399 MAXT=1800 SUITE_ENV="AGE_T=300 AGE_SAMPLE=60" sg kvm -c './host/run-arm-wm.sh steer10rdpilotcaprsv32wmstrictrediracct smoke 0.1'
```
