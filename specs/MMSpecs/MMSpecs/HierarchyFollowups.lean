/-
# Spec 25, follow-ups (a) — the converse lifting, and zone-boundary units as boot taint

The study's object is a bounded anti-fragmentation mechanism: a contract between the allocator
and the placement policy and the bound tainted ≤ boot + ⌈peak/r⌉ + misses + breaches, which
`Hierarchy` proves at every level of a nest of contiguity units at once.  `findings/25` §8 left
four items stated and not proved; this file does two of them (the other two are
`HierarchyLiveness` and `HierarchyVariant`).

## A. The converse lifting (`findings/25` §2 (c))

`Hierarchy.hstep_level0` says every `HStep` is one `GStep` of the level-0 view.  Here the
converse: every `GStep` of the level-0 view is the level-0 projection of hierarchical steps,
by picking a page in the bin.

* `exists_free_page`, `exists_nm_page`, `exists_mov_page`: a bin of the level-0 view with room
  (resp. with non-movable, movable content) has a free (resp. non-movable, movable) page.
* `UpNM`, `UpMov`, `UpFreeNM`: the side conditions of the `HStep` constructors at the levels
  *above* 0, for a given page — what the upper levels must grant.  They are vacuous when
  `T.L = 1` (`upperOK_of_L1`), and also: `UpNM` when the page's level-1 unit is already tainted
  (`upNM_of_tainted` — only fresh opens are checked above), `UpMov` when the level-1 unit is not
  wholly free (`upMov_of_not_whollyFree`), `UpFreeNM` when the level-1 unit keeps another
  non-movable page (`upFreeNM_of_live`).
* `lift_alloc_at`, `lift_allocMov_at`, `lift_freeMov_at`, `lift_freeNM_at`: for a given page,
  the `HStep` whose level-0 projection is the `GStep` with the same three tags at level 0.
* `lift_alloc`, `lift_freeNM`, `lift_allocMov`, `lift_freeMov`: each non-evacuate `GStep`
  constructor lifts to **one** `HStep`; `lift_evacuate`: `GStep.evacuate` lifts to **two**
  (`freeMov` of a page of the source, `allocMov` into a free page of the target) — it is not one
  `HStep` because an `HStep` changes one page.
* `gstep_lift`: every `GStep` of the level-0 view, under any free gate and any
  sampled-admissible policy, lifts to an `HTrace` (of one or two steps) ending in a state whose
  level-0 view is the `GStep`'s target, with the same miss, breach and fresh tags at level 0.
  Hypotheses it really needs: `0 < T.L`; the start view is bounded in its peak
  (`total ≤ peak`, as in `hstep_level0`); the policy is `MSampledAdmissible` for the level-0
  oracle; for `evacuate`, the level-0 rule admits movable pages into clean bins (`hclean` —
  true of `Rules.reserve`, `Rules.escape`, `Rules.none`; `GStep.evacuate` itself carries no
  rule); and `UpperOK P s`, the upper levels' side conditions for the pages of `s`.
* `gstep_lift_L1`: for `T.L = 1` no upper hypothesis is needed.

Not proved: a lifting for `L > 1` *without* upper-level hypotheses — it is false (a level-0
fresh open inside a clean level-2 unit is refused by the level-1 contract while a tainted
level-2 unit has a wholly free child).

## B. Zone-boundary units as boot taint (`findings/25` §4.6)

A level-`(j+1)` unit cut by a zone edge or a hole has fewer than `K j` children and is not a
`Tree` unit.  The boot-taint reading: pad the tree to full fan-out, and represent each edge by
one page `e` of the smallest partial unit that is not real memory (`E`, the edge pages); its
ancestors are the partial units, one per level (`boundary T E j = E.image (anc T j)`), and `e`
is non-movable in the start state, so every boundary unit is tainted from boot.  What the other
phantom pages hold is not constrained (pinned movable content is the faithful choice: a
phantom child then counts as an occupied, non-free child of its partial parent and is not
counted as a tainted unit at any level).

* `boundary_card_le`: at most one boundary unit per level per edge;
  `boundary_par`: the parent of a boundary unit is a boundary unit;
  `boundary_tainted`: while the edge pages are non-movable every boundary unit is tainted.
* `BStart P E s₀`: the admissible start with boundary units — `Start` with the reserve clause
  required of the *interior* tainted units only (a partial unit cannot be asked for `r` wholly
  free children).  `bstart_of_start`: `Start` is the special case.
* `nrT_eq_interior_add_boundary`, `nrT_le_interior_add_edges`:
  boot_j = interior boot taint + boundary units ≤ interior + |E|.
* `taint_bound_level_boundary`: **the per-level bound holds from a `BStart` state with `boot`
  including the boundary units** — the boundary units cost nothing beyond their count in boot,
  although they are exempt from the reserve.  (Proof: `GInv` with the boundary units carried in
  the breach budget instead of the boot term; `htrace_hinv_from`.)
  `taint_bound_level_edges`: the same with boot ≤ interior + |E|.
* `taint_bound_chain_boundary`, `taint_bound_closed_boundary`, `taint_bound_closed_edges`: the
  chain and the closed form with error terms; `taint_bound_strict_exact_boundary`,
  `taint_bound_strict_product_edges`: under strict rules and exact indexes, with no interior
  boot taint below level `j`,
  tainted_{j+1} ≤ interior_{j+1} + (j+1)·|E| + ⌈peak_pages / (r_0 ⋯ r_j)⌉.
  The pure product form (`taint_bound_product`) needs zero boot taint below level `j` and so
  applies only with `E = ∅`; with boundary units the closed form is what holds, each boundary
  unit at a lower level costing at most one at the top.
* `pad s E`: the start state obtained from an interior state `s` by marking the edge pages
  non-movable.  `pad_nrT_le`: the boot counts rise by at most the boundary count (≤ |E|) at
  every level; `pad_bstart`: if `s` keeps its tainted units within their reserves, `pad s E`
  is a `BStart` state; `pad_start`: if moreover the boundary units themselves are within the
  reserve, it is a `Start` state; `taint_bound_level_pad`: the resulting bound,
  tainted_{j+1} ≤ boot_{j+1}(s) + |E| + ⌈peak_j / r_j⌉ + misses_j + breaches_j.

Not modelled: a smaller `K` per partial unit (the padded tree keeps `fiber_card`); the edge
page is one extra non-movable page per edge in the level-0 count (`nrT 0`, hence in the page
peak); nothing forces a trace to leave the phantom pages alone — the bounds hold for every
trace, in particular for those that never touch them.

## C. A generic chain

`TraceOf St`, `chain_of_level`, `closed_of_level`: the composition of the per-level bounds
(`Hierarchy.taint_bound_chain`, `taint_bound_closed`) for any step relation that refreshes the
peaks as `next` does and any start state for which the per-level bound holds — used for B here
and for the variant view in `HierarchyVariant`.
-/
import MMSpecs.Hierarchy

namespace MMSpecs
namespace Hierarchy

open Patchsets.BinModel Proposal ModelGaps ModelGaps.MovableSide ModelGaps.Combined
open Refinement (pickIf pickIf_admissible pickIf_eq ginv_mono)

variable {T : Tree}

/-! ## 0. Ancestors -/

