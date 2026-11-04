# 25 — The contract at L nested levels: 64 KiB, 2 MiB, 512 MiB at once

Date: 2026-11-04. Lean: `specs/MMSpecs/MMSpecs/Hierarchy.lean` (new, 1 400 lines, imported from
`MMSpecs.lean`); `lake build` clean, no `sorry`; `#print axioms` of every theorem named below:
`propext`, `Classical.choice`, `Quot.sound` only (`ceil_ceil`: `propext`, `Quot.sound`). Design
note only — nothing here was built or run; the production form of `15` §6 is unchanged.

**The goal this serves.** The project is a formalized, specified, bounded anti-fragmentation
mechanism for the page allocator: a contract between the allocator and a replaceable placement
policy, with a proved bound on how far non-movable memory spreads, stated in live volume. The
1 GiB region is the unit the bound has been *measured* at because it is the hardest contiguity
case and can be counted exactly; the contract itself is stated for any contiguity unit. This note
answers the question of 2026-11-04: what the contract and its bound become when several
protected sizes are wanted at once — 64 KiB mTHP, 2 MiB THP, and a 512 MiB or 1 GiB unit — and
what a kernel series for it would have to do. The answer is one theorem applied at every level of
a nest, plus three design costs that the one-level case did not have (§6).

**Lineage.** The per-level rules are Johannes Weiner's freelist hygiene (the base invariant at the
smallest level), his per-cpu block ownership (what makes the up-chain check free on the fast path,
§4.3) and his `defrag_mode` slow path (now per level, §4.5); the unit-as-accounting-object,
fill-tainted-first, evacuation, refusal on the non-movable side and *whole-run relabelling of every
block a claim covers* are Rik van Riel's (GigaBlocks and the October 2026 type-follows-content
series, `research/linux-mm-patchsets.md` §B.3.3); the per-depth density thresholds are Martin
Farach-Colton's packed-memory-array invariant, inverted (§7). What this study adds is the
contract as a statement about *paths* in the nest, the proof that the one-level bound holds at
every level simultaneously, the composition of the bounds, and the identification of where the
composition is weak.

## 1. The model (`Hierarchy.lean` §1–2)

A `Tree` has levels `0, 1, …, L`: level 0 is the pages, every level-`j` unit has one parent at
level `j+1`, every level-`(j+1)` unit has exactly `K j` children (`fiber_card`). The state is the
content of every page — `free`, `mov`, `nm` — plus one running peak per level. A unit is
**tainted** when some page below it is non-movable, **wholly free** when every page below it is
free, **mixed** when neither (movable content only). Taint climbs (`tainted_par`), wholly-free
descends (`whollyFree_anc_mono`).

**The view at level `j`** (`view s j`) is the one-level state `Combined.MState` whose bins are the
level-`(j+1)` units and whose slots are their level-`j` children: `live` = tainted children,
`mov` = mixed children, so `K_j − live − mov` = wholly free children (`live_add_mov_le`,
`live_add_mov_lt`). The view's total is the number of tainted level-`j` units (`view_total`), its
tainted count the number of tainted level-`(j+1)` units (`view_nrTainted`). At level 0 the view
is literally the one-level model: slot = page. This is the whole idea: **the one-level contract
is not generalised, it is instantiated once per level**, and the levels are tied together only by
the fact that one page change moves one child in one bin of each view.

**Three modelling choices**, each with its reason:

