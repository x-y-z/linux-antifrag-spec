/-
# Spec 11 — liveness of evacuation (findings/23 §5–§6, findings/31)

The study's object is a bounded anti-fragmentation mechanism: a contract between the
allocator and the placement policy, and the proved bound tainted ≤ boot + ⌈peak/r⌉ +
misses + breaches (`ModelGaps.Combined.taint_bound_general`).  Evacuation — the
background worker of `findings/04` §3.4, Rik van Riel's GigaBlocks worker under this
study's contract, kernel patch 14 of `findings/23` — is the step `MStep.evacuate`: it
moves one movable page out of a tainted region `i` into a clean region `j` with room.
`ModelGaps` proves it *safe*: it preserves `ReserveInv` and `GInv`, so the worker cannot
break the bound (`reserveInv_step`, `ginv_step`), and it changes no tainted count
(`gstep_nrTainted_eq`).  What it did not state is *liveness*: that under the gate's
preconditions the content does move, in bounded work, unless it is pinned.  This file
states it.

* `EvacGate` — the gate's preconditions as `MStep.evacuate` carries them: a tainted
  source with movable content, a clean target with room.
* `Live p s i j` — the liveness hypothesis with the pinned pages explicit: `p` pages of
  the source cannot be migrated (the classes of `findings/13` §4: pages a per-CPU LRU
  batch references, buffer pages the journal holds, …), the source holds more than `p`
  movable pages, and the target has room for all the rest.  `Live.gate`: it implies the
  gate.
* `evacuate_progress` — under `Live` the evacuate step is enabled and makes progress:
  the source loses one movable page, the target gains it, `live` and `peak` are
  unchanged.
* `evacuate_drains` — under `Live` there is a run of exactly `mov i − p` evacuate steps
  (`MStepsN`, the step relation with a length) after which the source holds exactly its
  pinned pages, the target holds the rest, and every other region is as it was;
  `evacuate_drains_gtrace` is the same run in the tagged step relation of §3 with
  tags (0, 0, 0): no miss, no breach, no fresh claim.  With `reserveInv_steps` the run
  keeps the reserve invariant (`evacuate_drains_reserveInv`): liveness and safety
  compose.
* `Sweeps` and `sweeps_bounded` — the kernel's unit of work is a sweep of the source
  region; a sweep that moves at least one page (one that moves none is "stuck",
  `evac_sweeps_stuck`, and does not count here) lowers `mov i` by at least one, so from
  `s` at most `mov i − p` sweeps precede the state where only the pinned pages remain:
  progress in bounded sweeps unless pinned.

What the kernel must supply for the hypotheses: the source and target of
`steer_evac_pick()` (`0 < live i`, `live j = 0`), the gate's estimate of the source's
movable content as a lower bound on `mov i` (with patch 17's residue term the estimate
sees the pages inside non-movable-labelled blocks too, `findings/31`), the target's room
(`steer_evac_pick()` requires a pageblock's worth, the split guard keeps it clean and
openable), and `p` — the pinned pages — which the model takes as a hypothesis and the
kernel measures by the classes of the pages a round puts back (`evac_fail_*`,
patch 17) and the census residue.  No theorem here says which pages are pinned; that is
the fairness assumption `findings/23` §1.6 named, and it stays an assumption.
-/
import MMSpecs.ModelGaps

namespace MMSpecs
namespace ModelGaps
namespace Liveness

open Patchsets.BinModel Proposal MovableSide Combined

variable {cfg : Config}

/-! ### The gate and the liveness hypothesis -/

/-- The gate's preconditions, as `MStep.evacuate` carries them. -/
def EvacGate (s : MState cfg) (i j : Fin cfg.nrSpb) : Prop :=
  0 < s.live i ∧ 0 < s.mov i ∧ s.live j = 0 ∧ s.mov j < cfg.K

/-- Liveness hypothesis with the pinned pages explicit: `p` pages of the tainted source
`i` cannot move, the source holds more than them, and the clean target `j` has room for
all the rest. -/
def Live (p : Nat) (s : MState cfg) (i j : Fin cfg.nrSpb) : Prop :=
  i ≠ j ∧ 0 < s.live i ∧ s.live j = 0 ∧ p < s.mov i ∧ s.mov j + (s.mov i - p) ≤ cfg.K

