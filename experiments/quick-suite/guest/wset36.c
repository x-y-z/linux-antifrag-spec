/* wset36.c — the resident, re-touched anonymous working set of findings/36 (suite_swap36.sh, token `wset`).
 *
 * The mixes of findings/35 have only short-lived anonymous memory, so swapping it cost writes and nothing was swapped in again.
 * This process is the missing inhabitant: it holds a fixed anonymous set (4 KiB pages, no THP) for the whole run and touches it on
 * a fixed schedule, so that a page reclaim swapped out is needed again and the swap-in is paid, counted and timed.
 *
 *   wset36 SIZE_MB HOT_PCT HOT_RATE COLD_PERIOD_S HOT_THREADS COLD_THREADS OUT_PREFIX
 *     hot part  = the first HOT_PCT % of the pages: HOT_RATE touches per second in total, each at a uniformly random hot page
 *                 (a hot page is touched on average every hot_pages / HOT_RATE seconds — tens of seconds: what reclaim should keep);
 *     cold part = the rest: every cold page is touched exactly once per COLD_PERIOD_S, in an order with no locality (index
 *                 i * STRIDE mod cold_pages, STRIDE a large number coprime with cold_pages), so a page sits untouched for one
 *                 whole period — long enough to reach the oldest generation and be swapped when memory is full — and swap
 *                 readahead cannot bring its neighbours in for free: the worst case for swap-in cost per touch.
 *   A touch reads and increments a counter in the page (so the page is dirty again and must be written again if it is reclaimed).
 *   The schedule is open-loop: each thread has a fixed number of touches due per 1 ms tick and sleeps to the next tick; a thread that
 *   is more than 1 s behind drops the backlog and counts the touches as missed. Work rate = touches done per second (target minus
 *   missed); latency = time of one touch (clock before and after the access), in a log histogram (8 sub-buckets per octave).
 *
 * Output: OUT_PREFIX.log — one line per 10 s interval (epoch, done/missed and p50/p99/max µs per class, major faults, VmRSS, VmSwap);
 *         OUT_PREFIX.hist — per interval and class the sparse histogram (bucket:count), for percentiles over any window on the host.
 * SIGTERM ends it after the current interval is written.
 */
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include <unistd.h>
#include <signal.h>
#include <pthread.h>
#include <time.h>
#include <sys/mman.h>
#include <sys/resource.h>

#define NB 352			/* buckets: 44 octaves x 8 */
#define IVAL_NS 10000000000ull
#define TICK_NS 1000000ull

static char *mem;
static size_t npages, hot_pages, cold_pages, stride;
static volatile sig_atomic_t stop;
static uint64_t t_start;

struct cls { uint64_t h[NB], done, missed, max; };
struct thr { pthread_t t; int cold, id, nthr; double rate; struct cls cur; };
static pthread_mutex_t mu = PTHREAD_MUTEX_INITIALIZER;
#define MAXIV 4096
static struct cls *acc[2];	/* [class][interval] */
static int printed = -1;	/* last interval written out; late flushes go to the next one */

static uint64_t now_ns(void) { struct timespec ts; clock_gettime(CLOCK_MONOTONIC, &ts); return ts.tv_sec * 1000000000ull + ts.tv_nsec; }
static int bucket(uint64_t ns) { if (ns < 8) return (int)ns; int o = 63 - __builtin_clzll(ns); int b = (o - 2) * 8 + (int)((ns >> (o - 3)) & 7); return b < NB ? b : NB - 1; }
static uint64_t bucket_lo(int b) { if (b < 8) return b; int o = b / 8 + 2; return (1ull << o) | ((uint64_t)(b & 7) << (o - 3)); }
static double pct(const uint64_t *h, uint64_t n, double p) { if (!n) return 0; uint64_t want = (uint64_t)(n * p), c = 0; for (int b = 0; b < NB; b++) { c += h[b]; if (c > want) return bucket_lo(b) / 1000.0; } return bucket_lo(NB - 1) / 1000.0; }

