/-
# Spec 1, continued — freelist hygiene is an invariant of the v7.3 step relation

`Zone.Hygiene` (every free buddy sits on the list of its block's label; large
buddies cover uniformly labelled blocks) is preserved by every `Linux.Step`
(`hygiene_invariant`, at the end of the file): allocation, block claiming, the
HIGHATOMIC reserve, pcp traffic, compaction moves, and the merge loop of
`__free_one_page` (`freeOne_hygiene_gen`, strong induction on the order).

What the theorem says, precisely: it is *one-step preservation from a
well-formed source state* — `WF z → Hygiene z → Step fl z e z' → Hygiene z'`.
Well-formedness (`Basic.WF`: aligned, in-zone free heads with `tail` frames
behind them) is a hypothesis, not a proved invariant of the step relation: `WF`
does not constrain the pcp lists, so the model admits a pcp entry pointing into a
free buddy's tail frames, and `Step.pcpAlloc` from such a state breaks `WF`.  A
trace-level statement needs a pcp consistency invariant (entries are allocated,
aligned, disjoint ranges) and its preservation; that is open (findings/review
2026-11-03, pass B item 9).
-/
import MMSpecs.Linux

namespace MMSpecs
namespace Linux

open Zone

variable {g : Geometry}

/-! ## Dyadic intervals -/

