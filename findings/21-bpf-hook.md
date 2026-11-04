# 21 — The eBPF hook surface: the policy in a `struct_ops` program, admissibility in the kernel

Date: 2026-11-04. Kernel: v7.3 + `steer-wm` patches 1–12 + the `steer-bpf` series (patch 13 onwards,
`experiments/quick-suite/kernels/steer-bpf/`; worktree `/raid/ziy/src/linux-steer-bpf`, build
`/raid/ziy/build/linux-steer-bpf`, BTF on, arm stem `steerbpf`). Programs and loader:
`experiments/quick-suite/bpf/`. Proposal: `findings/04` §4 (the four hooks), obligations: `findings/10` §2
(`Complete`) and §3b (i)–(iii), index: `findings/12`, production form: `findings/14` §5.1, Lean:
`specs/MMSpecs/MMSpecs/Proposal.lean` (`Policy`, `Admissible`, `taint_bound_policy`, `refuse_admissible`).
Status of the sections: §1 is the design, written before the code; §2 what was built; §3 the verification;
§4 the cost; §5 what the surface does not cover and what the Lean `Policy` would have to become.

## 1. Design

### 1.1 What the series says the policy object must look like

`04` §4 proposed four callbacks: `pick_tainted`, `pick_fresh`, `may_open_region`, `evacuate_priority`. The
prototype series (`07`–`14`) decided three things about them:

* **Every decision the kernel makes today is a choice among candidates the index already enumerates.**
  Rule 3 of the steered claim (`12` §1) picks *the most-tainted region with a free buddy of the order*; the
  fresh rule picks *the highest clean region with a buddy and ≥ r whole free blocks*; the movable pick (`11`,
  `14`) picks *the lowest clean region, else the tainted region with the most whole free blocks, among the
  regions whose reserve the allocation leaves intact*; kcompactd's watermark pass picks *the tainted region
  with the most fragments, else the clean one* (`14` §2). Each is "order a list, or refuse". None invents a
  region the index does not list. That is what makes a hook possible without weakening the theorem: the
  kernel builds the list, the program returns a position in it or refuses (`Proposal.Admissible`, closed
  under choice by `admissible_choice`, refusal always allowed by `refuse_admissible`).
* **`may_open_region` is not a separate decision.** In the series the only question "may a clean region be
  opened for this request" ever got was the fresh rule's (open the highest clean region with ≥ r blocks,
  else refuse under R4, `14` §8), and the request's class is available at that point. Refusing in the
  clean-side pick *is* `may_open_region = false`; the gfp shape the proposal wanted to key on is in the
  context (§1.3). The callback is folded into `pick_clean`.
* **The movable side needs a pick the proposal did not have, and the compaction *target* needs none.**
  R5 (`11`) made the movable allocation a placement decision too: when the list head lies in a tainted region
  below its reserve the kernel chooses another region; which one is policy (clean first, or fill a tainted
  region's spare capacity first). Compaction *targets* (`steer_compact_target_ok`, patch 8) are a pure
  admissibility check — a migration target in a tainted region below r is refused whatever any policy says —
  so they get no hook. kcompactd's *choice of region to compact* is a policy (the `evacuate_priority` of the
  proposal, in the intra-region form patch 10 built) and gets one.

So the type has four callbacks, named for what they order:

```c
struct steer_policy_ops {
	int (*pick_tainted)(struct steer_policy_ctx *ctx, struct zone *zone);
	int (*pick_clean)(struct steer_policy_ctx *ctx, struct zone *zone);
	int (*pick_movable)(struct steer_policy_ctx *ctx, struct zone *zone);
	int (*pick_compact)(struct steer_policy_ctx *ctx, struct zone *zone);
	char name[16];
};
```

registered as a BPF `struct_ops` type (`register_bpf_struct_ops(&bpf_steer_policy_ops, steer_policy_ops)`,
the pattern of `fs/binfmt_misc_bpf.c` in this tree). One instance is attached at a time (`reg` refuses a
second); detaching restores the built-in. A callback left NULL by the program falls back to the built-in
for that callback alone, so a program may replace one decision and keep the others.

### 1.2 Return contract

Every callback returns an **index into `ctx->cands[]`** (0 ≤ i < `ctx->ncands`) or `STEER_POLICY_REFUSE`
(−1). Any other value — and a program that cannot run — is an error: the kernel counts it (`bpf_bad_return`)
and **uses the built-in choice for that call**, exactly as if no program were attached. The program never
names a page, only a region; the kernel finds the region's buddy on the free list (`steer_walk`, pack
preference and all) and keeps the walk-miss handling of patch 12 (R4: refuse rather than take the head
blind). What refusal means per callback:

| callback | candidates (built by the kernel from `zone->steer_free`, `steer_nm`, `steer_free_blocks`) | refuse means |
|---|---|---|
| `pick_tainted` | the tainted regions (`steer_nm[r] > 0`) with a free buddy of (`list_mt`, `order`), in ascending region order | no buddy from this list at this order for this request; the claim loop moves on (lower order / steal / next zone / reclaim). A clean region is *not* opened in its place (§1.4) |
| `pick_clean` | the clean regions (`steer_nm[r] == 0`) with a free buddy of (`list_mt`, `order`) and ≥ r whole free blocks | do not open a region: `nm_refused_strict`-style refusal (the R4 outcome of patch 12), the request moves on |
| `pick_movable` | the regions with a free Movable buddy of `order` that a movable request may split: clean, or tainted and keeping ≥ r whole free blocks after the split (`steer_mov_ok`) | the strict refusal of patch 9 (`mov_refused_strict`): the request fails in this zone; OOM / no-watermark requests override as in patch 11 |
| `pick_compact` | the regions with ≥ 1 pageblock of free fragments and not deferred | kcompactd backs off for the zone as if no region qualified |

