/-
# Spec 3 — the 2026 linux-mm patchsets

Three bodies of work, all retrieved from the local semcode linux-mm archive:

* **A. van Riel, "keep non-movable pages out of movable pageblocks for THP"**
  (RFC 0/5, 2026-10-06, `<20261007021250.1665929-1-riel@surriel.com>`):
  make the pageblock migratetype *follow the content* — convert any movable
  block claimed by a non-movable request (patch 3), never single-page-steal a
  movable block for a non-movable request (patch 4), claim blocks captured by
  compaction for non-movable use (patch 5).
* **B. Weiner, "per-cpu pageblock buddy allocator"** (patch 02/40 of the
  superpageblock series, 2026-05-20, From: Johannes Weiner): per-cpu lists own
  whole pageblocks; frees route to the owning CPU; four-phase refill
  (recover owned fragments / claim whole blocks / sub-block chunks without
  stealing / classic `__rmqueue`).
* **C. van Riel, "1GB superpageblock memory allocation" / "reliable 1GB page
  allocation"** (RFC 00/45 2026-04-30, 00/40 2026-05-20, prototype 2026-10-04,
  design doc linux-mm.org/GigaBlocks): track actual block contents
  (`PB_has_*`), group blocks into 1G superpageblocks (SPB), steer non-movable
  allocations into already *tainted* SPBs and movable allocations into the
  fullest *clean* SPB, evacuate movable content from tainted SPBs in the
  background, and refuse to taint a clean SPB for requests that have a cheap
  fallback (`ALLOC_HIGHORDER_OPTIONAL`).

Part A is a refinement of `Linux.Step`; Part B is an abstract ownership model;
Part C is formalised twice — as predicates on `Zone` (what "tainted"/"clean"
mean physically) and as an abstract *bin model* in which the central
effectiveness theorem is proved: under the steering discipline the number of
tainted superpageblocks never exceeds ⌈peak non-movable pages / capacity⌉,
whereas the unsteered v7.3 allocator can taint one SPB per non-movable page.
-/
import MMSpecs.Linux

namespace MMSpecs
namespace Patchsets

open Zone Linux

variable {g : Geometry}

/-! ## Part A — "type follows content" (van Riel, 2026-10-06) -/
namespace TypeFollowsContent

/-- Patch 3/5, `should_claim_used_block()` (replaces the `free + alike ≥ half`
rule for every type pair; zone-straddling blocks never change type):
```
if (is_migrate_movable(start_type)) return free_pages + movable_pages == pageblock_nr_pages;
if (is_migrate_movable(block_type)) return true;
return free_pages >= (1 << (pageblock_order - 1));
```
i.e. *non-movable → movable only if no non-movable page is present*,
*movable → non-movable always*, *UNMOVABLE ↔ RECLAIMABLE at half free*. -/
def claimThresholdMet' (g : Geometry) (mt blockMt : MT) (freePages movablePages : Nat) : Prop :=
  if mt = .movable then freePages + movablePages = g.blockPages
  else if blockMt = .movable then True
  else g.halfBlock ≤ freePages

