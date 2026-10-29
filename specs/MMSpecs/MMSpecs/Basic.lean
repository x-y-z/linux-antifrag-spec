/-
# MM-specs — core model of a buddy-allocated zone with pageblocks

Shared vocabulary for every specification in this repository:

* page frames (`PFN`), allocation orders, migrate types (`MT`),
* pageblocks (groups of `2^pageblockOrder` frames carrying one migratetype label),
* the state of a zone: per-frame content + per-block label + explicit free-list
  membership of free buddies,
* derived notions: free pages in a block, movable content, pollution,
  THP-capability of a block, and the kernel's two fragmentation indices.

The model is *physical*: the kernel's free lists are represented by `freeMT`,
which records for every free buddy head which migratetype list it is linked on.
That lets us state and prove the freelist-hygiene invariant
`page p = free o → freeMT p = label (blockOf p)` that the kernel maintains since
the 6.10 "freelist migratetype hygiene" series, instead of assuming it.

Conventions
* Orders are in base pages; `2^o` frames form an order-`o` buddy.
* A free buddy of order `o` at `p` occupies `[p, p + 2^o)`, `p` is a multiple of
  `2^o`, frame `p` is `free o`, the other frames are `tail`.
* CMA and MIGRATE_ISOLATE are omitted; HIGHATOMIC is kept because it interacts
  with block claiming.
-/
import Mathlib.Data.Finset.Card
import Mathlib.Algebra.BigOperators.Group.Finset.Basic
import Mathlib.Tactic

namespace MMSpecs

/-! ## Migrate types -/

/-- Migrate types that matter for anti-fragmentation. -/
inductive MT
  | unmovable
  | movable
  | reclaimable
  | highatomic
  deriving DecidableEq, Repr, Inhabited

namespace MT

/-- `MIGRATE_PCPTYPES`: the types that have per-cpu lists and fallbacks. -/
def isPcp : MT → Bool
  | .unmovable | .movable | .reclaimable => true
  | .highatomic => false

/-- `migratetype_is_mergeable` (mmzone.h): buddies of these types may merge
across a pageblock boundary. Coincides with `isPcp`. -/
def mergeable (mt : MT) : Bool := mt.isPcp

/-- Content of this type is migratable by compaction. -/
def isMovable : MT → Bool
  | .movable => true
  | _ => false

/-- `fallbacks[]` table of mm/page_alloc.c (v7.3):
```
[MIGRATE_UNMOVABLE]   = { MIGRATE_RECLAIMABLE, MIGRATE_MOVABLE   },
[MIGRATE_MOVABLE]     = { MIGRATE_RECLAIMABLE, MIGRATE_UNMOVABLE },
[MIGRATE_RECLAIMABLE] = { MIGRATE_UNMOVABLE,   MIGRATE_MOVABLE   },
```
HIGHATOMIC has no fallbacks. -/
def fallbacks : MT → List MT
  | .unmovable   => [.reclaimable, .movable]
  | .movable     => [.reclaimable, .unmovable]
  | .reclaimable => [.unmovable, .movable]
  | .highatomic  => []

theorem fallbacks_ne_self (mt mt' : MT) (h : mt' ∈ mt.fallbacks) : mt' ≠ mt := by
  cases mt <;> simp [fallbacks] at h <;> rcases h with rfl | rfl <;> decide

theorem fallbacks_pcp (mt mt' : MT) (h : mt' ∈ mt.fallbacks) : mt'.isPcp = true := by
  cases mt <;> simp [fallbacks] at h <;> rcases h with rfl | rfl <;> rfl

/-- Non-movable requests fall back to movable blocks only as the *last* entry. -/
theorem movable_last_for_nonmovable (mt : MT) (h : mt.isMovable = false) (hp : mt.isPcp = true) :
    mt.fallbacks.getLast? = some .movable := by
  cases mt <;> simp_all [fallbacks, isMovable, isPcp]

end MT

/-! ## Geometry -/