1. *"Free" means wholly free.* The reserve `r_j` of a tainted level-`(j+1)` unit is counted in
   wholly free children — children with no content at all — not in children that are clean and
   have room of their own. This is `11` §5.2 at every level (a claim takes a whole sub-unit, so the
   reserve must be counted in whole sub-units), it is what a movable allocation of the child's
   size needs, and it keeps the reserve a per-parent counter. The finer variant ("clean and within
   its own reserve") is a refinement with the same theorems; §4.2 says what it would buy.
2. *A claim takes a wholly free unit.* A non-movable page lands either in a tainted unit (at the
   lowest level, a tainted 64 KiB unit with a free page) or by opening a chain of wholly free units
   under the lowest tainted ancestor. Opening a clean unit that already holds movable content is
   not a step. This is today's rule — a claim under `ALLOC_NOFRAGMENT` takes an order-≥ 9 buddy,
   never a block with movable content in it — and it is what keeps every level's transition a
   single `GStep` (a clean-with-content child becoming tainted would be `freeMov; alloc` at the
   parent, which the proof could absorb, but the kernel does not do it and the finer placement it
   allows is exactly the mixing that §6.1 prices).
3. *A non-movable free is the relabel event.* As in `Refinement` (`20` §1), the death of
   non-movable content inside a unit is invisible to the model until the unit's label is cleared;
   the model's `freeNM` is that relabel. At a level where the ancestor thereby becomes clean *but
   not wholly free*, the parent sees `live − 1, mov + 1` — a movable landing from its point of
   view — and the step carries the parent's `mov` rule as a side condition. The kernel does the
   same thing today without noticing: a block is relabelled only when it is wholly free, and a
   wholly free block turning movable is `relabel` under the strict rule's relabel clause.

**Steps** (`HStep`, §3 of the file) change one page and are stated with the one-level
hypotheses at every level the change is visible at:

| step | levels where something happens | one-level hypothesis there | per-level tags |
|---|---|---|---|
| `allocNM ℓ` (free → nm) | every level `j` whose ancestor of `ℓ` is clean: the parent gains a tainted child (`alloc` into a tainted parent at the lowest such level, a fresh open at every level below it); above the lowest tainted ancestor, a stutter | the ancestor is wholly free; the parent is admissible for the level's oracle (`Adm`: shown and tainted while the oracle shows a tainted bin with room, else clean — `Refinement.pickIf`'s test); a clean parent passes the level's `openFresh` | `missCost`, `openBreach`, fresh = [parent clean] |
| `allocMov ℓ` (free → mov) | every level whose ancestor was wholly free: the parent's child turns mixed (`allocMov`); above, a stutter | the parent's `mov` rule — **the up-chain check** (§4.3) | `movBreach` |
| `freeMov ℓ` (mov → free) | every level whose ancestor becomes wholly free (`freeMov`) | none | — |
| `freeNM ℓ` (nm → free) | every level whose ancestor becomes clean: `freeNM`, and if the ancestor is mixed afterwards also `allocMov` on the intermediate view | in the mixed case, the parent's `mov` rule on the intermediate view | `movBreach` on that view |

Tags are functions of the level, summed pointwise along a trace (`HTrace`). Per-level parameters
(`Params`): the reserve `r j`, the movable-side rules `R j` of the level-`j` view (`Rules.reserve`,
`Rules.escape`, `Rules.none` as in `ModelGaps`), the oracle `obs j` (the per-level index or a
sample). `strict T r obs` is the reserve rule at every level.

## 2. What is proved

**The invariant** (`HInv`): `Combined.GInv` at every tracked level, for the view. **`hstep_hinv`**:
every `HStep` keeps it. The proof is per level: the view either does not change (a stutter —
the peak is refreshed to `max peak total` and `total ≤ peak` keeps it), or changes by exactly the
`GStep` the table names, and `Combined.ginv_step` does the rest with the one-point policy
`Refinement.pickIf`. No new invariant was needed; the one-level invariant per level is inductive
for the hierarchical step. `htrace_hinv` lifts it to traces; `start_hinv` says what a start state
owes (`Start`: at every level the peak covers the current count and every tainted unit is within
its reserve — the boot state with its boot taint).

**(a) The per-level bound** — `taint_bound_level`: for every level `j < L`, from an admissible
start, along any trace,

> tainted level-(j+1) units ≤ boot_{j+1} + ⌈peak(tainted level-j units) / r_j⌉ + misses_j + breaches_j.

At `j = 0` the "tainted level-0 units" are the non-movable pages and this is
`Combined.taint_bound_general` with slot = page. At `j = 2` of the worked example it reads:
tainted 512 MiB units ≤ boot + ⌈peak tainted 2 MiB blocks / r_2⌉ + misses_2 + breaches_2.

**(b) The bounds compose** — `peak_chain`: the running peak of tainted level-`(j+1)` units is
itself bounded by the level-`j` bound (a trace induction: the peak is a max over prefixes, each
prefix satisfies (a), and the bound is monotone along the trace). Hence `taint_bound_chain`:
tainted level-`(j+1)` units ≤ `chainBound j`, the level-`j` bound with the level-`(j−1)` bound
substituted for its peak, down to the page peak. Two closed forms:

