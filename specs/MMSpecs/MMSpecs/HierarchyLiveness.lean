/-
# Spec 25, follow-ups (b) — liveness of evacuation at every level of the nest

The study's object is a bounded anti-fragmentation mechanism: a contract between the allocator
and the placement policy and the bound tainted ≤ boot + ⌈peak/r⌉ + misses + breaches, proved at
every level of a nest of contiguity units in `Hierarchy`.  `Liveness` (`findings/31`) states the
liveness of evacuation for one level: under the gate's preconditions the movable content of a
tainted region moves out in bounded work.  This file lifts it to the nest (`findings/25` §4.5,
§8): the per-level worker's job is to restore a **wholly free level-`j` child inside a tainted
level-`(j+1)` unit**, and the new question is whether doing so at level `j` can cost a reserve
at another level.

**Form proved: the page-level form** (not only through the per-level view).  An evacuation step
at level `j` is a pair of `HStep`s — `freeMov` of a movable page below the source child `u`,
then `allocMov` into a free page below a target unit `w` of the same level.

* `LevelGate P s j u w` — the per-level gate, the analogue of `Liveness.EvacGate` / `Live`
  (with no pinned pages): `u ≠ w`; the source `u` and the target `w` are clean level-`j` units;
  the target has room for the source's movable content (free pages below `w` ≥ movable pages
  below `u`); and **what the target must satisfy** (`tgt`): if `w` is wholly free, then at every
  tracked level `i ≥ j` the level-`(i+1)` ancestor of `w` is clean or has room for one more
  occupied child above its reserve (`live + mov + 1 + r_i ≤ K_i`).  A *mixed* target (clean,
  already holding content) satisfies `tgt` vacuously (`LevelGate.of_mixed`): nothing above
  level `j` sees the landing at all.
* `ReserveAllowed P` — the rules admit every movable landing the strict reserve rule admits
  (true of `strict`, of the escape rule and of `Rules.none`: `reserveAllowed_strict`,
  `reserveAllowed_escape`, `reserveAllowed_none`).
* `evac_pair` — one evacuation pair: both `HStep`s exist, every miss, breach and fresh tag is
  zero at every tracked level, the gate holds again afterwards, the source has one movable page
  fewer, taint is unchanged at every unit of every level, and for every tainted unit `q` at
  every tracked level the count of occupied (mixed) children did not grow, or `q` is within its
  reserve afterwards.
* `evacuate_level_drains` — **bounded drain**: under the gate there is a run of exactly
  `2 · (movable pages below u)` hierarchical steps (`QRun`: every step's tags zero at every
  tracked level) after which `u` is wholly free; taint is unchanged everywhere; and for every
  tainted unit at every tracked level, `mov` did not grow or the unit is within its reserve —
  so **no tainted ancestor at any level is taken below its reserve** (`breached` only shrinks:
  `evacuate_level_restores`).  The bound is the movable content of the child being drained,
  itself at most the pages below it (`movBelow_card_le`).
* `qrun_hinv` — a quiet run keeps `HInv` with the same miss and breach budgets: no level's
  bound is touched.  `QRun.toHTrace`: a quiet run is an `HTrace` whose tags vanish below `T.L`.