`pick_tainted` and `pick_clean` are the two halves of `Proposal.canonical`: the kernel decides *which half*
applies (§1.4), the program decides *within* the half. `pick_movable` chooses under obligation (i),
`pick_compact` is liveness only (`14` §2, `10` §3b: evacuation and compaction keep every invariant).

### 1.3 What each callback receives

The context is one struct, filled under `zone->lock` from the index and the per-region counters, so that
the program sees the *whole* per-region state (the `Complete` observation of `10` §2 and more) together with
the admissible subset it may choose from:

```c
struct steer_policy_ctx {
	u8  kind;		/* STEER_PICK_TAINTED / CLEAN / MOVABLE / COMPACT */
	u8  migratetype;	/* the request's migratetype (UNMOVABLE / RECLAIMABLE / MOVABLE) */
	u8  list_mt;		/* the free list the candidates' buddies are on (fallback_mt; MOVABLE for pick_movable) */
	u8  head_region;	/* pick_movable: region of the list head the allocator would take, 0xff if none */
	u16 order;		/* order of the buddy the pick is for (the free list's order) */
	u16 req_order;		/* order the caller asked for (≤ order) */
	u32 alloc_flags;	/* ALLOC_* of the request: NOFRAGMENT, OOM, NO_WATERMARKS, NON_BLOCK, MIN_RESERVE, HIGHATOMIC, KSWAPD, STEER_NM */
	u32 reserve;		/* r, whole pageblocks per tainted region (vm.steer_reserve) */
	u32 wm_blocks;		/* vm.steer_wm_blocks */
	u32 nid, zone_idx;	/* which zone */
	u32 nregions;		/* 1 GiB regions of the zone; region r below is zone-relative, absolute = first_region + r */
	u32 first_region;
	u32 ncands;
	u8  cands[STEER_MAX_REGIONS];		/* the admissible regions, ascending */
	u32 nm[STEER_MAX_REGIONS];		/* taint: non-movable-labelled pageblocks per region (steer_nm) */
	u32 free_blocks[STEER_MAX_REGIONS];	/* whole free pageblocks per region (steer_free_blocks) */
	u32 free_pages[STEER_MAX_REGIONS];	/* free pages per region (steer_free_pages) */
	u32 free_at_order[STEER_MAX_REGIONS];	/* the index row the candidates came from: free buddies of (list_mt, order) per region */
};
```

plus the `struct zone *` itself (a trusted BTF pointer: the program may read any field, and a kfunc
`bpf_steer_free_buddies(zone, region, migratetype, order)` returns any other cell of the index for policies
that want the full per-order picture; everything is read under the same lock the kernel holds, so it is
consistent). Not in the context, because the claim site does not have it: the caller's `gfp_mask` and
allocation site (`__rmqueue()` receives `alloc_flags` only, and a pcp refill batches many callers' requests
into one `rmqueue_bulk()` call — §5). The verifier does not allow variable-offset reads through a BTF
pointer, so a program copies the context into a per-CPU scratch map with one `bpf_probe_read_kernel()`
(≈ 1.1 KB) and indexes the copy; the two small headers it needs first are read directly.

### 1.4 What the kernel enforces regardless of the program

These are the obligations of `10` §2 and §3b, placed where the kernel builds the lists, so that no program —
including a buggy or adversarial one — can produce an inadmissible placement:

1. **Completeness of the tainted list** (`10` §2, `Sampled.Complete`): `pick_tainted`'s candidates are
   *every* tainted region with a free buddy of (`list_mt`, `order`), read from the exact index
   (`zone->steer_free`, verified by `index_check`); nothing is sampled from a list. If the list is empty the
   program is not called.
2. **The clean side is reached only when no tainted region has room for this request.** `pick_clean` is
   consulted only if no tainted region has a free buddy on *either* fallback list of the request's type at
   *any* order the request may still take — `[min_order, MAX_PAGE_ORDER]` for a claim, `[order,
   MAX_PAGE_ORDER]` for a steal (`steer_tainted_has()`); otherwise the kernel returns "defer" and the claim
   loop moves on. This is `Proposal.Admissible`'s first clause: a refusal (or a walk miss) at a higher
   order cannot turn into a fresh open at a lower one. It is slightly *stronger* than rule 3 of patch 4,
   which checked only the orders below the current one and relied on the loop having taken any higher
   tainted buddy; the two coincide whenever no pick refuses and no walk misses (both 0 in every run), and
   for a steal it now defers to a higher order where a tainted buddy exists instead of opening a clean
   region at the current one (non-movable steals were 0 in every strict run).
3. **Obligation (ii), opening only with ≥ r free blocks**: `pick_clean`'s list contains only clean regions
   with ≥ r whole free blocks when the reserve is on. If it is empty, the program is not called: with R4
   (`vm.steer_r4`, patch 12, default) the claim is refused (`nm_refused_strict`); without R4 the kernel
   itself falls back to the highest clean region with a buddy and counts `fresh_reserve_miss`, as today —
   there is nothing admissible for a program to choose among in that case.
