/-
# Spec 1, trace level — well-formedness and the pcp lists are invariants of `Linux.Step`

`LinuxHygiene.hygiene_invariant` is one-step preservation of `Zone.Hygiene` *from a
well-formed source state*; `Basic.WF` says nothing about the per-cpu lists, so until now
nothing lifted it to reachable states (findings/review 2026-11-03, pass B item 9).  This
file closes that:

* `PcpOK z` — the **pcp consistency invariant**: every pcp entry `(p, o, lmt)` covers
  allocated (`used`) frames, is aligned to its order, lies inside the zone, and the entries
  are pairwise disjoint.  It is what `Step.pcpAlloc` needs (it hands the entry out without
  looking at the frames) and what `Step.pcpDrain` needs (it frees the entry's frames while
  the other entries keep theirs).
* `step_wf_pcp`: `WF z → PcpOK z → Step fl z e z' → WF z' ∧ PcpOK z'`, by induction on
  the step.  The two non-trivial pieces are the split of a free buddy
  (`expand_allocate_wf`) and the merge loop of `__free_one_page` (`freeOne_wf`, strong
  induction on the order with the invariant `Covered`: every free buddy is disjoint from
  the range being freed or lies inside it).
* `reachable_wf_hygiene`: from any state with `WF`, `PcpOK` and `Hygiene`, every state
  reachable by `Steps fl` has all three.  **Freelist hygiene is an invariant of the v7.3 step
  relation at trace level**, with the start-state obligation stated once.

What the model needed for this (and the kernel has): `Linux.Step`'s `freeDirect`, `pcpPut`
and `migrate` now carry `NotOnPcp` — the freed range is on no pcp list.  Without it the model
admitted a double free of pcp-held frames, after which `pcpAlloc` of the stale entry
turned a free buddy's tails into `used` frames and broke `WF`; the kernel cannot free a page
that sits on a pcp list, so the guard removes behaviour the kernel does not have.
-/
import MMSpecs.LinuxHygiene

namespace MMSpecs
namespace Linux

open Zone

variable {g : Geometry}

/-! ## The pcp consistency invariant -/

