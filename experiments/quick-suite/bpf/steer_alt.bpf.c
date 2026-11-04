// SPDX-License-Identifier: GPL-2.0
/*
 * steer_alt.bpf.c — a deliberately different admissible policy (MM-specs
 * findings/21 §1.6), to show that the surface is real: the regions it
 * chooses differ from the built-in's, the containment counters may not.
 *   pick_tainted  the LEAST-tainted candidate, ties the lowest region
 *                 (fill the emptiest tainted region first)
 *   pick_clean    always refuse: no clean region is ever opened, tainted
 *                 stays at boot (the strongest R4)
 *   pick_movable  the head's region if it is a tainted candidate, else the
 *                 tainted candidate with the most whole free blocks (use the
 *                 tainted regions' capacity above r first), else the highest
 *                 clean candidate
 *   pick_compact  clean candidates (most fragments) before tainted ones
 */
#include "vmlinux.h"
#include <bpf/bpf_helpers.h>
#include <bpf/bpf_tracing.h>
#include "steer_policy_common.h"

char _license[] SEC("license") = "GPL";

SEC("struct_ops/pick_tainted")
int BPF_PROG(alt_pick_tainted, struct steer_policy_ctx *pctx, struct zone *zone)
{
	struct steer_policy_ctx *c = steer_snap(pctx, K_TAINTED);
	__u32 i, r, best_nm = 0;
	int best = STEER_POLICY_REFUSE;

	if (!c)
		return STEER_POLICY_ERROR;
	for_each_cand(c, i, r) {
		if (best < 0 || c->nm[r] < best_nm) {
			best_nm = c->nm[r];
			best = i;
		}
	}
	if (best < 0)
		stat_inc(ST_REFUSED + K_TAINTED);
	return best;
}

SEC("struct_ops/pick_clean")
int BPF_PROG(alt_pick_clean, struct steer_policy_ctx *pctx, struct zone *zone)
{
	stat_inc(ST_CALLS + K_CLEAN);
	stat_inc(ST_REFUSED + K_CLEAN);
	return STEER_POLICY_REFUSE;
}

SEC("struct_ops/pick_movable")
int BPF_PROG(alt_pick_movable, struct steer_policy_ctx *pctx, struct zone *zone)
{
	struct steer_policy_ctx *c = steer_snap(pctx, K_MOVABLE);
	__u32 i, r, best_free = 0;
	int best = STEER_POLICY_REFUSE, clean = STEER_POLICY_REFUSE;

	if (!c)
		return STEER_POLICY_ERROR;
	for_each_cand(c, i, r)
		if (r == c->head_region && c->nm[r])
			return i;
	for_each_cand(c, i, r) {
		if (!c->nm[r]) {
			clean = i;	/* ascending: the last one is the highest */
			continue;
		}
		if (c->free_blocks[r] > best_free) {
			best_free = c->free_blocks[r];
			best = i;
		}
	}
	if (best < 0)
		best = clean;
	if (best < 0)
		stat_inc(ST_REFUSED + K_MOVABLE);
	return best;
}

SEC("struct_ops/pick_compact")
int BPF_PROG(alt_pick_compact, struct steer_policy_ctx *pctx, struct zone *zone)
{
	struct steer_policy_ctx *c = steer_snap(pctx, K_COMPACT);
	__u32 i, r;
	long best_frag = 0;
	int best = STEER_POLICY_REFUSE, best_clean = 0;

	if (!c)
		return STEER_POLICY_ERROR;
	for_each_cand(c, i, r) {
		long frag = cand_frag(c, r);
		int cl = c->nm[r] == 0;

		if (best < 0 || (cl && !best_clean) || (cl == best_clean && frag > best_frag)) {
			best = i;
			best_frag = frag;
			best_clean = cl;
		}
	}
	if (best < 0)
		stat_inc(ST_REFUSED + K_COMPACT);
	return best;
}

SEC(".struct_ops.link")
struct steer_policy_ops alt_policy = {
	.pick_tainted	= (void *)alt_pick_tainted,
	.pick_clean	= (void *)alt_pick_clean,
	.pick_movable	= (void *)alt_pick_movable,
	.pick_compact	= (void *)alt_pick_compact,
	.name		= "alt",
};