static void flush(struct thr *t, int iv)
{
	pthread_mutex_lock(&mu);
	if (iv <= printed) iv = printed + 1;
	if (iv >= MAXIV) iv = MAXIV - 1;
	struct cls *a = &acc[t->cold][iv];
	for (int b = 0; b < NB; b++) a->h[b] += t->cur.h[b];
	a->done += t->cur.done; a->missed += t->cur.missed; if (t->cur.max > a->max) a->max = t->cur.max;
	pthread_mutex_unlock(&mu);
	memset(&t->cur, 0, sizeof t->cur);
}

static void *worker(void *arg)
{
	struct thr *t = arg;
	uint64_t x = 0x9E3779B97F4A7C15ull * (t->id + 1), i = 0, tick = 0;
	uint64_t slice = cold_pages / t->nthr, base = slice * t->id;	/* cold: this thread's share of the permutation */
	double due = 0, per_tick = t->rate * TICK_NS / 1e9;
	int iv = 0;
	while (!stop) {
		uint64_t target = t_start + (tick + 1) * TICK_NS, n = now_ns();
		if (n < target) { struct timespec ts = { target / 1000000000ull, target % 1000000000ull }; clock_nanosleep(CLOCK_MONOTONIC, TIMER_ABSTIME, &ts, NULL); }
		else if (n - target > 1000000000ull) {	/* more than 1 s behind: drop the backlog */
			uint64_t skip = (n - target) / TICK_NS; t->cur.missed += (uint64_t)(skip * per_tick); tick += skip;
			if (t->cold) i += (uint64_t)(skip * per_tick);
		}
		tick++; due += per_tick;
		int niv = (int)(tick * TICK_NS / IVAL_NS);
		if (niv != iv) { flush(t, iv); iv = niv; }
		while (due >= 1) {
			due -= 1;
			size_t pg;
			if (t->cold) { pg = hot_pages + (size_t)((((base + i % slice) % cold_pages) * (unsigned __int128)stride) % cold_pages); i++; }
			else { x ^= x << 13; x ^= x >> 7; x ^= x << 17; pg = (size_t)(x % hot_pages); }
			uint64_t a = now_ns();
			uint64_t *p = (uint64_t *)(mem + pg * 4096); (*p)++;
			uint64_t d = now_ns() - a;
			t->cur.h[bucket(d)]++; t->cur.done++; if (d > t->cur.max) t->cur.max = d;
		}
	}
	flush(t, iv);
	return NULL;
}

static void on_term(int s) { (void)s; stop = 1; }
static uint64_t gcd(uint64_t a, uint64_t b) { while (b) { uint64_t r = a % b; a = b; b = r; } return a; }
static long status_kb(const char *key) { FILE *f = fopen("/proc/self/status", "r"); char l[256]; long v = -1; if (!f) return -1; while (fgets(l, sizeof l, f)) if (!strncmp(l, key, strlen(key))) { v = atol(l + strlen(key)); break; } fclose(f); return v; }
static void *init_part(void *arg) { size_t k = (size_t)arg, per = npages / 4, lo = k * per, hi = k == 3 ? npages : lo + per; for (size_t p = lo; p < hi; p++) *(uint64_t *)(mem + p * 4096) = 1; return NULL; }

