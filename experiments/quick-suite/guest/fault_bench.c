/* fault_bench.c — fast-path microbenchmarks for the two-level prototype (findings/25 item "measure the fast-path cost first").
 *   fault_bench anon THREADS SECONDS [MB]   order-0 anonymous faults: each thread maps MB (default 256) with MADV_NOHUGEPAGE,
 *                                           touches every page, unmaps; prints pages faulted per second over all threads
 *                                           (pcp allocation and free, pcp refill, zone->lock under THREADS-way contention)
 *   fault_bench files N DIR                 creates N empty files in DIR and unlinks them; prints files per second
 *                                           (dentry / inode slab growth: the non-movable claim path, one claim per 64 KiB unit)
 * gcc -O2 -pthread -o fault_bench fault_bench.c */
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <pthread.h>
#include <unistd.h>
#include <fcntl.h>
#include <time.h>
#include <sys/mman.h>
#include <sys/stat.h>
static double now(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return t.tv_sec + t.tv_nsec / 1e9; }
static double t_end; static size_t bytes;
static void *worker(void *arg)
{
	unsigned long n = 0; long ps = sysconf(_SC_PAGESIZE);
	while (now() < t_end) {
		char *p = mmap(NULL, bytes, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
		if (p == MAP_FAILED) { perror("mmap"); break; }
		madvise(p, bytes, MADV_NOHUGEPAGE);
		for (size_t o = 0; o < bytes; o += ps) p[o] = 1;
		munmap(p, bytes); n += bytes / ps;
	}
	*(unsigned long *)arg = n; return NULL;
}
int main(int argc, char **argv)
{
	if (argc >= 4 && !strcmp(argv[1], "anon")) {
		int nt = atoi(argv[2]); double secs = atof(argv[3]); bytes = (size_t)(argc > 4 ? atoi(argv[4]) : 256) << 20;
		pthread_t th[256]; unsigned long cnt[256]; double t0 = now(); t_end = t0 + secs;
		for (int i = 0; i < nt; i++) pthread_create(&th[i], NULL, worker, &cnt[i]);
		unsigned long tot = 0; for (int i = 0; i < nt; i++) { pthread_join(th[i], NULL); tot += cnt[i]; }
		printf("{\"bench\":\"anon\",\"threads\":%d,\"pages_per_s\":%.0f}\n", nt, tot / (now() - t0));
		return 0;
	}
	if (argc >= 4 && !strcmp(argv[1], "files")) {
		int n = atoi(argv[2]); char path[512]; mkdir(argv[3], 0755); double t0 = now();
		for (int i = 0; i < n; i++) { snprintf(path, sizeof path, "%s/f%d", argv[3], i); int fd = open(path, O_CREAT | O_WRONLY, 0644); if (fd >= 0) close(fd); }
		double t1 = now();
		for (int i = 0; i < n; i++) { snprintf(path, sizeof path, "%s/f%d", argv[3], i); unlink(path); }
		rmdir(argv[3]);
		printf("{\"bench\":\"files\",\"n\":%d,\"create_per_s\":%.0f,\"unlink_per_s\":%.0f}\n", n, n / (t1 - t0), n / (now() - t1));
		return 0;
	}
	fprintf(stderr, "usage: fault_bench anon THREADS SECONDS [MB] | files N DIR\n"); return 2;
}