* `taint_bound_product` (and `taint_bound_strict_product` under strict rules and exact
  indexes): with no error terms and no boot taint below level `j`,
  > tainted level-(j+1) units ≤ boot_{j+1} + ⌈peak non-movable pages / (r_0 · r_1 ⋯ r_j)⌉,
  by the nested-ceiling identity ⌈⌈p/a⌉/b⌉ = ⌈p/(ab)⌉ (`ceil_ceil`).
* `taint_bound_closed`: in general,
  > tainted_{j+1} ≤ boot_{j+1} + ⌈peak_pages / (r_0 ⋯ r_j)⌉ + Σ_{i<j} (boot_{i+1} + misses_i + breaches_i) + misses_j + breaches_j,
  by ⌈(x + y)/r⌉ ≤ ⌈x/r⌉ + y (`ceil_add_le`): every unit of boot taint, miss or breach at a lower
  level costs at most one unit at the top (the exact chain charges it ⌈·/r_{i+1}⋯r_j⌉, which the
  weak form rounds up).

**Both error terms vanish under the strict rules and exact indexes.** `hstep_strict_breaches`:
under `strict` no step breaches at any level (`openBreach_zero` and `movBreach_reserve`, level by
level); `hstep_exact_misses`: under an exact index at a level no step misses there. So
`taint_bound_strict_exact`: tainted_{j+1} ≤ boot_{j+1} + ⌈peak_j / r_j⌉ at every level, and the
product form above.

**(c) The one-level theorem is the L = 1 instance** — `hstep_level0`: at level 0 every `HStep` is
exactly one `GStep` of `Combined` with the same three tags, under the one-point policy; the
side conditions of `allocNM` at level 0 are `Adm` and `openFresh`, i.e. `MSampledAdmissible` and
`R.openFresh`, and the miss/breach/fresh tags are `missCost`, `openBreach` and `[live = 0]`. So
(a) at `j = 0` is `taint_bound_general`'s statement, derived from `ginv_step` through the same
invariant. The converse (every `GStep` of the level-0 view lifts to an `HStep` by picking a page in
the bin) is true and not proved; it is not needed for the bounds.

**(d) Each level's error terms are needed and tight** — two-level counter-models on eight pages
(four units of two pages in two tops of two units; `Two.T2`), `decide`-checked:

* `Two.miss_needed`: exact index at level 0, strict reserves (`r_0 = 1`, `r_1 = 2`), and at level 1
  an oracle that hides the one tainted top in exactly the state "top 0 holds one tainted unit and
  nothing else" (`Sampled.hideOnce` one level up). Two pages fill unit 0; the third must open a
  unit; the level-1 oracle shows nothing although top 0 has a wholly free unit; the
  admissible-as-observed policy opens top 1. Two tainted tops at a peak of two tainted units with
  `r_1 = 2`: the strict bound says 1; one miss at level 1, zero breaches, and the bound with the
  miss term is met with equality.
* `Two.breach_needed`: exact indexes, the escape rule at every level. Four movable pages fill
  top 1; a non-movable page opens unit 0 of top 0; the escape clause (every clean top is full)
  lets a movable page into unit 1, the last free unit of tainted top 0 — one breach at level 1,
  none at level 0; unit 0 fills; top 1's movable pages leave; the next non-movable page finds no
  tainted unit and no tainted top with room and opens top 1. Two tainted tops at a peak of two
  tainted units, no miss, exactly the strict bound plus the breach.

The lower-level terms are needed by the one-level counter-models (`sampled_bound_fails`,
`escape_bound_fails`) read at level 0, and `taint_bound_closed` says how they propagate.

