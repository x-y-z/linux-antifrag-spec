# Independent review by Codex, 2026-11-03

Raw output of four read-only passes of the Codex CLI (`codex exec --sandbox read-only`, codex-cli 0.155.1,
default model of `~/.codex/config.toml`) over this repository at commit e428a8a, driven from a Claude Code session.
One file per pass, unedited; the prompt that produced each is beside it. `triage.md` is the author's verdict on
every issue, with what was checked and what was done.

| pass | scope | file |
|---|---|---|
| A | claims vs evidence: `15`, `00`, `04` §9, tables of `07`–`14`, raw results | `pass-a-claims-vs-evidence.md` (14 issues) |
| B | proofs vs prose: the Lean files against `15` §3, `00` proof status, `10`, `04`, `11`/`12` counter mappings | `pass-b-proofs-vs-prose.md` (11 issues) |
| C | kernel patches `steer-oct2026`, `steer-r5`, `steer-wm`, `probe-debug` (read, not built) | `pass-c-kernel-patches.md` (13 issues) |
| D | methodology: suite, aging mix, probe redefinition, residue analysis, upstream reading | `pass-d-methodology.md` (11 issues) |

`lean-axioms-2026-11-03.txt`: `#print axioms` of the cited theorems after a clean `lake build` (3147 jobs), run by the
author and handed to pass B (the sandbox cannot write build artefacts). The one error line is a wrong name in the
query file (`MMSpecs.Linux.hygiene_invariant` is the theorem); every other theorem depends on `propext`,
`Classical.choice`, `Quot.sound` only.