4. **Obligation (i), no movable allocation below r**: `pick_movable`'s list contains only regions the
   allocation may split (`steer_mov_ok`: clean, or `free_blocks ≥ r + cost`); compaction and evacuation
   targets are checked by `steer_compact_target_ok()` with no hook. If the list is empty the program is not
   called: the kernel defers to a higher order that has an acceptable buddy, else refuses (strict) or
   breaches and counts (`wm_soft_fallback`, soft) — patch 10/11 logic unchanged.
5. **Obligation (iii)**: non-movable requests (`ALLOC_STEER_NM`) never go through `pick_movable` and may take
   reserve blocks; the tainted list is built from all buddies of the region.
6. **Range check**: an index ≥ `ncands` or < −1 is `bpf_bad_return` and the built-in decides.
7. **Fallbacks**: no program attached, callback NULL, or bad return → the built-in `steer_policy_ops`
   instance, which is the current rule 3 / fresh rule / movable pick / kcompactd pick written as the same
   four callbacks over the same candidate lists. The no-program kernel therefore runs the *same* code path
   as the program kernel minus the trampoline, which is what §3 compares.

What the hook can change: which admissible region, and whether to refuse. What it cannot: the number of
regions the bound allows (`taint_bound_policy`, `taint_bound_reserve_policy`: boot + ⌈peak/r⌉ with the
exact index and the strict reserve), the breach count (0 under 1–4), the reserve.

### 1.5 Locking, and what the program may not do

All four callbacks run **under `zone->lock` with interrupts disabled**: the three allocator picks inside
`__rmqueue()` (from `rmqueue_buddy()` for a single buddy and from `rmqueue_bulk()` for a pcp refill, where
the lock is held across the whole batch and the pick may run up to `batch` times per acquisition);
`pick_compact` inside `steer_wm_pick_region()`, which takes the lock around the choice. Consequences for the
program:

* it is **non-sleepable** (the struct_ops `check_member` rejects a sleepable program), so no sleepable
  helper or kfunc, no `bpf_copy_from_user`, no `bpf_obj_new` with allocation; map lookups and per-CPU /
  array map updates are fine, hash-map inserts are not (they allocate);
* it **must not allocate or take locks** — a page allocation from inside the hook would re-enter
  `zone->lock` and deadlock; the verifier does not know this, so the rule is stated here and enforced by
  the small set of helpers exposed (`bpf_base_func_proto` and the one kfunc above);
* it **holds up every allocator on that zone** while it runs. The built-in choices cost 50–200 ns; a
  program should stay within ≈ 1 µs. The verifier bounds its instruction count, so it cannot loop forever;
  the kernel measures (not limits) its time: a log2 histogram of the call's duration per callback,
  `/sys/kernel/debug/steer` `hook_ns …`, switched on by `vm.steer_hook_timing` so that the measurement's own
  two clock reads are not paid in runs that do not want it;
* how often it runs: the non-movable picks are rare (`picks` ≈ 270–290 per 3 h production run) but
  `pick_movable` is hit for every movable whole-block allocation whose list head is in a tainted region or
  which has to be redirected: `mov_head_clean + mov_head_tainted + mov_redirect_*` ≈ 12–15 M per 3 h run
  (`14`; `mov_picks` itself is 230–300 M, but 215–290 M of those are the strict refusals with an empty
  candidate list, which never reach a program). At 1 µs that would be 15 s of lock-held CPU over 3 h.

### 1.6 The two programs that show the surface is real

* `steer_policy.bpf.c` — the **fixed policy**: `pick_tainted` = the most-tainted candidate, ties the highest
  region; `pick_clean` = the highest candidate; `pick_movable` = the head's region if it is a candidate,
  else the lowest clean candidate, else the tainted candidate with the most whole free blocks;
  `pick_compact` = a tainted candidate with the most fragments before a clean one. Attached, it must
  reproduce the built-in's claims region for region (§3).
* `steer_alt.bpf.c` — a **deliberately different admissible policy**: `pick_tainted` = the *least*-tainted
  candidate, ties the lowest region (fill the emptiest tainted region first); `pick_clean` = always refuse
  (no clean region is ever opened: tainted ≤ boot, the strongest R4); `pick_movable` = a tainted candidate
  with the most whole free blocks before any clean one (use the tainted regions' spare capacity above r for
  movable content first), the head's region when it is a candidate and tainted; `pick_compact` = clean
  candidates first. Attached, the regions it claims differ and the containment counters must not
  (`claim_fresh_forced` 0, `mov_breach` 0, `index_check ok`).

Both are loaded by `steer_load` (libbpf, `bpf_map__attach_struct_ops`), which pins the link under
`/sys/fs/bpf/steer_policy` so the policy outlives the loader; `steer_load -d` detaches.

## 2. What was built

**Kernel** (`steer-bpf` = `steer-wm` patches 1–12 + patch 13 `0013-mm-the-steering-policy-as-a-BPF-struct_ops-object*.patch`;
`steer-wm`'s own patch 13 of the same day, the claim trace events, is a different patch and not in this build; worktree
`/raid/ziy/src/linux-steer-bpf`, branch `steer-bpf`, build `/raid/ziy/build/linux-steer-bpf` from the `steer12` config with
`CONFIG_DEBUG_INFO_BTF=y`, `CONFIG_BPF_SYSCALL=y`, `CONFIG_BPF_JIT_ALWAYS_ON=y` already in `kdev.config`; stem `steerbpf`).
The patch is §1 made concrete, 640 lines:

