/-
# Spec 25 — the contract at `L` nested levels

The one-level contract of `Proposal` / `ModelGaps` is about one contiguity unit (the 1 GiB
region, measured) with one kind of slot (the whole pageblock, `findings/11` §5.2).  This file
states it for a *nest* of units — pages inside 64 KiB units inside 2 MiB blocks inside 512 MiB
units, say — and proves that the one-level theorem applies at every level of the nest at once,
so that the bounds compose.

**Model.**  A `Tree` has levels `0, 1, …, L`: level 0 is the pages, every level-`j` unit has
one parent at level `j+1` (`par`), and every level-`(j+1)` unit has exactly `K j` children.  A
state is the content of every page (`free`, `mov`, `nm`) plus one running peak per level.
A unit is *tainted* when some page below it is non-movable; *wholly free* when every page below
it is free; *mixed* when neither (movable content only).  The **view at level `j`** is the
one-level state `MState (cfg T j)` whose bins are the level-`(j+1)` units and whose slots are
their level-`j` children: `live` = tainted children, `mov` = mixed children, so `K − live − mov`
= wholly free children.  At level 0 the view is literally the one-level model (slot = page).

**Steps** (`HStep`) change one page and are stated with the one-level hypotheses at every
level the change is visible at:
* `allocNM`: a non-movable page lands in a free page `ℓ`.  Every clean ancestor of `ℓ` must be
  wholly free (a claim takes a wholly free unit — today's whole-pageblock claim, at every level),
  and at every level `j` where the ancestor is clean the parent must be an admissible bin of the
  level-`j` view (`Adm`: shown by the level's oracle and tainted while a tainted bin with room is
  shown, otherwise clean) and, if clean, allowed by the level's `openFresh` rule.  Above the
  lowest tainted ancestor nothing changes (a stutter).  The step is tagged per level with the
  one-level miss, open-breach and fresh-claim costs.
* `allocMov`: a movable page lands in a free page.  At every level where the ancestor was wholly
  free it turns mixed, and the parent's `mov` rule must allow it — the **up-chain check**; the
  tag is the one-level `movBreach` at each such level.
* `freeMov`: a movable page leaves; frees are always allowed.
* `freeNM`: a non-movable page leaves (the model's relabel event, as in `Refinement`).  At every
  level where the ancestor becomes clean it turns wholly free or mixed; in the mixed case the
  parent sees a movable landing (`live − 1, mov + 1`) and the parent's `mov` rule must allow it;
  the tag is the one-level `movBreach` on that intermediate state.

**Theorems.**  `hstep_hinv`: every `HStep` keeps `Combined.GInv` at every level — each level's
projection of a step is a stutter, one `GStep`, or two (`freeMov; alloc` never occurs because
claims take wholly free units; `freeNM; allocMov` is the mixed relabel).  Hence
(a) `taint_bound_level`: at every level `j`,
    tainted_{j+1} ≤ boot_{j+1} + ⌈peak(tainted_j) / r_j⌉ + misses_j + breaches_j,
(b) `peak_chain` / `taint_bound_chain` / `taint_bound_product`: the peaks nest, so the bounds
    compose; with exact indexes and strict reserves at every level,
    tainted_L ≤ boot_L + ⌈peak_pages / (r_0 · r_1 ⋯ r_{L−1})⌉  (lower boot taint zero), and
    in general every unit of lower-level error costs at most one top-level unit
    (`taint_bound_closed`),
(c) `hstep_level0`: at level 0 every `HStep` is exactly one `GStep` with the same tags, so the
    one-level `Combined.taint_bound_general` is the `L = 1` instance (`level0_is_general`),
(d) `miss_needed`, `breach_needed`: two-level counter-models — a level-2 oracle that hides once,
    and the level-2 escape rule — each exceed the strict bound by exactly the term they pay.
`HStrict` is the per-level reserve rule; under it every breach tag is zero (`hstrict_breaches`).
The hook contract becomes a contract on *paths* (`pathCandidates`, `HAdmissible`,
`candPath_admissible`): the kernel builds, per level, the one-level candidate list, and a program
chooses a page whose parent chain is admissible level by level.
-/
import MMSpecs.Refinement
import MMSpecs.HookPolicy

namespace MMSpecs
namespace Hierarchy

open Patchsets.BinModel Proposal ModelGaps ModelGaps.MovableSide ModelGaps.Combined
open Refinement (pickIf pickIf_admissible pickIf_eq ginv_mono)

/-! ## 1. The nest -/

/-- The nested units.  `n j` units at level `j` (level 0 = pages), parent map `par j`, fan-out
`K j` children per level-`(j+1)` unit, `L` tracked levels (the views `0 … L−1`, i.e. the units of
levels `1 … L` carry a taint and a reserve). -/
structure Tree where
  L : Nat
  n : Nat → Nat
  par : (j : Nat) → Fin (n j) → Fin (n (j+1))
  K : Nat → Nat
  K_pos : ∀ j, 0 < K j
  fiber_card : ∀ j, j < L → ∀ p : Fin (n (j+1)),
    (Finset.univ.filter (fun u : Fin (n j) => par j u = p)).card = K j

inductive Content
  | free | mov | nm
  deriving DecidableEq, Repr

/-- Content of every page, and one running peak per level: `peak j` is the peak number of tainted
level-`j` units (for `j = 0`, of non-movable pages). -/
structure HState (T : Tree) where
  c : Fin (T.n 0) → Content
  peak : Nat → Nat

variable {T : Tree}

/-- The level-`j` ancestor of a page. -/
def anc (T : Tree) : (j : Nat) → Fin (T.n 0) → Fin (T.n j)
  | 0, ℓ => ℓ
  | j+1, ℓ => T.par j (anc T j ℓ)

@[simp] theorem anc_zero (ℓ : Fin (T.n 0)) : anc T 0 ℓ = ℓ := rfl
@[simp] theorem anc_succ (j : Nat) (ℓ : Fin (T.n 0)) : anc T (j+1) ℓ = T.par j (anc T j ℓ) := rfl

/-- The children of a level-`(j+1)` unit. -/
def fiber (T : Tree) (j : Nat) (p : Fin (T.n (j+1))) : Finset (Fin (T.n j)) :=
  Finset.univ.filter (fun u => T.par j u = p)

@[simp] theorem mem_fiber {j : Nat} {p : Fin (T.n (j+1))} {u : Fin (T.n j)} :
    u ∈ fiber T j p ↔ T.par j u = p := by
  simp [fiber]

theorem fiber_card' {j : Nat} (hj : j < T.L) (p : Fin (T.n (j+1))) : (fiber T j p).card = T.K j :=
  T.fiber_card j hj p

theorem anc_mem_fiber (j : Nat) (ℓ : Fin (T.n 0)) : anc T j ℓ ∈ fiber T j (anc T (j+1) ℓ) := by
  simp

namespace HState

variable (s : HState T)

/-- Tainted: some page below holds non-movable content. -/
def tainted (j : Nat) (u : Fin (T.n j)) : Prop := ∃ ℓ, anc T j ℓ = u ∧ s.c ℓ = .nm
/-- Wholly free: every page below is free. -/
def whollyFree (j : Nat) (u : Fin (T.n j)) : Prop := ∀ ℓ, anc T j ℓ = u → s.c ℓ = .free
/-- Mixed: clean, but not wholly free (movable content only). -/
def mixed (j : Nat) (u : Fin (T.n j)) : Prop := ¬ s.tainted j u ∧ ¬ s.whollyFree j u

instance (j : Nat) (u : Fin (T.n j)) : Decidable (s.tainted j u) := by
  unfold tainted; infer_instance
instance (j : Nat) (u : Fin (T.n j)) : Decidable (s.whollyFree j u) := by
  unfold whollyFree; infer_instance
instance (j : Nat) (u : Fin (T.n j)) : Decidable (s.mixed j u) := by
  unfold mixed; infer_instance

/-- Tainted children of a level-`(j+1)` unit. -/
def live (j : Nat) (p : Fin (T.n (j+1))) : Nat := ((fiber T j p).filter (s.tainted j)).card
/-- Mixed children of a level-`(j+1)` unit. -/
def mov (j : Nat) (p : Fin (T.n (j+1))) : Nat := ((fiber T j p).filter (s.mixed j)).card
/-- Number of tainted level-`j` units. -/
def nrT (j : Nat) : Nat := (Finset.univ.filter (s.tainted j)).card

theorem whollyFree_not_tainted {j : Nat} {u : Fin (T.n j)} (h : s.whollyFree j u) :
    ¬ s.tainted j u := by
  rintro ⟨ℓ, hℓ, hc⟩
  have := h ℓ hℓ
  rw [this] at hc
  cases hc

theorem tainted_zero_iff (ℓ : Fin (T.n 0)) : s.tainted 0 ℓ ↔ s.c ℓ = .nm := by
  constructor
  · rintro ⟨ℓ', h, hc⟩; simp at h; subst h; exact hc
  · intro h; exact ⟨ℓ, rfl, h⟩

theorem whollyFree_zero_iff (ℓ : Fin (T.n 0)) : s.whollyFree 0 ℓ ↔ s.c ℓ = .free := by
  constructor
  · intro h; exact h ℓ rfl
  · intro h ℓ' h'; simp at h'; subst h'; exact h

theorem tainted_succ_iff (j : Nat) (p : Fin (T.n (j+1))) :
    s.tainted (j+1) p ↔ ∃ u, T.par j u = p ∧ s.tainted j u := by
  constructor
  · rintro ⟨ℓ, hℓ, hc⟩; exact ⟨anc T j ℓ, hℓ, ℓ, rfl, hc⟩
  · rintro ⟨u, hu, ℓ, hℓ, hc⟩; exact ⟨ℓ, by simp [hℓ, hu], hc⟩

theorem whollyFree_succ_iff (j : Nat) (p : Fin (T.n (j+1))) :
    s.whollyFree (j+1) p ↔ ∀ u, T.par j u = p → s.whollyFree j u := by
  constructor
  · intro h u hu ℓ hℓ; exact h ℓ (by simp [hℓ, hu])
  · intro h ℓ hℓ; exact h (anc T j ℓ) hℓ ℓ rfl

/-- Taint climbs: a tainted child taints its parent. -/
theorem tainted_par {j : Nat} {u : Fin (T.n j)} (h : s.tainted j u) : s.tainted (j+1) (T.par j u) :=
  (s.tainted_succ_iff j _).2 ⟨u, rfl, h⟩

theorem tainted_anc_mono {j : Nat} {ℓ : Fin (T.n 0)} (h : s.tainted j (anc T j ℓ)) :
    s.tainted (j+1) (anc T (j+1) ℓ) := s.tainted_par h

/-- Wholly free descends. -/
theorem whollyFree_anc_mono {j : Nat} {ℓ : Fin (T.n 0)} (h : s.whollyFree (j+1) (anc T (j+1) ℓ)) :
    s.whollyFree j (anc T j ℓ) :=
  (s.whollyFree_succ_iff j _).1 h _ rfl

theorem live_eq_zero_iff (j : Nat) (p : Fin (T.n (j+1))) : s.live j p = 0 ↔ ¬ s.tainted (j+1) p := by
  unfold live
  rw [Finset.card_eq_zero, Finset.filter_eq_empty_iff, tainted_succ_iff]
  constructor
  · rintro h ⟨u, hu, ht⟩; exact h (mem_fiber.2 hu) ht
  · intro h u hu ht; exact h ⟨u, mem_fiber.1 hu, ht⟩

theorem live_pos_iff (j : Nat) (p : Fin (T.n (j+1))) : 0 < s.live j p ↔ s.tainted (j+1) p := by
  rw [Nat.pos_iff_ne_zero, Ne, live_eq_zero_iff, not_not]

theorem live_add_mov_le {j : Nat} (hj : j < T.L) (p : Fin (T.n (j+1))) :
    s.live j p + s.mov j p ≤ T.K j := by
  unfold live mov
  rw [← fiber_card' hj p]
  have hdisj : Disjoint ((fiber T j p).filter (s.tainted j)) ((fiber T j p).filter (s.mixed j)) := by
    rw [Finset.disjoint_filter]
    intro u _ ht hm; exact hm.1 ht
  rw [← Finset.card_union_of_disjoint hdisj]
  exact Finset.card_le_card (Finset.union_subset (Finset.filter_subset _ _) (Finset.filter_subset _ _))

/-- A wholly free child means room: `live + mov < K`. -/
theorem live_add_mov_lt {j : Nat} (hj : j < T.L) {p : Fin (T.n (j+1))} {u : Fin (T.n j)}
    (hu : T.par j u = p) (hwf : s.whollyFree j u) : s.live j p + s.mov j p < T.K j := by
  unfold live mov
  rw [← fiber_card' hj p]
  have hdisj : Disjoint ((fiber T j p).filter (s.tainted j)) ((fiber T j p).filter (s.mixed j)) := by
    rw [Finset.disjoint_filter]
    intro u _ ht hm; exact hm.1 ht
  rw [← Finset.card_union_of_disjoint hdisj]
  apply Finset.card_lt_card
  rw [Finset.ssubset_iff_of_subset
    (Finset.union_subset (Finset.filter_subset _ _) (Finset.filter_subset _ _))]
  refine ⟨u, mem_fiber.2 hu, ?_⟩
  simp only [Finset.mem_union, Finset.mem_filter, not_or, not_and]
  exact ⟨fun _ => s.whollyFree_not_tainted hwf, fun _ hm => hm.2 hwf⟩

theorem live_pos_of_child {j : Nat} {p : Fin (T.n (j+1))} {u : Fin (T.n j)}
    (hu : T.par j u = p) (ht : s.tainted j u) : 0 < s.live j p := by
  unfold live
  apply Finset.card_pos.2
  exact ⟨u, Finset.mem_filter.2 ⟨mem_fiber.2 hu, ht⟩⟩

theorem mov_pos_of_child {j : Nat} {p : Fin (T.n (j+1))} {u : Fin (T.n j)}
    (hu : T.par j u = p) (hm : s.mixed j u) : 0 < s.mov j p := by
  unfold mov
  apply Finset.card_pos.2
  exact ⟨u, Finset.mem_filter.2 ⟨mem_fiber.2 hu, hm⟩⟩

end HState

/-- The one-level configuration at level `j`: bins = level-`(j+1)` units, `K j` slots each. -/
abbrev cfg (T : Tree) (j : Nat) : Config := ⟨T.n (j+1), T.K j, T.K_pos j⟩

/-- **The view at level `j`**: the one-level state whose bins are the level-`(j+1)` units. -/
def view (s : HState T) (j : Nat) : MState (cfg T j) := ⟨s.live j, s.mov j, s.peak j⟩

@[simp] theorem view_live (s : HState T) (j : Nat) : (view s j).live = s.live j := rfl
@[simp] theorem view_mov (s : HState T) (j : Nat) : (view s j).mov = s.mov j := rfl
@[simp] theorem view_peak (s : HState T) (j : Nat) : (view s j).peak = s.peak j := rfl

/-- The view's total is the number of tainted level-`j` units. -/
theorem view_total (s : HState T) (j : Nat) : (view s j).total = s.nrT j := by
  unfold MState.total MState.proj State.total HState.nrT
  simp only [view_live]
  rw [Finset.card_eq_sum_card_fiberwise (f := T.par j) (t := Finset.univ) (fun _ _ => Finset.mem_univ _)]
  apply Finset.sum_congr rfl
  intro p _
  unfold HState.live fiber
  rw [Finset.filter_filter, Finset.filter_filter]
  congr 1
  ext u; simp [and_comm]

/-- The view's tainted count is the number of tainted level-`(j+1)` units. -/
theorem view_nrTainted (s : HState T) (j : Nat) : (view s j).nrTainted = s.nrT (j+1) := by
  have e : (view s j).nrTainted
      = ((Finset.univ : Finset (Fin (T.n (j+1)))).filter (fun p => 0 < s.live j p)).card := rfl
  rw [e]
  unfold HState.nrT
  apply congrArg Finset.card
  ext p
  rw [Finset.mem_filter, Finset.mem_filter]
  simp only [Finset.mem_univ, true_and]
  exact s.live_pos_iff j p

theorem view_le_K (s : HState T) {j : Nat} (hj : j < T.L) (p : Fin (cfg T j).nrSpb) :
    (view s j).live p + (view s j).mov p ≤ (cfg T j).K :=
  s.live_add_mov_le hj p

/-! ## 2. One page changes: what each view sees -/

/-- The state after page `ℓ` takes content `v`; every level's peak is refreshed. -/
def next (s : HState T) (ℓ : Fin (T.n 0)) (v : Content) : HState T :=
  ⟨Function.update s.c ℓ v,
   fun j => max (s.peak j) (HState.nrT (T := T) ⟨Function.update s.c ℓ v, s.peak⟩ j)⟩

@[simp] theorem next_c (s : HState T) (ℓ : Fin (T.n 0)) (v : Content) :
    (next s ℓ v).c = Function.update s.c ℓ v := rfl

theorem next_peak (s : HState T) (ℓ : Fin (T.n 0)) (v : Content) (j : Nat) :
    (next s ℓ v).peak j = max (s.peak j) ((next s ℓ v).nrT j) := rfl

theorem peak_le_next (s : HState T) (ℓ : Fin (T.n 0)) (v : Content) (j : Nat) :
    s.peak j ≤ (next s ℓ v).peak j := le_max_left _ _

/-- Away from the changed page's ancestor, taint is unchanged. -/
theorem tainted_next_ne (s : HState T) (ℓ : Fin (T.n 0)) (v : Content) {j : Nat} {u : Fin (T.n j)}
    (hu : u ≠ anc T j ℓ) : (next s ℓ v).tainted j u ↔ s.tainted j u := by
  unfold HState.tainted
  simp only [next_c]
  constructor <;> rintro ⟨ℓ', h1, h2⟩ <;> refine ⟨ℓ', h1, ?_⟩
  · have hne : ℓ' ≠ ℓ := by rintro rfl; exact hu h1.symm
    rwa [Function.update_of_ne hne] at h2
  · have hne : ℓ' ≠ ℓ := by rintro rfl; exact hu h1.symm
    rwa [Function.update_of_ne hne]

theorem whollyFree_next_ne (s : HState T) (ℓ : Fin (T.n 0)) (v : Content) {j : Nat} {u : Fin (T.n j)}
    (hu : u ≠ anc T j ℓ) : (next s ℓ v).whollyFree j u ↔ s.whollyFree j u := by
  unfold HState.whollyFree
  simp only [next_c]
  constructor <;> intro h ℓ' h1
  · have hne : ℓ' ≠ ℓ := by rintro rfl; exact hu h1.symm
    have := h ℓ' h1; rwa [Function.update_of_ne hne] at this
  · have hne : ℓ' ≠ ℓ := by rintro rfl; exact hu h1.symm
    rw [Function.update_of_ne hne]; exact h ℓ' h1

theorem mixed_next_ne (s : HState T) (ℓ : Fin (T.n 0)) (v : Content) {j : Nat} {u : Fin (T.n j)}
    (hu : u ≠ anc T j ℓ) : (next s ℓ v).mixed j u ↔ s.mixed j u := by
  unfold HState.mixed
  rw [tainted_next_ne s ℓ v hu, whollyFree_next_ne s ℓ v hu]

/-- At the ancestor: taint after the change, in terms of the other pages. -/
theorem tainted_next_anc (s : HState T) (ℓ : Fin (T.n 0)) (v : Content) (j : Nat) :
    (next s ℓ v).tainted j (anc T j ℓ) ↔
      v = .nm ∨ ∃ ℓ', ℓ' ≠ ℓ ∧ anc T j ℓ' = anc T j ℓ ∧ s.c ℓ' = .nm := by
  unfold HState.tainted
  simp only [next_c]
  constructor
  · rintro ⟨ℓ', h1, h2⟩
    by_cases hne : ℓ' = ℓ
    · subst hne; left; simpa using h2
    · right; exact ⟨ℓ', hne, h1, by rwa [Function.update_of_ne hne] at h2⟩
  · rintro (h | ⟨ℓ', hne, h1, h2⟩)
    · exact ⟨ℓ, rfl, by simp [h]⟩
    · exact ⟨ℓ', h1, by rwa [Function.update_of_ne hne]⟩

theorem whollyFree_next_anc (s : HState T) (ℓ : Fin (T.n 0)) (v : Content) (j : Nat) :
    (next s ℓ v).whollyFree j (anc T j ℓ) ↔
      v = .free ∧ ∀ ℓ', ℓ' ≠ ℓ → anc T j ℓ' = anc T j ℓ → s.c ℓ' = .free := by
  unfold HState.whollyFree
  simp only [next_c]
  constructor
  · intro h
    refine ⟨by simpa using h ℓ rfl, fun ℓ' hne h1 => ?_⟩
    have := h ℓ' h1; rwa [Function.update_of_ne hne] at this
  · rintro ⟨hv, h⟩ ℓ' h1
    by_cases hne : ℓ' = ℓ
    · subst hne; simp [hv]
    · rw [Function.update_of_ne hne]; exact h ℓ' hne h1

/-- The same taint witnesses before and after, when the changed page is non-movable neither
before nor after. -/
theorem tainted_next_anc_of_not_nm (s : HState T) (ℓ : Fin (T.n 0)) (v : Content) (j : Nat)
    (hv : v ≠ .nm) (hc : s.c ℓ ≠ .nm) :
    (next s ℓ v).tainted j (anc T j ℓ) ↔ s.tainted j (anc T j ℓ) := by
  rw [tainted_next_anc]
  constructor
  · rintro (h | ⟨ℓ', _, h1, h2⟩)
    · exact absurd h hv
    · exact ⟨ℓ', h1, h2⟩
  · rintro ⟨ℓ', h1, h2⟩
    right
    refine ⟨ℓ', ?_, h1, h2⟩
    rintro rfl; exact hc h2

/-- Counting a filter whose predicate changes at one element only. -/
theorem card_filter_swap {α : Type*} [DecidableEq α] (S : Finset α) (P P' : α → Prop)
    [DecidablePred P] [DecidablePred P'] (u : α) (hu : u ∈ S)
    (h : ∀ v ∈ S, v ≠ u → (P v ↔ P' v)) :
    (S.filter P').card + (if P u then 1 else 0) = (S.filter P).card + (if P' u then 1 else 0) := by
  have hS : S = insert u (S.erase u) := (Finset.insert_erase hu).symm
  have hrest : (S.erase u).filter P = (S.erase u).filter P' := by
    apply Finset.filter_congr
    intro v hv
    exact h v (Finset.mem_of_mem_erase hv) (Finset.ne_of_mem_erase hv)
  have hnot : ∀ Q : α → Prop, [DecidablePred Q] → u ∉ (S.erase u).filter Q := by
    intro Q _ hmem
    exact (Finset.notMem_erase u S) (Finset.mem_of_mem_filter _ hmem)
  rw [hS, Finset.filter_insert, Finset.filter_insert, hrest]
  by_cases hP : P u <;> by_cases hP' : P' u
  · simp [hP, hP', Finset.card_insert_of_notMem (hnot P')]
  · simp [hP, hP', Finset.card_insert_of_notMem (hnot P')]
  · simp [hP, hP', Finset.card_insert_of_notMem (hnot P')]
  · simp [hP, hP']

/-- The bins away from the changed page's parent are unchanged. -/
theorem live_next_ne (s : HState T) (ℓ : Fin (T.n 0)) (v : Content) {j : Nat}
    {p : Fin (T.n (j+1))} (hp : p ≠ anc T (j+1) ℓ) : (next s ℓ v).live j p = s.live j p := by
  unfold HState.live
  congr 1
  apply Finset.filter_congr
  intro u hu
  apply tainted_next_ne
  rintro rfl
  exact hp (mem_fiber.1 hu).symm

theorem mov_next_ne (s : HState T) (ℓ : Fin (T.n 0)) (v : Content) {j : Nat}
    {p : Fin (T.n (j+1))} (hp : p ≠ anc T (j+1) ℓ) : (next s ℓ v).mov j p = s.mov j p := by
  unfold HState.mov
  congr 1
  apply Finset.filter_congr
  intro u hu
  apply mixed_next_ne
  rintro rfl
  exact hp (mem_fiber.1 hu).symm

/-- At the parent: the tainted count moves with the ancestor's taint flag. -/
theorem live_next_anc (s : HState T) (ℓ : Fin (T.n 0)) (v : Content) (j : Nat) :
    (next s ℓ v).live j (anc T (j+1) ℓ) + (if s.tainted j (anc T j ℓ) then 1 else 0)
      = s.live j (anc T (j+1) ℓ) + (if (next s ℓ v).tainted j (anc T j ℓ) then 1 else 0) := by
  unfold HState.live
  apply card_filter_swap (fiber T j (anc T (j+1) ℓ)) (s.tainted j) ((next s ℓ v).tainted j)
    (anc T j ℓ) (anc_mem_fiber j ℓ)
  intro u _ hu
  exact (tainted_next_ne s ℓ v hu).symm

theorem mov_next_anc (s : HState T) (ℓ : Fin (T.n 0)) (v : Content) (j : Nat) :
    (next s ℓ v).mov j (anc T (j+1) ℓ) + (if s.mixed j (anc T j ℓ) then 1 else 0)
      = s.mov j (anc T (j+1) ℓ) + (if (next s ℓ v).mixed j (anc T j ℓ) then 1 else 0) := by
  unfold HState.mov
  apply card_filter_swap (fiber T j (anc T (j+1) ℓ)) (s.mixed j) ((next s ℓ v).mixed j)
    (anc T j ℓ) (anc_mem_fiber j ℓ)
  intro u _ hu
  exact (mixed_next_ne s ℓ v hu).symm

/-! ### Shapes: how a view changes under one page change -/

theorem mstate_ext {c : Config} {a b : MState c} (h1 : a.live = b.live) (h2 : a.mov = b.mov)
    (h3 : a.peak = b.peak) : a = b := by
  obtain ⟨al, am, ap⟩ := a
  obtain ⟨bl, bm, bp⟩ := b
  simp only at h1 h2 h3
  subst h1; subst h2; subst h3; rfl

theorem view_total_eq (t : HState T) (j : Nat) :
    (view t j).total = State.total (cfg := cfg T j) ⟨t.live j, t.peak j⟩ := rfl

section Shapes

variable (s : HState T) (ℓ : Fin (T.n 0)) (v : Content) (j : Nat)

theorem live_next_same (h : (next s ℓ v).tainted j (anc T j ℓ) ↔ s.tainted j (anc T j ℓ)) :
    (next s ℓ v).live j = s.live j := by
  funext p
  by_cases hp : p = anc T (j+1) ℓ
  · subst hp
    have := live_next_anc s ℓ v j
    by_cases ht : s.tainted j (anc T j ℓ)
    · have ht' := h.2 ht
      simp only [ht, ht', ite_true] at this; omega
    · have ht' : ¬ (next s ℓ v).tainted j (anc T j ℓ) := fun h' => ht (h.1 h')
      simp only [ht, ht', ite_false] at this; omega
  · exact live_next_ne s ℓ v hp

theorem live_next_succ (h1 : ¬ s.tainted j (anc T j ℓ)) (h2 : (next s ℓ v).tainted j (anc T j ℓ)) :
    (next s ℓ v).live j
      = Function.update (s.live j) (anc T (j+1) ℓ) (s.live j (anc T (j+1) ℓ) + 1) := by
  funext p
  by_cases hp : p = anc T (j+1) ℓ
  · subst hp
    rw [Function.update_self]
    have := live_next_anc s ℓ v j
    simp only [h1, h2, ite_true, ite_false] at this; omega
  · rw [Function.update_of_ne hp]; exact live_next_ne s ℓ v hp

theorem live_next_pred (h1 : s.tainted j (anc T j ℓ)) (h2 : ¬ (next s ℓ v).tainted j (anc T j ℓ)) :
    (next s ℓ v).live j
      = Function.update (s.live j) (anc T (j+1) ℓ) (s.live j (anc T (j+1) ℓ) - 1) := by
  funext p
  by_cases hp : p = anc T (j+1) ℓ
  · subst hp
    rw [Function.update_self]
    have := live_next_anc s ℓ v j
    simp only [h1, h2, ite_true, ite_false] at this; omega
  · rw [Function.update_of_ne hp]; exact live_next_ne s ℓ v hp

theorem mov_next_same (h : (next s ℓ v).mixed j (anc T j ℓ) ↔ s.mixed j (anc T j ℓ)) :
    (next s ℓ v).mov j = s.mov j := by
  funext p
  by_cases hp : p = anc T (j+1) ℓ
  · subst hp
    have := mov_next_anc s ℓ v j
    by_cases hm : s.mixed j (anc T j ℓ)
    · have hm' := h.2 hm
      simp only [hm, hm', ite_true] at this; omega
    · have hm' : ¬ (next s ℓ v).mixed j (anc T j ℓ) := fun h' => hm (h.1 h')
      simp only [hm, hm', ite_false] at this; omega
  · exact mov_next_ne s ℓ v hp

theorem mov_next_succ (h1 : ¬ s.mixed j (anc T j ℓ)) (h2 : (next s ℓ v).mixed j (anc T j ℓ)) :
    (next s ℓ v).mov j
      = Function.update (s.mov j) (anc T (j+1) ℓ) (s.mov j (anc T (j+1) ℓ) + 1) := by
  funext p
  by_cases hp : p = anc T (j+1) ℓ
  · subst hp
    rw [Function.update_self]
    have := mov_next_anc s ℓ v j
    simp only [h1, h2, ite_true, ite_false] at this; omega
  · rw [Function.update_of_ne hp]; exact mov_next_ne s ℓ v hp

theorem mov_next_pred (h1 : s.mixed j (anc T j ℓ)) (h2 : ¬ (next s ℓ v).mixed j (anc T j ℓ)) :
    (next s ℓ v).mov j
      = Function.update (s.mov j) (anc T (j+1) ℓ) (s.mov j (anc T (j+1) ℓ) - 1) := by
  funext p
  by_cases hp : p = anc T (j+1) ℓ
  · subst hp
    rw [Function.update_self]
    have := mov_next_anc s ℓ v j
    simp only [h1, h2, ite_true, ite_false] at this; omega
  · rw [Function.update_of_ne hp]; exact mov_next_ne s ℓ v hp

theorem next_peak_of_le (hle : (view (next s ℓ v) j).total ≤ s.peak j) :
    (next s ℓ v).peak j = s.peak j := by
  rw [next_peak, ← view_total]; exact max_eq_left hle

theorem next_peak_alloc (h : (view (next s ℓ v) j).total = (view s j).total + 1) :
    (next s ℓ v).peak j = max (s.peak j) ((view s j).total + 1) := by
  rw [next_peak, ← view_total, h]

end Shapes

/-- Changing one coordinate of a sum. -/
theorem sum_update_add {n : Nat} (f : Fin n → Nat) (p : Fin n) (v : Nat) :
    (∑ i, Function.update f p v i) + f p = (∑ i, f i) + v := by
  rw [Finset.sum_update_of_mem (Finset.mem_univ p), Finset.sdiff_singleton_eq_erase,
    ← Finset.add_sum_erase Finset.univ f (Finset.mem_univ p)]
  ring

theorem view_total_sum (t : HState T) (j : Nat) : (view t j).total = ∑ i, t.live j i := rfl

theorem total_of_live_eq (t t' : HState T) (j : Nat) (h : t'.live j = t.live j) :
    (view t' j).total = (view t j).total := by
  rw [view_total_sum, view_total_sum, h]

theorem total_of_live_succ (t t' : HState T) (j : Nat) (p : Fin (T.n (j+1)))
    (h : t'.live j = Function.update (t.live j) p (t.live j p + 1)) :
    (view t' j).total = (view t j).total + 1 := by
  rw [view_total_sum, view_total_sum, h]
  have := sum_update_add (t.live j) p (t.live j p + 1)
  omega

theorem total_of_live_pred (t t' : HState T) (j : Nat) (p : Fin (T.n (j+1)))
    (h : t'.live j = Function.update (t.live j) p (t.live j p - 1)) (hpos : 0 < t.live j p) :
    (view t' j).total + 1 = (view t j).total := by
  rw [view_total_sum, view_total_sum, h]
  have := sum_update_add (t.live j) p (t.live j p - 1)
  omega

/-! ## 3. Parameters, one-level admissibility, the hierarchical step -/

/-- Per-level parameters: the reserve `r j` (wholly free children a tainted level-`(j+1)` unit
keeps), the movable-side rules `R j` of the level-`j` view, and the oracle `obs j` the placement
sees at that level (the per-level index, or a sample). -/
structure Params (T : Tree) where
  r : Nat → Nat
  R : (j : Nat) → Rules (cfg T j)
  obs : (j : Nat) → MOracle (cfg T j)

/-- One-point admissibility at one level — the condition `Refinement.pickIf` tests: while the
oracle shows a tainted bin with room, `i` is tainted and shown; otherwise `i` is clean. -/
def Adm {c : Config} (obs : MOracle c) (t : MState c) (i : Fin c.nrSpb) : Prop :=
  (obsTaintedHasSpace obs t → 0 < t.live i ∧ obs t i = true) ∧
  (¬ obsTaintedHasSpace obs t → t.live i = 0)

instance {c : Config} (obs : MOracle c) (t : MState c) (i : Fin c.nrSpb) : Decidable (Adm obs t i) := by
  unfold Adm; infer_instance

/-- The level-`j` view after bin `p` lost one tainted child: the first half of a mixed relabel. -/
def freeNMView (s : HState T) (j : Nat) (p : Fin (T.n (j+1))) : MState (cfg T j) :=
  ⟨Function.update (s.live j) p (s.live j p - 1), s.mov j, s.peak j⟩

/-- **The hierarchical step**, tagged per level with (misses, breaches, fresh claims). -/
inductive HStep (P : Params T) :
    HState T → HState T → (Nat → Nat) → (Nat → Nat) → (Nat → Nat) → Prop
  /-- A non-movable page lands in free page `ℓ`.  Every clean ancestor is wholly free (a claim
  takes a wholly free unit); at every level where the ancestor is clean the parent is admissible
  for the level's oracle and, if clean itself, allowed by the level's `openFresh` rule. -/
  | allocNM (s : HState T) (ℓ : Fin (T.n 0)) :
      s.c ℓ = .free →
      (∀ j, j < T.L → ¬ s.tainted j (anc T j ℓ) →
        s.whollyFree j (anc T j ℓ) ∧ Adm (P.obs j) (view s j) (anc T (j+1) ℓ) ∧
        (s.live j (anc T (j+1) ℓ) = 0 → (P.R j).openFresh (view s j) (anc T (j+1) ℓ))) →
      HStep P s (next s ℓ .nm)
        (fun j => if s.tainted j (anc T j ℓ) then 0 else missCost (P.obs j) (view s j))
        (fun j => if s.tainted j (anc T j ℓ) then 0
                  else openBreach (P.r j) (view s j) (anc T (j+1) ℓ))
        (fun j => if ¬ s.tainted j (anc T j ℓ) ∧ s.live j (anc T (j+1) ℓ) = 0 then 1 else 0)
  /-- A movable page lands in free page `ℓ`: at every level where the ancestor was wholly free
  the parent's `mov` rule must allow the landing (the up-chain check). -/
  | allocMov (s : HState T) (ℓ : Fin (T.n 0)) :
      s.c ℓ = .free →
      (∀ j, j < T.L → s.whollyFree j (anc T j ℓ) → (P.R j).mov (view s j) (anc T (j+1) ℓ)) →
      HStep P s (next s ℓ .mov) (fun _ => 0)
        (fun j => if s.whollyFree j (anc T j ℓ) then movBreach (P.r j) (view s j) (anc T (j+1) ℓ)
                  else 0)
        (fun _ => 0)
  /-- A movable page leaves. -/
  | freeMov (s : HState T) (ℓ : Fin (T.n 0)) :
      s.c ℓ = .mov →
      HStep P s (next s ℓ .free) (fun _ => 0) (fun _ => 0) (fun _ => 0)
  /-- A non-movable page leaves (the relabel event).  At every level where the ancestor becomes
  clean but not wholly free, the parent sees a movable landing and its `mov` rule must allow it. -/
  | freeNM (s : HState T) (ℓ : Fin (T.n 0)) :
      s.c ℓ = .nm →
      (∀ j, j < T.L → (next s ℓ .free).mixed j (anc T j ℓ) →
        (P.R j).mov (freeNMView s j (anc T (j+1) ℓ)) (anc T (j+1) ℓ)) →
      HStep P s (next s ℓ .free) (fun _ => 0)
        (fun j => if (next s ℓ .free).mixed j (anc T j ℓ)
                  then movBreach (P.r j) (freeNMView s j (anc T (j+1) ℓ)) (anc T (j+1) ℓ) else 0)
        (fun _ => 0)

theorem hstep_peak_eq {P : Params T} {s s' : HState T} {k l g : Nat → Nat}
    (h : HStep P s s' k l g) (j : Nat) : s'.peak j = max (s.peak j) (s'.nrT j) := by
  cases h <;> rfl

theorem hstep_peak_mono {P : Params T} {s s' : HState T} {k l g : Nat → Nat}
    (h : HStep P s s' k l g) (j : Nat) : s.peak j ≤ s'.peak j := by
  rw [hstep_peak_eq h j]; exact le_max_left _ _

/-! ## 4. Every level keeps the one-level invariant -/

/-- The hierarchical invariant: `Combined.GInv` at every tracked level. -/
def HInv (P : Params T) (boot m β : Nat → Nat) (s : HState T) : Prop :=
  ∀ j, j < T.L → GInv (P.r j) (boot j) (m j) (β j) (view s j)

theorem ginv_stutter {c : Config} {r b m β : Nat} {t t' : MState c} (h : t' = t)
    (hi : GInv r b m β t) : GInv r b (m + 0) (β + 0) t' := by
  subst h; simpa using hi

theorem ginv_allocNM (P : Params T) {s : HState T} {ℓ : Fin (T.n 0)} (_hc : s.c ℓ = .free)
    {j : Nat} (hj : j < T.L) {b m β : Nat}
    (hyp : ¬ s.tainted j (anc T j ℓ) →
      s.whollyFree j (anc T j ℓ) ∧ Adm (P.obs j) (view s j) (anc T (j+1) ℓ) ∧
      (s.live j (anc T (j+1) ℓ) = 0 → (P.R j).openFresh (view s j) (anc T (j+1) ℓ)))
    (hi : GInv (P.r j) b m β (view s j)) :
    GInv (P.r j) b (m + (if s.tainted j (anc T j ℓ) then 0 else missCost (P.obs j) (view s j)))
      (β + (if s.tainted j (anc T j ℓ) then 0
            else openBreach (P.r j) (view s j) (anc T (j+1) ℓ)))
      (view (next s ℓ .nm) j) := by
  have hT' : (next s ℓ .nm).tainted j (anc T j ℓ) := (tainted_next_anc s ℓ .nm j).2 (Or.inl rfl)
  have hM' : ¬ (next s ℓ .nm).mixed j (anc T j ℓ) := fun h => h.1 hT'
  by_cases hT : s.tainted j (anc T j ℓ)
  · have hM : ¬ s.mixed j (anc T j ℓ) := fun h => h.1 hT
    have hl := live_next_same s ℓ .nm j (by simp [hT, hT'])
    have hm := mov_next_same s ℓ .nm j (by simp [hM, hM'])
    have htot := total_of_live_eq s (next s ℓ .nm) j hl
    have hpk := next_peak_of_le s ℓ .nm j (htot ▸ hi.1.total_le_peak)
    simp only [hT, ↓reduceIte]
    exact ginv_stutter (mstate_ext hl hm hpk : view (next s ℓ .nm) j = view s j) hi
  · obtain ⟨hwf, hadm, hopen⟩ := hyp hT
    have hM : ¬ s.mixed j (anc T j ℓ) := fun h => h.2 hwf
    have hl := live_next_succ s ℓ .nm j hT hT'
    have hm := mov_next_same s ℓ .nm j (by simp [hM, hM'])
    have htot := total_of_live_succ s (next s ℓ .nm) j _ hl
    have hpk := next_peak_alloc s ℓ .nm j htot
    have heq : view (next s ℓ .nm) j =
        ⟨Function.update (view s j).live (anc T (j+1) ℓ) ((view s j).live (anc T (j+1) ℓ) + 1),
         (view s j).mov, max (view s j).peak ((view s j).total + 1)⟩ := mstate_ext hl hm hpk
    have hlt : (view s j).live (anc T (j+1) ℓ) + (view s j).mov (anc T (j+1) ℓ) < (cfg T j).K :=
      s.live_add_mov_lt hj rfl hwf
    have hpi : pickIf (P.obs j) (anc T (j+1) ℓ) (view s j) = some (anc T (j+1) ℓ) := pickIf_eq hadm
    have hstep := GStep.alloc (F := freeAlways) (R := P.R j) (obs := P.obs j)
      (π := pickIf (P.obs j) (anc T (j+1) ℓ)) (r := P.r j) (view s j) (anc T (j+1) ℓ) hpi hlt hopen
    have := ginv_step (pickIf_admissible _ _) hi hstep
    simp only [hT, ↓reduceIte]
    rw [heq]
    exact this

theorem ginv_allocMov (P : Params T) {s : HState T} {ℓ : Fin (T.n 0)} (hc : s.c ℓ = .free)
    {j : Nat} (hj : j < T.L) {b m β : Nat}
    (hyp : s.whollyFree j (anc T j ℓ) → (P.R j).mov (view s j) (anc T (j+1) ℓ))
    (hi : GInv (P.r j) b m β (view s j)) :
    GInv (P.r j) b (m + 0)
      (β + (if s.whollyFree j (anc T j ℓ) then movBreach (P.r j) (view s j) (anc T (j+1) ℓ) else 0))
      (view (next s ℓ .mov) j) := by
  have hTeq : (next s ℓ .mov).tainted j (anc T j ℓ) ↔ s.tainted j (anc T j ℓ) :=
    tainted_next_anc_of_not_nm s ℓ .mov j (by decide) (by rw [hc]; decide)
  have hnwf' : ¬ (next s ℓ .mov).whollyFree j (anc T j ℓ) := fun h => by
    have := ((whollyFree_next_anc s ℓ .mov j).1 h).1
    cases this
  have hl := live_next_same s ℓ .mov j hTeq
  have htot := total_of_live_eq s _ j hl
  have hpk := next_peak_of_le s ℓ .mov j (htot ▸ hi.1.total_le_peak)
  by_cases hwf : s.whollyFree j (anc T j ℓ)
  · have hM : ¬ s.mixed j (anc T j ℓ) := fun h => h.2 hwf
    have hM' : (next s ℓ .mov).mixed j (anc T j ℓ) :=
      ⟨fun h => s.whollyFree_not_tainted hwf (hTeq.1 h), hnwf'⟩
    have hm := mov_next_succ s ℓ .mov j hM hM'
    have heq : view (next s ℓ .mov) j =
        ⟨(view s j).live,
         Function.update (view s j).mov (anc T (j+1) ℓ) ((view s j).mov (anc T (j+1) ℓ) + 1),
         (view s j).peak⟩ := mstate_ext hl hm hpk
    have hlt := s.live_add_mov_lt hj rfl hwf
    have hstep := GStep.allocMov (F := freeAlways) (R := P.R j) (obs := P.obs j)
      (π := pickIf (P.obs j) (anc T (j+1) ℓ)) (r := P.r j) (view s j) (anc T (j+1) ℓ) (hyp hwf) hlt
    have := ginv_step (pickIf_admissible _ _) hi hstep
    simp only [hwf, ↓reduceIte]
    rw [heq]
    exact this
  · have hMeq : (next s ℓ .mov).mixed j (anc T j ℓ) ↔ s.mixed j (anc T j ℓ) := by
      unfold HState.mixed; rw [hTeq]; simp [hnwf', hwf]
    have hm := mov_next_same s ℓ .mov j hMeq
    simp only [hwf, ↓reduceIte]
    exact ginv_stutter (mstate_ext hl hm hpk : view (next s ℓ .mov) j = view s j) hi

theorem ginv_freeMov (P : Params T) {s : HState T} {ℓ : Fin (T.n 0)} (hc : s.c ℓ = .mov)
    {j : Nat} {b m β : Nat} (hi : GInv (P.r j) b m β (view s j)) :
    GInv (P.r j) b (m + 0) (β + 0) (view (next s ℓ .free) j) := by
  have hTeq : (next s ℓ .free).tainted j (anc T j ℓ) ↔ s.tainted j (anc T j ℓ) :=
    tainted_next_anc_of_not_nm s ℓ .free j (by decide) (by rw [hc]; decide)
  have hnwf : ¬ s.whollyFree j (anc T j ℓ) := fun h => by
    have := h ℓ rfl; rw [hc] at this; cases this
  have hl := live_next_same s ℓ .free j hTeq
  have htot := total_of_live_eq s _ j hl
  have hpk := next_peak_of_le s ℓ .free j (htot ▸ hi.1.total_le_peak)
  by_cases hwf' : (next s ℓ .free).whollyFree j (anc T j ℓ)
  · have hM' : ¬ (next s ℓ .free).mixed j (anc T j ℓ) := fun h => h.2 hwf'
    have hM : s.mixed j (anc T j ℓ) :=
      ⟨fun h => (next s ℓ .free).whollyFree_not_tainted hwf' (hTeq.2 h), hnwf⟩
    have hm := mov_next_pred s ℓ .free j hM hM'
    have heq : view (next s ℓ .free) j =
        ⟨(view s j).live,
         Function.update (view s j).mov (anc T (j+1) ℓ) ((view s j).mov (anc T (j+1) ℓ) - 1),
         (view s j).peak⟩ := mstate_ext hl hm hpk
    have hpos : 0 < (view s j).mov (anc T (j+1) ℓ) := s.mov_pos_of_child rfl hM
    have hstep := GStep.freeMov (F := freeAlways) (R := P.R j) (obs := P.obs j)
      (π := pickIf (P.obs j) (anc T (j+1) ℓ)) (r := P.r j) (view s j) (anc T (j+1) ℓ) hpos
    have := ginv_step (pickIf_admissible _ _) hi hstep
    rw [heq]
    exact this
  · have hMeq : (next s ℓ .free).mixed j (anc T j ℓ) ↔ s.mixed j (anc T j ℓ) := by
      unfold HState.mixed; rw [hTeq]; simp [hwf', hnwf]
    have hm := mov_next_same s ℓ .free j hMeq
    exact ginv_stutter (mstate_ext hl hm hpk : view (next s ℓ .free) j = view s j) hi

theorem ginv_freeNM (P : Params T) {s : HState T} {ℓ : Fin (T.n 0)} (hc : s.c ℓ = .nm)
    {j : Nat} (hj : j < T.L) {b m β : Nat}
    (hyp : (next s ℓ .free).mixed j (anc T j ℓ) →
      (P.R j).mov (freeNMView s j (anc T (j+1) ℓ)) (anc T (j+1) ℓ))
    (hi : GInv (P.r j) b m β (view s j)) :
    GInv (P.r j) b (m + 0)
      (β + (if (next s ℓ .free).mixed j (anc T j ℓ)
            then movBreach (P.r j) (freeNMView s j (anc T (j+1) ℓ)) (anc T (j+1) ℓ) else 0))
      (view (next s ℓ .free) j) := by
  have hT : s.tainted j (anc T j ℓ) := ⟨ℓ, rfl, hc⟩
  have hM : ¬ s.mixed j (anc T j ℓ) := fun h => h.1 hT
  by_cases hT' : (next s ℓ .free).tainted j (anc T j ℓ)
  · have hM' : ¬ (next s ℓ .free).mixed j (anc T j ℓ) := fun h => h.1 hT'
    have hl := live_next_same s ℓ .free j (by simp [hT, hT'])
    have hm := mov_next_same s ℓ .free j (by simp [hM, hM'])
    have htot := total_of_live_eq s _ j hl
    have hpk := next_peak_of_le s ℓ .free j (htot ▸ hi.1.total_le_peak)
    simp only [hM', ↓reduceIte]
    exact ginv_stutter (mstate_ext hl hm hpk : view (next s ℓ .free) j = view s j) hi
  · have hl := live_next_pred s ℓ .free j hT hT'
    have hpos : 0 < (view s j).live (anc T (j+1) ℓ) := s.live_pos_of_child rfl hT
    have htot := total_of_live_pred s _ j _ hl hpos
    have hpk := next_peak_of_le s ℓ .free j (by
      have h1 := hi.1.total_le_peak
      have h2 : (view s j).peak = s.peak j := rfl
      omega)
    have hstep1 := GStep.freeNM (F := freeAlways) (R := P.R j) (obs := P.obs j)
      (π := pickIf (P.obs j) (anc T (j+1) ℓ)) (r := P.r j) (view s j) (anc T (j+1) ℓ) hpos trivial
    have hi1 := ginv_step (pickIf_admissible _ _) hi hstep1
    by_cases hM' : (next s ℓ .free).mixed j (anc T j ℓ)
    · have hm := mov_next_succ s ℓ .free j hM hM'
      have heq : view (next s ℓ .free) j =
          ⟨(freeNMView s j (anc T (j+1) ℓ)).live,
           Function.update (freeNMView s j (anc T (j+1) ℓ)).mov (anc T (j+1) ℓ)
             ((freeNMView s j (anc T (j+1) ℓ)).mov (anc T (j+1) ℓ) + 1),
           (freeNMView s j (anc T (j+1) ℓ)).peak⟩ := mstate_ext hl hm hpk
      have hlt : (freeNMView s j (anc T (j+1) ℓ)).live (anc T (j+1) ℓ)
          + (freeNMView s j (anc T (j+1) ℓ)).mov (anc T (j+1) ℓ) < (cfg T j).K := by
        have h1 : s.live j (anc T (j+1) ℓ) + s.mov j (anc T (j+1) ℓ) ≤ T.K j :=
          s.live_add_mov_le hj (anc T (j+1) ℓ)
        have h2 : 0 < s.live j (anc T (j+1) ℓ) := hpos
        show Function.update (s.live j) (anc T (j+1) ℓ) (s.live j (anc T (j+1) ℓ) - 1) (anc T (j+1) ℓ)
          + s.mov j (anc T (j+1) ℓ) < T.K j
        rw [Function.update_self]
        omega
      have hstep2 := GStep.allocMov (F := freeAlways) (R := P.R j) (obs := P.obs j)
        (π := pickIf (P.obs j) (anc T (j+1) ℓ)) (r := P.r j) (freeNMView s j (anc T (j+1) ℓ))
        (anc T (j+1) ℓ) (hyp hM') hlt
      have hi2 := ginv_step (pickIf_admissible _ _) hi1 hstep2
      simp only [hM', ↓reduceIte]
      rw [heq]
      exact hi2
    · have hm := mov_next_same s ℓ .free j (by simp [hM, hM'])
      have heq : view (next s ℓ .free) j = freeNMView s j (anc T (j+1) ℓ) := mstate_ext hl hm hpk
      simp only [hM', ↓reduceIte]
      rw [heq]
      exact hi1

/-- **Every step keeps the invariant at every level.** -/
theorem hstep_hinv (P : Params T) {boot m β k l g : Nat → Nat} {s s' : HState T}
    (hi : HInv P boot m β s) (h : HStep P s s' k l g) :
    HInv P boot (fun j => m j + k j) (fun j => β j + l j) s' := by
  intro j hj
  have hij := hi j hj
  cases h with
  | allocNM ℓ hc hyp => exact ginv_allocNM P hc hj (hyp j hj) hij
  | allocMov ℓ hc hyp => exact ginv_allocMov P hc hj (hyp j hj) hij
  | freeMov ℓ hc => exact ginv_freeMov P hc hij
  | freeNM ℓ hc hyp => exact ginv_freeNM P hc hj (hyp j hj) hij

/-- Traces, with the per-level tags summed pointwise. -/
inductive HTrace (P : Params T) :
    HState T → HState T → (Nat → Nat) → (Nat → Nat) → (Nat → Nat) → Prop
  | refl (s : HState T) : HTrace P s s (fun _ => 0) (fun _ => 0) (fun _ => 0)
  | tail {s s' s'' : HState T} {m β f k l g : Nat → Nat} :
      HTrace P s s' m β f → HStep P s' s'' k l g →
      HTrace P s s'' (fun j => m j + k j) (fun j => β j + l j) (fun j => f j + g j)

theorem htrace_hinv (P : Params T) {boot : Nat → Nat} {s₀ s : HState T} {m β f : Nat → Nat}
    (h0 : HInv P boot (fun _ => 0) (fun _ => 0) s₀) (ht : HTrace P s₀ s m β f) :
    HInv P boot m β s := by
  induction ht with
  | refl => exact h0
  | tail _ hstep ih => exact hstep_hinv P ih hstep

theorem htrace_peak_mono (P : Params T) {s₀ s : HState T} {m β f : Nat → Nat}
    (ht : HTrace P s₀ s m β f) (j : Nat) : s₀.peak j ≤ s.peak j := by
  induction ht with
  | refl => exact le_rfl
  | tail _ hstep ih => exact le_trans ih (hstep_peak_mono hstep j)

/-- An admissible start state: at every level the peak covers the current count and every
tainted unit is within its reserve (the boot state, with its boot taint). -/
structure Start (P : Params T) (s₀ : HState T) : Prop where
  peak_ge : ∀ j, j < T.L → s₀.nrT j ≤ s₀.peak j
  reserve : ∀ j, j < T.L → ∀ p, 0 < s₀.live j p → s₀.mov j p + P.r j ≤ T.K j

/-- Boot taint at each level: the tainted level-`(j+1)` units of the start state. -/
def boot (s₀ : HState T) : Nat → Nat := fun j => s₀.nrT (j+1)

theorem start_hinv (P : Params T) {s₀ : HState T} (h : Start P s₀) :
    HInv P (boot s₀) (fun _ => 0) (fun _ => 0) s₀ := by
  intro j hj
  refine ⟨⟨fun p => s₀.live_add_mov_le hj p, ?_⟩, ?_, Or.inl ?_⟩
  · rw [view_total]; exact h.peak_ge j hj
  · have hb : breached (P.r j) (view s₀ j) = ∅ := by
      ext p
      simp only [breached, Finset.mem_filter, Finset.mem_univ, true_and, Finset.notMem_empty,
        iff_false, not_and, not_lt]
      intro hp; exact h.reserve j hj p hp
    rw [hb]; simp
  · rw [view_nrTainted]; exact le_rfl

/-! ## 5. The bounds -/

/-- **(a) The per-level bound.**  At every level `j`, from an admissible start, along any trace:
tainted level-`(j+1)` units ≤ boot + ⌈peak of tainted level-`j` units / r_j⌉ + misses_j + breaches_j
— `Combined.taint_bound_general` read at level `j`. -/
theorem taint_bound_level (P : Params T) (hr : ∀ j, 0 < P.r j) {s₀ s : HState T}
    {m β f : Nat → Nat} (h0 : Start P s₀) (ht : HTrace P s₀ s m β f) {j : Nat} (hj : j < T.L) :
    s.nrT (j+1) ≤ s₀.nrT (j+1) + (s.peak j + P.r j - 1) / P.r j + m j + β j := by
  obtain ⟨_, _, hc⟩ := htrace_hinv P (start_hinv P h0) ht j hj
  have := le_add_ceil (hr j) hc
  rw [view_nrTainted] at this
  simp only [view_peak, boot] at this
  omega

theorem ceil_div_mono {a b r : Nat} (h : a ≤ b) : (a + r - 1) / r ≤ (b + r - 1) / r :=
  Nat.div_le_div_right (by omega)

/-- The peak at level `j+1` is bounded by any bound `B` on the level-`(j+1)` count that is
monotone along the trace. -/
theorem peak_part (P : Params T) {s₀ : HState T} {j : Nat} (hpk : s₀.peak (j+1) = s₀.nrT (j+1))
    (B : HState T → (Nat → Nat) → (Nat → Nat) → Nat)
    (hB : ∀ s s' m β k l g, HStep P s s' k l g →
      B s m β ≤ B s' (fun i => m i + k i) (fun i => β i + l i))
    (hA : ∀ s m β f, HTrace P s₀ s m β f → s.nrT (j+1) ≤ B s m β)
    {s : HState T} {m β f : Nat → Nat} (ht : HTrace P s₀ s m β f) : s.peak (j+1) ≤ B s m β := by
  induction ht with
  | refl => rw [hpk]; exact hA _ _ _ _ (HTrace.refl _)
  | tail hpre hstep ih =>
    rw [hstep_peak_eq hstep]
    exact max_le (le_trans ih (hB _ _ _ _ _ _ _ hstep)) (hA _ _ _ _ (HTrace.tail hpre hstep))

/-- **(b) The peaks nest**: the running peak of tainted level-`(j+1)` units is bounded by the
level-`j` bound, so the per-level bounds compose. -/
theorem peak_chain (P : Params T) (hr : ∀ j, 0 < P.r j) {s₀ s : HState T} {m β f : Nat → Nat}
    (h0 : Start P s₀) (hpk : ∀ j, j + 1 < T.L → s₀.peak (j+1) = s₀.nrT (j+1))
    (ht : HTrace P s₀ s m β f) {j : Nat} (hj : j + 1 < T.L) :
    s.peak (j+1) ≤ s₀.nrT (j+1) + (s.peak j + P.r j - 1) / P.r j + m j + β j := by
  refine peak_part P (hpk j hj)
    (fun s m β => s₀.nrT (j+1) + (s.peak j + P.r j - 1) / P.r j + m j + β j) ?_ ?_ ht
  · intro s s' m β k l g h
    have := ceil_div_mono (r := P.r j) (hstep_peak_mono h j)
    simp only
    omega
  · intro s m β f ht
    exact taint_bound_level P hr h0 ht (Nat.lt_of_succ_lt hj)

/-- The composed bound, level by level: `chainBound j` bounds the tainted level-`(j+1)` units,
with the level-`j` bound in place of the level-`j` peak. -/
def chainBound (P : Params T) (s₀ s : HState T) (m β : Nat → Nat) : Nat → Nat
  | 0 => s₀.nrT 1 + (s.peak 0 + P.r 0 - 1) / P.r 0 + m 0 + β 0
  | j+1 => s₀.nrT (j+1+1) + (chainBound P s₀ s m β j + P.r (j+1) - 1) / P.r (j+1)
      + m (j+1) + β (j+1)

theorem chainBound_mono (P : Params T) (s₀ : HState T) {s s' : HState T} {m β k l g : Nat → Nat}
    (h : HStep P s s' k l g) (j : Nat) :
    chainBound P s₀ s m β j ≤ chainBound P s₀ s' (fun i => m i + k i) (fun i => β i + l i) j := by
  induction j with
  | zero =>
    simp only [chainBound]
    have := ceil_div_mono (r := P.r 0) (hstep_peak_mono h 0)
    omega
  | succ j ih =>
    simp only [chainBound]
    have := ceil_div_mono (r := P.r (j+1)) ih
    omega

/-- **(b) The composed bound.**  At every level the tainted count is bounded by the chain of
per-level bounds, with the page peak at the bottom. -/
theorem taint_bound_chain (P : Params T) (hr : ∀ j, 0 < P.r j) {s₀ : HState T}
    (h0 : Start P s₀) (hpk : ∀ j, j + 1 < T.L → s₀.peak (j+1) = s₀.nrT (j+1)) :
    ∀ j, j < T.L → ∀ (s : HState T) (m β f : Nat → Nat), HTrace P s₀ s m β f →
      s.nrT (j+1) ≤ chainBound P s₀ s m β j ∧
      (j + 1 < T.L → s.peak (j+1) ≤ chainBound P s₀ s m β j) := by
  intro j
  induction j with
  | zero =>
    intro hj
    have hA : ∀ (s : HState T) (m β f : Nat → Nat), HTrace P s₀ s m β f →
        s.nrT 1 ≤ chainBound P s₀ s m β 0 :=
      fun s m β f ht => taint_bound_level P hr h0 ht hj
    intro s m β f ht
    refine ⟨hA s m β f ht, fun hj1 => ?_⟩
    exact peak_part P (hpk 0 hj1) (fun s m β => chainBound P s₀ s m β 0)
      (fun s s' m β k l g h => chainBound_mono P s₀ h 0) hA ht
  | succ j ih =>
    intro hj
    have ih' := ih (Nat.lt_of_succ_lt hj)
    have hA : ∀ (s : HState T) (m β f : Nat → Nat), HTrace P s₀ s m β f →
        s.nrT (j+1+1) ≤ chainBound P s₀ s m β (j+1) := by
      intro s m β f ht
      have h1 := taint_bound_level P hr h0 ht hj
      have h2 := (ih' s m β f ht).2 hj
      have h3 := ceil_div_mono (r := P.r (j+1)) h2
      simp only [chainBound]
      omega
    intro s m β f ht
    refine ⟨hA s m β f ht, fun hj1 => ?_⟩
    exact peak_part P (hpk (j+1) hj1) (fun s m β => chainBound P s₀ s m β (j+1))
      (fun s s' m β k l g h => chainBound_mono P s₀ h (j+1)) hA ht

/-- The product of the reserves of levels `0 … j`. -/
def rprod (P : Params T) : Nat → Nat
  | 0 => P.r 0
  | j+1 => rprod P j * P.r (j+1)

theorem rprod_pos (P : Params T) (hr : ∀ j, 0 < P.r j) (j : Nat) : 0 < rprod P j := by
  induction j with
  | zero => exact hr 0
  | succ j ih => exact Nat.mul_pos ih (hr (j+1))

/-- Nested ceilings: ⌈⌈p/a⌉/b⌉ = ⌈p/(ab)⌉. -/
theorem ceil_ceil {p a b : Nat} (ha : 0 < a) (hb : 0 < b) :
    ((p + a - 1) / a + b - 1) / b = (p + a * b - 1) / (a * b) := by
  rw [← Nat.div_div_eq_div_mul]
  congr 1
  have h1 : a ≤ a * b := Nat.le_mul_of_pos_right a hb
  have h2 : p + a * b - 1 = (p + a - 1) + a * (b - 1) := by
    rw [Nat.mul_sub_one]; omega
  rw [h2, Nat.add_mul_div_left _ _ ha]
  exact Nat.add_sub_assoc hb _

/-- ⌈(x + y)/r⌉ ≤ ⌈x/r⌉ + y: every unit of additive error costs at most one unit above. -/
theorem ceil_add_le {x y r : Nat} (hr : 0 < r) : (x + y + r - 1) / r ≤ (x + r - 1) / r + y := by
  have h1 : y ≤ y * r := Nat.le_mul_of_pos_right y hr
  have h2 : (x + r - 1 + y * r) / r = (x + r - 1) / r + y := Nat.add_mul_div_right _ _ hr
  rw [← h2]
  exact Nat.div_le_div_right (by omega)

/-- With no error terms and no boot taint below level `j`, the chain is a single ceiling over
the product of the reserves. -/
theorem chainBound_product (P : Params T) (hr : ∀ j, 0 < P.r j) (s₀ s : HState T)
    {m β : Nat → Nat} (j : Nat) (hm : ∀ i, i ≤ j → m i = 0) (hβ : ∀ i, i ≤ j → β i = 0)
    (hb : ∀ i, i < j → s₀.nrT (i+1) = 0) :
    chainBound P s₀ s m β j = s₀.nrT (j+1) + (s.peak 0 + rprod P j - 1) / rprod P j := by
  induction j with
  | zero => simp [chainBound, rprod, hm 0 le_rfl, hβ 0 le_rfl]
  | succ j ih =>
    have ih' := ih (fun i hi => hm i (Nat.le_succ_of_le hi)) (fun i hi => hβ i (Nat.le_succ_of_le hi))
      (fun i hi => hb i (Nat.lt_succ_of_lt hi))
    simp only [chainBound, rprod, ih', hb j (Nat.lt_succ_self j), hm (j+1) le_rfl, hβ (j+1) le_rfl,
      Nat.zero_add, Nat.add_zero]
    rw [ceil_ceil (rprod_pos P hr j) (hr (j+1))]

/-- **(b) The product form.**  Exact indexes and strict reserves at every level, no boot taint
below level `j`: tainted level-`(j+1)` units ≤ boot + ⌈peak pages / (r_0 ⋯ r_j)⌉. -/
theorem taint_bound_product (P : Params T) (hr : ∀ j, 0 < P.r j) {s₀ s : HState T}
    {m β f : Nat → Nat} (h0 : Start P s₀) (hpk : ∀ j, j + 1 < T.L → s₀.peak (j+1) = s₀.nrT (j+1))
    (ht : HTrace P s₀ s m β f) {j : Nat} (hj : j < T.L)
    (hm : ∀ i, i ≤ j → m i = 0) (hβ : ∀ i, i ≤ j → β i = 0) (hb : ∀ i, i < j → s₀.nrT (i+1) = 0) :
    s.nrT (j+1) ≤ s₀.nrT (j+1) + (s.peak 0 + rprod P j - 1) / rprod P j := by
  have := (taint_bound_chain P hr h0 hpk j hj s m β f ht).1
  rwa [chainBound_product P hr s₀ s j hm hβ hb] at this

/-- The weak closed form: boot taint, misses and breaches at lower levels each cost at most one
unit at level `j+1`. -/
theorem chainBound_le_closed (P : Params T) (hr : ∀ j, 0 < P.r j) (s₀ s : HState T)
    (m β : Nat → Nat) (j : Nat) :
    chainBound P s₀ s m β j ≤ s₀.nrT (j+1) + (s.peak 0 + rprod P j - 1) / rprod P j
      + (∑ i ∈ Finset.range j, (s₀.nrT (i+1) + m i + β i)) + m j + β j := by
  induction j with
  | zero => simp [chainBound, rprod]
  | succ j ih =>
    simp only [chainBound, rprod, Finset.sum_range_succ]
    have h1 := ceil_div_mono (r := P.r (j+1)) ih
    have h2 := ceil_add_le (r := P.r (j+1)) (hr (j+1))
      (x := (s.peak 0 + rprod P j - 1) / rprod P j)
      (y := s₀.nrT (j+1) + (∑ i ∈ Finset.range j, (s₀.nrT (i+1) + m i + β i)) + m j + β j)
    have h3 := ceil_ceil (p := s.peak 0) (rprod_pos P hr j) (hr (j+1))
    have h4 : s₀.nrT (j+1) + (s.peak 0 + rprod P j - 1) / rprod P j
        + (∑ i ∈ Finset.range j, (s₀.nrT (i+1) + m i + β i)) + m j + β j
        = (s.peak 0 + rprod P j - 1) / rprod P j
          + (s₀.nrT (j+1) + (∑ i ∈ Finset.range j, (s₀.nrT (i+1) + m i + β i)) + m j + β j) := by
      omega
    rw [h4] at h1
    omega

/-- **(b′) The closed form with error terms.** -/
theorem taint_bound_closed (P : Params T) (hr : ∀ j, 0 < P.r j) {s₀ s : HState T}
    {m β f : Nat → Nat} (h0 : Start P s₀) (hpk : ∀ j, j + 1 < T.L → s₀.peak (j+1) = s₀.nrT (j+1))
    (ht : HTrace P s₀ s m β f) {j : Nat} (hj : j < T.L) :
    s.nrT (j+1) ≤ s₀.nrT (j+1) + (s.peak 0 + rprod P j - 1) / rprod P j
      + (∑ i ∈ Finset.range j, (s₀.nrT (i+1) + m i + β i)) + m j + β j :=
  le_trans (taint_bound_chain P hr h0 hpk j hj s m β f ht).1 (chainBound_le_closed P hr s₀ s m β j)

/-! ## 6. Strict reserves and exact indexes: both error terms vanish -/

/-- The strict per-level parameters: the one-level reserve rule at every level. -/
abbrev strict (T : Tree) (r : Nat → Nat) (obs : (j : Nat) → MOracle (cfg T j)) : Params T :=
  ⟨r, fun j => Rules.reserve (r j), obs⟩

/-- Below a wholly free unit the up-chain check is vacuous: a movable page landing in a wholly
free level-`k` unit (a level-`k` movable allocation — a 64 KiB mTHP, a 2 MiB THP) is checked only
at the levels above `k`, against the parents of the wholly free chain: "a movable allocation of
level-`k` size may not take a free level-`k` child from a tainted parent below `r_{k+1}`, checked
up the chain"; the pages after the first are stutters at every level above `k`. -/
theorem reserve_mov_of_whollyFree_parent (r : Nat) (s : HState T) {j : Nat} {ℓ : Fin (T.n 0)}
    (h : s.whollyFree (j+1) (anc T (j+1) ℓ)) :
    (Rules.reserve r).mov (view s j) (anc T (j+1) ℓ) :=
  Or.inl ((s.live_eq_zero_iff j _).2 (s.whollyFree_not_tainted h))

/-- Under the strict rules no step breaches at any level (`openBreach_zero`, `movBreach_reserve`
level by level): hierarchical (i)–(ii) of `findings/10` §3b. -/
theorem hstep_strict_breaches {r : Nat → Nat} {obs : (j : Nat) → MOracle (cfg T j)}
    {s s' : HState T} {k l g : Nat → Nat} (h : HStep (strict T r obs) s s' k l g)
    (j : Nat) (hj : j < T.L) : l j = 0 := by
  cases h with
  | allocNM ℓ _ hyp =>
    by_cases hT : s.tainted j (anc T j ℓ)
    · simp [hT]
    · obtain ⟨_, _, hopen⟩ := hyp j hj hT
      simp only [hT, ↓reduceIte]
      exact openBreach_zero (fun hz => hopen hz)
  | allocMov ℓ _ hyp =>
    by_cases hwf : s.whollyFree j (anc T j ℓ)
    · simp only [hwf, ↓reduceIte]; exact movBreach_reserve (hyp j hj hwf)
    · simp [hwf]
  | freeMov ℓ _ => rfl
  | freeNM ℓ _ hyp =>
    by_cases hM : (next s ℓ .free).mixed j (anc T j ℓ)
    · simp only [hM, ↓reduceIte]; exact movBreach_reserve (hyp j hj hM)
    · simp [hM]

theorem htrace_strict_breaches {r : Nat → Nat} {obs : (j : Nat) → MOracle (cfg T j)}
    {s₀ s : HState T} {m β f : Nat → Nat} (ht : HTrace (strict T r obs) s₀ s m β f)
    (j : Nat) (hj : j < T.L) : β j = 0 := by
  induction ht with
  | refl => rfl
  | tail _ hstep ih => show _ + _ = 0; rw [ih, hstep_strict_breaches hstep j hj]

/-- Under an exact index at level `j` no step misses there (`missCost_exact`). -/
theorem hstep_exact_misses {P : Params T} {j : Nat} (hex : MExact (P.obs j))
    {s s' : HState T} {k l g : Nat → Nat} (h : HStep P s s' k l g) : k j = 0 := by
  cases h with
  | allocNM ℓ _ _ =>
    by_cases hT : s.tainted j (anc T j ℓ) <;> simp [hT, missCost_exact hex]
  | allocMov ℓ _ _ => rfl
  | freeMov ℓ _ => rfl
  | freeNM ℓ _ _ => rfl

theorem htrace_exact_misses {P : Params T} {j : Nat} (hex : MExact (P.obs j))
    {s₀ s : HState T} {m β f : Nat → Nat} (ht : HTrace P s₀ s m β f) : m j = 0 := by
  induction ht with
  | refl => rfl
  | tail _ hstep ih => show _ + _ = 0; rw [ih, hstep_exact_misses hex hstep]

/-- **The strict, exact bound at every level**: tainted_{j+1} ≤ boot_{j+1} + ⌈peak_j / r_j⌉. -/
theorem taint_bound_strict_exact {r : Nat → Nat} {obs : (j : Nat) → MOracle (cfg T j)}
    (hr : ∀ j, 0 < r j) (hex : ∀ j, MExact (obs j)) {s₀ s : HState T} {m β f : Nat → Nat}
    (h0 : Start (strict T r obs) s₀) (ht : HTrace (strict T r obs) s₀ s m β f)
    {j : Nat} (hj : j < T.L) :
    s.nrT (j+1) ≤ s₀.nrT (j+1) + (s.peak j + r j - 1) / r j := by
  have := taint_bound_level (strict T r obs) hr h0 ht hj
  rw [htrace_exact_misses (hex j) ht, htrace_strict_breaches ht j hj] at this
  simpa using this

/-- **The strict, exact product bound**: with no boot taint below level `j`,
tainted_{j+1} ≤ boot_{j+1} + ⌈peak_pages / (r_0 ⋯ r_j)⌉. -/
theorem taint_bound_strict_product {r : Nat → Nat} {obs : (j : Nat) → MOracle (cfg T j)}
    (hr : ∀ j, 0 < r j) (hex : ∀ j, MExact (obs j)) {s₀ s : HState T} {m β f : Nat → Nat}
    (h0 : Start (strict T r obs) s₀) (hpk : ∀ j, j + 1 < T.L → s₀.peak (j+1) = s₀.nrT (j+1))
    (ht : HTrace (strict T r obs) s₀ s m β f) {j : Nat} (hj : j < T.L)
    (hb : ∀ i, i < j → s₀.nrT (i+1) = 0) :
    s.nrT (j+1) ≤ s₀.nrT (j+1)
      + (s.peak 0 + rprod (strict T r obs) j - 1) / rprod (strict T r obs) j :=
  taint_bound_product _ hr h0 hpk ht hj (fun i _ => htrace_exact_misses (hex i) ht)
    (fun i hi => htrace_strict_breaches ht i (lt_of_le_of_lt hi hj)) hb

/-! ## 7. Level 0 is the one-level model -/

/-- **(c) At level 0 every hierarchical step is exactly one `GStep` with the same tags.**  The
view at level 0 has pages as slots, so `Combined.taint_bound_general` is the `L = 1` instance of
`taint_bound_level`; the start-state hypothesis is the `Bounded` half of `GInv`. -/
theorem hstep_level0 (P : Params T) (hL : 0 < T.L) {s s' : HState T} {k l g : Nat → Nat}
    (hb : (view s 0).total ≤ s.peak 0) (h : HStep P s s' k l g) :
    ∃ i, GStep freeAlways (P.R 0) (P.obs 0) (pickIf (P.obs 0) i) (P.r 0)
      (view s 0) (view s' 0) (k 0) (l 0) (g 0) := by
  cases h with
  | allocNM ℓ hc hyp =>
    have hT : ¬ s.tainted 0 ℓ := by rw [s.tainted_zero_iff, hc]; decide
    have hT' : (next s ℓ .nm).tainted 0 ℓ := (tainted_next_anc s ℓ .nm 0).2 (Or.inl rfl)
    obtain ⟨hwf, hadm, hopen⟩ := hyp 0 hL hT
    have hM : ¬ s.mixed 0 ℓ := fun h => h.2 hwf
    have hM' : ¬ (next s ℓ .nm).mixed 0 ℓ := fun h => h.1 hT'
    have hl := live_next_succ s ℓ .nm 0 hT hT'
    have hm := mov_next_same s ℓ .nm 0 (by simp [hM, hM'])
    have htot := total_of_live_succ s (next s ℓ .nm) 0 _ hl
    have hpk := next_peak_alloc s ℓ .nm 0 htot
    have heq : view (next s ℓ .nm) 0 =
        ⟨Function.update (view s 0).live (anc T 1 ℓ) ((view s 0).live (anc T 1 ℓ) + 1),
         (view s 0).mov, max (view s 0).peak ((view s 0).total + 1)⟩ := mstate_ext hl hm hpk
    have hlt : (view s 0).live (anc T 1 ℓ) + (view s 0).mov (anc T 1 ℓ) < (cfg T 0).K :=
      s.live_add_mov_lt hL rfl hwf
    have hpi : pickIf (P.obs 0) (anc T 1 ℓ) (view s 0) = some (anc T 1 ℓ) := pickIf_eq hadm
    refine ⟨anc T 1 ℓ, ?_⟩
    simp only [anc_zero, hT, ↓reduceIte, not_false_eq_true, true_and]
    rw [heq]
    exact GStep.alloc (F := freeAlways) (view s 0) (anc T 1 ℓ) hpi hlt hopen
  | allocMov ℓ hc hyp =>
    have hwf : s.whollyFree 0 ℓ := (s.whollyFree_zero_iff ℓ).2 hc
    have hTeq : (next s ℓ .mov).tainted 0 ℓ ↔ s.tainted 0 ℓ :=
      tainted_next_anc_of_not_nm s ℓ .mov 0 (by decide) (by rw [hc]; decide)
    have hnwf' : ¬ (next s ℓ .mov).whollyFree 0 ℓ := fun h => by
      have := ((whollyFree_next_anc s ℓ .mov 0).1 h).1
      cases this
    have hM : ¬ s.mixed 0 ℓ := fun h => h.2 hwf
    have hM' : (next s ℓ .mov).mixed 0 ℓ :=
      ⟨fun h => s.whollyFree_not_tainted hwf (hTeq.1 h), hnwf'⟩
    have hl := live_next_same s ℓ .mov 0 hTeq
    have hm := mov_next_succ s ℓ .mov 0 hM hM'
    have htot := total_of_live_eq s _ 0 hl
    have hpk := next_peak_of_le s ℓ .mov 0 (htot ▸ hb)
    have heq : view (next s ℓ .mov) 0 =
        ⟨(view s 0).live,
         Function.update (view s 0).mov (anc T 1 ℓ) ((view s 0).mov (anc T 1 ℓ) + 1),
         (view s 0).peak⟩ := mstate_ext hl hm hpk
    have hlt := s.live_add_mov_lt hL rfl hwf
    refine ⟨anc T 1 ℓ, ?_⟩
    simp only [anc_zero, hwf, ↓reduceIte]
    rw [heq]
    exact GStep.allocMov (F := freeAlways) (obs := P.obs 0) (π := pickIf (P.obs 0) (anc T 1 ℓ))
      (view s 0) (anc T 1 ℓ) (hyp 0 hL hwf) hlt
  | freeMov ℓ hc =>
    have hTeq : (next s ℓ .free).tainted 0 ℓ ↔ s.tainted 0 ℓ :=
      tainted_next_anc_of_not_nm s ℓ .free 0 (by decide) (by rw [hc]; decide)
    have hnwf : ¬ s.whollyFree 0 ℓ := fun h => by
      have := h ℓ rfl; rw [hc] at this; cases this
    have hwf' : (next s ℓ .free).whollyFree 0 ℓ := ((next s ℓ .free).whollyFree_zero_iff ℓ).2 (by simp)
    have hM' : ¬ (next s ℓ .free).mixed 0 ℓ := fun h => h.2 hwf'
    have hM : s.mixed 0 ℓ :=
      ⟨fun h => (next s ℓ .free).whollyFree_not_tainted hwf' (hTeq.2 h), hnwf⟩
    have hl := live_next_same s ℓ .free 0 hTeq
    have hm := mov_next_pred s ℓ .free 0 hM hM'
    have htot := total_of_live_eq s _ 0 hl
    have hpk := next_peak_of_le s ℓ .free 0 (htot ▸ hb)
    have heq : view (next s ℓ .free) 0 =
        ⟨(view s 0).live,
         Function.update (view s 0).mov (anc T 1 ℓ) ((view s 0).mov (anc T 1 ℓ) - 1),
         (view s 0).peak⟩ := mstate_ext hl hm hpk
    have hpos : 0 < (view s 0).mov (anc T 1 ℓ) := s.mov_pos_of_child rfl hM
    refine ⟨anc T 1 ℓ, ?_⟩
    rw [heq]
    exact GStep.freeMov (F := freeAlways) (R := P.R 0) (obs := P.obs 0)
      (π := pickIf (P.obs 0) (anc T 1 ℓ)) (r := P.r 0) (view s 0) (anc T 1 ℓ) hpos
  | freeNM ℓ hc hyp =>
    have hT : s.tainted 0 ℓ := ⟨ℓ, rfl, hc⟩
    have hwf' : (next s ℓ .free).whollyFree 0 ℓ := ((next s ℓ .free).whollyFree_zero_iff ℓ).2 (by simp)
    have hT' : ¬ (next s ℓ .free).tainted 0 ℓ := (next s ℓ .free).whollyFree_not_tainted hwf'
    have hM : ¬ s.mixed 0 ℓ := fun h => h.1 hT
    have hM' : ¬ (next s ℓ .free).mixed 0 ℓ := fun h => h.2 hwf'
    have hl := live_next_pred s ℓ .free 0 hT hT'
    have hm := mov_next_same s ℓ .free 0 (by simp [hM, hM'])
    have hpos : 0 < (view s 0).live (anc T 1 ℓ) := s.live_pos_of_child rfl hT
    have htot := total_of_live_pred s _ 0 _ hl hpos
    have hpk := next_peak_of_le s ℓ .free 0 (by omega)
    have heq : view (next s ℓ .free) 0 =
        ⟨Function.update (view s 0).live (anc T 1 ℓ) ((view s 0).live (anc T 1 ℓ) - 1),
         (view s 0).mov, (view s 0).peak⟩ := mstate_ext hl hm hpk
    refine ⟨anc T 1 ℓ, ?_⟩
    simp only [anc_zero, hM', ↓reduceIte]
    rw [heq]
    exact GStep.freeNM (F := freeAlways) (R := P.R 0) (obs := P.obs 0)
      (π := pickIf (P.obs 0) (anc T 1 ℓ)) (r := P.r 0) (view s 0) (anc T 1 ℓ) hpos trivial

/-! ## 8. The hook contract on paths -/

/-- A page the kernel may offer for a non-movable allocation: free, every clean ancestor wholly
free, and at every level where the ancestor is clean the parent is admissible for the level's
oracle and, if clean itself, allowed by the level's `openFresh` rule — the side condition of
`HStep.allocNM`, i.e. the one-level candidate contract composed along the parent chain. -/
def PathOK (P : Params T) (s : HState T) (ℓ : Fin (T.n 0)) : Prop :=
  s.c ℓ = .free ∧ ∀ j, j < T.L → ¬ s.tainted j (anc T j ℓ) →
    s.whollyFree j (anc T j ℓ) ∧ Adm (P.obs j) (view s j) (anc T (j+1) ℓ) ∧
    (s.live j (anc T (j+1) ℓ) = 0 → (P.R j).openFresh (view s j) (anc T (j+1) ℓ))

/-- A placement policy for non-movable pages: a page, or refusal. -/
def HPolicy (T : Tree) := HState T → Option (Fin (T.n 0))

/-- **The hierarchical admissibility contract**: every page the policy returns is path-admissible. -/
def HAdmissible (P : Params T) (π : HPolicy T) : Prop := ∀ s ℓ, π s = some ℓ → PathOK P s ℓ

/-- **Every admissible choice is a step of the contract** (the hierarchical `pstep_sub_step`):
the policy only picks *which* admissible path, so every bound above holds along its traces. -/
theorem pathOK_step (P : Params T) {s : HState T} {ℓ : Fin (T.n 0)} (h : PathOK P s ℓ) :
    HStep P s (next s ℓ .nm)
      (fun j => if s.tainted j (anc T j ℓ) then 0 else missCost (P.obs j) (view s j))
      (fun j => if s.tainted j (anc T j ℓ) then 0
                else openBreach (P.r j) (view s j) (anc T (j+1) ℓ))
      (fun j => if ¬ s.tainted j (anc T j ℓ) ∧ s.live j (anc T (j+1) ℓ) = 0 then 1 else 0) :=
  HStep.allocNM s ℓ h.1 h.2

theorem hadmissible_step {P : Params T} {π : HPolicy T} (hπ : HAdmissible P π) {s : HState T}
    {ℓ : Fin (T.n 0)} (h : π s = some ℓ) :
    HStep P s (next s ℓ .nm)
      (fun j => if s.tainted j (anc T j ℓ) then 0 else missCost (P.obs j) (view s j))
      (fun j => if s.tainted j (anc T j ℓ) then 0
                else openBreach (P.r j) (view s j) (anc T (j+1) ℓ))
      (fun j => if ¬ s.tainted j (anc T j ℓ) ∧ s.live j (anc T (j+1) ℓ) = 0 then 1 else 0) :=
  pathOK_step P (hπ s ℓ h)

/-- The hook's return type: a page on the kernel's path list, or refusal
(`HookPolicy.CandPolicy` on paths). -/
def CandPathPolicy (P : Params T) := (s : HState T) → Option {ℓ : Fin (T.n 0) // PathOK P s ℓ}

def CandPathPolicy.toPolicy {P : Params T} (f : CandPathPolicy P) : HPolicy T :=
  fun s => (f s).map Subtype.val

/-- **Every program is admissible**: whatever a `CandPathPolicy` chooses, its policy satisfies
`HAdmissible` — the kernel's per-level lists carry the obligation, not the program. -/
theorem candPath_admissible {P : Params T} (f : CandPathPolicy P) : HAdmissible P f.toPolicy := by
  intro s ℓ h
  simp only [CandPathPolicy.toPolicy, Option.map_eq_some_iff] at h
  obtain ⟨⟨ℓ', hℓ'⟩, _, rfl⟩ := h
  exact hℓ'

/-- Admissibility is closed under pointwise choice: any tie-break between admissible policies
(by NUMA node, by lifetime class, by fullness) is admissible. -/
theorem hadmissible_choice {P : Params T} (π₁ π₂ : HPolicy T) (h₁ : HAdmissible P π₁)
    (h₂ : HAdmissible P π₂) (sel : HState T → Bool) :
    HAdmissible P (fun s => if sel s then π₁ s else π₂ s) := by
  intro s ℓ h
  simp only at h
  split_ifs at h with hs
  · exact h₁ s ℓ h
  · exact h₂ s ℓ h

/-- Refusal is admissible. -/
theorem refuse_hadmissible {P : Params T} : HAdmissible P (fun _ => none) := by
  intro s ℓ h; simp at h

/-- The kernel's one-level candidate list over the movable model with the exact index: tainted
bins with a wholly free child while one exists, otherwise clean bins
(`HookPolicy.candidates` with `mov`). -/
def mcandidates {c : Config} (t : MState c) : Finset (Fin c.nrSpb) :=
  if t.taintedHasSpace then Finset.univ.filter (fun i => 0 < t.live i ∧ t.live i + t.mov i < c.K)
  else Finset.univ.filter (fun i => t.live i = 0)

theorem adm_index_iff {c : Config} (t : MState c) (i : Fin c.nrSpb) :
    Adm (indexOracleM c) t i ↔ i ∈ mcandidates t := by
  have hobs := obsTaintedHasSpace_iff (indexOracleM_exact (cfg := c)) t
  by_cases hsp : t.taintedHasSpace
  · have ho : obsTaintedHasSpace (indexOracleM c) t := hobs.2 hsp
    simp only [Adm, mcandidates, hsp, ho, ↓reduceIte, Finset.mem_filter, Finset.mem_univ,
      true_and, not_true_eq_false, false_implies, and_true, forall_const, indexOracleM,
      decide_eq_true_eq]
  · have ho : ¬ obsTaintedHasSpace (indexOracleM c) t := fun h => hsp (hobs.1 h)
    simp only [Adm, mcandidates, hsp, ho, ↓reduceIte, Finset.mem_filter, Finset.mem_univ,
      true_and, false_implies, not_false_eq_true, forall_const]

/-- **The hook's candidate list is a list of paths**: with the exact index at every level, a page
is path-admissible iff its parent at every level where its ancestor is clean is on that level's
one-level candidate list (and every clean ancestor is wholly free, and the clean parents pass
`openFresh`). -/
theorem pathOK_iff_candidates (P : Params T) (hex : ∀ j, P.obs j = indexOracleM (cfg T j))
    (s : HState T) (ℓ : Fin (T.n 0)) :
    PathOK P s ℓ ↔ s.c ℓ = .free ∧ ∀ j, j < T.L → ¬ s.tainted j (anc T j ℓ) →
      s.whollyFree j (anc T j ℓ) ∧ anc T (j+1) ℓ ∈ mcandidates (view s j) ∧
      (s.live j (anc T (j+1) ℓ) = 0 → (P.R j).openFresh (view s j) (anc T (j+1) ℓ)) := by
  unfold PathOK
  simp only [hex, adm_index_iff]

/-! ## 9. Counter-models: each level's miss term and breach term is needed -/

namespace Two

/-- Eight pages, four level-1 units of two pages, two level-2 units of two children; two
tracked levels (view 0: units, view 1: tops). -/
def nn : Nat → Nat
  | 0 => 8
  | 1 => 4
  | 2 => 2
  | _ => 1

theorem nn_pos : ∀ j, 0 < nn j
  | 0 => by decide
  | 1 => by decide
  | 2 => by decide
  | _+3 => show 0 < 1 from Nat.one_pos

def pp (j : Nat) (u : Fin (nn j)) : Fin (nn (j+1)) := ⟨u.val / 2 % nn (j+1), Nat.mod_lt _ (nn_pos _)⟩

def T2 : Tree where
  L := 2
  n := nn
  par := pp
  K := fun _ => 2
  K_pos := fun _ => by decide
  fiber_card := by decide

/-- Page `i`. -/
def pg (i : Nat) (h : i < 8 := by decide) : Fin (T2.n 0) := ⟨i, h⟩

/-- The empty zone. -/
def s0 : HState T2 := ⟨fun _ => .free, fun _ => 0⟩

/-- Reserves: one free page per tainted unit, two free units (all of them) per tainted top. -/
def rr : Nat → Nat := fun j => if j = 0 then 1 else 2

/-- The exact index at level 0 and, at level 1, an oracle that hides the one tainted top in exactly
the state "top 0 holds one tainted unit and nothing else" — the moment the second unit must be
opened (`Sampled.hideOnce` one level up). -/
def hideObs : (j : Nat) → MOracle (cfg T2 j) := fun j t p =>
  if j = 1 then
    decide (t.live p + t.mov p < 2) &&
      !decide (∀ q, t.live q = (if q.val = 0 then 1 else 0) ∧ t.mov q = 0)
  else indexOracleM (cfg T2 j) t p

/-- Strict reserves, exact index at level 0, the hiding oracle at level 1. -/
abbrev Pm : Params T2 := strict T2 rr hideObs

def m1 : HState T2 := next s0 (pg 0) .nm
def m2 : HState T2 := next m1 (pg 1) .nm
def m3 : HState T2 := next m2 (pg 4) .nm

/-- **(d) The level-2 miss term is needed and tight.**  Two pages fill unit 0 (top 0); the third
must open a unit, the level-1 oracle shows no tainted top with room although top 0 has one, and
the admissible-as-observed policy opens top 1: two tainted tops at a peak of two tainted units
with `r_1 = 2`, where the strict bound allows ⌈2/2⌉ = 1; one miss, and the bound with the miss
term is met with equality. -/
theorem miss_needed :
    ∃ (s : HState T2) (m β f : Nat → Nat), HTrace Pm s0 s m β f ∧ m 1 = 1 ∧ β 1 = 0 ∧
      s.nrT 2 = 2 ∧ s.peak 1 = 2 ∧
      (s.peak 1 + Pm.r 1 - 1) / Pm.r 1 < s.nrT 2 ∧
      s.nrT 2 = s0.nrT 2 + (s.peak 1 + Pm.r 1 - 1) / Pm.r 1 + m 1 + β 1 :=
  ⟨m3, _, _, _,
    HTrace.tail (HTrace.tail (HTrace.tail (HTrace.refl s0)
      (HStep.allocNM s0 (pg 0) (by decide) (by decide)))
      (HStep.allocNM m1 (pg 1) (by decide) (by decide)))
      (HStep.allocNM m2 (pg 4) (by decide) (by decide)),
    by decide, by decide, by decide, by decide, by decide, by decide⟩

/-- The escape rule at every level with exact indexes. -/
abbrev Pb : Params T2 := ⟨rr, fun j => Rules.escape (rr j), fun j => indexOracleM (cfg T2 j)⟩

def b1 : HState T2 := next s0 (pg 4) .mov
def b2 : HState T2 := next b1 (pg 5) .mov
def b3 : HState T2 := next b2 (pg 6) .mov
def b4 : HState T2 := next b3 (pg 7) .mov
def b5 : HState T2 := next b4 (pg 0) .nm
def b6 : HState T2 := next b5 (pg 2) .mov
def b7 : HState T2 := next b6 (pg 1) .nm
def b8 : HState T2 := next b7 (pg 4) .free
def b9 : HState T2 := next b8 (pg 5) .free
def b10 : HState T2 := next b9 (pg 6) .free
def b11 : HState T2 := next b10 (pg 7) .free
def b12 : HState T2 := next b11 (pg 4) .nm

/-- **(d) The level-2 breach term is needed and tight.**  Four movable pages fill top 1; a
non-movable page opens unit 0 in top 0; the escape clause (every clean top is full) lets a movable
page into unit 1, the last free unit of tainted top 0 — one breach at level 1 and none at level 0;
unit 0 fills; the movable pages of top 1 leave; the next non-movable page finds no tainted unit
and no tainted top with room and opens top 1: two tainted tops at a peak of two tainted units
with `r_1 = 2`, no miss, exactly the strict bound plus the breach. -/
theorem breach_needed :
    ∃ (s : HState T2) (m β f : Nat → Nat), HTrace Pb s0 s m β f ∧ m 1 = 0 ∧ β 1 = 1 ∧ β 0 = 0 ∧
      s.nrT 2 = 2 ∧ s.peak 1 = 2 ∧
      (s.peak 1 + Pb.r 1 - 1) / Pb.r 1 < s.nrT 2 ∧
      s.nrT 2 = s0.nrT 2 + (s.peak 1 + Pb.r 1 - 1) / Pb.r 1 + m 1 + β 1 :=
  ⟨b12, _, _, _,
    HTrace.tail (HTrace.tail (HTrace.tail (HTrace.tail (HTrace.tail (HTrace.tail
    (HTrace.tail (HTrace.tail (HTrace.tail (HTrace.tail (HTrace.tail (HTrace.tail
      (HTrace.refl s0)
      (HStep.allocMov s0 (pg 4) (by decide) (by decide)))
      (HStep.allocMov b1 (pg 5) (by decide) (by decide)))
      (HStep.allocMov b2 (pg 6) (by decide) (by decide)))
      (HStep.allocMov b3 (pg 7) (by decide) (by decide)))
      (HStep.allocNM b4 (pg 0) (by decide) (by decide)))
      (HStep.allocMov b5 (pg 2) (by decide) (by decide)))
      (HStep.allocNM b6 (pg 1) (by decide) (by decide)))
      (HStep.freeMov b7 (pg 4) (by decide)))
      (HStep.freeMov b8 (pg 5) (by decide)))
      (HStep.freeMov b9 (pg 6) (by decide)))
      (HStep.freeMov b10 (pg 7) (by decide)))
      (HStep.allocNM b11 (pg 4) (by decide) (by decide)),
    by decide, by decide, by decide, by decide, by decide, by decide, by decide⟩

end Two

end Hierarchy
end MMSpecs
