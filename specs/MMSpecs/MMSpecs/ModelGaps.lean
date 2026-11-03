/-
# Spec 5 — the two model gaps exposed by the aging run (findings/08 §3.6)

`Proposal.taint_bound_policy` rests on two assumptions that the aging run of
`findings/08-aging-run.md` showed the prototype `steer-oct2026` violating:

* **Gap 1, the oracle.**  The model's policy sees the whole state; the kernel's
  `steer_pick()` samples 64 entries (32 head + 32 tail) of the ≈ 1 080-entry
  order-10 Movable free list.  Within 0.5–3 s of the churn's start the sample held
  no buddy of the one tainted region, the pick reported "no admissible tainted
  region", and the fresh rule opened each clean region once (4–5 fresh claims per
  run, none later: `08` §2.2, §3.2).  Every claim was admissible *with respect to
  the sample*; the bound was exceeded because the sample under-reports.
* **Gap 2, movable content and K.**  `K` in ⌈peak/K⌉ is the *free* capacity of a
  tainted region, and movable allocations consume it without tainting.  In the
  memory-full pilot (`08` §3.5) `ZONE_NORMAL` had no free order-9/10 buddy at all,
  and a non-movable fallback took whatever reclaim or `munmap` had just produced,
  in a random region.  `BinModel` has no movable allocations, so there
  `taintedHasSpace` is trivially preserved by every non-movable step.

This file makes both explicit.

§1 (`Sampled`): a policy acts on an *observation* `obs : State → Obs`, a sampled
per-region flag "a free buddy was seen here" (sound, possibly incomplete).
`SampledAdmissible` is the contract relative to the observation.  Proved:
(a) with an exact observation it coincides with `Admissible` and the exact bound
holds (`sampledAdmissible_iff_admissible`, `taint_bound_exact`);
(b) with an incomplete observation the bound fails — a two-region counter-model
whose oracle hides the one tainted region once (`sampled_bound_fails`,
`sampled_one_miss`); (c) the weakened bound that does hold,
`tainted ≤ boot + ⌈peak/K⌉ + misses`, a miss being an allocation step at which the
observation hid an admissible tainted region (`taint_bound_misses`).  The
refinement obligation the kernel or the hook surface of `04` §4 must meet is
`Complete`; a per-region index of free buddies meets it (`indexOracle_exact`), a
bounded list sample only `Sound` (`sampleOracle_sound`).

§2 (`MovableSide`): the bin model extended with movable allocation/free steps
that change a region's free capacity without tainting it.  Proved:
(a) without a movable-side rule a movable step can fill the only tainted region,
after which the next non-movable step must open a fresh region even under an exact
oracle, and the bound fails (`movable_bound_fails`); (b) the movable-side rule R5
as `Rules.reserve r` — a tainted region keeps `r` of its `K` slots for non-movable
content, and a clean region is opened only with `r` slots free; `r = K` is "no
movable page in a tainted region" (`reserve_K_mov`, `reserve_K_openFresh`) — the
invariant it preserves (`ReserveInv`, `reserveInv_step`) and the bound restated
under it, `tainted ≤ boot + ⌈peak/r⌉` (`taint_bound_reserve`), with an evacuation step
(`MStep.evacuate`) that keeps the invariant.

§3 (`Combined`): both gaps at once.  A general step relation over the movable
model with a sampled oracle, a policy and movable-side rules `R`, tagged with
misses and *breaches* (regions whose movable content crossed the reserve line),
and the one theorem the others are instances of,
`tainted ≤ boot + ⌈peak/r⌉ + misses + breaches` (`taint_bound_general`):
under `Rules.reserve` breaches are 0 (`taint_bound_reserve_sampled`, the
composed bound; `taint_bound_reserve_policy` with an exact index), under the
"while a clean region has room" variant `Rules.escape` the breach term stays and
is tight (`taint_bound_escape`, `escape_bound_fails`), and a breach needs every
clean region full, i.e. live movable content ≥ (regions − tainted)·K
(`escape_breach_clean_full`, `clean_full_movable_demand`).  Non-movable frees are
gated by a `FreeGate`; `freeNever` is the conservative reading of `findings/09`
§4.5 (a claimed slot is permanent), under which tainted = boot + fresh claims
(`gtrace_nrTainted_eq`) and the bound bounds the kernel's `claim_fresh` counter
(`fresh_claims_bound`).

§4 (`Conservative`): the same reading at the bin-model level, `CStep` = `Step`
without `free`, included in `Step` (`cstep_step`), so `taint_bound` holds
(`taint_bound_conservative`) and is exactly a bound on fresh claims
(`nrTainted_eq_claims`, `claims_bound`).
-/
import MMSpecs.Proposal

namespace MMSpecs
namespace ModelGaps

open Patchsets.BinModel Proposal

variable {cfg : Config}

/-- The arithmetic step shared by every bound in this file: from the invariant
"`n ≤ b` or `(n - b - 1) * K + 1 ≤ p`" to `n ≤ b + ⌈p / K⌉`. -/
theorem le_add_ceil {K : Nat} (hK : 0 < K) {n b p : Nat}
    (h : n ≤ b ∨ (n - b - 1) * K + 1 ≤ p) : n ≤ b + (p + K - 1) / K := by
  have hnn : 0 ≤ (p + K - 1) / K := Nat.zero_le _
  rcases h with h | h
  · omega
  · by_cases hle : n ≤ b
    · omega
    · have hd : n - b ≤ (p + K - 1) / K := by
        rw [Nat.le_div_iff_mul_le hK]
        have hpos : 0 < n - b := by omega
        have hm : K ≤ (n - b) * K := Nat.le_mul_of_pos_left K hpos
        have : (n - b) * K = (n - b - 1) * K + K := by
          rw [Nat.sub_one_mul]; omega
        omega
      omega

/-- With `n` tainted regions each holding at least `r` non-movable pages, the
total is at least `n * r`. -/
theorem nrTainted_mul_le_total (s : State cfg) (r : Nat)
    (h : ∀ j, 0 < s.live j → r ≤ s.live j) : s.nrTainted * r ≤ s.total := by
  rw [total_eq_sum_tainted]
  unfold State.nrTainted
  have := Finset.card_nsmul_le_sum s.tainted s.live r (fun j hj => by
    simp only [State.tainted, Finset.mem_filter] at hj; exact h j hj.2)
  simpa [smul_eq_mul] using this

/-! ## 1. Gap 1 — the oracle: a policy that sees a sample of the free lists -/

namespace Sampled

/-- What the placement code is told about free space, per region: `true` means
"a free buddy of the requested order was seen in this region".  The prototype's
per-region non-movable block counters are exact, so the *tainted* side of a
candidate is known; only the *space* side is sampled (`steer_pick()` derives it
from the ≤ `vm.steer_scan` = 64 list entries it visits). -/
abbrev Obs (cfg : Config) := Fin cfg.nrSpb → Bool

/-- An oracle: the observation the policy gets in each state. -/
abbrev Oracle (cfg : Config) := State cfg → Obs cfg

/-- Sound: a flag is raised only for a region with room (a sample of the free
list never reports a buddy that is not there). -/
def Sound (obs : Oracle cfg) : Prop := ∀ s i, obs s i = true → s.live i < cfg.K

/-- Complete for tainted regions: every tainted region with room is flagged.
This is the **refinement obligation** on the kernel's pick, or on the candidate
list the hook surface of `findings/04` §4 receives: the observation must be
complete for "exists a tainted region with a free buddy of the requested order".
A per-region index of free buddies gives it (`indexOracle_exact`); a bounded
sample of a free list does not (`sampleOracle_sound` is all it has, and
`sampled_bound_fails` is what that costs). -/
def Complete (obs : Oracle cfg) : Prop :=
  ∀ s i, 0 < s.live i → s.live i < cfg.K → obs s i = true

/-- An exact oracle: sound and complete. -/
def Exact (obs : Oracle cfg) : Prop := Sound obs ∧ Complete obs

/-- `taintedHasSpace` as the policy sees it. -/
def obsTaintedHasSpace (obs : Oracle cfg) (s : State cfg) : Prop :=
  ∃ j, 0 < s.live j ∧ obs s j = true

instance (obs : Oracle cfg) (s : State cfg) : Decidable (obsTaintedHasSpace obs s) := by
  unfold obsTaintedHasSpace; infer_instance

/-- **Admissibility relative to an observation**: the contract of
`Proposal.Admissible` with `taintedHasSpace` replaced by what the oracle shows.
This is what the prototype's `steer_pick()` satisfies: it never opens a clean
region while its *sample* holds a buddy of a tainted region. -/
def SampledAdmissible (obs : Oracle cfg) (π : Policy cfg) : Prop :=
  ∀ s i, π s = some i →
    (obsTaintedHasSpace obs s → 0 < s.live i ∧ obs s i = true) ∧
    (¬ obsTaintedHasSpace obs s → s.live i = 0)

/-- The oracle a **per-region index** of free buddies gives: the flag is exactly
"this region has room" (`findings/08` §3.2: per-region free lists, or a per-region
count of free order-≥ 9 buddies). -/
def indexOracle (cfg : Config) : Oracle cfg := fun s i => decide (s.live i < cfg.K)

theorem indexOracle_exact : Exact (indexOracle cfg) :=
  ⟨fun _ _ h => by simpa [indexOracle] using h,
   fun _ _ _ h => by simpa [indexOracle] using h⟩

/-- The oracle a **bounded sample** of a free list gives: an arbitrary `seen`
predicate (which entries the scan visited) intersected with the truth. -/
def sampleOracle (seen : State cfg → Fin cfg.nrSpb → Bool) : Oracle cfg :=
  fun s i => seen s i && decide (s.live i < cfg.K)

theorem sampleOracle_sound (seen : State cfg → Fin cfg.nrSpb → Bool) :
    Sound (sampleOracle seen) := by
  intro s i h
  simp only [sampleOracle, Bool.and_eq_true, decide_eq_true_eq] at h
  exact h.2

theorem obsTaintedHasSpace_iff {obs : Oracle cfg} (h : Exact obs) (s : State cfg) :
    obsTaintedHasSpace obs s ↔ taintedHasSpace s := by
  constructor
  · rintro ⟨j, hj, ho⟩; exact ⟨j, hj, h.1 s j ho⟩
  · rintro ⟨j, hj, hlt⟩; exact ⟨j, hj, h.2 s j hj hlt⟩

/-- **(a)** Under an exact oracle the sampled contract *is* the contract. -/
theorem sampledAdmissible_iff_admissible {obs : Oracle cfg} (h : Exact obs) (π : Policy cfg) :
    SampledAdmissible obs π ↔ Admissible π := by
  constructor
  · intro hπ s i hi
    obtain ⟨h1, h2⟩ := hπ s i hi
    rw [obsTaintedHasSpace_iff h] at h1 h2
    exact ⟨fun hs => ⟨(h1 hs).1, h.1 s i (h1 hs).2⟩, h2⟩
  · intro hπ s i hi
    obtain ⟨h1, h2⟩ := hπ s i hi
    rw [← obsTaintedHasSpace_iff h] at h1 h2
    exact ⟨fun hs => ⟨(h1 hs).1, h.2 s i (h1 hs).1 (h1 hs).2⟩, h2⟩

/-- The **miss cost** of allocating in state `s`: 1 when some tainted region has
room but the observation shows none (the oracle hid an admissible candidate),
else 0.  In the aging run this is the 4–5 fresh claims of the first three
seconds. -/
def missCost (obs : Oracle cfg) (s : State cfg) : Nat :=
  if taintedHasSpace s ∧ ¬ obsTaintedHasSpace obs s then 1 else 0