theorem Live.gate {p : Nat} {s : MState cfg} {i j : Fin cfg.nrSpb} (h : Live p s i j) :
    EvacGate s i j := by
  obtain ⟨_, hi, hj, hp, hroom⟩ := h
  exact ⟨hi, by omega, hj, by omega⟩

/-! ### One evacuate step, and `n` of them -/

/-- The state after one evacuate step `i → j` (the target state of `MStep.evacuate`). -/
def evacStep (s : MState cfg) (i j : Fin cfg.nrSpb) : MState cfg :=
  ⟨s.live, Function.update (Function.update s.mov i (s.mov i - 1)) j (s.mov j + 1), s.peak⟩

/-- `n` evacuate steps `i → j` in a row. -/
def evacIter (s : MState cfg) (i j : Fin cfg.nrSpb) : Nat → MState cfg
  | 0 => s
  | n + 1 => evacStep (evacIter s i j n) i j

theorem evacStep_live {s : MState cfg} {i j : Fin cfg.nrSpb} :
    (evacStep s i j).live = s.live := rfl
theorem evacStep_peak {s : MState cfg} {i j : Fin cfg.nrSpb} :
    (evacStep s i j).peak = s.peak := rfl
theorem evacStep_mov_j {s : MState cfg} {i j : Fin cfg.nrSpb} :
    (evacStep s i j).mov j = s.mov j + 1 := by
  simp [evacStep]
theorem evacStep_mov_i {s : MState cfg} {i j : Fin cfg.nrSpb} (hij : i ≠ j) :
    (evacStep s i j).mov i = s.mov i - 1 := by
  simp [evacStep, Function.update_of_ne hij]
theorem evacStep_mov_other {s : MState cfg} {i j l : Fin cfg.nrSpb} (hli : l ≠ i) (hlj : l ≠ j) :
    (evacStep s i j).mov l = s.mov l := by
  simp [evacStep, Function.update_of_ne hli, Function.update_of_ne hlj]

theorem evacIter_live {s : MState cfg} {i j : Fin cfg.nrSpb} (n : Nat) :
    (evacIter s i j n).live = s.live := by
  induction n with
  | zero => rfl
  | succ n ih => exact ih
theorem evacIter_peak {s : MState cfg} {i j : Fin cfg.nrSpb} (n : Nat) :
    (evacIter s i j n).peak = s.peak := by
  induction n with
  | zero => rfl
  | succ n ih => exact ih
theorem evacIter_mov_i {s : MState cfg} {i j : Fin cfg.nrSpb} (hij : i ≠ j) (n : Nat) :
    (evacIter s i j n).mov i = s.mov i - n := by
  induction n with
  | zero => rfl
  | succ n ih => rw [evacIter, evacStep_mov_i hij, ih]; omega
theorem evacIter_mov_j {s : MState cfg} {i j : Fin cfg.nrSpb} (hij : i ≠ j) (n : Nat) :
    (evacIter s i j n).mov j = s.mov j + n := by
  induction n with
  | zero => rfl
  | succ n ih => rw [evacIter, evacStep_mov_j, ih]; omega
theorem evacIter_mov_other {s : MState cfg} {i j : Fin cfg.nrSpb} (n : Nat) {l : Fin cfg.nrSpb}
    (hli : l ≠ i) (hlj : l ≠ j) : (evacIter s i j n).mov l = s.mov l := by
  induction n with
  | zero => rfl
  | succ n ih => rw [evacIter, evacStep_mov_other hli hlj, ih]

