/-
# Spec 6 — the kernel's counters refine the bin model (findings/20 §1; review items B2, B3, B5, B6)

`ModelGaps.Combined.taint_bound_general` is stated over `MState`, whose slot is a whole
pageblock and whose steps are the model's.  The prototype kernels (`steer-oct2026` patch 4,
`steer-r5` patches 5–9, `steer-wm` patches 10–12) export counters, and `findings/15` §3
instantiates the theorem to those counters by an *informal* mapping.  This file makes the
mapping a theorem where it is one and a counter-model where it is not.

**The kernel-level model** (`KState`, `KEvent`, `KStep`).  A state is, per 1 GiB region,
the number of pageblocks the kernel labels non-movable (`nm`, the zone's `steer_nm[]`,
boot-reserved blocks included) and the number of blocks that hold movable content and are
not wholly free (`mv`); the region's whole free blocks are `K − nm − mv` (`steer_free_blocks[]`
up to the claimable-type restriction of patch 11), `K` being the region's claimable blocks.
The events are the ones the counters name: a non-movable fallback claim into a tainted
region (`claimTainted`; `claimReserve` when the region has at most `r` free blocks — rule
(iii) of `findings/10` §3b), a forced fresh claim (`claimForced`: the index shows no tainted
region with a free block; `fresh_reserve_miss` when the clean region opened has fewer than `r`),
an unforced fresh claim (`claimUnforced`: a walk miss whose list head fell in a clean region
while the index showed a tainted one with room — `claim_fresh − claim_fresh_forced`), a walk
miss that landed in a tainted region anyway (`walkTainted`), a movable allocation taking a
whole free block (`movTake`; `mov_breach` when it takes a tainted region from `r` to `r − 1`
free blocks — the kernel's `steer_count_breach()`), a movable request claiming a wholly free
non-movable-labelled block (`relabel`: the only way `steer_nm[]` decreases), a block of
movable content becoming wholly free (`freeMov`), and `stutter` for everything that changes
no block count: allocations served from fragments, from the pcp lists or from the requester's
own free lists, and frees that leave a block's label alone.  The movable-side policy is a
parameter `KRules`: `none` (v7.3, patches 1–8 in the escape form), `escape r` (patches 5–8),
`strict r` (patch 9 on the movable side, patch 12 on the fresh rule).

**The mapping** `KState.toM` is slot = whole pageblock, `live` := `nm`, `mov` := `mv`,
`peak` := the running peak of `Σ nm` *from the start state's own content* (B5: the theorem's
`peak` is not the demand since boot but the peak of the total, and `ktrace_start_le_peak`
says the start state's content is inside it).  Fragments and in-block traffic are stutter;
a relabel is the model's `freeNM` followed by `allocMov`.

**What is proved.**
* `kstep_ginv` / `ktrace_bound`: every kernel trace keeps the composed invariant of
  `Combined.GInv`, hence
  > tainted ≤ boot + ⌈peak/r⌉ + 2·unforced + fresh_reserve_miss + viol
  where `unforced` = `claim_fresh − claim_fresh_forced` (the model's misses, exactly:
  `kstep` simulates an unforced open with a blind oracle and a forced one with the exact
  index), `fresh_reserve_miss` is the model's `openBreach` on forced opens, an unforced open
  below the reserve is charged a second time (it is also an `openBreach`), and `viol` counts
  the movable landings that leave a tainted region below `r` free blocks — **rule (i) of
  `findings/10` §3b as the kernel's own event**, which the kernel does not count.
* `ktrace_strict`: under `KRules.strict` (refusal on both sides, patches 9 + 12) `viol` and
  `fresh_reserve_miss` are 0 by construction, so tainted ≤ boot + ⌈peak/r⌉ + 2·unforced, and
  with `claim_fresh = claim_fresh_forced` (every exact-index run) tainted ≤ boot + ⌈peak/r⌉.
  This is the instantiation `findings/15` §3 claims, now with its hypotheses explicit: the
  kernel must *enforce* (i) and (ii); reading the counters as zero is not the same thing.
* `ktrace_movBreach_le_viol`: every kernel crossing is a violation, so `mov_breach ≤ viol`.
* **`movBreach_not_proxy` (B3)**: the converse fails.  Under `KRules.escape 2` on two regions
  of three blocks, a trace with `mov_breach = 0`, `fresh_reserve_miss = 0`, `walk_miss = 0`
  reaches two tainted regions at non-movable peak 2, one above boot + ⌈peak/r⌉.  The model's
  breach happens when `mov` crosses `K − r`, i.e. when the region's free blocks are already
  below `r` (they are `r − live` at that step), so it is *never* a kernel crossing: the
  kernel's counter fires earlier in a region whose free blocks fall through `r` by a movable
  take, and not at all when they fell through `r` by a non-movable claim (rule (iii)) or by
  the open itself at exactly `r` free blocks (`fresh_reserve_ok`).  `mov_breach` is therefore
  a lower proxy of the violations, not an upper proxy of the model's breaches; what makes
  β = 0 in the strict runs is the refusal, not the counter reading.
* `ktrace_unforced_le_walkMiss`: misses ≤ `walk_miss` (a walk miss may land in a tainted
  region and cost nothing).
* `ktrace_nrTainted_le` / `ktrace_nrTainted_ge` (B6): boot + fresh claims − relabels ≤
  tainted ≤ boot + fresh claims under any lifetime; the equality of
  `Combined.gtrace_nrTainted_eq` is the case without relabels, and `relabel_breaks_equality`
  is the one-relabel witness (`claim_fresh` over-counts regions, `findings/12` §3.2).
-/
import MMSpecs.ModelGaps

namespace MMSpecs
namespace Refinement

open Patchsets.BinModel Proposal ModelGaps ModelGaps.MovableSide ModelGaps.Combined

variable {cfg : Config}

/-! ## The kernel-level state -/

/-- Per region: non-movable-labelled pageblocks (`steer_nm[]`), blocks holding movable content
that are not wholly free, and the running peak of the non-movable total. -/
structure KState (cfg : Config) where
  nm : Fin cfg.nrSpb → Nat
  mv : Fin cfg.nrSpb → Nat
  peak : Nat

namespace KState

variable (s : KState cfg)

/-- **The mapping to the model**: slot = whole pageblock, `live` = non-movable-labelled
blocks, `mov` = blocks with movable content, same peak. -/
def toM : MState cfg := ⟨s.nm, s.mv, s.peak⟩

/-- Whole free blocks of region `i` (`steer_free_blocks[i]`). -/
def free (i : Fin cfg.nrSpb) : Nat := cfg.K - (s.nm i + s.mv i)
def total : Nat := s.toM.total
def nrTainted : Nat := s.toM.nrTainted
def Bounded : Prop := s.toM.Bounded
/-- Every tainted region is within its reserve (the start-state hypothesis of
`taint_bound_general`). -/
def InReserve (r : Nat) : Prop := ∀ i, 0 < s.nm i → s.mv i + r ≤ cfg.K

/-- A non-movable claim of a whole free block in region `i`. -/
def claim (i : Fin cfg.nrSpb) : KState cfg :=
  ⟨Function.update s.nm i (s.nm i + 1), s.mv, max s.peak (s.total + 1)⟩
/-- A movable allocation takes a whole free block of region `i`. -/
def take (i : Fin cfg.nrSpb) : KState cfg := ⟨s.nm, Function.update s.mv i (s.mv i + 1), s.peak⟩
/-- A movable request claims a wholly free non-movable-labelled block of region `i`
(`change_pageblock_range` / `__move_freepages_block` to MOVABLE). -/
def relabel (i : Fin cfg.nrSpb) : KState cfg :=
  ⟨Function.update s.nm i (s.nm i - 1), Function.update s.mv i (s.mv i + 1), s.peak⟩
/-- A block of movable content becomes wholly free. -/
def freeMov (i : Fin cfg.nrSpb) : KState cfg := ⟨s.nm, Function.update s.mv i (s.mv i - 1), s.peak⟩

end KState

/-- The movable-side policy of a kernel: may a movable allocation take a whole free block of
region `i`, may a movable request claim a wholly free non-movable block there, and may a
forced fresh claim open clean region `i`. -/
structure KRules (cfg : Config) where
  take : KState cfg → Fin cfg.nrSpb → Prop
  relabel : KState cfg → Fin cfg.nrSpb → Prop
  openFresh : KState cfg → Fin cfg.nrSpb → Prop

/-- v7.3, and patches 1–4: no movable-side rule. -/
abbrev KRules.none : KRules cfg := ⟨fun _ _ => True, fun _ _ => True, fun _ _ => True⟩

/-- **Patches 9 + 12, strict**: a movable take is refused unless the region is clean or keeps
`r` whole free blocks after it (`vm.steer_reserve_strict`); a fresh claim is refused unless the
clean region has `r` free blocks (`vm.steer_r4`).  The `relabel` clause is the same reading
for the fallback claim of a movable request; whether the strict kernel's refusal in
`__rmqueue()` also covers that path is an assumption this file makes explicit, not a fact it
proves. -/
abbrev KRules.strict (r : Nat) : KRules cfg :=
  ⟨fun s i => s.nm i = 0 ∨ r + 1 ≤ s.free i,
   fun s i => s.nm i ≤ 1 ∨ r ≤ s.free i,
   fun s i => r ≤ s.free i⟩

/-- **Patches 5–8, escape form**: the strict take rule, except that when every clean region
has no whole free block a movable allocation may take a tainted region's block anyway; the
fresh rule is unchanged (a miss opens the region and is counted). -/
abbrev KRules.escape (r : Nat) : KRules cfg :=
  ⟨fun s i => s.nm i = 0 ∨ r + 1 ≤ s.free i ∨ (∀ j, s.nm j = 0 → s.free j = 0),
   fun s i => s.nm i ≤ 1 ∨ r ≤ s.free i ∨ (∀ j, s.nm j = 0 → s.free j = 0),
   fun _ _ => True⟩

/-! ## Events and the kernel's counters -/

/-- The event alphabet, named after the counters. -/
inductive KEvent (cfg : Config)
  | claimTainted (i : Fin cfg.nrSpb)
  | claimReserve (i : Fin cfg.nrSpb)
  | claimForced (i : Fin cfg.nrSpb)
  | claimUnforced (i : Fin cfg.nrSpb)
  | walkTainted (i : Fin cfg.nrSpb)
  | movTake (i : Fin cfg.nrSpb)
  | relabel (i : Fin cfg.nrSpb)
  | freeMov (i : Fin cfg.nrSpb)
  | stutter

/-- What the kernel counts along a trace (`/sys/kernel/debug/steer`), plus two quantities it
does not count but this file needs: `viol`, the movable landings that leave a tainted region
below `r` free blocks (rule (i) of `findings/10` §3b), and `relabels`. -/
structure Tags where
  /-- `claim_fresh_forced`. -/
  forced : Nat
  /-- `claim_fresh − claim_fresh_forced`. -/
  unforced : Nat
  /-- `walk_miss`. -/
  walkMiss : Nat
  /-- `fresh_reserve_miss`. -/
  reserveMiss : Nat
  /-- `mov_breach`: a movable take drops a tainted region from `r` to `r − 1` free blocks. -/
  movBreach : Nat
  /-- Movable content lands in a region that is tainted and below `r` free blocks afterwards. -/
  viol : Nat
  relabels : Nat
  deriving DecidableEq, Repr

namespace Tags

def zero : Tags := ⟨0, 0, 0, 0, 0, 0, 0⟩
def add (a b : Tags) : Tags :=
  ⟨a.forced + b.forced, a.unforced + b.unforced, a.walkMiss + b.walkMiss,
   a.reserveMiss + b.reserveMiss, a.movBreach + b.movBreach, a.viol + b.viol,
   a.relabels + b.relabels⟩

instance : Add Tags := ⟨add⟩

/-- `claim_fresh`. -/
def claimFresh (t : Tags) : Nat := t.forced + t.unforced

@[simp] theorem add_forced (a b : Tags) : (a + b).forced = a.forced + b.forced := rfl
@[simp] theorem add_unforced (a b : Tags) : (a + b).unforced = a.unforced + b.unforced := rfl
@[simp] theorem add_walkMiss (a b : Tags) : (a + b).walkMiss = a.walkMiss + b.walkMiss := rfl
@[simp] theorem add_reserveMiss (a b : Tags) :
    (a + b).reserveMiss = a.reserveMiss + b.reserveMiss := rfl
@[simp] theorem add_movBreach (a b : Tags) : (a + b).movBreach = a.movBreach + b.movBreach := rfl
@[simp] theorem add_viol (a b : Tags) : (a + b).viol = a.viol + b.viol := rfl
@[simp] theorem add_relabels (a b : Tags) : (a + b).relabels = a.relabels + b.relabels := rfl
@[simp] theorem add_claimFresh (a b : Tags) : (a + b).claimFresh = a.claimFresh + b.claimFresh := by
  simp only [claimFresh, add_forced, add_unforced]; ring
@[simp] theorem zero_forced : zero.forced = 0 := rfl
@[simp] theorem zero_unforced : zero.unforced = 0 := rfl
@[simp] theorem zero_walkMiss : zero.walkMiss = 0 := rfl
@[simp] theorem zero_reserveMiss : zero.reserveMiss = 0 := rfl
@[simp] theorem zero_movBreach : zero.movBreach = 0 := rfl
@[simp] theorem zero_viol : zero.viol = 0 := rfl
@[simp] theorem zero_relabels : zero.relabels = 0 := rfl
@[simp] theorem zero_claimFresh : zero.claimFresh = 0 := rfl

end Tags

/-- The counters one event adds, as a function of the state the kernel saw. -/
def tags (r : Nat) (s : KState cfg) : KEvent cfg → Tags
  | .claimTainted _ => Tags.zero
  | .claimReserve _ => Tags.zero
  | .claimForced i => ⟨1, 0, 0, if s.free i < r then 1 else 0, 0, 0, 0⟩
  | .claimUnforced _ => ⟨0, 1, 1, 0, 0, 0, 0⟩
  | .walkTainted _ => ⟨0, 0, 1, 0, 0, 0, 0⟩
  | .movTake i =>
      ⟨0, 0, 0, 0, if 0 < s.nm i ∧ s.free i = r then 1 else 0,
       if 0 < s.nm i ∧ s.free i ≤ r then 1 else 0, 0⟩
  | .relabel i => ⟨0, 0, 0, 0, 0, if 1 < s.nm i ∧ s.free i < r then 1 else 0, 1⟩
  | .freeMov _ => Tags.zero
  | .stutter => Tags.zero

/-- One kernel event under movable-side rules `R` and reserve `r`.  The index is exact
(`steer_free`, `index_check ok`), so a fresh claim is *forced* exactly when no tainted region
has a whole free block; the walk after the index may miss and fall back to the list head,
which is where `claimUnforced` and `walkTainted` come from. -/
inductive KStep (R : KRules cfg) (r : Nat) : KState cfg → KEvent cfg → KState cfg → Prop
  | claimTainted (s : KState cfg) (i : Fin cfg.nrSpb) :
      0 < s.nm i → r < s.free i → KStep R r s (.claimTainted i) (s.claim i)
  | claimReserve (s : KState cfg) (i : Fin cfg.nrSpb) :
      0 < s.nm i → 0 < s.free i → s.free i ≤ r → KStep R r s (.claimReserve i) (s.claim i)
  | walkTainted (s : KState cfg) (i : Fin cfg.nrSpb) :
      0 < s.nm i → 0 < s.free i → KStep R r s (.walkTainted i) (s.claim i)
  | claimForced (s : KState cfg) (i : Fin cfg.nrSpb) :
      s.nm i = 0 → 0 < s.free i → (∀ j, 0 < s.nm j → s.free j = 0) → R.openFresh s i →
      KStep R r s (.claimForced i) (s.claim i)
  | claimUnforced (s : KState cfg) (i : Fin cfg.nrSpb) :
      s.nm i = 0 → 0 < s.free i → (∃ j, 0 < s.nm j ∧ 0 < s.free j) →
      KStep R r s (.claimUnforced i) (s.claim i)
  | movTake (s : KState cfg) (i : Fin cfg.nrSpb) :
      0 < s.free i → R.take s i → KStep R r s (.movTake i) (s.take i)
  | relabel (s : KState cfg) (i : Fin cfg.nrSpb) :
      0 < s.nm i → R.relabel s i → KStep R r s (.relabel i) (s.relabel i)
  | freeMov (s : KState cfg) (i : Fin cfg.nrSpb) :
      0 < s.mv i → KStep R r s (.freeMov i) (s.freeMov i)
  | stutter (s : KState cfg) : KStep R r s .stutter s

/-- Kernel traces with their accumulated counters. -/
inductive KTrace (R : KRules cfg) (r : Nat) : KState cfg → KState cfg → Tags → Prop
  | refl (s : KState cfg) : KTrace R r s s Tags.zero
  | tail {s s' s'' : KState cfg} {t : Tags} {e : KEvent cfg} :
      KTrace R r s s' t → KStep R r s' e s'' → KTrace R r s s'' (t + tags r s' e)

/-! ## Simulation: one kernel event is one or two steps of `GStep` -/

/-- The policy that picks `i` wherever `i` is an admissible answer under `obs`, and refuses
elsewhere.  It is admissible by construction; `pickIf_eq` is the only fact used about it. -/
def pickIf (obs : MOracle cfg) (i : Fin cfg.nrSpb) : MPolicy cfg := fun t =>
  if (obsTaintedHasSpace obs t → 0 < t.live i ∧ obs t i = true) ∧
     (¬ obsTaintedHasSpace obs t → t.live i = 0) then some i else none

theorem pickIf_admissible (obs : MOracle cfg) (i : Fin cfg.nrSpb) :
    MSampledAdmissible obs (pickIf obs i) := by
  intro t j hj
  unfold pickIf at hj
  by_cases h : (obsTaintedHasSpace obs t → 0 < t.live i ∧ obs t i = true) ∧
      (¬ obsTaintedHasSpace obs t → t.live i = 0)
  · simp only [eq_true h, ite_true, Option.some.injEq] at hj
    subst hj; exact h
  · simp only [eq_false h, ite_false, reduceCtorEq] at hj

theorem pickIf_eq {obs : MOracle cfg} {i : Fin cfg.nrSpb} {t : MState cfg}
    (h : (obsTaintedHasSpace obs t → 0 < t.live i ∧ obs t i = true) ∧
      (¬ obsTaintedHasSpace obs t → t.live i = 0)) : pickIf obs i t = some i := by
  unfold pickIf; simp only [eq_true h, ite_true]

/-- The oracle of a walk miss: it shows nothing (sound, not complete). -/
def blind (cfg : Config) : MOracle cfg := fun _ _ => false

theorem blind_not_obs (t : MState cfg) : ¬ obsTaintedHasSpace (blind cfg) t := by
  rintro ⟨j, -, h⟩; simp [blind] at h

theorem ginv_mono {r b m β m' β' : Nat} {t : MState cfg} (hm : m ≤ m') (hβ : β ≤ β')
    (h : GInv r b m β t) : GInv r b m' β' t := by
  obtain ⟨hb, hc, hi⟩ := h
  exact ⟨hb, le_trans hc hβ, count_mono le_rfl (by omega) le_rfl hi⟩

theorem toM_claim (s : KState cfg) (i : Fin cfg.nrSpb) :
    (s.claim i).toM = ⟨Function.update s.nm i (s.nm i + 1), s.mv, max s.peak (s.total + 1)⟩ := rfl

theorem free_pos_iff (s : KState cfg) (i : Fin cfg.nrSpb) :
    0 < s.free i ↔ s.nm i + s.mv i < cfg.K := by
  unfold KState.free; omega

/-- **One kernel event keeps the composed invariant**, charging the counters as stated in the
header: misses = unforced fresh claims, breaches ≤ `fresh_reserve_miss` + `viol` + unforced
fresh claims. -/
theorem kstep_ginv {R : KRules cfg} {r b m β : Nat} {s s' : KState cfg} {e : KEvent cfg}
    (hi : GInv r b m β s.toM) (h : KStep R r s e s') :
    GInv r b (m + (tags r s e).unforced)
      (β + (tags r s e).reserveMiss + (tags r s e).viol + (tags r s e).unforced) s'.toM := by
  have hK := hi.1.le_K
  cases h with
  | claimTainted i hpos hfree =>
    have hlt : s.nm i + s.mv i < cfg.K := by unfold KState.free at hfree; omega
    have hobs : obsTaintedHasSpace (indexOracleM cfg) s.toM :=
      ⟨i, hpos, by simp [indexOracleM, KState.toM, hlt]⟩
    have hpi : pickIf (indexOracleM cfg) i s.toM = some i :=
      pickIf_eq ⟨fun _ => ⟨hpos, by simp [indexOracleM, KState.toM, hlt]⟩, fun h => absurd hobs h⟩
    have hstep := GStep.alloc (F := freeAlways) (R := Rules.none) (obs := indexOracleM cfg)
      (π := pickIf (indexOracleM cfg) i) (r := r) s.toM i hpi hlt (fun _ => trivial)
    have := ginv_step (pickIf_admissible _ _) hi hstep
    rw [missCost_exact indexOracleM_exact] at this
    have hob : openBreach r s.toM i = 0 := by
      have e1 : openBreach r s.toM i =
          if s.nm i = 0 ∧ cfg.K < s.mv i + r then 1 else 0 := rfl
      have hn : ¬ (s.nm i = 0 ∧ cfg.K < s.mv i + r) := fun h => by omega
      simp only [e1, hn, ite_false]
    rw [hob] at this
    simp only [tags, Tags.zero_unforced, Tags.zero_reserveMiss, Tags.zero_viol]
    exact ginv_mono le_rfl (by omega) this
  | claimReserve i hpos hfree _ =>
    have hlt : s.nm i + s.mv i < cfg.K := (free_pos_iff s i).1 hfree
    have hobs : obsTaintedHasSpace (indexOracleM cfg) s.toM :=
      ⟨i, hpos, by simp [indexOracleM, KState.toM, hlt]⟩
    have hpi : pickIf (indexOracleM cfg) i s.toM = some i :=
      pickIf_eq ⟨fun _ => ⟨hpos, by simp [indexOracleM, KState.toM, hlt]⟩, fun h => absurd hobs h⟩
    have hstep := GStep.alloc (F := freeAlways) (R := Rules.none) (obs := indexOracleM cfg)
      (π := pickIf (indexOracleM cfg) i) (r := r) s.toM i hpi hlt (fun _ => trivial)
    have := ginv_step (pickIf_admissible _ _) hi hstep
    rw [missCost_exact indexOracleM_exact] at this
    have hob : openBreach r s.toM i = 0 := by
      have e1 : openBreach r s.toM i =
          if s.nm i = 0 ∧ cfg.K < s.mv i + r then 1 else 0 := rfl
      have hn : ¬ (s.nm i = 0 ∧ cfg.K < s.mv i + r) := fun h => by omega
      simp only [e1, hn, ite_false]
    rw [hob] at this
    simp only [tags, Tags.zero_unforced, Tags.zero_reserveMiss, Tags.zero_viol]
    exact ginv_mono le_rfl (by omega) this
  | walkTainted i hpos hfree =>
    have hlt : s.nm i + s.mv i < cfg.K := (free_pos_iff s i).1 hfree
    have hobs : obsTaintedHasSpace (indexOracleM cfg) s.toM :=
      ⟨i, hpos, by simp [indexOracleM, KState.toM, hlt]⟩
    have hpi : pickIf (indexOracleM cfg) i s.toM = some i :=
      pickIf_eq ⟨fun _ => ⟨hpos, by simp [indexOracleM, KState.toM, hlt]⟩, fun h => absurd hobs h⟩
    have hstep := GStep.alloc (F := freeAlways) (R := Rules.none) (obs := indexOracleM cfg)
      (π := pickIf (indexOracleM cfg) i) (r := r) s.toM i hpi hlt (fun _ => trivial)
    have := ginv_step (pickIf_admissible _ _) hi hstep
    rw [missCost_exact indexOracleM_exact] at this
    have hob : openBreach r s.toM i = 0 := by
      have e1 : openBreach r s.toM i =
          if s.nm i = 0 ∧ cfg.K < s.mv i + r then 1 else 0 := rfl
      have hn : ¬ (s.nm i = 0 ∧ cfg.K < s.mv i + r) := fun h => by omega
      simp only [e1, hn, ite_false]
    rw [hob] at this
    simp only [tags]
    exact ginv_mono le_rfl (by omega) this
  | claimForced i hz hfree hfull _ =>
    have hlt : s.nm i + s.mv i < cfg.K := (free_pos_iff s i).1 hfree
    have hnobs : ¬ obsTaintedHasSpace (indexOracleM cfg) s.toM := by
      rintro ⟨j, hj, ho⟩
      change 0 < s.nm j at hj
      have := hfull j hj
      have hf : s.free j = cfg.K - (s.nm j + s.mv j) := rfl
      have ho' : s.nm j + s.mv j < cfg.K := by
        have := ho; simp only [indexOracleM, decide_eq_true_eq] at this; exact this
      omega
    have hpi : pickIf (indexOracleM cfg) i s.toM = some i :=
      pickIf_eq ⟨fun h => absurd h hnobs, fun _ => hz⟩
    have hstep := GStep.alloc (F := freeAlways) (R := Rules.none) (obs := indexOracleM cfg)
      (π := pickIf (indexOracleM cfg) i) (r := r) s.toM i hpi hlt (fun _ => trivial)
    have := ginv_step (pickIf_admissible _ _) hi hstep
    rw [missCost_exact indexOracleM_exact] at this
    have hob : openBreach r s.toM i = (tags r s (.claimForced i)).reserveMiss := by
      have hf : s.free i = cfg.K - (s.nm i + s.mv i) := rfl
      have e1 : openBreach r s.toM i =
          if s.nm i = 0 ∧ cfg.K < s.mv i + r then 1 else 0 := rfl
      have e2 : (tags r s (.claimForced i)).reserveMiss = if s.free i < r then 1 else 0 := rfl
      rw [e1, e2]
      by_cases hb : cfg.K < s.mv i + r
      · have h1 : s.free i < r := by omega
        simp only [hz, hb, h1, and_self, ite_true]
      · have h1 : ¬ s.free i < r := by omega
        simp only [hb, h1, and_false, ite_false]
    rw [hob] at this
    simp only [tags] at this ⊢
    exact ginv_mono le_rfl (by omega) this
  | claimUnforced i hz hfree _ =>
    have hlt : s.nm i + s.mv i < cfg.K := (free_pos_iff s i).1 hfree
    have hpi : pickIf (blind cfg) i s.toM = some i :=
      pickIf_eq ⟨fun h => absurd h (blind_not_obs _), fun _ => hz⟩
    have hstep := GStep.alloc (F := freeAlways) (R := Rules.none) (obs := blind cfg)
      (π := pickIf (blind cfg) i) (r := r) s.toM i hpi hlt (fun _ => trivial)
    have := ginv_step (pickIf_admissible _ _) hi hstep
    have hmc : missCost (blind cfg) s.toM ≤ 1 := by unfold missCost; split_ifs <;> omega
    have hob : openBreach r s.toM i ≤ 1 := by unfold openBreach; split_ifs <;> omega
    simp only [tags]
    exact ginv_mono (by omega) (by omega) this
  | movTake i hfree _ =>
    have hlt : s.nm i + s.mv i < cfg.K := (free_pos_iff s i).1 hfree
    have hstep := GStep.allocMov (F := freeAlways) (R := Rules.none) (obs := indexOracleM cfg)
      (π := pickIf (indexOracleM cfg) i) (r := r) s.toM i trivial hlt
    have := ginv_step (pickIf_admissible _ _) hi hstep
    have hmb : movBreach r s.toM i ≤ (tags r s (.movTake i)).viol := by
      have hf : s.free i = cfg.K - (s.nm i + s.mv i) := rfl
      have e1 : movBreach r s.toM i =
          if 0 < s.nm i ∧ s.mv i + r ≤ cfg.K ∧ cfg.K < s.mv i + 1 + r then 1 else 0 := rfl
      have e2 : (tags r s (.movTake i)).viol = if 0 < s.nm i ∧ s.free i ≤ r then 1 else 0 := rfl
      rw [e1, e2]
      by_cases hc : 0 < s.nm i ∧ s.free i ≤ r
      · simp only [eq_true hc, ite_true]; split_ifs <;> omega
      · have hn : ¬ (0 < s.nm i ∧ s.mv i + r ≤ cfg.K ∧ cfg.K < s.mv i + 1 + r) :=
          fun h => hc ⟨h.1, by omega⟩
        simp only [hc, hn, ite_false, le_refl]
    simp only [tags] at hmb ⊢
    exact ginv_mono le_rfl (by omega) this
  | relabel i hpos _ =>
    -- freeNM, then allocMov into the same region
    have hstep1 := GStep.freeNM (F := freeAlways) (R := Rules.none) (obs := indexOracleM cfg)
      (π := pickIf (indexOracleM cfg) i) (r := r) s.toM i hpos trivial
    have h1 := ginv_step (pickIf_admissible _ _) hi hstep1
    have hKi : s.nm i + s.mv i ≤ cfg.K := hK i
    have hlt : (Function.update s.nm i (s.nm i - 1)) i + s.mv i < cfg.K := by
      rw [Function.update_self]; omega
    have hstep2 := GStep.allocMov (F := freeAlways) (R := Rules.none) (obs := indexOracleM cfg)
      (π := pickIf (indexOracleM cfg) i) (r := r)
      (⟨Function.update s.nm i (s.nm i - 1), s.mv, s.peak⟩ : MState cfg) i trivial hlt
    have h2 := ginv_step (pickIf_admissible _ _) h1 hstep2
    have hmb : movBreach r (⟨Function.update s.nm i (s.nm i - 1), s.mv, s.peak⟩ : MState cfg) i
        ≤ (tags r s (.relabel i)).viol := by
      have hf : s.free i = cfg.K - (s.nm i + s.mv i) := rfl
      have e1 : movBreach r (⟨Function.update s.nm i (s.nm i - 1), s.mv, s.peak⟩ : MState cfg) i =
          if 0 < Function.update s.nm i (s.nm i - 1) i ∧ s.mv i + r ≤ cfg.K ∧
            cfg.K < s.mv i + 1 + r then 1 else 0 := rfl
      rw [Function.update_self] at e1
      have e2 : (tags r s (.relabel i)).viol = if 1 < s.nm i ∧ s.free i < r then 1 else 0 := rfl
      rw [e1, e2]
      by_cases hc : 1 < s.nm i ∧ s.free i < r
      · simp only [eq_true hc, ite_true]; split_ifs <;> omega
      · have hn : ¬ (0 < s.nm i - 1 ∧ s.mv i + r ≤ cfg.K ∧ cfg.K < s.mv i + 1 + r) :=
          fun h => hc ⟨by omega, by omega⟩
        simp only [hc, hn, ite_false, le_refl]
    have heq : (s.relabel i).toM = ⟨Function.update s.nm i (s.nm i - 1),
        Function.update s.mv i (s.mv i + 1), s.peak⟩ := rfl
    rw [heq]
    simp only [tags] at hmb ⊢
    exact ginv_mono (by omega) (by omega) h2
  | freeMov i hpos =>
    have hstep := GStep.freeMov (F := freeAlways) (R := Rules.none) (obs := indexOracleM cfg)
      (π := pickIf (indexOracleM cfg) i) (r := r) s.toM i hpos
    have := ginv_step (pickIf_admissible _ _) hi hstep
    simp only [tags, Tags.zero_unforced, Tags.zero_reserveMiss, Tags.zero_viol]
    exact ginv_mono le_rfl (by omega) this
  | stutter =>
    simp only [tags, Tags.zero_unforced, Tags.zero_reserveMiss, Tags.zero_viol]
    exact ginv_mono le_rfl (by omega) hi

theorem ktrace_ginv {R : KRules cfg} {r b : Nat} {s₀ s : KState cfg} {t : Tags}
    (h0 : GInv r b 0 0 s₀.toM) (ht : KTrace R r s₀ s t) :
    GInv r b t.unforced (t.reserveMiss + t.viol + t.unforced) s.toM := by
  induction ht with
  | refl => simpa using h0
  | tail _ hstep ih =>
    have := kstep_ginv ih hstep
    simp only [Tags.add_unforced, Tags.add_reserveMiss, Tags.add_viol]
    exact ginv_mono le_rfl (by omega) this

/-- **The bound on the kernel's counters.**  From a bounded start whose tainted regions are
within their reserve (boot taint included):

> tainted ≤ boot + ⌈peak/r⌉ + 2·(claim_fresh − claim_fresh_forced) + fresh_reserve_miss + viol

`viol` is not a kernel counter: it is the number of movable landings that leave a tainted
region below `r` free blocks, the event rule (i) of `findings/10` §3b forbids. -/
theorem ktrace_bound {R : KRules cfg} {r : Nat} (hr : 0 < r) {s₀ s : KState cfg} {t : Tags}
    (h0 : s₀.Bounded) (hres : s₀.InReserve r) (ht : KTrace R r s₀ s t) :
    s.nrTainted ≤ s₀.nrTainted + (s.peak + r - 1) / r + 2 * t.unforced
      + t.reserveMiss + t.viol := by
  have hb0 : breached r s₀.toM = ∅ := by
    ext j
    simp only [breached, Finset.mem_filter, Finset.mem_univ, true_and, Finset.notMem_empty,
      iff_false, not_and, not_lt]
    intro hj; exact hres j hj
  have hinv0 : GInv r s₀.nrTainted 0 0 s₀.toM :=
    ⟨h0, by rw [hb0]; simp, Or.inl (by simp [KState.nrTainted])⟩
  obtain ⟨_, _, hinv⟩ := ktrace_ginv hinv0 ht
  have := le_add_ceil hr hinv
  have hp : s.toM.peak = s.peak := rfl
  rw [hp] at this
  simp only [KState.nrTainted] at this ⊢
  omega

/-! ## The strict kernel enforces the rule; the counters only report it -/

theorem strict_tags {r : Nat} {s s' : KState cfg} {e : KEvent cfg}
    (h : KStep (KRules.strict r) r s e s') :
    (tags r s e).viol = 0 ∧ (tags r s e).reserveMiss = 0 := by
  cases h with
  | claimForced i _ _ _ hopen =>
    have hopen' : r ≤ s.free i := hopen
    simp only [tags]; constructor
    · trivial
    · split_ifs with h <;> omega
  | movTake i _ hrule =>
    have hrule' : s.nm i = 0 ∨ r + 1 ≤ s.free i := hrule
    simp only [tags]; constructor
    · split_ifs with h
      · rcases hrule' with h' | h' <;> omega
      · trivial
    · trivial
  | relabel i _ hrule =>
    have hrule' : s.nm i ≤ 1 ∨ r ≤ s.free i := hrule
    simp only [tags]; constructor
    · split_ifs with h
      · rcases hrule' with h' | h' <;> omega
      · trivial
    · trivial
  | _ => exact ⟨rfl, rfl⟩

theorem ktrace_strict_tags {r : Nat} {s₀ s : KState cfg} {t : Tags}
    (ht : KTrace (KRules.strict r) r s₀ s t) : t.viol = 0 ∧ t.reserveMiss = 0 := by
  induction ht with
  | refl => exact ⟨rfl, rfl⟩
  | tail _ hstep ih =>
    obtain ⟨h1, h2⟩ := strict_tags hstep
    simp only [Tags.add_viol, Tags.add_reserveMiss]; omega

/-- **Strict kernel** (patches 9 + 12): tainted ≤ boot + ⌈peak/r⌉ + 2·unforced fresh claims,
with no counter reading assumed. -/
theorem ktrace_strict {r : Nat} (hr : 0 < r) {s₀ s : KState cfg} {t : Tags}
    (h0 : s₀.Bounded) (hres : s₀.InReserve r) (ht : KTrace (KRules.strict r) r s₀ s t) :
    s.nrTainted ≤ s₀.nrTainted + (s.peak + r - 1) / r + 2 * t.unforced := by
  have := ktrace_bound hr h0 hres ht
  obtain ⟨h1, h2⟩ := ktrace_strict_tags ht
  omega

/-- **The instantiation of `findings/15` §3**: strict kernel and `claim_fresh = claim_fresh_forced`
(the walk never missed into a clean region) give tainted ≤ boot + ⌈peak/r⌉. -/
theorem ktrace_strict_exact {r : Nat} (hr : 0 < r) {s₀ s : KState cfg} {t : Tags}
    (h0 : s₀.Bounded) (hres : s₀.InReserve r) (ht : KTrace (KRules.strict r) r s₀ s t)
    (hu : t.unforced = 0) :
    s.nrTainted ≤ s₀.nrTainted + (s.peak + r - 1) / r := by
  have := ktrace_strict hr h0 hres ht; omega

/-! ## What the counters are to each other -/

theorem unforced_le_walkMiss {r : Nat} (s : KState cfg) (e : KEvent cfg) :
    (tags r s e).unforced ≤ (tags r s e).walkMiss := by
  cases e <;> simp [tags]

theorem unforced_le_walkMiss_step {R : KRules cfg} {r : Nat} {s s' : KState cfg} {e : KEvent cfg}
    (_ : KStep R r s e s') : (tags r s e).unforced ≤ (tags r s e).walkMiss :=
  unforced_le_walkMiss s e

/-- Misses ≤ `walk_miss`. -/
theorem ktrace_unforced_le_walkMiss {R : KRules cfg} {r : Nat} {s₀ s : KState cfg} {t : Tags}
    (ht : KTrace R r s₀ s t) : t.unforced ≤ t.walkMiss := by
  induction ht with
  | refl => exact le_rfl
  | tail _ hstep ih =>
    have := unforced_le_walkMiss_step hstep
    simp only [Tags.add_unforced, Tags.add_walkMiss]; omega

theorem movBreach_le_viol {r : Nat} (s : KState cfg) (e : KEvent cfg) :
    (tags r s e).movBreach ≤ (tags r s e).viol := by
  cases e with
  | movTake i =>
    simp only [tags]
    by_cases hc : 0 < s.nm i ∧ s.free i ≤ r
    · simp only [hc, and_self, ite_true]; split_ifs <;> omega
    · have : ¬ (0 < s.nm i ∧ s.free i = r) := fun h => hc ⟨h.1, le_of_eq h.2⟩
      simp only [hc, this, ite_false, le_refl]
  | _ => simp [tags]

theorem movBreach_le_viol_step {R : KRules cfg} {r : Nat} {s s' : KState cfg} {e : KEvent cfg}
    (_ : KStep R r s e s') : (tags r s e).movBreach ≤ (tags r s e).viol :=
  movBreach_le_viol s e

/-- **Every kernel crossing is a violation**: `mov_breach ≤ viol`. -/
theorem ktrace_movBreach_le_viol {R : KRules cfg} {r : Nat} {s₀ s : KState cfg} {t : Tags}
    (ht : KTrace R r s₀ s t) : t.movBreach ≤ t.viol := by
  induction ht with
  | refl => exact le_rfl
  | tail _ hstep ih =>
    have := movBreach_le_viol_step hstep
    simp only [Tags.add_movBreach, Tags.add_viol]; omega

/-! ## B5: the start state's content is inside `peak`; B6: fresh claims and the tainted count -/

theorem kstep_peak_mono {R : KRules cfg} {r : Nat} {s s' : KState cfg} {e : KEvent cfg}
    (h : KStep R r s e s') : s.peak ≤ s'.peak := by
  cases h <;> simp [KState.claim, KState.take, KState.relabel, KState.freeMov]

theorem ktrace_peak_mono {R : KRules cfg} {r : Nat} {s₀ s : KState cfg} {t : Tags}
    (ht : KTrace R r s₀ s t) : s₀.peak ≤ s.peak := by
  induction ht with
  | refl => exact le_rfl
  | tail _ hstep ih => exact le_trans ih (kstep_peak_mono hstep)

/-- **B5.** The `peak` of the bound is the peak of the non-movable total *including the start
state's content* (boot: 232 MB on the guest), never the demand since the start. -/
theorem ktrace_start_le_peak {R : KRules cfg} {r : Nat} {s₀ s : KState cfg} {t : Tags}
    (h0 : s₀.Bounded) (ht : KTrace R r s₀ s t) : s₀.total ≤ s.peak :=
  le_trans h0.total_le_peak (ktrace_peak_mono ht)

theorem nrTainted_claim (s : KState cfg) (i : Fin cfg.nrSpb) :
    (s.claim i).nrTainted = s.nrTainted + (if s.nm i = 0 then 1 else 0) :=
  nrTainted_alloc s.toM i _ _

theorem nrTainted_relabel_le (s : KState cfg) (i : Fin cfg.nrSpb) :
    (s.relabel i).nrTainted ≤ s.nrTainted ∧ s.nrTainted ≤ (s.relabel i).nrTainted + 1 := by
  simp only [KState.nrTainted, KState.toM, KState.relabel, MState.nrTainted, MState.proj,
    State.nrTainted]
  have hsub : State.tainted (cfg := cfg) ⟨Function.update s.nm i (s.nm i - 1), s.peak⟩
      ⊆ State.tainted (cfg := cfg) ⟨s.nm, s.peak⟩ := by
    intro j hj
    simp only [State.tainted, Finset.mem_filter, Finset.mem_univ, true_and] at hj ⊢
    by_cases hji : j = i
    · subst hji; simp only [Function.update_self] at hj; omega
    · simpa [Function.update_of_ne hji] using hj
  have hsup : State.tainted (cfg := cfg) ⟨s.nm, s.peak⟩
      ⊆ insert i (State.tainted (cfg := cfg) ⟨Function.update s.nm i (s.nm i - 1), s.peak⟩) := by
    intro j hj
    simp only [State.tainted, Finset.mem_filter, Finset.mem_univ, true_and,
      Finset.mem_insert] at hj ⊢
    by_cases hji : j = i
    · exact Or.inl hji
    · right; simpa [Function.update_of_ne hji] using hj
  exact ⟨Finset.card_le_card hsub,
    le_trans (Finset.card_le_card hsup) (Finset.card_insert_le _ _)⟩

/-- One event changes the tainted count by at most its fresh-claim tag upwards and by at most
its relabel tag downwards. -/
theorem kstep_nrTainted {R : KRules cfg} {r : Nat} {s s' : KState cfg} {e : KEvent cfg}
    (h : KStep R r s e s') :
    s'.nrTainted ≤ s.nrTainted + (tags r s e).claimFresh ∧
    s.nrTainted + (tags r s e).claimFresh ≤ s'.nrTainted + (tags r s e).relabels := by
  cases h with
  | claimTainted i hpos _ =>
    have hn : ¬ s.nm i = 0 := by omega
    simp [nrTainted_claim, hn, tags, Tags.claimFresh]
  | claimReserve i hpos _ _ =>
    have hn : ¬ s.nm i = 0 := by omega
    simp [nrTainted_claim, hn, tags, Tags.claimFresh]
  | walkTainted i hpos _ =>
    have hn : ¬ s.nm i = 0 := by omega
    simp [nrTainted_claim, hn, tags, Tags.claimFresh]
  | claimForced i hz _ _ _ =>
    simp [nrTainted_claim, hz, tags, Tags.claimFresh]
  | claimUnforced i hz _ _ =>
    simp [nrTainted_claim, hz, tags, Tags.claimFresh]
  | movTake i _ _ => simp [tags, Tags.claimFresh, KState.nrTainted, KState.toM, KState.take,
      MState.nrTainted, MState.proj]
  | relabel i _ _ =>
    have := nrTainted_relabel_le s i
    simp only [tags, Tags.claimFresh]; omega
  | freeMov i _ => simp [tags, Tags.claimFresh, KState.nrTainted, KState.toM, KState.freeMov,
      MState.nrTainted, MState.proj]
  | stutter => simp [tags, Tags.claimFresh]

/-- **B6, the inequality that holds under any lifetime**: tainted ≤ boot + `claim_fresh`. -/
theorem ktrace_nrTainted_le {R : KRules cfg} {r : Nat} {s₀ s : KState cfg} {t : Tags}
    (ht : KTrace R r s₀ s t) : s.nrTainted ≤ s₀.nrTainted + t.claimFresh := by
  induction ht with
  | refl => simp
  | tail _ hstep ih =>
    have := (kstep_nrTainted hstep).1
    simp only [Tags.add_claimFresh]; omega

/-- … and the other side: boot + `claim_fresh` ≤ tainted + relabels, so `claim_fresh`
over-counts the tainted regions by at most the regions handed back by relabelling, and the
equality `tainted = boot + claim_fresh` (`Combined.gtrace_nrTainted_eq`) is the case of no
relabel. -/
theorem ktrace_nrTainted_ge {R : KRules cfg} {r : Nat} {s₀ s : KState cfg} {t : Tags}
    (ht : KTrace R r s₀ s t) : s₀.nrTainted + t.claimFresh ≤ s.nrTainted + t.relabels := by
  induction ht with
  | refl => simp
  | tail _ hstep ih =>
    have := (kstep_nrTainted hstep).2
    simp only [Tags.add_claimFresh, Tags.add_relabels]; omega

/-! ## Counter-models -/

/-- Two regions of three blocks, as in `Combined.escape_bound_fails`. -/
abbrev kcfg : Config := cfg3

def k0 : KState kcfg := ⟨fun _ => 0, fun _ => 0, 0⟩

/-- The trace of `movBreach_not_proxy`, built from `k0`: a movable block into region 0 while
it is clean; the forced open of region 0 at exactly `r` free blocks (`fresh_reserve_ok`); three
movable blocks fill clean region 1; the escape clause lets a movable take region 0's last free
block — the region is tainted and goes from 1 to 0 free blocks, so the kernel counts no
crossing, but `mov` crosses `K − r` and the model counts a breach; two movable frees in region
1; the next non-movable request finds region 0 full and opens region 1 at `r` free blocks. -/
def k1 : KState kcfg := k0.take 0
def k2 : KState kcfg := k1.claim 0
def k3 : KState kcfg := ((k2.take 1).take 1).take 1
def k4 : KState kcfg := k3.take 0
def k5 : KState kcfg := (k4.freeMov 1).freeMov 1
def k6 : KState kcfg := k5.claim 1

theorem ktrace_k6 :
    KTrace (KRules.escape 2) 2 k0 k6
      (((((((((Tags.zero + tags 2 k0 (.movTake 0)) + tags 2 k1 (.claimForced 0))
        + tags 2 k2 (.movTake 1)) + tags 2 (k2.take 1) (.movTake 1))
        + tags 2 ((k2.take 1).take 1) (.movTake 1)) + tags 2 k3 (.movTake 0))
        + tags 2 k4 (.freeMov 1)) + tags 2 (k4.freeMov 1) (.freeMov 1))
        + tags 2 k5 (.claimForced 1)) :=
  KTrace.tail (KTrace.tail (KTrace.tail (KTrace.tail (KTrace.tail (KTrace.tail (KTrace.tail
    (KTrace.tail (KTrace.tail (KTrace.refl _)
    (KStep.movTake _ 0 (by decide) (by decide)))
    (KStep.claimForced _ 0 (by decide) (by decide) (by decide) (by decide)))
    (KStep.movTake _ 1 (by decide) (by decide)))
    (KStep.movTake _ 1 (by decide) (by decide)))
    (KStep.movTake _ 1 (by decide) (by decide)))
    (KStep.movTake _ 0 (by decide) (by decide)))
    (KStep.freeMov _ 1 (by decide)))
    (KStep.freeMov _ 1 (by decide)))
    (KStep.claimForced _ 1 (by decide) (by decide) (by decide) (by decide))

/-- **B3: `mov_breach` is not an upper proxy of the model's breaches.**  Under the escape rule
with `r = 2` on two regions of `K = 3`, a kernel trace with `mov_breach = 0`,
`fresh_reserve_miss = 0`, `walk_miss = 0` (so `claim_fresh = claim_fresh_forced`) ends with two
tainted regions at non-movable peak 2: one more than boot + ⌈peak/r⌉ = 1.  The one event that
pays for it is a rule-(i) violation the kernel does not count (`viol = 1`), and
`ktrace_bound` is met with equality. -/
theorem movBreach_not_proxy :
    ∃ (s : KState kcfg) (t : Tags),
      KTrace (KRules.escape 2) 2 k0 s t ∧
      t.movBreach = 0 ∧ t.reserveMiss = 0 ∧ t.walkMiss = 0 ∧ t.unforced = 0 ∧
      s.peak = 2 ∧ (s.peak + 2 - 1) / 2 < s.nrTainted ∧
      t.viol = 1 ∧ s.nrTainted = (s.peak + 2 - 1) / 2 + t.viol :=
  ⟨k6, _, ktrace_k6, by decide, by decide, by decide, by decide, by decide, by decide,
    by decide, by decide⟩

/-- **B6: one relabel breaks the equality** tainted = boot + `claim_fresh`: a forced open
followed by a movable claim of the (wholly free) block leaves no tainted region and
`claim_fresh = 1`. -/
theorem relabel_breaks_equality :
    ∃ (s : KState kcfg) (t : Tags),
      KTrace KRules.none 2 k0 s t ∧ t.claimFresh = 1 ∧ s.nrTainted = 0 := by
  refine ⟨(k0.claim 0).relabel 0, _,
    KTrace.tail (KTrace.tail (KTrace.refl _)
      (KStep.claimForced _ 0 (by decide) (by decide) (by decide) trivial))
      (KStep.relabel _ 0 (by decide) trivial), by decide, by decide⟩

end Refinement
end MMSpecs