/-- Static geometry of one zone. `pageblockOrder` is `pageblock_order` (9 on
x86-64 / arm64-4k with 2M THP), `maxOrder` is `MAX_PAGE_ORDER` (10). -/
structure Geometry where
  pageblockOrder : Nat
  maxOrder : Nat
  nrBlocks : Nat
  pb_le_max : pageblockOrder ≤ maxOrder
  pb_pos : 0 < pageblockOrder

namespace Geometry

variable (g : Geometry)

/-- `pageblock_nr_pages`. -/
def blockPages : Nat := 2 ^ g.pageblockOrder
/-- Number of frames in the zone. -/
def nrPages : Nat := g.nrBlocks * g.blockPages
/-- Pageblock index of a frame. -/
def blockOf (pfn : Nat) : Nat := pfn / g.blockPages
/-- First frame of block `b`. -/
def blockStart (b : Nat) : Nat := b * g.blockPages

theorem blockPages_pos : 0 < g.blockPages := Nat.two_pow_pos _

/-- Half a pageblock, `1 << (pageblock_order - 1)`: the claim threshold. -/
def halfBlock : Nat := 2 ^ (g.pageblockOrder - 1)

/-- Frames of block `b`. -/
def blockFrames (b : Nat) : Finset Nat :=
  Finset.Ico (g.blockStart b) (g.blockStart b + g.blockPages)

/-- Frames of the buddy of order `o` at `p`. -/
def buddyFrames (p o : Nat) : Finset Nat := Finset.Ico p (p + 2 ^ o)

theorem card_blockFrames (b : Nat) : (g.blockFrames b).card = g.blockPages := by
  simp [blockFrames]

theorem two_halfBlock : 2 * g.halfBlock = g.blockPages := by
  unfold halfBlock blockPages
  obtain ⟨k, hk⟩ : ∃ k, g.pageblockOrder = k + 1 := ⟨g.pageblockOrder - 1, by have := g.pb_pos; omega⟩
  rw [hk, Nat.add_sub_cancel, Nat.pow_succ]; ring

end Geometry

/-! ## Frame state -/

/-- What the allocator knows about one page frame. -/
inductive PageState
  /-- Head of a free buddy of this order (`PageBuddy`, `buddy_order`). -/
  | free (order : Nat)
  /-- Non-head frame inside a free buddy. -/
  | tail
  /-- Allocated. `mt` is the mobility of the *content*: `.movable` iff compaction
  can migrate the frame (`PageLRU || page_has_movable_ops`, the test of
  `__move_freepages_block`). The kernel's `gfp_migratetype` of the allocation is
  only a proxy for this: block-device page cache and ext4's buddy cache are
  allocated without `__GFP_MOVABLE` yet are LRU folios that compaction moves, and
  page_owner keeps the gfp type across migration (`findings/06` §3.7, "The leak").
  Measurements that use page_owner therefore over-count `isPinned` by exactly the
  migrated share. Frames parked on a per-cpu list are `used` from the zone's point
  of view (see `Zone.pcp`). -/
  | used (mt : MT)
  deriving DecidableEq, Repr, Inhabited

namespace PageState

def isFree : PageState → Bool
  | .free _ => true
  | _ => false

def isUsed : PageState → Bool
  | .used _ => true
  | _ => false

/-- Content that compaction can migrate (`PageLRU || page_has_movable_ops`). -/
def isMovableContent : PageState → Bool
  | .used mt => mt.isMovable
  | _ => false

/-- Content that pins the frame: allocated and not migratable. This is what
`thpCapable`, `polluted` and the taint bounds are about — pinned *content*, not the
allocation's gfp label (see `PageState.used`). -/
def isPinned : PageState → Bool
  | .used mt => !mt.isMovable
  | _ => false

end PageState

/-! ## Zone state -/

/-- Dynamic state of a zone.