/-- **Progress**: under `Live` the evacuate step is enabled, and it moves one page from
the source to the target with `live` and `peak` unchanged. -/
theorem evacuate_progress {R : Rules cfg} {p : Nat} {s : MState cfg} {i j : Fin cfg.nrSpb}
    (h : Live p s i j) :
    MStep R s (evacStep s i j) ∧ (evacStep s i j).mov i + 1 = s.mov i ∧
      (evacStep s i j).mov j = s.mov j + 1 ∧ (evacStep s i j).live = s.live ∧
      (evacStep s i j).peak = s.peak := by
  obtain ⟨hij, hi, hj, hp, hroom⟩ := h
  refine ⟨MStep.evacuate s i j hi (by omega) hj (by omega), ?_, evacStep_mov_j, rfl, rfl⟩
  rw [evacStep_mov_i hij]; omega

/-! ### Runs of a given length -/

/-- `MSteps` with its length. -/
inductive MStepsN (R : Rules cfg) : Nat → MState cfg → MState cfg → Prop
  | refl (s : MState cfg) : MStepsN R 0 s s
  | tail {n : Nat} {s s' s'' : MState cfg} :
      MStepsN R n s s' → MStep R s' s'' → MStepsN R (n + 1) s s''

theorem MStepsN.toMSteps {R : Rules cfg} {n : Nat} {s s' : MState cfg}
    (h : MStepsN R n s s') : MSteps R s s' := by
  induction h with
  | refl s => exact MSteps.refl s
  | tail _ hstep ih => exact MSteps.tail ih hstep

/-- `n` evacuate steps are a run of `MStep R` while the source stays tainted with content
and the target stays clean with room — for any `R`: the step needs no `R.mov`. -/
theorem evacIter_msteps {R : Rules cfg} {s : MState cfg} {i j : Fin cfg.nrSpb} (hij : i ≠ j)
    (hi : 0 < s.live i) (hj : s.live j = 0) :
    ∀ n, n ≤ s.mov i → s.mov j + n ≤ cfg.K → MStepsN R n s (evacIter s i j n)
  | 0, _, _ => MStepsN.refl s
  | n + 1, hn, hr =>
    MStepsN.tail (evacIter_msteps hij hi hj n (by omega) (by omega))
      (MStep.evacuate (evacIter s i j n) i j
        (by rw [evacIter_live]; exact hi)
        (by rw [evacIter_mov_i hij]; omega)
        (by rw [evacIter_live]; exact hj)
        (by rw [evacIter_mov_j hij]; omega))

/-- **Bounded drain**: under `Live` with `p` pinned pages, exactly `mov i − p` evacuate
steps lead to a state in which the source holds its pinned pages only, the target holds
the rest, `live`, `peak` and every other region are unchanged. -/
theorem evacuate_drains {R : Rules cfg} {p : Nat} {s : MState cfg} {i j : Fin cfg.nrSpb}
    (h : Live p s i j) :
    ∃ s', MStepsN R (s.mov i - p) s s' ∧ s'.live = s.live ∧ s'.peak = s.peak ∧
      s'.mov i = p ∧ s'.mov j = s.mov j + (s.mov i - p) ∧
      ∀ l, l ≠ i → l ≠ j → s'.mov l = s.mov l := by
  obtain ⟨hij, hi, hj, hp, hroom⟩ := h
  refine ⟨evacIter s i j (s.mov i - p), evacIter_msteps hij hi hj _ (by omega) hroom,
    evacIter_live _, evacIter_peak _, ?_, evacIter_mov_j hij _,
    fun l hli hlj => evacIter_mov_other _ hli hlj⟩
  rw [evacIter_mov_i hij]; omega

/-- The drained run under `Rules.reserve r` keeps the reserve invariant: liveness and the
bound's safety compose. -/
theorem evacuate_drains_reserveInv {r b p : Nat} {s : MState cfg} {i j : Fin cfg.nrSpb}
    (hinv : ReserveInv r b s) (h : Live p s i j) :
    ∃ s', MStepsN (Rules.reserve r) (s.mov i - p) s s' ∧ ReserveInv r b s' ∧
      s'.mov i = p ∧ s'.nrTainted = s.nrTainted := by
  obtain ⟨s', hrun, hl, hpk, hmi, -, -⟩ := evacuate_drains (R := Rules.reserve r) h
  refine ⟨s', hrun, reserveInv_steps hinv hrun.toMSteps, hmi, ?_⟩
  simp only [MState.nrTainted, MState.proj, hl, hpk]

/-- The same run in the tagged step relation of §3: tags (0, 0, 0) — no miss, no breach,
no fresh claim — under any free gate, rules, oracle and policy. -/
theorem evacIter_gtrace {F : FreeGate cfg} {R : Rules cfg} {obs : MOracle cfg} {π : MPolicy cfg}
    {r : Nat} {s : MState cfg} {i j : Fin cfg.nrSpb} (hij : i ≠ j)
    (hi : 0 < s.live i) (hj : s.live j = 0) :
    ∀ n, n ≤ s.mov i → s.mov j + n ≤ cfg.K → GTrace F R obs π r s (evacIter s i j n) 0 0 0
  | 0, _, _ => GTrace.refl s
  | n + 1, hn, hr =>
    GTrace.tail (evacIter_gtrace hij hi hj n (by omega) (by omega))
      (GStep.evacuate (evacIter s i j n) i j
        (by rw [evacIter_live]; exact hi)
        (by rw [evacIter_mov_i hij]; omega)
        (by rw [evacIter_live]; exact hj)
        (by rw [evacIter_mov_j hij]; omega))

theorem evacuate_drains_gtrace {F : FreeGate cfg} {R : Rules cfg} {obs : MOracle cfg}
    {π : MPolicy cfg} {r p : Nat} {s : MState cfg} {i j : Fin cfg.nrSpb} (h : Live p s i j) :
    ∃ s', GTrace F R obs π r s s' 0 0 0 ∧ s'.mov i = p ∧ s'.nrTainted = s.nrTainted := by
  obtain ⟨hij, hi, hj, hp, hroom⟩ := h
  refine ⟨evacIter s i j (s.mov i - p), evacIter_gtrace hij hi hj _ (by omega) hroom, ?_, ?_⟩
  · rw [evacIter_mov_i hij]; omega
  · simp only [MState.nrTainted, MState.proj, evacIter_live, evacIter_peak]

/-! ### Sweeps -/

/-- `k` consecutive sweeps of the worker over source `i`: each is a run of steps that
lowers the source's movable content by at least one page (a sweep that moves nothing is
stuck and is not a sweep here). -/
inductive Sweeps (R : Rules cfg) (i : Fin cfg.nrSpb) : Nat → MState cfg → MState cfg → Prop
  | refl (s : MState cfg) : Sweeps R i 0 s s
  | tail {k n : Nat} {s s' s'' : MState cfg} :
      Sweeps R i k s s' → 0 < n → MSteps R s' s'' → s''.mov i + n = s'.mov i →
      Sweeps R i (k + 1) s s''

theorem sweeps_le {R : Rules cfg} {i : Fin cfg.nrSpb} {k : Nat} {s s' : MState cfg}
    (h : Sweeps R i k s s') : s'.mov i + k ≤ s.mov i := by
  induction h with
  | refl s => simp
  | tail _ hn _ hm ih => omega

/-- **Bounded sweeps unless pinned**: while at least the `p` pinned pages remain, no more
than `mov i − p` sweeps have moved anything. -/
theorem sweeps_bounded {R : Rules cfg} {i : Fin cfg.nrSpb} {k p : Nat} {s s' : MState cfg}
    (h : Sweeps R i k s s') (hp : p ≤ s'.mov i) : k ≤ s.mov i - p := by
  have := sweeps_le h; omega

/-- The drained run of `evacuate_drains` is itself one sweep when `p < mov i`. -/
theorem evacuate_drains_sweep {R : Rules cfg} {p : Nat} {s : MState cfg} {i j : Fin cfg.nrSpb}
    (h : Live p s i j) : ∃ s', Sweeps R i 1 s s' ∧ s'.mov i = p := by
  obtain ⟨s', hrun, -, -, hmi, -, -⟩ := evacuate_drains (R := R) h
  obtain ⟨-, -, -, hp, -⟩ := h
  exact ⟨s', Sweeps.tail (n := s.mov i - p) (Sweeps.refl s) (by omega) hrun.toMSteps (by omega), hmi⟩

end Liveness
end ModelGaps
end MMSpecs