/-- `PStep` tagged with its miss cost (frees cost nothing). -/
inductive OStep (obs : Oracle cfg) (π : Policy cfg) : State cfg → State cfg → Nat → Prop
  | alloc (s : State cfg) (i : Fin cfg.nrSpb) :
      π s = some i → s.live i < cfg.K →
      OStep obs π s ⟨Function.update s.live i (s.live i + 1), max s.peak (s.total + 1)⟩
        (missCost obs s)
  | free (s : State cfg) (i : Fin cfg.nrSpb) :
      0 < s.live i →
      OStep obs π s ⟨Function.update s.live i (s.live i - 1), s.peak⟩ 0

/-- A trace with its accumulated number of misses. -/
inductive Trace (obs : Oracle cfg) (π : Policy cfg) : State cfg → State cfg → Nat → Prop
  | refl (s : State cfg) : Trace obs π s s 0
  | tail {s s' s'' : State cfg} {m k : Nat} :
      Trace obs π s s' m → OStep obs π s' s'' k → Trace obs π s s'' (m + k)

theorem ostep_pstep {obs : Oracle cfg} {π : Policy cfg} {s s' : State cfg} {k : Nat}
    (h : OStep obs π s s' k) : PStep π s s' := by
  cases h with
  | alloc i hpi hlt => exact PStep.alloc _ i hpi hlt
  | free i hpos => exact PStep.free _ i hpos

theorem trace_psteps {obs : Oracle cfg} {π : Policy cfg} {s₀ s : State cfg} {m : Nat}
    (h : Trace obs π s₀ s m) : PSteps π s₀ s := by
  induction h with
  | refl => exact Steps.refl _
  | tail _ hstep ih => exact Steps.tail ih (ostep_pstep hstep)

/-- The inductive invariant with `b` boot-tainted regions and `m` misses so far:
either no region beyond `b + m` is tainted, or the peak once exceeded the
capacity of all but `b + m + 1` of them. -/
def MissInv (b m : Nat) (s : State cfg) : Prop :=
  s.Bounded ∧ (s.nrTainted ≤ b + m ∨ (s.nrTainted - (b + m) - 1) * cfg.K + 1 ≤ s.peak)

theorem missInv_mono {b m m' : Nat} {s : State cfg} (hmm : m ≤ m') (h : MissInv b m s) :
    MissInv b m' s := by
  obtain ⟨hb, h⟩ := h
  refine ⟨hb, ?_⟩
  rcases h with h | h
  · left; omega
  · right
    have : (s.nrTainted - (b + m') - 1) * cfg.K ≤ (s.nrTainted - (b + m) - 1) * cfg.K :=
      Nat.mul_le_mul_right _ (by omega)
    omega

/-- Preservation: a tainted-region allocation keeps the count, a fresh open is
paid for either by the miss counter or, when the oracle hid nothing, by the fact
that every tainted region was full. -/
theorem missInv_step {obs : Oracle cfg} {π : Policy cfg} (hπ : SampledAdmissible obs π)
    {b m k : Nat} {s s' : State cfg} (hi : MissInv b m s) (h : OStep obs π s s' k) :
    MissInv b (m + k) s' := by
  obtain ⟨⟨hK, htp⟩, hinv⟩ := hi
  cases h with
  | alloc i hpi hlt =>
    have htot := total_update s i (s.live i + 1) (max s.peak (s.total + 1))
    have hbd : State.Bounded (cfg := cfg)
        ⟨Function.update s.live i (s.live i + 1), max s.peak (s.total + 1)⟩ := by
      refine ⟨?_, ?_⟩
      · intro j; by_cases hji : j = i
        · subst hji; simp [Function.update_self]; omega
        · simp only [Function.update_of_ne hji]; exact hK j
      · simp only; omega
    by_cases hpos : 0 < s.live i
    · -- into a tainted region: the tainted set is unchanged
      have htaint : State.tainted (cfg := cfg)
          ⟨Function.update s.live i (s.live i + 1), max s.peak (s.total + 1)⟩ = s.tainted := by
        rw [tainted_update_pos s i _ _ (Nat.succ_pos _)]
        exact Finset.insert_eq_of_mem (by simp [State.tainted, hpos])
      refine missInv_mono (Nat.le_add_right m _) ⟨hbd, ?_⟩
      simp only [State.nrTainted, htaint]
      rcases hinv with h | h
      · exact Or.inl h
      · exact Or.inr (le_trans h (le_max_left _ _))
    · -- a fresh region is opened
      have hz : s.live i = 0 := by omega
      have htaint := tainted_update_pos s i (s.live i + 1) (max s.peak (s.total + 1))
        (Nat.succ_pos _)
      have hnotin : i ∉ s.tainted := by simp [State.tainted, hz]
      have hcard : State.nrTainted (cfg := cfg)
          ⟨Function.update s.live i (s.live i + 1), max s.peak (s.total + 1)⟩
          = s.nrTainted + 1 := by
        simp only [State.nrTainted, htaint, Finset.card_insert_of_notMem hnotin]
      refine ⟨hbd, ?_⟩
      rw [hcard]
      unfold missCost
      split_ifs with hmiss
      · -- a miss: the extra region is charged to the miss counter
        rcases hinv with h | h
        · left; omega
        · right
          have : s.nrTainted + 1 - (b + (m + 1)) - 1 = s.nrTainted - (b + m) - 1 := by omega
          rw [this]; exact le_trans h (le_max_left _ _)
      · -- no miss: the oracle hid nothing, so no tainted region had room
        have hnobs : ¬ obsTaintedHasSpace obs s := by
          intro hobs
          have := ((hπ s i hpi).1 hobs).1
          omega
        have hnsp : ¬ taintedHasSpace s := fun hsp => hmiss ⟨hsp, hnobs⟩
        have hfull : ∀ j, 0 < s.live j → s.live j = cfg.K := by
          intro j hj; by_contra hne
          exact hnsp ⟨j, hj, lt_of_le_of_ne (hK j) hne⟩
        have hall := total_of_all_full s hfull
        have hpk : s.total + 1 ≤ max s.peak (s.total + 1) := le_max_right _ _
        have hle : (s.nrTainted + 1 - (b + (m + 0)) - 1) * cfg.K ≤ s.nrTainted * cfg.K :=
          Nat.mul_le_mul_right _ (by omega)
        right
        simp only
        omega
  | free i hpos =>
    change MissInv b m _
    have htot := total_update s i (s.live i - 1) s.peak
    have hsub : State.tainted (cfg := cfg) ⟨Function.update s.live i (s.live i - 1), s.peak⟩
        ⊆ s.tainted := by
      intro j hj
      simp only [State.tainted, Finset.mem_filter, Finset.mem_univ, true_and] at hj ⊢
      by_cases hji : j = i
      · subst hji; simp [Function.update_self] at hj; omega
      · simpa [Function.update_of_ne hji] using hj
    have hle := Finset.card_le_card hsub
    refine ⟨⟨?_, ?_⟩, ?_⟩
    · intro j; by_cases hji : j = i
      · subst hji; simp [Function.update_self]; have := hK j; omega
      · simp only [Function.update_of_ne hji]; exact hK j
    · simp only; omega
    · simp only [State.nrTainted] at hinv hle ⊢
      rcases hinv with h | h
      · left; omega
      · by_cases hz : (State.tainted (cfg := cfg)
            ⟨Function.update s.live i (s.live i - 1), s.peak⟩).card ≤ b + m
        · exact Or.inl hz
        · right
          have : ((State.tainted (cfg := cfg)
              ⟨Function.update s.live i (s.live i - 1), s.peak⟩).card - (b + m) - 1) * cfg.K
              ≤ (s.tainted.card - (b + m) - 1) * cfg.K := Nat.mul_le_mul_right _ (by omega)
          omega

theorem missInv_trace {obs : Oracle cfg} {π : Policy cfg} (hπ : SampledAdmissible obs π)
    {b m : Nat} {s₀ s : State cfg} (h0 : MissInv b 0 s₀) (ht : Trace obs π s₀ s m) :
    MissInv b m s := by
  induction ht with
  | refl => exact h0
  | tail _ hstep ih => exact missInv_step hπ ih hstep

/-- **(c) The bound that holds for a sampled pick**: from any capacity-bounded
start state (boot taint included), tainted regions ≤ boot + ⌈peak/K⌉ + misses.
With the prototype's 4–5 misses on an 8-region guest this is vacuous, which is
what the aging run measured (`findings/08` §2.1: 7 of 8 regions, the same as
v7.3). -/
theorem taint_bound_misses {obs : Oracle cfg} {π : Policy cfg} (hπ : SampledAdmissible obs π)
    {s₀ s : State cfg} {m : Nat} (h0 : s₀.Bounded) (ht : Trace obs π s₀ s m) :
    s.nrTainted ≤ s₀.nrTainted + (s.peak + cfg.K - 1) / cfg.K + m := by
  have hinv0 : MissInv s₀.nrTainted 0 s₀ := ⟨h0, Or.inl (by omega)⟩
  obtain ⟨_, hinv⟩ := missInv_trace hπ hinv0 ht
  have := le_add_ceil cfg.K_pos hinv
  omega

theorem missCost_exact {obs : Oracle cfg} (h : Exact obs) (s : State cfg) : missCost obs s = 0 := by
  unfold missCost
  split_ifs with hc
  · exact absurd ((obsTaintedHasSpace_iff h s).2 hc.1) hc.2
  · rfl

/-- An exact oracle never misses. -/
theorem trace_exact_zero {obs : Oracle cfg} {π : Policy cfg} (h : Exact obs)
    {s₀ s : State cfg} {m : Nat} (ht : Trace obs π s₀ s m) : m = 0 := by
  induction ht with
  | refl => rfl
  | tail _ hstep ih =>
    subst ih
    cases hstep with
    | alloc i _ _ => simp [missCost_exact h]
    | free => rfl

/-- **(a) The exact bound under an exact oracle**, from any bounded start state:
tainted ≤ boot + ⌈peak/K⌉. -/
theorem taint_bound_exact {obs : Oracle cfg} {π : Policy cfg} (h : Exact obs)
    (hπ : SampledAdmissible obs π) {s₀ s : State cfg} {m : Nat}
    (h0 : s₀.Bounded) (ht : Trace obs π s₀ s m) :
    s.nrTainted ≤ s₀.nrTainted + (s.peak + cfg.K - 1) / cfg.K := by
  have h1 := taint_bound_misses hπ h0 ht
  have h2 := trace_exact_zero h ht
  omega

/-- From an empty zone the exact case is literally `Proposal.taint_bound_policy`. -/
theorem taint_bound_exact_init {obs : Oracle cfg} {π : Policy cfg} (h : Exact obs)
    (hπ : SampledAdmissible obs π) {s : State cfg} {m : Nat}
    (ht : Trace obs π (init cfg) s m) :
    s.nrTainted ≤ (s.peak + cfg.K - 1) / cfg.K :=
  taint_bound_policy ((sampledAdmissible_iff_admissible h π).1 hπ) (trace_psteps ht)

/-- The prototype's pick, abstractly: if the sample shows a tainted region with a
buddy take one of those, else open a clean one — `Proposal.canonical` with the
observed predicate in place of the true one. -/
def sampledCanonical (obs : Oracle cfg)
    (pickSeen pickEmpty : State cfg → Option (Fin cfg.nrSpb)) : Policy cfg :=
  fun s => if obsTaintedHasSpace obs s then pickSeen s else pickEmpty s

theorem sampledCanonical_admissible (obs : Oracle cfg)
    (pickSeen pickEmpty : State cfg → Option (Fin cfg.nrSpb))
    (hS : ∀ s i, pickSeen s = some i → 0 < s.live i ∧ obs s i = true)
    (hE : ∀ s i, pickEmpty s = some i → s.live i = 0) :
    SampledAdmissible obs (sampledCanonical obs pickSeen pickEmpty) := by
  intro s i hi
  unfold sampledCanonical at hi
  split_ifs at hi with hsp
  · exact ⟨fun _ => hS s i hi, fun h => absurd hsp h⟩
  · exact ⟨fun h => absurd h hsp, fun _ => hE s i hi⟩

/-! ### (b) Counter-model: two regions of capacity 2, the oracle hides once -/

/-- Two regions, `K = 2`. -/
abbrev cfg2 : Config := ⟨2, 2, by decide⟩

/-- A sound oracle that reports no space at all in the one state `live = (1, 0)`:
the moment after the first page tainted region 0, exactly as the 64-entry sample
missed region 8 at +0.5 s of the churn (`findings/08` §2.2). -/
def hideOnce : Oracle cfg2 := fun s i =>
  decide (s.live i < cfg2.K) && !decide (s.live 0 = 1 ∧ s.live 1 = 0)

theorem hideOnce_sound : Sound hideOnce := by
  intro s i h
  simp only [hideOnce, Bool.and_eq_true, decide_eq_true_eq] at h
  exact h.1

def pickSeen2 (s : State cfg2) : Option (Fin cfg2.nrSpb) :=
  if 0 < s.live 0 ∧ hideOnce s 0 = true then some 0
  else if 0 < s.live 1 ∧ hideOnce s 1 = true then some 1 else none

def pickEmpty2 (s : State cfg2) : Option (Fin cfg2.nrSpb) :=
  if s.live 0 = 0 then some 0 else if s.live 1 = 0 then some 1 else none

/-- The sampled canonical policy on `cfg2` with the hiding oracle. -/
def πhide : Policy cfg2 := sampledCanonical hideOnce pickSeen2 pickEmpty2

theorem πhide_sampledAdmissible : SampledAdmissible hideOnce πhide := by
  apply sampledCanonical_admissible
  · intro s i h
    unfold pickSeen2 at h
    split_ifs at h with h0 h1 <;> cases h <;> assumption
  · intro s i h
    unfold pickEmpty2 at h
    split_ifs at h with h0 h1 <;> cases h <;> assumption

/-- After one page: region 0 tainted with room. -/
def s1 : State cfg2 :=
  ⟨Function.update (init cfg2).live 0 ((init cfg2).live 0 + 1),
   max (init cfg2).peak ((init cfg2).total + 1)⟩

/-- After the second page: the oracle hid region 0, the policy opened region 1. -/
def s2 : State cfg2 :=
  ⟨Function.update s1.live 1 (s1.live 1 + 1), max s1.peak (s1.total + 1)⟩

theorem trace_s2 :
    Trace hideOnce πhide (init cfg2) s2
      ((0 + missCost hideOnce (init cfg2)) + missCost hideOnce s1) :=
  Trace.tail (Trace.tail (Trace.refl _) (OStep.alloc _ 0 (by decide) (by decide)))
    (OStep.alloc _ 1 (by decide) (by decide))

theorem misses_s2 : (0 + missCost hideOnce (init cfg2)) + missCost hideOnce s1 = 1 := by decide

/-- **(b)** A sound but incomplete oracle breaks the bound: a sampled-admissible
policy reaches two tainted regions with peak demand 2 and `K = 2`, where the
bound allows ⌈2/2⌉ = 1. -/
theorem sampled_bound_fails :
    ∃ s : State cfg2, PSteps πhide (init cfg2) s ∧
      (s.peak + cfg2.K - 1) / cfg2.K < s.nrTainted :=
  ⟨s2, trace_psteps trace_s2, by decide⟩

/-- The same trace has exactly one miss, and the miss-counted bound of
`taint_bound_misses` is met with equality: the weakened bound is tight. -/
theorem sampled_one_miss :
    Trace hideOnce πhide (init cfg2) s2 1 ∧
      s2.nrTainted = (s2.peak + cfg2.K - 1) / cfg2.K + 1 :=
  ⟨by rw [← misses_s2]; exact trace_s2, by decide⟩

end Sampled

/-! ## 2. Gap 2 — movable allocations consume the capacity K relies on -/

namespace MovableSide

/-- The bin model with movable content: `live` non-movable and `mov` movable pages
per region, both occupying the region's `K` slots; `peak` is the peak of the
non-movable total, as before.  Tainted still means `0 < live`; a region's free
capacity is `K - live - mov`. -/
structure MState (cfg : Config) where
  live : Fin cfg.nrSpb → Nat
  mov : Fin cfg.nrSpb → Nat
  peak : Nat

namespace MState

variable (s : MState cfg)

/-- The non-movable projection, a `BinModel.State`. -/
def proj : State cfg := ⟨s.live, s.peak⟩
def total : Nat := s.proj.total
def nrTainted : Nat := s.proj.nrTainted
/-- Free capacity of a region. -/
def freeIn (i : Fin cfg.nrSpb) : Nat := cfg.K - (s.live i + s.mov i)
/-- Some tainted region has free capacity (what an exact oracle reports). -/
def taintedHasSpace : Prop := ∃ j, 0 < s.live j ∧ s.live j + s.mov j < cfg.K

instance : Decidable s.taintedHasSpace := by unfold taintedHasSpace; infer_instance

structure Bounded : Prop where
  le_K : ∀ i, s.live i + s.mov i ≤ cfg.K
  total_le_peak : s.total ≤ s.peak

end MState

/-- The movable-side rules: when a movable page may enter region `i`, and which
clean regions the fresh rule may open. -/
structure Rules (cfg : Config) where
  mov : MState cfg → Fin cfg.nrSpb → Prop
  openFresh : MState cfg → Fin cfg.nrSpb → Prop

/-- No movable-side rule: v7.3 and the prototype (`findings/08` §3.5). -/
abbrev Rules.none : Rules cfg := ⟨fun _ _ => True, fun _ _ => True⟩

/-- **R5 with a reserve of `r`** (`findings/04` §2 R5, §3.3–3.4): a movable page
may enter a tainted region only if `r` slots stay free after it; a clean region
is opened for non-movable content only if it has `r` slots free.  Movable pages
go anywhere in clean regions.  `r = K` is the strong form — no movable page in a
tainted region, open only empty regions (`reserve_K_mov`, `reserve_K_openFresh`).

**What the kernel must enforce for `vm.steer_reserve = r`** (`Combined.taint_bound_general`
and its corollaries): (i) a movable allocation (or an evacuation target, or a compaction
migration target) may not take a tainted region below `r` free slots — in the model a
movable page enters tainted `i` only if `live i + mov i + 1 + r ≤ K`; (ii) the fresh rule
may open a clean region only if it has at least `r` free slots (`mov i + r ≤ K`), otherwise
the newly tainted region starts below its reserve and counts as a breach; (iii) non-movable
allocations may use the reserve (they are what it is for).  The guaranteed count is then
boot + ⌈peak/r⌉, so `r` is the unit of the bound: `r = K/2` buys twice as many tainted
regions for the same peak as `r = K`.  `Rules.escape` below is the "while a clean region
has room" relaxation of (i). -/
abbrev Rules.reserve (r : Nat) : Rules cfg :=
  ⟨fun s i => s.live i = 0 ∨ s.live i + s.mov i + 1 + r ≤ cfg.K,
   fun s i => s.mov i + r ≤ cfg.K⟩

/-- **R5 with an escape clause** (`findings/04` §3.3: "keep movable allocations out of
tainted regions *while a clean region has room*"): the reserve rule, except that when
every clean region is full a movable page may enter a tainted region anyway.  The fresh
rule is unchanged.  Each such entry that crosses the reserve line is a *breach*
(`Combined.movBreach`), and the bound degrades by one region per breached region
(`Combined.taint_bound_general`, `Combined.escape_bound_fails`); a breach is possible
only when the live movable content is at least `(regions − tainted) · K`
(`Combined.escape_breach_clean_full`, `Combined.clean_full_movable_demand`). -/
abbrev Rules.escape (r : Nat) : Rules cfg :=
  ⟨fun s i => s.live i = 0 ∨ s.live i + s.mov i + 1 + r ≤ cfg.K ∨
      (∀ j, s.live j = 0 → cfg.K ≤ s.mov j),
   fun s i => s.mov i + r ≤ cfg.K⟩

/-- Steps.  Non-movable placement is the steering discipline under an *exact*
oracle (`allocFresh` requires that no tainted region has room); movable
allocation and free change `mov` only, subject to `R.mov`; `evacuate` is the
background worker of `findings/04` §3.4 moving one movable page out of a tainted
region into a clean region with room (it never needs `R.mov`: movable content may
go anywhere in a clean region). -/
inductive MStep (R : Rules cfg) : MState cfg → MState cfg → Prop
  | allocTainted (s : MState cfg) (i : Fin cfg.nrSpb) :
      0 < s.live i → s.live i + s.mov i < cfg.K →
      MStep R s ⟨Function.update s.live i (s.live i + 1), s.mov, max s.peak (s.total + 1)⟩
  | allocFresh (s : MState cfg) (i : Fin cfg.nrSpb) :
      s.live i = 0 → s.mov i < cfg.K → R.openFresh s i →
      (∀ j, 0 < s.live j → cfg.K ≤ s.live j + s.mov j) →
      MStep R s ⟨Function.update s.live i 1, s.mov, max s.peak (s.total + 1)⟩
  | freeNM (s : MState cfg) (i : Fin cfg.nrSpb) :
      0 < s.live i →
      MStep R s ⟨Function.update s.live i (s.live i - 1), s.mov, s.peak⟩
  | allocMov (s : MState cfg) (i : Fin cfg.nrSpb) :
      R.mov s i → s.live i + s.mov i < cfg.K →
      MStep R s ⟨s.live, Function.update s.mov i (s.mov i + 1), s.peak⟩
  | freeMov (s : MState cfg) (i : Fin cfg.nrSpb) :
      0 < s.mov i →
      MStep R s ⟨s.live, Function.update s.mov i (s.mov i - 1), s.peak⟩
  | evacuate (s : MState cfg) (i j : Fin cfg.nrSpb) :
      0 < s.live i → 0 < s.mov i → s.live j = 0 → s.mov j < cfg.K →
      MStep R s ⟨s.live, Function.update (Function.update s.mov i (s.mov i - 1)) j (s.mov j + 1),
        s.peak⟩

inductive MSteps (R : Rules cfg) : MState cfg → MState cfg → Prop
  | refl (s : MState cfg) : MSteps R s s
  | tail {s s' s'' : MState cfg} : MSteps R s s' → MStep R s' s'' → MSteps R s s''

def minit (cfg : Config) : MState cfg := ⟨fun _ => 0, fun _ => 0, 0⟩

theorem reserve_K_mov (s : MState cfg) (i : Fin cfg.nrSpb) :
    (Rules.reserve cfg.K).mov s i ↔ s.live i = 0 := by
  simp only
  constructor
  · rintro (h | h)
    · exact h
    · omega
  · exact Or.inl

theorem reserve_K_openFresh (s : MState cfg) (i : Fin cfg.nrSpb) :
    (Rules.reserve cfg.K).openFresh s i ↔ s.mov i = 0 := by
  simp only; omega

/-! ### (a) Counter-model: one movable page fills the only tainted region -/

open Sampled (cfg2)

/-- Region 0 tainted by one page. -/
def m1 : MState cfg2 :=
  ⟨Function.update (minit cfg2).live 0 1, (minit cfg2).mov,
   max (minit cfg2).peak ((minit cfg2).total + 1)⟩

/-- A movable page lands in region 0, which is now full (`1 + 1 = K`). -/
def m2 : MState cfg2 := ⟨m1.live, Function.update m1.mov 0 (m1.mov 0 + 1), m1.peak⟩

/-- The next non-movable page has no tainted region with room, so the exact,
admissible fresh rule opens region 1. -/
def m3 : MState cfg2 :=
  ⟨Function.update m2.live 1 1, m2.mov, max m2.peak (m2.total + 1)⟩

theorem msteps_m3 : MSteps Rules.none (minit cfg2) m3 :=
  MSteps.tail (MSteps.tail (MSteps.tail (MSteps.refl _)
    (MStep.allocFresh _ 0 (by decide) (by decide) trivial (by decide)))
    (MStep.allocMov _ 0 trivial (by decide)))
    (MStep.allocFresh _ 1 (by decide) (by decide) trivial (by decide))

/-- **(a)** Without a movable-side rule the bound fails under an exact oracle:
two tainted regions with peak non-movable demand 2 and `K = 2`, where
⌈2/2⌉ = 1.  This is the memory-full pilot of `findings/08` §3.5 in two regions. -/
theorem movable_bound_fails :
    ∃ s : MState cfg2, MSteps Rules.none (minit cfg2) s ∧
      (s.peak + cfg2.K - 1) / cfg2.K < s.nrTainted :=
  ⟨m3, msteps_m3, by decide⟩

/-- The movable step of that trace is what every reserve `r ≥ 1` forbids. -/
theorem movable_step_violates_reserve (r : Nat) (hr : 1 ≤ r) :
    ¬ (Rules.reserve (cfg := cfg2) r).mov m1 0 := by
  simp [m1, minit]
  omega

/-! ### (b) The invariant R5 preserves and the bound under it -/

/-- Invariant under `Rules.reserve r` with `b` boot-tainted regions: capacities
respected, every tainted region has at most `K - r` movable pages (so at least
`r` slots are non-movable when it is full), and the peak accounts for all but
`b + 1` tainted regions at `r` pages each. -/
def ReserveInv (r b : Nat) (s : MState cfg) : Prop :=
  s.Bounded ∧ (∀ i, 0 < s.live i → s.mov i + r ≤ cfg.K) ∧
  (s.nrTainted ≤ b ∨ (s.nrTainted - b - 1) * r + 1 ≤ s.peak)

theorem reserveInv_step {r b : Nat} {s s' : MState cfg}
    (hi : ReserveInv r b s) (h : MStep (Rules.reserve r) s s') : ReserveInv r b s' := by
  obtain ⟨⟨hK, htp⟩, hres, hinv⟩ := hi
  cases h with
  | allocTainted i hpos hlt =>
    have htot := total_update (cfg := cfg) ⟨s.live, s.peak⟩ i (s.live i + 1)
      (max s.peak (s.total + 1))
    have htaint := tainted_update_pos (cfg := cfg) ⟨s.live, s.peak⟩ i (s.live i + 1)
      (max s.peak (s.total + 1)) (Nat.succ_pos _)
    have hmem : i ∈ State.tainted (cfg := cfg) ⟨s.live, s.peak⟩ := by simp [State.tainted, hpos]
    rw [Finset.insert_eq_of_mem hmem] at htaint
    simp only [MState.total, MState.nrTainted, MState.proj, State.nrTainted] at *
    refine ⟨⟨?_, ?_⟩, ?_, ?_⟩
    · intro j; by_cases hji : j = i
      · subst hji; simp [Function.update_self]; omega
      · simp only [Function.update_of_ne hji]; exact hK j
    · simp only [MState.total, MState.proj]; omega
    · intro j hj; by_cases hji : j = i
      · subst hji; exact hres j hpos
      · simp only [Function.update_of_ne hji] at hj; exact hres j hj
    · simp only [MState.nrTainted, MState.proj, State.nrTainted]
      rw [htaint]
      rcases hinv with h | h
      · exact Or.inl h
      · exact Or.inr (le_trans h (le_max_left _ _))
  | allocFresh i hz hmov hopen hfull =>
    have hopen' : s.mov i + r ≤ cfg.K := hopen
    have htot := total_update (cfg := cfg) ⟨s.live, s.peak⟩ i 1 (max s.peak (s.total + 1))
    have htaint := tainted_update_pos (cfg := cfg) ⟨s.live, s.peak⟩ i 1
      (max s.peak (s.total + 1)) Nat.one_pos
    have hnotin : i ∉ State.tainted (cfg := cfg) ⟨s.live, s.peak⟩ := by simp [State.tainted, hz]
    have hlive : ∀ j, 0 < s.live j → r ≤ s.live j := by
      intro j hj; have := hfull j hj; have := hres j hj; have := hK j; omega
    have hge := nrTainted_mul_le_total (cfg := cfg) ⟨s.live, s.peak⟩ r hlive
    simp only [MState.total, MState.nrTainted, MState.proj, State.nrTainted] at *
    refine ⟨⟨?_, ?_⟩, ?_, Or.inr ?_⟩
    · intro j; by_cases hji : j = i
      · subst hji; simp [Function.update_self]; omega
      · simp only [Function.update_of_ne hji]; exact hK j
    · simp only [MState.total, MState.proj]; omega
    · intro j hj; by_cases hji : j = i
      · subst hji; exact hopen'
      · simp only [Function.update_of_ne hji] at hj; exact hres j hj
    · simp only [MState.nrTainted, MState.proj, State.nrTainted]
      rw [htaint, Finset.card_insert_of_notMem hnotin]
      have hpk : State.total (cfg := cfg) ⟨s.live, s.peak⟩ + 1
          ≤ max s.peak (State.total (cfg := cfg) ⟨s.live, s.peak⟩ + 1) := le_max_right _ _
      have hle : ((State.tainted (cfg := cfg) ⟨s.live, s.peak⟩).card + 1 - b - 1) * r
          ≤ (State.tainted (cfg := cfg) ⟨s.live, s.peak⟩).card * r :=
        Nat.mul_le_mul_right _ (by omega)
      omega
  | freeNM i hpos =>
    have htot := total_update (cfg := cfg) ⟨s.live, s.peak⟩ i (s.live i - 1) s.peak
    have hsub : State.tainted (cfg := cfg) ⟨Function.update s.live i (s.live i - 1), s.peak⟩
        ⊆ State.tainted (cfg := cfg) ⟨s.live, s.peak⟩ := by
      intro j hj
      simp only [State.tainted, Finset.mem_filter, Finset.mem_univ, true_and] at hj ⊢
      by_cases hji : j = i
      · subst hji; simp [Function.update_self] at hj; omega
      · simpa [Function.update_of_ne hji] using hj
    have hle := Finset.card_le_card hsub
    simp only [MState.total, MState.nrTainted, MState.proj, State.nrTainted] at *
    refine ⟨⟨?_, ?_⟩, ?_, ?_⟩
    · intro j; by_cases hji : j = i
      · subst hji; simp [Function.update_self]; have := hK j; omega
      · simp only [Function.update_of_ne hji]; exact hK j
    · simp only [MState.total, MState.proj]; omega
    · intro j hj; by_cases hji : j = i
      · subst hji; simp only [Function.update_self] at hj; exact hres j (by omega)
      · simp only [Function.update_of_ne hji] at hj; exact hres j hj
    · simp only [MState.nrTainted, MState.proj, State.nrTainted]
      rcases hinv with h | h
      · left; omega
      · by_cases hz : (State.tainted (cfg := cfg)
            ⟨Function.update s.live i (s.live i - 1), s.peak⟩).card ≤ b
        · exact Or.inl hz
        · right
          have : ((State.tainted (cfg := cfg)
              ⟨Function.update s.live i (s.live i - 1), s.peak⟩).card - b - 1) * r
              ≤ ((State.tainted (cfg := cfg) ⟨s.live, s.peak⟩).card - b - 1) * r :=
            Nat.mul_le_mul_right _ (by omega)
          omega
  | allocMov i hrule hlt =>
    have hrule' : s.live i = 0 ∨ s.live i + s.mov i + 1 + r ≤ cfg.K := hrule
    refine ⟨⟨?_, htp⟩, ?_, hinv⟩
    · intro j; by_cases hji : j = i
      · subst hji; simp [Function.update_self]; omega
      · simp only [Function.update_of_ne hji]; exact hK j
    · intro j hj; by_cases hji : j = i
      · subst hji
        have hj' : 0 < s.live j := hj
        simp only [Function.update_self]
        rcases hrule' with h | h <;> omega
      · simp only [Function.update_of_ne hji]; exact hres j hj
  | freeMov i hpos =>
    refine ⟨⟨?_, htp⟩, ?_, hinv⟩
    · intro j; by_cases hji : j = i
      · subst hji; simp [Function.update_self]; have := hK j; omega
      · simp only [Function.update_of_ne hji]; exact hK j
    · intro j hj; by_cases hji : j = i
      · subst hji; simp only [Function.update_self]; have := hres j hj; omega
      · simp only [Function.update_of_ne hji]; exact hres j hj
  | evacuate i j hi hmi hj hmj =>
    refine ⟨⟨?_, htp⟩, ?_, hinv⟩
    · intro l; by_cases hlj : l = j
      · subst hlj; simp only [Function.update_self]; omega
      · simp only [Function.update_of_ne hlj]
        by_cases hli : l = i
        · subst hli; simp only [Function.update_self]; have := hK l; omega
        · simp only [Function.update_of_ne hli]; exact hK l
    · intro l hl
      have hl' : 0 < s.live l := hl
      by_cases hlj : l = j
      · subst hlj; omega
      · simp only [Function.update_of_ne hlj]
        by_cases hli : l = i
        · subst hli; simp only [Function.update_self]; have := hres l hl'; omega
        · simp only [Function.update_of_ne hli]; exact hres l hl'

theorem reserveInv_steps {r b : Nat} {s₀ s : MState cfg}
    (hi : ReserveInv r b s₀) (hs : MSteps (Rules.reserve r) s₀ s) : ReserveInv r b s := by
  induction hs with
  | refl => exact hi
  | tail _ h ih => exact reserveInv_step ih h

/-- **(b) The bound restated under R5**: with a reserve of `r` per tainted region,
from any start state satisfying the invariant (boot taint included),
tainted ≤ boot + ⌈peak/r⌉.  With `r = K` this is the original bound; `K` in
`BinModel.taint_bound` was always the capacity *reserved for non-movable content*,
which without a movable-side rule is whatever the page cache and anon churn leave
(`findings/08` §3.5).  Evacuation (`MStep.evacuate`) is covered: it keeps the invariant,
so the background worker cannot break the bound; it is not *needed* for the bound — its
job is liveness, keeping a tainted region with room available, which this file does not
prove. -/
theorem taint_bound_reserve {r : Nat} (hr : 0 < r) {s₀ s : MState cfg}
    (h0 : s₀.Bounded) (hres : ∀ i, 0 < s₀.live i → s₀.mov i + r ≤ cfg.K)
    (hs : MSteps (Rules.reserve r) s₀ s) :
    s.nrTainted ≤ s₀.nrTainted + (s.peak + r - 1) / r := by
  have hinv0 : ReserveInv r s₀.nrTainted s₀ := ⟨h0, hres, Or.inl le_rfl⟩
  obtain ⟨_, _, hinv⟩ := reserveInv_steps hinv0 hs
  exact le_add_ceil hr hinv

theorem minit_bounded : (minit cfg).Bounded :=
  ⟨fun _ => by simp [minit], by simp [MState.total, MState.proj, State.total, minit]⟩

/-- From an empty zone: tainted ≤ ⌈peak/r⌉. -/
theorem taint_bound_reserve_init {r : Nat} (hr : 0 < r) {s : MState cfg}
    (hs : MSteps (Rules.reserve r) (minit cfg) s) :
    s.nrTainted ≤ (s.peak + r - 1) / r := by
  have := taint_bound_reserve hr minit_bounded (fun i h => by simp [minit] at h) hs
  simpa [MState.nrTainted, MState.proj, State.nrTainted, State.tainted, minit] using this

end MovableSide

/-! ## 3. Both gaps together: a sampled oracle over the movable model, with breaches -/

namespace Combined

open MovableSide

/-- An oracle over the movable model: per region, "a free buddy was seen". -/
abbrev MOracle (cfg : Config) := MState cfg → Fin cfg.nrSpb → Bool
/-- A placement policy over the movable model. -/
abbrev MPolicy (cfg : Config) := MState cfg → Option (Fin cfg.nrSpb)

def MSound (obs : MOracle cfg) : Prop := ∀ s i, obs s i = true → s.live i + s.mov i < cfg.K
def MComplete (obs : MOracle cfg) : Prop :=
  ∀ s i, 0 < s.live i → s.live i + s.mov i < cfg.K → obs s i = true
def MExact (obs : MOracle cfg) : Prop := MSound obs ∧ MComplete obs

/-- The per-region index over the movable model. -/
def indexOracleM (cfg : Config) : MOracle cfg := fun s i => decide (s.live i + s.mov i < cfg.K)

theorem indexOracleM_exact : MExact (indexOracleM cfg) :=
  ⟨fun _ _ h => by simpa [indexOracleM] using h,
   fun _ _ _ h => by simpa [indexOracleM] using h⟩

def obsTaintedHasSpace (obs : MOracle cfg) (s : MState cfg) : Prop :=
  ∃ j, 0 < s.live j ∧ obs s j = true

instance (obs : MOracle cfg) (s : MState cfg) : Decidable (obsTaintedHasSpace obs s) := by
  unfold obsTaintedHasSpace; infer_instance

theorem obsTaintedHasSpace_iff {obs : MOracle cfg} (h : MExact obs) (s : MState cfg) :
    obsTaintedHasSpace obs s ↔ s.taintedHasSpace := by
  constructor
  · rintro ⟨j, hj, ho⟩; exact ⟨j, hj, h.1 s j ho⟩
  · rintro ⟨j, hj, hlt⟩; exact ⟨j, hj, h.2 s j hj hlt⟩

/-- `Sampled.SampledAdmissible` over the movable model. -/
def MSampledAdmissible (obs : MOracle cfg) (π : MPolicy cfg) : Prop :=
  ∀ s i, π s = some i →
    (obsTaintedHasSpace obs s → 0 < s.live i ∧ obs s i = true) ∧
    (¬ obsTaintedHasSpace obs s → s.live i = 0)

def msampledCanonical (obs : MOracle cfg)
    (pickSeen pickEmpty : MState cfg → Option (Fin cfg.nrSpb)) : MPolicy cfg :=
  fun s => if obsTaintedHasSpace obs s then pickSeen s else pickEmpty s

theorem msampledCanonical_admissible (obs : MOracle cfg)
    (pickSeen pickEmpty : MState cfg → Option (Fin cfg.nrSpb))
    (hS : ∀ s i, pickSeen s = some i → 0 < s.live i ∧ obs s i = true)
    (hE : ∀ s i, pickEmpty s = some i → s.live i = 0) :
    MSampledAdmissible obs (msampledCanonical obs pickSeen pickEmpty) := by
  intro s i hi
  unfold msampledCanonical at hi
  split_ifs at hi with hsp
  · exact ⟨fun _ => hS s i hi, fun h => absurd hsp h⟩
  · exact ⟨fun h => absurd h hsp, fun _ => hE s i hi⟩

/-- Oracle miss, as in `Sampled.missCost`. -/
def missCost (obs : MOracle cfg) (s : MState cfg) : Nat :=
  if s.taintedHasSpace ∧ ¬ obsTaintedHasSpace obs s then 1 else 0

/-- Tainted regions whose movable content has eaten into the reserve `r`. -/
def breached (r : Nat) (s : MState cfg) : Finset (Fin cfg.nrSpb) :=
  Finset.univ.filter (fun i => 0 < s.live i ∧ cfg.K < s.mov i + r)

/-- A movable page entering tainted region `i` *crosses* the reserve line: 1 when the
region was within its reserve before and is not after.  Later pages into an already
breached region cost nothing — the count is per region, not per page. -/
def movBreach (r : Nat) (s : MState cfg) (i : Fin cfg.nrSpb) : Nat :=
  if 0 < s.live i ∧ s.mov i + r ≤ cfg.K ∧ cfg.K < s.mov i + 1 + r then 1 else 0

/-- Opening a clean region that has fewer than `r` free slots: the new tainted region
starts breached.  `Rules.reserve` and `Rules.escape` forbid it (`openBreach_zero`). -/
def openBreach (r : Nat) (s : MState cfg) (i : Fin cfg.nrSpb) : Nat :=
  if s.live i = 0 ∧ cfg.K < s.mov i + r then 1 else 0

/-- The **free gate** `F s i`: when a non-movable page of region `i` may be returned.
`freeAlways` is the bin model (a page's content dies when it is freed);
`freeNever` is the **conservative reading** of `findings/09` §4.5 — the kernel's unit of
survival is the slab page, a claimed block stays non-movable until the last long-lived
object in any of its ≈ 500 pages dies, and after 3 h of churn 55 of 55 residue blocks
stayed pinned through every reclaim knob, so at the time scale of the experiments a
claimed slot is permanent.  Any `F` in between is a lifetime model ("the slot's last
object died"); the model cannot observe object lifetimes, and the theorems do not need
to: every bound below holds for every `F`, because frees only ever shrink the tainted
set (`gstep_nrTainted_le`), and under `freeNever` the tainted count is *exactly*
boot + fresh claims (`gtrace_nrTainted_eq`), which is what the kernel's `claim_fresh`
counter measures. -/
abbrev FreeGate (cfg : Config) := MState cfg → Fin cfg.nrSpb → Prop
abbrev freeAlways : FreeGate cfg := fun _ _ => True
abbrev freeNever : FreeGate cfg := fun _ _ => False

/-- The general step: policy-driven non-movable placement under a sampled oracle,
movable allocation/free under `R`, evacuation, non-movable frees gated by `F`; tagged
with (misses, breaches, fresh claims). -/
inductive GStep (F : FreeGate cfg) (R : Rules cfg) (obs : MOracle cfg) (π : MPolicy cfg)
    (r : Nat) : MState cfg → MState cfg → Nat → Nat → Nat → Prop
  | alloc (s : MState cfg) (i : Fin cfg.nrSpb) :
      π s = some i → s.live i + s.mov i < cfg.K → (s.live i = 0 → R.openFresh s i) →
      GStep F R obs π r s
        ⟨Function.update s.live i (s.live i + 1), s.mov, max s.peak (s.total + 1)⟩
        (missCost obs s) (openBreach r s i) (if s.live i = 0 then 1 else 0)
  | freeNM (s : MState cfg) (i : Fin cfg.nrSpb) :
      0 < s.live i → F s i →
      GStep F R obs π r s ⟨Function.update s.live i (s.live i - 1), s.mov, s.peak⟩ 0 0 0
  | allocMov (s : MState cfg) (i : Fin cfg.nrSpb) :
      R.mov s i → s.live i + s.mov i < cfg.K →
      GStep F R obs π r s ⟨s.live, Function.update s.mov i (s.mov i + 1), s.peak⟩
        0 (movBreach r s i) 0
  | freeMov (s : MState cfg) (i : Fin cfg.nrSpb) :
      0 < s.mov i →
      GStep F R obs π r s ⟨s.live, Function.update s.mov i (s.mov i - 1), s.peak⟩ 0 0 0
  | evacuate (s : MState cfg) (i j : Fin cfg.nrSpb) :
      0 < s.live i → 0 < s.mov i → s.live j = 0 → s.mov j < cfg.K →
      GStep F R obs π r s
        ⟨s.live, Function.update (Function.update s.mov i (s.mov i - 1)) j (s.mov j + 1), s.peak⟩
        0 0 0

inductive GTrace (F : FreeGate cfg) (R : Rules cfg) (obs : MOracle cfg) (π : MPolicy cfg)
    (r : Nat) : MState cfg → MState cfg → Nat → Nat → Nat → Prop
  | refl (s : MState cfg) : GTrace F R obs π r s s 0 0 0
  | tail {s s' s'' : MState cfg} {m k β l f g : Nat} :
      GTrace F R obs π r s s' m β f → GStep F R obs π r s' s'' k l g →
      GTrace F R obs π r s s'' (m + k) (β + l) (f + g)

/-- The composed invariant: capacities, at most `β` breached regions, and the peak
accounts for all but `b + m + β + 1` tainted regions at `r` non-movable pages each. -/
def GInv (r b m β : Nat) (s : MState cfg) : Prop :=
  s.Bounded ∧ (breached r s).card ≤ β ∧
  (s.nrTainted ≤ b + m + β ∨ (s.nrTainted - (b + m + β) - 1) * r + 1 ≤ s.peak)

theorem count_mono {n n' c c' p p' r : Nat} (hn : n' ≤ n) (hc : c ≤ c') (hp : p ≤ p')
    (h : n ≤ c ∨ (n - c - 1) * r + 1 ≤ p) : n' ≤ c' ∨ (n' - c' - 1) * r + 1 ≤ p' := by
  rcases h with h | h
  · left; omega
  · right
    have := Nat.mul_le_mul_right r (show n' - c' - 1 ≤ n - c - 1 by omega)
    omega

/-- With every tainted region full, the unbreached ones hold at least `r` non-movable
pages each. -/
theorem total_ge_unbreached (s : MState cfg) (r : Nat) (hK : ∀ j, s.live j + s.mov j ≤ cfg.K)
    (hfull : ∀ j, 0 < s.live j → cfg.K ≤ s.live j + s.mov j) :
    (s.nrTainted - (breached r s).card) * r ≤ s.total := by
  have hsub : breached r s ⊆ State.tainted (cfg := cfg) ⟨s.live, s.peak⟩ := by
    intro j hj
    simp only [breached, State.tainted, Finset.mem_filter, Finset.mem_univ, true_and] at hj ⊢
    exact hj.1
  have hge : ∀ j ∈ State.tainted (cfg := cfg) ⟨s.live, s.peak⟩ \ breached r s, r ≤ s.live j := by
    intro j hj
    simp only [breached, State.tainted, Finset.mem_sdiff, Finset.mem_filter, Finset.mem_univ,
      true_and, not_and, not_lt] at hj
    have := hfull j hj.1; have := hK j; have := hj.2 hj.1; omega
  have h1 := Finset.card_nsmul_le_sum _ s.live r hge
  have h2 : ∑ j ∈ State.tainted (cfg := cfg) ⟨s.live, s.peak⟩ \ breached r s, s.live j
      ≤ ∑ j ∈ State.tainted (cfg := cfg) ⟨s.live, s.peak⟩, s.live j :=
    Finset.sum_le_sum_of_subset Finset.sdiff_subset
  have h3 := Finset.card_sdiff_of_subset hsub
  simp only [MState.nrTainted, MState.total, MState.proj, State.nrTainted]
  rw [total_eq_sum_tainted]
  simp only [smul_eq_mul] at h1
  rw [h3] at h1
  exact le_trans h1 h2

/-- Preservation of the composed invariant. -/
theorem ginv_step {F : FreeGate cfg} {R : Rules cfg} {obs : MOracle cfg} {π : MPolicy cfg} {r : Nat}
    (hπ : MSampledAdmissible obs π) {b m β k l g : Nat} {s s' : MState cfg}
    (hi : GInv r b m β s) (h : GStep F R obs π r s s' k l g) : GInv r b (m + k) (β + l) s' := by
  obtain ⟨⟨hK, htp⟩, hβ, hinv⟩ := hi
  cases h with
  | alloc i hpi hlt hopen =>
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
    · -- into a tainted region
      have hmem : i ∈ State.tainted (cfg := cfg) ⟨s.live, s.peak⟩ := by simp [State.tainted, hpos]
      rw [Finset.insert_eq_of_mem hmem] at htaint
      have hbr : breached r ⟨Function.update s.live i (s.live i + 1), s.mov,
          max s.peak (s.total + 1)⟩ ⊆ breached r s := by
        intro j hj
        simp only [breached, Finset.mem_filter, Finset.mem_univ, true_and] at hj ⊢
        by_cases hji : j = i
        · subst hji; exact ⟨hpos, hj.2⟩
        · simpa [Function.update_of_ne hji] using hj
      have hob : openBreach r s i = 0 := by
        unfold openBreach; split_ifs with hc
        · omega
        · rfl
      refine ⟨hbd, le_trans (Finset.card_le_card hbr) (by omega), ?_⟩
      simp only [MState.nrTainted, MState.proj, State.nrTainted] at hinv ⊢
      rw [htaint]
      exact count_mono le_rfl (by omega) (le_max_left _ _) hinv
    · -- a fresh region is opened
      have hz : s.live i = 0 := by omega
      have hnotin : i ∉ State.tainted (cfg := cfg) ⟨s.live, s.peak⟩ := by simp [State.tainted, hz]
      have hbr : (breached r ⟨Function.update s.live i (s.live i + 1), s.mov,
          max s.peak (s.total + 1)⟩).card ≤ β + openBreach r s i := by
        unfold openBreach
        split_ifs with hb
        · have hsub : breached r ⟨Function.update s.live i (s.live i + 1), s.mov,
              max s.peak (s.total + 1)⟩ ⊆ insert i (breached r s) := by
            intro j hj
            simp only [breached, Finset.mem_filter, Finset.mem_univ, true_and,
              Finset.mem_insert] at hj ⊢
            by_cases hji : j = i
            · exact Or.inl hji
            · simp only [Function.update_of_ne hji] at hj; exact Or.inr hj
          exact le_trans (Finset.card_le_card hsub)
            (le_trans (Finset.card_insert_le _ _) (by omega))
        · have hsub : breached r ⟨Function.update s.live i (s.live i + 1), s.mov,
              max s.peak (s.total + 1)⟩ ⊆ breached r s := by
            intro j hj
            simp only [breached, Finset.mem_filter, Finset.mem_univ, true_and] at hj ⊢
            by_cases hji : j = i
            · subst hji; exact absurd ⟨hz, hj.2⟩ hb
            · simpa [Function.update_of_ne hji] using hj
          exact le_trans (Finset.card_le_card hsub) (by omega)
      refine ⟨hbd, hbr, ?_⟩
      simp only [MState.nrTainted, MState.proj, State.nrTainted] at hinv ⊢
      rw [htaint, Finset.card_insert_of_notMem hnotin]
      generalize openBreach r s i = l at hbr ⊢
      unfold missCost
      split_ifs with hmiss
      · -- a miss: charged to the miss counter
        refine count_mono (n := (State.tainted (cfg := cfg) ⟨s.live, s.peak⟩).card + 1)
          (c := b + (m + 1) + β) le_rfl ?_ (le_max_left _ _) ?_
        · omega
        · rcases hinv with h | h
          · left; omega
          · right
            have : (State.tainted (cfg := cfg) ⟨s.live, s.peak⟩).card + 1 - (b + (m + 1) + β) - 1
                = (State.tainted (cfg := cfg) ⟨s.live, s.peak⟩).card - (b + m + β) - 1 := by omega
            rw [this]; exact h
      · -- no miss: nothing hidden, so every tainted region is full
        have hnobs : ¬ obsTaintedHasSpace obs s := by
          intro hobs
          have := ((hπ s i hpi).1 hobs).1
          omega
        have hnsp : ¬ s.taintedHasSpace := fun hsp => hmiss ⟨hsp, hnobs⟩
        have hfull : ∀ j, 0 < s.live j → cfg.K ≤ s.live j + s.mov j := by
          intro j hj; by_contra hne
          exact hnsp ⟨j, hj, by omega⟩
        have hge := total_ge_unbreached s r hK hfull
        simp only [MState.nrTainted, MState.total, MState.proj, State.nrTainted] at hge
        have hpk : State.total (cfg := cfg) ⟨s.live, s.peak⟩ + 1
            ≤ max s.peak (State.total (cfg := cfg) ⟨s.live, s.peak⟩ + 1) := le_max_right _ _
        have hle : ((State.tainted (cfg := cfg) ⟨s.live, s.peak⟩).card + 1
              - (b + (m + 0) + (β + l)) - 1) * r
            ≤ ((State.tainted (cfg := cfg) ⟨s.live, s.peak⟩).card - (breached r s).card) * r :=
          Nat.mul_le_mul_right _ (by omega)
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
    have hbr : breached r ⟨Function.update s.live i (s.live i - 1), s.mov, s.peak⟩
        ⊆ breached r s := by
      intro j hj
      simp only [breached, Finset.mem_filter, Finset.mem_univ, true_and] at hj ⊢
      by_cases hji : j = i
      · subst hji; simp only [Function.update_self] at hj; exact ⟨by omega, hj.2⟩
      · simpa [Function.update_of_ne hji] using hj
    refine ⟨⟨?_, ?_⟩, le_trans (Finset.card_le_card hbr) (by omega), ?_⟩
    · intro j; by_cases hji : j = i
      · subst hji; simp only [Function.update_self]; have := hK j; omega
      · simp only [Function.update_of_ne hji]; exact hK j
    · simp only [MState.total, MState.proj] at htot htp ⊢; omega
    · simp only [MState.nrTainted, MState.proj, State.nrTainted] at hinv ⊢
      exact count_mono (Finset.card_le_card hsub) (by omega) le_rfl hinv
  | allocMov i hrule hlt =>
    have hbr : (breached r ⟨s.live, Function.update s.mov i (s.mov i + 1), s.peak⟩).card
        ≤ β + movBreach r s i := by
      unfold movBreach
      split_ifs with hc
      · have hsub : breached r ⟨s.live, Function.update s.mov i (s.mov i + 1), s.peak⟩
            ⊆ insert i (breached r s) := by
          intro j hj
          simp only [breached, Finset.mem_filter, Finset.mem_univ, true_and,
            Finset.mem_insert] at hj ⊢
          by_cases hji : j = i
          · exact Or.inl hji
          · simp only [Function.update_of_ne hji] at hj; exact Or.inr hj
        exact le_trans (Finset.card_le_card hsub) (le_trans (Finset.card_insert_le _ _) (by omega))
      · have hsub : breached r ⟨s.live, Function.update s.mov i (s.mov i + 1), s.peak⟩
            ⊆ breached r s := by
          intro j hj
          simp only [breached, Finset.mem_filter, Finset.mem_univ, true_and] at hj ⊢
          by_cases hji : j = i
          · subst hji; simp only [Function.update_self] at hj
            refine ⟨hj.1, ?_⟩
            by_contra hle
            exact hc ⟨hj.1, by omega, hj.2⟩
          · simpa [Function.update_of_ne hji] using hj
        exact le_trans (Finset.card_le_card hsub) (by omega)
    refine ⟨⟨?_, htp⟩, hbr, ?_⟩
    · intro j; by_cases hji : j = i
      · subst hji; simp only [Function.update_self]; omega
      · simp only [Function.update_of_ne hji]; exact hK j
    · exact count_mono le_rfl (by omega) le_rfl hinv
  | freeMov i hpos =>
    have hbr : breached r ⟨s.live, Function.update s.mov i (s.mov i - 1), s.peak⟩
        ⊆ breached r s := by
      intro j hj
      simp only [breached, Finset.mem_filter, Finset.mem_univ, true_and] at hj ⊢
      by_cases hji : j = i
      · subst hji; simp only [Function.update_self] at hj; exact ⟨hj.1, by omega⟩
      · simpa [Function.update_of_ne hji] using hj
    refine ⟨⟨?_, htp⟩, le_trans (Finset.card_le_card hbr) (by omega), ?_⟩
    · intro j; by_cases hji : j = i
      · subst hji; simp only [Function.update_self]; have := hK j; omega
      · simp only [Function.update_of_ne hji]; exact hK j
    · exact count_mono le_rfl (by omega) le_rfl hinv
  | evacuate i j hi hmi hj hmj =>
    have hbr : breached r ⟨s.live,
        Function.update (Function.update s.mov i (s.mov i - 1)) j (s.mov j + 1), s.peak⟩
        ⊆ breached r s := by
      intro l hl
      simp only [breached, Finset.mem_filter, Finset.mem_univ, true_and] at hl ⊢
      by_cases hlj : l = j
      · subst hlj; omega
      · simp only [Function.update_of_ne hlj] at hl
        by_cases hli : l = i
        · subst hli; simp only [Function.update_self] at hl; exact ⟨hl.1, by omega⟩
        · simpa [Function.update_of_ne hli] using hl
    refine ⟨⟨?_, htp⟩, le_trans (Finset.card_le_card hbr) (by omega), ?_⟩
    · intro l; by_cases hlj : l = j
      · subst hlj; simp only [Function.update_self]; omega
      · simp only [Function.update_of_ne hlj]
        by_cases hli : l = i
        · subst hli; simp only [Function.update_self]; have := hK l; omega
        · simp only [Function.update_of_ne hli]; exact hK l
    · exact count_mono le_rfl (by omega) le_rfl hinv

theorem ginv_trace {F : FreeGate cfg} {R : Rules cfg}
    {obs : MOracle cfg} {π : MPolicy cfg} {r : Nat}
    (hπ : MSampledAdmissible obs π) {b m β f : Nat} {s₀ s : MState cfg}
    (h0 : GInv r b 0 0 s₀) (ht : GTrace F R obs π r s₀ s m β f) : GInv r b m β s := by
  induction ht with
  | refl => exact h0
  | tail _ hstep ih => exact ginv_step hπ ih hstep

/-- **The general bound.**  For *any* movable-side rule `R`, any sampled-admissible
policy and any sound-or-not oracle, from a bounded start state whose tainted regions are
within their reserve:

> tainted ≤ boot + ⌈peak/r⌉ + misses + breaches

where a miss is an allocation at which the sample hid a tainted region with room and a
breach is a region whose movable content crossed the reserve line `r` (by a movable
allocation into it, or by being opened with fewer than `r` free slots).  Every other bound
of this file is a special case: `Rules.reserve` makes breaches 0
(`taint_bound_reserve_sampled`), an exact oracle makes misses 0
(`taint_bound_reserve_policy`), `Rules.escape` keeps the breach term
(`taint_bound_escape`), and with `Rules.none` the term is unbounded
(`MovableSide.movable_bound_fails`). -/
theorem taint_bound_general {F : FreeGate cfg} {R : Rules cfg}
    {obs : MOracle cfg} {π : MPolicy cfg} {r : Nat}
    (hr : 0 < r) (hπ : MSampledAdmissible obs π) {s₀ s : MState cfg} {m β f : Nat}
    (h0 : s₀.Bounded) (hres : ∀ i, 0 < s₀.live i → s₀.mov i + r ≤ cfg.K)
    (ht : GTrace F R obs π r s₀ s m β f) :
    s.nrTainted ≤ s₀.nrTainted + (s.peak + r - 1) / r + m + β := by
  have hb0 : breached r s₀ = ∅ := by
    ext j
    simp only [breached, Finset.mem_filter, Finset.mem_univ, true_and, Finset.notMem_empty,
      iff_false, not_and, not_lt]
    intro hj; exact hres j hj
  have hinv0 : GInv r s₀.nrTainted 0 0 s₀ :=
    ⟨h0, by rw [hb0]; simp, Or.inl (by omega)⟩
  obtain ⟨_, _, hinv⟩ := ginv_trace hπ hinv0 ht
  have := le_add_ceil hr hinv
  omega


/-- Opening or filling region `i`: the tainted count grows by one exactly when the region
was clean. -/
theorem nrTainted_alloc (s : MState cfg) (i : Fin cfg.nrSpb) (mv : Fin cfg.nrSpb → Nat) (pk : Nat) :
    (MState.nrTainted (cfg := cfg) ⟨Function.update s.live i (s.live i + 1), mv, pk⟩)
      = s.nrTainted + (if s.live i = 0 then 1 else 0) := by
  have htaint := tainted_update_pos (cfg := cfg) ⟨s.live, s.peak⟩ i (s.live i + 1) pk
    (Nat.succ_pos _)
  simp only [MState.nrTainted, MState.proj, State.nrTainted]
  rw [htaint]
  split_ifs with hz
  · rw [Finset.card_insert_of_notMem (by simp [State.tainted, hz])]
  · have hmem : i ∈ State.tainted (cfg := cfg) ⟨s.live, s.peak⟩ := by
      simp only [State.tainted, Finset.mem_filter, Finset.mem_univ, true_and]; omega
    rw [Finset.insert_eq_of_mem hmem, Nat.add_zero]

/-- Frees only ever help: along any step the tainted count grows by at most the fresh-claim
tag, under any free gate. -/
theorem gstep_nrTainted_le {F : FreeGate cfg} {R : Rules cfg} {obs : MOracle cfg} {π : MPolicy cfg}
    {r : Nat} {s s' : MState cfg} {k l g : Nat} (h : GStep F R obs π r s s' k l g) :
    s'.nrTainted ≤ s.nrTainted + g := by
  cases h with
  | alloc i _ _ _ => rw [nrTainted_alloc]
  | freeNM i hpos _ =>
    have hsub : State.tainted (cfg := cfg) ⟨Function.update s.live i (s.live i - 1), s.peak⟩
        ⊆ State.tainted (cfg := cfg) ⟨s.live, s.peak⟩ := by
      intro j hj
      simp only [State.tainted, Finset.mem_filter, Finset.mem_univ, true_and] at hj ⊢
      by_cases hji : j = i
      · subst hji; simp only [Function.update_self] at hj; omega
      · simpa [Function.update_of_ne hji] using hj
    simp only [MState.nrTainted, MState.proj, State.nrTainted, Nat.add_zero]
    exact Finset.card_le_card hsub
  | allocMov => exact le_rfl
  | freeMov => exact le_rfl
  | evacuate => exact le_rfl

/-- Under the conservative reading every step changes the tainted count by exactly its
fresh-claim tag. -/
theorem gstep_nrTainted_eq {R : Rules cfg} {obs : MOracle cfg} {π : MPolicy cfg}
    {r : Nat} {s s' : MState cfg} {k l g : Nat} (h : GStep freeNever R obs π r s s' k l g) :
    s'.nrTainted = s.nrTainted + g := by
  cases h with
  | alloc i _ _ _ => rw [nrTainted_alloc]
  | freeNM i _ hF => exact hF.elim
  | allocMov => rfl
  | freeMov => rfl
  | evacuate => rfl

/-- The kernel's fresh-claim counter bounds the growth of the tainted set under any
lifetime model … -/
theorem gtrace_nrTainted_le {F : FreeGate cfg} {R : Rules cfg} {obs : MOracle cfg} {π : MPolicy cfg}
    {r : Nat} {s₀ s : MState cfg} {m β f : Nat} (ht : GTrace F R obs π r s₀ s m β f) :
    s.nrTainted ≤ s₀.nrTainted + f := by
  induction ht with
  | refl => simp
  | tail _ hstep ih => have := gstep_nrTainted_le hstep; omega

/-- … and is exact under the conservative reading: **tainted = boot + fresh claims**, which
is the number the steer counters report (`claim_fresh`, `findings/08` §2.1) and what
`findings/09` §4.5 calls "the bound is exactly the number of claims into distinct
regions". -/
theorem gtrace_nrTainted_eq {R : Rules cfg} {obs : MOracle cfg} {π : MPolicy cfg}
    {r : Nat} {s₀ s : MState cfg} {m β f : Nat} (ht : GTrace freeNever R obs π r s₀ s m β f) :
    s.nrTainted = s₀.nrTainted + f := by
  induction ht with
  | refl => simp
  | tail _ hstep ih => have := gstep_nrTainted_eq hstep; omega

/-- **The general bound, conservative reading**: fresh claims ≤ ⌈peak/r⌉ + misses + breaches.
Under `freeNever` the peak is the total ever claimed, so this reads: the number of regions a
run opens is at most its total non-movable demand in units of the reserve, plus one per
oracle miss and per breached region. -/
theorem fresh_claims_bound {R : Rules cfg} {obs : MOracle cfg} {π : MPolicy cfg} {r : Nat}
    (hr : 0 < r) (hπ : MSampledAdmissible obs π) {s₀ s : MState cfg} {m β f : Nat}
    (h0 : s₀.Bounded) (hres : ∀ i, 0 < s₀.live i → s₀.mov i + r ≤ cfg.K)
    (ht : GTrace freeNever R obs π r s₀ s m β f) :
    f ≤ (s.peak + r - 1) / r + m + β := by
  have h1 := taint_bound_general hr hπ h0 hres ht
  have h2 := gtrace_nrTainted_eq ht
  omega

theorem alloc_peak_total (s : MState cfg) (i : Fin cfg.nrSpb) (h : s.peak = s.total) :
    (⟨Function.update s.live i (s.live i + 1), s.mov, max s.peak (s.total + 1)⟩ : MState cfg).peak
      = (⟨Function.update s.live i (s.live i + 1), s.mov,
          max s.peak (s.total + 1)⟩ : MState cfg).total := by
  have htot := total_update (cfg := cfg) ⟨s.live, s.peak⟩ i (s.live i + 1)
    (max s.peak (s.total + 1))
  simp only [MState.total, MState.proj] at h htot ⊢
  omega

/-- Under the conservative reading the peak *is* the running total (nothing is ever
returned), so the bound needs no peak probe: `peak = total` from a start with
`peak = total`. -/
theorem gtrace_peak_eq_total {R : Rules cfg} {obs : MOracle cfg} {π : MPolicy cfg} {r : Nat}
    {s₀ s : MState cfg} {m β f : Nat} (h0 : s₀.peak = s₀.total)
    (ht : GTrace freeNever R obs π r s₀ s m β f) : s.peak = s.total := by
  induction ht with
  | refl => exact h0
  | tail _ hstep ih =>
    cases hstep with
    | alloc i _ _ _ => exact alloc_peak_total _ i ih
    | freeNM i _ hF => exact hF.elim
    | allocMov => exact ih
    | freeMov => exact ih
    | evacuate => exact ih

/-! ### Corollaries -/

theorem openBreach_zero {r : Nat} {s : MState cfg} {i : Fin cfg.nrSpb}
    (h : s.live i = 0 → s.mov i + r ≤ cfg.K) : openBreach r s i = 0 := by
  unfold openBreach; split_ifs with hc
  · have := h hc.1; omega
  · rfl

theorem movBreach_reserve {r : Nat} {s : MState cfg} {i : Fin cfg.nrSpb}
    (h : (Rules.reserve r).mov s i) : movBreach r s i = 0 := by
  unfold movBreach; split_ifs with hc
  · rcases h with h | h <;> omega
  · rfl

/-- Under `Rules.reserve` no step breaches. -/
theorem gstep_reserve_breach {F : FreeGate cfg} {obs : MOracle cfg} {π : MPolicy cfg} {r : Nat}
    {s s' : MState cfg} {k l g : Nat}
    (h : GStep F (Rules.reserve r) obs π r s s' k l g) : l = 0 := by
  cases h with
  | alloc i _ _ hopen => exact openBreach_zero hopen
  | allocMov i hrule _ => exact movBreach_reserve hrule
  | _ => rfl

theorem gtrace_reserve_breaches {F : FreeGate cfg} {obs : MOracle cfg} {π : MPolicy cfg} {r : Nat}
    {s₀ s : MState cfg} {m β f : Nat} (ht : GTrace F (Rules.reserve r) obs π r s₀ s m β f) :
    β = 0 := by
  induction ht with
  | refl => rfl
  | tail _ hstep ih => rw [ih, gstep_reserve_breach hstep]

/-- **(1) Both gaps composed under R5**: a sampled pick over the movable model with a
reserve of `r` keeps tainted ≤ boot + ⌈peak/r⌉ + misses. -/
theorem taint_bound_reserve_sampled {F : FreeGate cfg}
    {obs : MOracle cfg} {π : MPolicy cfg} {r : Nat}
    (hr : 0 < r) (hπ : MSampledAdmissible obs π) {s₀ s : MState cfg} {m β f : Nat}
    (h0 : s₀.Bounded) (hres : ∀ i, 0 < s₀.live i → s₀.mov i + r ≤ cfg.K)
    (ht : GTrace F (Rules.reserve r) obs π r s₀ s m β f) :
    s.nrTainted ≤ s₀.nrTainted + (s.peak + r - 1) / r + m := by
  have := taint_bound_general hr hπ h0 hres ht
  have hβ := gtrace_reserve_breaches ht
  omega

theorem missCost_exact {obs : MOracle cfg} (h : MExact obs) (s : MState cfg) :
    missCost obs s = 0 := by
  unfold missCost
  split_ifs with hc
  · exact absurd ((obsTaintedHasSpace_iff h s).2 hc.1) hc.2
  · rfl

theorem gtrace_exact_misses {F : FreeGate cfg} {R : Rules cfg}
    {obs : MOracle cfg} {π : MPolicy cfg} {r : Nat}
   
    (h : MExact obs) {s₀ s : MState cfg} {m β f : Nat} (ht : GTrace F R obs π r s₀ s m β f) :
    m = 0 := by
  induction ht with
  | refl => rfl
  | tail _ hstep ih =>
    rw [ih]
    cases hstep with
    | alloc i _ _ _ => simp [missCost_exact h]
    | _ => rfl

/-- R5 with an exact per-region index and any admissible policy: the policy form of
`MovableSide.taint_bound_reserve`. -/
theorem taint_bound_reserve_policy {F : FreeGate cfg}
    {obs : MOracle cfg} {π : MPolicy cfg} {r : Nat}
    (hr : 0 < r) (h : MExact obs) (hπ : MSampledAdmissible obs π) {s₀ s : MState cfg} {m β f : Nat}
    (h0 : s₀.Bounded) (hres : ∀ i, 0 < s₀.live i → s₀.mov i + r ≤ cfg.K)
    (ht : GTrace F (Rules.reserve r) obs π r s₀ s m β f) :
    s.nrTainted ≤ s₀.nrTainted + (s.peak + r - 1) / r := by
  have := taint_bound_reserve_sampled hr hπ h0 hres ht
  have hm := gtrace_exact_misses h ht
  omega

/-! ### (3) The escape variant: breaches need all clean regions full -/

/-- **(3)** Under `Rules.escape`: tainted ≤ boot + ⌈peak/r⌉ + misses + breaches.  The
breach term cannot be dropped (`escape_bound_fails`); the extra hypothesis for the exact
bound is "no breach", i.e. no movable page ever entered a tainted region beyond its
reserve.  `escape_breach_clean_full` gives one direction only: a breach *requires* every
clean region to be full (so, by `clean_full_movable_demand`, live movable content of at
least `(regions − tainted) · K` at that moment); reaching that demand does not force a
breach, and a breach adds at most one to the bound, not exactly one. -/
theorem taint_bound_escape {F : FreeGate cfg} {obs : MOracle cfg} {π : MPolicy cfg} {r : Nat}
    (hr : 0 < r) (hπ : MSampledAdmissible obs π) {s₀ s : MState cfg} {m β f : Nat}
    (h0 : s₀.Bounded) (hres : ∀ i, 0 < s₀.live i → s₀.mov i + r ≤ cfg.K)
    (ht : GTrace F (Rules.escape r) obs π r s₀ s m β f) :
    s.nrTainted ≤ s₀.nrTainted + (s.peak + r - 1) / r + m + β :=
  taint_bound_general hr hπ h0 hres ht

/-- A breaching movable allocation under `Rules.escape` happens only when every clean
region is full. -/
theorem escape_breach_clean_full {r : Nat} {s : MState cfg} {i : Fin cfg.nrSpb}
    (h : (Rules.escape r).mov s i) (hb : movBreach r s i = 1) :
    ∀ j, s.live j = 0 → cfg.K ≤ s.mov j := by
  unfold movBreach at hb
  split_ifs at hb with hc
  rcases h with h | h | h
  · omega
  · omega
  · exact h

/-- Every clean region full means the live movable content is at least
`(regions − tainted) · K`: the movable demand parameter of the escape variant. -/
theorem clean_full_movable_demand (s : MState cfg) (h : ∀ j, s.live j = 0 → cfg.K ≤ s.mov j) :
    (cfg.nrSpb - s.nrTainted) * cfg.K ≤ ∑ j, s.mov j := by
  have hC : (State.tainted (cfg := cfg) ⟨s.live, s.peak⟩)ᶜ
      = Finset.univ.filter (fun j => s.live j = 0) := by
    ext j
    simp only [State.tainted, Finset.mem_compl, Finset.mem_filter, Finset.mem_univ, true_and]
    omega
  have hcard := Finset.card_compl (State.tainted (cfg := cfg) ⟨s.live, s.peak⟩)
  rw [Fintype.card_fin] at hcard
  have h1 := Finset.card_nsmul_le_sum (Finset.univ.filter (fun j => s.live j = 0)) s.mov cfg.K
    (fun j hj => h j (by simpa using hj))
  have h2 : ∑ j ∈ Finset.univ.filter (fun j => s.live j = 0), s.mov j ≤ ∑ j, s.mov j :=
    Finset.sum_le_sum_of_subset (Finset.subset_univ _)
  simp only [MState.nrTainted, MState.proj, State.nrTainted]
  rw [← hcard, hC, ← smul_eq_mul]
  exact le_trans h1 h2

/-- Two regions, `K = 3`, reserve `r = 2`. -/
abbrev cfg3 : Config := ⟨2, 3, by decide⟩

def pickSeen3 (s : MState cfg3) : Option (Fin cfg3.nrSpb) :=
  if 0 < s.live 0 ∧ indexOracleM cfg3 s 0 = true then some 0
  else if 0 < s.live 1 ∧ indexOracleM cfg3 s 1 = true then some 1 else none

def pickEmpty3 (s : MState cfg3) : Option (Fin cfg3.nrSpb) :=
  if s.live 0 = 0 then some 0 else if s.live 1 = 0 then some 1 else none

/-- The canonical policy with the exact index on `cfg3`. -/
def π3 : MPolicy cfg3 := msampledCanonical (indexOracleM cfg3) pickSeen3 pickEmpty3

theorem π3_admissible : MSampledAdmissible (indexOracleM cfg3) π3 := by
  apply msampledCanonical_admissible
  · intro s i h
    unfold pickSeen3 at h
    split_ifs at h with h0 h1 <;> cases h <;> assumption
  · intro s i h
    unfold pickEmpty3 at h
    split_ifs at h with h0 h1 <;> cases h <;> assumption

/-- **Counter-model for the escape variant**, exact oracle, admissible policy: one page
taints region 0; three movable pages fill clean region 1; the escape clause then lets two
movable pages into region 0, the second crossing its reserve (1 breach), and region 0 is
full with one non-movable page; two movable frees make room in region 1; the next
non-movable page must open it.  Two tainted regions at peak 2 with r = 2, against
⌈2/2⌉ = 1 — and exactly boot + ⌈peak/r⌉ + breaches, so the breach term is tight. -/
theorem escape_bound_fails :
    ∃ (s : MState cfg3) (m β f : Nat),
      GTrace freeAlways (Rules.escape 2) (indexOracleM cfg3) π3 2 (minit cfg3) s m β f ∧
      m = 0 ∧ β = 1 ∧ f = 2 ∧
      (s.peak + 2 - 1) / 2 < s.nrTainted ∧ s.nrTainted = (s.peak + 2 - 1) / 2 + β := by
  refine ⟨_, _, _, _,
    GTrace.tail (GTrace.tail (GTrace.tail (GTrace.tail (GTrace.tail (GTrace.tail (GTrace.tail
      (GTrace.tail (GTrace.tail (GTrace.refl _)
      (GStep.alloc _ 0 ?_ ?_ ?_))
      (GStep.allocMov _ 1 ?_ ?_))
      (GStep.allocMov _ 1 ?_ ?_))
      (GStep.allocMov _ 1 ?_ ?_))
      (GStep.allocMov _ 0 ?_ ?_))
      (GStep.allocMov _ 0 ?_ ?_))
      (GStep.freeMov _ 1 ?_))
      (GStep.freeMov _ 1 ?_))
      (GStep.alloc _ 1 ?_ ?_ ?_),
    ?_, ?_, ?_, ?_, ?_⟩
  all_goals decide

end Combined

/-! ## 4. The conservative reading at the bin-model level (findings/09 §4.5) -/

namespace Conservative

/-- The steering discipline without frees, tagged with 1 for a fresh open and 0 for a
claim into a tainted region: `BinModel.Step` under the reading "a claimed slot is never
returned".  `findings/09` §4.5: a block's lifetime is the maximum over its ≈ 500 pages of
the maximum over each page's slab objects; 55 of 55 residue blocks survived every reclaim
knob.  The bin model's `free` is therefore an optimistic step the kernel evidence does
not exhibit at the hour scale, and this relation is the honest sub-model.  A faithful
"pinned until an unrelated object dies" step would sit between the two (its frees are a
subset of the bin model's); all bounds hold for it by the same inclusion, and the only
property that would distinguish it — regions becoming clean again — is exactly what the
experiments did not observe. -/
inductive CStep : State cfg → State cfg → Nat → Prop
  | allocTainted (s : State cfg) (i : Fin cfg.nrSpb) :
      0 < s.live i → s.live i < cfg.K →
      CStep s ⟨Function.update s.live i (s.live i + 1), max s.peak (s.total + 1)⟩ 0
  | allocFresh (s : State cfg) (i : Fin cfg.nrSpb) :
      s.live i = 0 → (∀ j, 0 < s.live j → s.live j = cfg.K) →
      CStep s ⟨Function.update s.live i 1, max s.peak (s.total + 1)⟩ 1

/-- Traces with their number of fresh claims. -/
inductive CSteps : State cfg → State cfg → Nat → Prop
  | refl (s : State cfg) : CSteps s s 0
  | tail {s s' s'' : State cfg} {f g : Nat} : CSteps s s' f → CStep s' s'' g → CSteps s s'' (f + g)

theorem cstep_step {s s' : State cfg} {g : Nat} (h : CStep s s' g) : Step s s' := by
  cases h with
  | allocTainted i hpos hlt => exact Step.allocTainted _ i hpos hlt
  | allocFresh i hz hfull => exact Step.allocFresh _ i hz hfull

theorem csteps_steps {s₀ s : State cfg} {f : Nat} (h : CSteps s₀ s f) : Steps Step s₀ s := by
  induction h with
  | refl => exact Steps.refl _
  | tail _ hstep ih => exact Steps.tail ih (cstep_step hstep)

/-- The taint bound holds under the conservative reading (frees only ever helped). -/
theorem taint_bound_conservative {s : State cfg} {f : Nat} (h : CSteps (init cfg) s f) :
    s.nrTainted ≤ (s.peak + cfg.K - 1) / cfg.K :=
  taint_bound (csteps_steps h)

theorem cstep_nrTainted {s s' : State cfg} {g : Nat} (h : CStep s s' g) :
    s'.nrTainted = s.nrTainted + g := by
  cases h with
  | allocTainted i hpos _ =>
    have htaint := tainted_update_pos s i (s.live i + 1) (max s.peak (s.total + 1)) (Nat.succ_pos _)
    simp only [State.nrTainted]
    rw [htaint, Finset.insert_eq_of_mem (by simp [State.tainted, hpos]), Nat.add_zero]
  | allocFresh i hz _ =>
    have htaint := tainted_update_pos s i 1 (max s.peak (s.total + 1)) Nat.one_pos
    simp only [State.nrTainted]
    rw [htaint, Finset.card_insert_of_notMem (by simp [State.tainted, hz])]

/-- **Tainted = boot + fresh claims** under the conservative reading. -/
theorem nrTainted_eq_claims {s₀ s : State cfg} {f : Nat} (h : CSteps s₀ s f) :
    s.nrTainted = s₀.nrTainted + f := by
  induction h with
  | refl => simp
  | tail _ hstep ih => have := cstep_nrTainted hstep; omega

/-- So the bound of `BinModel.taint_bound` is a bound on the kernel's fresh-claim counter:
from an empty zone, fresh claims ≤ ⌈peak/K⌉. -/
theorem claims_bound {s : State cfg} {f : Nat} (h : CSteps (init cfg) s f) :
    f ≤ (s.peak + cfg.K - 1) / cfg.K := by
  have h1 := taint_bound_conservative h
  have h2 := nrTainted_eq_claims h
  have h3 : (init cfg).nrTainted = 0 := by simp [State.nrTainted, State.tainted, init]
  omega

end Conservative

end ModelGaps
end MMSpecs