* `page`   – content of every frame;
* `label`  – `get_pageblock_migratetype` of every block (`PB_migrate_*` bits);
* `freeMT` – for a free buddy head, the migratetype list it is linked on
  (`zone->free_area[order].free_list[freeMT]`); irrelevant on non-heads;
* `pcp`    – buddies `(pfn, order, listMt)` cached on per-cpu lists. The zone
  sees them as allocated (`used`), the kernel re-derives their migratetype from
  the block label when draining (`free_pcppages_bulk`), but hands them out by
  `listMt` (`order_to_pindex(migratetype, order)`). -/
structure Zone (g : Geometry) where
  page : Nat → PageState
  label : Nat → MT
  freeMT : Nat → MT
  pcp : List (Nat × Nat × MT)

namespace Zone

variable {g : Geometry} (z : Zone g)

/-- Size of a free head as a page count. -/
def headPages (s : PageState) : Nat :=
  match s with
  | .free o => 2 ^ o
  | _ => 0

/-- Free buddy heads inside block `b` (`PageBuddy` pages). -/
def freeHeads (b : Nat) : Finset Nat :=
  (g.blockFrames b).filter (fun p => (z.page p).isFree = true)

/-- Number of free *pages* in block `b` — `free_pages` of
`prep_move_freepages_block`. -/
def freePagesIn (b : Nat) : Nat :=
  ∑ p ∈ z.freeHeads b, headPages (z.page p)

/-- Number of frames with movable content in block `b` — `movable_pages` of
`prep_move_freepages_block` (counts LRU / movable_ops pages). -/
def movablePagesIn (b : Nat) : Nat :=
  ((g.blockFrames b).filter (fun p => (z.page p).isMovableContent = true)).card

/-- Number of pinned (allocated, non-movable) frames in block `b`. -/
def pinnedPagesIn (b : Nat) : Nat :=
  ((g.blockFrames b).filter (fun p => (z.page p).isPinned = true)).card

/-- A block is *THP-capable* if every frame is free or migratable: a huge page
can be formed from it by compaction alone. "A single non-movable page in a
movable-type page block prevents that page block from being used for a THP"
(van Riel, 2026-10-06). -/
def thpCapable (b : Nat) : Prop := z.pinnedPagesIn b = 0

/-- A block is *polluted* if its label says movable but it holds pinned content:
the "blocks with unmovable pages" counted via /proc/kpageflags in the 2026 THP
experiments. -/
def polluted (b : Nat) : Prop :=
  z.label b = .movable ∧ 0 < z.pinnedPagesIn b

/-- Blocks whose label is `mt`. -/
def blocksLabeled (mt : MT) : Finset Nat :=
  (Finset.range g.nrBlocks).filter (fun b => z.label b = mt)

/-- Number of polluted blocks in the zone. -/
def nrPolluted : Nat :=
  ((Finset.range g.nrBlocks).filter
    (fun b => z.label b = .movable ∧ 0 < z.pinnedPagesIn b)).card

/-- Number of THP-capable blocks in the zone. -/
def nrThpCapable : Nat :=
  ((Finset.range g.nrBlocks).filter (fun b => z.pinnedPagesIn b = 0)).card

/-- All free buddy heads of the zone. -/
def allFreeHeads : Finset Nat :=
  (Finset.range g.nrPages).filter (fun p => (z.page p).isFree = true)

/-- Total free pages (`NR_FREE_PAGES`). -/
def freePages : Nat := ∑ p ∈ z.allFreeHeads, headPages (z.page p)

/-- Free buddies of order ≥ `o` (`free_blocks_suitable`). -/
def freeBlocksSuitable (o : Nat) : Nat :=
  (z.allFreeHeads.filter (fun p => o ≤ (match z.page p with | .free o' => o' | _ => 0)
      ∧ (z.page p).isFree = true)).card

/-- Number of free buddies of any order (`free_blocks_total`). -/
def freeBlocksTotal : Nat := z.allFreeHeads.card

/-- The free list `free_area[o].free_list[mt]` as a finset of heads. -/
def freeList (o : Nat) (mt : MT) : Finset Nat :=
  z.allFreeHeads.filter (fun p => z.page p = .free o ∧ z.freeMT p = mt)

