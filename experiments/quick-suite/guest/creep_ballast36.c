/* creep_ballast36.c — the movable ballast of the constant-free-memory creep (findings/36 §7, suite_wm36.sh, token `bal`).
 *
 * findings/34 §4.2 measured production form v2's cost at 2, 3, 4 and 5 tainted regions in one run, but the growing creep that
 * taints the regions also pins memory (2.8 GiB of 8 at the end), so the requester-side cost mixed "one more tainted region" with
 * "less memory for the movable side". The ballast removes the second term: an idle anonymous mapping (4 KiB pages, no THP) as
 * large as the creep will ever be is held from the start and handed back at the rate the creep's residents pin memory, so that
 * ballast + pinned non-movable volume, and with it the memory left to the mix, stays constant while the tainted regions go up.
 *
 *   ballast TOTAL_MB TARGET_FILE
 *     TOTAL_MB     size mapped and written once at start
 *     TARGET_FILE  a file holding the size in KiB the ballast should have now; polled once a second; the ballast only
 *                  shrinks (MADV_DONTNEED from its end, whole 4 KiB pages), never grows
 * One line per change on stdout: "ballast t=<s> kb=<now>".  The pages are movable, idle and (without swap) unreclaimable.
 */
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <time.h>
#include <sys/mman.h>

int main(int argc, char **argv)
{
	if (argc < 3) { fprintf(stderr, "usage: ballast TOTAL_MB TARGET_FILE\n"); return 2; }
	size_t total = strtoul(argv[1], NULL, 10) << 20, cur;
	const char *tf = argv[2];
	time_t t0 = time(NULL);
	char *m = total ? mmap(NULL, total, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0) : NULL;
	if (total && m == MAP_FAILED) { perror("mmap"); return 1; }
	if (total) madvise(m, total, MADV_NOHUGEPAGE);
	for (size_t off = 0; off < total; off += 4096) m[off] = 1;
	cur = total;
	printf("ballast t=0 kb=%zu\n", cur >> 10); fflush(stdout);
	for (;;) {
		FILE *f = fopen(tf, "r");
		unsigned long kb = 0; int ok = 0;
		if (f) { ok = fscanf(f, "%lu", &kb) == 1; fclose(f); }
		if (ok) {
			size_t want = ((size_t)kb << 10) & ~(size_t)4095;
			if (want < cur) {
				madvise(m + want, cur - want, MADV_DONTNEED);
				cur = want;
				printf("ballast t=%ld kb=%zu\n", (long)(time(NULL) - t0), cur >> 10); fflush(stdout);
			}
		}
		sleep(1);
	}
}