int main(int argc, char **argv)
{
	if (argc < 8) { fprintf(stderr, "usage: wset36 SIZE_MB HOT_PCT HOT_RATE COLD_PERIOD_S HOT_THREADS COLD_THREADS OUT_PREFIX\n"); return 2; }
	size_t mb = strtoul(argv[1], NULL, 10); int hot_pct = atoi(argv[2]); double hot_rate = atof(argv[3]), period = atof(argv[4]);
	int nh = atoi(argv[5]), nc = atoi(argv[6]); char path[4096];
	npages = (mb << 20) / 4096; hot_pages = npages * hot_pct / 100; cold_pages = npages - hot_pages;
	stride = cold_pages * 0.6180339887; while (gcd(stride, cold_pages) != 1) stride++;
	mem = mmap(NULL, npages * 4096, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
	if (mem == MAP_FAILED) { perror("mmap"); return 1; }
	madvise(mem, npages * 4096, MADV_NOHUGEPAGE);
	acc[0] = calloc(MAXIV, sizeof(struct cls)); acc[1] = calloc(MAXIV, sizeof(struct cls));
	snprintf(path, sizeof path, "%s.log", argv[7]); FILE *lg = fopen(path, "w");
	snprintf(path, sizeof path, "%s.hist", argv[7]); FILE *hf = fopen(path, "w");
	if (!lg || !hf || !acc[0] || !acc[1]) { perror("out"); return 1; }
	signal(SIGTERM, on_term); signal(SIGINT, on_term);
	uint64_t t0 = now_ns(); pthread_t it[4];
	for (size_t k = 0; k < 4; k++) pthread_create(&it[k], NULL, init_part, (void *)k);
	for (int k = 0; k < 4; k++) pthread_join(it[k], NULL);
	double cold_rate = cold_pages / period;
	fprintf(lg, "# wset36 size_mb %zu pages %zu hot_pages %zu cold_pages %zu hot_rate %.0f/s (mean re-touch %.1f s) cold_period %.0f s (cold_rate %.0f/s) stride %zu threads %d+%d init %.1f s epoch %ld\n",
		mb, npages, hot_pages, cold_pages, hot_rate, hot_pages / hot_rate, period, cold_rate, stride, nh, nc, (now_ns() - t0) / 1e9, (long)time(NULL));
	fprintf(lg, "# iv epoch hot_done hot_missed hot_p50us hot_p99us hot_maxus cold_done cold_missed cold_p50us cold_p99us cold_maxus majflt minflt rss_kb swap_kb\n"); fflush(lg);
	printf("ready\n"); fflush(stdout);
	int nt = nh + nc; struct thr *th = calloc(nt, sizeof *th);
	t_start = now_ns();
	for (int k = 0; k < nt; k++) {
		th[k].cold = k >= nh; th[k].id = th[k].cold ? k - nh : k; th[k].nthr = th[k].cold ? nc : nh;
		th[k].rate = th[k].cold ? cold_rate / nc : hot_rate / nh;
		pthread_create(&th[k].t, NULL, worker, &th[k]);
	}
	long maj0 = 0, min0 = 0;
	for (int iv = 0; iv < MAXIV - 1; iv++) {
		uint64_t end = t_start + (uint64_t)(iv + 1) * IVAL_NS + 1500000000ull;	/* 1.5 s grace: every thread has flushed unless it is stuck in a fault */
		while (!stop && now_ns() < end) usleep(100000);
		if (stop) { for (int k = 0; k < nt; k++) pthread_join(th[k].t, NULL); }
		struct rusage ru; getrusage(RUSAGE_SELF, &ru);
		pthread_mutex_lock(&mu);
		struct cls h = acc[0][iv], c = acc[1][iv]; printed = iv;
		pthread_mutex_unlock(&mu);
		fprintf(lg, "%d %ld %lu %lu %.1f %.1f %.1f %lu %lu %.1f %.1f %.1f %ld %ld %ld %ld\n", iv, (long)time(NULL), h.done, h.missed, pct(h.h, h.done, .5), pct(h.h, h.done, .99), h.max / 1000.0,
			c.done, c.missed, pct(c.h, c.done, .5), pct(c.h, c.done, .99), c.max / 1000.0, ru.ru_majflt - maj0, ru.ru_minflt - min0, status_kb("VmRSS:"), status_kb("VmSwap:"));
		maj0 = ru.ru_majflt; min0 = ru.ru_minflt; fflush(lg);
		for (int k = 0; k < 2; k++) { struct cls *a = k ? &c : &h; fprintf(hf, "%d %ld %s %lu %lu %lu", iv, (long)time(NULL), k ? "cold" : "hot", a->done, a->missed, a->max);
			for (int b = 0; b < NB; b++) if (a->h[b]) fprintf(hf, " %d:%lu", b, a->h[b]); fprintf(hf, "\n"); }
		fflush(hf);
		if (stop) break;
	}
	return 0;
}