**The hook contract on paths** (§8 of the file). `PathOK P s ℓ` is the side condition of
`allocNM`: the page is free, every clean ancestor is wholly free, and at every level where the
ancestor is clean the parent is admissible for that level's oracle and, if clean itself, passes
`openFresh`. `HAdmissible P π`: every page the policy returns is `PathOK`. `pathOK_step` /
`hadmissible_step`: every admissible choice is an `HStep` — the hierarchical `pstep_sub_step`,
so every bound holds along the traces of every admissible policy. `CandPathPolicy` is the hook's
return type (a page on the kernel's path list, or refusal) and `candPath_admissible` says every
program is admissible — the kernel's per-level lists carry the obligation, as in `21`.
`hadmissible_choice`, `refuse_hadmissible` as before. `pathOK_iff_candidates`: with the exact index
at every level, a page is path-admissible iff its parent at each clean level is on that level's
one-level candidate list `mcandidates` (`HookPolicy.candidates` with `mov`) and the clean
parents pass `openFresh`: **the candidate list becomes a list of paths**, one entry per level.

**What the kernel must enforce per level** (the analogue of `10` §3b (i)–(iii)), for every
tracked level `j`, with `r_j` wholly free level-`j` children per tainted level-`(j+1)` unit:

* **(i) movable landings.** A movable allocation whose first content lands in a wholly free
  level-`j` unit, an evacuation or compaction target doing the same, *and a relabel that turns a
  tainted level-`j` unit into a clean one with movable content*, may not leave the tainted parent
  with fewer than `r_j` wholly free children (`live + mov + 1 + r_j ≤ K_j` before the landing;
  for the relabel, on the view after the label clears). Checked at every level where the landing
  flips a wholly free ancestor to mixed — the up-chain check (§4.3).
* **(ii) fresh opens.** The first taint of a clean level-`(j+1)` unit may only enter one with at
  least `r_j` wholly free children (`mov + r_j ≤ K_j`), and only when the level-`j` index shows no
  tainted level-`(j+1)` unit with a wholly free child.
* **(iii) non-movable content may use the reserve**: a claim into a tainted unit is never
  refused by (i)–(ii); that is what the reserve is for.
* **(iv) the level-`j` index is complete** for "a tainted level-`(j+1)` unit with a wholly free
  child exists" (`MExact (obs j)`); a sampled list at any level pays that level's miss term.
* **(v) claims take wholly free units** at every level below the entry level, relabelling the
  whole chain (§4.1) — the hypothesis that makes the model's steps the kernel's.

Under (i)–(v) the guarantee is `taint_bound_strict_exact` at every level and
`taint_bound_strict_product` at the top.

## 3. The three-level worked example

4 KiB pages; protected sizes 64 KiB (mTHP), 2 MiB (THP), 512 MiB. Levels and fan-outs:

| level | unit | children | `K_j` | today's object |
|---|---|---|---|---|
| 0 | page | — | — | `struct page` |
| 1 | 64 KiB | 16 pages | `K_0 = 16` | *becomes the pageblock* (§4.1) |
| 2 | 2 MiB | 32 × 64 KiB | `K_1 = 32` | today's pageblock; `HPAGE_PMD_ORDER` |
| 3 | 512 MiB | 256 × 2 MiB | `K_2 = 256` | above `MAX_PAGE_ORDER` (order 10 = 4 MiB): a counting unit on the contiguous-range path, exactly as the 1 GiB region is today (`steer_nm[]` per region, `alloc_contig_range` to take one) |

The level-`j` view has bins = level-`(j+1)` units; `r_0` = free pages kept per tainted 64 KiB
unit, `r_1` = wholly free 64 KiB units kept per tainted 2 MiB block, `r_2` = wholly free 2 MiB
blocks kept per tainted 512 MiB unit. With `r_0 = 4, r_1 = 4, r_2 = 32` the three per-level bounds
read: tainted 64 KiB units ≤ boot + ⌈peak nm pages / 4⌉; tainted 2 MiB blocks ≤ boot + ⌈peak
tainted 64 KiB units / 4⌉; tainted 512 MiB units ≤ boot + ⌈peak tainted 2 MiB blocks / 32⌉ — each
the statement that matters for the THP size one level up (2 MiB THP capacity is the second). The
product form is tainted 512 MiB units ≤ boot + ⌈peak nm pages / 512⌉: every tainted 512 MiB unit
accounts for 2 MiB of peak non-movable content. That is §6.1's point: with mixing allowed at the
lower levels the top-level guarantee is the *product of the reserves*, not of the fan-outs, and
it recovers today's "64 MiB of non-movable content per tainted region" (`r = 32` whole blocks of
2 MiB) only with `r_0 = K_0 = 16` and `r_1 = K_1 = 32`, i.e. no movable content inside tainted
64 KiB units and blocks — which is what today's label semantics enforce by construction.

On this host's 64 KiB base pages the same three levels are: page = 64 KiB; 2 MiB = 32 pages
(a contiguous-PTE unit, order 5); 512 MiB = `HPAGE_PMD_SIZE` = the pageblock. The contract does
not change; only which level is the buddy's pageblock and which is above `MAX_PAGE_ORDER`.

## 4. What a kernel would have to become

### 4.1 The pageblock is the smallest level