* `include/linux/steer_policy.h`: `struct steer_policy_ctx` and `struct steer_policy_ops` exactly as §1.3 / §1.1
  (`free_pages` as `u32`: 1 GiB is 2¹⁸ pages), `STEER_POLICY_REFUSE`, the four `enum steer_pick_kind`s.
* `mm/page_alloc.c`: `steer_ctx_begin()` fills the request half and the whole-zone view from `steer_nm`,
  `steer_free_blocks`, `steer_free_pages` and the index row `steer_free[r][list_mt][order]` into a per-CPU context
  (`lockdep_assert_held(&zone->lock)`); the callers add `cands[]`. `steer_policy_run()` picks the program's callback if
  one is attached and defined, else the built-in's, times the call when `vm.steer_hook_timing` is on (`local_clock()`
  before and after, log2 bucket), range-checks the answer (out of range → `bad_return`, built-in decides), and with a
  program attached also computes the built-in's answer and counts the calls on which the two differ (`differs`). The
  four built-ins (`steer_builtin_pick_*`) are rule 3, the fresh rule, the movable pick and kcompactd's choice over the
  candidate arrays. `steer_choose_region()` is rewritten around them: tainted candidates = tainted regions with
  `free_at_order > 0` (the index); if none, the gate `steer_tainted_has(zone, start_mt, lo, MAX_PAGE_ORDER)` with
  `lo = min_order` (claim) or `order` (steal) returns `STEER_DEFER`; else clean candidates = clean regions with a buddy
  and ≥ r whole free blocks; empty → `fresh_reserve_miss` and R4's `STEER_REFUSE` (or, without R4, the kernel's own
  highest-clean fallback, no policy). A policy refusal is `STEER_REFUSED_POLICY`: `steer_pick()` returns NULL without
  touching `claim_deferred` / `nm_refused_strict`. `steer_mov_pick()` builds its candidates from `free_at_order` and
  `steer_mov_ok()` with `head_region` set; the chosen region equal to the head's is served without a walk, any other by
  `steer_walk_region()`; a refusal among candidates is the strict refusal, overridden for `steer_norefuse` (the OOM /
  no-watermark retry of patch 11) by the built-in's choice; the empty-list defer / refuse / soft-breach logic of patches
  9–11 is unchanged. `steer_wm_pick_region()` builds its candidates (≥ 1 pageblock of fragments, not deferred) under the
  lock it already took and asks the policy. `alloc_flags` is threaded into `__rmqueue_smallest()`, `__rmqueue_steal()`
  and `__rmqueue_cma_fallback()` so the context can carry it. New sysctl `vm.steer_hook_timing`; debugfs `steer` gains
  `policy <name|builtin> hook_timing <0|1>`, per kind `hook_<kind> calls N prog N refused N bad_return N differs N
  ns_sum N` and `hook_<kind>_ns_hist` (32 buckets).
* `mm/steer_bpf.c` (`obj-$(CONFIG_BPF_SYSCALL)`): the `struct_ops` registration (`register_bpf_struct_ops(…,
  steer_policy_ops)`, `late_initcall`), `check_member` rejecting sleepable programs, `init_member` copying `name`,
  `validate` rejecting an all-NULL policy, `reg` (one at a time, `-EEXIST`), `unreg` / `update` which clear or swap the
  pointer and then cycle every populated zone's lock plus `synchronize_rcu()` so that no call is in flight when the
  program goes away (callers read the pointer and call through it under `zone->lock`), the kfunc
  `bpf_steer_free_buddies()`, CFI stubs, `bpf_base_func_proto` + `bpf_tracing_btf_ctx_access` as verifier ops.

