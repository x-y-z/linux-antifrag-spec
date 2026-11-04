# Draft reply to Rik van Riel, "[RFC PATCH 3/5] mm/page_alloc: convert any movable pageblock on a non-movable allocation"

Status: **draft, not sent**. For Zi to review, edit and send from their own mailer. Nothing in this
file has been posted. The mail is the fenced block below; the reference list after it is for
checking the numbers and is not part of the mail. Placeholders to fill: `<URL-suite>`, `<URL-lean>`.

Threading: reply-all to Rik's "How should we move forward with this?" message (thread item 16 in
`research/mail/B4-riel-2026-10-keep-nonmovable-out-of-movable-pageblocks-rfc.txt`). Its To/Cc are
Dev Jain, Johannes Weiner, linux-kernel, Andrew Morton, Vlastimil Babka, Suren Baghdasaryan, Michal
Hocko, Brendan Jackman, Zi Yan, Kairui Song, Qi Zheng, Shakeel Butt, Barry Song, Axel Rasmussen,
Yuanchu Xie, Wei Xu, Baoquan He, Baolin Wang, David Hildenbrand, Lorenzo Stoakes, Liam R. Howlett,
Mike Rapoport, linux-mm. Rik goes in To.

```text
Subject: Re: [RFC PATCH 3/5] mm/page_alloc: convert any movable pageblock on
 a non-movable allocation
In-Reply-To: <a9c30209e1fc024a11664f959d4c1b697ceab5a5.camel@surriel.com>
References: <20261007021250.1665929-1-riel@surriel.com>
 <20261007021250.1665929-4-riel@surriel.com>
 <20261014204836.GI371161@cmpxchg.org>
 <5234543d2c1b44706501d2e079b41e95a6a1d200.camel@surriel.com>
 <087678bc-41f8-4250-bde9-e9fe9399e67b@arm.com>
 <a9c30209e1fc024a11664f959d4c1b697ceab5a5.camel@surriel.com>

On Thu, 2026-10-15 at 08:53 -0400, Rik van Riel wrote:
> Before I move on, do the combined policy changes from patches 3, 4,
> and 5 make sense to you (with or without evacuation) ?

and Johannes earlier, on patch 3:
> With a flurry of short-lived unmovable allocations, this might explode
> the unmovable blocks, which will be hard to recover [...]

I have some data on exactly this question, from a series that does the
same thing one level up: it steers non-movable fallbacks into 1GB
regions that are already tainted, and I ran your October gigablock tree
(all 36 patches on v7.3) on the same guest and mixes. Our unit is the
1GB region rather than the pageblock, so this speaks more to where the
series is heading than to patch 3 alone. The mechanism is the one
Johannes describes, though.

1) What decides whether the claims spread

Whether repeated claims spread is decided by whether movable
allocations are kept out of the space the non-movable side already
claimed. Claiming and placement alone don't decide it. Same exact
placement in every arm below, only the movable-side rule changes:

  movable side                     breaches        fresh regions opened
  no rule                          -               8-11 per 3h,
                                                   64-144 per 25min full
  reserve, movable may fall into   1.9k-5.7k/25min 50-85 per 25min
    it when nothing else is free   8.7k / 3h       8 / 3h
  reserve kept by kcompactd,       8.4k-18k / 3h   5-11 / 3h
    movable may still fall in      4.3k-5.3k/25min 84-122 / 25min
  reserve, movable refused         0               0 (every run, both)

A "breach" is a movable allocation taking a tainted region below its
reserve of 32 free pageblocks. With the refusal, the only fresh region
in any run is the one the slab storm after the churn forces when every
tainted region is full. At 25% headroom most of the soft variants'
opens were transient; with memory full they were not, and those runs
end where the control ends. My reading for patch 3 is that it behaves
like the first row unless something keeps movable allocations out of
the blocks it claims. Evacuation repairs the damage after a breach, but
it can't prevent the claim that arrives while the capacity is gone.

2) The search for the tainted region has to be exact

A sampled search misses even when nothing breaches. Our first version
sampled 64 entries of the order-10 list and opened all four clean
regions of ZONE_NORMAL within 0.5-3s of the churn starting (4-5 fresh
claims per run). An exact per-region, per-order count of free buddies
(updated in the free-list add/del helpers) took the unforced fresh
claims to 0: every fresh claim afterwards found no tainted region with
a buddy, and the bounded walk to the buddy never missed.

Your tree on the same guest: gigablock_claim_partial_scan 73-97 per 3h
and 221-259 per 25min memory-full run, full_scan 0. The 256-block budget
ends every failing scan, and the miss falls through to an unmixed
gigablock. It opened 5-6 of 8 regions in the 3h mix and 7 of 8 in the
memory-full one (the first at +0.6s), each opened region left with
2-38 blocks of residue. The strict form ends both mixes with boot + 1.

3) What the strict form costs, and what kcompactd buys back

Within one batch on the 3h mix (control = exact placement, no reserve):
THP fault fallback 0.05% vs 0.05-0.06%, direct reclaim 1.4M vs 1.1-1.3M
pages, allocation stalls 7.1k vs 4.8-5.6k. The bill is kcompactd:
189-191s of CPU per 3h (0.22% of the 8-vCPU guest) vs 1.1s, migrating
51-52M pages vs 3.2M, to keep 32 whole free blocks per tainted region.

Memory-full, one batch, control / refusal alone / refusal + kcompactd:
THP fallback 3.4% / 99.5% / 2.4%, allocation stalls 65k / 1.85M / 323k,
direct reclaim 9.2M / 131M / 61M pages, kcompactd 20s / 1s / 42s per
25min. So the watermark buys back most of what the refusal costs, but
not all of it: when memory is full, stalls stay ~5x the control's.

Your tree is clearly better on daemon cost: kcompactd 1.2s per 3h vs our
156s, 18-20s vs 53s per memory-full run (same batch). Your gated
evacuation is a worker we never built. And skipping an unmixed
gigablock for requests that have a cheap fallback was yours first; we
copied it. Your kernel did pay 4x our kswapd reclaim on the 3h mix
(17.6-19.6M vs 4.3M pages).

4) Caveats

8GB / 8 vCPU arm64 QEMU guest, two 1GB-region zones (3 + 5 regions),
4K pages. Two or three runs per arm, and costs are compared only within
one batch. Synthetic churn (anon, fork, compiles, page cache, a capped
slab storm), not your tmpfs/socket/page-table mix. Your budgets (64
gigablock visits, 256 block checks) were sized for a 254-gigablock node:
here the visit budget never binds and the block budget always does, so
the miss rate above is an upper bound for a large machine. The right
reserve size on a 256GB node is open too.

The bound behind all this, tainted <= boot + ceil(peak/r) + misses +
breaches, is machine-checked in Lean 4; sources at <URL-lean>.

5) Offer

If it helps, I can rebase two pieces onto your tree as patches: the
exact per-region free-buddy index (to replace the budgeted scan) and
the strict movable-side reserve with the kcompactd watermark. The test
suite (QEMU scripts, both mixes, the table generators) is at
<URL-suite> for anyone who wants to rerun it or point it at a bigger
box.

Thanks,
Zi
```

