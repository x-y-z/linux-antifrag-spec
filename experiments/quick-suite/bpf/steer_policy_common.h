/* SPDX-License-Identifier: GPL-2.0 */
/*
 * Shared by the steer_policy_ops programs (MM-specs findings/21). The kernel
 * hands every callback a struct steer_policy_ctx (the request, the whole
 * per-region view of the zone and the admissible candidates) under
 * zone->lock. The verifier does not allow variable-offset reads through a
 * BTF pointer, so a program copies the context into a per-CPU scratch slot
 * once and indexes the copy.
 */
#ifndef STEER_POLICY_COMMON_H
#define STEER_POLICY_COMMON_H

#define STEER_MAX_REGIONS	64		/* include/linux/mmzone.h */
#define STEER_POLICY_REFUSE	(-1)
#define STEER_POLICY_ERROR	(-2)		/* out of range on purpose: the kernel counts bad_return and uses the built-in */
#define STEER_NO_REGION		0xff

enum { K_TAINTED = 0, K_CLEAN = 1, K_MOVABLE = 2, K_COMPACT = 3, NR_KINDS = 4 };
/* steer_stats[kind + base]: calls, refusals, snapshot failures, per kind */
enum { ST_CALLS = 0, ST_REFUSED = 8, ST_SNAPFAIL = 16, ST_NR = 24 };

struct {
	__uint(type, BPF_MAP_TYPE_PERCPU_ARRAY);
	__uint(max_entries, 1);
	__type(key, __u32);
	__type(value, struct steer_policy_ctx);
} steer_scratch SEC(".maps");

struct {
	__uint(type, BPF_MAP_TYPE_PERCPU_ARRAY);
	__uint(max_entries, ST_NR);
	__type(key, __u32);
	__type(value, __u64);
} steer_stats SEC(".maps");

static __always_inline void stat_inc(__u32 k)
{
	__u64 *v = bpf_map_lookup_elem(&steer_stats, &k);

	if (v)
		(*v)++;
}

static __always_inline struct steer_policy_ctx *steer_snap(struct steer_policy_ctx *ctx, __u32 kind)
{
	__u32 k = 0;
	struct steer_policy_ctx *c = bpf_map_lookup_elem(&steer_scratch, &k);

	stat_inc(ST_CALLS + kind);
	if (!c || bpf_probe_read_kernel(c, sizeof(*c), ctx)) {
		stat_inc(ST_SNAPFAIL + kind);
		return 0;
	}
	return c;
}

/*
 * Candidate loop: i over [0, ncands), r the candidate's region. An
 * open-coded iterator (bpf_for) so that the verifier checks the body once
 * instead of unrolling 64 iterations (a plain for loop over three such
 * loops exceeded the 1 M instruction budget); the indices are masked rather
 * than compared so that no bounds branch multiplies the verifier's states.
 */
#define CAND_MASK	(STEER_MAX_REGIONS - 1)
#define for_each_cand(c, i, r)							\
	bpf_for(i, 0, (c)->ncands < STEER_MAX_REGIONS ? (c)->ncands : STEER_MAX_REGIONS) \
		if (((r) = (c)->cands[(i) & CAND_MASK] & CAND_MASK), 1)

static __always_inline long cand_frag(struct steer_policy_ctx *c, __u32 r)
{
	/* free pages outside whole free pageblocks; pageblock_order is 9 on this 4 KiB arm64 guest */
	return (long)c->free_pages[r] - ((long)c->free_blocks[r] << 9);
}

#endif
