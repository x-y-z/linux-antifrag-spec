/-
# Spec 1 — Linux v7.3 anti-fragmentation (mm/page_alloc.c, mm/compaction.c)

An operational model of the page allocator's *anti-fragmentation* behaviour:
grouping by mobility, fallback with block claiming vs. single-page stealing,
`ALLOC_NOFRAGMENT`/`defrag_mode`, HIGHATOMIC reserves, per-cpu lists, buddy
merging across pageblock boundaries, and compaction's migration as an abstract
move.  Every rule is annotated with the kernel function it abstracts.

Modelling decisions (all are *over-approximations*: anything the kernel can do
is a `Step`; the model may allow a few more orderings than the kernel, so every
safety property proved about `Step` holds for the kernel):

* Which page of a free list is taken is nondeterministic (the kernel takes the
  list head; the lists are not ordered in a way that matters here).
* `__rmqueue_claim` scans orders from `MAX_PAGE_ORDER` downwards and stops at
  the first success; we allow any order that would succeed.
* Watermark boosting, kswapd wake-ups, zone boundaries, CMA and MIGRATE_ISOLATE
  are omitted.  `page_group_by_mobility_disabled` is `false`.
* Compaction is the single step `migrate`: move one movable frame to a free
  frame in a block that `suitable_migration_target` accepts.
-/
import MMSpecs.Basic

namespace MMSpecs
namespace Linux

open Zone

variable {g : Geometry}

/-! ## Allocation flags and policy predicates -/

/-- The allocation flags that influence placement. -/
structure AllocFlags where
  /-- `ALLOC_NOFRAGMENT`: set for every request when `vm.defrag_mode=1`
  (`alloc_flags_nofragment`), or when spreading from ZONE_NORMAL to DMA32. -/
  nofragment : Bool
  /-- `ALLOC_HIGHATOMIC`: a high-order atomic request. -/
  highatomic : Bool
  /-- `ALLOC_OOM | ALLOC_NON_BLOCK`: may dip into the HIGHATOMIC reserve. -/
  mayUseReserve : Bool
  deriving Repr

/-- `vm.defrag_mode=1` as a flag profile: every allocation carries
`ALLOC_NOFRAGMENT`, and (not modelled here) the slowpath keeps it, promoting
compaction of non-movable requests to `pageblock_order`. -/
def AllocFlags.defragMode : AllocFlags := ⟨true, false, false⟩
/-- Default profile on a UMA machine without DMA32 spreading. -/
def AllocFlags.default : AllocFlags := ⟨false, false, false⟩

/-- `should_try_claim_block(order, start_mt)`:
```
if (order >= pageblock_order) return true;
if (order >= pageblock_order / 2) return true;
if (start_mt == MIGRATE_RECLAIMABLE || start_mt == MIGRATE_UNMOVABLE) return true;
if (page_group_by_mobility_disabled) return true;
return false;
``` -/
def shouldTryClaim (g : Geometry) (order : Nat) (mt : MT) : Bool :=
  decide (g.pageblockOrder ≤ order) || decide (g.pageblockOrder / 2 ≤ order)
    || (mt == .reclaimable) || (mt == .unmovable)

/-- `min_order` of `__rmqueue_claim`: under `ALLOC_NOFRAGMENT` a sub-block
request may only claim *whole* blocks. -/
def claimMinOrder (g : Geometry) (order : Nat) (fl : AllocFlags) : Nat :=
  if order < g.pageblockOrder ∧ fl.nofragment then g.pageblockOrder else order

/-- `find_suitable_fallback`: the first entry of `fallbacks[mt]` whose free list
at order `c` is non-empty. -/
def firstFallback (z : Zone g) (c : Nat) (mt : MT) : Option MT :=
  mt.fallbacks.find? (fun mt' => (z.freeList c mt').card != 0)

/-- `alike_pages` of `try_to_claim_block`. -/
def alikePages (g : Geometry) (mt blockMt : MT) (freePages movablePages : Nat) : Nat :=
  if mt = .movable then movablePages
  else if blockMt = .movable then g.blockPages - (freePages + movablePages)
  else 0

/-- The whole-block claim threshold of `try_to_claim_block`:
`free_pages + alike_pages >= (1 << (pageblock_order-1))`. -/
def claimThresholdMet (g : Geometry) (mt blockMt : MT) (freePages movablePages : Nat) : Prop :=
  g.halfBlock ≤ freePages + alikePages g mt blockMt freePages movablePages

/-! ## State transformers -/

/-- `change_pageblock_range(page, order, mt)`: relabel every block covered by
the order-`o` buddy at `p` (only meaningful for `o ≥ pageblockOrder`). -/
def setLabelRange (z : Zone g) (p o : Nat) (mt : MT) : Zone g :=
  { z with label := fun b =>
      if g.blockOf p ≤ b ∧ b < g.blockOf p + 2 ^ o / g.blockPages then mt else z.label b }

/-- `set_pageblock_migratetype`. -/
def setLabel (z : Zone g) (b : Nat) (mt : MT) : Zone g :=
  { z with label := Function.update z.label b mt }

/-- `__move_freepages_block`: relink every free head of block `b` onto list `mt`. -/
def moveBlockFree (z : Zone g) (b : Nat) (mt : MT) : Zone g :=
  { z with freeMT := fun p =>
      if g.blockOf p = b ∧ (z.page p).isFree = true then mt else z.freeMT p }

