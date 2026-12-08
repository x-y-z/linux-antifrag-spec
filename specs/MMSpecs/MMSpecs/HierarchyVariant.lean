/-
# Spec 25, follow-ups (c) — the finer free count: "clean and within its own reserve"

The study's object is a bounded anti-fragmentation mechanism: a contract between the allocator
and the placement policy and the bound tainted ≤ boot + ⌈peak/r⌉ + misses + breaches, proved at
every level of a nest of contiguity units in `Hierarchy`.  There a child counts as *free* for its
parent's reserve only when it is wholly free (`findings/25` §1 choice 1).  This file does the
finer variant of §4.2: a child counts as free when it is **clean and within its own reserve**,
so that a claim may open a unit that already holds movable content below it, and wholly free
units are saved for the allocations that need them.

**Model.**  `vfree r s j u` (by recursion on the level): a page is v-free when it is free; a
level-`(j+1)` unit is v-free when it is clean and at most `K j − r j` of its children are
*v-mixed* (clean and not v-free).  `vmov` counts the v-mixed children, and the **variant view**
`vview r s j` is the one-level state with `live` = tainted children, `mov` = v-mixed children.
At level 0 it is the original view (`vview_zero`); above, it counts fewer children as occupied
(`vmov_le_mov`, since wholly free ⟹ v-free, `whollyFree_vfree`).

**Steps** (`VStep`) are `Hierarchy.HStep` with `whollyFree` ↦ `vfree`, `mixed` ↦ `vmixed`,
`view` ↦ `vview`, and one real difference, in `allocMov`: the parent's `mov` rule is checked at
level `j` — and the breach tag charged — not when the page lands in a wholly free level-`j`
ancestor but when the landing **flips** the ancestor from v-free to v-mixed, i.e. takes it over
its own reserve.

**Proved.**
* The per-level simulation, constructor by constructor (`vginv_allocNM`, `vginv_allocMov`,
  `vginv_freeMov`, `vginv_freeNM`): at each level the variant view stutters or makes the same
  `GStep`s as before (`alloc`; `allocMov` on a flip; `freeMov` on a flip back; `freeNM`, or
  `freeNM; allocMov` for the mixed relabel), so `Combined.ginv_step` applies unchanged.  The
  `live` half is reused from `Hierarchy`; the `mov` half is re-proved for `vmov` (locality
  `vfree_next_ne` by induction on the level; monotonicity `vfree_mono` — a movable page leaving
  never un-frees a unit, one arriving never frees one).
* `vstep_vinv`, `vtrace_vinv`, `vstart_vinv`: the same invariant (`VInv` = `GInv` of the variant
  view at every tracked level) is inductive.
* `taint_bound_level_variant`: **the same per-level bound**,
  tainted_{j+1} ≤ boot_{j+1} + ⌈peak_j / r_j⌉ + misses_j + breaches_j, with misses and breaches
  counted on the variant view; `taint_bound_chain_variant`, `taint_bound_closed_variant`,
  `taint_bound_product_variant`: the chain, the closed form and the product form (through the
  generic `chain_of_level` of `HierarchyFollowups`); `vstep_strict_breaches`,
  `vstep_exact_misses`, `taint_bound_strict_exact_variant`, `taint_bound_strict_product_variant`:
  both error terms vanish under the strict rules and exact indexes.
