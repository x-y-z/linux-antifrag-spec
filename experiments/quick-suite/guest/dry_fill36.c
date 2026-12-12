// dry_fill36.c — findings/36 §5: use up the non-movable side's own free pages in ZONE_NORMAL, so that the next non-movable
// request there is refused (the dry state). Fills pipes (pipe buffers are unmovable order-0 pages that stay allocated while the
// pipe is open) one page per write until the kernel serves them from the zone below: stops when pgalloc_dma has grown by STOP
// pages (default 4096) since the start, or at MAX_MB (default 1536). Prints one JSON line, then pauses holding the pipes.
//   dry_fill36 [STOP_PAGES] [MAX_MB]
#define _GNU_SOURCE
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/resource.h>
#include <unistd.h>

static long vmstat(const char *key)
{
	FILE *f = fopen("/proc/vmstat", "r"); char k[128]; long v, r = -1;
	if (!f) return -1;
	while (fscanf(f, "%127s %ld", k, &v) == 2) if (!strcmp(k, key)) { r = v; break; }
	fclose(f); return r;
}

int main(int argc, char **argv)
{
	long stop = argc > 1 ? atol(argv[1]) : 4096, max_mb = argc > 2 ? atol(argv[2]) : 1536;
	struct rlimit rl = { 1 << 20, 1 << 20 };
	static char page[4096];
	long pages = 0, pipes = 0, dma0 = vmstat("pgalloc_dma"), nor0 = vmstat("pgalloc_normal"), dma = dma0;
	if (setrlimit(RLIMIT_NOFILE, &rl)) { rl.rlim_cur = rl.rlim_max = 65536; setrlimit(RLIMIT_NOFILE, &rl); }
	memset(page, 0x5a, sizeof(page));
	while (pages < max_mb * 256 && dma - dma0 < stop) {
		int fd[2];
		if (pipe2(fd, O_NONBLOCK)) break;
		fcntl(fd[1], F_SETPIPE_SZ, 1 << 20);
		pipes++;
		for (int i = 0; i < 256; i++) { if (write(fd[1], page, sizeof(page)) != sizeof(page)) break; pages++; }
		dma = vmstat("pgalloc_dma");
	}
	printf("{\"pipes\":%ld,\"pages\":%ld,\"pgalloc_dma\":%ld,\"pgalloc_normal\":%ld,\"stopped_by\":\"%s\"}\n", pipes, pages,
	       dma - dma0, vmstat("pgalloc_normal") - nor0, dma - dma0 >= stop ? "dma" : "max");
	fflush(stdout);
	for (;;) pause();
}
