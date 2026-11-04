/-
# Spec 1, pcp layer — the stale-list-index hazard of research report §D.14 as a counter-model

A page parked on a per-cpu list carries the migratetype of the list it was put on, derived
from its block's label *at free time* (`Linux.Step.pcpPut`: `pcpListType (label (blockOf p))`).
Conversions that do not look at pcp contents — the HIGHATOMIC reserve and unreserve, isolation,
the October "convert any movable block" claims of partly used blocks — relabel the block
underneath it.  The drain re-reads the label (`pcpDrain`), so the zone lists stay hygienic
(`LinuxHygiene.hygiene_invariant` covers it), but the *allocation* path hands the page out by
the list it sits on (`pcpAlloc`: a request of type `lmt` is served from list `lmt`, whatever
the block label is now).  That is the hazard: a non-movable request served from a stale
entry lands in a block that is now labelled MOVABLE — a polluted block, through the one path
`Linux.nofragment_alloc_label` excludes by hypothesis, and under `ALLOC_NOFRAGMENT`.

`pcp_stale_can_pollute` is the three-step witness on the two-block zone of
`Linux.steal_can_pollute`: block 0 full of unmovable content, block 1 labelled UNMOVABLE with
one frame on the UNMOVABLE pcp list (its content movable — e.g. page cache that a steal once
put there — so nothing is pinned yet) and one free frame.  `reserveHA` converts block 1 to
HIGHATOMIC, `unreserveHA` to MOVABLE for a movable request; the zone is well-formed, hygienic,
with consistent pcp lists and no polluted block throughout (`PcpOK` and `Hygiene` are the
invariants of `LinuxReach`); then `pcpAlloc` serves an UNMOVABLE request from the stale entry
and block 1 is polluted.  The entry's list type (`unmovable`) against the block's label
(`movable`) after step 2 is the stale index itself (`stale_index`).

What this says for the model of `findings/04` §8 item 3: the hazard needs no owner on the pcp
entry — the list type *is* the stale index, and the current `Zone.pcp` carries it.  A
per-cpu ownership layer (Weiner, `Patchsets.PcpOwnership`) would add the merge pass that
merges under that index; in this model the merge is `freeOne` at drain time, which re-reads
the label, so the hazard here is confined to the allocation path.  Closing it in the kernel is
either a drain before conversion (`drain_all_pages`, as isolation does) or a label re-check in
`__rmqueue_pcplist` — which is what `PcpOK` leaves to be stated: the invariant does not say
`lmt = label (blockOf p)` for pcp entries, because the kernel does not keep it.
-/
import MMSpecs.LinuxReach

namespace MMSpecs
namespace Linux

open Zone

/-- Block 0 (frames 0, 1): unmovable content.  Block 1 (frames 2, 3): labelled UNMOVABLE,
frame 2 on the UNMOVABLE pcp list with movable content, frame 3 a free order-0 head on the
UNMOVABLE free list. -/
def zP : Zone gW where
  page := fun p => if p < 2 then .used .unmovable else if p = 2 then .used .movable
    else if p = 3 then .free 0 else .used .unmovable
  label := fun _ => .unmovable
  freeMT := fun _ => .unmovable
  pcp := [(2, 0, .unmovable)]

theorem zP_page_free {p o : Nat} (h : zP.page p = .free o) : o = 0 ∧ p = 3 := by
  simp only [zP] at h
  split_ifs at h with h1 h2 h3
  simp only [PageState.free.injEq] at h
  omega

theorem zP_no_tail (q : Nat) : zP.page q ≠ .tail := by
  simp only [zP]; split_ifs <;> simp

theorem zP_wf : WF zP := by
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · intro p o h; obtain ⟨rfl, rfl⟩ := zP_page_free h; simp
  · intro p o h; obtain ⟨rfl, -⟩ := zP_page_free h; simp [gW]
  · intro p o h; obtain ⟨rfl, rfl⟩ := zP_page_free h
    simp [gW, Geometry.nrPages, Geometry.blockPages]
  · intro p o h q hpq hq; obtain ⟨rfl, rfl⟩ := zP_page_free h; simp at hq; omega
  · intro q h; exact absurd h (zP_no_tail q)