/-- Strictness of the movable direction (invariant D.17 of the research
report): a block only becomes MOVABLE when it holds no pinned page at all. -/
theorem claim_to_movable_strict (g : Geometry) (blockMt : MT) (fp mp : Nat)
    (h : claimThresholdMet' g .movable blockMt fp mp) : fp + mp = g.blockPages := by
  simpa [claimThresholdMet'] using h

/-- Patch 4/5: *skip movable blocks during non-movable steals*: the fallback
list consulted by `__rmqueue_steal` drops MOVABLE for non-movable requests. -/
def stealFallbacks (mt : MT) : List MT :=
  if mt = .movable then mt.fallbacks else mt.fallbacks.filter (· ≠ .movable)

def firstStealFallback (z : Zone g) (c : Nat) (mt : MT) : Option MT :=
  (stealFallbacks mt).find? (fun mt' => (z.freeList c mt').card != 0)

theorem firstStealFallback_not_movable (z : Zone g) (c : Nat) (mt mt' : MT)
    (hmt : mt ≠ .movable) (h : firstStealFallback z c mt = some mt') : mt' ≠ .movable := by
  unfold firstStealFallback stealFallbacks at h
  simp only [hmt, ite_false] at h
  have := List.find?_some h
  have hmem := List.mem_of_find?_eq_some h
  simp only [List.mem_filter, decide_eq_true_eq] at hmem
  exact hmem.2

/-- The patched step relation: `Linux.Step` with exactly two constructors replaced —
`claimBlock` uses `claimThresholdMet'` (patch 3/5) and `steal` consults
`firstStealFallback` (patch 4/5); every other constructor is copied unchanged
(compaction capture is not modelled). Spelling the constructors out, rather than
wrapping `Linux.Step` behind an event-level guard, keeps the whole-block claim
`claimBig` from a movable list (allowed by the series: movable → non-movable always)
and removes the old threshold for movable requests as well. -/
inductive Step (fl : AllocFlags) : Zone g → Event → Zone g → Prop
  | smallest {z : Zone g} {o c : Nat} {mt : MT} {p : Nat} :
      smallestAt z o c mt p →
      Step fl z (.alloc p o mt) (allocate (expand z p c o mt) p o mt)
  | fromReserve {z : Zone g} {o c : Nat} {mt : MT} {p : Nat} :
      (fl.highatomic = true ∨ fl.mayUseReserve = true) →
      smallestAt z o c .highatomic p →
      Step fl z (.alloc p o mt) (allocate (expand z p c o .highatomic) p o mt)
  | claimBig {z : Zone g} {o c : Nat} {mt mt' : MT} {p : Nat} :
      noFreeOfType z o mt →
      claimMinOrder g o fl ≤ c → c ≤ g.maxOrder → g.pageblockOrder ≤ c →
      shouldTryClaim g c mt = true →
      firstFallback z c mt = some mt' → p ∈ z.freeList c mt' →
      Step fl z (.alloc p o mt) (allocate (expand (setLabelRange z p c mt) p c o mt) p o mt)
  /-- `try_to_claim_block` below pageblock order with the series' threshold
  `should_claim_used_block()` in place of v7.3's. -/
  | claimBlock {z : Zone g} {o c : Nat} {mt mt' : MT} {p : Nat} {c' p' : Nat} :
      noFreeOfType z o mt →
      claimMinOrder g o fl ≤ c → c < g.pageblockOrder →
      shouldTryClaim g c mt = true →
      firstFallback z c mt = some mt' → p ∈ z.freeList c mt' →
      claimThresholdMet' g mt (z.label (g.blockOf p))
        (z.freePagesIn (g.blockOf p)) (z.movablePagesIn (g.blockOf p)) →
      smallestAt (relabelBlock z (g.blockOf p) mt) o c' mt p' →
      Step fl z (.alloc p' o mt)
        (allocate (expand (relabelBlock z (g.blockOf p) mt) p' c' o mt) p' o mt)
  /-- `__rmqueue_steal` over the series' fallback list (no MOVABLE list for a
  non-movable request). -/
  | steal {z : Zone g} {o c : Nat} {mt mt' : MT} {p : Nat} :
      fl.nofragment = false →
      noFreeOfType z o mt →
      o ≤ c → firstStealFallback z c mt = some mt' → p ∈ z.freeList c mt' →
      Step fl z (.alloc p o mt) (allocate (expand z p c o mt') p o mt)
  | freeDirect {z : Zone g} {p o : Nat} :
      (∀ q, p ≤ q → q < p + 2 ^ o → (z.page q).isUsed = true) →
      p % 2 ^ o = 0 → p + 2 ^ o ≤ g.nrPages → o ≤ g.maxOrder →
      (∀ q, p ≤ q → q < p + 2 ^ o → z.label (g.blockOf q) = z.label (g.blockOf p)) →
      NotOnPcp z p o →
      Step fl z (.free p o) (freeOne z p o (z.label (g.blockOf p)))
  | pcpPut {z : Zone g} {p o : Nat} :
      (∀ q, p ≤ q → q < p + 2 ^ o → (z.page q).isUsed = true) →
      p % 2 ^ o = 0 → p + 2 ^ o ≤ g.nrPages → pcpAllowedOrder g o → NotOnPcp z p o →
      Step fl z (.pcpPut p o)
        { z with pcp := (p, o, pcpListType (z.label (g.blockOf p))) :: z.pcp }
  /-- `rmqueue_bulk` refills through the *patched* `__rmqueue`. -/
  | pcpBulk {z z' : Zone g} {p o : Nat} {mt : MT} :
      Step fl z (.alloc p o mt) z' → pcpAllowedOrder g o →
      Step fl z (.pcpPut p o) { z' with pcp := (p, o, mt) :: z'.pcp }
  | pcpDrain {z : Zone g} {p o : Nat} {lmt : MT} :
      (p, o, lmt) ∈ z.pcp →
      (∀ q, p ≤ q → q < p + 2 ^ o → (z.page q).isUsed = true) →
      p % 2 ^ o = 0 → p + 2 ^ o ≤ g.nrPages → o ≤ g.maxOrder →
      (∀ q, p ≤ q → q < p + 2 ^ o → z.label (g.blockOf q) = z.label (g.blockOf p)) →
      Step fl z (.pcpDrain p o)
        (freeOne { z with pcp := z.pcp.erase (p, o, lmt) } p o (z.label (g.blockOf p)))
  | pcpAlloc {z : Zone g} {p o : Nat} {lmt : MT} :
      (p, o, lmt) ∈ z.pcp →
      Step fl z (.alloc p o lmt) (allocate { z with pcp := z.pcp.erase (p, o, lmt) } p o lmt)
  | migrate {z : Zone g} {a d : Nat} :
      (z.page a).isMovableContent = true → a < g.nrPages → z.page d = .free 0 →
      z.label (g.blockOf d) = .movable → NotOnPcp z a 0 →
      Step fl z (.migrate a d) (freeOne (allocate z d 0 .movable) a 0 (z.label (g.blockOf a)))
  | reserveHA {z : Zone g} {b q : Nat} :
      (z.label b).mergeable = true → b < g.nrBlocks →
      g.blockOf q = b → (z.page q).isUsed = true →
      Step fl z (.reserveHA b) (relabelBlock z b .highatomic)
  | unreserveHA {z : Zone g} {b p c : Nat} {mt : MT} :
      z.label b = .highatomic → mt.isPcp = true →
      g.blockOf p = b → z.page p = .free c → c < g.pageblockOrder →
      Step fl z (.unreserveHA b mt) (relabelBlock z b mt)
  | unreserveHABig {z : Zone g} {p c : Nat} {mt : MT} :
      z.freeMT p = .highatomic → mt.isPcp = true →
      z.page p = .free c → g.pageblockOrder ≤ c →
      Step fl z (.unreserveHA (g.blockOf p) mt)
        { setLabelRange z p c mt with freeMT := Function.update z.freeMT p mt }

/-- **Goal property of the series** (cover letter: "keeps new placements to
their own type and stops polluting movable blocks"): through the buddy paths,
a non-movable request never lands in a block that is labelled MOVABLE
afterwards — *without* needing `ALLOC_NOFRAGMENT`.  Under v7.3 this only holds
with `defrag_mode` (`Linux.nofragment_alloc_label`), and `Linux.steal_can_pollute`
shows it fails without. -/
theorem nonmovable_alloc_not_in_movable_block {fl : AllocFlags}
    {z z' : Zone g} {p o : Nat} {mt : MT} (hmt : mt ≠ .movable)
    (hwf : WF z) (hh : Hygiene z)
    (hs : Step fl z (.alloc p o mt) z')
    (hnotpcp : ∀ lmt, (p, o, lmt) ∉ z.pcp) :
    ∀ q, p ≤ q → q < p + 2 ^ o → z'.label (g.blockOf q) ≠ .movable := by
  intro q h1 h2
  cases hs with
  | smallest hsm =>
    obtain ⟨hoc, hmem, -⟩ := hsm
    rw [mem_freeList] at hmem
    simp only [allocate_label, expand_label]
    rw [label_of_head hwf hh hmem.2.1 hmem.2.2 hoc q h1 h2]; exact hmt
  | fromReserve _ hsm =>
    obtain ⟨hoc, hmem, -⟩ := hsm
    rw [mem_freeList] at hmem
    simp only [allocate_label, expand_label]
    rw [label_of_head hwf hh hmem.2.1 hmem.2.2 hoc q h1 h2]; decide
  | claimBig _ hmin _ hc _ _ hmem =>
    rw [mem_freeList] at hmem
    have hoc := le_trans (le_claimMinOrder g o fl) hmin
    rw [claimBig_label hwf hmem.2.1 hc hoc q h1 h2]; exact hmt
  | claimBlock _ _ hc _ _ hmem _ hsm =>
    rw [mem_freeList] at hmem
    simp only [allocate_label, expand_label]
    rw [claimBlock_label hwf hh hmem.2.1 hc hsm q h1 h2]; exact hmt
  | steal _ _ hoc hff hmem =>
    rw [mem_freeList] at hmem
    simp only [allocate_label, expand_label]
    rw [label_of_head hwf hh hmem.2.1 hmem.2.2 hoc q h1 h2]
    exact firstStealFallback_not_movable z _ mt _ hmt hff
  | pcpAlloc hmem => exact absurd hmem (hnotpcp _)

end TypeFollowsContent

/-! ## Part B — per-cpu pageblock ownership (Weiner) -/
namespace PcpOwnership

/-- Abstract per-cpu view: which blocks a CPU owns, which of its owned frames
are cached locally (`PagePCPBuddy` fragments), and which owned blocks have
fragments parked in the zone buddy (Phase-0 recovery list). -/
structure Cpu where
  owned : Finset Nat
  cachedFree : Finset Nat
  recoverable : Finset Nat

/-- Zone-side ownership map. `none` = block is not owned by any CPU. -/
structure Owned (g : Geometry) where
  owner : Nat → Option Nat
  cpu : Nat → Cpu

/-- Refill phases of `rmqueue_bulk` in the patch. -/
inductive RefillPhase
  /-- Phase 0: recover owned fragments previously drained to the zone buddy. -/
  | recover
  /-- Phase 1: claim whole, fully free pageblocks from the zone buddy. -/
  | claimWhole
  /-- Phase 2: sub-pageblock chunks of the request's own type, no stealing. -/
  | chunks
  /-- Phase 3: classic `__rmqueue` with migratetype fallback. -/
  | classic
  deriving DecidableEq, Repr

/-- Phases 0–2 never change a block label; only Phase 3 can fall back. -/
def phaseMayFallback : RefillPhase → Bool
  | .classic => true
  | _ => false

/-- **Routing invariant**: a page freed anywhere returns to the pcp of the
block's owner ("frees route back to the owner's PCP regardless of which CPU
frees").  Stated as a property of the free event. -/
def RoutesToOwner (ow : Owned g) (p : Nat) (freeingCpu targetCpu : Nat) : Prop :=
  match ow.owner (g.blockOf p) with
  | some c => targetCpu = c
  | none => targetCpu = freeingCpu

/-- **Containment**: because owned blocks are claimed whole (Phase 1) or
recovered (Phase 0) for the pcp's own type, allocations served from an owned
block never place foreign-type content in it.  Combined with routing, a CPU's
churn is absorbed by the blocks it already owns; new blocks are consumed only
when owned capacity is exhausted ("keeping fragmentation contained").
Formal statement over the zone model: an allocation of type `mt` served from a
block owned for type `mt` leaves the block label unchanged. -/
theorem owned_block_label_stable (z : Zone g) (p o : Nat) (mt : MT) (b : Nat) :
    (allocate (expand z p (g.pageblockOrder) o mt) p o mt).label b = z.label b := by
  rfl

/-- Expected effect to validate empirically (not provable in the abstract
model): with ownership + recovery, the number of distinct pageblocks a CPU
touches for a stream of short-lived order-0 allocations is bounded by its pcp
high watermark divided by `pageblock_nr_pages`, plus one. -/
def touchedBlocksBound (pcpHigh : Nat) (g : Geometry) : Nat :=
  pcpHigh / g.blockPages + 1

end PcpOwnership

/-! ## Part C — superpageblocks: physical predicates -/
namespace SPB

/-- Geometry of superpageblocks: `pudOrder` (18 for 1G with 4k pages) and the
number of pageblocks per SPB (`SUPERBLOCK_NR_PAGEBLOCKS`, 512 on x86-64/arm64-4k). -/
structure SpbGeometry (g : Geometry) where
  pudOrder : Nat
  pb_le_pud : g.pageblockOrder ≤ pudOrder

def SpbGeometry.blocksPerSpb {g : Geometry} (sg : SpbGeometry g) : Nat :=
  2 ^ (sg.pudOrder - g.pageblockOrder)

variable {g : Geometry} (sg : SpbGeometry g)

/-- Blocks of superpageblock `s`. -/
def blocks (s : Nat) : Finset Nat :=
  Finset.Ico (s * sg.blocksPerSpb) (s * sg.blocksPerSpb + sg.blocksPerSpb)

/-- Tracked content bits of a block (`PB_has_unmovable`, `PB_has_reclaimable`,
`PB_has_movable`).  They are *set* when content of that type is placed and
*cleared* only when the block is fully free again or a migration scan finds no
movable page, so they over-approximate the physical content. -/
structure ContentBits where
  hasUnmovable : Nat → Bool
  hasReclaimable : Nat → Bool
  hasMovable : Nat → Bool

/-- Soundness of the tracked bits w.r.t. the physical zone. -/
structure ContentBits.Sound (cb : ContentBits) (z : Zone g) : Prop where
  pinned_tracked : ∀ b, 0 < z.pinnedPagesIn b → cb.hasUnmovable b = true ∨ cb.hasReclaimable b = true
  movable_tracked : ∀ b, 0 < z.movablePagesIn b → cb.hasMovable b = true

/-- A block is *clean* if it holds only free or movable content (tracked). -/
def blockClean (cb : ContentBits) (b : Nat) : Prop :=
  cb.hasUnmovable b = false ∧ cb.hasReclaimable b = false

/-- An SPB is *tainted* iff some block in it is not clean (or is reserved; we
fold reservations into the bits). -/
def tainted (cb : ContentBits) (s : Nat) : Prop := ∃ b ∈ blocks sg s, ¬ blockClean cb b
/-- *Clean*: only free + movable blocks. -/
def clean (cb : ContentBits) (s : Nat) : Prop := ∀ b ∈ blocks sg s, blockClean cb b

/-- Physical 1G-capability: every block is THP-capable, i.e. a 1G page can be
produced by migration alone. -/
def gigaCapable (z : Zone g) (s : Nat) : Prop := ∀ b ∈ blocks sg s, z.thpCapable b

/-- Sound tracking means a clean SPB is physically 1G-capable: the steering
decisions made on tracked bits are safe. -/
theorem clean_gigaCapable (cb : ContentBits) (z : Zone g) (hs : cb.Sound z) (s : Nat)
    (hc : clean sg cb s) : gigaCapable sg z s := by
  intro b hb
  have hcb := hc b hb
  unfold thpCapable
  by_contra hne
  have hpos : 0 < z.pinnedPagesIn b := Nat.pos_of_ne_zero hne
  rcases hs.pinned_tracked b hpos with h | h
  · exact absurd h (by simp [hcb.1])
  · exact absurd h (by simp [hcb.2])

/-- `spb_get_category` / fullness buckets of patch 10/40. -/
inductive Fullness | full | q75 | q50 | q25 | almostEmpty
  deriving DecidableEq, Repr

/-- Steering policy of the series, as a *preference order* over candidate
SPBs for a request (patches 11, 12, 18, 19, 20, 26). -/
inductive Source
  /-- free space inside an already tainted SPB (whole block, then sub-block) -/
  | taintedSpb
  /-- a completely free SPB -/
  | emptySpb
  /-- a clean SPB holding movable content: tainting it is the last resort,
  only after reclaim + compaction failed, never for `ALLOC_HIGHORDER_OPTIONAL` -/
  | cleanSpb
  deriving DecidableEq, Repr

/-- `ALLOC_HIGHORDER_OPTIONAL` (patch 26/40): `__GFP_NORETRY` without
`__GFP_RETRY_MAYFAIL`, or atomic shape (no `__GFP_DIRECT_RECLAIM`, no
`__GFP_NOMEMALLOC`, no `__GFP_NOFAIL`). -/
structure Gfp where
  noretry : Bool
  retryMayfail : Bool
  directReclaim : Bool
  nomemalloc : Bool
  nofail : Bool
  memalloc : Bool

def Gfp.highorderOptional (gfp : Gfp) : Bool :=
  !gfp.memalloc && !gfp.nofail &&
    ((gfp.noretry && !gfp.retryMayfail) || (!gfp.directReclaim && !gfp.nomemalloc))

/-- The non-movable placement rule: the source a non-movable request may use,
given whether tainted SPBs still have usable free space, whether reclaim and
compaction were already tried, and the request's gfp shape. -/
def nonmovableSource (taintedHasSpace reclaimTried : Bool) (gfp : Gfp) : Option Source :=
  if taintedHasSpace then some .taintedSpb
  else if gfp.highorderOptional then none
  else if reclaimTried then some .cleanSpb
  else some .emptySpb

/-- A clean SPB is only ever tainted when tainted SPBs have no usable space,
reclaim/compaction were tried, and the caller cannot fall back. -/
theorem taint_only_when_unavoidable (t r : Bool) (gfp : Gfp)
    (h : nonmovableSource t r gfp = some .cleanSpb) :
    t = false ∧ gfp.highorderOptional = false ∧ r = true := by
  unfold nonmovableSource at h
  split_ifs at h with h1 h2 h3 <;> simp_all

end SPB

/-! ## Part C' — the bin model and the taint bound -/
namespace BinModel

/-- Abstract configuration: `nrSpb` superpageblocks, each able to absorb `K`
pages of non-movable content before it is full (after evacuation of movable
content; `K` is the usable capacity, which the series keeps high through the
background defragmentation worker). -/
structure Config where
  nrSpb : Nat
  K : Nat
  K_pos : 0 < K

variable {cfg : Config}

/-- State: non-movable pages live in each SPB and the peak total seen so far. -/
structure State (cfg : Config) where
  live : Fin cfg.nrSpb → Nat
  peak : Nat

namespace State

def total (s : State cfg) : Nat := ∑ i, s.live i
/-- Tainted SPBs: those holding non-movable content. -/
def tainted (s : State cfg) : Finset (Fin cfg.nrSpb) := Finset.univ.filter (fun i => 0 < s.live i)
def nrTainted (s : State cfg) : Nat := s.tainted.card
/-- SPBs that are 1G-capable *now*: everything else. -/
def nrGigaCapable (s : State cfg) : Nat := cfg.nrSpb - s.nrTainted

structure Bounded (s : State cfg) : Prop where
  le_K : ∀ i, s.live i ≤ cfg.K
  total_le_peak : s.total ≤ s.peak

end State

/-- Steering discipline (patches 11/19/20/26, GigaBlocks design): a
non-movable page goes into a tainted SPB with spare capacity whenever one
exists; a fresh SPB is opened only when *every* tainted SPB is full. -/
inductive Step : State cfg → State cfg → Prop
  | allocTainted (s : State cfg) (i : Fin cfg.nrSpb) :
      0 < s.live i → s.live i < cfg.K →
      Step s ⟨Function.update s.live i (s.live i + 1), max s.peak (s.total + 1)⟩
  | allocFresh (s : State cfg) (i : Fin cfg.nrSpb) :
      s.live i = 0 → (∀ j, 0 < s.live j → s.live j = cfg.K) →
      Step s ⟨Function.update s.live i 1, max s.peak (s.total + 1)⟩
  | free (s : State cfg) (i : Fin cfg.nrSpb) :
      0 < s.live i →
      Step s ⟨Function.update s.live i (s.live i - 1), s.peak⟩

/-- The unsteered baseline (v7.3): a non-movable page may land in *any* SPB. -/
inductive BaseStep : State cfg → State cfg → Prop
  | alloc (s : State cfg) (i : Fin cfg.nrSpb) :
      s.live i < cfg.K →
      BaseStep s ⟨Function.update s.live i (s.live i + 1), max s.peak (s.total + 1)⟩
  | free (s : State cfg) (i : Fin cfg.nrSpb) :
      0 < s.live i →
      BaseStep s ⟨Function.update s.live i (s.live i - 1), s.peak⟩

inductive Steps (R : State cfg → State cfg → Prop) : State cfg → State cfg → Prop
  | refl (s) : Steps R s s
  | tail {s s' s''} : Steps R s s' → R s' s'' → Steps R s s''

/-- The initial state: nothing allocated. -/
def init (cfg : Config) : State cfg := ⟨fun _ => 0, 0⟩

/-- The inductive invariant: with `n` tainted SPBs, the peak demand once
exceeded the capacity of `n - 1` of them. -/
def Inv (s : State cfg) : Prop :=
  s.Bounded ∧ (s.nrTainted = 0 ∨ (s.nrTainted - 1) * cfg.K + 1 ≤ s.peak)

theorem total_eq_sum_tainted (s : State cfg) :
    s.total = ∑ i ∈ s.tainted, s.live i := by
  unfold State.total State.tainted
  rw [Finset.sum_filter]
  apply Finset.sum_congr rfl
  intro i _
  split_ifs with h
  · rfl
  · omega

/-- When every tainted SPB is full, the total equals `nrTainted * K`. -/
theorem total_of_all_full (s : State cfg) (hfull : ∀ j, 0 < s.live j → s.live j = cfg.K) :
    s.total = s.nrTainted * cfg.K := by
  rw [total_eq_sum_tainted]
  unfold State.nrTainted
  rw [Finset.card_eq_sum_ones, Finset.sum_mul]
  apply Finset.sum_congr rfl
  intro i hi
  simp only [State.tainted, Finset.mem_filter] at hi
  rw [hfull i hi.2]; ring

theorem inv_init : Inv (init cfg) := by
  refine ⟨⟨fun _ => Nat.zero_le _, ?_⟩, Or.inl ?_⟩
  · simp [State.total, init]
  · simp [State.nrTainted, State.tainted, init]

/-- Updating one coordinate changes the total by the difference. -/
theorem total_update (s : State cfg) (i : Fin cfg.nrSpb) (v pk : Nat) :
    (State.total (cfg := cfg) ⟨Function.update s.live i v, pk⟩) + s.live i = s.total + v := by
  unfold State.total
  simp only
  rw [← Finset.sum_erase_add _ _ (Finset.mem_univ i),
      ← Finset.sum_erase_add _ _ (Finset.mem_univ i)]
  rw [Function.update_self]
  have : ∀ j ∈ Finset.univ.erase i, Function.update s.live i v j = s.live j := by
    intro j hj
    rw [Function.update_of_ne (Finset.ne_of_mem_erase hj)]
  rw [Finset.sum_congr rfl this]
  ring

theorem tainted_update_pos (s : State cfg) (i : Fin cfg.nrSpb) (v pk : Nat) (hv : 0 < v) :
    (State.tainted (cfg := cfg) ⟨Function.update s.live i v, pk⟩) = insert i s.tainted := by
  ext j
  simp only [State.tainted, Finset.mem_filter, Finset.mem_univ, true_and, Finset.mem_insert]
  by_cases hji : j = i
  · subst hji; simp [hv]
  · simp [Function.update_of_ne hji, hji]

theorem tainted_update_zero (s : State cfg) (i : Fin cfg.nrSpb) (pk : Nat) :
    (State.tainted (cfg := cfg) ⟨Function.update s.live i 0, pk⟩) = s.tainted.erase i := by
  ext j
  simp only [State.tainted, Finset.mem_filter, Finset.mem_univ, true_and, Finset.mem_erase]
  by_cases hji : j = i
  · subst hji; simp
  · simp [Function.update_of_ne hji, hji]

theorem tainted_update_le (s : State cfg) (i : Fin cfg.nrSpb) (v pk : Nat) :
    (State.tainted (cfg := cfg) ⟨Function.update s.live i v, pk⟩).card ≤ s.tainted.card + 1 := by
  by_cases hv : 0 < v
  · rw [tainted_update_pos s i v pk hv]; exact Finset.card_insert_le _ _
  · have : v = 0 := by omega
    subst this
    rw [tainted_update_zero]
    exact le_trans (Finset.card_erase_le) (Nat.le_succ _)

/-- **Invariant preservation** under the steering discipline. -/
theorem inv_step {s s' : State cfg} (hi : Inv s) (hs : Step s s') : Inv s' := by
  obtain ⟨⟨hK, htp⟩, hinv⟩ := hi
  cases hs with
  | allocTainted i hpos hlt =>
    have htot := total_update s i (s.live i + 1) (max s.peak (s.total + 1))
    have htaint : State.tainted (cfg := cfg)
        ⟨Function.update s.live i (s.live i + 1), max s.peak (s.total + 1)⟩ = s.tainted := by
      rw [tainted_update_pos s i _ _ (Nat.succ_pos _)]
      apply Finset.insert_eq_of_mem
      simp [State.tainted, hpos]
    refine ⟨⟨?_, ?_⟩, ?_⟩
    · intro j; by_cases hji : j = i
      · subst hji; simp [Function.update_self]; omega
      · simp [Function.update_of_ne hji]; exact hK j
    · simp only; omega
    · simp only [State.nrTainted, htaint]; rcases hinv with h | h
      · exact Or.inl h
      · exact Or.inr (le_trans h (le_max_left _ _))
  | allocFresh i hz hfull =>
    have htot := total_update s i 1 (max s.peak (s.total + 1))
    have hall := total_of_all_full s hfull
    have htaint := tainted_update_pos s i 1 (max s.peak (s.total + 1)) Nat.one_pos
    have hnotin : i ∉ s.tainted := by simp [State.tainted, hz]
    refine ⟨⟨?_, ?_⟩, Or.inr ?_⟩
    · intro j; by_cases hji : j = i
      · subst hji; simp [Function.update_self]; exact cfg.K_pos
      · simp [Function.update_of_ne hji]; exact hK j
    · simp only; omega
    · simp only [State.nrTainted, htaint, Finset.card_insert_of_notMem hnotin, Nat.add_sub_cancel]
      simp only [State.nrTainted] at hall
      rw [← hall]
      exact le_max_right _ _
  | free i hpos =>
    have htot := total_update s i (s.live i - 1) s.peak
    have hcard := tainted_update_le s i (s.live i - 1) s.peak
    refine ⟨⟨?_, ?_⟩, ?_⟩
    · intro j; by_cases hji : j = i
      · subst hji; simp [Function.update_self]; have := hK j; omega
      · simp [Function.update_of_ne hji]; exact hK j
    · simp only; omega
    · -- the tainted set can only shrink (or stay), and `peak` is unchanged
      have hsub : State.tainted (cfg := cfg) ⟨Function.update s.live i (s.live i - 1), s.peak⟩
          ⊆ s.tainted := by
        intro j hj
        simp only [State.tainted, Finset.mem_filter, Finset.mem_univ, true_and] at hj ⊢
        by_cases hji : j = i
        · subst hji; simp [Function.update_self] at hj; omega
        · simpa [Function.update_of_ne hji] using hj
      have hle := Finset.card_le_card hsub
      simp only [State.nrTainted] at hinv ⊢
      rcases hinv with h | h
      · left; omega
      · by_cases hz : (State.tainted (cfg := cfg) ⟨Function.update s.live i (s.live i - 1), s.peak⟩).card = 0
        · exact Or.inl hz
        · right
          have : ((State.tainted (cfg := cfg) ⟨Function.update s.live i (s.live i - 1), s.peak⟩).card - 1) * cfg.K
              ≤ (s.tainted.card - 1) * cfg.K := Nat.mul_le_mul_right _ (by omega)
          omega

theorem inv_steps {s s' : State cfg} (hi : Inv s) (hs : Steps Step s s') : Inv s' := by
  induction hs with
  | refl => exact hi
  | tail _ h ih => exact inv_step ih h

/-- **Taint bound (main theorem of Part C).** Under the steering discipline,
from an empty zone, the number of tainted superpageblocks never exceeds
⌈peak non-movable demand / K⌉.  Consequently at least
`nrSpb - ⌈peak / K⌉` superpageblocks remain 1G-capable at all times. -/
theorem taint_bound {s : State cfg} (hs : Steps Step (init cfg) s) :
    s.nrTainted ≤ (s.peak + cfg.K - 1) / cfg.K := by
  obtain ⟨_, hinv⟩ := inv_steps inv_init hs
  have hK := cfg.K_pos
  rcases Nat.eq_zero_or_pos s.nrTainted with h0 | hn
  · rw [h0]; exact Nat.zero_le _
  · have h : (s.nrTainted - 1) * cfg.K + 1 ≤ s.peak := by
      rcases hinv with h | h
      · omega
      · exact h
    -- (n-1)K + 1 ≤ peak  ⇒  n ≤ ⌈peak/K⌉
    rw [Nat.le_div_iff_mul_le hK]
    have hmul : cfg.K ≤ s.nrTainted * cfg.K := Nat.le_mul_of_pos_left cfg.K hn
    calc s.nrTainted * cfg.K = (s.nrTainted - 1) * cfg.K + cfg.K := by
            rw [Nat.sub_one_mul]; omega
      _ ≤ s.peak + cfg.K - 1 := by omega

theorem gigaCapable_bound {s : State cfg} (hs : Steps Step (init cfg) s) :
    cfg.nrSpb - (s.peak + cfg.K - 1) / cfg.K ≤ s.nrGigaCapable := by
  unfold State.nrGigaCapable
  have := taint_bound hs
  omega

/-- **The baseline has no such bound**: without steering, `n ≤ nrSpb` pages can
taint `n` distinct superpageblocks (one page each), so with `K` large the
baseline reaches `n` tainted SPBs where the steered allocator has `⌈n/K⌉`.
This is exactly the "751 of 754 1GB ranges mixed" observation of the GigaBlocks
cover letter. -/
theorem base_can_scatter (cfg : Config) (n : Nat) (hn : n ≤ cfg.nrSpb) :
    ∃ s : State cfg, Steps BaseStep (init cfg) s ∧ s.nrTainted = n ∧ s.peak = n := by
  suffices h : ∃ s : State cfg, Steps BaseStep (init cfg) s ∧ (∀ j, s.live j ≤ 1) ∧
      s.nrTainted = n ∧ s.peak = n by
    obtain ⟨s, h1, _, h3, h4⟩ := h
    exact ⟨s, h1, h3, h4⟩
  induction n with
  | zero =>
    exact ⟨init cfg, Steps.refl _, fun _ => Nat.zero_le _,
      by simp [State.nrTainted, State.tainted, init], rfl⟩
  | succ k ih =>
    obtain ⟨s, hsteps, hle, hcard, hpeak⟩ := ih (Nat.le_of_succ_le hn)
    -- some SPB is still clean, otherwise all nrSpb would be tainted
    have hex : ∃ i : Fin cfg.nrSpb, s.live i = 0 := by
      by_contra hall
      simp only [not_exists] at hall
      have huniv : s.tainted = Finset.univ := by
        ext i
        simp only [State.tainted, Finset.mem_filter, Finset.mem_univ, true_and, iff_true]
        exact Nat.pos_of_ne_zero (hall i)
      have hc : s.nrTainted = cfg.nrSpb := by simp [State.nrTainted, huniv]
      omega
    obtain ⟨i, hi⟩ := hex
    have htot : s.total = s.nrTainted := by
      rw [total_eq_sum_tainted]
      unfold State.nrTainted
      rw [Finset.card_eq_sum_ones]
      apply Finset.sum_congr rfl
      intro j hj
      simp only [State.tainted, Finset.mem_filter] at hj
      have := hle j; omega
    have hnotin : i ∉ s.tainted := by simp [State.tainted, hi]
    refine ⟨⟨Function.update s.live i (s.live i + 1), max s.peak (s.total + 1)⟩,
      Steps.tail hsteps (BaseStep.alloc s i (by rw [hi]; exact cfg.K_pos)), ?_, ?_, ?_⟩
    · intro j; by_cases hji : j = i
      · subst hji; simp [hi]
      · simp [Function.update_of_ne hji]; exact hle j
    · simp only [State.nrTainted]
      rw [tainted_update_pos s i (s.live i + 1) (max s.peak (s.total + 1)) (Nat.succ_pos _),
        Finset.card_insert_of_notMem hnotin]
      simp only [State.nrTainted] at hcard; omega
    · simp only; rw [htot, hcard, hpeak]; omega

end BinModel

end Patchsets
end MMSpecs
