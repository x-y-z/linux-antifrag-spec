/* dry_pin36.c — make ZONE_NORMAL "dry" for the two-level prototype, on purpose and for as long as wanted (findings/36 §5).
 *
 * Under profile A (r_1 = K_1) a clean 2 MiB block that holds any movable content cannot be opened below 2 MiB, so a zone
 * with no free labelled 64 KiB unit and no wholly free 2 MiB block refuses every non-movable request under
 * ALLOC_NOFRAGMENT and the next zone serves it (findings/33 §5.3). How often a run gets into that state varied by a
 * factor of 40 between runs, so the cost of the refused path could not be measured from the suite. This program builds
 * the state directly: it fills the zone with anonymous 4 KiB pages, looks up their pfns (/proc/self/pagemap), keeps ONE
 * page in every 2 MiB block of the zone it got a page in, pins those pages for good (registered io_uring buffers:
 * FOLL_LONGTERM, so compaction cannot move them), and gives everything else back. The zone then has almost all of its
 * memory free and passes every watermark, but no 2 MiB block of it can become wholly free: once the non-movable side
 * has used up its own labelled units, every further non-movable request is refused at level 1 and spills to the lower
 * zone — the dry state, held until the program is killed (the pins go with it).
 *
 *   dry_pin36 ZONE_START_PFN ZONE_END_PFN     (the zone's span, from /proc/zoneinfo; run as root)
 * Prints one JSON line when the state is up, then sleeps until killed.
 */
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <fcntl.h>
#include <stdint.h>
#include <sys/mman.h>
#include <sys/uio.h>
#include <sys/syscall.h>
#include <linux/io_uring.h>

static long zone_free(const char *zone, long *high)
{
	FILE *f = fopen("/proc/zoneinfo", "r"); char line[256]; int in = 0; long fr = -1;
	if (!f) return -1;
	while (fgets(line, sizeof line, f)) {
		char name[64];
		if (sscanf(line, "Node %*d, zone %63s", name) == 1) in = !strcmp(name, zone);
		else if (in && fr < 0 && sscanf(line, " pages free %ld", &fr) == 1) ;
		else if (in && sscanf(line, " high %ld", high) == 1) break;
	}
	fclose(f); return fr;
}

int main(int argc, char **argv)
{
	if (argc < 3) { fprintf(stderr, "usage: dry_pin36 ZONE_START_PFN ZONE_END_PFN\n"); return 2; }
	uint64_t zs = strtoull(argv[1], NULL, 0), ze = strtoull(argv[2], NULL, 0);
	size_t chunk = 64UL << 20, maxlen = (size_t)(ze - zs) << 12, len = 0;
	char *m = mmap(NULL, maxlen, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS | MAP_NORESERVE, -1, 0);
	if (m == MAP_FAILED) { perror("mmap"); return 1; }
	madvise(m, maxlen, MADV_NOHUGEPAGE);
	/* fill until the zone is down to its high watermark (the allocator then turns to the lower zone) */
	for (;;) {
		long high = 0, fr = zone_free("Normal", &high);
		if (fr < 0 || fr < high + (long)(chunk >> 12) / 4 || len + chunk > maxlen) break;
		for (size_t o = 0; o < chunk; o += 4096) m[len + o] = 1;
		len += chunk;
	}
	size_t npages = len >> 12, nblocks = (ze - zs + 511) >> 9, kept = 0, inzone = 0;
	uint64_t *pm = malloc(npages * 8);
	int *keep = malloc(nblocks * sizeof(int));           /* page index kept for the block, -1 = none */
	for (size_t i = 0; i < nblocks; i++) keep[i] = -1;
	int fd = open("/proc/self/pagemap", O_RDONLY);
	if (fd < 0 || pread(fd, pm, npages * 8, ((uintptr_t)m >> 12) * 8) != (ssize_t)(npages * 8)) { perror("pagemap"); return 1; }
	close(fd);
	for (size_t i = 0; i < npages; i++) {
		uint64_t pfn = pm[i] & ((1ULL << 55) - 1);
		if (!(pm[i] >> 63) || pfn < zs || pfn >= ze) continue;
		inzone++;
		size_t b = (pfn - zs) >> 9;
		if (keep[b] < 0) { keep[b] = (int)i; kept++; }
	}
	struct iovec *iov = malloc(kept * sizeof *iov); size_t n = 0;
	for (size_t b = 0; b < nblocks; b++) if (keep[b] >= 0) { iov[n].iov_base = m + ((size_t)keep[b] << 12); iov[n].iov_len = 4096; n++; }
	/* pin: registered buffers, at most 16384 per ring */
	size_t pinned = 0; int rings = 0;
	for (size_t off = 0; off < n; off += 16384) {
		struct io_uring_params p; memset(&p, 0, sizeof p);
		int rfd = syscall(__NR_io_uring_setup, 4, &p);
		size_t cnt = n - off < 16384 ? n - off : 16384;
		if (rfd < 0) { perror("io_uring_setup"); break; }
		if (syscall(__NR_io_uring_register, rfd, IORING_REGISTER_BUFFERS, iov + off, (unsigned)cnt) < 0) { perror("io_uring_register"); break; }
		pinned += cnt; rings++;
	}
	/* give everything else back: the runs between the kept pages */
	char *mark = calloc(npages, 1);
	for (size_t i = 0; i < n; i++) mark[((char *)iov[i].iov_base - m) >> 12] = 1;
	for (size_t i = 0; i < npages; ) {
		if (mark[i]) { i++; continue; }
		size_t j = i; while (j < npages && !mark[j]) j++;
		madvise(m + (i << 12), (j - i) << 12, MADV_DONTNEED); i = j;
	}
	long high = 0, fr = zone_free("Normal", &high);
	printf("{\"filled_mb\":%zu,\"pages_in_zone\":%zu,\"blocks\":%zu,\"blocks_pinned\":%zu,\"rings\":%d,\"normal_free_pages_after\":%ld}\n",
	       len >> 20, inzone, nblocks, pinned, rings, fr);
	fflush(stdout);
	for (;;) pause();
}
