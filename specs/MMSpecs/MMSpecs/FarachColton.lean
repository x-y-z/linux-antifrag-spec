/-
# Spec 2 — Farach-Colton et al.: contiguous allocation, reallocation, aging

Formal statements of the models and results surveyed in
`research/farach-colton-antifragmentation.md` (Part C numbering P1–P8), plus
the *Linux variant* of the reallocation problem in which some objects are
unmovable.  Paper theorems are stated as `theorem … := by sorry` tagged
`PAPER:` — they are results we import, not results we prove here; what we
*do* prove are the structural facts the proposal in `findings/` relies on.

* **P1** Packed-memory array (Bender–Demaine–Farach-Colton; Bender–Hu):
  density thresholds per tree level, the density invariant, rebalance.
* **P4** Maintaining arrays of contiguous objects (Bender–Fekete–Kamphans–
  Schweer): modules of power-of-two classes, O(1) moves per update.
* **P5** Cost-oblivious storage reallocation (Bender–Farach-Colton–Fekete–
  Fineman–Gilbert): footprint `(1+ε)V`, subadditive cost.
* **P6** Memory reallocation (Farach-Colton–Kuszmaul–Sheffield–Westover 2024;
  Jin 2026): overhead per update, resizable allocators, bounds.
* **P8** File-system aging (FAST'17 / HotStorage'19 / 2024): the dynamic layout
  score as the aging metric; the "natural transfer size" design rule.
-/
import MMSpecs.Basic
import Mathlib.Analysis.SpecialFunctions.Log.Base

namespace MMSpecs
namespace FarachColton

/-! ## P1 — Packed-memory array -/
namespace PMA

/-- PMA parameters: an array of `capacity` cells, a conceptual complete binary
tree whose leaves are segments of `segLen` cells and whose depth is `depth`;
density thresholds at the root `ρ₀ < τ₀` and at the leaves `ρ_d < τ_d` with
`0 < ρ_d < ρ₀ < τ₀ < τ_d ≤ 1`.  Thresholds are rationals in `[0,1]`. -/
structure Params where
  capacity : Nat
  segLen : Nat
  depth : Nat
  ρ₀ : ℚ
  τ₀ : ℚ
  ρd : ℚ
  τd : ℚ
  h_order : 0 < ρd ∧ ρd < ρ₀ ∧ ρ₀ < τ₀ ∧ τ₀ < τd ∧ τd ≤ 1

/-- Upper density threshold at depth `k`: `τ_k = τ₀ + (τ_d − τ₀)·k/d`. -/
def τ (P : Params) (k : Nat) : ℚ := P.τ₀ + (P.τd - P.τ₀) * (k : ℚ) / (P.depth : ℚ)
/-- Lower density threshold at depth `k`: `ρ_k = ρ₀ − (ρ₀ − ρ_d)·k/d`. -/
def ρ (P : Params) (k : Nat) : ℚ := P.ρ₀ - (P.ρ₀ - P.ρd) * (k : ℚ) / (P.depth : ℚ)

/-- Thresholds get *looser* towards the leaves: `τ` increases with depth. -/
theorem τ_mono (P : Params) (hd : 0 < P.depth) {j k : Nat} (hjk : j ≤ k) : τ P j ≤ τ P k := by
  unfold τ
  have h1 : (0:ℚ) ≤ P.τd - P.τ₀ := by linarith [P.h_order.2.2.2.1]
  have h2 : (0:ℚ) < (P.depth : ℚ) := by exact_mod_cast hd
  have h3 : (j:ℚ) ≤ k := by exact_mod_cast hjk
  have : (P.τd - P.τ₀) * (j:ℚ) / P.depth ≤ (P.τd - P.τ₀) * (k:ℚ) / P.depth := by
    apply div_le_div_of_nonneg_right _ h2.le
    exact mul_le_mul_of_nonneg_left h3 h1
  linarith

/-- `ρ` decreases with depth. -/
theorem ρ_anti (P : Params) (hd : 0 < P.depth) {j k : Nat} (hjk : j ≤ k) : ρ P k ≤ ρ P j := by
  unfold ρ
  have h1 : (0:ℚ) ≤ P.ρ₀ - P.ρd := by linarith [P.h_order.2.1]
  have h2 : (0:ℚ) < (P.depth : ℚ) := by exact_mod_cast hd
  have h3 : (j:ℚ) ≤ k := by exact_mod_cast hjk
  have : (P.ρ₀ - P.ρd) * (j:ℚ) / P.depth ≤ (P.ρ₀ - P.ρd) * (k:ℚ) / P.depth := by
    apply div_le_div_of_nonneg_right _ h2.le
    exact mul_le_mul_of_nonneg_left h3 h1
  linarith