**Programs and loader** (`experiments/quick-suite/bpf/`): `steer_policy.bpf.c` (fixed), `steer_alt.bpf.c` (alt), as
§1.6; `steer_policy_common.h` with the per-CPU scratch map, the program-side counters map (`calls` / `refused` /
`snapfail` per kind), `steer_snap()` = one `bpf_probe_read_kernel()` of the 1128-byte context, and `for_each_cand()`.
Two things the verifier taught: a plain `for` over 64 candidates with per-iteration bounds checks, three times in
`pick_movable`, exhausted the 1 M-instruction budget (unrolling × state tracking), so the loop is an open-coded
`bpf_for()` iterator and the indices are *masked* (`& 63`) rather than compared; and `NR_STATS` and `ctx` collide with
`vmlinux.h` and `BPF_PROG`'s own parameter. `steer_load.c` (libbpf 1.5): `steer_load OBJ` opens, loads, attaches the
`struct_ops` map and pins the link at `/sys/fs/bpf/steer_policy` and the counters map at
`/sys/fs/bpf/steer_policy_stats`, so the policy outlives the loader; `-d` unpins (the kernel logs "policy detached,
built-in policy in force"); `-s` sums the per-CPU counters. The objects are compiled with clang 19 against
`build/vmlinux.h` dumped from the build's BTF (`bpftool btf dump file vmlinux format c`); the host has clang but not the
libbpf headers, so `make objs` and `make loader` ran in a guest with `clang llvm bpftool libbpf-dev` installed from
Debian (the base image has only the `libbpf1` runtime, which is all the loader needs at run time).

**Suite**: `guest/suite_bpf.sh` = `suite_wm.sh` + tokens `fixed` / `alt` (attach before phase 0, `bpf_policy=` and the
debugfs `policy` line in `env.txt`), `vm.steer_hook_timing=1` on every `steerbpf` arm, `steer_load -s` in every cost file
and sampler record; `host/run-arm-bpf.sh` (strips the two tokens for the kernel stem); `host/bpf_batch.sh`;
`host/bpf_table.py` (`--hook`: per-callback calls, program calls, refusals, bad returns, `differs`, mean / p50 / p99 / max
from the histogram).

**Smoke test** (devel guest, 8 GiB, production sysctls, 3 × 90 s of anon + slab + file-tree churn, one policy per
round): the fixed program attached (`dmesg`: `steer: policy 'fixed' attached (tainted 1 clean 1 movable 1 compact 1)`),
answered 334 `pick_tainted`, 1 `pick_clean`, 46 416 `pick_movable` and 106 `pick_compact` calls with **`differs 0`** on
every kind and `bad_return 0`; its own counters equalled the kernel's `prog` counts exactly. Detached, the built-in
served the next round (`policy builtin`); the alt program then differed on 1 of 60 tainted picks (only one tainted
region had a buddy most of the time), 20 549 of 45 597 movable picks and 34 of 53 compaction picks, with `mov_breach 0`,
`claim_fresh_forced` unchanged and `index_check ok … bad_slots 0` in both zones after every round. No warning in
`dmesg`. The movable callback's mean was 495 ns with the program against 85 ns built-in in this (host-shared,
unpinned) guest — §4 has the batch numbers.

## 3. Verification

Four 3 h 20 min runs of the production arm (`agecaprsv32wmstrict`: 3 h aging churn, cap, reserve 32, watermark pass,
strict reserve, R4), 8 GiB / 8 vCPU guests, 2026-11-04, in two batches of two because this session may run two guests at a
time: **batch 1** (03:14–06:32, 8 guests on the host) `steerbpf…fixed/run1` (the fixed program) and the control
`steer10…/run21` (the fixed C policy, `steer-wm` kernel, `suite_bpf.sh` without a program); **batch 2** (06:32–09:51,
5 guests on the host) `steerbpf…/run1` (the hook kernel, no program: the built-in) and `steerbpf…alt/run1` (the alt
program). Region agreement and the counters do not depend on the pairing; throughput is compared within a batch only (§4.2).
`vm.steer_hook_timing=1` on the three `steerbpf` runs. Tables: `python3 -I host/bpf_table.py results <arms>` and
`--hook`; claim traces: `host/claim_regions.py`. No warning in any `dmesg`; the only `dmesg-issues` entries are the
storm's memcg OOM kills (6–8 per run, the same in the control).

### 3.1 The fixed program, the built-in and the control agree region for region

| run | policy | non-movable claims, churn | storm | rest | the one fresh claim | fresh claims forced: churn → end | breaches | nm strict refusals | index_check | label / page_owner regions, end |
|---|---|---|---|---|---|---|---|---|---|---|
| `steerbpf…fixed/run1` | fixed program | 8:57 | 7:31 8:84 | 7:25 | o10, region 7, churn +10830.8 s, `stress-ng-dentr` | 0 → 1 | 0 | 0 | ok | 4 / 3 |
| `steerbpf…/run1` | built-in (no program) | 8:59 | 7:30 8:88 | 7:19 | o10, region 7, +10826.3 s, `stress-ng-dentr` | 0 → 1 | 0 | 0 | ok | 4 / 3 |
| `steer10…/run21` | fixed C (`steer-wm`) | 8:58 | 7:36 8:80 | 7:29 | o10, region 7, +10829.9 s, `stress-ng-dentr` | 0 → 1 | 0 | — | ok | 4 / 3 |
| `steer10…/run1–5` (reference) | fixed C | 8:53–60 | 7:30–40 8:82–88 | 7:11–41 (run3: + 8:4) | o10, region 7, +10824–10831 s | 0 → 1 | 0 | — | ok | 4 / 3 |

`r:n` = *n* claims of non-movable pageblocks in region *r*. The three runs place every claim in the same region at
every phase: the churn's claims all go to region 8 (the boot-tainted region with the most taint, rule 3's choice), the
slab storm's first order-10 request finds no tainted buddy at any order and opens region 7 with its reserve intact (the
single fresh claim, `fresh_reserve_ok 1`, `claim_fresh_forced` 0 → 1), and from then on the storm and the rest split
between 7 and 8. What differs is **timing only**: the counts (57 / 59 / 58 churn claims; 41–73 region-7 claims over the
seven runs) follow when the per-cpu lists drain against the churn's schedule, and the fresh claim's moment moves within
+10824…+10831 s of the churn start — it is the first order-10 allocation of the dentry stressor in six of seven runs
(`bash` in `run5`). The two `steerbpf` runs also agree with the control on `claim_fresh 1`, `mov_breach 0`,
`nm_refused_strict 0`, `walk_miss 0` / `mov_walk_miss 0`, `index_check ok … bad_slots 0` in both zones at every
snapshot, and 3 / 2 → 4 / 3 tainted regions (label / page_owner) after the churn → end. `claim_deferred` (6 / 16 / —) is
the new gate's deferral count, a handful of upward moves in the fallback loop with no visible effect on placement.

