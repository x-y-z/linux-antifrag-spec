// SPDX-License-Identifier: GPL-2.0
/*
 * steer_policy.bpf.c — the fixed policy of the steer-wm kernel as a
 * steer_policy_ops program (MM-specs findings/21 §1.6). Attached to the
 * steer-bpf kernel it must reproduce the built-in's choices call for call
 * (debugfs steer: hook_* differs 0):
 *   pick_tainted  the most-tainted candidate, ties the highest region
 *   pick_clean    the highest candidate
 *   pick_movable  the head's region if it is a candidate, else the lowest
 *                 clean candidate, else the tainted candidate with the most
 *                 whole free blocks (ties the lowest)
 *   pick_compact  a tainted candidate with the most fragments before a clean one
 */
#include "vmlinux.h"
#include <bpf/bpf_helpers.h>
#include <bpf/bpf_tracing.h>
#include "steer_policy_common.h"

char _license[] SEC("license") = "GPL";

SEC("struct_ops/pick_tainted")
int BPF_PROG(fixed_pick_tainted, struct steer_policy_ctx *pctx, struct zone *zone)
{
	struct steer_policy_ctx *c = steer_snap(pctx, K_TAINTED);
	__u32 i, r, best_nm = 0;
	int best = STEER_POLICY_REFUSE;

	if (!c)
		return STEER_POLICY_ERROR;
	for_each_cand(c, i, r) {
		if (c->nm[r] >= best_nm) {
			best_nm = c->nm[r];
			best = i;
		}
	}
	if (best < 0)
		stat_inc(ST_REFUSED + K_TAINTED);
	return best;
}

SEC("struct_ops/pick_clean")
int BPF_PROG(fixed_pick_clean, struct steer_policy_ctx *pctx, struct zone *zone)
{
	struct steer_policy_ctx *c = steer_snap(pctx, K_CLEAN);

	if (!c)
		return STEER_POLICY_ERROR;
	if (!c->ncands) {
		stat_inc(ST_REFUSED + K_CLEAN);
		return STEER_POLICY_REFUSE;
	}
	return c->ncands - 1;
}

SEC("struct_ops/pick_movable")
int BPF_PROG(fixed_pick_movable, struct steer_policy_ctx *pctx, struct zone *zone)
{
	struct steer_policy_ctx *c = steer_snap(pctx, K_MOVABLE);
	__u32 i, r, best_free = 0;
	int best = STEER_POLICY_REFUSE;

	if (!c)
		return STEER_POLICY_ERROR;
	for_each_cand(c, i, r)
		if (r == c->head_region)
			return i;
	for_each_cand(c, i, r)
		if (!c->nm[r])
			return i;
	for_each_cand(c, i, r) {
		if (c->free_blocks[r] > best_free) {
			best_free = c->free_blocks[r];
			best = i;
		}
	}
	if (best < 0)
		stat_inc(ST_REFUSED + K_MOVABLE);
	return best;
}

SEC("struct_ops/pick_compact")
int BPF_PROG(fixed_pick_compact, struct steer_policy_ctx *pctx, struct zone *zone)
{
	struct steer_policy_ctx *c = steer_snap(pctx, K_COMPACT);
	__u32 i, r;
	long best_frag = 0;
	int best = STEER_POLICY_REFUSE, best_t = 0;

	if (!c)
		return STEER_POLICY_ERROR;
	for_each_cand(c, i, r) {
		long frag = cand_frag(c, r);
		int t = c->nm[r] != 0;

		if (best < 0 || (t && !best_t) || (t == best_t && frag > best_frag)) {
			best = i;
			best_frag = frag;
			best_t = t;
		}
	}
	if (best < 0)
		stat_inc(ST_REFUSED + K_COMPACT);
	return best;
}

SEC(".struct_ops.link")
struct steer_policy_ops fixed_policy = {
	.pick_tainted	= (void *)fixed_pick_tainted,
	.pick_clean	= (void *)fixed_pick_clean,
	.pick_movable	= (void *)fixed_pick_movable,
	.pick_compact	= (void *)fixed_pick_compact,
	.name		= "fixed",
};