`11` §5.2: `K` must be counted in whole sub-units that a claim takes, because the claim path
takes buddies of order ≥ `pageblock_order` under `ALLOC_NOFRAGMENT` and a reserve counted in pages
is unclaimable fragments. Hence the smallest protected size must be the pageblock:
`pageblock_order = 4` on 4 KiB pages for a 64 KiB level. Consequences: the migratetype bitmap
grows 32× (4 bits per 64 KiB = 8 KiB per GiB, fine); the many places that assume
`pageblock_order == HPAGE_PMD_ORDER` — compaction's target order, `defrag_mode`'s watermark
order, `MIGRATE_HIGHATOMIC` reservation granularity, khugepaged's collapse unit, the pcp batch
sizing — each have to be told which *level* they mean (§4.5). A 64 KiB unit's label is the content
class of its pages ("non-movable iff labelled", sticky until wholly free and relabelled), so no
per-page content bit is needed: the smallest level's label is R1 of `04` at that granularity.

### 4.2 Whole-run relabelling (Rik's rule) and the entry level

A claim larger than the smallest level — an order-9 non-movable allocation on 4 KiB pages, or
any claim whose buddy spans several 64 KiB units — relabels every unit the run covers
(`research/linux-mm-patchsets.md` §B.3.3: "Moving the free pages of a multi-pageblock buddy
without changing every covered pageblock's type would put movable-typed blocks on a non-movable
free list"). In the model this is a sequence of `allocNM` pages inside one wholly free unit at the
run's level: the first page opens the chain from the entry level down, the rest are stutters above
level 0. Rule (v) is this: the chain opened by a claim is wholly free, so nothing below the entry
level is mixed when it is labelled.

The *entry level* is found bottom-up, not top-down: the lowest level at which some tainted unit
has a wholly free child (level 0: a tainted 64 KiB unit with a free page — the own-type free list;
level 1: a tainted block with a wholly free 64 KiB unit; level 2: a tainted 512 MiB unit with a
wholly free block — today's per-region index), then top-down from that unit through wholly free
children. Reading "descend through tainted children with room" top-down within one top unit would
open a clean child in it while another top unit has a tainted child with room: a miss at the lower
level, and `taint_bound_closed` charges it to the top. The per-level indexes make the bottom-up
search `L` lookups.

The finer variant of choice 1 — count a child as "free" when it is clean and within its own
reserve, not only when wholly free — lets a claim open a block that already holds movable 64 KiB
units, saving wholly free blocks for 2 MiB THP; it is the same theorems with `mixed` redefined
and the up-chain flip condition "the child's own free count crossed `r`" cached per child. It
costs one more counter per unit and is where the escape-rule breaches of `11` §3.2 would reappear
one level down.

### 4.3 The up-chain check on the movable fast path, and why it is O(1)

Rule (i) at every level: a movable page landing in a wholly free 64 KiB unit must check its block
(if tainted: keeps `r_1` wholly free units), and if the block was wholly free, the 512 MiB unit
(if tainted: keeps `r_2` wholly free blocks), stopping at the first ancestor that was not wholly
free — `reserve_mov_of_whollyFree_parent` says the check below a wholly free unit is vacuous. In
the worst case this is `L` counter reads and compares per movable page; movable allocations are
the fast path.

What makes it O(1) is Johannes Weiner's per-cpu block ownership: a pcp refills by taking a whole
free unit (a 64 KiB unit, or a block), and *that* is the movable landing the chain is checked for,
once per refill; the pages served from the owned unit afterwards are stutters at every level
(`allocMov` with the ancestor already mixed). Without ownership the same effect comes from a
cached per-unit flag "a movable landing here is within every ancestor's reserve", recomputed when
an ancestor's wholly-free count crosses its reserve — a crossing costs a fan-out's worth of flag
updates (16, 32 or 256), which is rare and bounded by the number of tainted units, i.e. by the
theorem. The strict refusal (patch 9's `steer_mov_pick`) becomes a refusal at the level whose
reserve the landing would breach; `19` §5's lesson that it should redirect rather than fail
applies at each level: redirect to a clean unit *of the same level* with room, which the per-level
index knows.

### 4.4 The tree index

Entries only at tainted nodes: a tainted node carries `live` (tainted children), `mov` (mixed
children) and a way to find a wholly free child (a bitmap of `K_j` bits: 16, 32 or 256 bits, i.e.
2, 4 or 32 bytes). Clean nodes need nothing beyond "wholly free or not", which is their parent's
bitmap bit. The number of entries at level `j+1` is bounded by `taint_bound_level`, so the index
is as small as the mechanism keeps the taint. Metadata if every unit carried its counters anyway:
about 4 B per 64 KiB unit, 8 B per block, 40 B per 512 MiB unit — some 70 KiB per GiB, 0.4 % of
the memmap. Per level, the lists the one-level kernel has today: "tainted with a wholly free
child" (the candidates of rule (ii)), and the fullness buckets of `04` §3.1 for the hook.

Update cost: one page allocation or free walks up its ancestors updating the counters where the
flip happens and stops at the first level with no flip (`live_next_ne` / `mov_next_ne` are the
statement that nothing else changes). Amortised that is O(1): a wholly-free → mixed flip at level
`j` requires the whole level-`j` unit to have been free, which the previous flips paid for. Worst
case `L` counter updates. The one-level kernel's `steer_nm[]` / `steer_free_blocks[]` per region
are the `L = 1` case of exactly this.

Candidate descent cost: bottom-up entry-level search, `L` lookups in per-level lists; then
top-down through wholly free children, one bitmap scan per level (`ffs` on 16/32/256 bits). The
hook sees the path: per level, the candidate list of that level (`pathOK_iff_candidates`), and
returns a page, i.e. a path, or refuses.

### 4.5 Per-level watermarks, evacuation, `defrag_mode`

The kcompactd watermark of patch 11 (keep ≥ `w` wholly free blocks in a tainted region, compact
when below) is a per-level quantity: `w_1` wholly free 64 KiB units per tainted block (what 64 KiB
mTHP and the next claim need), `w_2` wholly free blocks per tainted 512 MiB unit (what 2 MiB THP
needs). `18`'s result that the pass is cheap but its floor is absolute (`19` §5: never reached on
a 61-region zone) suggests the floor should be a fraction of `K_j` per level rather than a count.

Evacuation (`23`) is `freeMov` then `allocMov` into a clean unit *of the same level*; the model
covers it (`hstep_hinv` for both steps, the landing under rule (i), which a clean target
satisfies by `live = 0`), so a per-level worker cannot break any level's bound; its job is
liveness per level — keeping a tainted unit with a wholly free child available at each level —
which is not proved, as before. The natural order is lowest level first (cheapest moves, 64 KiB
units out of a tainted block) and the top level only when the block-level reserve cannot be
restored, which is the `defrag_mode` generalisation: direct reclaim/compaction at level `j` to
*produce a wholly free level-`j` unit inside a tainted level-`(j+1)` unit*, Weiner's reclaim-storm
fix applied at the level the request needs. `defrag_mode`'s own watermark (free pages at
`pageblock_order`) becomes the level-1 watermark and no longer says anything about 2 MiB THP.

### 4.6 Zone boundaries and holes

A level-`(j+1)` unit cut by the zone end or a memory hole has fewer than `K_j` children and is
not a `Tree` unit (`fiber_card`). Today the 1 GiB regions that are not wholly inside the zone are
left out of the count (`19`: 61 regions of a 64 GiB zone). In a nest a partial unit exists at
every level at each boundary — at most one per level per edge — and the same choice has two forms:
leave it *untracked* (never a candidate for a fresh open, its content not counted, its pages
served by the ordinary paths), or count it as *boot taint* at its level (it may be opened like a
tainted unit, costs one in `boot_{j+1}`). Untracked is what the kernel does today and is the
reading the theorems support (a smaller `K` per unit is not in the one-level model either);
boot taint is the conservative reading for a zone whose boundary units are many (a zone of a few
hundred MiB under a 512 MiB level has mostly boundary).

## 5. What a series would involve, and where its risk is

Honest estimate, against the one-level series of `15` §6 (patches 1–12 on v7.3):

1. **`pageblock_order` = the smallest level**, with every caller that meant "THP order" told
   which level it means. This is the largest and most diffuse change; Rik's whole-run relabelling
   is its correctness condition, and the review threads' concern about relabel churn
   (`04` §7, `20` §3.1 `flurry_explodes`) applies 32× as often. Risk: medium-high; the
   `pack_bound` of `20` §3.1 is what keeps labelled 64 KiB units ≤ ⌈peak/16⌉ and it needs the
   packing rule at level 0, which the own-type free lists give only with Weiner's ownership or
   the prototype's `pack` refill.
2. **Per-level counters and bitmaps**, ≈ 0.4 % of the memmap, updated on the up-chain walk.
   Risk: low for memory, medium for the `zone->lock` section: today's `steer_free_blocks[]`
   update is one counter per claim; now it is up to `L` counters and a bitmap bit per label
   change. The pcp layer hides most of it only if units are claimed whole (§4.3).
3. **The up-chain check** on movable allocations. Risk: the fast-path cost, unless it rides on
   block ownership. The one-level refusal cost `19` measured (direct reclaim, THP fallback
   3.37 % memory-full) would be paid at three levels; "redirect, not fail" (TODO, first item)
   is a precondition, not a follow-up.
4. **The pcp lists.** The stale-index hazard (`20` §3.2) is per smallest unit: a pcp entry whose
   list type disagrees with its 64 KiB unit's current label pollutes under `ALLOC_NOFRAGMENT`.
   32× more units means 32× more relabel events against the same drain discipline. Risk: this
   is where a correctness bug would live; the fix is the one `20` names (drain before relabel,
   or a label re-check on the pcp allocation path), now exercised constantly.
5. **`defrag_mode` and the slow path per level** (§4.5). Risk: medium; the watermark sweep of
   `18` had one knob, this has one per level and the interaction between levels (a level-1 pass
   that frees 64 KiB units can break a level-2 reserve if its target is in the wrong block) is
   exactly the kind of thing the aging runs found at one level.
6. **The hook** becomes a path type (`CandPathPolicy`): per level the kernel builds the list, the
   program returns a page. Risk: low; `21` built the one-level form in a day.
7. **Measurement.** The headline stays the clean-unit count by `page_owner` per level; the
   counters per level (`claim_fresh_j`, `walk_miss_j`, `fresh_reserve_miss_j`, `viol_j`) are the
   theorem's terms per level, and `20`'s lesson about `mov_breach` not being a proxy for β applies
   at each.

Not touched by any of this: hygiene (the base invariant is at the smallest level and the proof of
`reachable_wf_hygiene` is for whatever `pageblock_order` is), the Farach-Colton reallocation
bound (some migration per update is unavoidable at every level, hence budgeted workers per level,
not avoidance).

## 6. Where the composition is weak: three hardest design points

**6.1 The price of levels.** The per-level bound is as strong as the one-level bound; the
*composed* bound is the product of the reserves, and mixing at a lower level divides the top-level
guarantee by that level's fan-out over its reserve. With `r_0 = 4` of 16 and `r_1 = 4` of 32 a
tainted 512 MiB unit is guaranteed to hold only 2 MiB of non-movable peak (§3), against 64 MiB
today. The choice at each level is between fine placement (small `r_j`, movable content allowed
inside tainted units, more 64 KiB mTHP capacity inside tainted blocks) and the guarantee one
level up. Today's kernel sits at `r_0 = K_0`, `r_1 = K_1` by its label semantics; the hierarchy
makes that a knob per level and the theorem says what each setting buys. Which per-level bound a
workload needs (2 MiB THP: the level-1 bound; 1 GiB: the level-2 bound) decides where to spend
the reserve.

**6.2 Relabel as a movable landing.** A tainted unit's last non-movable content dying does not
clear its taint in the kernel until the unit is wholly free; in the hierarchy the unit's parent
may still be tainted and at its reserve, and relabelling the child to clean-with-content is a
breach of the parent's reserve by a *free*, which cannot be refused — only the relabel can.
The model's `freeNM` carries the parent's `mov` rule for this reason; the kernel's equivalent is
"keep the label until the parent has slack, or evacuate the child's movable content first".
This is new: at one level the relabel is of a wholly free block and lands as `relabel` under the
strict rule's clause (`20` §1.1); at several levels every intermediate level has it.

**6.3 The pcp layer at the smallest level.** Everything that made the one-level series safe at
the block/pcp boundary (hygiene of pcp-served pages, the stale index, draining before
conversion) is now at 64 KiB granularity with 32× the event rate, and the only mechanism that
makes the up-chain check free (ownership of whole units by a cpu) is the one that is not in
mainline. The hierarchy without Weiner's ownership pays `L` checks per movable page or a
flag-recompute per reserve crossing; with it, the fast path is unchanged. The series depends on
that RFC more than the one-level series did.

## 7. The Farach-Colton PMA hierarchy, and where it does not correspond

A packed-memory array keeps its elements in an array of `N` cells with gaps, organised as an
implicit tree of windows; each depth `k` has an upper density threshold `τ_k` (and a lower `ρ_k`),
looser at the leaves and tighter toward the root (`FarachColton.PMA.τ_mono`, `ρ_anti`), and an
insert that violates a window's threshold rebalances the smallest ancestor window that is within
its own, spreading the elements evenly; the thresholds are chosen so that the amortised moves per
insert are O(log² N) (`PMA.pma_amortized_moves`, imported). `03` inverted the invariant for
non-movable content: pack it densely into few regions, and the taint bound is the inverted
invariant at one depth.

**What corresponds.** The nest is the PMA's window tree: level `j` units are windows of
`K_0 ⋯ K_{j−1}` cells. The per-level reserve is a per-depth density threshold: in a tainted
level-`(j+1)` unit, movable content may occupy at most `(K_j − r_j)/K_j` of the children — an
upper density `τ_j` for the *movable* content of tainted windows, with the freedom to choose it
per depth, and the same monotonicity question (the example's `r_2/K_2 = 1/8`, `r_1/K_1 = 1/8`,
`r_0/K_0 = 1/4` is "tighter at the leaves", the opposite of a PMA, because what is protected is
the leaf-size allocation's room; a THP-first setting would make it tighter at the top). The
rebalance is evacuation/compaction at the smallest level that restores the invariant (§4.5), and
`Realloc.lower_bound_log_inv_eps` is why some of it is unavoidable. `free_cells_lower` (a window
within its threshold has at least `(1 − τ_k)` of its cells free) is, inverted, exactly the
counting step of every per-level proof: a full tainted unit within its reserve has at least `r_j`
tainted children (`Combined.total_ge_unbreached` at level `j`).

**What does not.** (1) The PMA's thresholds hold for *every* window; ours hold only for *tainted*
windows, and clean windows may be arbitrarily full of movable content — the invariant is
asymmetric because one of the two contents can be moved and the other cannot, and the goal is to
keep the immovable one in few windows, not spread it. (2) The PMA's guarantee is an amortised
move count and its invariant is maintained by moving; our guarantee is a worst-case *count* of
tainted windows that holds with no movement at all (movement is for liveness), and what the
invariant bounds is where the immovable content may *enter*, which a PMA never restricts.
(3) A PMA has one element type and one array; here level `j`'s bins are level `j+1`'s slots, and
the composition of thresholds multiplies (§6.1) where the PMA's thresholds interpolate linearly in
depth to make the rebalance cost telescope — the two hierarchies are tuned for different
objectives, count versus moves, and there is no reason the PMA's linear interpolation is the
right profile for `r_j/K_j`. (4) The PMA's leaves are the array cells; ours are pages, but the
unit of *survival* is a slab page or an object inside it (`09` §4.5), below the smallest level,
which is why the relabel event, not content death, is the model's free (§6.2) — a PMA has no such
layer under its leaves.

## 8. What this note does not do

It proves no liveness (a tainted unit with room stays available at each level while the workers
keep up), it builds nothing, it measures nothing. The counter-models are two levels on eight
pages; the three-level example is arithmetic. The converse lifting of `GStep` to `HStep` at
level 0 and the "clean and within its own reserve" variant are stated, not proved. The modelling
choice that a claim takes a wholly free chain (rule (v)) is the one most worth questioning for a
kernel that wants to pack 64 KiB claims into blocks that already hold movable content; the
theorems extend, the breach accounting of `11` §3.2 comes with them. The Lean is 1 400 lines; the
per-level simulation (`ginv_allocNM`, `ginv_allocMov`, `ginv_freeMov`, `ginv_freeNM`) is where a
reviewer should look first, since everything else is the one-level library applied.

## 9. Reproduce

```bash
cd ~/workspace1/repos/MM-specs/specs/MMSpecs && export PATH=$HOME/.elan/bin:$PATH && lake build   # clean, no sorry
```

```bash
cd ~/workspace1/repos/MM-specs/specs/MMSpecs && export PATH=$HOME/.elan/bin:$PATH && printf 'import MMSpecs.Hierarchy\nopen MMSpecs.Hierarchy\n#print axioms taint_bound_level\n#print axioms taint_bound_strict_product\n#print axioms Two.miss_needed\n#print axioms Two.breach_needed\n' > /tmp/ax.lean && lake env lean /tmp/ax.lean
```