The stronger evidence is inside the hook kernel: with a program attached `steer_policy_run()` also computes the
built-in's answer for every call and counts the calls on which they differ. For the fixed program over the whole run:

| callback | calls | program calls | refused | bad returns | **differs** |
|---|---|---|---|---|---|
| `pick_tainted` | 270 | 196 | 0 | 0 | **0** |
| `pick_clean` | 1 | 1 | 0 | 0 | **0** |
| `pick_movable` | 11 956 742 | 11 956 741 | 0 | 0 | **0** |
| `pick_compact` | 21 115 | 21 115 | 0 | 0 | **0** |

(`program calls` < `calls` are the calls before the loader attached the program at uptime 3.2 s: the boot's 74
non-movable claims and one movable pick.) The program's own counters (`steer_load -s`, pinned map) are 196 / 1 /
11 956 741 / 21 115 — identical to the kernel's. So the program answered 12.0 M calls exactly as the C policy would
have, and the built-in reproduced the `steer-wm` kernel's trace region for region on a different build of the
allocator (`steer_choose_region()`, `steer_mov_pick()` and `steer_wm_pick_region()` rewritten around candidate lists).

### 3.2 The alt program: a different admissible policy stays within the obligations

| run | policy | churn | storm | rest | fresh claims forced | `claim_fresh` | breaches | nm strict refusals | index_check | tainted regions, end |
|---|---|---|---|---|---|---|---|---|---|---|
| `steerbpf…alt/run1` | alt program | 8:58 | 1:24 3:19 8:82 | 1:8 3:7 | 0 → 0 | 0 | 0 | 0 | ok | 3 / 3 |

The alt policy (§1.6: least-tainted region for a tainted pick, *never* open a clean region, prefer tainted regions for
movable picks, compact clean regions first) differed from the built-in on 57 of 198 tainted picks, 6 745 176 of
14 589 746 movable picks, 12 853 of 20 602 compaction picks and every one of its 197 064 406 clean calls (all refusals;
`bad_return 0` everywhere) — and the kernel's obligations held: `claim_fresh_forced` 0 → 0 (region 7 was never opened;
the run ends with the three boot-tainted regions and no other), `mov_breach 0`, `nm_refused_strict 0`, `index_check ok`
in both zones, `fresh_reserve_miss 0`. The storm's claims went to regions **1 and 3** instead of 7: they are the two
boot-tainted regions of `ZONE_DMA` (regions 1–3; `ZONE_NORMAL` is 4–8), and the alt's tainted pick takes the least
tainted candidate. The 197 M clean calls are the price of its refusal, and they show what admissibility does not say
(§5.1): 194 M of them fell in the 120 s **network phase**. In `ZONE_NORMAL` region 8 had no buddy at any order the
request could take, so every `steer_pick()` of every order of the fallback loop built the clean candidate list (regions
4–7, all with ≥ 32 free blocks: `fresh_reserve_ok 193 963 968` in that phase against 1 for the built-in), the program
refused, the zone failed the request and `get_page_from_freelist()` served it from `ZONE_DMA`'s regions 1 and 3. The
built-in opened region 7 once at the start of the slab storm and from then on every pick had a tainted candidate
(`hook_clean calls 1` over the whole run). The refusals cost 12.2 s of `zone->lock` time in those 120 s and iperf
141.9 Gbit/s against 163.8 for the built-in in the same batch (−13 %; §4.2). The program is admissible and the kernel kept
it so; whether a policy is *good* — here, whether refusing forever is better than opening one region — is outside the
contract, which is the point of making it a program.

### 3.3 What the comparison establishes

* The hook kernel with no program is the `steer-wm` kernel's policy: same regions, same counters, on an allocator
  whose steering paths were rewritten around kernel-built candidate lists (and whose gate is the slightly stronger
  "no tainted buddy at any order ≥ lo", §1.4 item 2 — no effect here: `claim_deferred` ≤ 16, `walk_miss 0`).
* A program over the surface reproduces the fixed policy to the call: 12.0 M decisions, `differs 0`.
* A program with a different policy cannot leave the admissible set: every obligation of §1.4 held under a policy that
  refused 197 M times and redirected 6.7 M movable picks, with the kernel's counters as the witness.
* Not established: that the two kernels take the same decision at every *movable* pick (the control has no `differs`
  counter; the movable traces are not recorded), and anything about a program that is slow enough to matter under
  `zone->lock` — §4 bounds what these two cost.

## 4. Cost

### 4.1 Per-call latency under `zone->lock`

From the kernel's log2 histograms (`hook_<kind>_ns_hist`, `local_clock()` around the call; bucket midpoints, so each
figure is ±50 %), over the whole run including the storm:

| callback | calls | built-in: mean / p50 / p99 / max ns | fixed program: mean / p50 / p99 / max ns | alt program: mean / p50 / p99 / max ns |
|---|---|---|---|---|
| `pick_tainted` | 270 | 116 / 96 / 384 / 1 024 | 3 212 / 3 072 / 12 288 / 32 768 | 2 707 / 3 072 / 6 144 / 16 384 |
| `pick_clean` | 1 (alt: 197 M) | 96 / 96 / 96 / 128 | 3 456 / 3 072 / 3 072 / 4 096 | 62 / 96 / 192 / 262 144 |
| `pick_movable` | 12.0–14.6 M | 56 / 48 / 384 / 131 072 | 622 / 192 / 6 144 / 262 144 | 536 / 192 / 6 144 / 131 072 |
| `pick_compact` | 21 k | 186 / 192 / 768 / 16 384 | 3 936 / 3 072 / 12 288 / 32 768 | 3 081 / 3 072 / 6 144 / 65 536 |