theorem zP_hygiene : Hygiene zP := by
  refine ⟨?_, ?_⟩
  · intro p o h; rfl
  · intro p o h ho; obtain ⟨rfl, -⟩ := zP_page_free h; simp [gW] at ho

theorem zP_pcpOK : PcpOK zP := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro e he q h1 h2
    simp only [zP, List.mem_singleton] at he
    subst he
    simp only at h1 h2
    have : q = 2 := by omega
    subst this; rfl
  · intro e he; simp only [zP, List.mem_singleton] at he; subst he; rfl
  · intro e he; simp only [zP, List.mem_singleton] at he; subst he
    simp [gW, Geometry.nrPages, Geometry.blockPages]
  · simp [zP]

theorem zP_clean : zP.nrPolluted = 0 := by decide

/-- After `reserve_highatomic_pageblock` on block 1. -/
def zP1 : Zone gW := relabelBlock zP 1 .highatomic
/-- After `unreserve_highatomic_pageblock` hands block 1 to a movable request. -/
def zP2 : Zone gW := relabelBlock zP1 1 .movable
/-- After an UNMOVABLE request is served from the stale pcp entry. -/
def zP3 : Zone gW := allocate { zP2 with pcp := zP2.pcp.erase (2, 0, .unmovable) } 2 0 .unmovable

theorem step1 : Step AllocFlags.defragMode zP (.reserveHA 1) zP1 :=
  Step.reserveHA (b := 1) (q := 2) (by decide) (by decide) (by decide) (by decide)

theorem step2 : Step AllocFlags.defragMode zP1 (.unreserveHA 1 .movable) zP2 :=
  Step.unreserveHA (b := 1) (p := 3) (c := 0) (by decide) (by decide) (by decide) (by decide)
    (by decide)

theorem step3 : Step AllocFlags.defragMode zP2 (.alloc 2 0 .unmovable) zP3 :=
  Step.pcpAlloc (by decide)

/-- **The stale index**: after the conversion, frame 2 sits on the UNMOVABLE pcp list inside a
block labelled MOVABLE. -/
theorem stale_index :
    (2, 0, MT.unmovable) ∈ zP2.pcp ∧ zP2.label (gW.blockOf 2) = .movable := by
  constructor
  · decide
  · decide

theorem zP2_clean : zP2.nrPolluted = 0 := by decide

theorem zP3_polluted : 0 < zP3.nrPolluted := by decide

theorem zP3_label : zP3.label (gW.blockOf 2) = .movable := by decide

/-- **The pcp stale-index hazard (research report §D.14)**: from a well-formed, hygienic state
with consistent pcp lists and no polluted block, under `ALLOC_NOFRAGMENT`, a HIGHATOMIC
reserve/unreserve pair relabels a block under a page on the UNMOVABLE pcp list, and the next
UNMOVABLE request served from that list lands in the MOVABLE-labelled block: the block is now
polluted, by an `alloc` step that `nofragment_alloc_label` excludes only by its pcp hypothesis.
The conversion itself pollutes nothing (`zP2_clean`); the allocation does. -/
theorem pcp_stale_can_pollute :
    ∃ (z z₂ z₃ : Zone gW),
      WF z ∧ Hygiene z ∧ PcpOK z ∧ z.nrPolluted = 0 ∧
      Steps AllocFlags.defragMode z z₂ ∧ z₂.nrPolluted = 0 ∧
      Step AllocFlags.defragMode z₂ (.alloc 2 0 .unmovable) z₃ ∧
      z₃.label (gW.blockOf 2) = .movable ∧ 0 < z₃.nrPolluted :=
  ⟨zP, zP2, zP3, zP_wf, zP_hygiene, zP_pcpOK, zP_clean,
    Steps.tail (Steps.tail (Steps.refl _) step1) step2, zP2_clean, step3, zP3_label, zP3_polluted⟩

/-- The three states keep the trace-level invariants, so the hazard is not an artefact of a
malformed state: `WF`, `PcpOK` and `Hygiene` hold at `zP3` by `reachable_wf_hygiene`. -/
theorem zP3_invariants : WF zP3 ∧ PcpOK zP3 ∧ Hygiene zP3 :=
  reachable_wf_hygiene zP_wf zP_pcpOK zP_hygiene
    (Steps.tail (Steps.tail (Steps.tail (Steps.refl _) step1) step2) step3)

end Linux
end MMSpecs