## Reference list (for Zi; not part of the mail)

Every figure in the mail, with the table row it comes from. "tables" = the generated
`*-tables.md` file of that note. `→` = churn → end of run.

**Section 1 (breaches and fresh opens; exact placement in every arm).**

| mail figure | source row(s) |
|---|---|
| no rule: 8–11 fresh per 3 h | `14-reserve-watermark-tables.md`, production table, `steer4agecap/run1–3`: fresh claims 11 (11), 8 (8), 11 (11) |
| no rule: 64–144 per 25 min memory-full | `14-…-tables.md` pilot table `steer4pilotcap/run1–2`: 77 (77), 64 (64); `14` §8.2 table, `steer4pilotcap/run3`: 144 → 144 |
| reserve + escape: 1.9k–5.7k breaches / 25 min, 50–85 opens | `11-movable-reserve-tables.md` "Summary (pilot mix)", `steer7pilotcaprsv8/run1` 5728 / 83, `steer7pilotcaprsv32/run1` 3272 / 67, `/run2` 2183 / 50, `steer7pilotcaprsv128/run1` 1878 / 85, `steer7pilotcaprsv32nowm/run1` 2346 / 57 |
| reserve + escape: 8.7k / 3 h, 8 opens | `11-…-tables.md` "Summary (production mix)", `steer7agecaprsv32/run1`: 8656 ; 8 (8) |
| soft watermark: 8.4k–18k / 3 h, 5–11 opens | `14-…-tables.md` production, `steer10agecaprsv32wm/run1` 18053, 5 (5) → 5; `/run2` 8362, 10 (10) → 11 (11) |
| soft watermark: 4.3k–5.3k / 25 min, 84–122 opens | `14-…-tables.md` pilot, `steer10pilotcaprsv32wm/run1` 4334, 122; `14` §8.2, `steer10pilotcaprsv32wm/run2` 5 345, 84 |
| strict: 0 breaches, 0 fresh in the churn, every run | `11-…-tables.md` pilot `steer9pilotcaprsv32strict/run1–3`, `…rsv128strict/run1–2`, production `steer9agecaprsv32strict/run1` (0 ; 0 (0) → 1 (1)); `14-…-tables.md` `steer9agecaprsv32strict/run1–2`, `steer10agecaprsv32wmstrict/run1–2`, `steer9pilotcaprsv32strict/run1–4`, `steer10pilotcaprsv32wmstrict/run1`; `14` §8.1 (`steer10/11/12…strict`, `mov_breach 0`, 0 → 1) and §8.2 (`steer9…/run5`, `steer10…wmstrict/run4`); `16-…-tables.md` `steer10…wmstrict/run3` and pilot `/run2` (mov_breach 0, 0 (0) → 1 (1)). **Exception not in the mail:** r = 8 strict (`steer9pilotcaprsv8strict/run1–2`) had 2 and 1 forced fresh claims with 0 breaches; the mail's table is r = 32 only. |
| "the only fresh region is the final slab storm's, forced" | `15` §5 table note "the capped storm's first claim, 2 s into phase 1"; `14` §8.1 bullet 1; `16` §3 table "1 (region 7, at the storm, +10 824 s)" |
| "reserve of 32 free pageblocks" | `vm.steer_reserve = 32`, `14` §5 item 1 |
| "at 25 % headroom most of the soft variants' opens were transient; with memory full they were not, and those runs end where the control ends" | `14` §5 item 2 ("most of them transient"); end states: `14-…-tables.md` soft production rows 4 / 3 at the end with 5 clean regions (as strict), soft pilot `steer10pilotcaprsv32wm/run1` 6 / 6 with 2 clean (control `steer4pilotcap` 5 / 7, 6 / 6 with 1, 2); escape pilots `11-…-tables.md` 6–7 label at the end |
| "my reading for patch 3 is that it behaves like the first row" | **judgement call, not measured**: our unit is a 1 GiB region, his patch 3 acts per pageblock under v7.3's list-order placement; the mail says "my reading" |

