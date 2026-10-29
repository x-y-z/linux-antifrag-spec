# MM-specs — formal specifications for Linux memory anti-fragmentation

Goal: understand, specify and ultimately improve how the Linux page allocator
keeps physical memory defragmentable in the presence of **unmovable pages**
(slab, page tables, network buffers, driver memory), so that 2 MB and 1 GB
contiguous ranges stay allocatable after weeks of uptime.

Three sources are brought together:

1. **Linux v7.3 as it is** — grouping by mobility, block claiming vs. stealing,
   `defrag_mode`, HIGHATOMIC reserves, per-cpu lists, compaction
   (`specs/MMSpecs/MMSpecs/Linux.lean`, `findings/01-linux-v7.3-model.md`).
2. **Martin Farach-Colton et al.** — file-system aging (BetrFS, FAST'15/'17,
   HotStorage'19, 2024) and the algorithmic line on packed-memory arrays,
   contiguous objects, cost-oblivious and memory reallocation
   (`research/farach-colton-antifragmentation.md`, `MMSpecs/FarachColton.lean`,
   `findings/03-farach-colton-mapping.md`).
3. **The 2026 linux-mm patchsets** — Johannes Weiner's per-cpu pageblock buddy
   allocator and defrag_mode fixes, Rik van Riel's 1 GB superpageblock /
   GigaBlocks series and the "keep non-movable pages out of movable pageblocks"
   RFC, found and read through a local semcode index of the entire linux-mm
   archive (`research/linux-mm-patchsets.md`, `MMSpecs/Patchsets.lean`,
   `findings/02-patchsets.md`).

Out of these, `findings/04-proposed-algorithm.md` describes a general
region-based anti-fragmentation algorithm with eBPF policy hooks, and
`MMSpecs/Proposal.lean` proves that its central guarantee holds for every
policy that respects a small admissibility contract.
`findings/05-experiments.md` and `research/workloads.md` set out how to measure
it (DCPerf, mmtests, a quick in-VM regression suite, an aging run).

## Layout

| path | content |
|---|---|
| `research/` | literature and mailing-list reports written by research passes; `papers/` (PDFs), `mail/` (lore threads) |
| `specs/MMSpecs/` | Lean 4 + Mathlib project. `lake build` checks everything |
| `findings/` | discoveries, the model-to-kernel mapping, the proposal, the experiment plan |

## Lean project

```
cd specs/MMSpecs && lake exe cache get && lake build
```
Modules: `Basic` (zone / pageblock model, hygiene invariant, fragmentation
indices), `Linux` (v7.3 step relation and properties), `LinuxHygiene` (proof
that hygiene is an invariant of every step), `FarachColton` (P1–P8 models),
`Patchsets` (type-follows-content, pcp ownership, superpageblocks, bin model
with the proved taint bound), `Proposal` (policy-parametric guarantee).  The only
`sorry`s are theorems imported from papers, tagged `PAPER:`; proof status is
listed in `findings/00-overview.md`.

## Tooling used

* `semcode` (facebookexperimental) with the linux-mm lore archive indexed into
  `~/workspace1/semcode_db` (604k emails, 1997–2026-10-28):
  `semcode -d ~/workspace1/semcode_db -q "lore -f riel -s pageblock --since 2026-01-01"`.
* Kernel source `~/workspace1/repos/linux` (v7.3); QEMU arm64 dev VM in
  `~/workspace1/qemu-img`.