* `evacuate_level_restores` — the composed statement: from `HInv`, with the source's parent
  tainted, the drained state satisfies `HInv` with the same budgets, the level-`j` view has a
  tainted bin with room (`taintedHasSpace` — the level's liveness condition), every level's
  tainted count is unchanged and every level's breached set only shrinks.
* `evacStep_lift` — the connection to the one-level file at level 0: under `Liveness.EvacGate`
  on the level-0 view, the view-level step `Liveness.evacStep` is the level-0 projection of a
  page-level `freeMov`/`allocMov` pair (from `HierarchyFollowups.lift_evacuate`).

Not proved, and stated weaker than the one-level file in one respect: there are no pinned pages
here (`Liveness.Live` carries `p` pinned pages; the hierarchical gate assumes every movable page
below `u` can move — the fairness assumption of `findings/23` §1.6 stays an assumption), and no
`Sweeps` analogue.  The target condition `tgt` is sufficient, not necessary: it asks for room at
*every* level `i ≥ j` above a wholly free target, where the `HStep` asks only at the levels
whose ancestor is wholly free at the moment of the landing; the stronger form is what survives
the source page leaving first.  Nothing is said about which unit the worker should pick or
about the order of levels (`findings/25` §4.5 suggests lowest first).
-/
import MMSpecs.HierarchyFollowups
import MMSpecs.Liveness

namespace MMSpecs
namespace Hierarchy

open Patchsets.BinModel Proposal ModelGaps ModelGaps.MovableSide ModelGaps.Combined

variable {T : Tree}

/-! ## 1. Movable/free changes: what every level sees -/

theorem live_eq_of_tainted_iff {s s' : HState T} (h : ∀ i x, s'.tainted i x ↔ s.tainted i x)
    (i : Nat) (q : Fin (T.n (i+1))) : s'.live i q = s.live i q := by
  unfold HState.live
  congr 1
  exact Finset.filter_congr (fun x _ => h i x)

theorem nrT_eq_of_tainted_iff {s s' : HState T} (h : ∀ i x, s'.tainted i x ↔ s.tainted i x)
    (i : Nat) : s'.nrT i = s.nrT i := by
  unfold HState.nrT
  congr 1
  exact Finset.filter_congr (fun x _ => h i x)

/-- A movable page leaving never adds an occupied child anywhere. -/
theorem mov_freeMov_le (s : HState T) {ℓ : Fin (T.n 0)} (hc : s.c ℓ = .mov) (i : Nat)
    (q : Fin (T.n (i+1))) : (next s ℓ .free).mov i q ≤ s.mov i q := by
  by_cases hq : q = anc T (i+1) ℓ
  · subst hq
    have h := mov_next_anc s ℓ .free i
    have hM : (next s ℓ .free).mixed i (anc T i ℓ) → s.mixed i (anc T i ℓ) := by
      intro hm
      refine ⟨fun ht => hm.1
        ((tainted_next_iff s ℓ .free (by decide) (by rw [hc]; decide) i _).2 ht), ?_⟩
      intro hw
      have := hw ℓ rfl
      rw [hc] at this; cases this
    by_cases h1 : (next s ℓ .free).mixed i (anc T i ℓ)
    · have h2 := hM h1
      simp only [h1, h2, ite_true] at h; omega
    · by_cases h2 : s.mixed i (anc T i ℓ) <;> simp only [h1, h2, ite_true, ite_false] at h <;> omega
  · exact le_of_eq (mov_next_ne s ℓ .free hq)

/-- A movable landing changes `mov` only at the parent of a wholly free ancestor. -/
theorem mov_allocMov_eq (s : HState T) {ℓ : Fin (T.n 0)} (hc : s.c ℓ = .free) (i : Nat)
    (q : Fin (T.n (i+1))) (h : ¬ (q = anc T (i+1) ℓ ∧ s.whollyFree i (anc T i ℓ))) :
    (next s ℓ .mov).mov i q = s.mov i q := by
  by_cases hq : q = anc T (i+1) ℓ
  · subst hq
    have hw : ¬ s.whollyFree i (anc T i ℓ) := fun hw => h ⟨rfl, hw⟩
    have hnw' : ¬ (next s ℓ .mov).whollyFree i (anc T i ℓ) := fun h' => by
      have := ((whollyFree_next_anc s ℓ .mov i).1 h').1
      cases this
    have hMeq : (next s ℓ .mov).mixed i (anc T i ℓ) ↔ s.mixed i (anc T i ℓ) := by
      unfold HState.mixed
      rw [tainted_next_iff s ℓ .mov (by decide) (by rw [hc]; decide)]
      simp [hnw', hw]
    exact congrFun (mov_next_same s ℓ .mov i hMeq) _
  · exact mov_next_ne s ℓ .mov hq

theorem mov_allocMov_le (s : HState T) (ℓ : Fin (T.n 0)) (i : Nat)
    (q : Fin (T.n (i+1))) : (next s ℓ .mov).mov i q ≤ s.mov i q + 1 := by
  by_cases hq : q = anc T (i+1) ℓ
  · subst hq
    have h := mov_next_anc s ℓ .mov i
    by_cases h1 : (next s ℓ .mov).mixed i (anc T i ℓ) <;>
      by_cases h2 : s.mixed i (anc T i ℓ) <;>
      simp only [h1, h2, ite_true, ite_false] at h <;> omega
  · have := mov_next_ne s ℓ .mov hq; omega

/-! ## 2. Pages below a unit, by content -/

/-- The pages below level-`j` unit `u` holding content `a`. -/
def contentBelow (s : HState T) (j : Nat) (u : Fin (T.n j)) (a : Content) : Finset (Fin (T.n 0)) :=
  Finset.univ.filter (fun ℓ => anc T j ℓ = u ∧ s.c ℓ = a)

/-- The movable pages below `u`: the content the level-`j` worker has to move. -/
abbrev movBelow (s : HState T) (j : Nat) (u : Fin (T.n j)) : Finset (Fin (T.n 0)) :=
  contentBelow s j u .mov

/-- The free pages below `u`: the room of a target. -/
abbrev freeBelow (s : HState T) (j : Nat) (u : Fin (T.n j)) : Finset (Fin (T.n 0)) :=
  contentBelow s j u .free

/-- The pages below `u`. -/
def below (T : Tree) (j : Nat) (u : Fin (T.n j)) : Finset (Fin (T.n 0)) :=
  Finset.univ.filter (fun ℓ => anc T j ℓ = u)

theorem mem_contentBelow {s : HState T} {j : Nat} {u : Fin (T.n j)} {a : Content}
    {ℓ : Fin (T.n 0)} : ℓ ∈ contentBelow s j u a ↔ anc T j ℓ = u ∧ s.c ℓ = a := by
  simp [contentBelow]

/-- The work is bounded by the pages below the child. -/
theorem movBelow_card_le (s : HState T) (j : Nat) (u : Fin (T.n j)) :
    (movBelow s j u).card ≤ (below T j u).card := by
  apply Finset.card_le_card
  intro ℓ hℓ
  exact Finset.mem_filter.2 ⟨Finset.mem_univ _, (mem_contentBelow.1 hℓ).1⟩

theorem contentBelow_next_erase (s : HState T) {ℓ : Fin (T.n 0)} {a v : Content}
    (hv : v ≠ a) (j : Nat) (u : Fin (T.n j)) :
    contentBelow (next s ℓ v) j u a = (contentBelow s j u a).erase ℓ := by
  ext x
  simp only [mem_contentBelow, Finset.mem_erase, next_c]
  by_cases hx : x = ℓ
  · subst hx; simp [hv]
  · simp [hx]

theorem contentBelow_next_other (s : HState T) {ℓ : Fin (T.n 0)} (v a : Content) {j : Nat}
    {u : Fin (T.n j)} (hu : anc T j ℓ ≠ u) :
    contentBelow (next s ℓ v) j u a = contentBelow s j u a := by
  ext x
  simp only [mem_contentBelow, next_c]
  by_cases hx : x = ℓ
  · subst hx; simp [hu]
  · simp [Function.update_of_ne hx]

/-- A clean unit with no movable page below it is wholly free. -/
theorem whollyFree_of_clean_of_no_mov (s : HState T) {j : Nat} {u : Fin (T.n j)}
    (hT : ¬ s.tainted j u) (h : (movBelow s j u).card = 0) : s.whollyFree j u := by
  intro ℓ hℓ
  rw [Finset.card_eq_zero] at h
  cases hc : s.c ℓ with
  | free => rfl
  | mov =>
    have : ℓ ∈ movBelow s j u := mem_contentBelow.2 ⟨hℓ, hc⟩
    rw [h] at this
    exact absurd this (Finset.notMem_empty _)
  | nm => exact absurd ⟨ℓ, hℓ, hc⟩ hT

/-! ## 3. The gate -/

/-- The rules admit every movable landing the strict reserve rule admits. -/
def ReserveAllowed (P : Params T) : Prop :=
  ∀ (i : Nat) (t : MState (cfg T i)) (q : Fin (T.n (i+1))),
    (t.live q = 0 ∨ t.live q + t.mov q + 1 + P.r i ≤ T.K i) → (P.R i).mov t q

theorem reserveAllowed_strict (r : Nat → Nat) (obs : (j : Nat) → MOracle (cfg T j)) :
    ReserveAllowed (strict T r obs) := fun _ _ _ h => h

theorem reserveAllowed_escape (r : Nat → Nat) (obs : (j : Nat) → MOracle (cfg T j)) :
    ReserveAllowed (T := T) ⟨r, fun j => Rules.escape (r j), obs⟩ := fun _ _ _ h => by
  rcases h with h | h
  · exact Or.inl h
  · exact Or.inr (Or.inl h)

theorem reserveAllowed_none (r : Nat → Nat) (obs : (j : Nat) → MOracle (cfg T j)) :
    ReserveAllowed (T := T) ⟨r, fun _ => Rules.none, obs⟩ := fun _ _ _ _ => trivial

/-- **The per-level evacuation gate** (the hierarchical `Liveness.EvacGate`): source `u` and
target `w` are distinct clean level-`j` units, the target has room for the source's movable
content, and a wholly free target has, at every tracked level `i ≥ j`, an ancestor at level
`i+1` that is clean or has room for one more occupied child above its reserve. -/
structure LevelGate (P : Params T) (s : HState T) (j : Nat) (u w : Fin (T.n j)) : Prop where
  ne : u ≠ w
  src_clean : ¬ s.tainted j u
  tgt_clean : ¬ s.tainted j w
  room : (movBelow s j u).card ≤ (freeBelow s j w).card
  tgt : s.whollyFree j w → ∀ ℓ', anc T j ℓ' = w → ∀ i, j ≤ i → i < T.L →
    s.live i (anc T (i+1) ℓ') = 0 ∨
      s.live i (anc T (i+1) ℓ') + s.mov i (anc T (i+1) ℓ') + 1 + P.r i ≤ T.K i

/-- A mixed target (clean, already holding content) needs nothing of its ancestors. -/
theorem LevelGate.of_mixed (P : Params T) {s : HState T} {j : Nat} {u w : Fin (T.n j)}
    (ne : u ≠ w) (src_clean : ¬ s.tainted j u) (tgt_mixed : s.mixed j w)
    (room : (movBelow s j u).card ≤ (freeBelow s j w).card) : LevelGate P s j u w :=
  ⟨ne, src_clean, tgt_mixed.1, room, fun hw => absurd hw tgt_mixed.2⟩

/-- Where a movable landing below a clean level-`j` unit is checked: nowhere below level `j`
(the parents there are clean), and at the levels `i ≥ j` only if the unit is wholly free. -/
theorem land_clause (P : Params T) {s : HState T} {ℓ' : Fin (T.n 0)} {j : Nat}
    (hclean : ¬ s.tainted j (anc T j ℓ'))
    (H : s.whollyFree j (anc T j ℓ') → ∀ i, j ≤ i → i < T.L →
      s.live i (anc T (i+1) ℓ') = 0 ∨
        s.live i (anc T (i+1) ℓ') + s.mov i (anc T (i+1) ℓ') + 1 + P.r i ≤ T.K i)
    (i : Nat) (hi : i < T.L) (hw : s.whollyFree i (anc T i ℓ')) :
    s.live i (anc T (i+1) ℓ') = 0 ∨
      s.live i (anc T (i+1) ℓ') + s.mov i (anc T (i+1) ℓ') + 1 + P.r i ≤ T.K i := by
  by_cases hij : i < j
  · left
    rw [s.live_eq_zero_iff]
    exact fun ht => hclean (tainted_anc_le s ℓ' (show i + 1 ≤ j from hij) ht)
  · exact H (whollyFree_anc_le s ℓ' (show j ≤ i by omega) hw) i (by omega) hi

/-- **A quiet landing.**  A movable page into a free page below a clean level-`j` unit that is
mixed, or wholly free with the gate's room above: the `HStep` exists, its breach tag is zero at
every tracked level, and every tainted unit keeps its occupied-children count or is within its
reserve afterwards. -/
theorem allocMov_quiet (P : Params T) (hR : ReserveAllowed P) {s : HState T} {ℓ' : Fin (T.n 0)}
    {j : Nat} (hc : s.c ℓ' = .free) (hclean : ¬ s.tainted j (anc T j ℓ'))
    (H : s.whollyFree j (anc T j ℓ') → ∀ i, j ≤ i → i < T.L →
      s.live i (anc T (i+1) ℓ') = 0 ∨
        s.live i (anc T (i+1) ℓ') + s.mov i (anc T (i+1) ℓ') + 1 + P.r i ≤ T.K i) :
    ∃ l, HStep P s (next s ℓ' .mov) (fun _ => 0) l (fun _ => 0) ∧ (∀ i, i < T.L → l i = 0) ∧
      (∀ i, i < T.L → ∀ q, 0 < s.live i q →
        (next s ℓ' .mov).mov i q ≤ s.mov i q ∨ (next s ℓ' .mov).mov i q + P.r i ≤ T.K i) := by
  have hcl := land_clause P hclean H
  refine ⟨_, HStep.allocMov s ℓ' hc (fun i hi hw => hR i _ _ (hcl i hi hw)), ?_, ?_⟩
  · intro i hi
    by_cases hw : s.whollyFree i (anc T i ℓ')
    · simp only [hw, ↓reduceIte]
      exact movBreach_reserve (hcl i hi hw)
    · simp [hw]
  · intro i hi q hq
    by_cases hcase : q = anc T (i+1) ℓ' ∧ s.whollyFree i (anc T i ℓ')
    · obtain ⟨rfl, hw⟩ := hcase
      right
      have hle := mov_allocMov_le s ℓ' i (anc T (i+1) ℓ')
      rcases hcl i hi hw with h0 | h1
      · omega
      · omega
    · left; exact le_of_eq (mov_allocMov_eq s hc i q hcase)

/-! ## 4. One evacuation pair -/

/-- **One evacuation pair at level `j`**: a movable page below the source leaves, a movable page
lands below the target.  Both are `HStep`s with all tags zero at every tracked level; the gate
holds again; the source has one movable page fewer; taint is unchanged everywhere; and no
tainted unit at any tracked level gains an occupied child unless it stays within its reserve. -/
theorem evac_pair (P : Params T) (hR : ReserveAllowed P) {s : HState T} {j : Nat}
    {u w : Fin (T.n j)} (G : LevelGate P s j u w) {ℓ ℓ' : Fin (T.n 0)}
    (hℓ : ℓ ∈ movBelow s j u) (hℓ' : ℓ' ∈ freeBelow s j w) :
    ∃ l, HStep P s (next s ℓ .free) (fun _ => 0) (fun _ => 0) (fun _ => 0) ∧
      HStep P (next s ℓ .free) (next (next s ℓ .free) ℓ' .mov) (fun _ => 0) l (fun _ => 0) ∧
      (∀ i, i < T.L → l i = 0) ∧
      LevelGate P (next (next s ℓ .free) ℓ' .mov) j u w ∧
      (movBelow (next (next s ℓ .free) ℓ' .mov) j u).card + 1 = (movBelow s j u).card ∧
      (∀ i x, (next (next s ℓ .free) ℓ' .mov).tainted i x ↔ s.tainted i x) ∧
      (∀ i, i < T.L → ∀ q, 0 < s.live i q →
        (next (next s ℓ .free) ℓ' .mov).mov i q ≤ s.mov i q ∨
        (next (next s ℓ .free) ℓ' .mov).mov i q + P.r i ≤ T.K i) := by
  obtain ⟨hu, hc⟩ := mem_contentBelow.1 hℓ
  obtain ⟨hw, hc'⟩ := mem_contentBelow.1 hℓ'
  have hne : ℓ' ≠ ℓ := by rintro rfl; rw [hc] at hc'; cases hc'
  have hc1 : (next s ℓ .free).c ℓ' = .free := by
    rw [next_c, Function.update_of_ne hne]; exact hc'
  have ht1 : ∀ i x, (next s ℓ .free).tainted i x ↔ s.tainted i x :=
    tainted_next_iff s ℓ .free (by decide) (by rw [hc]; decide)
  have hl1 : ∀ i q, (next s ℓ .free).live i q = s.live i q := live_eq_of_tainted_iff ht1
  have hm1 : ∀ i q, (next s ℓ .free).mov i q ≤ s.mov i q := mov_freeMov_le s hc
  have hwne : w ≠ anc T j ℓ := by rw [hu]; exact G.ne.symm
  have hwf1 : (next s ℓ .free).whollyFree j w ↔ s.whollyFree j w :=
    whollyFree_next_ne s ℓ .free hwne
  have hland := allocMov_quiet P hR (s := next s ℓ .free) (ℓ' := ℓ') (j := j) hc1
    (by rw [hw, ht1]; exact G.tgt_clean)
    (by
      rw [hw]
      intro hwf i hji hi
      have h := G.tgt (hwf1.1 hwf) ℓ' hw i hji hi
      have hm := hm1 i (anc T (i+1) ℓ')
      rw [hl1 i]
      rcases h with h | h
      · exact Or.inl h
      · right; omega)
  obtain ⟨l, hstep2, hl0, hmov2⟩ := hland
  have ht2 : ∀ i x, (next (next s ℓ .free) ℓ' .mov).tainted i x ↔ s.tainted i x := fun i x =>
    (tainted_next_iff (next s ℓ .free) ℓ' .mov (by decide) (by rw [hc1]; decide) i x).trans
      (ht1 i x)
  have hmovB : movBelow (next (next s ℓ .free) ℓ' .mov) j u = (movBelow s j u).erase ℓ := by
    show contentBelow _ j u .mov = _
    rw [contentBelow_next_other _ _ _ (by rw [hw]; exact G.ne.symm),
      contentBelow_next_erase s (by decide)]
  have hfreeB : freeBelow (next (next s ℓ .free) ℓ' .mov) j w = (freeBelow s j w).erase ℓ' := by
    show contentBelow _ j w .free = _
    rw [contentBelow_next_erase _ (by decide),
      contentBelow_next_other _ _ _ (by rw [hu]; exact G.ne)]
  have hposM : 0 < (movBelow s j u).card := Finset.card_pos.2 ⟨ℓ, hℓ⟩
  have hposF : 0 < (freeBelow s j w).card := Finset.card_pos.2 ⟨ℓ', hℓ'⟩
  have hcM : (movBelow (next (next s ℓ .free) ℓ' .mov) j u).card = (movBelow s j u).card - 1 := by
    rw [hmovB, Finset.card_erase_of_mem hℓ]
  have hcF : (freeBelow (next (next s ℓ .free) ℓ' .mov) j w).card
      = (freeBelow s j w).card - 1 := by
    rw [hfreeB, Finset.card_erase_of_mem hℓ']
  refine ⟨l, HStep.freeMov s ℓ hc, hstep2, hl0, ?_, by omega, ht2, ?_⟩
  · refine ⟨G.ne, fun h => G.src_clean ((ht2 j u).1 h), fun h => G.tgt_clean ((ht2 j w).1 h),
      ?_, ?_⟩
    · have := G.room; omega
    · intro hwf
      have := hwf ℓ' hw
      simp [next_c] at this
  · intro i hi q hq
    have a := hm1 i q
    rcases hmov2 i hi q (by rw [hl1 i q]; exact hq) with b | b
    · left; omega
    · right; exact b

/-! ## 5. Quiet runs and the bounded drain -/

/-- A run of `n` hierarchical steps each of whose miss, breach and fresh tags is zero at every
tracked level. -/
inductive QRun (P : Params T) : Nat → HState T → HState T → Prop
  | refl (s : HState T) : QRun P 0 s s
  | tail {n : Nat} {s s' s'' : HState T} {k l g : Nat → Nat} :
      QRun P n s s' → HStep P s' s'' k l g →
      (∀ i, i < T.L → k i = 0 ∧ l i = 0 ∧ g i = 0) → QRun P (n + 1) s s''

/-- A quiet run is a trace whose tags vanish at every tracked level. -/
theorem QRun.toHTrace {P : Params T} {n : Nat} {s s' : HState T} (h : QRun P n s s') :
    ∃ m β f, HTrace P s s' m β f ∧ ∀ i, i < T.L → m i = 0 ∧ β i = 0 ∧ f i = 0 := by
  induction h with
  | refl s => exact ⟨_, _, _, HTrace.refl s, fun _ _ => ⟨rfl, rfl, rfl⟩⟩
  | tail _ hstep hz ih =>
    obtain ⟨m, β, f, ht, h0⟩ := ih
    refine ⟨_, _, _, HTrace.tail ht hstep, fun i hi => ?_⟩
    obtain ⟨a, b, c⟩ := h0 i hi
    obtain ⟨a', b', c'⟩ := hz i hi
    simp only [a, b, c, a', b', c', Nat.add_zero, and_self]

/-- **A quiet run keeps the invariant with the same budgets**: no level's bound is touched. -/
theorem qrun_hinv (P : Params T) {boot m β : Nat → Nat} {n : Nat} {s s' : HState T}
    (hi : HInv P boot m β s) (h : QRun P n s s') : HInv P boot m β s' := by
  induction h with
  | refl => exact hi
  | tail _ hstep hz ih =>
    intro j hj
    have := hstep_hinv P (ih hi) hstep j hj
    obtain ⟨hk, hl, _⟩ := hz j hj
    simp only [hk, hl, Nat.add_zero] at this
    exact this

theorem drain_aux (P : Params T) (hR : ReserveAllowed P) (j : Nat) (u w : Fin (T.n j)) :
    ∀ (n : Nat) (s : HState T), LevelGate P s j u w → (movBelow s j u).card = n →
      ∀ (s₀ : HState T) (k : Nat), QRun P k s₀ s →
      ∃ s', QRun P (k + 2 * n) s₀ s' ∧ s'.whollyFree j u ∧
        (∀ i x, s'.tainted i x ↔ s.tainted i x) ∧
        (∀ i, i < T.L → ∀ q, 0 < s.live i q →
          s'.mov i q ≤ s.mov i q ∨ s'.mov i q + P.r i ≤ T.K i) := by
  intro n
  induction n with
  | zero =>
    intro s G hn s₀ k hrun
    exact ⟨s, hrun, whollyFree_of_clean_of_no_mov s G.src_clean hn, fun _ _ => Iff.rfl,
      fun i _ q _ => Or.inl le_rfl⟩
  | succ n ih =>
    intro s G hn s₀ k hrun
    have hpos : 0 < (movBelow s j u).card := by omega
    obtain ⟨ℓ, hℓ⟩ := Finset.card_pos.1 hpos
    obtain ⟨ℓ', hℓ'⟩ := Finset.card_pos.1 (lt_of_lt_of_le hpos G.room)
    obtain ⟨l, h1, h2, hl0, G2, hcard, ht2, hmov2⟩ := evac_pair P hR G hℓ hℓ'
    have hrun2 : QRun P (k + 1 + 1) s₀ (next (next s ℓ .free) ℓ' .mov) :=
      QRun.tail (QRun.tail hrun h1 (fun _ _ => ⟨rfl, rfl, rfl⟩)) h2
        (fun i hi => ⟨rfl, hl0 i hi, rfl⟩)
    obtain ⟨s', hr', hwf, ht', hmov'⟩ := ih _ G2 (by omega) s₀ _ hrun2
    refine ⟨s', ?_, hwf, fun i x => (ht' i x).trans (ht2 i x), ?_⟩
    · rw [show k + 2 * (n + 1) = k + 1 + 1 + 2 * n by omega]; exact hr'
    · intro i hi q hq
      have hq2 : 0 < (next (next s ℓ .free) ℓ' .mov).live i q := by
        rw [live_eq_of_tainted_iff ht2 i q]; exact hq
      rcases hmov2 i hi q hq with a | a <;> rcases hmov' i hi q hq2 with b | b
      · left; omega
      · right; exact b
      · right; omega
      · right; exact b

/-- **Bounded drain at level `j`.**  Under the gate, exactly `2 · (movable pages below u)`
hierarchical steps — each with all tags zero at every tracked level — lead to a state in which
the source child `u` is wholly free; taint is unchanged at every unit of every level; and every
tainted unit at every tracked level has no more occupied children than before, or is within its
reserve. -/
theorem evacuate_level_drains (P : Params T) (hR : ReserveAllowed P) {s : HState T} {j : Nat}
    {u w : Fin (T.n j)} (G : LevelGate P s j u w) :
    ∃ s', QRun P (2 * (movBelow s j u).card) s s' ∧ s'.whollyFree j u ∧
      (∀ i x, s'.tainted i x ↔ s.tainted i x) ∧
      (∀ i, i < T.L → ∀ q, 0 < s.live i q →
        s'.mov i q ≤ s.mov i q ∨ s'.mov i q + P.r i ≤ T.K i) := by
  obtain ⟨s', h, rest⟩ := drain_aux P hR j u w _ s G rfl s 0 (QRun.refl s)
  exact ⟨s', by simpa using h, rest⟩

/-- **Liveness and safety compose at every level.**  From a state satisfying the hierarchical
invariant, with the source's parent tainted: the drained state satisfies the invariant with the
same miss and breach budgets at every level, the source child is wholly free, the level-`j` view
has a tainted bin with room, every level's tainted count is unchanged, and at every tracked
level the set of tainted units below their reserve only shrinks — draining at level `j` takes no
tainted unit at any level below its reserve. -/
theorem evacuate_level_restores (P : Params T) (hR : ReserveAllowed P) {boot m β : Nat → Nat}
    {s : HState T} {j : Nat} {u w : Fin (T.n j)} (hj : j < T.L) (hi : HInv P boot m β s)
    (G : LevelGate P s j u w) (hp : s.tainted (j+1) (T.par j u)) :
    ∃ s', QRun P (2 * (movBelow s j u).card) s s' ∧ HInv P boot m β s' ∧ s'.whollyFree j u ∧
      (view s' j).taintedHasSpace ∧ (∀ i, s'.nrT i = s.nrT i) ∧
      (∀ i, i < T.L → breached (P.r i) (view s' i) ⊆ breached (P.r i) (view s i)) := by
  obtain ⟨s', hrun, hwf, ht, hmov⟩ := evacuate_level_drains P hR G
  refine ⟨s', hrun, qrun_hinv P hi hrun, hwf, ?_, nrT_eq_of_tainted_iff ht, ?_⟩
  · exact ⟨T.par j u, (s'.live_pos_iff j _).2 ((ht _ _).2 hp), s'.live_add_mov_lt hj rfl hwf⟩
  · intro i hi' q hq
    simp only [breached, Finset.mem_filter, Finset.mem_univ, true_and] at hq ⊢
    have h1 : 0 < s'.live i q := hq.1
    have h2 : T.K i < s'.mov i q + P.r i := hq.2
    rw [live_eq_of_tainted_iff ht i q] at h1
    refine ⟨h1, ?_⟩
    show T.K i < s.mov i q + P.r i
    rcases hmov i hi' q h1 with a | a
    · omega
    · omega

/-! ## 6. Level 0: the one-level evacuate step is a page-level pair -/

/-- Under the one-level gate on the level-0 view, `Liveness.evacStep` is the level-0 projection
of a page-level `freeMov`/`allocMov` pair. -/
theorem evacStep_lift (P : Params T) (hL : 0 < T.L) {s : HState T}
    (hb : (view s 0).total ≤ s.peak 0)
    (hclean : ∀ (t : MState (cfg T 0)) (q : Fin (T.n 1)), t.live q = 0 → (P.R 0).mov t q)
    {i k : Fin (T.n 1)} (hg : Liveness.EvacGate (view s 0) i k)
    (hup : ∀ ℓ ℓ', s.c ℓ = .mov → s.c ℓ' = .free → UpMov P (next s ℓ .free) ℓ') :
    ∃ ℓ ℓ' l, anc T 1 ℓ = i ∧ anc T 1 ℓ' = k ∧
      HStep P s (next s ℓ .free) (fun _ => 0) (fun _ => 0) (fun _ => 0) ∧
      HStep P (next s ℓ .free) (next (next s ℓ .free) ℓ' .mov) (fun _ => 0) l (fun _ => 0) ∧
      view (next (next s ℓ .free) ℓ' .mov) 0 = Liveness.evacStep (view s 0) i k ∧ l 0 = 0 :=
  lift_evacuate P hL hb hclean hg.1 hg.2.1 hg.2.2.1 hg.2.2.2 hup

end Hierarchy
end MMSpecs