/-! ### Kernel fragmentation metrics (mm/vmstat.c), in thousandths -/

/-- `unusable_free_index(order)`:
`(free_pages - free_blocks_suitable << order) * 1000 / free_pages`;
no free memory counts as fully unusable (1000). -/
def unusableFreeIndex (o : Nat) : Nat :=
  if z.freePages = 0 then 1000
  else (z.freePages - z.freeBlocksSuitable o * 2 ^ o) * 1000 / z.freePages

/-- `__fragmentation_index(order)`: `-1000` when a request would succeed, else
`1000 - (1000 + free_pages*1000/2^o) / free_blocks_total`; towards 0 the failure
is lack of memory, towards 1000 it is fragmentation. -/
def fragmentationIndex (o : Nat) : Int :=
  if z.freeBlocksTotal = 0 then 0
  else if 0 < z.freeBlocksSuitable o then -1000
  else 1000 - ((1000 + z.freePages * 1000 / 2 ^ o) / z.freeBlocksTotal : Nat)

/-! ### Well-formedness and the hygiene invariant -/

/-- Structural well-formedness: free buddies are aligned, within the zone, of
order ≤ `maxOrder`, their non-head frames are `tail`, and every tail belongs to
a head. -/
structure WF (z : Zone g) : Prop where
  head_aligned : ∀ p o, z.page p = .free o → p % 2 ^ o = 0
  head_order : ∀ p o, z.page p = .free o → o ≤ g.maxOrder
  head_in_zone : ∀ p o, z.page p = .free o → p + 2 ^ o ≤ g.nrPages
  tails : ∀ p o, z.page p = .free o → ∀ q, p < q → q < p + 2 ^ o → z.page q = .tail
  tail_has_head : ∀ q, z.page q = .tail → ∃ p o, z.page p = .free o ∧ p ≤ q ∧ q < p + 2 ^ o

/-- **Freelist migratetype hygiene** (Weiner, v6.10): every free buddy is linked
on the list of the migratetype its pageblock is labelled with; a buddy of order
≥ `pageblockOrder` covers blocks that all carry the same label
(`change_pageblock_range`). -/
structure Hygiene (z : Zone g) : Prop where
  list_eq_label : ∀ p o, z.page p = .free o → z.freeMT p = z.label (g.blockOf p)
  big_buddy_uniform : ∀ p o, z.page p = .free o → g.pageblockOrder ≤ o →
    ∀ q, p ≤ q → q < p + 2 ^ o → z.label (g.blockOf q) = z.label (g.blockOf p)

/-- THP-capability spelled out frame by frame. -/
theorem thpCapable_iff_no_pinned (b : Nat) :
    z.thpCapable b ↔ ∀ p ∈ g.blockFrames b, (z.page p).isPinned = false := by
  unfold thpCapable pinnedPagesIn
  rw [Finset.card_eq_zero, Finset.filter_eq_empty_iff]
  simp

/-- A polluted block is never THP-capable. -/
theorem polluted_not_thpCapable (b : Nat) (h : z.polluted b) : ¬ z.thpCapable b := by
  obtain ⟨_, h2⟩ := h
  intro h3
  unfold thpCapable at h3
  omega

/-- Pinned + movable + free frames never exceed the block. -/
theorem movable_le_block (b : Nat) : z.movablePagesIn b ≤ g.blockPages := by
  unfold movablePagesIn
  calc _ ≤ (g.blockFrames b).card := Finset.card_filter_le _ _
    _ = g.blockPages := g.card_blockFrames b

theorem pinned_le_block (b : Nat) : z.pinnedPagesIn b ≤ g.blockPages := by
  unfold pinnedPagesIn
  calc _ ≤ (g.blockFrames b).card := Finset.card_filter_le _ _
    _ = g.blockPages := g.card_blockFrames b

end Zone

end MMSpecs
