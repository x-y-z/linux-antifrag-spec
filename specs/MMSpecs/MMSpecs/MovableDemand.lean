/-
# Spec 8 — charging movable demand directly (findings/10 §4, open item 2)

`Combined.taint_bound_general` charges the movable side through the *breach count* β.
`findings/10` §4 asked whether a bound in terms of the *peak movable demand* `M` exists
instead, and guessed that β is the honest parameter.  This file settles it:

* **It exists, for any rule, and is vacuous where it matters.**  `taint_bound_total_demand`:
  along any trace whose live movable content stays ≤ `M`, for *any* movable-side rule
  (`Rules.none` included) and any sampled-admissible policy,
  > tainted ≤ boot + ⌈(peak + M)/K⌉ + misses.
  The proof is `BinModel.inv_step` with the capacity charged to *all* content: at a fresh
  open every tainted region is full, so tainted·K ≤ non-movable total + movable total ≤
  (peak − 1) + M.  In the memory-full pilot `M ≈ 0.9·N·K`, and the bound says tainted ≤ N.
* **Below a threshold the breach term is zero.**  `escape_no_breach_below_threshold` /
  `taint_bound_escape_demand`: under `Rules.escape r` with an exact index, if the live
  movable content stays below `(N − boot − ⌈peak/r⌉)·K` then no step breaches and
  tainted ≤ boot + ⌈peak/r⌉ — `clean_full_movable_demand` lifted from one step to the trace
  (a breach needs every clean region full, which that much movable content cannot do while
  the bound holds).
* **Above the threshold the movable peak does not determine the taint; the breach count
  does.**  `movable_peak_not_determining`: on three regions of `K = 3` with `r = 2`, two
  traces under the escape rule from the empty zone, both with non-movable peak 2 and live
  movable content never above 8 (the threshold is 6): one breaches once and ends with two
  tainted regions, the other never breaches and ends with one — the same (boot, peak, M)
  on both, so no function of them can be tight for both, while β is exact for each
  (boot + ⌈peak/r⌉ + β = 2 and 1).  The difference between the traces is *when* the
  movable pages arrive relative to the non-movable claim, which is what `findings/10` §4
  said: "the same movable peak breaches 0 or many regions depending on when frees happen".

The strongest true form is therefore the one already in `taint_bound_general`, with the
movable demand entering only through the threshold that makes β vanish.
-/
import MMSpecs.ModelGaps

namespace MMSpecs
namespace ModelGaps
namespace Combined

open Patchsets.BinModel Proposal MovableSide

variable {cfg : Config}

/-- Live movable content. -/
def movTotal (s : MState cfg) : Nat := ∑ j, s.mov j

