#!/usr/bin/env python3
"""Fine-grained sampler for the peak study (findings/22): one JSON line every INTERVAL seconds with the kernel's own
accounting of non-movable memory (/proc/meminfo, /proc/vmstat), socket and dentry/inode counts, pageblock labels per zone,
the steer counters if present, and kswapd/kcompactd CPU time.  Usage: peak_sampler.py INTERVAL >> samples.jsonl  (SIGTERM stops)"""
import sys, time, re, json, os
INT = float(sys.argv[1]) if len(sys.argv) > 1 else 10
MEM = ('MemTotal', 'MemFree', 'MemAvailable', 'Buffers', 'Cached', 'AnonPages', 'Mapped', 'Shmem', 'Slab', 'SReclaimable', 'SUnreclaim',
       'KernelStack', 'PageTables', 'SecPageTables', 'VmallocUsed', 'Percpu', 'AnonHugePages', 'Unevictable', 'Dirty', 'Writeback')
VM = ('nr_free_pages', 'nr_free_pages_blocks', 'nr_slab_reclaimable', 'nr_slab_unreclaimable', 'nr_page_table_pages', 'nr_sec_page_table_pages',
      'nr_kernel_stack', 'nr_kernel_misc_reclaimable', 'nr_anon_pages', 'nr_file_pages', 'nr_shmem', 'nr_anon_transparent_hugepages',
      'pgsteal_kswapd', 'pgsteal_direct', 'pgscan_kswapd', 'pgscan_direct', 'allocstall_normal', 'allocstall_movable', 'allocstall_dma',
      'compact_stall', 'compact_success', 'compact_fail', 'compact_daemon_wake', 'thp_fault_alloc', 'thp_fault_fallback', 'pgmigrate_success',
      'oom_kill', 'pgalloc_normal', 'pgalloc_dma', 'nr_tlb_remote_flush')
def kv(path, keys, sep=None):
    out = {}
    for line in open(path):
        p = line.split(sep) if sep else line.split()
        if not p: continue
        k = p[0].rstrip(':')
        if k in keys: out[k] = int(p[1])
    return out
def pti():
    blocks, mixed, sec = {}, {}, None
    for line in open('/proc/pagetypeinfo'):
        if line.startswith('Number of blocks type'): sec = blocks
        elif line.startswith('Number of mixed blocks'): sec = mixed   # present when page_owner is on
        elif line.startswith('Node') and sec is not None:
            m = re.match(r'Node\s+\d+, zone\s+(\w+)\s+((?:\d+\s*)+)$', line)
            if m: sec[m.group(1)] = [int(x) for x in m.group(2).split()]
    blocks['mixed'] = mixed
    return blocks   # per zone: counts per migratetype in the order of the header (Unmovable Movable Reclaimable HighAtomic CMA Isolate)
def steer():
    try:
        d = {}
        for line in open('/sys/kernel/debug/steer'):
            p = line.split()
            if len(p) >= 2 and p[1].lstrip('-').isdigit(): d[p[0]] = int(p[1])
        return d
    except Exception: return None
def sock():
    d = {}
    for line in open('/proc/net/sockstat'):
        p = line.replace(':', '').split()
        if not p: continue
        for i in range(1, len(p) - 1, 2): d[p[0] + '_' + p[i]] = int(p[i + 1])
    return d
def kcost():
    d = {}
    for name in ('kswapd0', 'kcompactd0'):
        for pid in os.listdir('/proc'):
            if not pid.isdigit(): continue
            try:
                if open(f'/proc/{pid}/comm').read().strip() == name:
                    d[name + '_run_ns'] = int(open(f'/proc/{pid}/schedstat').read().split()[0]); break
            except Exception: pass
    return d
while True:
    t = time.time()
    s = {'t': int(t), 'up': float(open('/proc/uptime').read().split()[0]), 'load': open('/proc/loadavg').read().split()[0]}
    s['mem'] = kv('/proc/meminfo', MEM); s['vm'] = kv('/proc/vmstat', VM)
    s['sock'] = sock(); s['dentry'] = [int(x) for x in open('/proc/sys/fs/dentry-state').read().split()[:2]]
    s['inode'] = [int(x) for x in open('/proc/sys/fs/inode-nr').read().split()]
    s['blocks'] = pti(); st = steer()
    if st: s['steer'] = st
    s['kcost'] = kcost()
    print(json.dumps(s, separators=(',', ':')), flush=True)
    d = INT - (time.time() - t)
    if d > 0: time.sleep(d)