* `start_vstart`: every admissible start of the original contract is one of the variant.
* **Where the breach accounting differs** (the analogue of `findings/11` §3.2 one level down):
  `vflip_zero` — at level 0 every movable landing flips its page, as before;
  `vflip_succ_iff` — a movable landing flips the level-`(j+1)` ancestor (and is checked against,
  and may breach, the level-`(j+2)` unit's reserve) iff the ancestor is clean, sits *exactly* at
  its own reserve, and the landing flips the level-`j` ancestor below;
  `no_vflip_of_whollyFree` — hence the first landing in a wholly free unit, the only landing the
  original contract checks at that level, is *not* checked in the variant when `r j < K j`;
  `vflip_not_whollyFree` — and the landing the variant does check falls in a unit that already
  holds `K j − r j` occupied children, hence not a wholly free one: a landing the original
  contract never checks at that level.
  `Two.variant_breach_moves` (`decide`-checked, the eight-page nest of `Hierarchy.Two` under the
  escape rule): the first movable page into the last v-free unit of a tainted top is charged at
  level 1 by the original contract and not by the variant; the second, which takes that unit
  over its own reserve, is the variant's level-1 breach.

**Not proved.**  `VStep` is not shown to refine or be refined by `HStep` (the two step relations
allow different placements; only the start states are compared).  The hook contract on paths,
the liveness of `HierarchyLiveness` and the converse lifting are not redone for the variant
view; counter-models showing the variant's miss and breach terms are tight are not given beyond
`Two.variant_breach_moves`.  The claim rule of the variant is still "every clean ancestor is
(v-)free": opening a v-mixed unit is not a step.
-/
import MMSpecs.HierarchyFollowups

namespace MMSpecs
namespace Hierarchy

open Patchsets.BinModel Proposal ModelGaps ModelGaps.MovableSide ModelGaps.Combined
open Refinement (pickIf pickIf_admissible pickIf_eq ginv_mono)

variable {T : Tree}

/-! ## 1. The finer free notion -/

/-- "Free for the parent's reserve", finer variant: a page is v-free when free; a
level-`(j+1)` unit is v-free when it is clean and within its own reserve — at most `K j − r j`
of its children are clean and not v-free. -/
def vfreeB (r : Nat → Nat) (s : HState T) : (j : Nat) → Fin (T.n j) → Bool
  | 0, ℓ => decide (s.c ℓ = .free)
  | j+1, u => !decide (s.tainted (j+1) u) &&
      decide (((fiber T j u).filter
        (fun v => (!decide (s.tainted j v) && !vfreeB r s j v) = true)).card + r j ≤ T.K j)

/-- Clean and within its own reserve. -/
def HState.vfree (s : HState T) (r : Nat → Nat) (j : Nat) (u : Fin (T.n j)) : Prop :=
  vfreeB r s j u = true

/-- Clean, but over its own reserve: the variant's "mixed". -/
def HState.vmixed (s : HState T) (r : Nat → Nat) (j : Nat) (u : Fin (T.n j)) : Prop :=
  ¬ s.tainted j u ∧ ¬ s.vfree r j u

instance (s : HState T) (r : Nat → Nat) (j : Nat) (u : Fin (T.n j)) : Decidable (s.vfree r j u) := by
  unfold HState.vfree; infer_instance
instance (s : HState T) (r : Nat → Nat) (j : Nat) (u : Fin (T.n j)) : Decidable (s.vmixed r j u) := by
  unfold HState.vmixed; infer_instance

/-- V-mixed children of a level-`(j+1)` unit. -/
def HState.vmov (s : HState T) (r : Nat → Nat) (j : Nat) (p : Fin (T.n (j+1))) : Nat :=
  ((fiber T j p).filter (s.vmixed r j)).card

theorem vfree_zero_iff (s : HState T) (r : Nat → Nat) (ℓ : Fin (T.n 0)) :
    s.vfree r 0 ℓ ↔ s.c ℓ = .free := by
  simp [HState.vfree, vfreeB]

theorem vfree_succ_iff (s : HState T) (r : Nat → Nat) (j : Nat) (u : Fin (T.n (j+1))) :
    s.vfree r (j+1) u ↔ ¬ s.tainted (j+1) u ∧ s.vmov r j u + r j ≤ T.K j := by
  have hf : ∀ v, ((!decide (s.tainted j v) && !vfreeB r s j v) = true) ↔ s.vmixed r j v := by
    intro v; simp [HState.vmixed, HState.vfree]
  show (!decide (s.tainted (j+1) u) &&
      decide (((fiber T j u).filter
        (fun v => (!decide (s.tainted j v) && !vfreeB r s j v) = true)).card + r j ≤ T.K j)) = true
    ↔ _
  rw [Finset.filter_congr (fun v _ => hf v)]
  simp [HState.vmov]

theorem vfree_not_tainted (s : HState T) (r : Nat → Nat) :
    ∀ (j : Nat) (u : Fin (T.n j)), s.vfree r j u → ¬ s.tainted j u
  | 0, ℓ, h => by
    rw [vfree_zero_iff] at h
    rw [s.tainted_zero_iff, h]; decide
  | _+1, u, h => ((vfree_succ_iff s r _ u).1 h).1

/-- Wholly free units are v-free (when no reserve exceeds its fan-out). -/
theorem whollyFree_vfree (s : HState T) {r : Nat → Nat} (hr : ∀ i, r i ≤ T.K i) :
    ∀ (j : Nat) (u : Fin (T.n j)), s.whollyFree j u → s.vfree r j u := by
  intro j
  induction j with
  | zero => intro u h; exact (vfree_zero_iff s r u).2 ((s.whollyFree_zero_iff u).1 h)
  | succ j ih =>
    intro u h
    rw [vfree_succ_iff]
    refine ⟨s.whollyFree_not_tainted h, ?_⟩
    have h0 : s.vmov r j u = 0 := by
      unfold HState.vmov
      rw [Finset.card_eq_zero, Finset.filter_eq_empty_iff]
      intro v hv hm
      exact hm.2 (ih v ((s.whollyFree_succ_iff j u).1 h v (mem_fiber.1 hv)))
    rw [h0]; have := hr j; omega

theorem vmixed_mixed (s : HState T) {r : Nat → Nat} (hr : ∀ i, r i ≤ T.K i) {j : Nat}
    {u : Fin (T.n j)} (h : s.vmixed r j u) : s.mixed j u :=
  ⟨h.1, fun hw => h.2 (whollyFree_vfree s hr j u hw)⟩

/-- The variant counts fewer children as occupied. -/
theorem vmov_le_mov (s : HState T) {r : Nat → Nat} (hr : ∀ i, r i ≤ T.K i) (j : Nat)
    (p : Fin (T.n (j+1))) : s.vmov r j p ≤ s.mov j p := by
  unfold HState.vmov HState.mov
  apply Finset.card_le_card
  intro v hv
  obtain ⟨h1, h2⟩ := Finset.mem_filter.1 hv
  exact Finset.mem_filter.2 ⟨h1, vmixed_mixed s hr h2⟩

theorem live_add_vmov_le (s : HState T) (r : Nat → Nat) {j : Nat} (hj : j < T.L)
    (p : Fin (T.n (j+1))) : s.live j p + s.vmov r j p ≤ T.K j := by
  unfold HState.live HState.vmov
  rw [← fiber_card' hj p]
  have hdisj : Disjoint ((fiber T j p).filter (s.tainted j)) ((fiber T j p).filter (s.vmixed r j)) := by
    rw [Finset.disjoint_filter]
    intro u _ ht hm; exact hm.1 ht
  rw [← Finset.card_union_of_disjoint hdisj]
  exact Finset.card_le_card (Finset.union_subset (Finset.filter_subset _ _) (Finset.filter_subset _ _))

/-- A v-free child means room in the variant view. -/
theorem live_add_vmov_lt (s : HState T) (r : Nat → Nat) {j : Nat} (hj : j < T.L)
    {p : Fin (T.n (j+1))} {u : Fin (T.n j)} (hu : T.par j u = p) (hf : s.vfree r j u) :
    s.live j p + s.vmov r j p < T.K j := by
  unfold HState.live HState.vmov
  rw [← fiber_card' hj p]
  have hdisj : Disjoint ((fiber T j p).filter (s.tainted j)) ((fiber T j p).filter (s.vmixed r j)) := by
    rw [Finset.disjoint_filter]
    intro u _ ht hm; exact hm.1 ht
  rw [← Finset.card_union_of_disjoint hdisj]
  apply Finset.card_lt_card
  rw [Finset.ssubset_iff_of_subset
    (Finset.union_subset (Finset.filter_subset _ _) (Finset.filter_subset _ _))]
  refine ⟨u, mem_fiber.2 hu, ?_⟩
  simp only [Finset.mem_union, Finset.mem_filter, not_or, not_and]
  exact ⟨fun _ => vfree_not_tainted s r j u hf, fun _ hm => hm.2 hf⟩

theorem vmov_pos_of_child (s : HState T) (r : Nat → Nat) {j : Nat} {p : Fin (T.n (j+1))}
    {u : Fin (T.n j)} (hu : T.par j u = p) (hm : s.vmixed r j u) : 0 < s.vmov r j p := by
  unfold HState.vmov
  apply Finset.card_pos.2
  exact ⟨u, Finset.mem_filter.2 ⟨mem_fiber.2 hu, hm⟩⟩

/-! ## 2. One page changes: what the variant view sees -/

/-- Locality: away from the changed page's ancestor, v-freeness is unchanged. -/
theorem vfree_next_ne (s : HState T) (r : Nat → Nat) (ℓ : Fin (T.n 0)) (v : Content) :
    ∀ (j : Nat) (u : Fin (T.n j)), u ≠ anc T j ℓ →
      ((next s ℓ v).vfree r j u ↔ s.vfree r j u) := by
  intro j
  induction j with
  | zero =>
    intro u hu
    have hu' : u ≠ ℓ := hu
    rw [vfree_zero_iff, vfree_zero_iff, next_c, Function.update_of_ne hu']
  | succ j ih =>
    intro u hu
    rw [vfree_succ_iff, vfree_succ_iff, tainted_next_ne s ℓ v hu]
    have hm : (next s ℓ v).vmov r j u = s.vmov r j u := by
      unfold HState.vmov
      congr 1
      apply Finset.filter_congr
      intro x hx
      have hx' : x ≠ anc T j ℓ := by
        rintro rfl
        exact hu (mem_fiber.1 hx).symm
      unfold HState.vmixed
      rw [tainted_next_ne s ℓ v hx', ih x hx']
    rw [hm]

theorem vmixed_next_ne (s : HState T) (r : Nat → Nat) (ℓ : Fin (T.n 0)) (v : Content) {j : Nat}
    {u : Fin (T.n j)} (hu : u ≠ anc T j ℓ) : (next s ℓ v).vmixed r j u ↔ s.vmixed r j u := by
  unfold HState.vmixed
  rw [tainted_next_ne s ℓ v hu, vfree_next_ne s r ℓ v j u hu]

theorem vmov_next_ne (s : HState T) (r : Nat → Nat) (ℓ : Fin (T.n 0)) (v : Content) {j : Nat}
    {p : Fin (T.n (j+1))} (hp : p ≠ anc T (j+1) ℓ) : (next s ℓ v).vmov r j p = s.vmov r j p := by
  unfold HState.vmov
  congr 1
  apply Finset.filter_congr
  intro u hu
  apply vmixed_next_ne
  rintro rfl
  exact hp (mem_fiber.1 hu).symm

theorem vmov_next_anc (s : HState T) (r : Nat → Nat) (ℓ : Fin (T.n 0)) (v : Content) (j : Nat) :
    (next s ℓ v).vmov r j (anc T (j+1) ℓ) + (if s.vmixed r j (anc T j ℓ) then 1 else 0)
      = s.vmov r j (anc T (j+1) ℓ) + (if (next s ℓ v).vmixed r j (anc T j ℓ) then 1 else 0) := by
  unfold HState.vmov
  apply card_filter_swap (fiber T j (anc T (j+1) ℓ)) (s.vmixed r j) ((next s ℓ v).vmixed r j)
    (anc T j ℓ) (anc_mem_fiber j ℓ)
  intro u _ hu
  exact (vmixed_next_ne s r ℓ v hu).symm

section VShapes

variable (s : HState T) (r : Nat → Nat) (ℓ : Fin (T.n 0)) (v : Content) (j : Nat)

theorem vmov_next_same
    (h : (next s ℓ v).vmixed r j (anc T j ℓ) ↔ s.vmixed r j (anc T j ℓ)) :
    (next s ℓ v).vmov r j = s.vmov r j := by
  funext p
  by_cases hp : p = anc T (j+1) ℓ
  · subst hp
    have := vmov_next_anc s r ℓ v j
    by_cases hm : s.vmixed r j (anc T j ℓ)
    · have hm' := h.2 hm
      simp only [hm, hm', ite_true] at this; omega
    · have hm' : ¬ (next s ℓ v).vmixed r j (anc T j ℓ) := fun h' => hm (h.1 h')
      simp only [hm, hm', ite_false] at this; omega
  · exact vmov_next_ne s r ℓ v hp

theorem vmov_next_succ (h1 : ¬ s.vmixed r j (anc T j ℓ))
    (h2 : (next s ℓ v).vmixed r j (anc T j ℓ)) :
    (next s ℓ v).vmov r j
      = Function.update (s.vmov r j) (anc T (j+1) ℓ) (s.vmov r j (anc T (j+1) ℓ) + 1) := by
  funext p
  by_cases hp : p = anc T (j+1) ℓ
  · subst hp
    rw [Function.update_self]
    have := vmov_next_anc s r ℓ v j
    simp only [h1, h2, ite_true, ite_false] at this; omega
  · rw [Function.update_of_ne hp]; exact vmov_next_ne s r ℓ v hp

theorem vmov_next_pred (h1 : s.vmixed r j (anc T j ℓ))
    (h2 : ¬ (next s ℓ v).vmixed r j (anc T j ℓ)) :
    (next s ℓ v).vmov r j
      = Function.update (s.vmov r j) (anc T (j+1) ℓ) (s.vmov r j (anc T (j+1) ℓ) - 1) := by
  funext p
  by_cases hp : p = anc T (j+1) ℓ
  · subst hp
    rw [Function.update_self]
    have := vmov_next_anc s r ℓ v j
    simp only [h1, h2, ite_true, ite_false] at this; omega
  · rw [Function.update_of_ne hp]; exact vmov_next_ne s r ℓ v hp

end VShapes

/-- Monotonicity: with the same taint and at least the same free pages, v-free units stay
v-free. -/
theorem vfree_mono (r : Nat → Nat) {s s' : HState T}
    (ht : ∀ j u, s'.tainted j u ↔ s.tainted j u) (hc : ∀ ℓ, s.c ℓ = .free → s'.c ℓ = .free) :
    ∀ (j : Nat) (u : Fin (T.n j)), s.vfree r j u → s'.vfree r j u := by
  intro j
  induction j with
  | zero => intro u h; exact (vfree_zero_iff s' r u).2 (hc u ((vfree_zero_iff s r u).1 h))
  | succ j ih =>
    intro u h
    rw [vfree_succ_iff] at h ⊢
    refine ⟨fun h' => h.1 ((ht _ _).1 h'), ?_⟩
    have hle : s'.vmov r j u ≤ s.vmov r j u := by
      unfold HState.vmov
      apply Finset.card_le_card
      intro x hx
      obtain ⟨h1, h2⟩ := Finset.mem_filter.1 hx
      exact Finset.mem_filter.2 ⟨h1, fun h' => h2.1 ((ht j x).2 h'), fun hfx => h2.2 (ih x hfx)⟩
    omega

/-- A movable page leaving never un-frees a unit. -/
theorem vfree_freeMov (s : HState T) (r : Nat → Nat) {ℓ : Fin (T.n 0)} (hc : s.c ℓ = .mov)
    (j : Nat) (u : Fin (T.n j)) (h : s.vfree r j u) : (next s ℓ .free).vfree r j u := by
  refine vfree_mono r (fun i x => tainted_next_iff s ℓ .free (by decide) (by rw [hc]; decide) i x)
    ?_ j u h
  intro x hx
  rw [next_c]
  by_cases e : x = ℓ
  · subst e; simp
  · rw [Function.update_of_ne e]; exact hx

/-- A movable page arriving never frees a unit. -/
theorem vfree_allocMov (s : HState T) (r : Nat → Nat) {ℓ : Fin (T.n 0)} (hc : s.c ℓ = .free)
    (j : Nat) (u : Fin (T.n j)) (h : (next s ℓ .mov).vfree r j u) : s.vfree r j u := by
  refine vfree_mono r
    (fun i x => (tainted_next_iff s ℓ .mov (by decide) (by rw [hc]; decide) i x).symm) ?_ j u h
  intro x hx
  rw [next_c] at hx
  by_cases e : x = ℓ
  · subst e; simp at hx
  · rw [Function.update_of_ne e] at hx; exact hx

/-! ## 3. The variant view and the variant step -/

/-- **The variant view at level `j`**: `mov` counts the children that are clean and over their
own reserve. -/
def vview (r : Nat → Nat) (s : HState T) (j : Nat) : MState (cfg T j) :=
  ⟨s.live j, s.vmov r j, s.peak j⟩

@[simp] theorem vview_live (r : Nat → Nat) (s : HState T) (j : Nat) :
    (vview r s j).live = s.live j := rfl
@[simp] theorem vview_mov (r : Nat → Nat) (s : HState T) (j : Nat) :
    (vview r s j).mov = s.vmov r j := rfl
@[simp] theorem vview_peak (r : Nat → Nat) (s : HState T) (j : Nat) :
    (vview r s j).peak = s.peak j := rfl

theorem vview_total (r : Nat → Nat) (s : HState T) (j : Nat) :
    (vview r s j).total = (view s j).total := rfl

theorem vview_nrTainted (r : Nat → Nat) (s : HState T) (j : Nat) :
    (vview r s j).nrTainted = s.nrT (j+1) := view_nrTainted s j

/-- At level 0 the variant view is the original view: a page is v-free iff free. -/
theorem vview_zero (r : Nat → Nat) (s : HState T) : vview r s 0 = view s 0 := by
  refine mstate_ext rfl ?_ rfl
  funext p
  show s.vmov r 0 p = s.mov 0 p
  unfold HState.vmov HState.mov
  congr 1
  apply Finset.filter_congr
  intro ℓ _
  unfold HState.vmixed HState.mixed
  rw [vfree_zero_iff, s.whollyFree_zero_iff]

/-- The variant view after bin `p` lost one tainted child (first half of a mixed relabel). -/
def vfreeNMView (r : Nat → Nat) (s : HState T) (j : Nat) (p : Fin (T.n (j+1))) :
    MState (cfg T j) :=
  ⟨Function.update (s.live j) p (s.live j p - 1), s.vmov r j, s.peak j⟩

/-- **The variant step.**  `HStep` over the finer free notion: a claim opens v-free units (clean
and within their own reserve, not only wholly free ones); a movable landing is checked at level
`j` when it flips the level-`j` ancestor from v-free to v-mixed. -/
inductive VStep (P : Params T) :
    HState T → HState T → (Nat → Nat) → (Nat → Nat) → (Nat → Nat) → Prop
  | allocNM (s : HState T) (ℓ : Fin (T.n 0)) :
      s.c ℓ = .free →
      (∀ j, j < T.L → ¬ s.tainted j (anc T j ℓ) →
        s.vfree P.r j (anc T j ℓ) ∧ Adm (P.obs j) (vview P.r s j) (anc T (j+1) ℓ) ∧
        (s.live j (anc T (j+1) ℓ) = 0 → (P.R j).openFresh (vview P.r s j) (anc T (j+1) ℓ))) →
      VStep P s (next s ℓ .nm)
        (fun j => if s.tainted j (anc T j ℓ) then 0 else missCost (P.obs j) (vview P.r s j))
        (fun j => if s.tainted j (anc T j ℓ) then 0
                  else openBreach (P.r j) (vview P.r s j) (anc T (j+1) ℓ))
        (fun j => if ¬ s.tainted j (anc T j ℓ) ∧ s.live j (anc T (j+1) ℓ) = 0 then 1 else 0)
  | allocMov (s : HState T) (ℓ : Fin (T.n 0)) :
      s.c ℓ = .free →
      (∀ j, j < T.L → s.vfree P.r j (anc T j ℓ) → (next s ℓ .mov).vmixed P.r j (anc T j ℓ) →
        (P.R j).mov (vview P.r s j) (anc T (j+1) ℓ)) →
      VStep P s (next s ℓ .mov) (fun _ => 0)
        (fun j => if s.vfree P.r j (anc T j ℓ) ∧ (next s ℓ .mov).vmixed P.r j (anc T j ℓ)
                  then movBreach (P.r j) (vview P.r s j) (anc T (j+1) ℓ) else 0)
        (fun _ => 0)
  | freeMov (s : HState T) (ℓ : Fin (T.n 0)) :
      s.c ℓ = .mov →
      VStep P s (next s ℓ .free) (fun _ => 0) (fun _ => 0) (fun _ => 0)
  | freeNM (s : HState T) (ℓ : Fin (T.n 0)) :
      s.c ℓ = .nm →
      (∀ j, j < T.L → (next s ℓ .free).vmixed P.r j (anc T j ℓ) →
        (P.R j).mov (vfreeNMView P.r s j (anc T (j+1) ℓ)) (anc T (j+1) ℓ)) →
      VStep P s (next s ℓ .free) (fun _ => 0)
        (fun j => if (next s ℓ .free).vmixed P.r j (anc T j ℓ)
                  then movBreach (P.r j) (vfreeNMView P.r s j (anc T (j+1) ℓ)) (anc T (j+1) ℓ)
                  else 0)
        (fun _ => 0)

theorem vstep_peak_eq {P : Params T} {s s' : HState T} {k l g : Nat → Nat}
    (h : VStep P s s' k l g) (j : Nat) : s'.peak j = max (s.peak j) (s'.nrT j) := by
  cases h <;> rfl

/-! ## 4. Every level keeps the one-level invariant, on the variant view -/

/-- The variant invariant: `Combined.GInv` of the variant view at every tracked level. -/
def VInv (P : Params T) (boot m β : Nat → Nat) (s : HState T) : Prop :=
  ∀ j, j < T.L → GInv (P.r j) (boot j) (m j) (β j) (vview P.r s j)

theorem vview_ext (r : Nat → Nat) {s s' : HState T} {j : Nat} (hl : s'.live j = s.live j)
    (hm : s'.vmov r j = s.vmov r j) (hpk : s'.peak j = s.peak j) : vview r s' j = vview r s j :=
  mstate_ext hl hm hpk

theorem vginv_allocNM (P : Params T) {s : HState T} {ℓ : Fin (T.n 0)} (_hc : s.c ℓ = .free)
    {j : Nat} (hj : j < T.L) {b m β : Nat}
    (hyp : ¬ s.tainted j (anc T j ℓ) →
      s.vfree P.r j (anc T j ℓ) ∧ Adm (P.obs j) (vview P.r s j) (anc T (j+1) ℓ) ∧
      (s.live j (anc T (j+1) ℓ) = 0 → (P.R j).openFresh (vview P.r s j) (anc T (j+1) ℓ)))
    (hi : GInv (P.r j) b m β (vview P.r s j)) :
    GInv (P.r j) b
      (m + (if s.tainted j (anc T j ℓ) then 0 else missCost (P.obs j) (vview P.r s j)))
      (β + (if s.tainted j (anc T j ℓ) then 0
            else openBreach (P.r j) (vview P.r s j) (anc T (j+1) ℓ)))
      (vview P.r (next s ℓ .nm) j) := by
  have hT' : (next s ℓ .nm).tainted j (anc T j ℓ) := (tainted_next_anc s ℓ .nm j).2 (Or.inl rfl)
  have hM' : ¬ (next s ℓ .nm).vmixed P.r j (anc T j ℓ) := fun h => h.1 hT'
  have hpeak : (view s j).total ≤ s.peak j := hi.1.total_le_peak
  by_cases hT : s.tainted j (anc T j ℓ)
  · have hM : ¬ s.vmixed P.r j (anc T j ℓ) := fun h => h.1 hT
    have hl := live_next_same s ℓ .nm j (by simp [hT, hT'])
    have hm := vmov_next_same s P.r ℓ .nm j (by simp [hM, hM'])
    have htot := total_of_live_eq s (next s ℓ .nm) j hl
    have hpk := next_peak_of_le s ℓ .nm j (by rw [htot]; exact hpeak)
    simp only [hT, ↓reduceIte]
    exact ginv_stutter (vview_ext P.r hl hm hpk) hi
  · obtain ⟨hvf, hadm, hopen⟩ := hyp hT
    have hM : ¬ s.vmixed P.r j (anc T j ℓ) := fun h => h.2 hvf
    have hl := live_next_succ s ℓ .nm j hT hT'
    have hm := vmov_next_same s P.r ℓ .nm j (by simp [hM, hM'])
    have htot := total_of_live_succ s (next s ℓ .nm) j _ hl
    have hpk := next_peak_alloc s ℓ .nm j htot
    have heq : vview P.r (next s ℓ .nm) j =
        ⟨Function.update (vview P.r s j).live (anc T (j+1) ℓ)
           ((vview P.r s j).live (anc T (j+1) ℓ) + 1),
         (vview P.r s j).mov, max (vview P.r s j).peak ((vview P.r s j).total + 1)⟩ :=
      mstate_ext hl hm hpk
    have hlt : (vview P.r s j).live (anc T (j+1) ℓ) + (vview P.r s j).mov (anc T (j+1) ℓ)
        < (cfg T j).K := live_add_vmov_lt s P.r hj rfl hvf
    have hpi : pickIf (P.obs j) (anc T (j+1) ℓ) (vview P.r s j) = some (anc T (j+1) ℓ) :=
      pickIf_eq hadm
    have hstep := GStep.alloc (F := freeAlways) (R := P.R j) (obs := P.obs j)
      (π := pickIf (P.obs j) (anc T (j+1) ℓ)) (r := P.r j) (vview P.r s j) (anc T (j+1) ℓ)
      hpi hlt hopen
    have := ginv_step (pickIf_admissible _ _) hi hstep
    simp only [hT, ↓reduceIte]
    rw [heq]
    exact this

theorem vginv_allocMov (P : Params T) {s : HState T} {ℓ : Fin (T.n 0)} (hc : s.c ℓ = .free)
    {j : Nat} (hj : j < T.L) {b m β : Nat}
    (hyp : s.vfree P.r j (anc T j ℓ) → (next s ℓ .mov).vmixed P.r j (anc T j ℓ) →
      (P.R j).mov (vview P.r s j) (anc T (j+1) ℓ))
    (hi : GInv (P.r j) b m β (vview P.r s j)) :
    GInv (P.r j) b (m + 0)
      (β + (if s.vfree P.r j (anc T j ℓ) ∧ (next s ℓ .mov).vmixed P.r j (anc T j ℓ)
            then movBreach (P.r j) (vview P.r s j) (anc T (j+1) ℓ) else 0))
      (vview P.r (next s ℓ .mov) j) := by
  have hTeq : (next s ℓ .mov).tainted j (anc T j ℓ) ↔ s.tainted j (anc T j ℓ) :=
    tainted_next_anc_of_not_nm s ℓ .mov j (by decide) (by rw [hc]; decide)
  have hpeak : (view s j).total ≤ s.peak j := hi.1.total_le_peak
  have hl := live_next_same s ℓ .mov j hTeq
  have htot := total_of_live_eq s _ j hl
  have hpk := next_peak_of_le s ℓ .mov j (by rw [htot]; exact hpeak)
  by_cases hflip : s.vfree P.r j (anc T j ℓ) ∧ (next s ℓ .mov).vmixed P.r j (anc T j ℓ)
  · obtain ⟨hvf, hM'⟩ := hflip
    have hM : ¬ s.vmixed P.r j (anc T j ℓ) := fun h => h.2 hvf
    have hm := vmov_next_succ s P.r ℓ .mov j hM hM'
    have heq : vview P.r (next s ℓ .mov) j =
        ⟨(vview P.r s j).live,
         Function.update (vview P.r s j).mov (anc T (j+1) ℓ)
           ((vview P.r s j).mov (anc T (j+1) ℓ) + 1),
         (vview P.r s j).peak⟩ := mstate_ext hl hm hpk
    have hlt : (vview P.r s j).live (anc T (j+1) ℓ) + (vview P.r s j).mov (anc T (j+1) ℓ)
        < (cfg T j).K := live_add_vmov_lt s P.r hj rfl hvf
    have hstep := GStep.allocMov (F := freeAlways) (R := P.R j) (obs := P.obs j)
      (π := pickIf (P.obs j) (anc T (j+1) ℓ)) (r := P.r j) (vview P.r s j) (anc T (j+1) ℓ)
      (hyp hvf hM') hlt
    have := ginv_step (pickIf_admissible _ _) hi hstep
    simp only [hvf, hM', and_self, ↓reduceIte]
    rw [heq]
    exact this
  · have hMeq : (next s ℓ .mov).vmixed P.r j (anc T j ℓ) ↔ s.vmixed P.r j (anc T j ℓ) := by
      constructor
      · intro hM'
        exact ⟨fun h => hM'.1 (hTeq.2 h), fun hvf => hflip ⟨hvf, hM'⟩⟩
      · intro hM
        exact ⟨fun h => hM.1 (hTeq.1 h), fun hvf' => hM.2 (vfree_allocMov s P.r hc j _ hvf')⟩
    have hm := vmov_next_same s P.r ℓ .mov j hMeq
    simp only [hflip, ↓reduceIte]
    exact ginv_stutter (vview_ext P.r hl hm hpk) hi

theorem vginv_freeMov (P : Params T) {s : HState T} {ℓ : Fin (T.n 0)} (hc : s.c ℓ = .mov)
    {j : Nat} {b m β : Nat} (hi : GInv (P.r j) b m β (vview P.r s j)) :
    GInv (P.r j) b (m + 0) (β + 0) (vview P.r (next s ℓ .free) j) := by
  have hTeq : (next s ℓ .free).tainted j (anc T j ℓ) ↔ s.tainted j (anc T j ℓ) :=
    tainted_next_anc_of_not_nm s ℓ .free j (by decide) (by rw [hc]; decide)
  have hpeak : (view s j).total ≤ s.peak j := hi.1.total_le_peak
  have hl := live_next_same s ℓ .free j hTeq
  have htot := total_of_live_eq s _ j hl
  have hpk := next_peak_of_le s ℓ .free j (by rw [htot]; exact hpeak)
  have hMM : (next s ℓ .free).vmixed P.r j (anc T j ℓ) → s.vmixed P.r j (anc T j ℓ) := by
    intro hM'
    exact ⟨fun h => hM'.1 (hTeq.2 h), fun hvf => hM'.2 (vfree_freeMov s P.r hc j _ hvf)⟩
  by_cases hM' : (next s ℓ .free).vmixed P.r j (anc T j ℓ)
  · have hm := vmov_next_same s P.r ℓ .free j ⟨fun _ => hMM hM', fun _ => hM'⟩
    exact ginv_stutter (vview_ext P.r hl hm hpk) hi
  · by_cases hM : s.vmixed P.r j (anc T j ℓ)
    · have hm := vmov_next_pred s P.r ℓ .free j hM hM'
      have heq : vview P.r (next s ℓ .free) j =
          ⟨(vview P.r s j).live,
           Function.update (vview P.r s j).mov (anc T (j+1) ℓ)
             ((vview P.r s j).mov (anc T (j+1) ℓ) - 1),
           (vview P.r s j).peak⟩ := mstate_ext hl hm hpk
      have hpos : 0 < (vview P.r s j).mov (anc T (j+1) ℓ) := vmov_pos_of_child s P.r rfl hM
      have hstep := GStep.freeMov (F := freeAlways) (R := P.R j) (obs := P.obs j)
        (π := pickIf (P.obs j) (anc T (j+1) ℓ)) (r := P.r j) (vview P.r s j) (anc T (j+1) ℓ) hpos
      have := ginv_step (pickIf_admissible _ _) hi hstep
      rw [heq]
      exact this
    · have hm := vmov_next_same s P.r ℓ .free j ⟨fun h => absurd h hM', fun h => absurd h hM⟩
      exact ginv_stutter (vview_ext P.r hl hm hpk) hi

theorem vginv_freeNM (P : Params T) {s : HState T} {ℓ : Fin (T.n 0)} (hc : s.c ℓ = .nm)
    {j : Nat} (hj : j < T.L) {b m β : Nat}
    (hyp : (next s ℓ .free).vmixed P.r j (anc T j ℓ) →
      (P.R j).mov (vfreeNMView P.r s j (anc T (j+1) ℓ)) (anc T (j+1) ℓ))
    (hi : GInv (P.r j) b m β (vview P.r s j)) :
    GInv (P.r j) b (m + 0)
      (β + (if (next s ℓ .free).vmixed P.r j (anc T j ℓ)
            then movBreach (P.r j) (vfreeNMView P.r s j (anc T (j+1) ℓ)) (anc T (j+1) ℓ) else 0))
      (vview P.r (next s ℓ .free) j) := by
  have hT : s.tainted j (anc T j ℓ) := ⟨ℓ, rfl, hc⟩
  have hM : ¬ s.vmixed P.r j (anc T j ℓ) := fun h => h.1 hT
  have hpeak : (view s j).total ≤ s.peak j := hi.1.total_le_peak
  by_cases hT' : (next s ℓ .free).tainted j (anc T j ℓ)
  · have hM' : ¬ (next s ℓ .free).vmixed P.r j (anc T j ℓ) := fun h => h.1 hT'
    have hl := live_next_same s ℓ .free j (by simp [hT, hT'])
    have hm := vmov_next_same s P.r ℓ .free j (by simp [hM, hM'])
    have htot := total_of_live_eq s _ j hl
    have hpk := next_peak_of_le s ℓ .free j (by rw [htot]; exact hpeak)
    simp only [hM', ↓reduceIte]
    exact ginv_stutter (vview_ext P.r hl hm hpk) hi
  · have hl := live_next_pred s ℓ .free j hT hT'
    have hpos : 0 < (vview P.r s j).live (anc T (j+1) ℓ) := s.live_pos_of_child rfl hT
    have htot := total_of_live_pred s _ j _ hl hpos
    have hpk := next_peak_of_le s ℓ .free j (by omega)
    have hstep1 := GStep.freeNM (F := freeAlways) (R := P.R j) (obs := P.obs j)
      (π := pickIf (P.obs j) (anc T (j+1) ℓ)) (r := P.r j) (vview P.r s j) (anc T (j+1) ℓ)
      hpos trivial
    have hi1 := ginv_step (pickIf_admissible _ _) hi hstep1
    by_cases hM' : (next s ℓ .free).vmixed P.r j (anc T j ℓ)
    · have hm := vmov_next_succ s P.r ℓ .free j hM hM'
      have heq : vview P.r (next s ℓ .free) j =
          ⟨(vfreeNMView P.r s j (anc T (j+1) ℓ)).live,
           Function.update (vfreeNMView P.r s j (anc T (j+1) ℓ)).mov (anc T (j+1) ℓ)
             ((vfreeNMView P.r s j (anc T (j+1) ℓ)).mov (anc T (j+1) ℓ) + 1),
           (vfreeNMView P.r s j (anc T (j+1) ℓ)).peak⟩ := mstate_ext hl hm hpk
      have hlt : (vfreeNMView P.r s j (anc T (j+1) ℓ)).live (anc T (j+1) ℓ)
          + (vfreeNMView P.r s j (anc T (j+1) ℓ)).mov (anc T (j+1) ℓ) < (cfg T j).K := by
        have h1 : s.live j (anc T (j+1) ℓ) + s.vmov P.r j (anc T (j+1) ℓ) ≤ T.K j :=
          live_add_vmov_le s P.r hj (anc T (j+1) ℓ)
        have h2 : 0 < s.live j (anc T (j+1) ℓ) := hpos
        show Function.update (s.live j) (anc T (j+1) ℓ) (s.live j (anc T (j+1) ℓ) - 1)
            (anc T (j+1) ℓ) + s.vmov P.r j (anc T (j+1) ℓ) < T.K j
        rw [Function.update_self]
        omega
      have hstep2 := GStep.allocMov (F := freeAlways) (R := P.R j) (obs := P.obs j)
        (π := pickIf (P.obs j) (anc T (j+1) ℓ)) (r := P.r j)
        (vfreeNMView P.r s j (anc T (j+1) ℓ)) (anc T (j+1) ℓ) (hyp hM') hlt
      have hi2 := ginv_step (pickIf_admissible _ _) hi1 hstep2
      simp only [hM', ↓reduceIte]
      rw [heq]
      exact hi2
    · have hm := vmov_next_same s P.r ℓ .free j (by simp [hM, hM'])
      have heq : vview P.r (next s ℓ .free) j = vfreeNMView P.r s j (anc T (j+1) ℓ) :=
        mstate_ext hl hm hpk
      simp only [hM', ↓reduceIte]
      rw [heq]
      exact hi1

/-- **Every variant step keeps the invariant at every level.** -/
theorem vstep_vinv (P : Params T) {boot m β k l g : Nat → Nat} {s s' : HState T}
    (hi : VInv P boot m β s) (h : VStep P s s' k l g) :
    VInv P boot (fun j => m j + k j) (fun j => β j + l j) s' := by
  intro j hj
  have hij := hi j hj
  cases h with
  | allocNM ℓ hc hyp => exact vginv_allocNM P hc hj (hyp j hj) hij
  | allocMov ℓ hc hyp => exact vginv_allocMov P hc hj (hyp j hj) hij
  | freeMov ℓ hc => exact vginv_freeMov P hc hij
  | freeNM ℓ hc hyp => exact vginv_freeNM P hc hj (hyp j hj) hij

/-- Variant traces. -/
abbrev VTrace (P : Params T) := TraceOf (VStep P)

theorem vtrace_vinv (P : Params T) {boot : Nat → Nat} {s₀ s : HState T} {m β f : Nat → Nat}
    (h0 : VInv P boot (fun _ => 0) (fun _ => 0) s₀) (ht : VTrace P s₀ s m β f) :
    VInv P boot m β s := by
  induction ht with
  | refl => exact h0
  | tail _ hstep ih => exact vstep_vinv P ih hstep

/-- An admissible start for the variant: the peaks cover the counts and every tainted unit has
at most `K − r` children over their own reserve. -/
structure VStart (P : Params T) (s₀ : HState T) : Prop where
  peak_ge : ∀ j, j < T.L → s₀.nrT j ≤ s₀.peak j
  reserve : ∀ j, j < T.L → ∀ p, 0 < s₀.live j p → s₀.vmov P.r j p + P.r j ≤ T.K j

/-- Every admissible start of the original contract is one of the variant. -/
theorem start_vstart (P : Params T) (hr : ∀ i, P.r i ≤ T.K i) {s₀ : HState T}
    (h : Start P s₀) : VStart P s₀ :=
  ⟨h.peak_ge, fun j hj p hp => by
    have := h.reserve j hj p hp
    have := vmov_le_mov s₀ hr j p
    omega⟩

theorem vstart_vinv (P : Params T) {s₀ : HState T} (h : VStart P s₀) :
    VInv P (boot s₀) (fun _ => 0) (fun _ => 0) s₀ := by
  intro j hj
  refine ⟨⟨fun p => live_add_vmov_le s₀ P.r hj p, ?_⟩, ?_, Or.inl ?_⟩
  · rw [vview_total, view_total]; exact h.peak_ge j hj
  · have hb : breached (P.r j) (vview P.r s₀ j) = ∅ := by
      ext p
      simp only [breached, Finset.mem_filter, Finset.mem_univ, true_and, Finset.notMem_empty,
        iff_false, not_and, not_lt]
      intro hp; exact h.reserve j hj p hp
    rw [hb]; simp
  · rw [vview_nrTainted]; exact le_rfl

/-! ## 5. The same bounds -/

/-- **The per-level bound for the variant view**: at every level `j`, from an admissible start,
along any variant trace,
tainted_{j+1} ≤ boot_{j+1} + ⌈peak_j / r_j⌉ + misses_j + breaches_j. -/
theorem taint_bound_level_variant (P : Params T) (hr : ∀ j, 0 < P.r j) {s₀ s : HState T}
    {m β f : Nat → Nat} (h0 : VStart P s₀) (ht : VTrace P s₀ s m β f) {j : Nat} (hj : j < T.L) :
    s.nrT (j+1) ≤ s₀.nrT (j+1) + (s.peak j + P.r j - 1) / P.r j + m j + β j := by
  obtain ⟨_, _, hc⟩ := vtrace_vinv P (vstart_vinv P h0) ht j hj
  have := le_add_ceil (hr j) hc
  rw [vview_nrTainted] at this
  simp only [vview_peak, boot] at this
  omega

/-- The composed bound for the variant. -/
theorem taint_bound_chain_variant (P : Params T) (hr : ∀ j, 0 < P.r j) {s₀ s : HState T}
    {m β f : Nat → Nat} (h0 : VStart P s₀)
    (hpk : ∀ j, j + 1 < T.L → s₀.peak (j+1) = s₀.nrT (j+1))
    (ht : VTrace P s₀ s m β f) {j : Nat} (hj : j < T.L) :
    s.nrT (j+1) ≤ chainBound P s₀ s m β j :=
  (chain_of_level (St := VStep P) P (fun _ _ _ _ _ h j => vstep_peak_eq h j) hpk
    (fun _ hj _ _ _ _ ht => taint_bound_level_variant P hr h0 ht hj) j hj s m β f ht).1

/-- **The closed form with error terms, for the variant.** -/
theorem taint_bound_closed_variant (P : Params T) (hr : ∀ j, 0 < P.r j) {s₀ s : HState T}
    {m β f : Nat → Nat} (h0 : VStart P s₀)
    (hpk : ∀ j, j + 1 < T.L → s₀.peak (j+1) = s₀.nrT (j+1))
    (ht : VTrace P s₀ s m β f) {j : Nat} (hj : j < T.L) :
    s.nrT (j+1) ≤ s₀.nrT (j+1) + (s.peak 0 + rprod P j - 1) / rprod P j
      + (∑ i ∈ Finset.range j, (s₀.nrT (i+1) + m i + β i)) + m j + β j :=
  le_trans (taint_bound_chain_variant P hr h0 hpk ht hj) (chainBound_le_closed P hr s₀ s m β j)

/-- **The product form, for the variant.** -/
theorem taint_bound_product_variant (P : Params T) (hr : ∀ j, 0 < P.r j) {s₀ s : HState T}
    {m β f : Nat → Nat} (h0 : VStart P s₀)
    (hpk : ∀ j, j + 1 < T.L → s₀.peak (j+1) = s₀.nrT (j+1))
    (ht : VTrace P s₀ s m β f) {j : Nat} (hj : j < T.L)
    (hm : ∀ i, i ≤ j → m i = 0) (hβ : ∀ i, i ≤ j → β i = 0) (hb : ∀ i, i < j → s₀.nrT (i+1) = 0) :
    s.nrT (j+1) ≤ s₀.nrT (j+1) + (s.peak 0 + rprod P j - 1) / rprod P j := by
  have := taint_bound_chain_variant P hr h0 hpk ht hj
  rwa [chainBound_product P hr s₀ s j hm hβ hb] at this

/-- Under the strict rules no variant step breaches at any level. -/
theorem vstep_strict_breaches {r : Nat → Nat} {obs : (j : Nat) → MOracle (cfg T j)}
    {s s' : HState T} {k l g : Nat → Nat} (h : VStep (strict T r obs) s s' k l g)
    (j : Nat) (hj : j < T.L) : l j = 0 := by
  cases h with
  | allocNM ℓ _ hyp =>
    by_cases hT : s.tainted j (anc T j ℓ)
    · simp [hT]
    · obtain ⟨_, _, hopen⟩ := hyp j hj hT
      simp only [hT, ↓reduceIte]
      exact openBreach_zero (fun hz => hopen hz)
  | allocMov ℓ _ hyp =>
    by_cases hflip : s.vfree r j (anc T j ℓ) ∧ (next s ℓ .mov).vmixed r j (anc T j ℓ)
    · simp only [hflip, and_self, ↓reduceIte]; exact movBreach_reserve (hyp j hj hflip.1 hflip.2)
    · simp [hflip]
  | freeMov ℓ _ => rfl
  | freeNM ℓ _ hyp =>
    by_cases hM : (next s ℓ .free).vmixed r j (anc T j ℓ)
    · simp only [hM, ↓reduceIte]; exact movBreach_reserve (hyp j hj hM)
    · simp [hM]

theorem vtrace_strict_breaches {r : Nat → Nat} {obs : (j : Nat) → MOracle (cfg T j)}
    {s₀ s : HState T} {m β f : Nat → Nat} (ht : VTrace (strict T r obs) s₀ s m β f)
    (j : Nat) (hj : j < T.L) : β j = 0 := by
  induction ht with
  | refl => rfl
  | tail _ hstep ih => show _ + _ = 0; rw [ih, vstep_strict_breaches hstep j hj]

/-- Under an exact index at level `j` (exact for the variant view: it reports the tainted units
with a v-free child) no variant step misses there. -/
theorem vstep_exact_misses {P : Params T} {j : Nat} (hex : MExact (P.obs j))
    {s s' : HState T} {k l g : Nat → Nat} (h : VStep P s s' k l g) : k j = 0 := by
  cases h with
  | allocNM ℓ _ _ =>
    by_cases hT : s.tainted j (anc T j ℓ) <;> simp [hT, missCost_exact hex]
  | allocMov ℓ _ _ => rfl
  | freeMov ℓ _ => rfl
  | freeNM ℓ _ _ => rfl

theorem vtrace_exact_misses {P : Params T} {j : Nat} (hex : MExact (P.obs j))
    {s₀ s : HState T} {m β f : Nat → Nat} (ht : VTrace P s₀ s m β f) : m j = 0 := by
  induction ht with
  | refl => rfl
  | tail _ hstep ih => show _ + _ = 0; rw [ih, vstep_exact_misses hex hstep]

/-- **The strict, exact bound at every level, for the variant.** -/
theorem taint_bound_strict_exact_variant {r : Nat → Nat} {obs : (j : Nat) → MOracle (cfg T j)}
    (hr : ∀ j, 0 < r j) (hex : ∀ j, MExact (obs j)) {s₀ s : HState T} {m β f : Nat → Nat}
    (h0 : VStart (strict T r obs) s₀) (ht : VTrace (strict T r obs) s₀ s m β f)
    {j : Nat} (hj : j < T.L) :
    s.nrT (j+1) ≤ s₀.nrT (j+1) + (s.peak j + r j - 1) / r j := by
  have := taint_bound_level_variant (strict T r obs) hr h0 ht hj
  rw [vtrace_exact_misses (hex j) ht, vtrace_strict_breaches ht j hj] at this
  simpa using this

/-- **The strict, exact product bound, for the variant.** -/
theorem taint_bound_strict_product_variant {r : Nat → Nat}
    {obs : (j : Nat) → MOracle (cfg T j)}
    (hr : ∀ j, 0 < r j) (hex : ∀ j, MExact (obs j)) {s₀ s : HState T} {m β f : Nat → Nat}
    (h0 : VStart (strict T r obs) s₀)
    (hpk : ∀ j, j + 1 < T.L → s₀.peak (j+1) = s₀.nrT (j+1))
    (ht : VTrace (strict T r obs) s₀ s m β f) {j : Nat} (hj : j < T.L)
    (hb : ∀ i, i < j → s₀.nrT (i+1) = 0) :
    s.nrT (j+1) ≤ s₀.nrT (j+1)
      + (s.peak 0 + rprod (strict T r obs) j - 1) / rprod (strict T r obs) j :=
  taint_bound_product_variant _ hr h0 hpk ht hj (fun i _ => vtrace_exact_misses (hex i) ht)
    (fun i hi => vtrace_strict_breaches ht i (lt_of_le_of_lt hi hj)) hb

/-! ## 6. Where the breach accounting differs -/

/-- At level 0 every movable landing flips its page, as in the original contract. -/
theorem vflip_zero (s : HState T) (r : Nat → Nat) {ℓ : Fin (T.n 0)} (hc : s.c ℓ = .free) :
    s.vfree r 0 (anc T 0 ℓ) ∧ (next s ℓ .mov).vmixed r 0 (anc T 0 ℓ) := by
  refine ⟨(vfree_zero_iff s r ℓ).2 hc, ?_, ?_⟩
  · rw [tainted_next_iff s ℓ .mov (by decide) (by rw [hc]; decide), s.tainted_zero_iff]
    simp only [anc_zero, hc]; decide
  · rw [vfree_zero_iff]; simp

/-- **The flip one level up.**  A movable landing takes the level-`(j+1)` ancestor from v-free to
v-mixed — the moment the level-`(j+2)` unit's `mov` rule is checked and its breach charged — iff
that ancestor is clean, sits exactly at its own reserve, and the landing flips the level-`j`
ancestor below it. -/
theorem vflip_succ_iff (s : HState T) (r : Nat → Nat) {ℓ : Fin (T.n 0)} (hc : s.c ℓ = .free)
    (j : Nat) :
    (s.vfree r (j+1) (anc T (j+1) ℓ) ∧ (next s ℓ .mov).vmixed r (j+1) (anc T (j+1) ℓ)) ↔
      (¬ s.tainted (j+1) (anc T (j+1) ℓ) ∧ s.vmov r j (anc T (j+1) ℓ) + r j = T.K j ∧
        s.vfree r j (anc T j ℓ) ∧ (next s ℓ .mov).vmixed r j (anc T j ℓ)) := by
  have hT : ∀ i x, (next s ℓ .mov).tainted i x ↔ s.tainted i x :=
    tainted_next_iff s ℓ .mov (by decide) (by rw [hc]; decide)
  have hcount := vmov_next_anc s r ℓ .mov j
  constructor
  · rintro ⟨hvf, hnT', hnF'⟩
    obtain ⟨hnT, hle⟩ := (vfree_succ_iff s r j _).1 hvf
    have hgt : T.K j < (next s ℓ .mov).vmov r j (anc T (j+1) ℓ) + r j := by
      by_contra hcon
      exact hnF' ((vfree_succ_iff _ r j _).2 ⟨hnT', by omega⟩)
    by_cases hM' : (next s ℓ .mov).vmixed r j (anc T j ℓ)
    · by_cases hM : s.vmixed r j (anc T j ℓ)
      · simp only [hM, hM', ite_true] at hcount; omega
      · simp only [hM, hM', ite_true, ite_false] at hcount
        refine ⟨hnT, by omega, ?_, hM'⟩
        by_contra hnf
        exact hM ⟨fun h => hM'.1 ((hT j _).2 h), hnf⟩
    · by_cases hM : s.vmixed r j (anc T j ℓ) <;>
        simp only [hM, hM', ite_true, ite_false] at hcount <;> omega
  · rintro ⟨hnT, heq, hvf, hM'⟩
    have hM : ¬ s.vmixed r j (anc T j ℓ) := fun h => h.2 hvf
    simp only [hM, hM', ite_true, ite_false] at hcount
    refine ⟨(vfree_succ_iff s r j _).2 ⟨hnT, by omega⟩, fun h => hnT ((hT _ _).1 h), ?_⟩
    intro hF'
    have := ((vfree_succ_iff _ r j _).1 hF').2
    omega

/-- The first landing in a wholly free level-`(j+1)` unit — the only landing the original
contract checks at that level — is not a flip in the variant while the unit's reserve is below
its fan-out. -/
theorem no_vflip_of_whollyFree (s : HState T) {r : Nat → Nat} (hr : ∀ i, r i ≤ T.K i)
    {ℓ : Fin (T.n 0)} (hc : s.c ℓ = .free) {j : Nat} (hlt : r j < T.K j)
    (hw : s.whollyFree (j+1) (anc T (j+1) ℓ)) :
    ¬ (s.vfree r (j+1) (anc T (j+1) ℓ) ∧ (next s ℓ .mov).vmixed r (j+1) (anc T (j+1) ℓ)) := by
  rw [vflip_succ_iff s r hc j]
  rintro ⟨_, heq, _, _⟩
  have h0 : s.vmov r j (anc T (j+1) ℓ) = 0 := by
    have := vmov_le_mov s hr j (anc T (j+1) ℓ)
    have hm : s.mov j (anc T (j+1) ℓ) = 0 := by
      unfold HState.mov
      rw [Finset.card_eq_zero, Finset.filter_eq_empty_iff]
      intro v hv hm
      exact hm.2 ((s.whollyFree_succ_iff j _).1 hw v (mem_fiber.1 hv))
    omega
  omega

/-- The landing the variant does check at level `j+1` falls in a unit that already holds
`K j − r j` occupied children: not a wholly free one when `r j < K j`. -/
theorem vflip_not_whollyFree (s : HState T) {r : Nat → Nat} (hr : ∀ i, r i ≤ T.K i)
    {ℓ : Fin (T.n 0)} (hc : s.c ℓ = .free) {j : Nat} (hlt : r j < T.K j)
    (h : s.vfree r (j+1) (anc T (j+1) ℓ) ∧ (next s ℓ .mov).vmixed r (j+1) (anc T (j+1) ℓ)) :
    ¬ s.whollyFree (j+1) (anc T (j+1) ℓ) :=
  fun hw => no_vflip_of_whollyFree s hr hc hlt hw h

/-! ## 7. The eight-page nest: the level-1 breach moves to the landing that crosses the reserve -/

namespace Two

/-- Top 1 is full of movable pages, unit 0 of top 0 holds a non-movable page (`Two.b5`). -/
def v5 : HState T2 := b5
/-- A first movable page in unit 1 of tainted top 0. -/
def v6 : HState T2 := next v5 (pg 2) .mov
/-- A second movable page in unit 1. -/
def v7 : HState T2 := next v6 (pg 3) .mov

/-- **The breach moves.**  Escape rule at both levels, exact indexes, `r_0 = 1`, `r_1 = 2`.
From `b5`, the first movable page into unit 1 (the last free unit of tainted top 0) is the
level-1 breach of the original contract (`Hierarchy.Two.breach_needed`) and is *not* charged by
the variant — unit 1 is still within its own reserve; the second movable page, which takes
unit 1 over its own reserve, is the variant's level-1 breach. -/
theorem variant_breach_moves :
    (∃ l, HStep Pb v5 v6 (fun _ => 0) l (fun _ => 0) ∧ l 1 = 1) ∧
    (∃ l, VStep Pb v5 v6 (fun _ => 0) l (fun _ => 0) ∧ l 1 = 0) ∧
    (∃ l, VStep Pb v6 v7 (fun _ => 0) l (fun _ => 0) ∧ l 1 = 1) :=
  ⟨⟨_, HStep.allocMov v5 (pg 2) (by decide) (by decide), by decide⟩,
   ⟨_, VStep.allocMov v5 (pg 2) (by decide) (by decide), by decide⟩,
   ⟨_, VStep.allocMov v6 (pg 3) (by decide) (by decide), by decide⟩⟩

end Two

end Hierarchy
end MMSpecs