/-- Two pcp entries cover disjoint frame ranges. -/
def EntriesDisjoint (e e' : Nat × Nat × MT) : Prop :=
  e.1 + 2 ^ e.2.1 ≤ e'.1 ∨ e'.1 + 2 ^ e'.2.1 ≤ e.1

theorem entriesDisjoint_symm {e e' : Nat × Nat × MT} (h : EntriesDisjoint e e') :
    EntriesDisjoint e' e := h.symm

/-- **The pcp consistency invariant**: entries are allocated, aligned, in the zone, and
pairwise disjoint. -/
structure PcpOK (z : Zone g) : Prop where
  used : ∀ e ∈ z.pcp, ∀ q, e.1 ≤ q → q < e.1 + 2 ^ e.2.1 → (z.page q).isUsed = true
  aligned : ∀ e ∈ z.pcp, e.1 % 2 ^ e.2.1 = 0
  in_zone : ∀ e ∈ z.pcp, e.1 + 2 ^ e.2.1 ≤ g.nrPages
  disjoint : z.pcp.Pairwise EntriesDisjoint

/-- Transfer along a step that keeps the pcp list and keeps used frames used. -/
theorem pcpOK_transfer {z z' : Zone g} (hpcp : z'.pcp = z.pcp)
    (hpg : ∀ q, (z.page q).isUsed = true → (z'.page q).isUsed = true) (h : PcpOK z) :
    PcpOK z' := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro e he q h1 h2; rw [hpcp] at he; exact hpg q (h.used e he q h1 h2)
  · intro e he; rw [hpcp] at he; exact h.aligned e he
  · intro e he; rw [hpcp] at he; exact h.in_zone e he
  · rw [hpcp]; exact h.disjoint

theorem pcpOK_erase {z : Zone g} (h : PcpOK z) (e₀ : Nat × Nat × MT) :
    PcpOK ({ z with pcp := z.pcp.erase e₀ } : Zone g) := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro e he q h1 h2; exact h.used e (List.mem_of_mem_erase he) q h1 h2
  · intro e he; exact h.aligned e (List.mem_of_mem_erase he)
  · intro e he; exact h.in_zone e (List.mem_of_mem_erase he)
  · exact h.disjoint.sublist List.erase_sublist

theorem pcpOK_cons {z : Zone g} (h : PcpOK z) (e : Nat × Nat × MT)
    (hused : ∀ q, e.1 ≤ q → q < e.1 + 2 ^ e.2.1 → (z.page q).isUsed = true)
    (hal : e.1 % 2 ^ e.2.1 = 0) (hin : e.1 + 2 ^ e.2.1 ≤ g.nrPages)
    (hdis : ∀ e' ∈ z.pcp, EntriesDisjoint e e') :
    PcpOK ({ z with pcp := e :: z.pcp } : Zone g) := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro e' he' q h1 h2
    rcases List.mem_cons.1 he' with rfl | he'
    · exact hused q h1 h2
    · exact h.used e' he' q h1 h2
  · intro e' he'
    rcases List.mem_cons.1 he' with rfl | he'
    · exact hal
    · exact h.aligned e' he'
  · intro e' he'
    rcases List.mem_cons.1 he' with rfl | he'
    · exact hin
    · exact h.in_zone e' he'
  · exact List.pairwise_cons.2 ⟨hdis, h.disjoint⟩

/-- In a pairwise-related list, an element and any element of the list with it erased are
related (for a symmetric relation). -/
theorem pairwise_erase_rel {α : Type} [DecidableEq α] {R : α → α → Prop}
    (hsym : ∀ a b, R a b → R b a) :
    ∀ (l : List α) (a b : α), l.Pairwise R → a ∈ l → b ∈ l.erase a → R a b
  | [], a, _, _, ha, _ => absurd ha List.not_mem_nil
  | x :: xs, a, b, hp, ha, hb => by
    rw [List.pairwise_cons] at hp
    by_cases hxa : x = a
    · subst hxa
      rw [List.erase_cons_head] at hb
      exact hp.1 b hb
    · have hb' : b ∈ x :: xs.erase a := by
        rw [List.erase_cons_tail (by simpa using hxa)] at hb; exact hb
      have ha' : a ∈ xs := List.mem_of_ne_of_mem (Ne.symm hxa) ha
      rcases List.mem_cons.1 hb' with rfl | hb'
      · exact hsym _ _ (hp.1 a ha')
      · exact pairwise_erase_rel hsym xs a b hp.2 ha' hb'

/-- The remaining entries are disjoint from an erased one. -/
theorem pcpOK_erase_disjoint {z : Zone g} (h : PcpOK z) {e : Nat × Nat × MT} (he : e ∈ z.pcp)
    {e' : Nat × Nat × MT} (he' : e' ∈ z.pcp.erase e) : EntriesDisjoint e e' :=
  pairwise_erase_rel (fun _ _ => entriesDisjoint_symm) z.pcp e e' h.disjoint he he'

/-- Two non-disjoint ranges share a frame. -/
theorem overlap_frame {p o : Nat} {e : Nat × Nat × MT} (h : ¬ EntriesDisjoint (p, o, default) e) :
    ∃ q, p ≤ q ∧ q < p + 2 ^ o ∧ e.1 ≤ q ∧ q < e.1 + 2 ^ e.2.1 := by
  unfold EntriesDisjoint at h
  simp only at h
  have hpo := Nat.two_pow_pos o
  have hpe := Nat.two_pow_pos e.2.1
  rcases le_total p e.1 with hle | hle
  · exact ⟨e.1, hle, by omega, le_rfl, by omega⟩
  · exact ⟨p, le_rfl, by omega, hle, by omega⟩

theorem entriesDisjoint_of_mt {p o : Nat} {mt mt' : MT} {e : Nat × Nat × MT}
    (h : EntriesDisjoint (p, o, mt) e) : EntriesDisjoint (p, o, mt') e := h

/-! ## `WF` under frame changes that keep the free structure -/

/-- Changing only used frames (to used frames) keeps well-formedness. -/
theorem WF_of_agree {z z' : Zone g}
    (h : ∀ q, z'.page q = z.page q ∨ ((z.page q).isUsed = true ∧ (z'.page q).isUsed = true))
    (hwf : WF z) : WF z' := by
  have hf : ∀ q o, z'.page q = .free o ↔ z.page q = .free o := by
    intro q o
    rcases h q with h | ⟨h1, h2⟩
    · rw [h]
    · constructor <;> intro hq <;> simp_all [PageState.isUsed]
  have ht : ∀ q, z'.page q = .tail ↔ z.page q = .tail := by
    intro q
    rcases h q with h | ⟨h1, h2⟩
    · rw [h]
    · constructor <;> intro hq <;> simp_all [PageState.isUsed]
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · intro p o hp; exact hwf.head_aligned p o ((hf p o).1 hp)
  · intro p o hp; exact hwf.head_order p o ((hf p o).1 hp)
  · intro p o hp; exact hwf.head_in_zone p o ((hf p o).1 hp)
  · intro p o hp q h1 h2; exact (ht q).2 (hwf.tails p o ((hf p o).1 hp) q h1 h2)
  · intro q hq
    obtain ⟨p, o, hp, h1, h2⟩ := hwf.tail_has_head q ((ht q).1 hq)
    exact ⟨p, o, (hf p o).2 hp, h1, h2⟩

/-- Handing out an already-allocated range (the pcp fast path) keeps well-formedness. -/
theorem allocate_wf_of_used {z : Zone g} (hwf : WF z) {p o : Nat} {mt : MT}
    (hused : ∀ q, p ≤ q → q < p + 2 ^ o → (z.page q).isUsed = true) :
    WF (allocate z p o mt) := by
  refine WF_of_agree (fun q => ?_) hwf
  by_cases hin : p ≤ q ∧ q < p + 2 ^ o
  · right; exact ⟨hused q hin.1 hin.2, by simp [allocate, hin, PageState.isUsed]⟩
  · left; exact allocate_page_of_not hin

theorem allocate_used_of_used (z : Zone g) (p o : Nat) (mt : MT) (q : Nat)
    (h : (z.page q).isUsed = true) : ((allocate z p o mt).page q).isUsed = true := by
  by_cases hin : p ≤ q ∧ q < p + 2 ^ o
  · simp [allocate, hin, PageState.isUsed]
  · rw [allocate_page_of_not hin]; exact h

/-- A frame of a free buddy is never `used`. -/
theorem buddy_not_used {z : Zone g} (hwf : WF z) {p c q : Nat} (hp : z.page p = .free c)
    (h1 : p ≤ q) (h2 : q < p + 2 ^ c) : (z.page q).isUsed = false := by
  rcases Nat.eq_or_lt_of_le h1 with rfl | hlt
  · rw [hp]; rfl
  · rw [hwf.tails p c hp q hlt h2]; rfl

/-! ## Splitting a free buddy: `expand` then `allocate` -/

/-- Between `2^o` and `2^c` there is a dyadic index. -/
theorem pow_index {o c d : Nat} (h1 : 2 ^ o ≤ d) (h2 : d < 2 ^ c) :
    ∃ k, o ≤ k ∧ k < c ∧ 2 ^ k ≤ d ∧ d < 2 ^ (k + 1) := by
  have hd : d ≠ 0 := by have := Nat.two_pow_pos o; omega
  have hlo := Nat.pow_log_le_self 2 hd
  have hhi := Nat.lt_pow_succ_log_self (by norm_num : 1 < 2) d
  refine ⟨Nat.log 2 d, ?_, ?_, hlo, hhi⟩
  · by_contra hn
    have : 2 ^ (Nat.log 2 d + 1) ≤ 2 ^ o := Nat.pow_le_pow_right (by norm_num) (by omega)
    omega
  · by_contra hn
    have : 2 ^ c ≤ 2 ^ Nat.log 2 d := Nat.pow_le_pow_right (by norm_num) (by omega)
    omega

theorem ea_page_in {z : Zone g} {p c o : Nat} {l mt : MT} {q : Nat}
    (hin : p ≤ q ∧ q < p + 2 ^ o) : (allocate (expand z p c o l) p o mt).page q = .used mt := by
  simp [allocate, hin]

theorem ea_page_head {z : Zone g} {p c o : Nat} {l mt : MT} {k : Nat} (hk : o ≤ k) (hkc : k < c) :
    (allocate (expand z p c o l) p o mt).page (p + 2 ^ k) = .free k := by
  have h2 : 2 ^ o ≤ 2 ^ k := Nat.pow_le_pow_right (by norm_num) hk
  rw [allocate_page_of_not (by omega)]
  exact expand_page_head hk hkc

theorem ea_page_other {z : Zone g} {p c o : Nat} {l mt : MT} {q : Nat}
    (hnin : ¬ (p ≤ q ∧ q < p + 2 ^ o)) (hnk : ∀ k, o ≤ k → k < c → ¬ q = p + 2 ^ k) :
    (allocate (expand z p c o l) p o mt).page q = z.page q := by
  rw [allocate_page_of_not hnin]; exact expand_page_of_not hnk

/-- Used frames are untouched by the split of a free buddy. -/
theorem ea_page_used {z : Zone g} (hwf : WF z) {p c o : Nat} {l mt : MT}
    (hp : z.page p = .free c) (hoc : o ≤ c) {q : Nat} (hq : (z.page q).isUsed = true) :
    (allocate (expand z p c o l) p o mt).page q = z.page q := by
  have hout : ¬ (p ≤ q ∧ q < p + 2 ^ c) := by
    intro hin; rw [buddy_not_used hwf hp hin.1 hin.2] at hq; exact absurd hq (by simp)
  have h2 : 2 ^ o ≤ 2 ^ c := Nat.pow_le_pow_right (by norm_num) hoc
  apply ea_page_other
  · intro hin; exact hout ⟨hin.1, by omega⟩
  · intro k hk hkc heq
    have hlt : 2 ^ k < 2 ^ c := Nat.pow_lt_pow_right (by norm_num) hkc
    have := Nat.two_pow_pos k
    exact hout ⟨by omega, by omega⟩

/-- **Splitting a free buddy keeps well-formedness.** -/
theorem expand_allocate_wf {z : Zone g} (hwf : WF z) {p c o : Nat} {l mt : MT}
    (hp : z.page p = .free c) (hoc : o ≤ c) : WF (allocate (expand z p c o l) p o mt) := by
  have hal := hwf.head_aligned p c hp
  have hord := hwf.head_order p c hp
  have hinz := hwf.head_in_zone p c hp
  have h2oc : 2 ^ o ≤ 2 ^ c := Nat.pow_le_pow_right (by norm_num) hoc
  have hpos := Nat.two_pow_pos o
  -- every head of the result is a new head `p + 2^k` or an old head outside `p`'s range
  have key : ∀ q o', (allocate (expand z p c o l) p o mt).page q = .free o' →
      (∃ k, o ≤ k ∧ k < c ∧ q = p + 2 ^ k ∧ o' = k) ∨
      (z.page q = .free o' ∧ ¬ (p ≤ q ∧ q < p + 2 ^ c)) := by
    intro q o' hq
    by_cases hin : p ≤ q ∧ q < p + 2 ^ o
    · rw [ea_page_in hin] at hq; exact absurd hq (by simp)
    by_cases hk : ∃ k, o ≤ k ∧ k < c ∧ q = p + 2 ^ k
    · obtain ⟨k, hk1, hk2, rfl⟩ := hk
      rw [ea_page_head hk1 hk2] at hq
      left; exact ⟨k, hk1, hk2, rfl, by simpa using hq.symm⟩
    · simp only [not_exists, not_and] at hk
      rw [ea_page_other hin hk] at hq
      right; refine ⟨hq, fun hin' => ?_⟩
      rcases Nat.eq_or_lt_of_le hin'.1 with rfl | hlt
      · exact hin ⟨le_rfl, by omega⟩
      · have := hwf.tails p c hp q hlt hin'.2
        rw [hq] at this; exact absurd this (by simp)
  -- an old head outside `p`'s range has its whole range outside it
  have old_out : ∀ q o', z.page q = .free o' → ¬ (p ≤ q ∧ q < p + 2 ^ c) →
      ∀ q', q ≤ q' → q' < q + 2 ^ o' → ¬ (p ≤ q' ∧ q' < p + 2 ^ c) := by
    intro q o' hq hout q' h1 h2 hin
    have hne : q ≠ p := by rintro rfl; exact hout ⟨le_rfl, by have := Nat.two_pow_pos c; omega⟩
    rcases heads_disjoint hwf hp hq hne with h | h <;> omega
  have not_new : ∀ q', ¬ (p ≤ q' ∧ q' < p + 2 ^ c) → ∀ k, o ≤ k → k < c → ¬ q' = p + 2 ^ k := by
    intro q' hout k hk hkc heq
    have hlt : 2 ^ k < 2 ^ c := Nat.pow_lt_pow_right (by norm_num) hkc
    have := Nat.two_pow_pos k
    exact hout ⟨by omega, by omega⟩
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · intro q o' hq
    rcases key q o' hq with ⟨k, hk1, hk2, rfl, rfl⟩ | ⟨hz, _⟩
    · have hpk : p % 2 ^ o' = 0 := aligned_of_le (le_of_lt hk2) hal
      rw [Nat.add_mod, hpk, Nat.mod_self]; simp
    · exact hwf.head_aligned q o' hz
  · intro q o' hq
    rcases key q o' hq with ⟨k, hk1, hk2, rfl, rfl⟩ | ⟨hz, _⟩
    · omega
    · exact hwf.head_order q o' hz
  · intro q o' hq
    rcases key q o' hq with ⟨k, hk1, hk2, rfl, rfl⟩ | ⟨hz, _⟩
    · have : 2 ^ o' * 2 ≤ 2 ^ c := by
        rw [← Nat.pow_succ]; exact Nat.pow_le_pow_right (by norm_num) hk2
      omega
    · exact hwf.head_in_zone q o' hz
  · intro q o' hq q' h1 h2
    rcases key q o' hq with ⟨k, hk1, hk2, rfl, rfl⟩ | ⟨hz, hout⟩
    · have h2k : 2 ^ o' * 2 ≤ 2 ^ c := by
        rw [← Nat.pow_succ]; exact Nat.pow_le_pow_right (by norm_num) hk2
      have h2o : 2 ^ o ≤ 2 ^ o' := Nat.pow_le_pow_right (by norm_num) hk1
      rw [ea_page_other (by omega) ?_]
      · exact hwf.tails p c hp q' (by omega) (by omega)
      · intro k' hk' hk'c heq
        have hpk' := Nat.two_pow_pos k'
        rcases lt_trichotomy k' o' with hlt | rfl | hgt
        · have : 2 ^ k' < 2 ^ o' := Nat.pow_lt_pow_right (by norm_num) hlt; omega
        · omega
        · have : 2 ^ o' * 2 ≤ 2 ^ k' := by
            rw [← Nat.pow_succ]; exact Nat.pow_le_pow_right (by norm_num) hgt
          omega
    · have hout' := old_out q o' hz hout q' h1.le h2
      rw [ea_page_other (fun hin => hout' ⟨hin.1, by omega⟩) (not_new q' hout')]
      exact hwf.tails q o' hz q' h1 h2
  · intro q' hq'
    have hnin : ¬ (p ≤ q' ∧ q' < p + 2 ^ o) := by
      intro hin; rw [ea_page_in hin] at hq'; exact absurd hq' (by simp)
    have hnk : ∀ k, o ≤ k → k < c → ¬ q' = p + 2 ^ k := by
      intro k hk hkc heq; subst heq; rw [ea_page_head hk hkc] at hq'; exact absurd hq' (by simp)
    rw [ea_page_other hnin hnk] at hq'
    obtain ⟨q, o', hq, h1, h2⟩ := hwf.tail_has_head q' hq'
    by_cases hqp : q = p
    · subst hqp
      rw [hp] at hq
      have hoc' : o' = c := by simpa using hq.symm
      subst hoc'
      have hge : 2 ^ o ≤ q' - q := by omega
      obtain ⟨k, hk1, hk2, hk3, hk4⟩ := pow_index (c := o') hge (by omega)
      refine ⟨q + 2 ^ k, k, ea_page_head hk1 hk2, by omega, ?_⟩
      rw [Nat.pow_succ] at hk4; omega
    · have hout : ¬ (p ≤ q ∧ q < p + 2 ^ c) := by
        intro hin
        rcases Nat.eq_or_lt_of_le hin.1 with h | hlt
        · exact hqp h.symm
        · have := hwf.tails p c hp q hlt hin.2; rw [hq] at this; exact absurd this (by simp)
      refine ⟨q, o', ?_, h1, h2⟩
      have hout' := old_out q o' hq hout q le_rfl (by have := Nat.two_pow_pos o'; omega)
      rw [ea_page_other (fun hin => hout' ⟨hin.1, by omega⟩) (not_new q hout')]
      exact hq

/-! ## The merge loop of `__free_one_page` -/

/-- Every free buddy is disjoint from `[p, p + 2^o)` or lies inside it: the invariant of
the merge loop (the range being freed never cuts through a free buddy). -/
def Covered (z : Zone g) (p o : Nat) : Prop :=
  ∀ q c, z.page q = .free c →
    (q + 2 ^ c ≤ p ∨ p + 2 ^ o ≤ q) ∨ (p ≤ q ∧ q + 2 ^ c ≤ p + 2 ^ o)

theorem covered_of_page_eq {z z' : Zone g} (h : z'.page = z.page) {p o : Nat}
    (hc : Covered z p o) : Covered z' p o := by
  intro q c hq; rw [h] at hq; exact hc q c hq

/-- An all-used aligned range is covered: every free buddy is disjoint from it. -/
theorem covered_of_used {z : Zone g} (hwf : WF z) {p o : Nat} (hal : p % 2 ^ o = 0)
    (hused : ∀ q, p ≤ q → q < p + 2 ^ o → (z.page q).isUsed = true) : Covered z p o := by
  intro q c hq
  have hqal := hwf.head_aligned q c hq
  have hpo := Nat.two_pow_pos o
  have hpc := Nat.two_pow_pos c
  rcases le_total c o with hco | hoc
  · rcases dyadic_nested_or_disjoint hco hqal hal with ⟨h1, h2⟩ | h | h
    · exact Or.inr ⟨h1, h2⟩
    · exact Or.inl (Or.inl h)
    · exact Or.inl (Or.inr h)
  · rcases dyadic_nested_or_disjoint hoc hal hqal with ⟨h1, h2⟩ | h | h
    · -- `p`'s range inside `q`'s: `p` would be the head or a tail of `q`
      exfalso
      have hpu := hused p le_rfl (by omega)
      rw [buddy_not_used hwf hq h1 (by omega)] at hpu
      exact absurd hpu (by simp)
    · exact Or.inl (Or.inr h)
    · exact Or.inl (Or.inl h)

theorem place_page_self (z : Zone g) (p o : Nat) (mt : MT) : (place z p o mt).page p = .free o := by
  simp [place]

theorem place_page_tail (z : Zone g) {p o : Nat} (mt : MT) {q : Nat} (h1 : p < q)
    (h2 : q < p + 2 ^ o) : (place z p o mt).page q = .tail := by
  have : q ≠ p := by omega
  simp [place, this, h1, h2]

theorem place_page_of_not (z : Zone g) {p o : Nat} (mt : MT) {q : Nat}
    (h : ¬ (p ≤ q ∧ q < p + 2 ^ o)) : (place z p o mt).page q = z.page q := by
  have h1 : q ≠ p := by rintro rfl; exact h ⟨le_rfl, by have := Nat.two_pow_pos o; omega⟩
  have h2 : ¬ (p < q ∧ q < p + 2 ^ o) := fun h' => h ⟨h'.1.le, h'.2⟩
  simp [place, h1, h2]

@[simp] theorem place_pcp (z : Zone g) (p o : Nat) (mt : MT) : (place z p o mt).pcp = z.pcp := rfl
@[simp] theorem setLabelRange_pcp (z : Zone g) (p o : Nat) (mt : MT) :
    (setLabelRange z p o mt).pcp = z.pcp := rfl

/-- `place` keeps well-formedness when the range is covered. -/
theorem place_wf {z : Zone g} (hwf : WF z) {p o : Nat} {mt : MT} (hcov : Covered z p o)
    (hal : p % 2 ^ o = 0) (hin : p + 2 ^ o ≤ g.nrPages) (ho : o ≤ g.maxOrder) :
    WF (place z p o mt) := by
  have hpos := Nat.two_pow_pos o
  -- heads of the result: `p`, or an old head whose range is disjoint from `[p, p + 2^o)`
  have key : ∀ q o', (place z p o mt).page q = .free o' →
      (q = p ∧ o' = o) ∨
      (z.page q = .free o' ∧ (q + 2 ^ o' ≤ p ∨ p + 2 ^ o ≤ q)) := by
    intro q o' hq
    by_cases hqp : q = p
    · subst hqp; rw [place_page_self] at hq; left; exact ⟨rfl, by simpa using hq.symm⟩
    by_cases hin' : p < q ∧ q < p + 2 ^ o
    · rw [place_page_tail z mt hin'.1 hin'.2] at hq; exact absurd hq (by simp)
    have hout : ¬ (p ≤ q ∧ q < p + 2 ^ o) := fun h => hin' ⟨lt_of_le_of_ne h.1 (Ne.symm hqp), h.2⟩
    rw [place_page_of_not z mt hout] at hq
    right; refine ⟨hq, ?_⟩
    rcases hcov q o' hq with h | ⟨h1, h2⟩
    · exact h
    · exfalso; exact hout ⟨h1, by have := Nat.two_pow_pos o'; omega⟩
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · intro q o' hq
    rcases key q o' hq with ⟨rfl, rfl⟩ | ⟨hz, _⟩
    · exact hal
    · exact hwf.head_aligned q o' hz
  · intro q o' hq
    rcases key q o' hq with ⟨rfl, rfl⟩ | ⟨hz, _⟩
    · exact ho
    · exact hwf.head_order q o' hz
  · intro q o' hq
    rcases key q o' hq with ⟨rfl, rfl⟩ | ⟨hz, _⟩
    · exact hin
    · exact hwf.head_in_zone q o' hz
  · intro q o' hq q' h1 h2
    rcases key q o' hq with ⟨rfl, rfl⟩ | ⟨hz, hdis⟩
    · exact place_page_tail z mt h1 h2
    · rw [place_page_of_not z mt (by omega)]
      exact hwf.tails q o' hz q' h1 h2
  · intro q' hq'
    by_cases hin' : p < q' ∧ q' < p + 2 ^ o
    · exact ⟨p, o, place_page_self z p o mt, hin'.1.le, hin'.2⟩
    have hq'p : q' ≠ p := by rintro rfl; rw [place_page_self] at hq'; exact absurd hq' (by simp)
    have hout : ¬ (p ≤ q' ∧ q' < p + 2 ^ o) :=
      fun h => hin' ⟨lt_of_le_of_ne h.1 (Ne.symm hq'p), h.2⟩
    rw [place_page_of_not z mt hout] at hq'
    obtain ⟨q, o', hq, h1, h2⟩ := hwf.tail_has_head q' hq'
    rcases hcov q o' hq with hdis | ⟨hi1, hi2⟩
    · refine ⟨q, o', ?_, h1, h2⟩
      rw [place_page_of_not z mt (by omega)]; exact hq
    · exfalso; exact hout ⟨by omega, by omega⟩

/-- The geometry of a sibling pair: `p` and its buddy are the two halves of an aligned
range of the next order. -/
theorem sibling_geometry {p o : Nat} (hal : p % 2 ^ o = 0) :
    ∃ lo, min p (buddyOf p o) = lo ∧ lo % 2 ^ (o + 1) = 0 ∧
      (∀ q, (p ≤ q ∧ q < p + 2 ^ o) ∨ (buddyOf p o ≤ q ∧ q < buddyOf p o + 2 ^ o) ↔
        lo ≤ q ∧ q < lo + 2 ^ (o + 1)) ∧
      buddyOf p o % 2 ^ o = 0 ∧
      (buddyOf p o = p + 2 ^ o ∨ buddyOf p o + 2 ^ o = p) ∧
      (lo = p ∨ lo = buddyOf p o) ∧ lo ≤ p ∧ lo ≤ buddyOf p o := by
  have h2o : 2 ^ (o + 1) = 2 ^ o + 2 ^ o := by rw [Nat.pow_succ]; ring
  rcases buddyOf_cases hal with ⟨hb, halp⟩ | ⟨hb, hle, halb⟩
  · refine ⟨p, ?_, halp, ?_, ?_, Or.inl hb, Or.inl rfl, le_rfl, by rw [hb]; omega⟩
    · rw [hb]; exact min_eq_left (Nat.le_add_right _ _)
    · intro q; rw [hb]; omega
    · rw [hb]; exact Nat.mod_eq_zero_of_dvd (dvd_add (Nat.dvd_of_mod_eq_zero hal) dvd_rfl)
  · have halb' : buddyOf p o % 2 ^ (o + 1) = 0 := by rw [hb]; exact halb
    refine ⟨buddyOf p o, ?_, halb', ?_, aligned_of_le (Nat.le_succ o) halb', Or.inr (by omega),
      Or.inr rfl, by omega, le_rfl⟩
    · rw [hb]; exact min_eq_right (Nat.sub_le _ _)
    · intro q; rw [hb]; omega

/-- Merging with the free buddy keeps the covering invariant for the doubled range. -/
theorem covered_merge {z : Zone g} (hwf : WF z) {p o lo : Nat} (hcov : Covered z p o)
    (hb : z.page (buddyOf p o) = .free o)
    (hpb : buddyOf p o = p + 2 ^ o ∨ buddyOf p o + 2 ^ o = p)
    (hlo : lo = p ∨ lo = buddyOf p o) (hlo' : lo ≤ p ∧ lo ≤ buddyOf p o) :
    Covered z lo (o + 1) := by
  have hpos := Nat.two_pow_pos o
  have h2o : 2 ^ (o + 1) = 2 ^ o + 2 ^ o := by rw [Nat.pow_succ]; ring
  intro q c hq
  have hpc := Nat.two_pow_pos c
  by_cases hqb : q = buddyOf p o
  · subst hqb
    rw [hb] at hq
    have : c = o := by simpa using hq.symm
    subst this
    right; omega
  rcases heads_disjoint hwf hb hq hqb with hd | hd <;>
    rcases hcov q c hq with ⟨h | h⟩ | ⟨h1, h2⟩ <;> omega

/-- The merge loop never touches the pcp lists. -/
theorem freeOne_pcp_gen (n : Nat) : ∀ (o : Nat), g.maxOrder - o = n →
    ∀ (z : Zone g) (p : Nat) (mt : MT), (freeOne z p o mt).pcp = z.pcp := by
  induction n using Nat.strong_induction_on with
  | _ n ih =>
  intro o hn z p mt
  rw [freeOne]
  by_cases hlt : o < g.maxOrder
  · simp only [hlt, ↓reduceDIte]
    split_ifs with h1 h2 h3
    · rfl
    · exact ih _ (by omega) (o + 1) rfl _ _ mt
    · exact ih _ (by omega) (o + 1) rfl _ _ mt
    · rfl
  · simp only [hlt, ↓reduceDIte]; rfl

theorem freeOne_pcp (z : Zone g) (p o : Nat) (mt : MT) : (freeOne z p o mt).pcp = z.pcp :=
  freeOne_pcp_gen _ o rfl z p mt

/-- **The merge loop keeps well-formedness** over a covered, aligned, in-zone range. -/
theorem freeOne_wf_gen (n : Nat) : ∀ (o : Nat), g.maxOrder - o = n →
    ∀ (z : Zone g) (p : Nat) (mt : MT),
    WF z → p % 2 ^ o = 0 → p + 2 ^ o ≤ g.nrPages → o ≤ g.maxOrder → Covered z p o →
    WF (freeOne z p o mt) := by
  induction n using Nat.strong_induction_on with
  | _ n ih =>
  intro o hn z p mt hwf hal hin ho hcov
  rw [freeOne]
  by_cases hlt : o < g.maxOrder
  · simp only [hlt, ↓reduceDIte]
    by_cases hstop : mergeRefused z p o mt
    · simp only [hstop, ↓reduceIte]; exact place_wf hwf hcov hal hin ho
    simp only [hstop, ↓reduceIte]
    obtain ⟨lo, hlo_eq, hlo_al, hsib_iff, halb, hpb, hlopb, hlole⟩ := sibling_geometry hal
    have hpos := Nat.two_pow_pos o
    have h2o : 2 ^ (o + 1) = 2 ^ o + 2 ^ o := by rw [Nat.pow_succ]; ring
    by_cases hbud : z.page (buddyOf p o) = .free o ∧ buddyOf p o + 2 ^ o ≤ g.nrPages
    · simp only [hbud, and_self, ↓reduceIte]
      rw [hlo_eq]
      have hcov' := covered_merge hwf hcov hbud.1 hpb hlopb hlole
      have hin' : lo + 2 ^ (o + 1) ≤ g.nrPages := by
        rcases hpb with h | h <;> rcases hlopb with h' | h' <;> omega
      split_ifs with hrel
      · exact ih _ (by omega) (o + 1) rfl _ _ mt (WF_of_page_eq (z := z) rfl hwf) hlo_al hin' hlt
          (covered_of_page_eq (z := z) rfl hcov')
      · exact ih _ (by omega) (o + 1) rfl _ _ mt hwf hlo_al hin' hlt hcov'
    · simp only [hbud, ↓reduceIte]; exact place_wf hwf hcov hal hin ho
  · simp only [hlt, ↓reduceDIte]; exact place_wf hwf hcov hal hin ho

theorem freeOne_wf {z : Zone g} (hwf : WF z) {p o : Nat} {mt : MT}
    (hused : ∀ q, p ≤ q → q < p + 2 ^ o → (z.page q).isUsed = true)
    (hal : p % 2 ^ o = 0) (hin : p + 2 ^ o ≤ g.nrPages) (ho : o ≤ g.maxOrder) :
    WF (freeOne z p o mt) :=
  freeOne_wf_gen _ o rfl z p mt hwf hal hin ho (covered_of_used hwf hal hused)

/-- **Used frames outside the freed range are untouched by the merge loop.** -/
theorem freeOne_page_outside_gen (n : Nat) : ∀ (o : Nat), g.maxOrder - o = n →
    ∀ (z : Zone g) (p : Nat) (mt : MT) (q : Nat),
    WF z → p % 2 ^ o = 0 → (z.page q).isUsed = true → ¬ (p ≤ q ∧ q < p + 2 ^ o) →
    (freeOne z p o mt).page q = z.page q := by
  induction n using Nat.strong_induction_on with
  | _ n ih =>
  intro o hn z p mt q hwf hal hq hout
  rw [freeOne]
  by_cases hlt : o < g.maxOrder
  · simp only [hlt, ↓reduceDIte]
    by_cases hstop : mergeRefused z p o mt
    · simp only [hstop, ↓reduceIte]; exact place_page_of_not z mt hout
    simp only [hstop, ↓reduceIte]
    obtain ⟨lo, hlo_eq, hlo_al, hsib_iff, halb, hpb, hlopb, hlole⟩ := sibling_geometry hal
    by_cases hbud : z.page (buddyOf p o) = .free o ∧ buddyOf p o + 2 ^ o ≤ g.nrPages
    · simp only [hbud, and_self, ↓reduceIte]
      rw [hlo_eq]
      have hqb : ¬ (buddyOf p o ≤ q ∧ q < buddyOf p o + 2 ^ o) := by
        intro hin; rw [buddy_not_used hwf hbud.1 hin.1 hin.2] at hq; exact absurd hq (by simp)
      have hout' : ¬ (lo ≤ q ∧ q < lo + 2 ^ (o + 1)) := by
        intro hin; rcases (hsib_iff q).2 hin with h | h
        · exact hout h
        · exact hqb h
      split_ifs with hrel
      · exact ih _ (by omega) (o + 1) rfl _ _ mt q (WF_of_page_eq (z := z) rfl hwf) hlo_al hq hout'
      · exact ih _ (by omega) (o + 1) rfl _ _ mt q hwf hlo_al hq hout'
    · simp only [hbud, ↓reduceIte]; exact place_page_of_not z mt hout
  · simp only [hlt, ↓reduceDIte]; exact place_page_of_not z mt hout

theorem freeOne_page_outside {z : Zone g} (hwf : WF z) {p o : Nat} {mt : MT} {q : Nat}
    (hal : p % 2 ^ o = 0) (hq : (z.page q).isUsed = true) (hout : ¬ (p ≤ q ∧ q < p + 2 ^ o)) :
    (freeOne z p o mt).page q = z.page q :=
  freeOne_page_outside_gen _ o rfl z p mt q hwf hal hq hout

/-! ## Facts about an allocation step, for the pcp refill -/

/-- What `rmqueue_bulk` gets from `__rmqueue`: the handed-out range is allocated, aligned,
inside the zone, and disjoint from every entry that remains on the pcp lists. -/
theorem alloc_step_facts {fl : AllocFlags} {z z' : Zone g} {p o : Nat} {mt : MT}
    (hwf : WF z) (hpcp : PcpOK z) (hs : Step fl z (.alloc p o mt) z') :
    (∀ q, p ≤ q → q < p + 2 ^ o → (z'.page q).isUsed = true) ∧
    p % 2 ^ o = 0 ∧ p + 2 ^ o ≤ g.nrPages ∧
    (∀ e ∈ z'.pcp, EntriesDisjoint (p, o, mt) e) := by
  -- the buddy-path shape: a free head `p` of order `c ≥ o` in a zone with `z`'s frames
  have buddy : ∀ (c : Nat), z.page p = .free c → o ≤ c →
      p % 2 ^ o = 0 ∧ p + 2 ^ o ≤ g.nrPages ∧ (∀ e ∈ z.pcp, EntriesDisjoint (p, o, mt) e) := by
    intro c hp hoc
    have h2 : 2 ^ o ≤ 2 ^ c := Nat.pow_le_pow_right (by norm_num) hoc
    refine ⟨aligned_of_le hoc (hwf.head_aligned p c hp), ?_, ?_⟩
    · have := hwf.head_in_zone p c hp; omega
    · intro e he
      by_contra hnd
      obtain ⟨q, h1, h2', h3, h4⟩ := overlap_frame (e := e) (p := p) (o := o) hnd
      have hu := hpcp.used e he q h3 h4
      rw [buddy_not_used hwf hp h1 (by omega)] at hu
      exact absurd hu (by simp)
  have hused : ∀ (z₁ : Zone g) (c : Nat) (l : MT), ∀ q, p ≤ q → q < p + 2 ^ o →
      ((allocate (expand z₁ p c o l) p o mt).page q).isUsed = true := by
    intro z₁ c l q h1 h2; rw [ea_page_in ⟨h1, h2⟩]; rfl
  cases hs with
  | smallest hsm =>
    obtain ⟨hoc, hmem, -⟩ := hsm
    rw [mem_freeList] at hmem
    obtain ⟨hal, hin, hdis⟩ := buddy _ hmem.2.1 hoc
    exact ⟨hused _ _ _, hal, hin, hdis⟩
  | fromReserve _ hsm =>
    obtain ⟨hoc, hmem, -⟩ := hsm
    rw [mem_freeList] at hmem
    obtain ⟨hal, hin, hdis⟩ := buddy _ hmem.2.1 hoc
    exact ⟨hused _ _ _, hal, hin, hdis⟩
  | claimBig _ hmin _ _ _ _ hmem =>
    rw [mem_freeList] at hmem
    have hoc := le_trans (le_claimMinOrder g o fl) hmin
    obtain ⟨hal, hin, hdis⟩ := buddy _ hmem.2.1 hoc
    exact ⟨hused _ _ _, hal, hin, hdis⟩
  | claimBlock _ _ _ _ _ _ _ hsm =>
    obtain ⟨hoc, hmem, -⟩ := hsm
    rw [mem_freeList] at hmem
    rw [relabelBlock_page'] at hmem
    obtain ⟨hal, hin, hdis⟩ := buddy _ hmem.2.1 hoc
    exact ⟨hused _ _ _, hal, hin, hdis⟩
  | steal _ _ hoc _ hmem _ =>
    rw [mem_freeList] at hmem
    obtain ⟨hal, hin, hdis⟩ := buddy _ hmem.2.1 hoc
    exact ⟨hused _ _ _, hal, hin, hdis⟩
  | pcpAlloc hmem =>
    refine ⟨?_, hpcp.aligned _ hmem, hpcp.in_zone _ hmem, ?_⟩
    · intro q h1 h2; simp [allocate, h1, h2, PageState.isUsed]
    · intro e he
      exact entriesDisjoint_of_mt (pcpOK_erase_disjoint hpcp hmem he)

/-! ## The main theorem -/

/-- **`WF` and the pcp invariant are preserved by every step of the v7.3 model.** -/
theorem step_wf_pcp {fl : AllocFlags} {z z' : Zone g} {e : Event}
    (hwf : WF z) (hpcp : PcpOK z) (hs : Step fl z e z') : WF z' ∧ PcpOK z' := by
  induction hs with
  | smallest hsm =>
    obtain ⟨hoc, hmem, -⟩ := hsm
    rw [mem_freeList] at hmem
    exact ⟨expand_allocate_wf hwf hmem.2.1 hoc, pcpOK_transfer (z := z) rfl
      (fun q hq => by rw [ea_page_used hwf hmem.2.1 hoc hq]; exact hq) hpcp⟩
  | fromReserve hfl hsm =>
    obtain ⟨hoc, hmem, -⟩ := hsm
    rw [mem_freeList] at hmem
    exact ⟨expand_allocate_wf hwf hmem.2.1 hoc, pcpOK_transfer (z := z) rfl
      (fun q hq => by rw [ea_page_used hwf hmem.2.1 hoc hq]; exact hq) hpcp⟩
  | claimBig hnf hmin hcmax hc hst hff hmem =>
    rename_i o c mt mt' p
    rw [mem_freeList] at hmem
    have hoc := le_trans (le_claimMinOrder g o fl) hmin
    have hwf' : WF (setLabelRange z p c mt) := WF_of_page_eq (z := z) rfl hwf
    have hp' : (setLabelRange z p c mt).page p = .free c := hmem.2.1
    refine ⟨expand_allocate_wf hwf' hp' hoc, pcpOK_transfer (z := z) rfl (fun q hq => ?_) hpcp⟩
    have hq' : ((setLabelRange z p c mt).page q).isUsed = true := hq
    rw [ea_page_used hwf' hp' hoc hq']; exact hq
  | claimBlock hnf hmin hc hst hff hmem hthr hsm =>
    rename_i o c mt mt' p c' p'
    obtain ⟨hoc, hmem', -⟩ := hsm
    rw [mem_freeList] at hmem'
    have hwf' : WF (relabelBlock z (g.blockOf p) mt) :=
      WF_of_page_eq (z := z) (relabelBlock_page z _ _) hwf
    have hp' := hmem'.2.1
    refine ⟨expand_allocate_wf hwf' hp' hoc, pcpOK_transfer (z := z) rfl (fun q hq => ?_) hpcp⟩
    have hq' : ((relabelBlock z (g.blockOf p) mt).page q).isUsed = true := by
      rw [relabelBlock_page']; exact hq
    rw [ea_page_used hwf' hp' hoc hq', relabelBlock_page']; exact hq
  | steal hnf hnone hoc hff hmem hlow =>
    rw [mem_freeList] at hmem
    exact ⟨expand_allocate_wf hwf hmem.2.1 hoc, pcpOK_transfer (z := z) rfl
      (fun q hq => by rw [ea_page_used hwf hmem.2.1 hoc hq]; exact hq) hpcp⟩
  | freeDirect hused hal hin ho hlab hnp =>
    rename_i p o
    refine ⟨freeOne_wf hwf hused hal hin ho, ?_, ?_, ?_, ?_⟩
    · intro e he q h1 h2
      rw [freeOne_pcp] at he
      have hout : ¬ (p ≤ q ∧ q < p + 2 ^ o) := by
        rcases hnp e he with h | h <;> omega
      rw [freeOne_page_outside hwf hal (hpcp.used e he q h1 h2) hout]
      exact hpcp.used e he q h1 h2
    · intro e he; rw [freeOne_pcp] at he; exact hpcp.aligned e he
    · intro e he; rw [freeOne_pcp] at he; exact hpcp.in_zone e he
    · rw [freeOne_pcp]; exact hpcp.disjoint
  | pcpPut hused hal hin hord hnp =>
    exact ⟨WF_of_page_eq (z := z) rfl hwf,
      pcpOK_cons hpcp _ hused hal hin (fun e' he' => (hnp e' he').symm)⟩
  | pcpBulk hs' hord ih =>
    rename_i z₁ p o mt
    obtain ⟨hwf₁, hpcp₁⟩ := ih
    obtain ⟨hused, hal, hin, hdis⟩ := alloc_step_facts hwf hpcp hs'
    exact ⟨WF_of_page_eq (z := z₁) rfl hwf₁, pcpOK_cons hpcp₁ _ hused hal hin hdis⟩
  | pcpDrain hmem hused hal hin ho hlab =>
    rename_i p o lmt
    have hwf₁ : WF ({ z with pcp := z.pcp.erase (p, o, lmt) } : Zone g) := WF_pcp z _ hwf
    have hpcp₁ := pcpOK_erase hpcp (p, o, lmt)
    refine ⟨freeOne_wf hwf₁ hused hal hin ho, ?_, ?_, ?_, ?_⟩
    · intro e he q h1 h2
      rw [freeOne_pcp] at he
      have hout : ¬ (p ≤ q ∧ q < p + 2 ^ o) := by
        have := pcpOK_erase_disjoint hpcp hmem he
        simp only [EntriesDisjoint] at this
        rcases this with h | h <;> omega
      have hu := hpcp₁.used e he q h1 h2
      rw [freeOne_page_outside hwf₁ hal hu hout]; exact hu
    · intro e he; rw [freeOne_pcp] at he; exact hpcp₁.aligned e he
    · intro e he; rw [freeOne_pcp] at he; exact hpcp₁.in_zone e he
    · rw [freeOne_pcp]; exact hpcp₁.disjoint
  | pcpAlloc hmem =>
    rename_i p o lmt
    have hwf₁ : WF ({ z with pcp := z.pcp.erase (p, o, lmt) } : Zone g) := WF_pcp z _ hwf
    have hpcp₁ := pcpOK_erase hpcp (p, o, lmt)
    refine ⟨allocate_wf_of_used hwf₁ (fun q h1 h2 => hpcp.used _ hmem q h1 h2), ?_⟩
    exact pcpOK_transfer (z := { z with pcp := z.pcp.erase (p, o, lmt) }) rfl
      (fun q hq => allocate_used_of_used _ p o lmt q hq) hpcp₁
  | migrate hmov ha hd hlabd hnp =>
    rename_i a d
    have hau : (z.page a).isUsed = true := by
      cases hmv : z.page a <;> simp_all [PageState.isMovableContent, PageState.isUsed]
    have hwf₁ := allocate_wf hwf hd (mt := .movable)
    have hpcp₁ : PcpOK (allocate z d 0 .movable) :=
      pcpOK_transfer (z := z) rfl (fun q hq => allocate_used_of_used _ d 0 .movable q hq) hpcp
    have hau₁ : ((allocate z d 0 .movable).page a).isUsed = true :=
      allocate_used_of_used _ d 0 .movable a hau
    have hal : a % 2 ^ 0 = 0 := Nat.mod_one _
    have hused₁ : ∀ q, a ≤ q → q < a + 2 ^ 0 →
        ((allocate z d 0 .movable).page q).isUsed = true := by
      intro q h1 h2
      have hqa : q = a := by simp at h2; omega
      rw [hqa]; exact hau₁
    refine ⟨freeOne_wf hwf₁ hused₁ hal (by simp; omega) (Nat.zero_le _), ?_, ?_, ?_, ?_⟩
    · intro e he q h1 h2
      rw [freeOne_pcp] at he
      have hout : ¬ (a ≤ q ∧ q < a + 2 ^ 0) := by
        rcases hnp e he with h | h <;> simp at h ⊢ <;> omega
      have hu := hpcp₁.used e he q h1 h2
      rw [freeOne_page_outside hwf₁ hal hu hout]; exact hu
    · intro e he; rw [freeOne_pcp] at he; exact hpcp₁.aligned e he
    · intro e he; rw [freeOne_pcp] at he; exact hpcp₁.in_zone e he
    · rw [freeOne_pcp]; exact hpcp₁.disjoint
  | reserveHA hmg hb hq hused =>
    exact ⟨WF_of_page_eq (z := z) (relabelBlock_page z _ _) hwf,
      pcpOK_transfer (z := z) rfl (fun q hq => by rw [relabelBlock_page']; exact hq) hpcp⟩
  | unreserveHA hl hpc hb hp hc =>
    exact ⟨WF_of_page_eq (z := z) (relabelBlock_page z _ _) hwf,
      pcpOK_transfer (z := z) rfl (fun q hq => by rw [relabelBlock_page']; exact hq) hpcp⟩
  | unreserveHABig hfm hpc hp hc =>
    exact ⟨WF_of_page_eq (z := z) rfl hwf, pcpOK_transfer (z := z) rfl (fun q hq => hq) hpcp⟩

/-- **Freelist hygiene at trace level**: from a state that is well-formed, has consistent
pcp lists and is hygienic, every reachable state is all three. -/
theorem reachable_wf_hygiene {fl : AllocFlags} {z₀ z : Zone g}
    (hwf : WF z₀) (hpcp : PcpOK z₀) (hh : Hygiene z₀) (hs : Steps fl z₀ z) :
    WF z ∧ PcpOK z ∧ Hygiene z := by
  induction hs with
  | refl => exact ⟨hwf, hpcp, hh⟩
  | tail _ hstep ih =>
    obtain ⟨hwf', hpcp', hh'⟩ := ih
    obtain ⟨hwf'', hpcp''⟩ := step_wf_pcp hwf' hpcp' hstep
    exact ⟨hwf'', hpcp'', hygiene_invariant hwf' hh' hstep⟩

/-- A zone with empty pcp lists trivially satisfies the pcp invariant (the boot state). -/
theorem pcpOK_of_empty {z : Zone g} (h : z.pcp = []) : PcpOK z := by
  refine ⟨?_, ?_, ?_, ?_⟩ <;> simp [h]

end Linux
end MMSpecs
