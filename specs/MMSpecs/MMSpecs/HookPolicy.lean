/-
# Spec 21 — the hook contract as a type: the kernel builds the candidates, the program chooses

`findings/21-bpf-hook.md` builds `04` §4's hook as a BPF struct_ops object. The kernel
builds, from its exact per-region index, the set of regions a request may be placed in —
tainted regions with room while one exists, otherwise clean regions (with ≥ r free blocks
under the reserve of `ModelGaps.MovableSide`) — and the program returns a position in that
list or refuses. This file states the split in the bin model of `Proposal`: a `CandPolicy`
is a function from the state to an element of the kernel's candidate set (or `none`); its
induced `Policy` is admissible for *every* such function, so `taint_bound_policy` applies
to every program the kernel can run. What the program sees in the kernel is the whole
per-region view plus the list (`struct steer_policy_ctx`); what it may *return* is this type.
-/
import MMSpecs.Proposal

namespace MMSpecs
namespace HookPolicy

open Patchsets.BinModel Proposal

variable {cfg : Config}

/-- The kernel's half: the admissible candidates for one non-movable page in state `s` —
`pick_tainted`'s list while some tainted region has room, `pick_clean`'s list otherwise
(`findings/21` §1.4 items 1–3). -/
def candidates (s : State cfg) : Finset (Fin cfg.nrSpb) :=
  if taintedHasSpace s then Finset.univ.filter (fun j => 0 < s.live j ∧ s.live j < cfg.K)
  else Finset.univ.filter (fun j => s.live j = 0)

/-- The program's half: a choice among the candidates, or refusal. The return contract of
`21` §1.2 ("an index into `cands[]` or `STEER_POLICY_REFUSE`") is this type: an answer
outside the list is not expressible (the kernel maps such an answer to the built-in's). -/
def CandPolicy (cfg : Config) := (s : State cfg) → Option {j : Fin cfg.nrSpb // j ∈ candidates s}

/-- The policy the kernel runs when it calls the program. -/
def CandPolicy.toPolicy (f : CandPolicy cfg) : Policy cfg := fun s => (f s).map Subtype.val

theorem mem_candidates {s : State cfg} {j : Fin cfg.nrSpb} (h : j ∈ candidates s) :
    (taintedHasSpace s → 0 < s.live j ∧ s.live j < cfg.K) ∧
    (¬ taintedHasSpace s → s.live j = 0) := by
  by_cases hsp : taintedHasSpace s
  · simp only [candidates, hsp, ↓reduceIte, Finset.mem_filter, Finset.mem_univ, true_and] at h
    exact ⟨fun _ => h, fun h' => absurd hsp h'⟩
  · simp only [candidates, hsp, ↓reduceIte, Finset.mem_filter, Finset.mem_univ, true_and] at h
    exact ⟨fun h' => absurd h' hsp, fun _ => h⟩

/-- **Every program is admissible**: whatever a `CandPolicy` chooses — by taint count, by
region number, by anything in the context, or refusal — its induced policy satisfies
`Proposal.Admissible`, hence `taint_bound_policy`. The kernel's list, not the program,
carries the obligation. -/
theorem candPolicy_admissible (f : CandPolicy cfg) : Admissible f.toPolicy := by
  intro s i hi
  simp only [CandPolicy.toPolicy, Option.map_eq_some_iff] at hi
  obtain ⟨⟨j, hj⟩, _, rfl⟩ := hi
  exact mem_candidates hj

/-- The bound for every program, from an empty zone. -/
theorem taint_bound_candPolicy (f : CandPolicy cfg) {s : State cfg}
    (hs : PSteps f.toPolicy (init cfg) s) :
    s.nrTainted ≤ (s.peak + cfg.K - 1) / cfg.K :=
  taint_bound_policy (candPolicy_admissible f) hs

/-- Completeness of the kernel's list (`ModelGaps.Sampled.Complete` at this level): while
some tainted region has room, every tainted region with room is a candidate — the program
never sees a sample. -/
theorem candidates_complete {s : State cfg} (hsp : taintedHasSpace s) {j : Fin cfg.nrSpb}
    (hj : 0 < s.live j ∧ s.live j < cfg.K) : j ∈ candidates s := by
  simp only [candidates, hsp, ↓reduceIte, Finset.mem_filter, Finset.mem_univ, true_and]
  exact hj

/-- Soundness: a candidate on the tainted side is tainted with room, one on the clean side is
clean. -/
theorem candidates_sound {s : State cfg} {j : Fin cfg.nrSpb} (hj : j ∈ candidates s) :
    (taintedHasSpace s ∧ 0 < s.live j ∧ s.live j < cfg.K) ∨
    (¬ taintedHasSpace s ∧ s.live j = 0) := by
  by_cases hsp : taintedHasSpace s
  · exact Or.inl ⟨hsp, (mem_candidates hj).1 hsp⟩
  · exact Or.inr ⟨hsp, (mem_candidates hj).2 hsp⟩

/-- The clean side is non-empty only when no tainted region has room: a program is never
offered a clean region while a tainted one could take the page (`21` §1.4 item 2). -/
theorem clean_candidate_no_space {s : State cfg} {j : Fin cfg.nrSpb} (hj : j ∈ candidates s)
    (hz : s.live j = 0) : ¬ taintedHasSpace s := by
  intro hsp
  have := (mem_candidates hj).1 hsp
  omega

/-- Refusal is a program (`refuse_admissible` restated). -/
def refuse : CandPolicy cfg := fun _ => none

/-- Two programs are both admissible however they differ (the `differs` counter of `21` §2 is
unconstrained): `admissible_choice` at the hook type. -/
theorem candPolicy_choice (f g : CandPolicy cfg) (sel : State cfg → Bool) :
    Admissible (fun s => if sel s then f.toPolicy s else g.toPolicy s) :=
  admissible_choice _ _ (candPolicy_admissible f) (candPolicy_admissible g) sel

end HookPolicy
end MMSpecs