**Section 2 (misses).**

| mail figure | source row(s) |
|---|---|
| 64-entry sample, four clean Normal regions within 0.5–3 s, 4–5 fresh claims per run | `12-region-index.md` §2.1 table rows "(`08` `steeragecap/run1`) … 452 / 5 → 593 / 5" and "(`08` `steeragecap/run2`) … 469 / 4 → 609 / 4"; §2.2 fresh-claim table "(`08` `steeragecap/run2`) region 5, +0.6 s … 4 at +1.3 s"; text `08` §3.2. Note: `08` had no forced counter, so "miss" is inferred from timing (erratum in `08` §3.2) |
| exact index: unforced fresh claims 0 | `12` §2.1 "fresh = forced in every run at every snapshot"; `14-…-tables.md` `steer4agecap/run1–3` 11 (11), 8 (8), 11 (11) |
| bounded walk never missed | `12` §1 "`walk_miss` stayed 0"; `14` §8.1 table `walk_miss` 0 in three runs |
| his partial scans 73–97 per 3 h, 221–259 per 25 min, full 0 | `16-…-tables.md` "His counters next to ours", production `gigaagecap/run1` 0 → 0 / 97 → 97, `/run2` 0 → 0 / 73 → 73; pilot `gigapilotcap/run1` 0 / 259, `/run2` 0 / 221 |
| 256-block budget ends every failing scan; falls through to an unmixed gigablock | `16` §5.1 paragraph 1 |
| opened 5–6 of 8 regions (3 h), 7 of 8 (memory-full) | `16-…-tables.md` production "regions opened beyond boot, label view": 5 → 5 (1,2,5,6,8), 6 → 6 (1,2,3,5,7,8); pilot 7 → 7 in both runs. (page_owner view at the end: 6 and 5 of 8 production, 7 and 8 of 8 pilot — the brief's "7–8 of 8" is the page_owner end count) |
| first at +0.6 s | `16` §4 table "first fresh opens": region 8 +0.6 s in both pilot runs |
| 2–38 blocks residue per opened region | `16` §3 paragraph after the table ("the 2–38-block residue his misses leave in every other region"), from the per-region tables at `p5-before`; pilot: 4–38 blocks (`16` §4 "the opened regions 4–38 blocks") |
| strict ends both mixes at boot + 1 | `16-…-tables.md` regions label / page_owner end 4 / 3 for every `steer10…wmstrict` row (boot = 3 label) |

**Section 3 (cost, same batch only).**

| mail figure | source row(s) |
|---|---|
| 3 h mix, same batch: control = `steer4agecap/run3`; strict = `steer10agecaprsv32wmstrict/run1–2` (batch 2026-10-31 02:51, `14` §3.3 and `15` §5 caveat) | |
| THP fallback 0.05 % vs 0.05–0.06 % | `14-…-tables.md` production: 2.6 / 4786 vs 2.5 / 4838, 2.9 / 4919; `14` §3.2 table |
| direct reclaim 1.4 M vs 1.1–1.3 M | same rows, "pgsteal direct / kswapd churn (M)": 1.4 vs 1.1, 1.3 |
| allocation stalls 7.1 k vs 4.8–5.6 k | same rows, "allocstall run": 7067 vs 4835, 5571 |
| kcompactd 189–191 s vs 1.1 s; 0.22 % | `14-…-tables.md` cost side, "kcompactd CPU s churn": 1.1 vs 189.0, 190.9; 0.22 % = 190 / 10 800 / 8, `14` §3.3 bullet 1 |
| migrating 51–52 M vs 3.2 M | cost side "pgmigrate_success churn (k)": 3229 vs 51822, 50877 |
| memory-full, same batch: control / refusal alone / refusal + kcompactd | `14` §8.2 table: `steer4pilotcap/run3`, `steer9pilotcaprsv32strict/run5`, `steer10pilotcaprsv32wmstrict/run4` (wave 2); same rows in `14-…-tables.md` "Review batch of 2026-11-03/04 → Pilot mix" |
| THP fallback 3.4 % / 99.5 % / 2.4 % | §8.2: 19.9 k / 588 k, 280.6 k / 282 k, 14.2 k / 595 k |
| stalls 65 k / 1.85 M / 323 k | §8.2 allocstall: 65 425, 1 845 696, 322 830 |
| direct reclaim 9.2 M / 131 M / 61 M | §8.2 pgsteal direct: 9.2, 131.2, 61.0 |
| kcompactd 20 s / 1 s / 42 s | §8.2 kcompactd CPU: 19.8, 1.1, 41.7 |
| stalls ~5× the control's | §8.2 text "allocation stalls 4.9×" |
| his kcompactd 1.2 s per 3 h vs our 156 s | `16-…-tables.md` production cost side, kcompactd CPU s churn: `gigaagecap/run1–2` 1.2, 1.2 vs `steer10…wmstrict/run3` 156.4 (same 18:18 batch; runs 1–2 of steer10 are another batch and are not used) |
| 18–20 s vs 53 s memory-full | `16-…-tables.md` pilot cost side: `gigapilotcap/run1–2` 19.8, 18.2 vs `steer10pilotcaprsv32wmstrict/run2` 53.3 |
| his kswapd reclaim 17.6–19.6 M vs 4.3 M | `16-…-tables.md` production cost side "pgsteal direct / kswapd, churn": 17.62, 19.60 vs 4.28 |
| "skipping an unmixed gigablock for requests with a cheap fallback was yours first" (R4) | `16-…-tables.md` "His counters", "mix avoided / mix fallback" (67 / 0, 47 / 7); our R4 = patch 12, `14` §8.1. **Check:** that his "mix avoided" mechanism is what Zi wants to call R4 |

**Section 4 (caveats).** Guest geometry: `16` §2 "Geometry" and §6 "Scale"; runs per arm: `15` §5 caveats,
`16` §6 last bullet; budgets 64 / 256 and the 254-gigablock node: `16` §5.1 and §6 "Scale"; reserve size on a
256 GiB node open: `16` §5.3 bullet 4 (`15` §8 item 7). Lean: `specs/MMSpecs/MMSpecs/ModelGaps.lean`,
`Combined.taint_bound_general` (`15` §3; `lake build` clean on 2026-11-02).

**Numbers deliberately left out of the mail.** The 1 GiB hugetlb probe at the end of runs (it measures
class A/B pins, `13`; reads 0–1 of 3 on his kernel and 1 of 3 on ours before a journal flush); the clean-region
counts (5 of 8 vs his 0–3); the r = 8 strict exception above; cross-batch figures (patch 9 alone on the 3 h mix,
the 2026-10-31 pilots of `14` §4).