/-- A PMA layout: which cells are occupied (elements are abstract; order is
not needed for the density facts). -/
structure Layout (P : Params) where
  occ : Fin P.capacity → Bool

/-- Density of the cell window `[lo, lo+len)`. -/
def density {P : Params} (L : Layout P) (lo len : Nat) : ℚ :=
  if len = 0 then 0 else
    (((Finset.univ.filter (fun i : Fin P.capacity => lo ≤ i.val ∧ i.val < lo + len ∧ L.occ i = true)).card : ℚ) / len)

/-- Node `(k, j)`: the `j`-th window at depth `k`, of length `segLen · 2^(d−k)`. -/
def nodeLen (P : Params) (k : Nat) : Nat := P.segLen * 2 ^ (P.depth - k)
def nodeLo (P : Params) (k j : Nat) : Nat := j * nodeLen P k

/-- **Density invariant** of the PMA (Bender–Demaine–Farach-Colton, SICOMP'05
§2; Bender–Hu TODS'07 Def. 1): every node at depth `k` has density in
`[ρ_k, τ_k]`. -/
def DensityInv {P : Params} (L : Layout P) : Prop :=
  ∀ k j, k ≤ P.depth → j < 2 ^ k → ρ P k ≤ density L (nodeLo P k j) (nodeLen P k) ∧
    density L (nodeLo P k j) (nodeLen P k) ≤ τ P k

/-- Rebalance cost model: number of elements whose cell changes. -/
def moves {P : Params} (L L' : Layout P) : Nat :=
  (Finset.univ.filter (fun i : Fin P.capacity => L.occ i ≠ L'.occ i)).card

/-- PAPER (SICOMP'05 Thm 2.5; TODS'07 Thm 1): with the density invariant
maintained by the smallest-ancestor-within-thresholds rebalance, inserts and
deletes cost `O(log² N)` amortized element moves (`O(1 + log² N / B)` memory
transfers).  Stated as an existential bound on any sequence of `n` updates. -/
theorem pma_amortized_moves : ∃ C : ℝ, ∀ (P : Params) (N : Nat), 2 ≤ N →
    ∀ (n : Nat) (trace : Fin (n+1) → Layout P),
      (∀ i, DensityInv (trace i)) →
      (∑ i : Fin n, (moves (trace i.castSucc) (trace i.succ) : ℝ)) ≤
        C * n * (Real.logb 2 N)^2 := by
  sorry

/-- The spacing the invariant buys: in any window at depth `k` the number of
*free* cells is at least `(1 − τ_k)·len`.  This is the PMA's "keep gaps
everywhere" discipline, the opposite of the packed layout a page allocator
wants for *unmovable* content (see `findings/03-farach-colton-mapping.md`). -/
theorem free_cells_lower {P : Params} (L : Layout P) (h : DensityInv L) (k j : Nat)
    (hk : k ≤ P.depth) (hj : j < 2 ^ k) :
    (1 - τ P k) * (nodeLen P k : ℚ) ≤
      (nodeLen P k : ℚ) - density L (nodeLo P k j) (nodeLen P k) * nodeLen P k := by
  have := (h k j hk hj).2
  nlinarith [this, show (0:ℚ) ≤ nodeLen P k from Nat.cast_nonneg _]

end PMA

/-! ## P4 — Arrays of contiguous objects (power-of-two classes) -/
namespace ContiguousObjects

/-- A module of size `2^c` placed at `pos`. -/
structure Module where
  cls : Nat
  pos : Nat
  deriving DecidableEq

def Module.size (m : Module) : Nat := 2 ^ m.cls

/-- Layout: a finite list of non-overlapping modules in an array of `A` cells. -/
structure Layout where
  A : Nat
  mods : List Module
  disjoint : mods.Pairwise (fun m₁ m₂ => m₁.pos + m₁.size ≤ m₂.pos ∨ m₂.pos + m₂.size ≤ m₁.pos)
  inRange : ∀ m ∈ mods, m.pos + m.size ≤ A

/-- ClassSort layout discipline (FCT'09 §4): modules sorted by class
(largest first) with at most two free "buffer" slots per class, so that the
free space is one contiguous suffix plus ≤ 2 holes per class. -/
def ClassSorted (L : Layout) : Prop :=
  L.mods.Pairwise (fun m₁ m₂ => m₂.cls ≤ m₁.cls ∧ m₁.pos ≤ m₂.pos)

/-- PAPER (FCT'09 Thm 6): ClassSort performs `O(1)` module moves per insert or
delete (worst case) while keeping the array able to host any module of size
≤ `A/2` not exceeding the free volume. -/
theorem classsort_O1_moves : ∃ c : Nat, ∀ (L L' : Layout), ClassSorted L → ClassSorted L' →
    -- one insert or delete between L and L'
    (L'.mods.length = L.mods.length + 1 ∨ L.mods.length = L'.mods.length + 1) →
    ((L.mods.filter (fun m => decide (m ∉ L'.mods))).length ≤ c) := by
  sorry

end ContiguousObjects

/-! ## P6 — Memory reallocation (FKSW 2024, Jin 2026) and the Linux variant -/
namespace Realloc

/-- Object identifiers. -/
abbrev ObjId := Nat

/-- A reallocation state in memory `Fin M`: live objects with positive sizes and
positions, pairwise disjoint and in range. -/
structure State (M : Nat) where
  live : Finset ObjId
  size : ObjId → Nat
  pos : ObjId → Nat
  size_pos : ∀ x ∈ live, 0 < size x
  disjoint : ∀ x ∈ live, ∀ y ∈ live, x ≠ y →
    (pos x + size x ≤ pos y ∨ pos y + size y ≤ pos x)
  inRange : ∀ x ∈ live, pos x + size x ≤ M

namespace State

variable {M : Nat}

/-- Total live volume `Σ μ`. -/
def volume (s : State M) : Nat := ∑ x ∈ s.live, s.size x

/-- Load constraint `Σ μ ≤ (1 − ε) M` (FKSW §1). -/
def loadOK (ε : ℚ) (s : State M) : Prop := (s.volume : ℚ) ≤ (1 - ε) * M

/-- Bytes moved between two states, counting objects live in both. -/
def moved (s s' : State M) : Nat :=
  ∑ y ∈ s.live ∩ s'.live, if s.pos y ≠ s'.pos y then s.size y else 0

/-- FKSW overhead of an update on object `x`:
`1 + (Σ_{y moved} μ y) / μ x`. -/
def overhead (s s' : State M) (x : ObjId) : ℚ :=
  1 + (moved s s' : ℚ) / (s.size x : ℚ)

/-- *Resizable* allocator (FKSW §5, Jin): everything lives below
`volume / (1 − ε)`. -/
def resizable (ε : ℚ) (s : State M) : Prop :=
  ∀ x ∈ s.live, ((s.pos x + s.size x : Nat) : ℚ) ≤ (s.volume : ℚ) / (1 - ε)

end State

/-- Update requests. -/
inductive Op
  | insert (x : ObjId) (sz : Nat)
  | delete (x : ObjId)

/-- An allocator is a (possibly randomized, modelled as a family indexed by a
seed) function from the current state and an op to the next state; here the
deterministic shape. -/
def Allocator (M : Nat) := State M → Op → State M

/-- Soundness of one allocator step w.r.t. the op. -/
def Sound {M : Nat} (A : Allocator M) : Prop :=
  ∀ (s : State M) (op : Op), match op with
    | .insert x sz => (A s op).live = insert x s.live ∧ (A s op).size x = sz ∧
        ∀ y ∈ s.live, (A s op).size y = s.size y
    | .delete x => (A s op).live = s.live.erase x ∧ ∀ y ∈ s.live, (A s op).size y = s.size y

/-- PAPER (folklore, FKSW §1): a deterministic allocator achieves worst-case
overhead `O(1/ε)` per update under the load constraint. -/
theorem folklore_inv_eps : ∃ C : ℚ, ∀ (M : Nat) (ε : ℚ), 0 < ε → ε < 1 →
    ∃ A : Allocator M, Sound A ∧
      ∀ s x sz, s.loadOK ε → (A s (.insert x sz)).loadOK ε →
        State.overhead s (A s (.insert x sz)) x ≤ C / ε := by
  sorry

/-- PAPER (Jin STOC'26 Thm 1.3): every online allocator (randomized, oblivious
adversary) suffers expected overhead `Ω(log 1/ε)` on some sequence.  We record
the deterministic shadow of the statement. -/
theorem lower_bound_log_inv_eps : ∃ c : ℝ, 0 < c ∧ ∀ (M : Nat) (ε : ℚ), 0 < ε → ε ≤ 1/2 →
    ∀ A : Allocator M, Sound A →
      ∃ (s : State M) (x : ObjId) (sz : Nat), s.loadOK ε ∧
        c * Real.logb 2 (1 / (ε : ℝ)) ≤ (State.overhead s (A s (.insert x sz)) x : ℝ) := by
  sorry

/-! ### The Linux variant: unmovable objects and pageblock purity -/

/-- Objects carry a mobility flag; unmovable objects may never change position
(compaction cannot touch them). -/
structure MobState (M : Nat) extends State M where
  movable : ObjId → Bool

/-- A legal transition never moves an unmovable live object. -/
def MobStep {M : Nat} (s s' : MobState M) : Prop :=
  ∀ x ∈ s.live, x ∈ s'.live → s.movable x = false → s'.pos x = s.pos x

/-- Pageblocks of `B` cells; block `b` is *pure* if it holds no unmovable
object (the analogue of `Zone.thpCapable`). -/
def blockPure {M : Nat} (B : Nat) (s : MobState M) (b : Nat) : Prop :=
  ∀ x ∈ s.live, s.movable x = false →
    (s.pos x + s.size x ≤ b * B ∨ (b + 1) * B ≤ s.pos x)

open scoped Classical in
/-- Number of impure blocks among `nb` blocks: the objective the Linux problem
minimises, replacing FKSW's footprint. -/
noncomputable def nrImpure {M : Nat} (B nb : Nat) (s : MobState M) : Nat :=
  ((Finset.range nb).filter (fun b => ¬ blockPure B s b)).card

/-- **The reallocation cost of unmovable content is infinite, so the only
lever is placement.** A trivial but central consequence: once an unmovable
object is placed in block `b`, `b` stays impure for as long as the object
lives, whatever the allocator does. -/
theorem impure_persists {M : Nat} (B : Nat) (s s' : MobState M) (h : MobStep s s')
    (x : ObjId) (hx : x ∈ s.live) (hx' : x ∈ s'.live) (hum : s.movable x = false)
    (hum' : s'.movable x = false)
    (hsz : s'.size x = s.size x) (b : Nat)
    (hin : ¬ (s.pos x + s.size x ≤ b * B ∨ (b + 1) * B ≤ s.pos x)) :
    ¬ blockPure B s' b := by
  intro hp
  have := hp x hx' hum'
  rw [h x hx hx' hum, hsz] at this
  exact hin this

/-- Lower bound on impure blocks: with `U` unmovable cells live, at least
`⌈U / B⌉` blocks are impure — attained exactly by perfect packing.  This is the
yardstick for "effectiveness" of any unmovable-page placement policy. -/
def packingBound (B U : Nat) : Nat := (U + B - 1) / B

end Realloc

/-! ## P8 — File-system aging: the dynamic layout score -/
namespace Aging

/-- A sequence of block requests issued by a scan (e.g. recursive grep). -/
abbrev Request := Nat

/-- *Dynamic layout score* (FAST'17 §3): fraction of requests that are
contiguous with their predecessor. 1 = perfectly sequential. -/
def layoutScore (reqs : List Request) : ℚ :=
  match reqs with
  | [] => 1
  | _ :: tl =>
    let pairs := List.zip reqs tl
    if pairs.length = 0 then 1 else
      ((pairs.filter (fun p => p.2 = p.1 + 1)).length : ℚ) / pairs.length

theorem layoutScore_le_one (reqs : List Request) : layoutScore reqs ≤ 1 := by
  unfold layoutScore
  split
  · exact le_rfl
  · simp only
    split_ifs with h
    · exact le_rfl
    · rw [div_le_one (by exact_mod_cast Nat.pos_of_ne_zero h)]
      exact_mod_cast List.length_filter_le _ _

/-- "Natural transfer size" design rule (FAST'17 §5): once contiguous runs reach
`nts` blocks, further contiguity does not improve read bandwidth, so an
allocator should guarantee runs of ≈`nts` and spend its reallocation budget on
nothing more.  For a page allocator the analogue of `nts` is the huge page
size: contiguity beyond `pageblock_nr_pages` (2M) or a PUD (1G) buys nothing. -/
structure TransferModel where
  nts : Nat
  cost : Nat → ℚ
  flat_beyond_nts : ∀ r, nts ≤ r → cost r = cost nts
  nts_pos : 0 < nts

end Aging

end FarachColton
end MMSpecs