theorem anc_eq_of_le {ℓ ℓ' : Fin (T.n 0)} {i k : Nat} (h : i ≤ k)
    (he : anc T i ℓ' = anc T i ℓ) : anc T k ℓ' = anc T k ℓ := by
  induction k, h using Nat.le_induction with
  | base => exact he
  | succ k _ ih => simp only [anc_succ, ih]

/-- Taint climbs along the ancestor chain. -/
theorem tainted_anc_le (s : HState T) (ℓ : Fin (T.n 0)) {i k : Nat} (h : i ≤ k)
    (ht : s.tainted i (anc T i ℓ)) : s.tainted k (anc T k ℓ) := by
  obtain ⟨ℓ', h1, h2⟩ := ht
  exact ⟨ℓ', anc_eq_of_le h h1, h2⟩

/-- Wholly free descends along the ancestor chain. -/
theorem whollyFree_anc_le (s : HState T) (ℓ : Fin (T.n 0)) {i k : Nat} (h : i ≤ k)
    (hw : s.whollyFree k (anc T k ℓ)) : s.whollyFree i (anc T i ℓ) :=
  fun ℓ' h1 => hw ℓ' (anc_eq_of_le h h1)

/-- A change between `free` and `mov` changes no taint anywhere. -/
theorem tainted_next_iff (s : HState T) (ℓ : Fin (T.n 0)) (v : Content) (hv : v ≠ .nm)
    (hc : s.c ℓ ≠ .nm) (i : Nat) (x : Fin (T.n i)) :
    (next s ℓ v).tainted i x ↔ s.tainted i x := by
  by_cases hx : x = anc T i ℓ
  · subst hx; exact tainted_next_anc_of_not_nm s ℓ v i hv hc
  · exact tainted_next_ne s ℓ v hx

/-! ## A. The converse lifting -/

/-- A bin of the level-0 view with room has a free page. -/
theorem exists_free_page (s : HState T) (hL : 0 < T.L) {i : Fin (T.n 1)}
    (h : s.live 0 i + s.mov 0 i < T.K 0) : ∃ ℓ, anc T 1 ℓ = i ∧ s.c ℓ = .free := by
  by_contra hne
  simp only [not_exists, not_and] at hne
  have hsub : fiber T 0 i ⊆ (fiber T 0 i).filter (s.tainted 0) ∪ (fiber T 0 i).filter (s.mixed 0) := by
    intro ℓ hℓ
    have hc := hne ℓ (mem_fiber.1 hℓ)
    by_cases ht : s.tainted 0 ℓ
    · exact Finset.mem_union_left _ (Finset.mem_filter.2 ⟨hℓ, ht⟩)
    · exact Finset.mem_union_right _
        (Finset.mem_filter.2 ⟨hℓ, ht, fun hw => hc ((s.whollyFree_zero_iff ℓ).1 hw)⟩)
  have h1 := Finset.card_le_card hsub
  have h2 := Finset.card_union_le ((fiber T 0 i).filter (s.tainted 0))
    ((fiber T 0 i).filter (s.mixed 0))
  rw [fiber_card' hL i] at h1
  unfold HState.live HState.mov at h
  omega

/-- A tainted bin of the level-0 view has a non-movable page. -/
theorem exists_nm_page (s : HState T) {i : Fin (T.n 1)} (h : 0 < s.live 0 i) :
    ∃ ℓ, anc T 1 ℓ = i ∧ s.c ℓ = .nm := by
  unfold HState.live at h
  obtain ⟨ℓ, hℓ⟩ := Finset.card_pos.1 h
  obtain ⟨h1, h2⟩ := Finset.mem_filter.1 hℓ
  exact ⟨ℓ, mem_fiber.1 h1, (s.tainted_zero_iff ℓ).1 h2⟩

/-- A bin of the level-0 view with movable content has a movable page. -/
theorem exists_mov_page (s : HState T) {i : Fin (T.n 1)} (h : 0 < s.mov 0 i) :
    ∃ ℓ, anc T 1 ℓ = i ∧ s.c ℓ = .mov := by
  unfold HState.mov at h
  obtain ⟨ℓ, hℓ⟩ := Finset.card_pos.1 h
  obtain ⟨h1, h2, h3⟩ := Finset.mem_filter.1 hℓ
  refine ⟨ℓ, mem_fiber.1 h1, ?_⟩
  cases hc : s.c ℓ with
  | free => exact absurd ((s.whollyFree_zero_iff ℓ).2 hc) h3
  | mov => rfl
  | nm => exact absurd ((s.tainted_zero_iff ℓ).2 hc) h2

/-- The side condition of `HStep.allocNM` at the levels above 0. -/
def UpNM (P : Params T) (s : HState T) (ℓ : Fin (T.n 0)) : Prop :=
  ∀ j, 0 < j → j < T.L → ¬ s.tainted j (anc T j ℓ) →
    s.whollyFree j (anc T j ℓ) ∧ Adm (P.obs j) (view s j) (anc T (j+1) ℓ) ∧
    (s.live j (anc T (j+1) ℓ) = 0 → (P.R j).openFresh (view s j) (anc T (j+1) ℓ))

/-- The side condition of `HStep.allocMov` at the levels above 0 (the up-chain check above the
level-1 unit). -/
def UpMov (P : Params T) (s : HState T) (ℓ : Fin (T.n 0)) : Prop :=
  ∀ j, 0 < j → j < T.L → s.whollyFree j (anc T j ℓ) → (P.R j).mov (view s j) (anc T (j+1) ℓ)

/-- The side condition of `HStep.freeNM` at the levels above 0 (the mixed relabel). -/
def UpFreeNM (P : Params T) (s : HState T) (ℓ : Fin (T.n 0)) : Prop :=
  ∀ j, 0 < j → j < T.L → (next s ℓ .free).mixed j (anc T j ℓ) →
    (P.R j).mov (freeNMView s j (anc T (j+1) ℓ)) (anc T (j+1) ℓ)

/-- Only fresh opens are checked above level 0: into a tainted level-1 unit, `UpNM` is vacuous. -/
theorem upNM_of_tainted (P : Params T) {s : HState T} {ℓ : Fin (T.n 0)}
    (h : 0 < s.live 0 (anc T 1 ℓ)) : UpNM P s ℓ := by
  intro j hj _ hT
  exact absurd (tainted_anc_le s ℓ (show 1 ≤ j from hj) ((s.live_pos_iff 0 _).1 h)) hT

/-- A movable page landing in a level-1 unit that already has content is not checked above. -/
theorem upMov_of_not_whollyFree (P : Params T) {s : HState T} {ℓ : Fin (T.n 0)}
    (h : ¬ s.whollyFree 1 (anc T 1 ℓ)) : UpMov P s ℓ := by
  intro j hj _ hw
  exact absurd (whollyFree_anc_le s ℓ (show 1 ≤ j from hj) hw) h

/-- A non-movable free that leaves another non-movable page in the level-1 unit is not checked
above. -/
theorem upFreeNM_of_live (P : Params T) {s : HState T} {ℓ : Fin (T.n 0)} (hc : s.c ℓ = .nm)
    (h : 1 < s.live 0 (anc T 1 ℓ)) : UpFreeNM P s ℓ := by
  intro j hj _ hM
  have hT : s.tainted 0 (anc T 0 ℓ) := ⟨ℓ, rfl, hc⟩
  have hT' : ¬ (next s ℓ .free).tainted 0 (anc T 0 ℓ) := by
    rw [tainted_next_anc]
    rintro (h' | ⟨ℓ', hne, h1, _⟩)
    · cases h'
    · exact hne (by simpa using h1)
  have hcount := live_next_anc s ℓ .free 0
  simp only [hT, hT', ite_true, ite_false] at hcount
  have hpos : 0 < (next s ℓ .free).live 0 (anc T 1 ℓ) := by
    have e : anc T (0+1) ℓ = anc T 1 ℓ := rfl
    rw [e] at hcount
    omega
  exact (hM.1 (tainted_anc_le _ ℓ (show 1 ≤ j from hj)
    (((next s ℓ .free).live_pos_iff 0 _).1 hpos))).elim

/-- A non-movable page into free page `ℓ`: the `HStep` whose level-0 projection is
`GStep.alloc` at the page's bin, with the same tags at level 0. -/
theorem lift_alloc_at (P : Params T) {s : HState T} {ℓ : Fin (T.n 0)}
    (hc : s.c ℓ = .free) (hadm : Adm (P.obs 0) (view s 0) (anc T 1 ℓ))
    (hopen : s.live 0 (anc T 1 ℓ) = 0 → (P.R 0).openFresh (view s 0) (anc T 1 ℓ))
    (hup : UpNM P s ℓ) :
    ∃ k l g, HStep P s (next s ℓ .nm) k l g ∧
      view (next s ℓ .nm) 0 =
        ⟨Function.update (view s 0).live (anc T 1 ℓ) ((view s 0).live (anc T 1 ℓ) + 1),
         (view s 0).mov, max (view s 0).peak ((view s 0).total + 1)⟩ ∧
      k 0 = missCost (P.obs 0) (view s 0) ∧
      l 0 = openBreach (P.r 0) (view s 0) (anc T 1 ℓ) ∧
      g 0 = (if (view s 0).live (anc T 1 ℓ) = 0 then 1 else 0) := by
  have hT : ¬ s.tainted 0 ℓ := by rw [s.tainted_zero_iff, hc]; decide
  have hwf : s.whollyFree 0 ℓ := (s.whollyFree_zero_iff ℓ).2 hc
  have hT' : (next s ℓ .nm).tainted 0 ℓ := (tainted_next_anc s ℓ .nm 0).2 (Or.inl rfl)
  have hM : ¬ s.mixed 0 ℓ := fun h => h.2 hwf
  have hM' : ¬ (next s ℓ .nm).mixed 0 ℓ := fun h => h.1 hT'
  have hl := live_next_succ s ℓ .nm 0 hT hT'
  have hm := mov_next_same s ℓ .nm 0 (by simp [hM, hM'])
  have htot := total_of_live_succ s (next s ℓ .nm) 0 _ hl
  have hpk := next_peak_alloc s ℓ .nm 0 htot
  refine ⟨_, _, _, HStep.allocNM s ℓ hc ?_, mstate_ext hl hm hpk, ?_, ?_, ?_⟩
  · intro j hj hTj
    rcases Nat.eq_zero_or_pos j with rfl | hpos
    · exact ⟨hwf, hadm, hopen⟩
    · exact hup j hpos hj hTj
  · simp only [anc_zero, hT, ↓reduceIte]
  · simp only [anc_zero, hT, ↓reduceIte]
  · simp only [anc_zero, hT, not_false_eq_true, true_and, view_live]
    rfl

/-- A movable page into free page `ℓ`: the `HStep` whose level-0 projection is
`GStep.allocMov` at the page's bin. -/
theorem lift_allocMov_at (P : Params T) {s : HState T} {ℓ : Fin (T.n 0)}
    (hc : s.c ℓ = .free) (hb : (view s 0).total ≤ s.peak 0)
    (hrule : (P.R 0).mov (view s 0) (anc T 1 ℓ)) (hup : UpMov P s ℓ) :
    ∃ l, HStep P s (next s ℓ .mov) (fun _ => 0) l (fun _ => 0) ∧
      view (next s ℓ .mov) 0 =
        ⟨(view s 0).live,
         Function.update (view s 0).mov (anc T 1 ℓ) ((view s 0).mov (anc T 1 ℓ) + 1),
         (view s 0).peak⟩ ∧
      l 0 = movBreach (P.r 0) (view s 0) (anc T 1 ℓ) := by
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
  refine ⟨_, HStep.allocMov s ℓ hc ?_, mstate_ext hl hm hpk, ?_⟩
  · intro j hj hw
    rcases Nat.eq_zero_or_pos j with rfl | hpos
    · exact hrule
    · exact hup j hpos hj hw
  · simp only [anc_zero, hwf, ↓reduceIte]

/-- A movable page `ℓ` leaves: the `HStep` whose level-0 projection is `GStep.freeMov`. -/
theorem lift_freeMov_at (P : Params T) {s : HState T} {ℓ : Fin (T.n 0)}
    (hc : s.c ℓ = .mov) (hb : (view s 0).total ≤ s.peak 0) :
    HStep P s (next s ℓ .free) (fun _ => 0) (fun _ => 0) (fun _ => 0) ∧
      view (next s ℓ .free) 0 =
        ⟨(view s 0).live,
         Function.update (view s 0).mov (anc T 1 ℓ) ((view s 0).mov (anc T 1 ℓ) - 1),
         (view s 0).peak⟩ := by
  have hTeq : (next s ℓ .free).tainted 0 ℓ ↔ s.tainted 0 ℓ :=
    tainted_next_anc_of_not_nm s ℓ .free 0 (by decide) (by rw [hc]; decide)
  have hnwf : ¬ s.whollyFree 0 ℓ := fun h => by
    have := h ℓ rfl; rw [hc] at this; cases this
  have hwf' : (next s ℓ .free).whollyFree 0 ℓ :=
    ((next s ℓ .free).whollyFree_zero_iff ℓ).2 (by simp)
  have hM' : ¬ (next s ℓ .free).mixed 0 ℓ := fun h => h.2 hwf'
  have hM : s.mixed 0 ℓ :=
    ⟨fun h => (next s ℓ .free).whollyFree_not_tainted hwf' (hTeq.2 h), hnwf⟩
  have hl := live_next_same s ℓ .free 0 hTeq
  have hm := mov_next_pred s ℓ .free 0 hM hM'
  have htot := total_of_live_eq s _ 0 hl
  have hpk := next_peak_of_le s ℓ .free 0 (htot ▸ hb)
  exact ⟨HStep.freeMov s ℓ hc, mstate_ext hl hm hpk⟩

/-- A non-movable page `ℓ` leaves: the `HStep` whose level-0 projection is `GStep.freeNM`. -/
theorem lift_freeNM_at (P : Params T) {s : HState T} {ℓ : Fin (T.n 0)}
    (hc : s.c ℓ = .nm) (hb : (view s 0).total ≤ s.peak 0) (hup : UpFreeNM P s ℓ) :
    ∃ l, HStep P s (next s ℓ .free) (fun _ => 0) l (fun _ => 0) ∧
      view (next s ℓ .free) 0 =
        ⟨Function.update (view s 0).live (anc T 1 ℓ) ((view s 0).live (anc T 1 ℓ) - 1),
         (view s 0).mov, (view s 0).peak⟩ ∧
      l 0 = 0 := by
  have hT : s.tainted 0 ℓ := ⟨ℓ, rfl, hc⟩
  have hwf' : (next s ℓ .free).whollyFree 0 ℓ :=
    ((next s ℓ .free).whollyFree_zero_iff ℓ).2 (by simp)
  have hT' : ¬ (next s ℓ .free).tainted 0 ℓ := (next s ℓ .free).whollyFree_not_tainted hwf'
  have hM : ¬ s.mixed 0 ℓ := fun h => h.1 hT
  have hM' : ¬ (next s ℓ .free).mixed 0 ℓ := fun h => h.2 hwf'
  have hl := live_next_pred s ℓ .free 0 hT hT'
  have hm := mov_next_same s ℓ .free 0 (by simp [hM, hM'])
  have hpos : 0 < (view s 0).live (anc T 1 ℓ) := s.live_pos_of_child rfl hT
  have htot := total_of_live_pred s _ 0 _ hl hpos
  have hpk := next_peak_of_le s ℓ .free 0 (by omega)
  refine ⟨_, HStep.freeNM s ℓ hc ?_, mstate_ext hl hm hpk, ?_⟩
  · intro j hj hMj
    rcases Nat.eq_zero_or_pos j with rfl | hpos'
    · exact absurd hMj hM'
    · exact hup j hpos' hj hMj
  · simp only [anc_zero, hM', ↓reduceIte]

/-- What the levels above 0 must grant for the level-0 steps of `s` to lift: the upper side
conditions of `allocNM` for fresh opens, of `allocMov` (also after one movable page left, for
the second half of an evacuation), and of `freeNM`. -/
structure UpperOK (P : Params T) (s : HState T) : Prop where
  nm : ∀ ℓ, s.c ℓ = .free → s.live 0 (anc T 1 ℓ) = 0 → UpNM P s ℓ
  mov : ∀ ℓ, s.c ℓ = .free → UpMov P s ℓ
  freeNM : ∀ ℓ, s.c ℓ = .nm → UpFreeNM P s ℓ
  evac : ∀ ℓ ℓ', s.c ℓ = .mov → s.c ℓ' = .free → UpMov P (next s ℓ .free) ℓ'

/-- With one tracked level there is nothing above level 0. -/
theorem upperOK_of_L1 (P : Params T) (h : T.L = 1) (s : HState T) : UpperOK P s :=
  ⟨fun _ _ _ j h0 hj => by omega, fun _ _ j h0 hj => by omega, fun _ _ j h0 hj => by omega,
   fun _ _ _ _ j h0 hj => by omega⟩

/-- **`GStep.alloc` lifts to one `HStep`.** -/
theorem lift_alloc (P : Params T) (hL : 0 < T.L) {s : HState T} {π : MPolicy (cfg T 0)}
    (hπ : MSampledAdmissible (P.obs 0) π) {i : Fin (T.n 1)} (hpi : π (view s 0) = some i)
    (hlt : (view s 0).live i + (view s 0).mov i < (cfg T 0).K)
    (hopen : (view s 0).live i = 0 → (P.R 0).openFresh (view s 0) i)
    (hup : ∀ ℓ, s.c ℓ = .free → s.live 0 (anc T 1 ℓ) = 0 → UpNM P s ℓ) :
    ∃ ℓ k l g, anc T 1 ℓ = i ∧ HStep P s (next s ℓ .nm) k l g ∧
      view (next s ℓ .nm) 0 =
        ⟨Function.update (view s 0).live i ((view s 0).live i + 1), (view s 0).mov,
         max (view s 0).peak ((view s 0).total + 1)⟩ ∧
      k 0 = missCost (P.obs 0) (view s 0) ∧ l 0 = openBreach (P.r 0) (view s 0) i ∧
      g 0 = (if (view s 0).live i = 0 then 1 else 0) := by
  obtain ⟨ℓ, rfl, hc⟩ := exists_free_page s hL hlt
  have hupℓ : UpNM P s ℓ := by
    by_cases hz : s.live 0 (anc T 1 ℓ) = 0
    · exact hup ℓ hc hz
    · exact upNM_of_tainted P (by omega)
  obtain ⟨k, l, g, h1, h2, h3, h4, h5⟩ := lift_alloc_at P hc (hπ _ _ hpi) hopen hupℓ
  exact ⟨ℓ, k, l, g, rfl, h1, h2, h3, h4, h5⟩

/-- **`GStep.freeNM` lifts to one `HStep`.** -/
theorem lift_freeNM (P : Params T) {s : HState T} (hb : (view s 0).total ≤ s.peak 0)
    {i : Fin (T.n 1)} (hpos : 0 < (view s 0).live i)
    (hup : ∀ ℓ, s.c ℓ = .nm → UpFreeNM P s ℓ) :
    ∃ ℓ l, anc T 1 ℓ = i ∧ HStep P s (next s ℓ .free) (fun _ => 0) l (fun _ => 0) ∧
      view (next s ℓ .free) 0 =
        ⟨Function.update (view s 0).live i ((view s 0).live i - 1), (view s 0).mov,
         (view s 0).peak⟩ ∧ l 0 = 0 := by
  obtain ⟨ℓ, rfl, hc⟩ := exists_nm_page s hpos
  obtain ⟨l, h1, h2, h3⟩ := lift_freeNM_at P hc hb (hup ℓ hc)
  exact ⟨ℓ, l, rfl, h1, h2, h3⟩

/-- **`GStep.allocMov` lifts to one `HStep`.** -/
theorem lift_allocMov (P : Params T) (hL : 0 < T.L) {s : HState T}
    (hb : (view s 0).total ≤ s.peak 0) {i : Fin (T.n 1)}
    (hrule : (P.R 0).mov (view s 0) i)
    (hlt : (view s 0).live i + (view s 0).mov i < (cfg T 0).K)
    (hup : ∀ ℓ, s.c ℓ = .free → UpMov P s ℓ) :
    ∃ ℓ l, anc T 1 ℓ = i ∧ HStep P s (next s ℓ .mov) (fun _ => 0) l (fun _ => 0) ∧
      view (next s ℓ .mov) 0 =
        ⟨(view s 0).live, Function.update (view s 0).mov i ((view s 0).mov i + 1),
         (view s 0).peak⟩ ∧ l 0 = movBreach (P.r 0) (view s 0) i := by
  obtain ⟨ℓ, rfl, hc⟩ := exists_free_page s hL hlt
  obtain ⟨l, h1, h2, h3⟩ := lift_allocMov_at P hc hb hrule (hup ℓ hc)
  exact ⟨ℓ, l, rfl, h1, h2, h3⟩

/-- **`GStep.freeMov` lifts to one `HStep`**, with no hypothesis on the upper levels. -/
theorem lift_freeMov (P : Params T) {s : HState T} (hb : (view s 0).total ≤ s.peak 0)
    {i : Fin (T.n 1)} (hpos : 0 < (view s 0).mov i) :
    ∃ ℓ, anc T 1 ℓ = i ∧ HStep P s (next s ℓ .free) (fun _ => 0) (fun _ => 0) (fun _ => 0) ∧
      view (next s ℓ .free) 0 =
        ⟨(view s 0).live, Function.update (view s 0).mov i ((view s 0).mov i - 1),
         (view s 0).peak⟩ := by
  obtain ⟨ℓ, rfl, hc⟩ := exists_mov_page s hpos
  obtain ⟨h1, h2⟩ := lift_freeMov_at P hc hb
  exact ⟨ℓ, rfl, h1, h2⟩

/-- **`GStep.evacuate` lifts to two `HStep`s**: a movable page of the source leaves, a movable
page lands in a free page of the clean target.  The landing needs the level-0 rule to admit
movable pages into clean bins (`hclean`) and the upper side conditions of the landing. -/
theorem lift_evacuate (P : Params T) (hL : 0 < T.L) {s : HState T}
    (hb : (view s 0).total ≤ s.peak 0)
    (hclean : ∀ (t : MState (cfg T 0)) (q : Fin (T.n 1)), t.live q = 0 → (P.R 0).mov t q)
    {i j : Fin (T.n 1)} (hi : 0 < (view s 0).live i) (hmi : 0 < (view s 0).mov i)
    (hj : (view s 0).live j = 0) (hmj : (view s 0).mov j < (cfg T 0).K)
    (hup : ∀ ℓ ℓ', s.c ℓ = .mov → s.c ℓ' = .free → UpMov P (next s ℓ .free) ℓ') :
    ∃ ℓ ℓ' l, anc T 1 ℓ = i ∧ anc T 1 ℓ' = j ∧
      HStep P s (next s ℓ .free) (fun _ => 0) (fun _ => 0) (fun _ => 0) ∧
      HStep P (next s ℓ .free) (next (next s ℓ .free) ℓ' .mov) (fun _ => 0) l (fun _ => 0) ∧
      view (next (next s ℓ .free) ℓ' .mov) 0 =
        ⟨(view s 0).live,
         Function.update (Function.update (view s 0).mov i ((view s 0).mov i - 1)) j
           ((view s 0).mov j + 1), (view s 0).peak⟩ ∧ l 0 = 0 := by
  have hij : j ≠ i := by rintro rfl; omega
  obtain ⟨ℓ, rfl, hc⟩ := exists_mov_page s hmi
  obtain ⟨ℓ', rfl, hc'⟩ := exists_free_page s hL (i := j) (by
    have : s.live 0 j = 0 := hj
    have h2 : s.mov 0 j < T.K 0 := hmj
    omega)
  obtain ⟨h1, heq1⟩ := lift_freeMov_at P hc hb
  have hc1 : (next s ℓ .free).c ℓ' = .free := by
    simp only [next_c]
    by_cases e : ℓ' = ℓ
    · subst e; simp
    · rw [Function.update_of_ne e]; exact hc'
  have hb1 : (view (next s ℓ .free) 0).total ≤ (next s ℓ .free).peak 0 := by
    have e1 : (view (next s ℓ .free) 0).total = (view s 0).total := by rw [heq1]; rfl
    have e2 : (view (next s ℓ .free) 0).peak = (view s 0).peak := by rw [heq1]
    have e3 : (next s ℓ .free).peak 0 = (view (next s ℓ .free) 0).peak := rfl
    rw [e1, e3, e2]; exact hb
  have hlive1 : (view (next s ℓ .free) 0).live (anc T 1 ℓ') = 0 := by rw [heq1]; exact hj
  obtain ⟨l, h2, heq2, hl⟩ := lift_allocMov_at P hc1 hb1 (hclean _ _ hlive1) (hup ℓ ℓ' hc hc')
  refine ⟨ℓ, ℓ', l, rfl, rfl, h1, h2, ?_, ?_⟩
  · rw [heq2, heq1]
    simp only [Function.update_of_ne hij]
  · rw [hl]
    unfold movBreach
    split_ifs with hbr
    · omega
    · rfl

/-- **The converse of `hstep_level0`.**  Every `GStep` of the level-0 view — under any free gate
and any policy that is sampled-admissible for the level-0 oracle — is the level-0 projection of
one hierarchical step (two for `evacuate`), with the same miss, breach and fresh tags at level
0, provided the upper levels grant their side conditions (`UpperOK`). -/
theorem gstep_lift (P : Params T) (hL : 0 < T.L) {s : HState T}
    {F : FreeGate (cfg T 0)} {π : MPolicy (cfg T 0)} (hπ : MSampledAdmissible (P.obs 0) π)
    (hclean : ∀ (t : MState (cfg T 0)) (q : Fin (T.n 1)), t.live q = 0 → (P.R 0).mov t q)
    (hb : (view s 0).total ≤ s.peak 0) (hup : UpperOK P s)
    {t' : MState (cfg T 0)} {k l g : Nat}
    (h : GStep F (P.R 0) (P.obs 0) π (P.r 0) (view s 0) t' k l g) :
    ∃ (s' : HState T) (k' l' g' : Nat → Nat), HTrace P s s' k' l' g' ∧ view s' 0 = t' ∧
      k' 0 = k ∧ l' 0 = l ∧ g' 0 = g := by
  cases h with
  | alloc i hpi hlt hopen =>
    obtain ⟨ℓ, k, l, g, -, h1, h2, h3, h4, h5⟩ := lift_alloc P hL hπ hpi hlt hopen hup.nm
    exact ⟨_, _, _, _, HTrace.tail (HTrace.refl s) h1, h2, by simp [h3], by simp [h4],
      by simp [h5]⟩
  | freeNM i hpos _ =>
    obtain ⟨ℓ, l, -, h1, h2, h3⟩ := lift_freeNM P hb hpos hup.freeNM
    exact ⟨_, _, _, _, HTrace.tail (HTrace.refl s) h1, h2, by simp, by simp [h3], by simp⟩
  | allocMov i hrule hlt =>
    obtain ⟨ℓ, l, -, h1, h2, h3⟩ := lift_allocMov P hL hb hrule hlt hup.mov
    exact ⟨_, _, _, _, HTrace.tail (HTrace.refl s) h1, h2, by simp, by simp [h3], by simp⟩
  | freeMov i hpos =>
    obtain ⟨ℓ, -, h1, h2⟩ := lift_freeMov P hb hpos
    exact ⟨_, _, _, _, HTrace.tail (HTrace.refl s) h1, h2, by simp, by simp, by simp⟩
  | evacuate i j hi hmi hj hmj =>
    obtain ⟨ℓ, ℓ', l, -, -, h1, h2, h3, h4⟩ :=
      lift_evacuate P hL hb hclean hi hmi hj hmj hup.evac
    exact ⟨_, _, _, _, HTrace.tail (HTrace.tail (HTrace.refl s) h1) h2, h3, by simp,
      by simp [h4], by simp⟩

/-- **The converse lifting for one tracked level**: no hypothesis on upper levels. -/
theorem gstep_lift_L1 (P : Params T) (hL : T.L = 1) {s : HState T}
    {F : FreeGate (cfg T 0)} {π : MPolicy (cfg T 0)} (hπ : MSampledAdmissible (P.obs 0) π)
    (hclean : ∀ (t : MState (cfg T 0)) (q : Fin (T.n 1)), t.live q = 0 → (P.R 0).mov t q)
    (hb : (view s 0).total ≤ s.peak 0)
    {t' : MState (cfg T 0)} {k l g : Nat}
    (h : GStep F (P.R 0) (P.obs 0) π (P.r 0) (view s 0) t' k l g) :
    ∃ (s' : HState T) (k' l' g' : Nat → Nat), HTrace P s s' k' l' g' ∧ view s' 0 = t' ∧
      k' 0 = k ∧ l' 0 = l ∧ g' 0 = g :=
  gstep_lift P (by omega) hπ hclean hb (upperOK_of_L1 P hL s) h

/-! ## C. A generic chain: per-level bounds compose for any peak-refreshing step relation -/

section Chain

/-- Traces of an arbitrary tagged step relation on hierarchical states, tags summed pointwise. -/
inductive TraceOf (St : HState T → HState T → (Nat → Nat) → (Nat → Nat) → (Nat → Nat) → Prop) :
    HState T → HState T → (Nat → Nat) → (Nat → Nat) → (Nat → Nat) → Prop
  | refl (s : HState T) : TraceOf St s s (fun _ => 0) (fun _ => 0) (fun _ => 0)
  | tail {s s' s'' : HState T} {m β f k l g : Nat → Nat} :
      TraceOf St s s' m β f → St s' s'' k l g →
      TraceOf St s s'' (fun j => m j + k j) (fun j => β j + l j) (fun j => f j + g j)

theorem htrace_iff_traceOf (P : Params T) {s s' : HState T} {m β f : Nat → Nat} :
    HTrace P s s' m β f ↔ TraceOf (HStep P) s s' m β f := by
  constructor
  · intro h
    induction h with
    | refl => exact TraceOf.refl _
    | tail _ hstep ih => exact TraceOf.tail ih hstep
  · intro h
    induction h with
    | refl => exact HTrace.refl _
    | tail _ hstep ih => exact HTrace.tail ih hstep

variable {St : HState T → HState T → (Nat → Nat) → (Nat → Nat) → (Nat → Nat) → Prop}

theorem peak_part_of
    (hpeak : ∀ s s' k l g, St s s' k l g → ∀ j, s'.peak j = max (s.peak j) (s'.nrT j))
    {s₀ : HState T} {j : Nat} (hpk : s₀.peak (j+1) = s₀.nrT (j+1))
    (B : HState T → (Nat → Nat) → (Nat → Nat) → Nat)
    (hB : ∀ s s' m β k l g, St s s' k l g →
      B s m β ≤ B s' (fun i => m i + k i) (fun i => β i + l i))
    (hA : ∀ s m β f, TraceOf St s₀ s m β f → s.nrT (j+1) ≤ B s m β)
    {s : HState T} {m β f : Nat → Nat} (ht : TraceOf St s₀ s m β f) : s.peak (j+1) ≤ B s m β := by
  induction ht with
  | refl => rw [hpk]; exact hA _ _ _ _ (TraceOf.refl _)
  | tail hpre hstep ih =>
    rw [hpeak _ _ _ _ _ hstep]
    exact max_le (le_trans ih (hB _ _ _ _ _ _ _ hstep)) (hA _ _ _ _ (TraceOf.tail hpre hstep))

theorem chainBound_mono_of (P : Params T) (s₀ : HState T) {s s' : HState T}
    (hp : s.peak 0 ≤ s'.peak 0) (m β k l : Nat → Nat) (j : Nat) :
    chainBound P s₀ s m β j ≤ chainBound P s₀ s' (fun i => m i + k i) (fun i => β i + l i) j := by
  induction j with
  | zero =>
    simp only [chainBound]
    have := ceil_div_mono (r := P.r 0) hp
    omega
  | succ j ih =>
    simp only [chainBound]
    have := ceil_div_mono (r := P.r (j+1)) ih
    omega

/-- **The chain from the per-level bound**, for any step relation that refreshes the peaks as
`next` does and any start state `s₀` from which the per-level bound holds along every trace. -/
theorem chain_of_level (P : Params T)
    (hpeak : ∀ s s' k l g, St s s' k l g → ∀ j, s'.peak j = max (s.peak j) (s'.nrT j))
    {s₀ : HState T} (hpk : ∀ j, j + 1 < T.L → s₀.peak (j+1) = s₀.nrT (j+1))
    (hlevel : ∀ j, j < T.L → ∀ (s : HState T) (m β f : Nat → Nat), TraceOf St s₀ s m β f →
      s.nrT (j+1) ≤ s₀.nrT (j+1) + (s.peak j + P.r j - 1) / P.r j + m j + β j) :
    ∀ j, j < T.L → ∀ (s : HState T) (m β f : Nat → Nat), TraceOf St s₀ s m β f →
      s.nrT (j+1) ≤ chainBound P s₀ s m β j ∧
      (j + 1 < T.L → s.peak (j+1) ≤ chainBound P s₀ s m β j) := by
  have hmono : ∀ s s' k l g, St s s' k l g → s.peak 0 ≤ s'.peak 0 := by
    intro s s' k l g h
    rw [hpeak _ _ _ _ _ h 0]; exact le_max_left _ _
  intro j
  induction j with
  | zero =>
    intro hj
    have hA : ∀ (s : HState T) (m β f : Nat → Nat), TraceOf St s₀ s m β f →
        s.nrT 1 ≤ chainBound P s₀ s m β 0 :=
      fun s m β f ht => hlevel 0 hj s m β f ht
    intro s m β f ht
    refine ⟨hA s m β f ht, fun hj1 => ?_⟩
    exact peak_part_of hpeak (hpk 0 hj1) (fun s m β => chainBound P s₀ s m β 0)
      (fun s s' m β k l g h => chainBound_mono_of P s₀ (hmono _ _ _ _ _ h) m β k l 0) hA ht
  | succ j ih =>
    intro hj
    have ih' := ih (Nat.lt_of_succ_lt hj)
    have hA : ∀ (s : HState T) (m β f : Nat → Nat), TraceOf St s₀ s m β f →
        s.nrT (j+1+1) ≤ chainBound P s₀ s m β (j+1) := by
      intro s m β f ht
      have h1 := hlevel (j+1) hj s m β f ht
      have h2 := (ih' s m β f ht).2 hj
      have h3 := ceil_div_mono (r := P.r (j+1)) h2
      simp only [chainBound]
      omega
    intro s m β f ht
    refine ⟨hA s m β f ht, fun hj1 => ?_⟩
    exact peak_part_of hpeak (hpk (j+1) hj1) (fun s m β => chainBound P s₀ s m β (j+1))
      (fun s s' m β k l g h => chainBound_mono_of P s₀ (hmono _ _ _ _ _ h) m β k l (j+1)) hA ht

/-- **The closed form from the per-level bound.** -/
theorem closed_of_level (P : Params T) (hr : ∀ j, 0 < P.r j)
    (hpeak : ∀ s s' k l g, St s s' k l g → ∀ j, s'.peak j = max (s.peak j) (s'.nrT j))
    {s₀ : HState T} (hpk : ∀ j, j + 1 < T.L → s₀.peak (j+1) = s₀.nrT (j+1))
    (hlevel : ∀ j, j < T.L → ∀ (s : HState T) (m β f : Nat → Nat), TraceOf St s₀ s m β f →
      s.nrT (j+1) ≤ s₀.nrT (j+1) + (s.peak j + P.r j - 1) / P.r j + m j + β j)
    {s : HState T} {m β f : Nat → Nat} (ht : TraceOf St s₀ s m β f) {j : Nat} (hj : j < T.L) :
    s.nrT (j+1) ≤ s₀.nrT (j+1) + (s.peak 0 + rprod P j - 1) / rprod P j
      + (∑ i ∈ Finset.range j, (s₀.nrT (i+1) + m i + β i)) + m j + β j :=
  le_trans (chain_of_level P hpeak hpk hlevel j hj s m β f ht).1
    (chainBound_le_closed P hr s₀ s m β j)

end Chain

/-! ## B. Zone-boundary units as boot taint -/

/-- The boundary (partial) units at level `j` for a set `E` of edge pages: the level-`j`
ancestors of the edge pages — one per level per edge. -/
def boundary (T : Tree) (E : Finset (Fin (T.n 0))) (j : Nat) : Finset (Fin (T.n j)) :=
  E.image (anc T j)

/-- **At most one boundary unit per level per edge.** -/
theorem boundary_card_le (E : Finset (Fin (T.n 0))) (j : Nat) :
    (boundary T E j).card ≤ E.card := Finset.card_image_le

theorem mem_boundary {E : Finset (Fin (T.n 0))} {j : Nat} {u : Fin (T.n j)} :
    u ∈ boundary T E j ↔ ∃ e ∈ E, anc T j e = u := by
  simp [boundary]

/-- The parent of a boundary unit is a boundary unit. -/
theorem boundary_par {E : Finset (Fin (T.n 0))} {j : Nat} {u : Fin (T.n j)}
    (h : u ∈ boundary T E j) : T.par j u ∈ boundary T E (j+1) := by
  obtain ⟨e, he, rfl⟩ := mem_boundary.1 h
  exact mem_boundary.2 ⟨e, he, rfl⟩

/-- While the edge pages are non-movable, every boundary unit is tainted. -/
theorem boundary_tainted {s : HState T} {E : Finset (Fin (T.n 0))}
    (hE : ∀ e ∈ E, s.c e = .nm) {j : Nat} {u : Fin (T.n j)} (h : u ∈ boundary T E j) :
    s.tainted j u := by
  obtain ⟨e, he, rfl⟩ := mem_boundary.1 h
  exact ⟨e, rfl, hE e he⟩

/-- Interior boot taint at level `j`: the tainted level-`j` units that are not boundary units. -/
def interior (s₀ : HState T) (E : Finset (Fin (T.n 0))) (j : Nat) : Nat :=
  ((Finset.univ.filter (s₀.tainted j)) \ boundary T E j).card

/-- boot = interior boot taint + boundary units. -/
theorem nrT_eq_interior_add_boundary {s₀ : HState T} {E : Finset (Fin (T.n 0))}
    (hE : ∀ e ∈ E, s₀.c e = .nm) (j : Nat) :
    s₀.nrT j = interior s₀ E j + (boundary T E j).card := by
  have hsub : boundary T E j ⊆ Finset.univ.filter (s₀.tainted j) := fun u hu =>
    Finset.mem_filter.2 ⟨Finset.mem_univ _, boundary_tainted hE hu⟩
  unfold HState.nrT interior
  exact (Finset.card_sdiff_add_card_eq_card hsub).symm

/-- boot ≤ interior boot taint + number of edges. -/
theorem nrT_le_interior_add_edges {s₀ : HState T} {E : Finset (Fin (T.n 0))}
    (hE : ∀ e ∈ E, s₀.c e = .nm) (j : Nat) : s₀.nrT j ≤ interior s₀ E j + E.card := by
  have := nrT_eq_interior_add_boundary hE j
  have := boundary_card_le (T := T) E j
  omega

/-- An admissible start state with boundary units: the edge pages are non-movable (so the
boundary units are tainted at every level), the peaks cover the current counts, and every
tainted *interior* unit is within its reserve.  Boundary units are exempt from the reserve. -/
structure BStart (P : Params T) (E : Finset (Fin (T.n 0))) (s₀ : HState T) : Prop where
  edge_nm : ∀ e ∈ E, s₀.c e = .nm
  peak_ge : ∀ j, j < T.L → s₀.nrT j ≤ s₀.peak j
  reserve : ∀ j, j < T.L → ∀ p, 0 < s₀.live j p → p ∉ boundary T E (j+1) →
    s₀.mov j p + P.r j ≤ T.K j

/-- `Start` is the special case in which the boundary units keep the reserve too. -/
theorem bstart_of_start (P : Params T) {E : Finset (Fin (T.n 0))} {s₀ : HState T}
    (h : Start P s₀) (hE : ∀ e ∈ E, s₀.c e = .nm) : BStart P E s₀ :=
  ⟨hE, h.peak_ge, fun j hj p hp _ => h.reserve j hj p hp⟩

theorem start_of_bstart_empty (P : Params T) {s₀ : HState T} (h : BStart P ∅ s₀) : Start P s₀ :=
  ⟨h.peak_ge, fun j hj p hp => h.reserve j hj p hp (by simp [boundary])⟩

/-- The invariant at a `BStart` state: the interior boot taint in the boot term, the boundary
units in the breach budget. -/
theorem bstart_hinv (P : Params T) {E : Finset (Fin (T.n 0))} {s₀ : HState T}
    (h : BStart P E s₀) :
    HInv P (fun j => interior s₀ E (j+1)) (fun _ => 0) (fun j => (boundary T E (j+1)).card) s₀ := by
  intro j hj
  refine ⟨⟨fun p => s₀.live_add_mov_le hj p, ?_⟩, ?_, Or.inl ?_⟩
  · rw [view_total]; exact h.peak_ge j hj
  · apply Finset.card_le_card
    intro p hp
    simp only [breached, Finset.mem_filter, Finset.mem_univ, true_and] at hp
    by_contra hnb
    have := h.reserve j hj p hp.1 hnb
    have h2 : T.K j < s₀.mov j p + P.r j := hp.2
    omega
  · rw [view_nrTainted, nrT_eq_interior_add_boundary h.edge_nm (j+1)]
    show _ ≤ interior s₀ E (j+1) + 0 + (boundary T E (j+1)).card
    omega

/-- The invariant along a trace from a state that already carries miss and breach budgets. -/
theorem htrace_hinv_from (P : Params T) {boot m₀ β₀ : Nat → Nat} {s₀ s : HState T}
    {m β f : Nat → Nat} (h0 : HInv P boot m₀ β₀ s₀) (ht : HTrace P s₀ s m β f) :
    HInv P boot (fun j => m₀ j + m j) (fun j => β₀ j + β j) s := by
  induction ht with
  | refl => intro j hj; simpa using h0 j hj
  | tail _ hstep ih =>
    intro j hj
    have := (hstep_hinv P ih hstep) j hj
    simpa [Nat.add_assoc] using this

/-- **The per-level bound with boundary units in boot.**  From a `BStart` state, along any
trace, at every level: tainted_{j+1} ≤ boot_{j+1} + ⌈peak_j / r_j⌉ + misses_j + breaches_j,
where boot_{j+1} counts the boundary units (`nrT_eq_interior_add_boundary`) — and the boundary
units need not be within the reserve. -/
theorem taint_bound_level_boundary (P : Params T) (hr : ∀ j, 0 < P.r j)
    {E : Finset (Fin (T.n 0))} {s₀ s : HState T} {m β f : Nat → Nat}
    (h0 : BStart P E s₀) (ht : HTrace P s₀ s m β f) {j : Nat} (hj : j < T.L) :
    s.nrT (j+1) ≤ s₀.nrT (j+1) + (s.peak j + P.r j - 1) / P.r j + m j + β j := by
  obtain ⟨_, _, hc⟩ := htrace_hinv_from P (bstart_hinv P h0) ht j hj
  have := le_add_ceil (hr j) hc
  rw [view_nrTainted] at this
  simp only [view_peak] at this
  have := nrT_eq_interior_add_boundary h0.edge_nm (j+1)
  omega

/-- The same with the count bound: boot_{j+1} ≤ interior boot taint + number of edges. -/
theorem taint_bound_level_edges (P : Params T) (hr : ∀ j, 0 < P.r j)
    {E : Finset (Fin (T.n 0))} {s₀ s : HState T} {m β f : Nat → Nat}
    (h0 : BStart P E s₀) (ht : HTrace P s₀ s m β f) {j : Nat} (hj : j < T.L) :
    s.nrT (j+1) ≤ interior s₀ E (j+1) + E.card + (s.peak j + P.r j - 1) / P.r j + m j + β j := by
  have := taint_bound_level_boundary P hr h0 ht hj
  have := nrT_le_interior_add_edges h0.edge_nm (j+1)
  omega

/-- The chain of per-level bounds from a `BStart` state. -/
theorem taint_bound_chain_boundary (P : Params T) (hr : ∀ j, 0 < P.r j)
    {E : Finset (Fin (T.n 0))} {s₀ s : HState T} {m β f : Nat → Nat}
    (h0 : BStart P E s₀) (hpk : ∀ j, j + 1 < T.L → s₀.peak (j+1) = s₀.nrT (j+1))
    (ht : HTrace P s₀ s m β f) {j : Nat} (hj : j < T.L) :
    s.nrT (j+1) ≤ chainBound P s₀ s m β j :=
  (chain_of_level (St := HStep P) P (fun _ _ _ _ _ h j => hstep_peak_eq h j) hpk
    (fun _ hj _ _ _ _ ht => taint_bound_level_boundary P hr h0 ((htrace_iff_traceOf P).2 ht) hj)
    j hj s m β f ((htrace_iff_traceOf P).1 ht)).1

/-- **The closed form with boundary units in boot.** -/
theorem taint_bound_closed_boundary (P : Params T) (hr : ∀ j, 0 < P.r j)
    {E : Finset (Fin (T.n 0))} {s₀ s : HState T} {m β f : Nat → Nat}
    (h0 : BStart P E s₀) (hpk : ∀ j, j + 1 < T.L → s₀.peak (j+1) = s₀.nrT (j+1))
    (ht : HTrace P s₀ s m β f) {j : Nat} (hj : j < T.L) :
    s.nrT (j+1) ≤ s₀.nrT (j+1) + (s.peak 0 + rprod P j - 1) / rprod P j
      + (∑ i ∈ Finset.range j, (s₀.nrT (i+1) + m i + β i)) + m j + β j :=
  le_trans (taint_bound_chain_boundary P hr h0 hpk ht hj) (chainBound_le_closed P hr s₀ s m β j)

/-- **The closed form with the count bound**: every level's boot is its interior boot taint plus
at most one boundary unit per edge. -/
theorem taint_bound_closed_edges (P : Params T) (hr : ∀ j, 0 < P.r j)
    {E : Finset (Fin (T.n 0))} {s₀ s : HState T} {m β f : Nat → Nat}
    (h0 : BStart P E s₀) (hpk : ∀ j, j + 1 < T.L → s₀.peak (j+1) = s₀.nrT (j+1))
    (ht : HTrace P s₀ s m β f) {j : Nat} (hj : j < T.L) :
    s.nrT (j+1) ≤ interior s₀ E (j+1) + E.card + (s.peak 0 + rprod P j - 1) / rprod P j
      + (∑ i ∈ Finset.range j, (interior s₀ E (i+1) + E.card + m i + β i)) + m j + β j := by
  have h1 := taint_bound_closed_boundary P hr h0 hpk ht hj
  have h2 := nrT_le_interior_add_edges h0.edge_nm (j+1)
  have h3 : (∑ i ∈ Finset.range j, (s₀.nrT (i+1) + m i + β i))
      ≤ ∑ i ∈ Finset.range j, (interior s₀ E (i+1) + E.card + m i + β i) := by
    apply Finset.sum_le_sum
    intro i _
    have := nrT_le_interior_add_edges h0.edge_nm (i+1)
    omega
  omega

/-- The strict, exact per-level bound with boundary units in boot. -/
theorem taint_bound_strict_exact_boundary {r : Nat → Nat} {obs : (j : Nat) → MOracle (cfg T j)}
    (hr : ∀ j, 0 < r j) (hex : ∀ j, MExact (obs j)) {E : Finset (Fin (T.n 0))}
    {s₀ s : HState T} {m β f : Nat → Nat}
    (h0 : BStart (strict T r obs) E s₀) (ht : HTrace (strict T r obs) s₀ s m β f)
    {j : Nat} (hj : j < T.L) :
    s.nrT (j+1) ≤ s₀.nrT (j+1) + (s.peak j + r j - 1) / r j := by
  have := taint_bound_level_boundary (strict T r obs) hr h0 ht hj
  rw [htrace_exact_misses (hex j) ht, htrace_strict_breaches ht j hj] at this
  simpa using this

/-- **The strict, exact closed form with boundary units**: with no interior boot taint below
level `j`, tainted_{j+1} ≤ interior_{j+1} + (j+1)·|E| + ⌈peak_pages / (r_0 ⋯ r_j)⌉. -/
theorem taint_bound_strict_product_edges {r : Nat → Nat} {obs : (j : Nat) → MOracle (cfg T j)}
    (hr : ∀ j, 0 < r j) (hex : ∀ j, MExact (obs j)) {E : Finset (Fin (T.n 0))}
    {s₀ s : HState T} {m β f : Nat → Nat}
    (h0 : BStart (strict T r obs) E s₀)
    (hpk : ∀ j, j + 1 < T.L → s₀.peak (j+1) = s₀.nrT (j+1))
    (ht : HTrace (strict T r obs) s₀ s m β f) {j : Nat} (hj : j < T.L)
    (hb : ∀ i, i < j → interior s₀ E (i+1) = 0) :
    s.nrT (j+1) ≤ interior s₀ E (j+1) + (j + 1) * E.card
      + (s.peak 0 + rprod (strict T r obs) j - 1) / rprod (strict T r obs) j := by
  have h1 := taint_bound_closed_edges (strict T r obs) hr h0 hpk ht hj
  have h2 : (∑ i ∈ Finset.range j, (interior s₀ E (i+1) + E.card + m i + β i))
      = j * E.card := by
    rw [Finset.sum_congr rfl (g := fun _ => E.card)]
    · simp
    · intro i hi
      have hi' := Finset.mem_range.1 hi
      rw [hb i hi', htrace_exact_misses (hex i) ht, htrace_strict_breaches ht i (by omega)]
      simp
  rw [h2, htrace_exact_misses (hex j) ht, htrace_strict_breaches ht j hj] at h1
  have h3 : (j + 1) * E.card = j * E.card + E.card := by ring
  omega

/-! ### The padded start state -/

/-- The start state obtained from an interior state by marking the edge pages non-movable; its
peaks are its current counts (a boot state). -/
def pad (s : HState T) (E : Finset (Fin (T.n 0))) : HState T :=
  ⟨fun ℓ => if ℓ ∈ E then .nm else s.c ℓ,
   fun j => HState.nrT (T := T) ⟨fun ℓ => if ℓ ∈ E then .nm else s.c ℓ, s.peak⟩ j⟩

theorem pad_c (s : HState T) (E : Finset (Fin (T.n 0))) (ℓ : Fin (T.n 0)) :
    (pad s E).c ℓ = if ℓ ∈ E then .nm else s.c ℓ := rfl

theorem pad_peak (s : HState T) (E : Finset (Fin (T.n 0))) (j : Nat) :
    (pad s E).peak j = (pad s E).nrT j := rfl

/-- The tainted units of the padded state: those of the interior state, and the boundary units. -/
theorem pad_tainted_iff (s : HState T) (E : Finset (Fin (T.n 0))) (j : Nat) (u : Fin (T.n j)) :
    (pad s E).tainted j u ↔ s.tainted j u ∨ u ∈ boundary T E j := by
  constructor
  · rintro ⟨ℓ, h1, h2⟩
    rw [pad_c] at h2
    by_cases he : ℓ ∈ E
    · exact Or.inr (mem_boundary.2 ⟨ℓ, he, h1⟩)
    · simp only [he, ↓reduceIte] at h2; exact Or.inl ⟨ℓ, h1, h2⟩
  · rintro (⟨ℓ, h1, h2⟩ | h)
    · refine ⟨ℓ, h1, ?_⟩
      rw [pad_c]; split_ifs
      · rfl
      · exact h2
    · exact boundary_tainted (fun e he => by simp [pad_c, he]) h

/-- **The boot counts rise by at most the boundary count** — at most one per level per edge. -/
theorem pad_nrT_le (s : HState T) (E : Finset (Fin (T.n 0))) (j : Nat) :
    (pad s E).nrT j ≤ s.nrT j + (boundary T E j).card := by
  unfold HState.nrT
  have hsub : Finset.univ.filter ((pad s E).tainted j)
      ⊆ Finset.univ.filter (s.tainted j) ∪ boundary T E j := by
    intro u hu
    rcases (pad_tainted_iff s E j u).1 (Finset.mem_filter.1 hu).2 with h | h
    · exact Finset.mem_union_left _ (Finset.mem_filter.2 ⟨Finset.mem_univ _, h⟩)
    · exact Finset.mem_union_right _ h
  exact le_trans (Finset.card_le_card hsub) (Finset.card_union_le _ _)

theorem pad_nrT_le_edges (s : HState T) (E : Finset (Fin (T.n 0))) (j : Nat) :
    (pad s E).nrT j ≤ s.nrT j + E.card :=
  le_trans (pad_nrT_le s E j) (Nat.add_le_add_left (boundary_card_le E j) _)

/-- Padding does not add mixed children. -/
theorem pad_mov_le (s : HState T) (E : Finset (Fin (T.n 0))) (j : Nat) (p : Fin (T.n (j+1))) :
    (pad s E).mov j p ≤ s.mov j p := by
  unfold HState.mov
  apply Finset.card_le_card
  intro v hv
  obtain ⟨hv1, hnt, hnw⟩ := Finset.mem_filter.1 hv
  refine Finset.mem_filter.2 ⟨hv1, fun ht => hnt ((pad_tainted_iff s E j v).2 (Or.inl ht)), ?_⟩
  intro hw
  apply hnw
  intro ℓ hℓ
  rw [pad_c]
  split_ifs with he
  · exact absurd ((pad_tainted_iff s E j v).2 (Or.inr (mem_boundary.2 ⟨ℓ, he, hℓ⟩))) hnt
  · exact hw ℓ hℓ

/-- If the interior state keeps its tainted units within their reserves, the padded state is an
admissible start with boundary units. -/
theorem pad_bstart (P : Params T) (s : HState T) (E : Finset (Fin (T.n 0)))
    (hres : ∀ j, j < T.L → ∀ p, 0 < s.live j p → s.mov j p + P.r j ≤ T.K j) :
    BStart P E (pad s E) := by
  refine ⟨fun e he => by simp [pad_c, he], fun j _ => le_of_eq (pad_peak s E j).symm, ?_⟩
  intro j hj p hp hnb
  have ht : s.tainted (j+1) p := by
    rcases (pad_tainted_iff s E (j+1) p).1 (((pad s E).live_pos_iff j p).1 hp) with h | h
    · exact h
    · exact absurd h hnb
  have := hres j hj p ((s.live_pos_iff j p).2 ht)
  have := pad_mov_le s E j p
  omega

/-- **The `Start` state lemma**: if moreover the boundary units themselves have `r` free
children, the padded state satisfies `Start` — with the boot counts raised by at most the
boundary count (`pad_nrT_le`). -/
theorem pad_start (P : Params T) (s : HState T) (E : Finset (Fin (T.n 0)))
    (hres : ∀ j, j < T.L → ∀ p, 0 < s.live j p → s.mov j p + P.r j ≤ T.K j)
    (hbd : ∀ j, j < T.L → ∀ p, p ∈ boundary T E (j+1) → s.mov j p + P.r j ≤ T.K j) :
    Start P (pad s E) := by
  refine ⟨fun j _ => le_of_eq (pad_peak s E j).symm, ?_⟩
  intro j hj p hp
  have hm := pad_mov_le s E j p
  rcases (pad_tainted_iff s E (j+1) p).1 (((pad s E).live_pos_iff j p).1 hp) with h | h
  · have := hres j hj p ((s.live_pos_iff j p).2 h); omega
  · have := hbd j hj p h; omega

/-- **The per-level bound from a padded start**: tainted_{j+1} ≤ boot_{j+1}(interior state)
+ |E| + ⌈peak_j / r_j⌉ + misses_j + breaches_j. -/
theorem taint_bound_level_pad (P : Params T) (hr : ∀ j, 0 < P.r j) (s₀ : HState T)
    (E : Finset (Fin (T.n 0)))
    (hres : ∀ j, j < T.L → ∀ p, 0 < s₀.live j p → s₀.mov j p + P.r j ≤ T.K j)
    {s : HState T} {m β f : Nat → Nat} (ht : HTrace P (pad s₀ E) s m β f) {j : Nat}
    (hj : j < T.L) :
    s.nrT (j+1) ≤ s₀.nrT (j+1) + E.card + (s.peak j + P.r j - 1) / P.r j + m j + β j := by
  have := taint_bound_level_boundary P hr (pad_bstart P s₀ E hres) ht hj
  have := pad_nrT_le_edges s₀ E (j+1)
  omega

end Hierarchy
end MMSpecs