Reading it: the **floor of a program call is ~60 ns** — the alt's `pick_clean` returns `REFUSE` before touching the
context, and its 197 M calls average 62 ns (the `struct_ops` trampoline, the timing and the kernel's comparison with the
built-in included). The **movable fast path is ~190 ns** (p50): floor plus the 1 128-byte `bpf_probe_read_kernel()`
snapshot of the context that the verifier forces on the program (§2) plus the head-is-a-candidate test; the built-in
does the same decision in 48 ns. The mean (622 ns) is pulled up by a tail that the built-in has too: the fixed run has
43 of 12 M calls above 32 µs and the built-in 43 of 14.6 M above 16 µs — vCPU preemption on a host running 5–8 guests,
not program work. The rare callbacks (`pick_tainted`, `pick_compact`, a few per second at most) cost ~3 µs as a program
against 100–200 ns built in: they iterate the candidates with the `bpf_for` iterator (a helper call per step) and run
cold, and the smoke test saw the same ratio (495 vs 85 ns movable, §2). 1.2 M of the built-in's 14.6 M movable calls
measured 0 ns: the built-in's figures sit at the guest clock's resolution.

Summed over the 3 h 20 min run, the fixed program held `zone->lock` for 7.4 s in `pick_movable` and 0.08 s in
`pick_compact` against the built-in's 0.8 s and 0.004 s: 6.7 s more on 8 vCPUs × 12 000 s, **0.007 % of the machine**,
and no measurable effect on the churn (§4.2). The alt's refusal storm is the one case where the hook's cost was
visible: 12.2 s of lock time in 120 s, 1.3 % of the machine during the network phase, on top of the fallback loop and
the zone failure it caused on every allocation.

### 4.2 Throughput against the control (same batch only)

