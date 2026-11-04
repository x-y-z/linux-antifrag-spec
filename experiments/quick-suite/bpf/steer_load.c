// SPDX-License-Identifier: GPL-2.0
/*
 * steer_load — attach a steer_policy_ops program to the steer-bpf kernel
 * (MM-specs findings/21).
 *
 *   steer_load OBJ            load OBJ, attach its struct_ops map, pin the link at /sys/fs/bpf/steer_policy
 *                             and the program's stats map at /sys/fs/bpf/steer_policy_stats; the policy
 *                             stays attached after steer_load exits
 *   steer_load -d             detach (unpin the link; the kernel falls back to the built-in policy)
 *   steer_load -s             print the attached program's own counters (calls / refused / snapfail per kind)
 *
 * Build in the guest (libbpf-dev): gcc -O2 -o build/steer_load steer_load.c -lbpf
 */
#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <sys/stat.h>
#include <bpf/bpf.h>
#include <bpf/libbpf.h>

#define LINK_PIN	"/sys/fs/bpf/steer_policy"
#define STATS_PIN	"/sys/fs/bpf/steer_policy_stats"
#define NR_STATS	24
static const char *kind_name[4] = { "tainted", "clean", "movable", "compact" };

static int stats(void)
{
	int fd = bpf_obj_get(STATS_PIN), ncpu = libbpf_num_possible_cpus(), k;
	unsigned long long *vals, sum[NR_STATS] = {0};

	if (fd < 0) {
		fprintf(stderr, "no stats map at %s: %s\n", STATS_PIN, strerror(errno));
		return 1;
	}
	vals = calloc(ncpu, sizeof(*vals));
	for (k = 0; k < NR_STATS; k++) {
		__u32 key = k;

		if (bpf_map_lookup_elem(fd, &key, vals))
			continue;
		for (int c = 0; c < ncpu; c++)
			sum[k] += vals[c];
	}
	for (k = 0; k < 4; k++)
		printf("bpf_%s calls %llu refused %llu snapfail %llu\n", kind_name[k],
		       sum[k], sum[8 + k], sum[16 + k]);
	return 0;
}

static int detach(void)
{
	int r1 = unlink(LINK_PIN), r2 = unlink(STATS_PIN);

	if (r1 && errno != ENOENT) {
		perror("unlink " LINK_PIN);
		return 1;
	}
	(void)r2;
	printf("steer policy detached\n");
	return 0;
}

int main(int argc, char **argv)
{
	struct bpf_object *obj;
	struct bpf_map *m, *ops = NULL, *st = NULL;
	struct bpf_link *link;
	int err;

	if (argc == 2 && !strcmp(argv[1], "-d"))
		return detach();
	if (argc == 2 && !strcmp(argv[1], "-s"))
		return stats();
	if (argc != 2) {
		fprintf(stderr, "usage: steer_load OBJ | -d | -s\n");
		return 2;
	}
	if (access(LINK_PIN, F_OK) == 0) {
		fprintf(stderr, "a policy is already attached (%s); detach it first\n", LINK_PIN);
		return 1;
	}
	obj = bpf_object__open_file(argv[1], NULL);
	if (!obj) {
		fprintf(stderr, "open %s: %s\n", argv[1], strerror(errno));
		return 1;
	}
	bpf_object__for_each_map(m, obj) {
		if (bpf_map__type(m) == BPF_MAP_TYPE_STRUCT_OPS)
			ops = m;
		if (!strcmp(bpf_map__name(m), "steer_stats"))
			st = m;
	}
	if (!ops) {
		fprintf(stderr, "%s has no struct_ops map\n", argv[1]);
		return 1;
	}
	if (st)
		bpf_map__set_pin_path(st, STATS_PIN);
	err = bpf_object__load(obj);
	if (err) {
		fprintf(stderr, "load: %s\n", strerror(-err));
		return 1;
	}
	link = bpf_map__attach_struct_ops(ops);
	if (!link) {
		fprintf(stderr, "attach: %s\n", strerror(errno));
		return 1;
	}
	err = bpf_link__pin(link, LINK_PIN);
	if (err) {
		fprintf(stderr, "pin: %s\n", strerror(-err));
		return 1;
	}
	printf("steer policy '%s' attached, link pinned at %s\n", bpf_map__name(ops), LINK_PIN);
	return 0;
}
