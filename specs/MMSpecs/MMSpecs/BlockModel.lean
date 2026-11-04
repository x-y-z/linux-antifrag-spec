/-
# Spec 7 — block granularity: the reviewers' scenario of findings/04 §7 as a theorem

`Patchsets.BinModel` counts non-movable *pages* in *regions*.  The October 2026 review
thread (Weiner: "a flurry of short-lived unmovable allocations might explode the unmovable
blocks"; Dev Jain: "lots of UNMOVABLE pageblocks … unable to be rescued") is about
*pageblocks* and about the *label*, which the kernel never clears when a block's content
dies: a block claimed for non-movable content stays labelled until a whole-block claim by
another type relabels it.  This file is the bin model at block granularity with that
stickiness:

* `BState`: per block, the live non-movable pages (capacity `C` per block) and a sticky
  label `lab` (set by a claim, never cleared by a free), plus the peak of the total.
* `Convert`: the allocator of the "convert any movable block" patch — R2 (every block that
  receives non-movable content is relabelled) and nothing else: a page may go to *any*
  block with room.
* `Pack`: R3 at block level — a page goes to a labelled block with room while one exists;
  an unlabelled block is claimed only when every labelled block is full.  This is what
  Weiner's per-cpu ownership does inside the pcp (fill the owned block first) and what the
  prototype's `pack` refill (patch 3) does on the zone lists.

Proved:
* `flurry_explodes` — **the reviewers' scenario**: under `Convert`, for every `n ≤ blocks`
  there is a trace in which at most one non-movable page is live at any time (peak 1) and
  `n` blocks end up labelled non-movable, all of them empty.  The number of unmovable
  blocks tracks the number of *events*, not the live volume.
* `pack_bound` — **the rule that prevents it**: under `Pack`, labelled blocks ≤ ⌈peak/C⌉
  from an empty zone (with peak 1 that is one block), by the invariant of
  `BinModel.inv_step` over labels instead of content — simpler, since a free changes no
  label.  So R3 at block level answers Weiner's objection; R2 alone does not.
* `regions_le_labelled` / `pack_region_bound`: regions with a labelled block are at most the
  labelled blocks, so block-level packing alone bounds tainted regions by ⌈peak/C⌉ — one
  region per block's worth of demand, not per region's worth.  The region bound ⌈peak/K⌉
  with `K` = blocks per region needs packing *across* blocks of the same region, which is
  the region-level rule of `BinModel` with slot = whole pageblock (`Refinement.KState`):
  the two levels compose, they do not collapse.

The pcp layer's stale-list-index hazard (research report §D.14) is `PcpHazard.lean`.
-/
import MMSpecs.ModelGaps

namespace MMSpecs
namespace BlockModel

/-- `nrBlocks` pageblocks of non-movable capacity `C` pages each. -/
structure BCfg where
  nrBlocks : Nat
  C : Nat
  C_pos : 0 < C

variable {cfg : BCfg}

/-- Per block: live non-movable pages, the sticky non-movable label, and the peak total. -/
structure BState (cfg : BCfg) where
  pages : Fin cfg.nrBlocks → Nat
  lab : Fin cfg.nrBlocks → Bool
  peak : Nat

namespace BState

variable (s : BState cfg)

def total : Nat := ∑ i, s.pages i
/-- Blocks labelled non-movable. -/
def labelled : Finset (Fin cfg.nrBlocks) := Finset.univ.filter (fun i => s.lab i = true)
def nrLabelled : Nat := s.labelled.card

/-- A claim of one page in block `i`: content and label. -/
def claim (i : Fin cfg.nrBlocks) : BState cfg :=
  ⟨Function.update s.pages i (s.pages i + 1), Function.update s.lab i true,
    max s.peak (s.total + 1)⟩
/-- A free: content only, the label stays. -/
def free (i : Fin cfg.nrBlocks) : BState cfg :=
  ⟨Function.update s.pages i (s.pages i - 1), s.lab, s.peak⟩

end BState

def binit (cfg : BCfg) : BState cfg := ⟨fun _ => 0, fun _ => false, 0⟩

/-- R2 only: any block with room may receive a non-movable page and is relabelled. -/
inductive Convert : BState cfg → BState cfg → Prop
  | alloc (s : BState cfg) (i : Fin cfg.nrBlocks) : s.pages i < cfg.C → Convert s (s.claim i)
  | free (s : BState cfg) (i : Fin cfg.nrBlocks) : 0 < s.pages i → Convert s (s.free i)

/-- R3 at block level: fill a labelled block with room; claim an unlabelled block only when
every labelled block is full. -/
inductive Pack : BState cfg → BState cfg → Prop
  | allocLab (s : BState cfg) (i : Fin cfg.nrBlocks) :
      s.lab i = true → s.pages i < cfg.C → Pack s (s.claim i)
  | allocFresh (s : BState cfg) (i : Fin cfg.nrBlocks) :
      s.lab i = false → s.pages i < cfg.C → (∀ j, s.lab j = true → s.pages j = cfg.C) →
      Pack s (s.claim i)
  | free (s : BState cfg) (i : Fin cfg.nrBlocks) : 0 < s.pages i → Pack s (s.free i)

inductive Steps (R : BState cfg → BState cfg → Prop) : BState cfg → BState cfg → Prop
  | refl (s : BState cfg) : Steps R s s
  | tail {s s' s'' : BState cfg} : Steps R s s' → R s' s'' → Steps R s s''

theorem pack_convert {s s' : BState cfg} (h : Pack s s') : Convert s s' := by
  cases h with
  | allocLab i _ hlt => exact Convert.alloc s i hlt
  | allocFresh i _ hlt _ => exact Convert.alloc s i hlt
  | free i hpos => exact Convert.free s i hpos

/-! ## Arithmetic of the label set -/

theorem labelled_update_true (s : BState cfg) (i : Fin cfg.nrBlocks) (pg : Fin cfg.nrBlocks → Nat)
    (pk : Nat) :
    BState.labelled (cfg := cfg) ⟨pg, Function.update s.lab i true, pk⟩ = insert i s.labelled := by
  ext j
  simp only [BState.labelled, Finset.mem_filter, Finset.mem_univ, true_and, Finset.mem_insert]
  by_cases hji : j = i
  · subst hji; simp
  · simp [hji]

theorem labelled_free (s : BState cfg) (i : Fin cfg.nrBlocks) : (s.free i).labelled = s.labelled := rfl

theorem total_update (s : BState cfg) (i : Fin cfg.nrBlocks) (v : Nat)
    (lb : Fin cfg.nrBlocks → Bool) (pk : Nat) :
    (BState.total (cfg := cfg) ⟨Function.update s.pages i v, lb, pk⟩) + s.pages i = s.total + v := by
  unfold BState.total
  simp only
  rw [← Finset.sum_erase_add _ _ (Finset.mem_univ i),
      ← Finset.sum_erase_add _ _ (Finset.mem_univ i)]
  rw [Function.update_self]
  have : ∀ j ∈ Finset.univ.erase i, Function.update s.pages i v j = s.pages j := by
    intro j hj
    rw [Function.update_of_ne (Finset.ne_of_mem_erase hj)]
  rw [Finset.sum_congr rfl this]
  ring

/-- When content implies label and every labelled block is full, the total is
`labelled · C`. -/
theorem total_of_full (s : BState cfg) (hcl : ∀ j, 0 < s.pages j → s.lab j = true)
    (hfull : ∀ j, s.lab j = true → s.pages j = cfg.C) : s.total = s.nrLabelled * cfg.C := by
  unfold BState.total BState.nrLabelled BState.labelled
  rw [Finset.card_eq_sum_ones, Finset.sum_mul, Finset.sum_filter]
  apply Finset.sum_congr rfl
  intro j _
  split_ifs with h
  · rw [hfull j h]; ring
  · by_contra hne
    exact h (hcl j (Nat.pos_of_ne_zero hne))

/-! ## The reviewers' scenario -/

/-- After `k` rounds of "claim block k, free it": no content, blocks `< k` labelled. -/
def flurry (k : Nat) : BState cfg := ⟨fun _ => 0, fun j => decide (j.val < k), if k = 0 then 0 else 1⟩

theorem flurry_total (k : Nat) : (flurry (cfg := cfg) k).total = 0 := by
  simp [BState.total, flurry]

theorem flurry_steps (n : Nat) (hn : n ≤ cfg.nrBlocks) :
    Steps Convert (binit cfg) (flurry n) := by
  induction n with
  | zero =>
    have : flurry (cfg := cfg) 0 = binit cfg := by
      simp [flurry, binit]
    rw [this]; exact Steps.refl _
  | succ k ih =>
    have hk : k < cfg.nrBlocks := by omega
    set i : Fin cfg.nrBlocks := ⟨k, hk⟩ with hi
    have h1 : Convert (flurry (cfg := cfg) k) ((flurry k).claim i) :=
      Convert.alloc _ i (by simp [flurry]; exact cfg.C_pos)
    have h2 : Convert ((flurry (cfg := cfg) k).claim i) (((flurry k).claim i).free i) :=
      Convert.free _ i (by simp [flurry, BState.claim])
    have heq : ((flurry (cfg := cfg) k).claim i).free i = flurry (k + 1) := by
      simp only [flurry, BState.claim, BState.free, BState.total, Finset.sum_const_zero]
      simp only [BState.mk.injEq]
      refine ⟨?_, ?_, ?_⟩
      · funext j; by_cases hji : j = i
        · subst hji; simp
        · simp [hji]
      · funext j; by_cases hji : j = i
        · subst hji; simp [hi]
        · have : j.val ≠ k := fun h => hji (Fin.ext (by simp [hi, h]))
          simp only [Function.update_of_ne hji]
          by_cases hjk : j.val < k
          · simp [hjk, Nat.lt_succ_of_lt hjk]
          · have : ¬ j.val < k + 1 := by omega
            simp [hjk, this]
      · by_cases hk0 : k = 0 <;> simp [hk0]
    rw [← heq]
    exact Steps.tail (Steps.tail (ih (by omega)) h1) h2

theorem flurry_nrLabelled (n : Nat) (hn : n ≤ cfg.nrBlocks) :
    (flurry (cfg := cfg) n).nrLabelled = n := by
  induction n with
  | zero => simp [BState.nrLabelled, BState.labelled, flurry]
  | succ k ih =>
    have hk : k < cfg.nrBlocks := by omega
    have hset : (flurry (cfg := cfg) (k + 1)).labelled = insert ⟨k, hk⟩ (flurry k).labelled := by
      ext j
      simp only [BState.labelled, flurry, Finset.mem_filter, Finset.mem_univ, true_and,
        Finset.mem_insert, decide_eq_true_eq]
      constructor
      · intro h
        by_cases hjk : j.val = k
        · left; exact Fin.ext hjk
        · right; omega
      · rintro (rfl | h)
        · exact Nat.lt_succ_self _
        · omega
    have hnot : (⟨k, hk⟩ : Fin cfg.nrBlocks) ∉ (flurry (cfg := cfg) k).labelled := by
      simp [BState.labelled, flurry]
    have := ih (by omega)
    simp only [BState.nrLabelled] at this ⊢
    rw [hset, Finset.card_insert_of_notMem hnot, this]

/-- **The reviewers' scenario** (`findings/04` §7): under R2 alone, `n` short-lived
non-movable pages, never more than one live at a time, leave `n` pageblocks labelled
non-movable and empty — the labelled count tracks the events, not the live volume. -/
theorem flurry_explodes (n : Nat) (hn : n ≤ cfg.nrBlocks) :
    ∃ s : BState cfg, Steps Convert (binit cfg) s ∧ s.peak ≤ 1 ∧ s.total = 0 ∧ s.nrLabelled = n :=
  ⟨flurry n, flurry_steps n hn, by simp only [flurry]; split_ifs <;> omega, flurry_total n,
    flurry_nrLabelled n hn⟩

/-! ## The rule that prevents it -/

/-- Invariant of `Pack`: capacities respected, content implies label, and the peak accounts
for all but one labelled block at `C` pages each. -/
def PInv (s : BState cfg) : Prop :=
  (∀ i, s.pages i ≤ cfg.C) ∧ s.total ≤ s.peak ∧ (∀ j, 0 < s.pages j → s.lab j = true) ∧
  (s.nrLabelled = 0 ∨ (s.nrLabelled - 1) * cfg.C + 1 ≤ s.peak)

theorem pinv_init : PInv (binit cfg) := by
  refine ⟨fun _ => Nat.zero_le _, by simp [BState.total, binit], fun j h => by simp [binit] at h,
    Or.inl ?_⟩
  simp [BState.nrLabelled, BState.labelled, binit]

theorem pinv_step {s s' : BState cfg} (hi : PInv s) (h : Pack s s') : PInv s' := by
  obtain ⟨hC, htp, hcl, hinv⟩ := hi
  cases h with
  | allocLab i hlab hlt =>
    have htot := total_update s i (s.pages i + 1) (Function.update s.lab i true)
      (max s.peak (s.total + 1))
    have hset : (s.claim i).labelled = s.labelled := by
      simp only [BState.claim]
      rw [labelled_update_true]
      exact Finset.insert_eq_of_mem (by simp [BState.labelled, hlab])
    refine ⟨?_, ?_, ?_, ?_⟩
    · intro j; by_cases hji : j = i
      · subst hji; simp [BState.claim]; omega
      · simp [BState.claim, Function.update_of_ne hji]; exact hC j
    · simp only [BState.claim] at htot ⊢; simp only [BState.total] at htot htp ⊢; omega
    · intro j hj; by_cases hji : j = i
      · subst hji; simp [BState.claim]
      · simp only [BState.claim, Function.update_of_ne hji] at hj ⊢; exact hcl j hj
    · simp only [BState.nrLabelled, hset]
      rcases hinv with h | h
      · exact Or.inl h
      · exact Or.inr (le_trans h (le_max_left _ _))
  | allocFresh i hz _ hfull =>
    have htot := total_update s i (s.pages i + 1) (Function.update s.lab i true)
      (max s.peak (s.total + 1))
    have hall := total_of_full s hcl hfull
    have hset : (s.claim i).labelled = insert i s.labelled := by
      simp only [BState.claim]; rw [labelled_update_true]
    have hnotin : i ∉ s.labelled := by simp [BState.labelled, hz]
    have hpi : s.pages i = 0 := by
      by_contra hne; have := hcl i (Nat.pos_of_ne_zero hne); simp [hz] at this
    refine ⟨?_, ?_, ?_, Or.inr ?_⟩
    · intro j; by_cases hji : j = i
      · subst hji; simp [BState.claim, hpi]; exact cfg.C_pos
      · simp [BState.claim, Function.update_of_ne hji]; exact hC j
    · simp only [BState.claim] at htot ⊢; simp only [BState.total] at htot htp ⊢; omega
    · intro j hj; by_cases hji : j = i
      · subst hji; simp [BState.claim]
      · simp only [BState.claim, Function.update_of_ne hji] at hj ⊢; exact hcl j hj
    · simp only [BState.nrLabelled, hset, Finset.card_insert_of_notMem hnotin, Nat.add_sub_cancel]
      simp only [BState.nrLabelled] at hall
      simp only [BState.claim]
      rw [← hall]
      exact le_max_right _ _
  | free i hpos =>
    have htot := total_update s i (s.pages i - 1) s.lab s.peak
    refine ⟨?_, ?_, ?_, ?_⟩
    · intro j; by_cases hji : j = i
      · subst hji; simp [BState.free]; have := hC j; omega
      · simp [BState.free, Function.update_of_ne hji]; exact hC j
    · simp only [BState.free] at htot ⊢; simp only [BState.total] at htot htp ⊢; omega
    · intro j hj; by_cases hji : j = i
      · subst hji; simp only [BState.free, Function.update_self] at hj ⊢; exact hcl j (by omega)
      · simp only [BState.free, Function.update_of_ne hji] at hj ⊢; exact hcl j hj
    · simp only [BState.nrLabelled, labelled_free]; exact hinv

theorem pinv_steps {s s' : BState cfg} (hi : PInv s) (hs : Steps Pack s s') : PInv s' := by
  induction hs with
  | refl => exact hi
  | tail _ h ih => exact pinv_step ih h

/-- **Block-level packing bounds the labelled blocks by ⌈peak/C⌉** — with the flurry's
peak of 1, by one block: the rule that answers the review thread. -/
theorem pack_bound {s : BState cfg} (hs : Steps Pack (binit cfg) s) :
    s.nrLabelled ≤ (s.peak + cfg.C - 1) / cfg.C := by
  obtain ⟨_, _, _, hinv⟩ := pinv_steps pinv_init hs
  have := ModelGaps.le_add_ceil cfg.C_pos (n := s.nrLabelled) (b := 0) (p := s.peak)
    (by rcases hinv with h | h
        · exact Or.inl (by omega)
        · exact Or.inr (by simpa using h))
  simpa using this

/-! ## Regions -/

/-- Regions with a labelled block, for a block-to-region map. -/
def taintedRegions {R : Nat} (regionOf : Fin cfg.nrBlocks → Fin R) (s : BState cfg) :
    Finset (Fin R) := s.labelled.image regionOf

theorem regions_le_labelled {R : Nat} (regionOf : Fin cfg.nrBlocks → Fin R) (s : BState cfg) :
    (taintedRegions regionOf s).card ≤ s.nrLabelled :=
  Finset.card_image_le

/-- Block-level packing alone bounds the tainted *regions* by ⌈peak/C⌉, one region per
block's worth of demand; the region-level bound ⌈peak/K⌉ of `BinModel` needs the region rule
on top (slot = whole pageblock, `Refinement.KState`). -/
theorem pack_region_bound {R : Nat} (regionOf : Fin cfg.nrBlocks → Fin R) {s : BState cfg}
    (hs : Steps Pack (binit cfg) s) :
    (taintedRegions regionOf s).card ≤ (s.peak + cfg.C - 1) / cfg.C :=
  le_trans (regions_le_labelled regionOf s) (pack_bound hs)

end BlockModel
end MMSpecs
