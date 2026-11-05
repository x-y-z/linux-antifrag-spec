/* creep_resident.c — one long-lived "resident" of the slow non-movable creep of findings/24 (suite_wm24.sh, token creep<N>).
 *
 * A resident is the long-uptime inhabitant that the 3 h production mix lacks: a process that stays for hours and pins
 * non-movable memory the whole time — page tables (one PTE page per 2 MiB of a sparsely touched mapping), the dentries,
 * inodes and struct files of small files it keeps open (unreclaimable while the descriptors are held; drop_caches
 * cannot shed them), and the kernel stacks of a few idle threads.  It is the slow version of Rik van Riel's
 * type-pressure buildup ("550 pagetable-heavy processes plus 200000 slab files as unmovable demand … the bursts persist
 * across rounds", B4 RFC of 2026-10-06): spawned at a fixed rate with lifetimes of hours, a population of residents reaches a
 * steady size and then turns over, so that new non-movable pages keep being allocated while old ones are freed —
 * the pattern that leaves scattered survivors in the blocks claimed at each peak.
 *
 *   resident MAP_MB NFILES DIR LIFETIME_S NTHREADS
 *     MAP_MB      size of the anonymous mapping; one byte per 2 MiB is touched (MAP_MB/2 PTE pages + as many 4 KiB anon pages)
 *     NFILES      small files created in DIR and kept open for the lifetime (256 bytes each)
 *     LIFETIME_S  seconds to live; then the files are closed and unlinked, DIR removed, exit 0
 *     NTHREADS    idle threads (kernel stacks; their user stacks are untouched)
 * Memory is touched once at start and never again; the process sleeps.  No THP (the mapping is MADV_NOHUGEPAGE), so the
 * page tables are real PTE pages, as for a process that maps a lot and touches little.
 */
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <fcntl.h>
#include <pthread.h>
#include <sys/mman.h>
#include <sys/stat.h>

static void *idle(void *arg) { (void)arg; for (;;) pause(); return NULL; }

int main(int argc, char **argv)
{
	if (argc < 6) { fprintf(stderr, "usage: resident MAP_MB NFILES DIR LIFETIME_S NTHREADS\n"); return 2; }
	size_t map_mb = strtoul(argv[1], NULL, 10);
	int nfiles = atoi(argv[2]);
	const char *dir = argv[3];
	unsigned life = (unsigned)strtoul(argv[4], NULL, 10);
	int nthreads = atoi(argv[5]);
	size_t len = map_mb << 20, step = 2 << 20;
	char *m = mmap(NULL, len, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
	if (m == MAP_FAILED) { perror("mmap"); return 1; }
	madvise(m, len, MADV_NOHUGEPAGE);
	for (size_t off = 0; off < len; off += step) m[off] = 1;	/* one PTE page and one anon page per 2 MiB */
	mkdir(dir, 0755);
	int *fds = calloc(nfiles > 0 ? nfiles : 1, sizeof(int)), nopen = 0;
	char path[4096], buf[256];
	memset(buf, 'r', sizeof buf);
	for (int i = 0; i < nfiles; i++) {
		snprintf(path, sizeof path, "%s/f%d", dir, i);
		int fd = open(path, O_CREAT | O_RDWR | O_TRUNC, 0644);
		if (fd < 0) break;
		if (write(fd, buf, sizeof buf) < 0) { /* best effort */ }
		fds[nopen++] = fd;
	}
	for (int i = 0; i < nthreads; i++) {
		pthread_t t; pthread_attr_t a; pthread_attr_init(&a); pthread_attr_setstacksize(&a, 256 << 10);
		if (pthread_create(&t, &a, idle, NULL) == 0) pthread_detach(t);
	}
	printf("resident pid %d map_mb %zu pte_pages %zu files %d threads %d life %u\n", getpid(), map_mb, len / step, nopen, nthreads, life);
	fflush(stdout);
	sleep(life);
	for (int i = 0; i < nopen; i++) { close(fds[i]); snprintf(path, sizeof path, "%s/f%d", dir, i); unlink(path); }
	rmdir(dir);
	return 0;
}