/-- `move_freepages_block` followed by `set_pageblock_migratetype`: the kernel's
unit of block conversion (claim, HIGHATOMIC reserve/unreserve). -/
def relabelBlock (z : Zone g) (b : Nat) (mt : MT) : Zone g :=
  setLabel (moveBlockFree z b mt) b mt

/-- Hand frames `[p, p + 2^o)` to an allocation of type `mt`. -/
def allocate (z : Zone g) (p o : Nat) (mt : MT) : Zone g :=
  { z with page := fun q => if p ≤ q ∧ q < p + 2 ^ o then .used mt else z.page q }

/-- `expand(zone, page, low = o, high = c, migratetype = listMt)`: split the
order-`c` buddy at `p` down to order `o`, re-adding the upper halves as free
heads of orders `c-1, …, o` on list `listMt`.  `[p, p + 2^o)` is left to the
caller (`allocate`). -/
def expand (z : Zone g) (p c o : Nat) (listMt : MT) : Zone g :=
  { z with
    page := fun q =>
      match (List.range' o (c - o)).find? (fun k => q == p + 2 ^ k) with
      | some k => .free k
      | none => z.page q
    freeMT := fun q =>
      if (List.range' o (c - o)).any (fun k => q == p + 2 ^ k) then listMt else z.freeMT q }

/-- Put a free buddy of order `o` at `p` on list `mt` (end of `__free_one_page`). -/
def place (z : Zone g) (p o : Nat) (mt : MT) : Zone g :=
  { z with
    page := fun q => if q = p then .free o else if p < q ∧ q < p + 2 ^ o then .tail else z.page q
    freeMT := Function.update z.freeMT p mt }

/-- `__find_buddy_pfn`: the buddy of the order-`o` buddy at `p`.  The kernel
computes `pfn ^ (1 << order)`; for `p` aligned to `2^o` that is the right
sibling when `p` is also aligned to `2^(o+1)` and the left sibling otherwise,
which is how we state it. -/
def buddyOf (p o : Nat) : Nat := if p % 2 ^ (o + 1) = 0 then p + 2 ^ o else p - 2 ^ o

/-- `buddy_mt` as computed by `__free_one_page`: the buddy's block label when
the merge would cross a pageblock boundary, otherwise the freed type. -/
def buddyMtOf (z : Zone g) (p o : Nat) (mt : MT) : MT :=
  if g.pageblockOrder ≤ o then z.label (g.blockOf (buddyOf p o)) else mt

/-- The cross-block merge refusal of `__free_one_page`:
```
if (order >= pageblock_order) {
    buddy_mt = get_pfnblock_migratetype(buddy);
    if (migratetype != buddy_mt &&
        (!migratetype_is_mergeable(migratetype) || !migratetype_is_mergeable(buddy_mt)))
        goto done_merging;
}
``` -/
def mergeRefused (z : Zone g) (p o : Nat) (mt : MT) : Prop :=
  g.pageblockOrder ≤ o ∧ mt ≠ buddyMtOf z p o mt ∧
    (mt.mergeable = false ∨ (buddyMtOf z p o mt).mergeable = false)

instance (z : Zone g) (p o : Nat) (mt : MT) : Decidable (mergeRefused z p o mt) := by
  unfold mergeRefused; infer_instance

/-- `__free_one_page(page, pfn, zone, order, migratetype)`: merge upwards while
the buddy is free (and inside the zone), subject to `mergeRefused`; when the
buddy's blocks carry another label they are relabelled to the freed type
(`change_pageblock_range(buddy, order, migratetype)`); finally place the merged
buddy on list `mt`. -/
def freeOne (z : Zone g) : Nat → Nat → MT → Zone g
  | p, o, mt =>
    if h : o < g.maxOrder then
      if mergeRefused z p o mt then place z p o mt
      else if z.page (buddyOf p o) = .free o ∧ buddyOf p o + 2 ^ o ≤ g.nrPages then
        freeOne (if buddyMtOf z p o mt ≠ mt then setLabelRange z (buddyOf p o) o mt else z)
          (min p (buddyOf p o)) (o + 1) mt
      else place z p o mt
    else place z p o mt
termination_by _ o _ => g.maxOrder - o

/-! ## Events and the step relation -/

/-- Observable events. -/
inductive Event
  /-- frames `[p, p+2^o)` handed out for content type `mt` -/
  | alloc (p o : Nat) (mt : MT)
  | free (p o : Nat)
  | pcpPut (p o : Nat)
  | pcpDrain (p o : Nat)
  | migrate (src dst : Nat)
  | reserveHA (b : Nat)
  | unreserveHA (b : Nat) (mt : MT)
  deriving Repr

/-- `__rmqueue_smallest` succeeded for `mt` at order `c`: no smaller order had a
free buddy of type `mt`. -/
def smallestAt (z : Zone g) (o c : Nat) (mt : MT) (p : Nat) : Prop :=
  o ≤ c ∧ p ∈ z.freeList c mt ∧ ∀ c', o ≤ c' → c' < c → z.freeList c' mt = ∅

/-- `__rmqueue_smallest` failed for `mt`. -/
def noFreeOfType (z : Zone g) (o : Nat) (mt : MT) : Prop :=
  ∀ c, o ≤ c → z.freeList c mt = ∅

/-- `pcp_allowed_order`: orders ≤ `PAGE_ALLOC_COSTLY_ORDER` (3) plus the THP
order; we only need "≤ 3 or = pageblockOrder". -/
def pcpAllowedOrder (g : Geometry) (o : Nat) : Prop := o ≤ 3 ∨ o = g.pageblockOrder

/-- The migratetype list a freed page is parked on
(`__free_frozen_pages`: HIGHATOMIC pages go to the MOVABLE pcp list). -/
def pcpListType (mt : MT) : MT := if mt.isPcp then mt else .movable

/-- The frames `[p, p + 2^o)` are on no per-cpu list.  A page is either allocated to a
caller, parked on a pcp list, or in the buddy allocator, so the kernel never frees a
range that a pcp list holds; the guard states that for `freeDirect`, `pcpPut` and the
source frame of `migrate` (added 2026-11-04 for the trace-level invariant of
`MMSpecs.LinuxReach`; it removes behaviours the kernel does not have, so every safety
property proved before still holds). -/
def NotOnPcp (z : Zone g) (p o : Nat) : Prop :=
  ∀ e ∈ z.pcp, e.1 + 2 ^ e.2.1 ≤ p ∨ p + 2 ^ o ≤ e.1

/-- One step of the v7.3 allocator under flags `fl`. -/
inductive Step (fl : AllocFlags) : Zone g → Event → Zone g → Prop
  /-- `__rmqueue_smallest(zone, order, migratetype)` + `page_del_and_expand`. -/
  | smallest {z : Zone g} {o c : Nat} {mt : MT} {p : Nat} :
      smallestAt z o c mt p →
      Step fl z (.alloc p o mt) (allocate (expand z p c o mt) p o mt)
  /-- `rmqueue_buddy` for `ALLOC_HIGHATOMIC` requests: the reserve is tried
  first (`__rmqueue_smallest(zone, order, MIGRATE_HIGHATOMIC)`); likewise for
  `ALLOC_OOM|ALLOC_NON_BLOCK` requests after everything else failed. -/
  | fromReserve {z : Zone g} {o c : Nat} {mt : MT} {p : Nat} :
      (fl.highatomic = true ∨ fl.mayUseReserve = true) →
      smallestAt z o c .highatomic p →
      Step fl z (.alloc p o mt) (allocate (expand z p c o .highatomic) p o mt)
  /-- `__rmqueue_claim` → `try_to_claim_block`, case `current_order >=
  pageblock_order`: take ownership of all covered blocks, then expand on the
  requester's list. -/
  | claimBig {z : Zone g} {o c : Nat} {mt mt' : MT} {p : Nat} :
      noFreeOfType z o mt →
      claimMinOrder g o fl ≤ c → c ≤ g.maxOrder → g.pageblockOrder ≤ c →
      shouldTryClaim g c mt = true →
      firstFallback z c mt = some mt' → p ∈ z.freeList c mt' →
      Step fl z (.alloc p o mt) (allocate (expand (setLabelRange z p c mt) p c o mt) p o mt)
  /-- `try_to_claim_block`, case `current_order < pageblock_order`, threshold
  met: convert the whole block (`__move_freepages_block` +
  `set_pageblock_migratetype`), then `__rmqueue_smallest(zone, order, start_type)`
  — which may return a page from *any* block of type `mt`. -/
  | claimBlock {z : Zone g} {o c : Nat} {mt mt' : MT} {p : Nat} {c' p' : Nat} :
      noFreeOfType z o mt →
      claimMinOrder g o fl ≤ c → c < g.pageblockOrder →
      shouldTryClaim g c mt = true →
      firstFallback z c mt = some mt' → p ∈ z.freeList c mt' →
      claimThresholdMet g mt (z.label (g.blockOf p))
        (z.freePagesIn (g.blockOf p)) (z.movablePagesIn (g.blockOf p)) →
      smallestAt (relabelBlock z (g.blockOf p) mt) o c' mt p' →
      Step fl z (.alloc p' o mt)
        (allocate (expand (relabelBlock z (g.blockOf p) mt) p' c' o mt) p' o mt)
  /-- `__rmqueue_steal`: take one buddy from the first fallback list without
  converting the block; the split remainder stays on the *block's* list.  Only
  reachable without `ALLOC_NOFRAGMENT`, after claiming failed (claim failure is
  not required here — over-approximation). -/
  | steal {z : Zone g} {o c : Nat} {mt mt' : MT} {p : Nat} :
      fl.nofragment = false →
      noFreeOfType z o mt →
      o ≤ c → firstFallback z c mt = some mt' → p ∈ z.freeList c mt' →
      (∀ c', o ≤ c' → c' < c → firstFallback z c' mt = none) →
      Step fl z (.alloc p o mt) (allocate (expand z p c o mt') p o mt)
  /-- `free_one_page` (direct free to the buddy allocator) with
  `migratetype = get_pfnblock_migratetype(page)`. -/
  | freeDirect {z : Zone g} {p o : Nat} :
      (∀ q, p ≤ q → q < p + 2 ^ o → (z.page q).isUsed = true) →
      p % 2 ^ o = 0 → p + 2 ^ o ≤ g.nrPages → o ≤ g.maxOrder →
      -- the range was handed out as one buddy, so its blocks were only ever
      -- relabelled together (`change_pageblock_range`)
      (∀ q, p ≤ q → q < p + 2 ^ o → z.label (g.blockOf q) = z.label (g.blockOf p)) →
      NotOnPcp z p o →
      Step fl z (.free p o) (freeOne z p o (z.label (g.blockOf p)))
  /-- `free_frozen_page_commit`: park a freed buddy on the pcp list derived from
  the block label at free time. -/
  | pcpPut {z : Zone g} {p o : Nat} :
      (∀ q, p ≤ q → q < p + 2 ^ o → (z.page q).isUsed = true) →
      p % 2 ^ o = 0 → p + 2 ^ o ≤ g.nrPages → pcpAllowedOrder g o → NotOnPcp z p o →
      Step fl z (.pcpPut p o)
        { z with pcp := (p, o, pcpListType (z.label (g.blockOf p))) :: z.pcp }
  /-- `rmqueue_bulk`: refill the pcp list of the *request's* type with buddies
  obtained by `__rmqueue` (smallest / claim / steal).  Stolen pages therefore
  sit on a list whose type differs from their block's label. -/
  | pcpBulk {z z' : Zone g} {p o : Nat} {mt : MT} :
      Step fl z (.alloc p o mt) z' → pcpAllowedOrder g o →
      Step fl z (.pcpPut p o) { z' with pcp := (p, o, mt) :: z'.pcp }
  /-- `free_pcppages_bulk`: drain to the buddy allocator, re-reading the block
  label (`get_pfnblock_migratetype`) at drain time. -/
  | pcpDrain {z : Zone g} {p o : Nat} {lmt : MT} :
      (p, o, lmt) ∈ z.pcp →
      (∀ q, p ≤ q → q < p + 2 ^ o → (z.page q).isUsed = true) →
      p % 2 ^ o = 0 → p + 2 ^ o ≤ g.nrPages → o ≤ g.maxOrder →
      (∀ q, p ≤ q → q < p + 2 ^ o → z.label (g.blockOf q) = z.label (g.blockOf p)) →
      Step fl z (.pcpDrain p o)
        (freeOne { z with pcp := z.pcp.erase (p, o, lmt) } p o (z.label (g.blockOf p)))
  /-- `__rmqueue_pcplist`: serve a request of type `lmt` from the pcp list
  `lmt`, whatever the block label is *now*. -/
  | pcpAlloc {z : Zone g} {p o : Nat} {lmt : MT} :
      (p, o, lmt) ∈ z.pcp →
      Step fl z (.alloc p o lmt) (allocate { z with pcp := z.pcp.erase (p, o, lmt) } p o lmt)
  /-- Compaction / migration: move one movable frame `a` into a free order-0
  frame `d` whose block `suitable_migration_target` accepts (label MOVABLE),
  then free `a` with its block's migratetype. -/
  | migrate {z : Zone g} {a d : Nat} :
      (z.page a).isMovableContent = true → a < g.nrPages → z.page d = .free 0 →
      z.label (g.blockOf d) = .movable → NotOnPcp z a 0 →
      Step fl z (.migrate a d) (freeOne (allocate z d 0 .movable) a 0 (z.label (g.blockOf a)))
  /-- `reserve_highatomic_pageblock` (sub-block case): convert the mergeable
  block that holds the page just allocated (frame `q`) to HIGHATOMIC. -/
  | reserveHA {z : Zone g} {b q : Nat} :
      (z.label b).mergeable = true → b < g.nrBlocks →
      g.blockOf q = b → (z.page q).isUsed = true →
      Step fl z (.reserveHA b) (relabelBlock z b .highatomic)
  /-- `unreserve_highatomic_pageblock`, `order < pageblock_order`: a reserved
  buddy smaller than a block was found; its whole block goes to the failing
  request's type. -/
  | unreserveHA {z : Zone g} {b p c : Nat} {mt : MT} :
      z.label b = .highatomic → mt.isPcp = true →
      g.blockOf p = b → z.page p = .free c → c < g.pageblockOrder →
      Step fl z (.unreserveHA b mt) (relabelBlock z b mt)
  /-- `unreserve_highatomic_pageblock`, `order ≥ pageblock_order`: the reserved
  buddy covers whole blocks; `move_to_free_list` + `change_pageblock_range`. -/
  | unreserveHABig {z : Zone g} {p c : Nat} {mt : MT} :
      z.freeMT p = .highatomic → mt.isPcp = true →
      z.page p = .free c → g.pageblockOrder ≤ c →
      Step fl z (.unreserveHA (g.blockOf p) mt)
        { setLabelRange z p c mt with freeMT := Function.update z.freeMT p mt }

/-- Reflexive-transitive closure: reachable states. -/
inductive Steps (fl : AllocFlags) : Zone g → Zone g → Prop
  | refl (z : Zone g) : Steps fl z z
  | tail {z z' z'' : Zone g} {e : Event} : Steps fl z z' → Step fl z' e z'' → Steps fl z z''

/-! ## Properties

The theorems below are the specification of what v7.3 *guarantees* and what it
does *not*.  Proofs that are still open are marked `sorry` with a TODO; they
are tracked in `findings/`.
-/

section Properties

/-- `claimThresholdMet` for a non-movable request on a movable block bounds the
movable content left behind: at most half a block will ever need to be
evacuated from a block the allocator chose to convert.  (Pure arithmetic from
`free + movable ≤ blockPages`.) -/
theorem claim_leaves_at_most_half_movable (mt : MT) (hmt : mt ≠ .movable)
    (freePages movablePages : Nat) (hle : freePages + movablePages ≤ g.blockPages)
    (h : claimThresholdMet g mt .movable freePages movablePages) :
    movablePages ≤ g.halfBlock := by
  unfold claimThresholdMet alikePages at h
  have h2 := g.two_halfBlock
  simp [hmt] at h
  omega

/-- `allocate` never *creates* pinned content for a movable request. -/
theorem allocate_movable_pinned (z : Zone g) (p o : Nat) (q : Nat) :
    ((allocate z p o .movable).page q).isPinned = true → (z.page q).isPinned = true := by
  unfold allocate; simp only
  split_ifs with h
  · simp [PageState.isPinned, MT.isMovable]
  · exact id

/-- `expand` only turns frames into free heads, never into pinned content. -/
theorem expand_pinned (z : Zone g) (p c o : Nat) (mt : MT) (q : Nat) :
    ((expand z p c o mt).page q).isPinned = true → (z.page q).isPinned = true := by
  unfold expand; simp only
  split
  · simp [PageState.isPinned]
  · exact id

/-- Relabelling blocks or relinking lists does not touch frame content. -/
@[simp] theorem setLabelRange_page (z : Zone g) p o mt : (setLabelRange z p o mt).page = z.page := rfl
@[simp] theorem setLabel_page (z : Zone g) b mt : (setLabel z b mt).page = z.page := rfl
@[simp] theorem moveBlockFree_page (z : Zone g) b mt : (moveBlockFree z b mt).page = z.page := rfl
@[simp] theorem relabelBlock_page (z : Zone g) b mt : (relabelBlock z b mt).page = z.page := by
  simp [relabelBlock, setLabel, moveBlockFree]

/-- **Movable allocations never pin memory**: an `alloc` step of type MOVABLE
(through any path) does not increase the pinned count of any block, hence does
not reduce the number of THP-capable blocks.  This is the asymmetry the whole
grouping-by-mobility design rests on. -/
theorem movable_alloc_preserves_thpCapable {fl : AllocFlags} {z z' : Zone g} {p o : Nat}
    (hs : Step fl z (.alloc p o .movable) z') (b : Nat) :
    z'.pinnedPagesIn b ≤ z.pinnedPagesIn b := by
  -- every alloc constructor ends in `allocate _ p o .movable` applied to a zone
  -- whose frame content is `expand`/relabel of `z`
  have key : ∀ q, (z'.page q).isPinned = true → (z.page q).isPinned = true := by
    intro q hq
    cases hs with
    | smallest _ => exact expand_pinned _ _ _ _ _ _ (allocate_movable_pinned _ _ _ _ hq)
    | fromReserve _ _ => exact expand_pinned _ _ _ _ _ _ (allocate_movable_pinned _ _ _ _ hq)
    | claimBig _ _ _ _ _ _ _ =>
      have := expand_pinned _ _ _ _ _ _ (allocate_movable_pinned _ _ _ _ hq)
      simpa using this
    | claimBlock _ _ _ _ _ _ _ _ =>
      have := expand_pinned _ _ _ _ _ _ (allocate_movable_pinned _ _ _ _ hq)
      simpa using this
    | steal _ _ _ _ _ _ => exact expand_pinned _ _ _ _ _ _ (allocate_movable_pinned _ _ _ _ hq)
    | pcpAlloc _ => exact allocate_movable_pinned _ _ _ _ hq
  unfold pinnedPagesIn
  apply Finset.card_le_card
  intro q hq
  simp only [Finset.mem_filter] at hq ⊢
  exact ⟨hq.1, key q hq.2⟩

/-! ### Label lemmas -/

@[simp] theorem expand_label (z : Zone g) p c o mt : (expand z p c o mt).label = z.label := rfl
@[simp] theorem allocate_label (z : Zone g) p o mt : (allocate z p o mt).label = z.label := rfl
@[simp] theorem setLabelRange_label (z : Zone g) p c mt b :
    (setLabelRange z p c mt).label b =
      if g.blockOf p ≤ b ∧ b < g.blockOf p + 2 ^ c / g.blockPages then mt else z.label b := rfl
theorem relabelBlock_label (z : Zone g) b mt b' :
    (relabelBlock z b mt).label b' = if b' = b then mt else z.label b' := by
  simp [relabelBlock, setLabel, moveBlockFree, Function.update_apply]
theorem relabelBlock_freeMT (z : Zone g) b mt p :
    (relabelBlock z b mt).freeMT p =
      if g.blockOf p = b ∧ (z.page p).isFree = true then mt else z.freeMT p := rfl
@[simp] theorem relabelBlock_page' (z : Zone g) b mt p : (relabelBlock z b mt).page p = z.page p := by
  simp

theorem mem_freeList {z : Zone g} {p c : Nat} {mt : MT} :
    p ∈ z.freeList c mt ↔ p < g.nrPages ∧ z.page p = .free c ∧ z.freeMT p = mt := by
  unfold freeList allFreeHeads
  simp only [Finset.mem_filter, Finset.mem_range]
  constructor
  · rintro ⟨⟨h1, _⟩, h2, h3⟩; exact ⟨h1, h2, h3⟩
  · rintro ⟨h1, h2, h3⟩; exact ⟨⟨h1, by simp [h2, PageState.isFree]⟩, h2, h3⟩

/-- Alignment transfers to smaller orders. -/
theorem aligned_of_le {p a b : Nat} (h : a ≤ b) (hp : p % 2 ^ b = 0) : p % 2 ^ a = 0 :=
  Nat.mod_eq_zero_of_dvd (dvd_trans (Nat.pow_dvd_pow 2 h) (Nat.dvd_of_mod_eq_zero hp))

/-- A sub-block buddy lies inside one pageblock. -/
theorem blockOf_eq_within (g : Geometry) {p q o : Nat} (ho : o ≤ g.pageblockOrder)
    (hal : p % 2 ^ o = 0) (h1 : p ≤ q) (h2 : q < p + 2 ^ o) : g.blockOf q = g.blockOf p := by
  unfold Geometry.blockOf Geometry.blockPages
  have hpos : 0 < 2 ^ o := Nat.two_pow_pos o
  obtain ⟨m, hm⟩ : ∃ m, 2 ^ g.pageblockOrder = 2 ^ o * m :=
    ⟨2 ^ (g.pageblockOrder - o), by rw [← pow_add, Nat.add_sub_of_le ho]⟩
  rw [hm, ← Nat.div_div_eq_div_mul, ← Nat.div_div_eq_div_mul]
  congr 1
  obtain ⟨a, rfl⟩ : ∃ a, p = 2 ^ o * a :=
    ⟨p / 2 ^ o, (Nat.mul_div_cancel' (Nat.dvd_of_mod_eq_zero hal)).symm⟩
  rw [Nat.mul_div_cancel_left a hpos]
  obtain ⟨r, hr, rfl⟩ : ∃ r, r < 2 ^ o ∧ q = 2 ^ o * a + r := ⟨q - 2 ^ o * a, by omega, by omega⟩
  rw [Nat.mul_add_div hpos, Nat.div_eq_of_lt hr, Nat.add_zero]

/-- A buddy of order ≥ `pageblockOrder` covers exactly the blocks
`[blockOf p, blockOf p + 2^c / blockPages)`. -/
theorem blockOf_range_big (g : Geometry) {p q c : Nat} (hc : g.pageblockOrder ≤ c)
    (hal : p % 2 ^ c = 0) (h1 : p ≤ q) (h2 : q < p + 2 ^ c) :
    g.blockOf p ≤ g.blockOf q ∧ g.blockOf q < g.blockOf p + 2 ^ c / g.blockPages := by
  have hB : 0 < g.blockPages := g.blockPages_pos
  have hdvd : g.blockPages ∣ 2 ^ c := Nat.pow_dvd_pow 2 hc
  have hdp : g.blockPages ∣ p := dvd_trans hdvd (Nat.dvd_of_mod_eq_zero hal)
  refine ⟨Nat.div_le_div_right h1, ?_⟩
  have hk : 2 ^ c = 2 ^ c / g.blockPages * g.blockPages := (Nat.div_mul_cancel hdvd).symm
  have hlt : q / g.blockPages < (p + 2 ^ c) / g.blockPages :=
    Nat.div_lt_div_of_lt_of_dvd (dvd_add hdp hdvd) h2
  unfold Geometry.blockOf
  calc q / g.blockPages < (p + 2 ^ c) / g.blockPages := hlt
    _ = p / g.blockPages + 2 ^ c / g.blockPages := by
      conv_lhs => rw [hk]
      rw [Nat.add_mul_div_right _ _ hB]

/-- The head of a free buddy on list `mt` lies in a block labelled `mt`, and so
does every frame of any sub-buddy of it (hygiene + alignment / big-buddy
uniformity). -/
theorem label_of_head {z : Zone g} (hwf : WF z) (hh : Hygiene z) {p c o : Nat} {mt : MT}
    (hp : z.page p = .free c) (hmt : z.freeMT p = mt) (hoc : o ≤ c) :
    ∀ q, p ≤ q → q < p + 2 ^ o → z.label (g.blockOf q) = mt := by
  intro q h1 h2
  have hal := hwf.head_aligned p c hp
  have hlab : z.label (g.blockOf p) = mt := by rw [← hmt]; exact (hh.list_eq_label p c hp).symm
  by_cases ho : o ≤ g.pageblockOrder
  · rw [blockOf_eq_within g ho (aligned_of_le hoc hal) h1 h2]; exact hlab
  · have hc : g.pageblockOrder ≤ c := by omega
    have h2' : q < p + 2 ^ c := lt_of_lt_of_le h2 (Nat.add_le_add_left (Nat.pow_le_pow_right (by norm_num) hoc) p)
    rw [hh.big_buddy_uniform p c hp hc q h1 h2']; exact hlab

/-- `min_order` never drops below the requested order. -/
theorem le_claimMinOrder (g : Geometry) (o : Nat) (fl : AllocFlags) : o ≤ claimMinOrder g o fl := by
  unfold claimMinOrder; split_ifs <;> omega

/-- Labels after a whole-block claim of a big buddy. -/
theorem claimBig_label {z : Zone g} (hwf : WF z) {p c o : Nat} {mt : MT}
    (hp : z.page p = .free c) (hc : g.pageblockOrder ≤ c) (hoc : o ≤ c) :
    ∀ q, p ≤ q → q < p + 2 ^ o →
      (allocate (expand (setLabelRange z p c mt) p c o mt) p o mt).label (g.blockOf q) = mt := by
  intro q h1 h2
  have hal := hwf.head_aligned p c hp
  have h2' : q < p + 2 ^ c := lt_of_lt_of_le h2 (Nat.add_le_add_left (Nat.pow_le_pow_right (by norm_num) hoc) p)
  have := blockOf_range_big g hc hal h1 h2'
  simp only [allocate_label, expand_label, setLabelRange_label, if_pos this]

/-- Labels after a sub-block claim: `relabelBlock` then `__rmqueue_smallest`. -/
theorem claimBlock_label {z : Zone g} (hwf : WF z) (hh : Hygiene z) {p c : Nat} {mt : MT}
    (hp : z.page p = .free c) (hc : c < g.pageblockOrder) {o c' p' : Nat}
    (hs : smallestAt (relabelBlock z (g.blockOf p) mt) o c' mt p') :
    ∀ q, p' ≤ q → q < p' + 2 ^ o → (relabelBlock z (g.blockOf p) mt).label (g.blockOf q) = mt := by
  obtain ⟨hoc, hmem, -⟩ := hs
  rw [mem_freeList] at hmem
  obtain ⟨-, hp', hfm⟩ := hmem
  rw [relabelBlock_page'] at hp'
  rw [relabelBlock_freeMT] at hfm
  have hal := hwf.head_aligned p' c' hp'
  set b := g.blockOf p with hb
  -- the label of p's own block after the claim is `mt`
  have hlab : (relabelBlock z b mt).label (g.blockOf p') = mt := by
    rw [relabelBlock_label]
    split_ifs with heq
    · rfl
    · split_ifs at hfm with hcond
      · exact absurd hcond.1 heq
      · rw [← hfm]; exact (hh.list_eq_label p' c' hp').symm
  intro q h1 h2
  by_cases ho : o ≤ g.pageblockOrder
  · rw [blockOf_eq_within g ho (aligned_of_le hoc hal) h1 h2]; exact hlab
  · -- big sub-buddy: p' is a head of order ≥ pageblockOrder, which cannot sit in
    -- block `b` (that block holds the small head `p`), so hygiene of `z` applies
    have hc' : g.pageblockOrder ≤ c' := by omega
    have hne : g.blockOf p' ≠ b := by
      intro heq
      have hB : 0 < g.blockPages := g.blockPages_pos
      have hdp' : g.blockPages ∣ p' := dvd_trans (Nat.pow_dvd_pow 2 hc') (Nat.dvd_of_mod_eq_zero hal)
      have hstart : p' = b * g.blockPages := by
        rw [← heq]; unfold Geometry.blockOf; exact (Nat.div_mul_cancel hdp').symm
      have hpin : b * g.blockPages ≤ p ∧ p < b * g.blockPages + g.blockPages := by
        rw [hb]; unfold Geometry.blockOf
        exact ⟨Nat.div_mul_le_self _ _, Nat.lt_div_mul_add hB⟩
      have hBle : g.blockPages ≤ 2 ^ c' := Nat.pow_le_pow_right (by norm_num) hc'
      rcases Nat.lt_or_ge p' p with hlt | hge
      · have := hwf.tails p' c' hp' p hlt (by omega)
        rw [hp] at this; exact absurd this (by simp)
      · have hpp : p = p' := by omega
        subst hpp
        rw [hp] at hp'
        have : c = c' := by simpa using hp'
        omega
    have hfm' : z.freeMT p' = mt := by
      split_ifs at hfm with hcond
      · exact absurd hcond.1 hne
      · exact hfm
    have h2' : q < p' + 2 ^ c' := lt_of_lt_of_le h2 (Nat.add_le_add_left (Nat.pow_le_pow_right (by norm_num) hoc) p')
    have hz : z.label (g.blockOf q) = mt := by
      rw [hh.big_buddy_uniform p' c' hp' hc' q h1 h2', ← hfm']
      exact (hh.list_eq_label p' c' hp').symm
    rw [relabelBlock_label]
    split_ifs
    · rfl
    · exact hz

/-- **Label discipline under `ALLOC_NOFRAGMENT`** (defrag_mode): a non-movable
request served through the buddy paths (not the pcp cache) lands in blocks
labelled with its own type (or HIGHATOMIC when served from the reserve) — the
allocator refuses to steal single pages, and claiming relabels before handing
out.  Requires freelist hygiene of the start state. -/
theorem nofragment_alloc_label {fl : AllocFlags} (hnf : fl.nofragment = true)
    {z z' : Zone g} {p o : Nat} {mt : MT}
    (hwf : WF z) (hh : Hygiene z)
    (hs : Step fl z (.alloc p o mt) z')
    (hnotpcp : ∀ lmt, (p, o, lmt) ∉ z.pcp) :
    ∀ q, p ≤ q → q < p + 2 ^ o →
      z'.label (g.blockOf q) = mt ∨ z'.label (g.blockOf q) = .highatomic := by
  intro q h1 h2
  cases hs with
  | smallest hsm =>
    obtain ⟨hoc, hmem, -⟩ := hsm
    rw [mem_freeList] at hmem
    left; simp only [allocate_label, expand_label]
    exact label_of_head hwf hh hmem.2.1 hmem.2.2 hoc q h1 h2
  | fromReserve _ hsm =>
    obtain ⟨hoc, hmem, -⟩ := hsm
    rw [mem_freeList] at hmem
    right; simp only [allocate_label, expand_label]
    exact label_of_head hwf hh hmem.2.1 hmem.2.2 hoc q h1 h2
  | claimBig _ hmin hcmax hc _ _ hmem =>
    rw [mem_freeList] at hmem
    have hoc := le_trans (le_claimMinOrder g o fl) hmin
    left; exact claimBig_label hwf hmem.2.1 hc hoc q h1 h2
  | claimBlock _ _ hc _ _ hmem _ hsm =>
    rw [mem_freeList] at hmem
    left; simp only [allocate_label, expand_label]
    exact claimBlock_label hwf hh hmem.2.1 hc hsm q h1 h2
  | steal hnf' => rw [hnf] at hnf'; exact absurd hnf' (by decide)
  | pcpAlloc hmem => exact absurd hmem (hnotpcp _)

/-! **Freelist hygiene is an invariant of v7.3** (the content of the 6.10
series): proved in `MMSpecs.LinuxHygiene` (`hygiene_invariant`). -/

/-! ### Witness for the stealing hazard

A zone of two pageblocks of two pages each (`pageblockOrder = 1`,
`MAX_PAGE_ORDER = 1`): block 0 is UNMOVABLE and full, block 1 is MOVABLE and
entirely free.  One order-0 UNMOVABLE request has no free page of its own type,
its first fallback with a non-empty list is MOVABLE, and without
`ALLOC_NOFRAGMENT` the steal path hands out page 2 without relabelling block 1,
which is now polluted. -/

/-- Two blocks of two frames. -/
def gW : Geometry := ⟨1, 1, 2, le_rfl, Nat.one_pos⟩

/-- Frames 0,1 pinned in block 0; frames 2,3 free order-0 heads in block 1. -/
def zW : Zone gW where
  page := fun p => if p < 2 then .used .unmovable else if p < 4 then .free 0 else .used .unmovable
  label := fun b => if b = 0 then .unmovable else .movable
  freeMT := fun _ => .movable
  pcp := []

/-- Case split on a frame of `zW`: pinned, or a free order-0 head in `{2,3}`. -/
theorem zW_page_free {p o : Nat} (h : zW.page p = .free o) : o = 0 ∧ 2 ≤ p ∧ p < 4 := by
  simp only [zW] at h
  split_ifs at h with h1 h2 <;> simp only [reduceCtorEq, PageState.free.injEq] at h <;> omega

theorem zW_no_tail (q : Nat) : zW.page q ≠ .tail := by
  simp only [zW]; split_ifs <;> simp

theorem zW_wf : WF zW := by
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · intro p o h
    obtain ⟨rfl, -, -⟩ := zW_page_free h
    simp [Nat.mod_one]
  · intro p o h
    obtain ⟨rfl, -, -⟩ := zW_page_free h
    simp [gW]
  · intro p o h
    obtain ⟨rfl, -, h4⟩ := zW_page_free h
    simp only [gW, Geometry.nrPages, Geometry.blockPages]
    omega
  · intro p o h q hpq hq
    obtain ⟨rfl, -, -⟩ := zW_page_free h
    simp at hq
    omega
  · intro q h
    exact absurd h (zW_no_tail q)

theorem zW_hygiene : Hygiene zW := by
  refine ⟨?_, ?_⟩
  · intro p o h
    obtain ⟨rfl, h2, h4⟩ := zW_page_free h
    have hb : gW.blockOf p = 1 := by
      simp only [gW, Geometry.blockOf, Geometry.blockPages]; omega
    simp [zW, hb]
  · intro p o h ho
    obtain ⟨rfl, -, -⟩ := zW_page_free h
    simp [gW] at ho

theorem zW_clean : zW.nrPolluted = 0 := by decide

theorem zW_noFree : noFreeOfType zW 0 .unmovable := by
  intro c _
  apply Finset.filter_eq_empty_iff.mpr
  intro p _
  simp [zW]

/-- The polluted successor state. -/
def zW' : Zone gW := allocate (expand zW 2 0 0 .movable) 2 0 .unmovable

theorem zW_step : Step AllocFlags.default zW (.alloc 2 0 .unmovable) zW' := by
  refine Step.steal rfl zW_noFree le_rfl ?_ ?_ ?_
  · decide
  · decide
  · intro c' _ hc'; omega

theorem zW'_polluted : 0 < zW'.nrPolluted := by decide

/-- **Stealing pollutes**: without `ALLOC_NOFRAGMENT` there is a well-formed,
hygienic state with no polluted block in which a single order-0 UNMOVABLE
request pollutes a THP-capable MOVABLE block. -/
theorem steal_can_pollute :
    ∃ (g : Geometry) (z z' : Zone g) (p : Nat),
      WF z ∧ Hygiene z ∧ z.nrPolluted = 0 ∧
      Step AllocFlags.default z (.alloc p 0 .unmovable) z' ∧ 0 < z'.nrPolluted :=
  ⟨gW, zW, zW', 2, zW_wf, zW_hygiene, zW_clean, zW_step, zW'_polluted⟩

end Properties

end Linux
end MMSpecs