/-- Aligned power-of-two ranges are nested or disjoint. -/
theorem dyadic_nested_or_disjoint {a m b n : Nat} (hmn : m ≤ n)
    (ha : a % 2 ^ m = 0) (hb : b % 2 ^ n = 0) :
    (b ≤ a ∧ a + 2 ^ m ≤ b + 2 ^ n) ∨ (a + 2 ^ m ≤ b ∨ b + 2 ^ n ≤ a) := by
  obtain ⟨k, hk⟩ : ∃ k, 2 ^ n = 2 ^ m * k :=
    ⟨2 ^ (n - m), by rw [← pow_add, Nat.add_sub_of_le hmn]⟩
  obtain ⟨j, hj⟩ : ∃ j, a = 2 ^ m * j :=
    ⟨a / 2 ^ m, (Nat.mul_div_cancel' (Nat.dvd_of_mod_eq_zero ha)).symm⟩
  obtain ⟨i, hi⟩ : ∃ i, b = 2 ^ n * i :=
    ⟨b / 2 ^ n, (Nat.mul_div_cancel' (Nat.dvd_of_mod_eq_zero hb)).symm⟩
  have hkpos : 0 < k := by
    rcases Nat.eq_zero_or_pos k with h | h
    · rw [h, Nat.mul_zero] at hk; exact absurd hk (Nat.pos_iff_ne_zero.mp (Nat.two_pow_pos n))
    · exact h
  have hjr : j = k * (j / k) + j % k := (Nat.div_add_mod j k).symm
  have hrk : j % k < k := Nat.mod_lt j hkpos
  have ha_eq : a = 2 ^ n * (j / k) + 2 ^ m * (j % k) := by
    rw [hj, hk]; conv_lhs => rw [hjr]
    ring
  have hr_bound : 2 ^ m * (j % k) + 2 ^ m ≤ 2 ^ n := by
    rw [hk, ← Nat.mul_succ]; exact Nat.mul_le_mul_left _ hrk
  rcases lt_trichotomy (j / k) i with hlt | heq | hgt
  · right; left
    calc a + 2 ^ m = 2 ^ n * (j / k) + (2 ^ m * (j % k) + 2 ^ m) := by rw [ha_eq]; ring
      _ ≤ 2 ^ n * (j / k) + 2 ^ n := Nat.add_le_add_left hr_bound _
      _ = 2 ^ n * (j / k + 1) := by ring
      _ ≤ 2 ^ n * i := Nat.mul_le_mul_left _ hlt
      _ = b := hi.symm
  · left
    refine ⟨?_, ?_⟩
    · rw [ha_eq, hi, heq]; exact Nat.le_add_right _ _
    · calc a + 2 ^ m = 2 ^ n * (j / k) + (2 ^ m * (j % k) + 2 ^ m) := by rw [ha_eq]; ring
        _ ≤ 2 ^ n * (j / k) + 2 ^ n := Nat.add_le_add_left hr_bound _
        _ = b + 2 ^ n := by rw [hi, heq]
  · right; right
    calc b + 2 ^ n = 2 ^ n * (i + 1) := by rw [hi]; ring
      _ ≤ 2 ^ n * (j / k) := Nat.mul_le_mul_left _ hgt
      _ ≤ a := by rw [ha_eq]; exact Nat.le_add_right _ _

/-- No other head lies strictly inside a free buddy. -/
theorem no_head_inside {z : Zone g} (hwf : WF z) {p c q o : Nat}
    (hp : z.page p = .free c) (hq : z.page q = .free o) (h1 : p ≤ q) (h2 : q < p + 2 ^ c) :
    q = p := by
  by_contra hne
  have := hwf.tails p c hp q (lt_of_le_of_ne h1 (Ne.symm hne)) h2
  rw [hq] at this; exact absurd this (by simp)

/-- Distinct free buddies are disjoint. -/
theorem heads_disjoint {z : Zone g} (hwf : WF z) {p c q o : Nat}
    (hp : z.page p = .free c) (hq : z.page q = .free o) (hne : q ≠ p) :
    q + 2 ^ o ≤ p ∨ p + 2 ^ c ≤ q := by
  have hpo := Nat.two_pow_pos o
  have hpc := Nat.two_pow_pos c
  rcases le_total o c with hoc | hco
  · rcases dyadic_nested_or_disjoint hoc (hwf.head_aligned q o hq) (hwf.head_aligned p c hp) with
      ⟨h1, h2⟩ | h | h
    · exact absurd (no_head_inside hwf hp hq h1 (by omega)) hne
    · exact Or.inl h
    · exact Or.inr h
  · rcases dyadic_nested_or_disjoint hco (hwf.head_aligned p c hp) (hwf.head_aligned q o hq) with
      ⟨h1, h2⟩ | h | h
    · exact absurd (no_head_inside hwf hq hp h1 (by omega)).symm hne
    · exact Or.inr h
    · exact Or.inl h

/-- A block-aligned buddy of order ≥ `pageblockOrder` touching block `b`
contains all of block `b`. -/
theorem big_buddy_covers_block {q c q' : Nat} (hc : g.pageblockOrder ≤ c)
    (hal : q % 2 ^ c = 0) (h1 : q ≤ q') (h2 : q' < q + 2 ^ c) :
    ∀ r, g.blockOf r = g.blockOf q' → q ≤ r ∧ r < q + 2 ^ c := by
  intro r hr
  have hB : 0 < g.blockPages := g.blockPages_pos
  have hdvd : g.blockPages ∣ 2 ^ c := Nat.pow_dvd_pow 2 hc
  have hdq : g.blockPages ∣ q := dvd_trans hdvd (Nat.dvd_of_mod_eq_zero hal)
  obtain ⟨lo, hlo⟩ := blockOf_range_big g hc hal h1 h2
  unfold Geometry.blockOf at hr lo hlo
  -- r / B lies in [q/B, q/B + 2^c/B)
  have hr1 : q / g.blockPages ≤ r / g.blockPages := hr ▸ lo
  have hr2 : r / g.blockPages < q / g.blockPages + 2 ^ c / g.blockPages := hr ▸ hlo
  constructor
  · calc q = q / g.blockPages * g.blockPages := (Nat.div_mul_cancel hdq).symm
      _ ≤ r / g.blockPages * g.blockPages := Nat.mul_le_mul_right _ hr1
      _ ≤ r := Nat.div_mul_le_self r _
  · have hk : 2 ^ c = 2 ^ c / g.blockPages * g.blockPages := (Nat.div_mul_cancel hdvd).symm
    calc r < (r / g.blockPages + 1) * g.blockPages := by
            rw [Nat.add_mul, Nat.one_mul]; exact Nat.lt_div_mul_add hB
      _ ≤ (q / g.blockPages + 2 ^ c / g.blockPages) * g.blockPages := Nat.mul_le_mul_right _ hr2
      _ = q / g.blockPages * g.blockPages + 2 ^ c / g.blockPages * g.blockPages := Nat.add_mul _ _ _
      _ = q + 2 ^ c := by rw [Nat.div_mul_cancel hdq, ← hk]

/-! ## Characterising `expand` and `allocate` -/

theorem expand_page_of_not {z : Zone g} {p c o : Nat} {l : MT} {q : Nat}
    (hq : ∀ k, o ≤ k → k < c → ¬ q = p + 2 ^ k) : (expand z p c o l).page q = z.page q := by
  unfold expand; simp only
  have : (List.range' o (c - o)).find? (fun k => q == p + 2 ^ k) = none := by
    rw [List.find?_eq_none]
    intro k hk
    rw [List.mem_range'_1] at hk
    simpa using hq k hk.1 (by omega)
  rw [this]

theorem expand_freeMT_of_not {z : Zone g} {p c o : Nat} {l : MT} {q : Nat}
    (hq : ∀ k, o ≤ k → k < c → ¬ q = p + 2 ^ k) : (expand z p c o l).freeMT q = z.freeMT q := by
  unfold expand; simp only
  rw [if_neg]
  simp only [List.any_eq_true, not_exists, not_and, List.mem_range'_1, beq_iff_eq]
  intro k hk; exact hq k hk.1 (by omega)

theorem expand_page_head {z : Zone g} {p c o : Nat} {l : MT} {k : Nat}
    (hk : o ≤ k) (hkc : k < c) : (expand z p c o l).page (p + 2 ^ k) = .free k := by
  unfold expand; simp only
  have hmem : k ∈ List.range' o (c - o) := List.mem_range'_1.mpr ⟨hk, by omega⟩
  rcases hfind : (List.range' o (c - o)).find? (fun k' => p + 2 ^ k == p + 2 ^ k') with _ | k'
  · exact absurd (List.find?_eq_none.mp hfind k hmem) (by simp)
  · have hk' := List.find?_some hfind
    simp only [beq_iff_eq] at hk'
    have h2 : 2 ^ k' = 2 ^ k := by omega
    obtain rfl : k' = k := Nat.pow_right_injective (le_refl 2) h2
    rfl

theorem expand_freeMT_head {z : Zone g} {p c o : Nat} {l : MT} {k : Nat}
    (hk : o ≤ k) (hkc : k < c) : (expand z p c o l).freeMT (p + 2 ^ k) = l := by
  unfold expand; simp only
  rw [if_pos]
  simp only [List.any_eq_true, List.mem_range'_1, beq_iff_eq]
  exact ⟨k, ⟨hk, by omega⟩, rfl⟩

@[simp] theorem allocate_freeMT (z : Zone g) p o mt : (allocate z p o mt).freeMT = z.freeMT := rfl

theorem allocate_page_of_not {z : Zone g} {p o : Nat} {mt : MT} {q : Nat}
    (h : ¬ (p ≤ q ∧ q < p + 2 ^ o)) : (allocate z p o mt).page q = z.page q := by
  simp [allocate, h]

/-! ## Hygiene except one head -/

/-- Hygiene for every free head other than `p` (the buddy about to be split). -/
def HygieneExcept (z : Zone g) (p : Nat) : Prop :=
  ∀ q o, z.page q = .free o → q ≠ p →
    z.freeMT q = z.label (g.blockOf q) ∧
    (g.pageblockOrder ≤ o → ∀ q', q ≤ q' → q' < q + 2 ^ o →
      z.label (g.blockOf q') = z.label (g.blockOf q))

theorem hygiene_except {z : Zone g} (hh : Hygiene z) (p : Nat) : HygieneExcept z p :=
  fun q o hq _ => ⟨hh.list_eq_label q o hq, fun ho q' h1 h2 => hh.big_buddy_uniform q o hq ho q' h1 h2⟩

/-- Core lemma: splitting the free buddy `p` (order `c`) down to `o` and handing
out `[p, p+2^o)` keeps hygiene, provided the buddy's blocks are all labelled
with the list `l` it is split onto and all *other* heads were hygienic. -/
theorem alloc_hygiene {z : Zone g} (hwf : WF z) {p c o : Nat} {l mt : MT}
    (hp : z.page p = .free c) (hoc : o ≤ c)
    (hB : ∀ q, p ≤ q → q < p + 2 ^ c → z.label (g.blockOf q) = l)
    (hC : HygieneExcept z p) :
    Hygiene (allocate (expand z p c o l) p o mt) := by
  have key : ∀ q o', (allocate (expand z p c o l) p o mt).page q = .free o' →
      (∃ k, o ≤ k ∧ k < c ∧ q = p + 2 ^ k ∧ o' = k) ∨
      (z.page q = .free o' ∧ q ≠ p) := by
    intro q o' hq
    by_cases hin : p ≤ q ∧ q < p + 2 ^ o
    · simp [allocate, hin] at hq
    · rw [allocate_page_of_not hin] at hq
      by_cases hk : ∃ k, o ≤ k ∧ k < c ∧ q = p + 2 ^ k
      · obtain ⟨k, hk1, hk2, rfl⟩ := hk
        rw [expand_page_head hk1 hk2] at hq
        left; exact ⟨k, hk1, hk2, rfl, by simpa using hq.symm⟩
      · simp only [not_exists, not_and] at hk
        rw [expand_page_of_not hk] at hq
        right
        refine ⟨hq, ?_⟩
        rintro rfl
        exact hin ⟨le_rfl, by have := Nat.two_pow_pos o; omega⟩
  constructor
  · intro q o' hq
    rcases key q o' hq with ⟨k, hk1, hk2, rfl, rfl⟩ | ⟨hz, hne⟩
    · rw [allocate_freeMT, expand_freeMT_head hk1 hk2, allocate_label, expand_label]
      have := Nat.pow_lt_pow_right (by norm_num : 1 < 2) hk2
      exact (hB _ (Nat.le_add_right _ _) (by omega)).symm
    · rw [allocate_freeMT, allocate_label, expand_label, expand_freeMT_of_not]
      · exact (hC q o' hz hne).1
      · intro k hk1 hk2 heq
        subst heq
        have h2k := Nat.two_pow_pos k
        have hkc := Nat.pow_lt_pow_right (by norm_num : 1 < 2) hk2
        have := hwf.tails p c hp (p + 2 ^ k) (by omega) (by omega)
        rw [hz] at this; exact absurd this (by simp)
  · intro q o' hq ho' q' h1 h2
    rcases key q o' hq with ⟨k, hk1, hk2, rfl, rfl⟩ | ⟨hz, hne⟩
    · simp only [allocate_label, expand_label]
      have h2k : 2 ^ o' * 2 ≤ 2 ^ c := by
        rw [← Nat.pow_succ]; exact Nat.pow_le_pow_right (by norm_num) hk2
      rw [hB q' (by omega) (by omega), hB (p + 2 ^ o') (by omega) (by omega)]
    · simp only [allocate_label, expand_label]
      exact (hC q o' hz hne).2 ho' q' h1 h2

/-- Removing frames from the free pool never breaks hygiene. -/
theorem allocate_hygiene_simple {z : Zone g} (hh : Hygiene z) (p o : Nat) (mt : MT) :
    Hygiene (allocate z p o mt) := by
  constructor
  · intro q o' hq
    by_cases hin : p ≤ q ∧ q < p + 2 ^ o
    · simp [allocate, hin] at hq
    · rw [allocate_page_of_not hin] at hq
      exact hh.list_eq_label q o' hq
  · intro q o' hq ho' q' h1 h2
    by_cases hin : p ≤ q ∧ q < p + 2 ^ o
    · simp [allocate, hin] at hq
    · rw [allocate_page_of_not hin] at hq
      exact hh.big_buddy_uniform q o' hq ho' q' h1 h2

/-- Relabelling block `b` keeps hygiene when no big buddy covers `b`. -/
theorem relabelBlock_hygiene {z : Zone g} (hh : Hygiene z) {b : Nat} {mt : MT}
    (hnb : ∀ q o, z.page q = .free o → g.pageblockOrder ≤ o →
      ∀ q', q ≤ q' → q' < q + 2 ^ o → g.blockOf q' ≠ b) :
    Hygiene (relabelBlock z b mt) := by
  constructor
  · intro q o hq
    rw [relabelBlock_page'] at hq
    rw [relabelBlock_freeMT, relabelBlock_label]
    by_cases hb : g.blockOf q = b
    · simp [hb, hq, PageState.isFree]
    · simp only [hb, false_and, if_false, ite_false]
      exact hh.list_eq_label q o hq
  · intro q o hq ho q' h1 h2
    rw [relabelBlock_page'] at hq
    rw [relabelBlock_label, relabelBlock_label]
    have hq'b := hnb q o hq ho q' h1 h2
    have hqb := hnb q o hq ho q le_rfl (by have := Nat.two_pow_pos o; omega)
    simp only [hq'b, hqb, if_false, ite_false]
    exact hh.big_buddy_uniform q o hq ho q' h1 h2

/-- A block containing a frame that is not a tail of any big buddy — a used
frame, or a head of order < `pageblockOrder` — is covered by no big buddy. -/
theorem no_big_buddy_over_used {z : Zone g} (hwf : WF z) {b r : Nat}
    (hr : g.blockOf r = b) (hused : (z.page r).isUsed = true) :
    ∀ q o, z.page q = .free o → g.pageblockOrder ≤ o →
      ∀ q', q ≤ q' → q' < q + 2 ^ o → g.blockOf q' ≠ b := by
  intro q o hq ho q' h1 h2 hb
  have hal := hwf.head_aligned q o hq
  obtain ⟨hr1, hr2⟩ := big_buddy_covers_block ho hal h1 h2 r (by rw [hr, hb])
  rcases Nat.eq_or_lt_of_le hr1 with heq | hlt
  · subst heq; rw [hq] at hused; simp [PageState.isUsed] at hused
  · have := hwf.tails q o hq r hlt hr2
    rw [this] at hused; simp [PageState.isUsed] at hused

theorem no_big_buddy_over_small_head {z : Zone g} (hwf : WF z) {b r c : Nat}
    (hr : g.blockOf r = b) (hhead : z.page r = .free c) (hc : c < g.pageblockOrder) :
    ∀ q o, z.page q = .free o → g.pageblockOrder ≤ o →
      ∀ q', q ≤ q' → q' < q + 2 ^ o → g.blockOf q' ≠ b := by
  intro q o hq ho q' h1 h2 hb
  have hal := hwf.head_aligned q o hq
  obtain ⟨hr1, hr2⟩ := big_buddy_covers_block ho hal h1 h2 r (by rw [hr, hb])
  have := no_head_inside hwf hq hhead hr1 hr2
  subst this
  rw [hq] at hhead
  have : o = c := by simpa using hhead
  omega

/-- Relabelling the blocks of a big free buddy `p` keeps hygiene for every
other head (they are disjoint from `p`'s range, hence from its blocks). -/
theorem setLabelRange_hygieneExcept {z : Zone g} (hwf : WF z) (hh : Hygiene z)
    {p c : Nat} {mt : MT} (hp : z.page p = .free c) (hc : g.pageblockOrder ≤ c) :
    HygieneExcept (setLabelRange z p c mt) p := by
  have hal := hwf.head_aligned p c hp
  have hout : ∀ q o, z.page q = .free o → q ≠ p →
      ∀ q', q ≤ q' → q' < q + 2 ^ o →
        ¬ (g.blockOf p ≤ g.blockOf q' ∧ g.blockOf q' < g.blockOf p + 2 ^ c / g.blockPages) := by
    intro q o hq hne q' h1 h2 hin
    -- q' lies in a block of p's range, hence in p's range; but q's range is disjoint
    have hB : 0 < g.blockPages := g.blockPages_pos
    have hdvd : g.blockPages ∣ 2 ^ c := Nat.pow_dvd_pow 2 hc
    have hdp : g.blockPages ∣ p := dvd_trans hdvd (Nat.dvd_of_mod_eq_zero hal)
    have hin' := hin
    unfold Geometry.blockOf at hin'
    have hq'1 : p ≤ q' := by
      calc p = p / g.blockPages * g.blockPages := (Nat.div_mul_cancel hdp).symm
        _ ≤ q' / g.blockPages * g.blockPages := Nat.mul_le_mul_right _ hin'.1
        _ ≤ q' := Nat.div_mul_le_self q' _
    have hq'2 : q' < p + 2 ^ c := by
      have hk : 2 ^ c = 2 ^ c / g.blockPages * g.blockPages := (Nat.div_mul_cancel hdvd).symm
      calc q' < (q' / g.blockPages + 1) * g.blockPages := by
              rw [Nat.add_mul, Nat.one_mul]; exact Nat.lt_div_mul_add hB
        _ ≤ (p / g.blockPages + 2 ^ c / g.blockPages) * g.blockPages := Nat.mul_le_mul_right _ hin'.2
        _ = p / g.blockPages * g.blockPages + 2 ^ c / g.blockPages * g.blockPages := Nat.add_mul _ _ _
        _ = p + 2 ^ c := by rw [Nat.div_mul_cancel hdp, ← hk]
    rcases heads_disjoint hwf hp hq hne with h | h <;> omega
  intro q o hq hne
  change z.page q = .free o at hq
  refine ⟨?_, ?_⟩
  · show z.freeMT q = (setLabelRange z p c mt).label (g.blockOf q)
    rw [setLabelRange_label, if_neg (hout q o hq hne q le_rfl (by have := Nat.two_pow_pos o; omega))]
    exact hh.list_eq_label q o hq
  · intro ho q' h1 h2
    rw [setLabelRange_label, setLabelRange_label,
      if_neg (hout q o hq hne q' h1 h2),
      if_neg (hout q o hq hne q le_rfl (by have := Nat.two_pow_pos o; omega))]
    exact hh.big_buddy_uniform q o hq ho q' h1 h2

/-! ## The allocation-side cases -/

/-- Hygiene after `__rmqueue_smallest` on list `l` from a hygienic zone. -/
theorem smallest_hygiene {z : Zone g} (hwf : WF z) (hh : Hygiene z) {p c o : Nat} {l mt : MT}
    (hsm : smallestAt z o c l p) : Hygiene (allocate (expand z p c o l) p o mt) := by
  obtain ⟨hoc, hmem, -⟩ := hsm
  rw [mem_freeList] at hmem
  exact alloc_hygiene hwf hmem.2.1 hoc
    (label_of_head hwf hh hmem.2.1 hmem.2.2 le_rfl) (hygiene_except hh p)

/-- Well-formedness only looks at frame contents. -/
theorem WF_of_page_eq {z z' : Zone g} (h : z'.page = z.page) (hwf : WF z) : WF z' := by
  obtain ⟨a, b, c, d, e⟩ := hwf
  exact ⟨by simpa [h] using a, by simpa [h] using b, by simpa [h] using c,
    by simpa [h] using d, by simpa [h] using e⟩

/-- Hygiene only looks at contents, labels and lists. -/
theorem Hygiene_of_eq {z z' : Zone g} (hp : z'.page = z.page) (hl : z'.label = z.label)
    (hf : z'.freeMT = z.freeMT) (hh : Hygiene z) : Hygiene z' := by
  obtain ⟨a, b⟩ := hh
  exact ⟨by simpa [hp, hl, hf] using a, by simpa [hp, hl] using b⟩

/-- Changing only the pcp cache keeps both properties. -/
theorem WF_pcp (z : Zone g) (l : List (Nat × Nat × MT)) (hwf : WF z) :
    WF ({ z with pcp := l } : Zone g) :=
  WF_of_page_eq (z := z) rfl hwf
theorem Hygiene_pcp (z : Zone g) (l : List (Nat × Nat × MT)) (hh : Hygiene z) :
    Hygiene ({ z with pcp := l } : Zone g) :=
  Hygiene_of_eq (z := z) rfl rfl rfl hh

/-- Handing out a whole free buddy keeps well-formedness. -/
theorem allocate_wf {z : Zone g} (hwf : WF z) {p o : Nat} {mt : MT}
    (hp : z.page p = .free o) : WF (allocate z p o mt) := by
  have hdisj : ∀ q o', z.page q = .free o' → q ≠ p →
      ∀ q', q ≤ q' → q' < q + 2 ^ o' → ¬ (p ≤ q' ∧ q' < p + 2 ^ o) := by
    intro q o' hq hne q' h1 h2 hin
    rcases heads_disjoint hwf hp hq hne with h | h <;> omega
  have hhead : ∀ q o', (allocate z p o mt).page q = .free o' → z.page q = .free o' ∧ q ≠ p := by
    intro q o' hq
    by_cases hin : p ≤ q ∧ q < p + 2 ^ o
    · simp [allocate, hin] at hq
    · rw [allocate_page_of_not hin] at hq
      refine ⟨hq, ?_⟩
      rintro rfl; exact hin ⟨le_rfl, by have := Nat.two_pow_pos o; omega⟩
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · intro q o' hq; exact hwf.head_aligned q o' (hhead q o' hq).1
  · intro q o' hq; exact hwf.head_order q o' (hhead q o' hq).1
  · intro q o' hq; exact hwf.head_in_zone q o' (hhead q o' hq).1
  · intro q o' hq q' h1 h2
    obtain ⟨hz, hne⟩ := hhead q o' hq
    rw [allocate_page_of_not (hdisj q o' hz hne q' h1.le h2)]
    exact hwf.tails q o' hz q' h1 h2
  · intro q' hq'
    by_cases hin : p ≤ q' ∧ q' < p + 2 ^ o
    · simp [allocate, hin] at hq'
    · rw [allocate_page_of_not hin] at hq'
      obtain ⟨q, o', hq, h1, h2⟩ := hwf.tail_has_head q' hq'
      have hne : q ≠ p := by
        rintro rfl; rw [hp] at hq
        have : o' = o := by simpa using hq.symm
        subst this; exact hin ⟨h1, h2⟩
      refine ⟨q, o', ?_, h1, h2⟩
      rw [allocate_page_of_not (hdisj q o' hq hne q le_rfl (by have := Nat.two_pow_pos o'; omega))]
      exact hq

/-! ## Stage 2: the merge-free path -/

/-- Converse of `blockOf_range_big`: a frame whose block is among the blocks of
a block-aligned big buddy lies in that buddy's range. -/
theorem mem_range_of_blockOf_mem {b c q : Nat} (hc : g.pageblockOrder ≤ c) (hal : b % 2 ^ c = 0)
    (hin : g.blockOf b ≤ g.blockOf q ∧ g.blockOf q < g.blockOf b + 2 ^ c / g.blockPages) :
    b ≤ q ∧ q < b + 2 ^ c := by
  have hB : 0 < g.blockPages := g.blockPages_pos
  have hdvd : g.blockPages ∣ 2 ^ c := Nat.pow_dvd_pow 2 hc
  have hdb : g.blockPages ∣ b := dvd_trans hdvd (Nat.dvd_of_mod_eq_zero hal)
  unfold Geometry.blockOf at hin
  constructor
  · calc b = b / g.blockPages * g.blockPages := (Nat.div_mul_cancel hdb).symm
      _ ≤ q / g.blockPages * g.blockPages := Nat.mul_le_mul_right _ hin.1
      _ ≤ q := Nat.div_mul_le_self q _
  · have hk : 2 ^ c = 2 ^ c / g.blockPages * g.blockPages := (Nat.div_mul_cancel hdvd).symm
    calc q < (q / g.blockPages + 1) * g.blockPages := by
            rw [Nat.add_mul, Nat.one_mul]; exact Nat.lt_div_mul_add hB
      _ ≤ (b / g.blockPages + 2 ^ c / g.blockPages) * g.blockPages := Nat.mul_le_mul_right _ hin.2
      _ = b / g.blockPages * g.blockPages + 2 ^ c / g.blockPages * g.blockPages := Nat.add_mul _ _ _
      _ = b + 2 ^ c := by rw [Nat.div_mul_cancel hdb, ← hk]

/-- Labels outside a big buddy's range are untouched by relabelling it. -/
theorem setLabelRange_label_of_not {z : Zone g} {b c q : Nat} {mt : MT}
    (hc : g.pageblockOrder ≤ c) (hal : b % 2 ^ c = 0) (hq : ¬ (b ≤ q ∧ q < b + 2 ^ c)) :
    (setLabelRange z b c mt).label (g.blockOf q) = z.label (g.blockOf q) := by
  rw [setLabelRange_label, if_neg]
  intro hin; exact hq (mem_range_of_blockOf_mem hc hal hin)

/-- Labels inside a big buddy's range after relabelling it. -/
theorem setLabelRange_label_of_mem {z : Zone g} {b c q : Nat} {mt : MT}
    (hc : g.pageblockOrder ≤ c) (hal : b % 2 ^ c = 0) (h1 : b ≤ q) (h2 : q < b + 2 ^ c) :
    (setLabelRange z b c mt).label (g.blockOf q) = mt := by
  rw [setLabelRange_label, if_pos (blockOf_range_big g hc hal h1 h2)]

/-- The buddy of an aligned buddy is its right sibling (when `p` is aligned to
the next order) or its left sibling. -/
theorem buddyOf_cases {p o : Nat} (hal : p % 2 ^ o = 0) :
    (buddyOf p o = p + 2 ^ o ∧ p % 2 ^ (o + 1) = 0) ∨
    (buddyOf p o = p - 2 ^ o ∧ 2 ^ o ≤ p ∧ (p - 2 ^ o) % 2 ^ (o + 1) = 0) := by
  unfold buddyOf
  split_ifs with h
  · exact Or.inl ⟨rfl, h⟩
  · right
    obtain ⟨j, hj⟩ : ∃ j, p = 2 ^ o * j :=
      ⟨p / 2 ^ o, (Nat.mul_div_cancel' (Nat.dvd_of_mod_eq_zero hal)).symm⟩
    have hmod : p % 2 ^ (o + 1) = 2 ^ o * (j % 2) := by
      rw [hj, Nat.pow_succ, Nat.mul_mod_mul_left]
    have hodd : j % 2 = 1 := by
      rcases Nat.mod_two_eq_zero_or_one j with h0 | h1
      · exfalso; apply h; rw [hmod, h0, Nat.mul_zero]
      · exact h1
    have hj1 : 1 ≤ j := by omega
    refine ⟨rfl, ?_, ?_⟩
    · rw [hj]; exact Nat.le_mul_of_pos_right _ hj1
    · have hsub : p - 2 ^ o = 2 ^ o * (j - 1) := by rw [hj, Nat.mul_sub_one]
      rw [hsub, Nat.pow_succ, Nat.mul_mod_mul_left]
      have : (j - 1) % 2 = 0 := by omega
      rw [this, Nat.mul_zero]

/-- Hygiene after `place`, given the labels of the placed range and hygiene
of every head outside it. -/
theorem place_hygiene {z : Zone g} {p o : Nat} {mt : MT}
    (hR2 : ∀ q, p ≤ q → q < p + 2 ^ o → z.label (g.blockOf q) = mt)
    (hR3 : ∀ q o', z.page q = .free o' → ¬ (p ≤ q ∧ q < p + 2 ^ o) →
      z.freeMT q = z.label (g.blockOf q) ∧
      (g.pageblockOrder ≤ o' → ∀ q', q ≤ q' → q' < q + 2 ^ o' →
        z.label (g.blockOf q') = z.label (g.blockOf q))) :
    Hygiene (place z p o mt) := by
  have hpos := Nat.two_pow_pos o
  have hhead : ∀ q o', (place z p o mt).page q = .free o' →
      (q = p ∧ o' = o) ∨ (z.page q = .free o' ∧ ¬ (p ≤ q ∧ q < p + 2 ^ o)) := by
    intro q o' hq
    by_cases h1 : q = p
    · left; refine ⟨h1, ?_⟩
      simp [place, h1] at hq
      first | exact hq.symm | exact (PageState.free.inj hq).symm
    · right
      by_cases h2 : p < q ∧ q < p + 2 ^ o
      · simp [place, h1, h2] at hq
      · have hpq : (place z p o mt).page q = z.page q := by simp [place, h1, h2]
        rw [hpq] at hq
        exact ⟨hq, fun hin => h2 ⟨lt_of_le_of_ne hin.1 (Ne.symm h1), hin.2⟩⟩
  constructor
  · intro q o' hq
    show Function.update z.freeMT p mt q = z.label (g.blockOf q)
    rcases hhead q o' hq with ⟨hqp, -⟩ | ⟨hz, hout⟩
    · rw [hqp, Function.update_self]; exact (hR2 p le_rfl (by omega)).symm
    · have hne : q ≠ p := by rintro rfl; exact hout ⟨le_rfl, by omega⟩
      rw [Function.update_of_ne hne]; exact (hR3 q o' hz hout).1
  · intro q o' hq ho' q' h1 h2
    show z.label (g.blockOf q') = z.label (g.blockOf q)
    rcases hhead q o' hq with ⟨hqp, hoo⟩ | ⟨hz, hout⟩
    · rw [hqp] at h1 h2 ⊢; rw [hoo] at h2
      rw [hR2 q' h1 h2, hR2 p le_rfl (by omega)]
    · exact (hR3 q o' hz hout).2 ho' q' h1 h2

/-- The merge loop keeps hygiene: generalised invariant over the range being
freed (`R2`: its blocks are labelled `mt`; `R3`: every head outside it is
hygienic). -/
theorem freeOne_hygiene_gen (n : Nat) : ∀ (o : Nat), g.maxOrder - o = n →
    ∀ (z : Zone g) (p : Nat) (mt : MT),
    WF z → p % 2 ^ o = 0 → p + 2 ^ o ≤ g.nrPages → o ≤ g.maxOrder →
    (∀ q, p ≤ q → q < p + 2 ^ o → z.label (g.blockOf q) = mt) →
    (∀ q o', z.page q = .free o' → ¬ (p ≤ q ∧ q < p + 2 ^ o) →
      z.freeMT q = z.label (g.blockOf q) ∧
      (g.pageblockOrder ≤ o' → ∀ q', q ≤ q' → q' < q + 2 ^ o' →
        z.label (g.blockOf q') = z.label (g.blockOf q))) →
    Hygiene (freeOne z p o mt) := by
  induction n using Nat.strong_induction_on with
  | _ n ih =>
  intro o hn z p mt hwf hal hin ho hR2 hR3
  rw [freeOne]
  by_cases hlt : o < g.maxOrder
  · rw [dif_pos hlt]
    by_cases hstop : mergeRefused z p o mt
    · rw [if_pos hstop]; exact place_hygiene hR2 hR3
    rw [if_neg hstop]
    set b := buddyOf p o with hbdef
    have hpos := Nat.two_pow_pos o
    have h2o : 2 ^ (o + 1) = 2 ^ o + 2 ^ o := by rw [Nat.pow_succ]; ring
    -- geometry of the sibling pair
    obtain ⟨lo, hlo_eq, hlo_al, hsib_iff, halb, hdisj⟩ : ∃ lo, min p b = lo ∧ lo % 2 ^ (o + 1) = 0 ∧
        (∀ q, (p ≤ q ∧ q < p + 2 ^ o) ∨ (b ≤ q ∧ q < b + 2 ^ o) ↔ lo ≤ q ∧ q < lo + 2 ^ (o + 1)) ∧
        b % 2 ^ o = 0 ∧ (b + 2 ^ o ≤ p ∨ p + 2 ^ o ≤ b) := by
      rcases buddyOf_cases hal with ⟨hb, halp⟩ | ⟨hb, hle, halb⟩
      · rw [← hbdef] at hb
        refine ⟨p, ?_, halp, ?_, ?_, Or.inr (by rw [hb])⟩
        · rw [hb]; exact min_eq_left (Nat.le_add_right _ _)
        · intro q; rw [hb]; omega
        · rw [hb]; exact Nat.mod_eq_zero_of_dvd (dvd_add (Nat.dvd_of_mod_eq_zero hal) dvd_rfl)
      · rw [← hbdef] at hb
        have halb' : b % 2 ^ (o + 1) = 0 := by rw [hb]; exact halb
        refine ⟨b, ?_, halb', ?_, ?_, Or.inl (by rw [hb]; omega)⟩
        · rw [hb]; exact min_eq_right (Nat.sub_le _ _)
        · intro q; rw [hb]; omega
        · exact aligned_of_le (Nat.le_succ o) halb'
    by_cases hbud : z.page b = .free o ∧ b + 2 ^ o ≤ g.nrPages
    · rw [if_pos hbud, hlo_eq]
      obtain ⟨hbfree, hbin⟩ := hbud
      have hbout : ¬ (p ≤ b ∧ b < p + 2 ^ o) := by omega
      have hbmt_def : buddyMtOf z p o mt = if g.pageblockOrder ≤ o then z.label (g.blockOf b) else mt := by
        unfold buddyMtOf; rw [← hbdef]
      by_cases hrel : buddyMtOf z p o mt ≠ mt
      · rw [if_pos hrel]
        have hcross : g.pageblockOrder ≤ o := by
          by_contra hnc; exact hrel (by rw [hbmt_def, if_neg hnc])
        have hbmt : z.label (g.blockOf b) ≠ mt := by
          intro h; exact hrel (by rw [hbmt_def, if_pos hcross, h])
        refine ih (g.maxOrder - (o + 1)) (by omega) (o + 1) rfl _ _ mt
          (WF_of_page_eq (z := z) rfl hwf) hlo_al (by omega) hlt ?_ ?_
        · intro q h1 h2
          rcases (hsib_iff q).mpr ⟨h1, h2⟩ with hq | hq
          · rw [setLabelRange_label_of_not hcross halb (by omega)]; exact hR2 q hq.1 hq.2
          · exact setLabelRange_label_of_mem hcross halb hq.1 hq.2
        · intro q o' hq hout
          change z.page q = .free o' at hq
          have hout' : ¬ (p ≤ q ∧ q < p + 2 ^ o) := fun h => hout ((hsib_iff q).mp (Or.inl h))
          have hne : q ≠ b := fun h => hout ((hsib_iff q).mp (Or.inr (by rw [h]; omega)))
          have hdq := heads_disjoint hwf hbfree hq hne
          have hpo' := Nat.two_pow_pos o'
          have hqout : ∀ q', q ≤ q' → q' < q + 2 ^ o' → ¬ (b ≤ q' ∧ q' < b + 2 ^ o) := by
            intro q' h1 h2 hin; omega
          obtain ⟨hl, hu⟩ := hR3 q o' hq hout'
          refine ⟨?_, ?_⟩
          · show z.freeMT q = _
            rw [setLabelRange_label_of_not hcross halb (hqout q le_rfl (by omega))]
            exact hl
          · intro ho' q' h1 h2
            rw [setLabelRange_label_of_not hcross halb (hqout q' h1 h2),
              setLabelRange_label_of_not hcross halb (hqout q le_rfl (by omega))]
            exact hu ho' q' h1 h2
      · rw [if_neg hrel]
        simp only [not_not] at hrel
        have hbl : ∀ q, b ≤ q → q < b + 2 ^ o → z.label (g.blockOf q) = mt := by
          intro q h1 h2
          by_cases hcross : g.pageblockOrder ≤ o
          · have hbmt : z.label (g.blockOf b) = mt := by
              rw [hbmt_def, if_pos hcross] at hrel; exact hrel
            rw [(hR3 b o hbfree hbout).2 hcross q h1 h2]; exact hbmt
          · have hlo_le : o + 1 ≤ g.pageblockOrder := by omega
            have hq := (hsib_iff q).mp (Or.inr ⟨h1, h2⟩)
            have hp := (hsib_iff p).mp (Or.inl ⟨le_rfl, by omega⟩)
            rw [blockOf_eq_within g hlo_le hlo_al hq.1 hq.2,
              ← blockOf_eq_within g hlo_le hlo_al hp.1 hp.2]
            exact hR2 p le_rfl (by omega)
        refine ih (g.maxOrder - (o + 1)) (by omega) (o + 1) rfl _ _ mt hwf hlo_al (by omega) hlt ?_ ?_
        · intro q h1 h2
          rcases (hsib_iff q).mpr ⟨h1, h2⟩ with hq | hq
          · exact hR2 q hq.1 hq.2
          · exact hbl q hq.1 hq.2
        · intro q o' hq hout
          exact hR3 q o' hq (fun h => hout ((hsib_iff q).mp (Or.inl h)))
    · rw [if_neg hbud]; exact place_hygiene hR2 hR3
  · rw [dif_neg hlt]
    exact place_hygiene hR2 hR3

/-- Hygiene after `__free_one_page` of a range that was one allocation. -/
theorem freeOne_hygiene {z : Zone g} (hwf : WF z) (hh : Hygiene z) {p o : Nat}
    (hused : ∀ q, p ≤ q → q < p + 2 ^ o → (z.page q).isUsed = true)
    (hal : p % 2 ^ o = 0) (hin : p + 2 ^ o ≤ g.nrPages) (ho : o ≤ g.maxOrder)
    (hlab : ∀ q, p ≤ q → q < p + 2 ^ o → z.label (g.blockOf q) = z.label (g.blockOf p)) :
    Hygiene (freeOne z p o (z.label (g.blockOf p))) :=
  freeOne_hygiene_gen _ o rfl z p _ hwf hal hin ho hlab
    (fun q o' hq _ => ⟨hh.list_eq_label q o' hq, fun ho' q' h1 h2 => hh.big_buddy_uniform q o' hq ho' q' h1 h2⟩)

/-- **Freelist hygiene is an invariant of the v7.3 step relation.** -/
theorem hygiene_invariant {fl : AllocFlags} {z z' : Zone g} {e : Event}
    (hwf : WF z) (hh : Hygiene z) (hs : Step fl z e z') : Hygiene z' := by
  induction hs with
  | smallest hsm => exact smallest_hygiene hwf hh hsm
  | fromReserve _ hsm => exact smallest_hygiene hwf hh hsm
  | claimBig _ hmin _ hc _ _ hmem =>
    rw [mem_freeList] at hmem
    have hoc := le_trans (le_claimMinOrder g _ fl) hmin
    have hal := hwf.head_aligned _ _ hmem.2.1
    refine alloc_hygiene ?_ ?_ hoc ?_ ?_
    · exact WF_of_page_eq (z := z) rfl hwf
    · exact hmem.2.1
    · intro q h1 h2
      have := blockOf_range_big g hc hal h1 h2
      simp only [setLabelRange_label, this, and_self, ite_true]
    · exact setLabelRange_hygieneExcept hwf hh hmem.2.1 hc
  | claimBlock _ _ hc _ _ hmem _ hsm =>
    rw [mem_freeList] at hmem
    refine smallest_hygiene ?_
      (relabelBlock_hygiene hh (no_big_buddy_over_small_head hwf rfl hmem.2.1 hc)) hsm
    exact WF_of_page_eq (z := z) (by simp) hwf
  | steal _ _ hoc _ hmem _ =>
    rw [mem_freeList] at hmem
    exact alloc_hygiene hwf hmem.2.1 hoc
      (label_of_head hwf hh hmem.2.1 hmem.2.2 le_rfl) (hygiene_except hh _)
  | freeDirect hused hal hin ho hlab => exact freeOne_hygiene hwf hh hused hal hin ho hlab
  | pcpPut _ _ _ _ => exact Hygiene_pcp _ _ hh
  | pcpBulk _ _ ih => exact Hygiene_pcp _ _ ih
  | pcpDrain _ hused hal hin ho hlab =>
    exact freeOne_hygiene (WF_pcp _ _ hwf) (Hygiene_pcp _ _ hh) hused hal hin ho hlab
  | pcpAlloc _ => exact allocate_hygiene_simple (Hygiene_pcp _ _ hh) _ _ _
  | migrate hmov ha hd hlabd =>
    rename_i a d
    have hwf2 := allocate_wf hwf hd (mt := .movable)
    have hh2 := allocate_hygiene_simple hh d 0 .movable
    have hne : a ≠ d := by
      rintro rfl; rw [hd] at hmov; simp [PageState.isMovableContent] at hmov
    refine freeOne_hygiene hwf2 hh2 ?_ (Nat.mod_one _) (by simp; omega) (Nat.zero_le _) ?_
    · intro q h1 h2
      have hq : q = a := by simp at h2; omega
      rw [hq, allocate_page_of_not (by intro h; simp at h; omega)]
      cases hmv : z.page a <;> simp_all [PageState.isMovableContent, PageState.isUsed]
    · intro q h1 h2
      have hq : q = a := by simp at h2; omega
      rw [hq]
  | reserveHA _ _ hq hused => exact relabelBlock_hygiene hh (no_big_buddy_over_used hwf hq hused)
  | unreserveHA _ _ hpb hp hc => exact relabelBlock_hygiene hh (no_big_buddy_over_small_head hwf hpb hp hc)
  | unreserveHABig hfm hpcp hp hc =>
    rename_i p c mt
    have hal := hwf.head_aligned _ _ hp
    have hex := setLabelRange_hygieneExcept hwf hh hp hc (mt := mt)
    have hcov : ∀ q', p ≤ q' → q' < p + 2 ^ c →
        (setLabelRange z p c mt).label (g.blockOf q') = mt := by
      intro q' h1 h2
      have := blockOf_range_big g hc hal h1 h2
      simp only [setLabelRange_label, this, and_self, ite_true]
    have hpos := Nat.two_pow_pos c
    constructor
    · intro q o hq
      change z.page q = .free o at hq
      show Function.update z.freeMT p mt q = (setLabelRange z p c mt).label (g.blockOf q)
      by_cases hqp : q = p
      · rw [hqp, Function.update_self, hcov p le_rfl (by omega)]
      · rw [Function.update_of_ne hqp]
        exact (hex q o hq hqp).1
    · intro q o hq ho q' h1 h2
      change z.page q = .free o at hq
      show (setLabelRange z p c mt).label (g.blockOf q') = (setLabelRange z p c mt).label (g.blockOf q)
      by_cases hqp : q = p
      · rw [hqp] at hq h1 h2 ⊢
        rw [hp] at hq
        have hoc : c = o := by simpa using hq
        rw [← hoc] at h2
        rw [hcov q' h1 h2, hcov p le_rfl (by omega)]
      · exact (hex q o hq hqp).2 ho q' h1 h2

end Linux
end MMSpecs