/-- `GTrace` along which the live movable content never exceeds `M` (the movable peak of
the trace is at most `M`). -/
inductive GTraceB (F : FreeGate cfg) (R : Rules cfg) (obs : MOracle cfg) (π : MPolicy cfg)
    (r M : Nat) : MState cfg → MState cfg → Nat → Nat → Nat → Prop
  | refl (s : MState cfg) : movTotal s ≤ M → GTraceB F R obs π r M s s 0 0 0
  | tail {s s' s'' : MState cfg} {m k β l f g : Nat} :
      GTraceB F R obs π r M s s' m β f → GStep F R obs π r s' s'' k l g → movTotal s'' ≤ M →
      GTraceB F R obs π r M s s'' (m + k) (β + l) (f + g)

theorem gtraceB_gtrace {F : FreeGate cfg} {R : Rules cfg} {obs : MOracle cfg} {π : MPolicy cfg}
    {r M : Nat} {s₀ s : MState cfg} {m β f : Nat} (h : GTraceB F R obs π r M s₀ s m β f) :
    GTrace F R obs π r s₀ s m β f := by
  induction h with
  | refl _ => exact GTrace.refl _
  | tail _ hstep _ ih => exact GTrace.tail ih hstep

theorem gtraceB_movTotal {F : FreeGate cfg} {R : Rules cfg} {obs : MOracle cfg} {π : MPolicy cfg}
    {r M : Nat} {s₀ s : MState cfg} {m β f : Nat} (h : GTraceB F R obs π r M s₀ s m β f) :
    movTotal s ≤ M := by
  cases h with
  | refl hM => exact hM
  | tail _ _ hM => exact hM

theorem gstep_peak_mono {F : FreeGate cfg} {R : Rules cfg} {obs : MOracle cfg} {π : MPolicy cfg}
    {r : Nat} {s s' : MState cfg} {k l g : Nat} (h : GStep F R obs π r s s' k l g) :
    s.peak ≤ s'.peak := by
  cases h <;> simp

theorem gtrace_peak_mono {F : FreeGate cfg} {R : Rules cfg} {obs : MOracle cfg} {π : MPolicy cfg}
    {r : Nat} {s₀ s : MState cfg} {m β f : Nat} (h : GTrace F R obs π r s₀ s m β f) :
    s₀.peak ≤ s.peak := by
  induction h with
  | refl => exact le_rfl
  | tail _ hstep ih => exact le_trans ih (gstep_peak_mono hstep)

/-! ## 1. The total-demand bound, for any rule -/

/-- With every tainted region full, `tainted · K` is at most all live content. -/
theorem nrTainted_mul_K_le (s : MState cfg)
    (hfull : ∀ j, 0 < s.live j → cfg.K ≤ s.live j + s.mov j) :
    s.nrTainted * cfg.K ≤ s.total + movTotal s := by
  have h1 := Finset.card_nsmul_le_sum (State.tainted (cfg := cfg) ⟨s.live, s.peak⟩)
    (fun j => s.live j + s.mov j) cfg.K (fun j hj => by
      simp only [State.tainted, Finset.mem_filter] at hj; exact hfull j hj.2)
  rw [Finset.sum_add_distrib] at h1
  have h2 : ∑ j ∈ State.tainted (cfg := cfg) ⟨s.live, s.peak⟩, s.mov j ≤ ∑ j, s.mov j :=
    Finset.sum_le_sum_of_subset (Finset.subset_univ _)
  simp only [MState.nrTainted, MState.total, movTotal, MState.proj, State.nrTainted]
  rw [total_eq_sum_tainted]
  simp only [smul_eq_mul] at h1
  simp only at h2 ⊢
  omega

/-- The invariant with the capacity charged to all content: with `b` boot-tainted regions,
`m` misses and movable content ≤ `M`, the peak plus `M` accounts for all but `b + m + 1`
tainted regions at `K` each. -/
def DInv (b m M : Nat) (s : MState cfg) : Prop :=
  s.Bounded ∧ (s.nrTainted ≤ b + m ∨ (s.nrTainted - (b + m) - 1) * cfg.K + 1 ≤ s.peak + M)

theorem dinv_step {F : FreeGate cfg} {R : Rules cfg} {obs : MOracle cfg} {π : MPolicy cfg}
    {r : Nat} (hπ : MSampledAdmissible obs π) {b m M k l g : Nat} {s s' : MState cfg}
    (hM : movTotal s ≤ M) (hi : DInv b m M s) (h : GStep F R obs π r s s' k l g) :
    DInv b (m + k) M s' := by
  obtain ⟨⟨hK, htp⟩, hinv⟩ := hi
  cases h with
  | alloc i hpi hlt _ =>
    have htot := total_update (cfg := cfg) ⟨s.live, s.peak⟩ i (s.live i + 1)
      (max s.peak (s.total + 1))
    have htaint := tainted_update_pos (cfg := cfg) ⟨s.live, s.peak⟩ i (s.live i + 1)
      (max s.peak (s.total + 1)) (Nat.succ_pos _)
    have hbd : MState.Bounded (cfg := cfg)
        ⟨Function.update s.live i (s.live i + 1), s.mov, max s.peak (s.total + 1)⟩ := by
      refine ⟨?_, ?_⟩
      · intro j; by_cases hji : j = i
        · subst hji; simp only [Function.update_self]; omega
        · simp only [Function.update_of_ne hji]; exact hK j
      · simp only [MState.total, MState.proj] at htot htp ⊢; omega
    by_cases hpos : 0 < s.live i
    · have hmem : i ∈ State.tainted (cfg := cfg) ⟨s.live, s.peak⟩ := by simp [State.tainted, hpos]
      rw [Finset.insert_eq_of_mem hmem] at htaint
      refine ⟨hbd, ?_⟩
      simp only [MState.nrTainted, MState.proj, State.nrTainted] at hinv ⊢
      rw [htaint]
      exact count_mono le_rfl (by omega) (Nat.add_le_add_right (le_max_left _ _) M) hinv
    · have hz : s.live i = 0 := by omega
      have hnotin : i ∉ State.tainted (cfg := cfg) ⟨s.live, s.peak⟩ := by simp [State.tainted, hz]
      refine ⟨hbd, ?_⟩
      simp only [MState.nrTainted, MState.proj, State.nrTainted] at hinv ⊢
      rw [htaint, Finset.card_insert_of_notMem hnotin]
      unfold missCost
      split_ifs with hmiss
      · refine count_mono (n := (State.tainted (cfg := cfg) ⟨s.live, s.peak⟩).card + 1)
          (c := b + (m + 1)) le_rfl ?_ (Nat.add_le_add_right (le_max_left _ _) M) ?_
        · omega
        · rcases hinv with h | h
          · left; omega
          · right
            have : (State.tainted (cfg := cfg) ⟨s.live, s.peak⟩).card + 1 - (b + (m + 1)) - 1
                = (State.tainted (cfg := cfg) ⟨s.live, s.peak⟩).card - (b + m) - 1 := by omega
            rw [this]; exact h
      · have hnobs : ¬ obsTaintedHasSpace obs s := by
          intro hobs
          have := ((hπ s i hpi).1 hobs).1
          omega
        have hnsp : ¬ s.taintedHasSpace := fun hsp => hmiss ⟨hsp, hnobs⟩
        have hfull : ∀ j, 0 < s.live j → cfg.K ≤ s.live j + s.mov j := by
          intro j hj; by_contra hne
          exact hnsp ⟨j, hj, by omega⟩
        have hge := nrTainted_mul_K_le s hfull
        simp only [MState.nrTainted, MState.total, MState.proj, State.nrTainted] at hge
        have hle : ((State.tainted (cfg := cfg) ⟨s.live, s.peak⟩).card + 1 - (b + (m + 0)) - 1)
              * cfg.K ≤ (State.tainted (cfg := cfg) ⟨s.live, s.peak⟩).card * cfg.K :=
          Nat.mul_le_mul_right _ (by omega)
        have hpk : State.total (cfg := cfg) ⟨s.live, s.peak⟩ + 1
            ≤ max s.peak (State.total (cfg := cfg) ⟨s.live, s.peak⟩ + 1) := le_max_right _ _
        right
        simp only [MState.total, MState.proj]
        omega
  | freeNM i hpos _ =>
    have htot := total_update (cfg := cfg) ⟨s.live, s.peak⟩ i (s.live i - 1) s.peak
    have hsub : State.tainted (cfg := cfg) ⟨Function.update s.live i (s.live i - 1), s.peak⟩
        ⊆ State.tainted (cfg := cfg) ⟨s.live, s.peak⟩ := by
      intro j hj
      simp only [State.tainted, Finset.mem_filter, Finset.mem_univ, true_and] at hj ⊢
      by_cases hji : j = i
      · subst hji; simp only [Function.update_self] at hj; omega
      · simpa [Function.update_of_ne hji] using hj
    refine ⟨⟨?_, ?_⟩, ?_⟩
    · intro j; by_cases hji : j = i
      · subst hji; simp only [Function.update_self]; have := hK j; omega
      · simp only [Function.update_of_ne hji]; exact hK j
    · simp only [MState.total, MState.proj] at htot htp ⊢; omega
    · simp only [MState.nrTainted, MState.proj, State.nrTainted] at hinv ⊢
      exact count_mono (Finset.card_le_card hsub) (by omega) le_rfl hinv
  | allocMov i _ hlt =>
    refine ⟨⟨?_, htp⟩, ?_⟩
    · intro j; by_cases hji : j = i
      · subst hji; simp only [Function.update_self]; omega
      · simp only [Function.update_of_ne hji]; exact hK j
    · exact count_mono le_rfl (by omega) le_rfl hinv
  | freeMov i _ =>
    refine ⟨⟨?_, htp⟩, ?_⟩
    · intro j; by_cases hji : j = i
      · subst hji; simp only [Function.update_self]; have := hK j; omega
      · simp only [Function.update_of_ne hji]; exact hK j
    · exact count_mono le_rfl (by omega) le_rfl hinv
  | evacuate i j _ _ _ hmj =>
    refine ⟨⟨?_, htp⟩, ?_⟩
    · intro l; by_cases hlj : l = j
      · subst hlj; simp only [Function.update_self]; omega
      · simp only [Function.update_of_ne hlj]
        by_cases hli : l = i
        · subst hli; simp only [Function.update_self]; have := hK l; omega
        · simp only [Function.update_of_ne hli]; exact hK l
    · exact count_mono le_rfl (by omega) le_rfl hinv

theorem dinv_trace {F : FreeGate cfg} {R : Rules cfg} {obs : MOracle cfg} {π : MPolicy cfg}
    {r M : Nat} (hπ : MSampledAdmissible obs π) {b m β f : Nat} {s₀ s : MState cfg}
    (h0 : DInv b 0 M s₀) (ht : GTraceB F R obs π r M s₀ s m β f) : DInv b m M s := by
  induction ht with
  | refl _ => exact h0
  | tail hpre hstep _ ih => exact dinv_step hπ (gtraceB_movTotal hpre) ih hstep

/-- **The total-demand bound.**  For any movable-side rule, along a trace whose live movable
content stays ≤ `M`: tainted ≤ boot + ⌈(peak + M)/K⌉ + misses.  It charges the movable demand
directly — and says nothing once `M` approaches the clean capacity, which is the regime of
the memory-full pilot. -/
theorem taint_bound_total_demand {F : FreeGate cfg} {R : Rules cfg} {obs : MOracle cfg}
    {π : MPolicy cfg} {r M : Nat} (hπ : MSampledAdmissible obs π) {s₀ s : MState cfg}
    {m β f : Nat} (h0 : s₀.Bounded) (ht : GTraceB F R obs π r M s₀ s m β f) :
    s.nrTainted ≤ s₀.nrTainted + (s.peak + M + cfg.K - 1) / cfg.K + m := by
  have hinv0 : DInv s₀.nrTainted 0 M s₀ := ⟨h0, Or.inl (by omega)⟩
  obtain ⟨_, hinv⟩ := dinv_trace hπ hinv0 ht
  have := le_add_ceil cfg.K_pos hinv
  omega

/-! ## 2. Below the threshold the escape rule never breaches -/

/-- **No breach below the threshold.**  Under `Rules.escape r` with an exact index, from a
bounded start within its reserve, if the live movable content stays below
`(N − boot − ⌈peak/r⌉) · K` along the trace, then no step breaches. -/
theorem escape_no_breach_below_threshold {F : FreeGate cfg} {obs : MOracle cfg} {π : MPolicy cfg}
    {r M : Nat} (hr : 0 < r) (hex : MExact obs) (hπ : MSampledAdmissible obs π)
    {s₀ s : MState cfg} {m β f : Nat}
    (h0 : s₀.Bounded) (hres : ∀ i, 0 < s₀.live i → s₀.mov i + r ≤ cfg.K)
    (ht : GTraceB F (Rules.escape r) obs π r M s₀ s m β f)
    (hM : M < (cfg.nrSpb - (s₀.nrTainted + (s.peak + r - 1) / r)) * cfg.K) :
    β = 0 := by
  induction ht with
  | refl _ => rfl
  | tail hpre hstep hM' ih =>
    rename_i s' s'' m' k β' l f' g
    have hpeak : s'.peak ≤ s''.peak := gstep_peak_mono hstep
    have hceil : (s'.peak + r - 1) / r ≤ (s''.peak + r - 1) / r :=
      Nat.div_le_div_right (by omega)
    have hthr : M < (cfg.nrSpb - (s₀.nrTainted + (s'.peak + r - 1) / r)) * cfg.K :=
      lt_of_lt_of_le hM (Nat.mul_le_mul_right _ (by omega))
    have hβ' : β' = 0 := ih hthr
    subst hβ'
    have hbound := taint_bound_general hr hπ h0 hres (gtraceB_gtrace hpre)
    have hm' := gtrace_exact_misses hex (gtraceB_gtrace hpre)
    subst hm'
    have hmov := gtraceB_movTotal hpre
    -- the step itself breaches only if every clean region is full
    have hl : l = 0 := by
      cases hstep with
      | alloc i _ _ hopen => exact openBreach_zero hopen
      | allocMov i hrule _ =>
        by_contra hne
        have h1 : movBreach r s' i = 1 := by
          unfold movBreach at hne ⊢; split_ifs at hne ⊢ <;> simp_all
        have hfull := escape_breach_clean_full hrule h1
        have hdem := clean_full_movable_demand s' hfull
        have h2 : (cfg.nrSpb - (s₀.nrTainted + (s'.peak + r - 1) / r)) * cfg.K
            ≤ (cfg.nrSpb - s'.nrTainted) * cfg.K :=
          Nat.mul_le_mul_right _ (by omega)
        simp only [movTotal] at hmov
        omega
      | _ => rfl
    simp [hl]

/-- **The movable-demand form of the exact bound**: under the escape rule with an exact index,
live movable content below `(N − boot − ⌈peak/r⌉) · K` gives tainted ≤ boot + ⌈peak/r⌉. -/
theorem taint_bound_escape_demand {F : FreeGate cfg} {obs : MOracle cfg} {π : MPolicy cfg}
    {r M : Nat} (hr : 0 < r) (hex : MExact obs) (hπ : MSampledAdmissible obs π)
    {s₀ s : MState cfg} {m β f : Nat}
    (h0 : s₀.Bounded) (hres : ∀ i, 0 < s₀.live i → s₀.mov i + r ≤ cfg.K)
    (ht : GTraceB F (Rules.escape r) obs π r M s₀ s m β f)
    (hM : M < (cfg.nrSpb - (s₀.nrTainted + (s.peak + r - 1) / r)) * cfg.K) :
    s.nrTainted ≤ s₀.nrTainted + (s.peak + r - 1) / r := by
  have hβ := escape_no_breach_below_threshold hr hex hπ h0 hres ht hM
  have hm := gtrace_exact_misses hex (gtraceB_gtrace ht)
  have := taint_bound_general hr hπ h0 hres (gtraceB_gtrace ht)
  omega

/-! ## 3. Above the threshold: the same movable peak, different taint -/

/-- Three regions, `K = 3`. -/
abbrev cfgD : Config := ⟨3, 3, by decide⟩

def pickSeenD (s : MState cfgD) : Option (Fin cfgD.nrSpb) :=
  if 0 < s.live 0 ∧ indexOracleM cfgD s 0 = true then some 0
  else if 0 < s.live 1 ∧ indexOracleM cfgD s 1 = true then some 1
  else if 0 < s.live 2 ∧ indexOracleM cfgD s 2 = true then some 2 else none

def pickEmptyD (s : MState cfgD) : Option (Fin cfgD.nrSpb) :=
  if s.live 0 = 0 then some 0 else if s.live 1 = 0 then some 1
  else if s.live 2 = 0 then some 2 else none

/-- The canonical policy with the exact index on three regions. -/
def πD : MPolicy cfgD := msampledCanonical (indexOracleM cfgD) pickSeenD pickEmptyD

theorem πD_admissible : MSampledAdmissible (indexOracleM cfgD) πD := by
  apply msampledCanonical_admissible
  · intro s i h
    unfold pickSeenD at h
    split_ifs at h with h0 h1 h2 <;> cases h <;> assumption
  · intro s i h
    unfold pickEmptyD at h
    split_ifs at h with h0 h1 h2 <;> cases h <;> assumption

/-- Trace A: the non-movable page first, then eight movable pages (regions 1 and 2 full, two
into tainted region 0 through the escape clause — the second a breach), two frees in region
1, and the next non-movable page opens region 1.  Peak 2, movable content ≤ 8, two tainted
regions, β = 1. -/
theorem traceA : ∃ (s : MState cfgD) (m β f : Nat),
    GTraceB freeAlways (Rules.escape 2) (indexOracleM cfgD) πD 2 8 (minit cfgD) s m β f ∧
    m = 0 ∧ β = 1 ∧ f = 2 ∧ s.peak = 2 ∧ s.nrTainted = 2 := by
  refine ⟨_, _, _, _,
    GTraceB.tail (GTraceB.tail (GTraceB.tail (GTraceB.tail (GTraceB.tail (GTraceB.tail
      (GTraceB.tail (GTraceB.tail (GTraceB.tail (GTraceB.tail (GTraceB.tail (GTraceB.tail
      (GTraceB.refl _ ?_)
      (GStep.alloc _ 0 ?_ ?_ ?_) ?_)
      (GStep.allocMov _ 1 ?_ ?_) ?_)
      (GStep.allocMov _ 1 ?_ ?_) ?_)
      (GStep.allocMov _ 1 ?_ ?_) ?_)
      (GStep.allocMov _ 2 ?_ ?_) ?_)
      (GStep.allocMov _ 2 ?_ ?_) ?_)
      (GStep.allocMov _ 2 ?_ ?_) ?_)
      (GStep.allocMov _ 0 ?_ ?_) ?_)
      (GStep.allocMov _ 0 ?_ ?_) ?_)
      (GStep.freeMov _ 1 ?_) ?_)
      (GStep.freeMov _ 1 ?_) ?_)
      (GStep.alloc _ 1 ?_ ?_ ?_) ?_,
    ?_, ?_, ?_, ?_, ?_⟩
  all_goals decide

/-- Trace B: the same eight movable pages first (regions 1 and 2 full, two into clean region
0), one free in region 0, then two non-movable pages into region 0.  Peak 2, movable content
≤ 8, one tainted region, β = 0. -/
theorem traceB : ∃ (s : MState cfgD) (m β f : Nat),
    GTraceB freeAlways (Rules.escape 2) (indexOracleM cfgD) πD 2 8 (minit cfgD) s m β f ∧
    m = 0 ∧ β = 0 ∧ f = 1 ∧ s.peak = 2 ∧ s.nrTainted = 1 := by
  refine ⟨_, _, _, _,
    GTraceB.tail (GTraceB.tail (GTraceB.tail (GTraceB.tail (GTraceB.tail (GTraceB.tail
      (GTraceB.tail (GTraceB.tail (GTraceB.tail (GTraceB.tail (GTraceB.tail
      (GTraceB.refl _ ?_)
      (GStep.allocMov _ 1 ?_ ?_) ?_)
      (GStep.allocMov _ 1 ?_ ?_) ?_)
      (GStep.allocMov _ 1 ?_ ?_) ?_)
      (GStep.allocMov _ 2 ?_ ?_) ?_)
      (GStep.allocMov _ 2 ?_ ?_) ?_)
      (GStep.allocMov _ 2 ?_ ?_) ?_)
      (GStep.allocMov _ 0 ?_ ?_) ?_)
      (GStep.allocMov _ 0 ?_ ?_) ?_)
      (GStep.freeMov _ 0 ?_) ?_)
      (GStep.alloc _ 0 ?_ ?_ ?_) ?_)
      (GStep.alloc _ 0 ?_ ?_ ?_) ?_,
    ?_, ?_, ?_, ?_, ?_⟩
  all_goals decide

/-- **The movable peak does not determine the taint above the threshold.**  Two traces under
the escape rule with the exact index and the same admissible policy, from the empty zone,
both with non-movable peak 2 and live movable content never above 8 (threshold
`(3 − 0 − 1)·3 = 6`): one ends with two tainted regions and one breach, the other with one
tainted region and none.  Any bound `boot + ⌈peak/r⌉ + f(M)` that is tight for the first is
loose by one for the second; the breach count is exact for both. -/
theorem movable_peak_not_determining :
    ∃ (sA sB : MState cfgD),
      GTraceB freeAlways (Rules.escape 2) (indexOracleM cfgD) πD 2 8 (minit cfgD) sA 0 1 2 ∧
      GTraceB freeAlways (Rules.escape 2) (indexOracleM cfgD) πD 2 8 (minit cfgD) sB 0 0 1 ∧
      sA.peak = sB.peak ∧ sA.nrTainted = 2 ∧ sB.nrTainted = 1 ∧
      sA.nrTainted = (sA.peak + 2 - 1) / 2 + 1 ∧ sB.nrTainted = (sB.peak + 2 - 1) / 2 + 0 := by
  obtain ⟨sA, mA, βA, fA, hA, rfl, rfl, rfl, hpA, hnA⟩ := traceA
  obtain ⟨sB, mB, βB, fB, hB, rfl, rfl, rfl, hpB, hnB⟩ := traceB
  exact ⟨sA, sB, hA, hB, by rw [hpA, hpB], hnA, hnB, by rw [hnA, hpA], by rw [hnB, hpB]⟩

end Combined
end ModelGaps
end MMSpecs
