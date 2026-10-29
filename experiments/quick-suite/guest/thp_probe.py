#!/usr/bin/env python3 -I
"""Fault a MADV_HUGEPAGE anonymous mapping of N GiB 2 MiB at a time, timing each
first touch, then report AnonHugePages of the mapping. Output: JSON line.
Usage: thp_probe.py GiB"""
import mmap, time, json, sys, ctypes, os
gib = float(sys.argv[1]) if len(sys.argv) > 1 else 2
HP = 2 << 20
size = int(gib * (1 << 30)) + HP
m = mmap.mmap(-1, size, flags=mmap.MAP_PRIVATE | mmap.MAP_ANONYMOUS)
m.madvise(mmap.MADV_HUGEPAGE)
addr = ctypes.addressof(ctypes.c_char.from_buffer(m))
start = (-addr) % HP
lat = []
n = 0
t0 = time.perf_counter_ns()
for off in range(start, size - HP + 1, HP):
    t = time.perf_counter_ns()
    m[off] = 1
    lat.append(time.perf_counter_ns() - t)
    n += 1
t1 = time.perf_counter_ns()
anon_huge = 0; rss = 0
for line in open('/proc/self/smaps_rollup'):
    if line.startswith('AnonHugePages:'):
        anon_huge = int(line.split()[1])  # kB
    elif line.startswith('Rss:'):
        rss = int(line.split()[1])
lat.sort()
def pct(p):
    return lat[min(len(lat) - 1, int(p * len(lat)))] if lat else 0
out = {'regions_2m': n, 'anon_huge_kb': anon_huge, 'rss_kb': rss,
       'thp_regions': anon_huge // 2048,
       'thp_success': round((anon_huge // 2048) / n, 4) if n else None,
       'fault_ns_p50': pct(0.5), 'fault_ns_p90': pct(0.9), 'fault_ns_p99': pct(0.99),
       'total_ms': (t1 - t0) // 1000000}
print(json.dumps(out))
del m