| batch (guests on host) | run | policy | churn: compiles / cache passes / tree cycles / anon rounds | iperf Gbit/s (storm) | fio churn read MiB/s | kswapd / kcompactd CPU s, churn | movable strict refusals |
|---|---|---|---|---|---|---|---|
| 1 (8) | `steerbpf…fixed/run1` | fixed program | 133 178 / 27 668 / 3 124 / 238 | 170.7 | 469 | 0 / 187 | 233.6 M |
| 1 (8) | `steer10…/run21` | fixed C | 132 135 / 27 582 / 3 112 / 238 | 171.0 | 462 | 1 / 195 | 222.6 M |
| 2 (5) | `steerbpf…/run1` | built-in | 165 787 / 35 723 / 3 558 / 239 | 163.8 | — (fio killed at the churn's end before writing its JSON) | 0 / 175 | 279.6 M |
| 2 (5) | `steerbpf…alt/run1` | alt program | 165 978 / 35 688 / 3 554 / 239 | 141.9 | 460 | 0 / 166 | 264.6 M |

The program against the C policy in the same batch: +0.8 % compiles, +0.3 % cache passes, +0.4 % tree cycles, the same
anon rounds, −0.2 % iperf, −4 % kcompactd CPU — all inside the run-to-run spread of the `steer10` runs (126–191 k
compiles across runs 1–5 and 21, which ran under different host loads). The two batches are not comparable with each
other (165 k against 133 k compiles is the host carrying 5 instead of 8 guests). The alt program against the built-in:
the churn is identical (+0.1 %), the storm's iperf is −13 % for the reason in §3.2. The alt's other cost is the walk:
honouring a movable choice that is not the list head means `steer_walk_region()` — `mov_redirect_clean` 5.94 M against
2 952, `mov_walk_steps` 284 M against 40 k, `mov_deferred` 1.72 M against 96 k — and still no effect on the churn's
throughput (the index guarantees the walk a hit in the chosen region: `mov_walk_miss 0`) and 5 % less kcompactd CPU (166 vs 175 s).

## 5. What the surface does not cover, and what the Lean `Policy` would have to become

### 5.1 Not covered

* **The caller.** The hook receives `alloc_flags`, the order and the migratetype — not the gfp mask, not the
  allocation site, not the slab cache, not the task. `__rmqueue()` has none of these, and in the common path the
  request that reaches it is a **pcp refill** (`rmqueue_bulk()`): a batch of `pcp->batch` pages for the per-CPU list of
  one (order, migratetype), consumed later by whichever callers come along. Lifetime-aware placement — `04` §4's
  "TAO Tetris" idea, `09`'s finding that residue is a cross-section of all slab traffic pinned by one long-lived object
  per page — therefore cannot be expressed with this surface as it stands. It would need either a per-task hint set
  above the allocator (a kfunc callable from a slab or memcg program writing `current->steer_hint`, read by
  `steer_ctx_begin()`), or a bypass of the pcp lists for hinted requests so that the requester's identity survives to
  the buddy pick, or the hook moved up to `__alloc_pages()` where `gfp_mask` is known — at the price of a per-request
  decision instead of a per-fallback one. The context carries `req_order` and `alloc_flags` so that a program can at
  least separate atomic, OOM and kswapd-driven requests from the rest.
* **The pcp layer.** Pages served from a pcp list never reach `__rmqueue()`, so no pick happens for them; pcp lists are
  per (order, migratetype), not per region, and pcp-held pages are the content-view excess over the page_owner view of
  `12` §2.1. A policy that wanted region affinity at the page level would need per-region pcp lists or a drain rule,
  neither of which the hook sees (`15` §8 item 5).
* **Evacuation.** `MStep.evacuate` is still not prototyped (`15` §8 item 4); there is no mechanism to hook.
  `pick_compact` chooses the region for kcompactd's *intra-region* watermark pass only; a future "move this region's
  movable content out, into that region" would be one more callback with two candidate lists (source, target), the
  target list filtered by obligation (i) exactly as `pick_movable`'s is.
* **Kernel-side decisions that are not policy and stay so**: the completeness gate (`steer_tainted_has` over
  `[lo, MAX]`), the reserve test of clean candidates and of movable candidates, `steer_compact_target_ok()`, the
  walk for the chosen region's buddy and its pack preference, `try_to_claim_block()`'s half-free test below pageblock
  order, the highatomic and CMA lists, the OOM / no-watermark override of a refusal, and the choice *between* zones
  (the zonelist iteration above `__rmqueue()`: the hook can refuse a zone, not redirect to another).
* **"Defer" is not a program verb.** A program cannot say "take this request at a lower order"; it can only refuse at
  the order it was asked about, and the kernel's gate decides whether the clean side is reachable afterwards.
* **A refusal is admissible, not free.** The contract says what a program may choose, not what refusing costs: the
  kernel answers `REFUSE` by failing the pick at this order, the fallback loop asks again at the next, the zone fails the
  request and the zonelist moves on. The alt program's 197 M refusals in the network phase (§3.2: 194 M calls in 120 s,
  −13 % iperf) are that path taken once per order per allocation. Liveness (every request is eventually served) comes
  from the zonelist and the built-in's eventual fresh claim, neither of which a program controls; a policy that refuses
  in every zone would push the request into reclaim and compaction, and the surface does not prevent it. A deployment
  would want the kernel to count refusals per request and stop consulting the program after a bound (the `R4` escape of
  patch 11 is the same idea for the kernel's own refusal).
* **Cost ceiling.** Nothing limits a program's running time but the verifier's instruction budget; the kernel measures
  (§4), it does not pre-empt. A deployment would want a budget (a per-call instruction or time cap with fallback to the
  built-in) before this runs on a production allocator.
* **One policy per kernel, not per zone or node**: `steer_policy_attached` is global; `ctx->nid` / `zone_idx` let one
  program behave differently per zone, but two programs cannot be attached at once.

### 5.2 The Lean side: `Policy` as a function of the candidate set

`Proposal.Policy cfg := State cfg → Option (Fin cfg.nrSpb)` is a function of the *whole* state, and `Admissible` is a
proof obligation about its outputs. The kernel's surface is organised the other way round: the kernel computes the
candidate set and the program chooses an element of it, so admissibility is a *type*, not a theorem about the
program. `specs/MMSpecs/MMSpecs/HookPolicy.lean` (added 2026-11-04, `lake build` clean, axioms `propext`,
`Classical.choice`, `Quot.sound` only) states that split in the bin model:

* `candidates s : Finset (Fin n)` — the tainted regions with room while one exists, else the clean regions (the kernel's
  §1.4 items 1–3; the reserve's "≥ r free blocks" is the `MovableSide` refinement of the clean side and
  `Rules.reserve`'s `openFresh`);
* `CandPolicy cfg := (s : State cfg) → Option {j // j ∈ candidates s}` — a program: an index into `cands[]` or
  refusal, with no way to name a region outside the list (the kernel maps an out-of-range answer to the built-in's);
* `CandPolicy.toPolicy` and **`candPolicy_admissible : ∀ f, Admissible f.toPolicy`** — every program is admissible,
  hence `taint_bound_candPolicy` (the bound of `taint_bound_policy` for every program); `candidates_complete` is
  `Sampled.Complete` at this level (every tainted region with room is in the list while one exists),
  `candidates_sound` its converse, `clean_candidate_no_space` says a clean region is never offered while a tainted one
  has room, `candPolicy_choice` is `admissible_choice` at the hook type (two programs may differ on every state: the
  `differs` counter is unconstrained by the bound).

What the program *sees* is more than `candidates s`: the whole per-region view (`nm`, `free_blocks`, `free_pages`,
the index row) and the zone. In the model that view is `indexOracle s` of `ModelGaps.Sampled` — `Exact`, so the
observation adds nothing admissibility needs — plus the taint counts, which `State.live` already is. For the view to
*be* the `Complete` observation in the formal sense the model would have to be stated per request order (a free buddy
of the *requested* order, which `Sampled.Obs` already is, but over `MState` with movable content), and the kernel's
gate "no tainted region has a buddy at any order in `[lo, MAX]`" would be the request-relative `taintedHasSpace`.
That is the refinement item 12 of `15` §8 names (slot = whole pageblock, `live` / `mov` as blocks), now with one more
concrete obligation to discharge: `steer_choose_region()` builds exactly `candidates s` (resp. the `MovableSide`
version with `mov j + r ≤ K`). The "fixed program = built-in call for call" result of §3 is an *empirical* refinement
check of the two `CandPolicy`s — `Proposal.canonical` restricted to the list and the BPF program — not a proof about
the program's bytecode; a proof would need a semantics for the program, which is out of scope here.
