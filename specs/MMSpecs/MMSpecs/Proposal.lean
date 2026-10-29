/-
# Spec 4 — the proposed general anti-fragmentation algorithm with policy hooks

`findings/04-proposed-algorithm.md` describes an allocator organised around
*regions* (1G superpageblocks) with tracked content, in which every placement
decision for non-movable content is made by a **policy** that may be replaced
or tuned at run time (an eBPF struct_ops / hook), subject to an **admissibility
contract**.  This file proves that the headline guarantee — the taint bound of
`Patchsets.BinModel.taint_bound` — holds for *every* admissible policy, so the
hook can never break it; it can only choose among admissible candidates (e.g.
by NUMA distance, by expected lifetime, by SPB fullness bucket).

The contract is the minimal one:

> If some tainted region still has usable capacity for this request, the
> policy must pick such a region.  Only when none has may it open a clean one,
> and it may always *refuse* (return `none`) instead.

Refusal is what `ALLOC_HIGHORDER_OPTIONAL` / `__GFP_NORETRY` callers get.
-/
import MMSpecs.Patchsets

namespace MMSpecs
namespace Proposal

open Patchsets.BinModel

variable {cfg : Config}

/-- A placement policy: given the state, choose a region for one page of
non-movable content, or refuse. -/
def Policy (cfg : Config) := State cfg → Option (Fin cfg.nrSpb)

/-- Some tainted region still has room. -/
def taintedHasSpace (s : State cfg) : Prop := ∃ j, 0 < s.live j ∧ s.live j < cfg.K

instance (s : State cfg) : Decidable (taintedHasSpace s) := by
  unfold taintedHasSpace; infer_instance

/-- **Admissibility contract** for policies (what the eBPF hook must respect).
Everything else — which of the admissible regions, whether to refuse — is
free. -/
def Admissible (π : Policy cfg) : Prop :=
  ∀ s i, π s = some i →
    (taintedHasSpace s → 0 < s.live i ∧ s.live i < cfg.K) ∧
    (¬ taintedHasSpace s → s.live i = 0)

/-- Steps of the proposed allocator driven by policy `π`; frees are unchanged. -/
inductive PStep (π : Policy cfg) : State cfg → State cfg → Prop
  | alloc (s : State cfg) (i : Fin cfg.nrSpb) :
      π s = some i → s.live i < cfg.K →
      PStep π s ⟨Function.update s.live i (s.live i + 1), max s.peak (s.total + 1)⟩
  | free (s : State cfg) (i : Fin cfg.nrSpb) :
      0 < s.live i →
      PStep π s ⟨Function.update s.live i (s.live i - 1), s.peak⟩

/-- Every step of an admissible policy from a capacity-bounded state is a step
of the steering discipline. -/
theorem pstep_sub_step {π : Policy cfg} (hπ : Admissible π) {s s' : State cfg}
    (hb : s.Bounded) (h : PStep π s s') : Step s s' := by
  cases h with
  | alloc i hpi hlt =>
    obtain ⟨h1, h2⟩ := hπ s i hpi
    by_cases hsp : taintedHasSpace s
    · obtain ⟨hpos, _⟩ := h1 hsp
      exact Step.allocTainted s i hpos hlt
    · have hz := h2 hsp
      have hfull : ∀ j, 0 < s.live j → s.live j = cfg.K := by
        intro j hj
        by_contra hne
        exact hsp ⟨j, hj, lt_of_le_of_ne (hb.le_K j) hne⟩
      have : (⟨Function.update s.live i (s.live i + 1), max s.peak (s.total + 1)⟩ : State cfg)
          = ⟨Function.update s.live i 1, max s.peak (s.total + 1)⟩ := by
        rw [hz]
      rw [this]
      exact Step.allocFresh s i hz hfull
  | free i hpos => exact Step.free s i hpos

/-- Reachability under a policy. -/
abbrev PSteps (π : Policy cfg) := Steps (PStep π)

theorem psteps_sub_steps {π : Policy cfg} (hπ : Admissible π) {s : State cfg}
    (h : PSteps π (init cfg) s) : Steps Step (init cfg) s := by
  induction h with
  | refl => exact Steps.refl _
  | tail _ hstep ih =>
    have hb := (inv_steps inv_init ih).1
    exact Steps.tail ih (pstep_sub_step hπ hb hstep)

/-- **Main theorem of the proposal**: for every admissible policy, from an
empty zone, tainted regions ≤ ⌈peak non-movable demand / K⌉. -/
theorem taint_bound_policy {π : Policy cfg} (hπ : Admissible π) {s : State cfg}
    (hs : PSteps π (init cfg) s) :
    s.nrTainted ≤ (s.peak + cfg.K - 1) / cfg.K :=
  taint_bound (psteps_sub_steps hπ hs)

/-- **Hook freedom**: two admissible policies may differ on every state and
still both satisfy the bound; in particular any tie-breaker among admissible
candidates is allowed.  Formally: the set of admissible policies is closed
under pointwise choice between admissible candidates. -/
theorem admissible_choice (π₁ π₂ : Policy cfg) (h₁ : Admissible π₁) (h₂ : Admissible π₂)
    (sel : State cfg → Bool) :
    Admissible (fun s => if sel s then π₁ s else π₂ s) := by
  intro s i hi
  simp only at hi
  split_ifs at hi with hsel
  · exact h₁ s i hi
  · exact h₂ s i hi

/-- Refusal is always admissible: the policy that returns `none` everywhere
(every allocation fails rather than tainting). -/
theorem refuse_admissible : Admissible (fun _ : State cfg => none) := by
  intro s i hi; simp at hi

/-- The *canonical* policy of the superpageblock series: prefer the fullest
tainted region with space (patch 10/11 fullness buckets), else any empty one;
specified as a choice function given by the caller to keep it computable.

The v7.3 prototype `steer-oct2026` (`experiments/quick-suite/kernels/steer-oct2026/`,
`findings/07`) instantiates this at pageblock granularity: `pickTainted` = the
region with the most non-movable-labelled blocks among the free buddies scanned
on the fallback list, `pickEmpty` = the highest region without such blocks. It is
admissible only up to two approximations the theorem does not cover: the scan is
bounded (`vm.steer_scan`), so a tainted region with room can be missed, and
"tainted" is decided by block labels plus boot-reserved blocks, not by content
(`findings/06` §3.7 on the label/content gap). -/
def canonical (pickTainted pickEmpty : State cfg → Option (Fin cfg.nrSpb)) : Policy cfg :=
  fun s => if h : taintedHasSpace s then pickTainted s else pickEmpty s

theorem canonical_admissible (pickTainted pickEmpty : State cfg → Option (Fin cfg.nrSpb))
    (hT : ∀ s i, pickTainted s = some i → 0 < s.live i ∧ s.live i < cfg.K)
    (hE : ∀ s i, pickEmpty s = some i → s.live i = 0) :
    Admissible (canonical pickTainted pickEmpty) := by
  intro s i hi
  unfold canonical at hi
  split_ifs at hi with hsp
  · exact ⟨fun _ => hT s i hi, fun h => absurd hsp h⟩
  · exact ⟨fun h => absurd h hsp, fun _ => hE s i hi⟩

end Proposal
end MMSpecs
