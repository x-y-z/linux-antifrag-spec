## Reference `s0-boot`: 55884 non-movable pages in 146 blocks, 2 regions

## `s1-churned`: 57899 non-movable pages in 217 blocks, 6 regions (Δ vs `s0-boot`: +2015 pages, +71 blocks)

Per region (pages / blocks; new blocks = non-movable here, clean in `s0-boot`):

| region | `s0-boot` pages / blocks | `s1-churned` pages / blocks | new blocks |
|---|---|---|---|
| 3 | 512 / 1 | 512 / 1 | 0 |
| 4 | 55372 / 145 | 54566 / 152 | 8 |
| 5 | 0 / 0 | 681 / 18 | 18 |
| 6 | 0 / 0 | 1363 / 21 | 21 |
| 7 | 0 / 0 | 503 / 19 | 19 |
| 8 | 0 / 0 | 274 / 6 | 6 |

72 new blocks in regions {4: 8, 5: 18, 6: 21, 7: 19, 8: 6}; 1 reference blocks now clean.

| site category | pages `s0-boot` | pages `s1-churned` | Δ vs `s0-boot` | pages in new blocks | new blocks touched | regions | top comms in new blocks (pages) |
|---|---|---|---|---|---|---|---|
| bdev page cache: ext4 inode table (__getblk_slow) | 721 | 1702 | +981 | 677 | 41 | 5 | cat:358, rm:137, sleep:48 |
| exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) | 221 | 787 | +566 | 524 | 8 | 4 | stress-ng-vm:512, sshd-session:5, bash:5 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | 1280 | 1989 | +709 | 336 | 30 | 5 | stress-ng-pthre:231, stress-ng-fork:65, collect2:12 |
| vmap_area slab (vmalloc bookkeeping) | 59 | 499 | +440 | 185 | 41 | 5 | stress-ng-pthre:178, stress-ng-fork:7 |
| buffer_head slab | 1089 | 417 | -672 | 157 | 37 | 5 | dd:76, bash:46, jbd2/vdb-8:32 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | 43 | 228 | +185 | 121 | 46 | 5 | bash:82, rm:29, kworker/u32:3:7 |
| task: SVE state | 0 | 232 | +232 | 120 | 11 | 5 | stress-ng-pthre:120 |
| dentry slab | 944 | 603 | -341 | 98 | 34 | 5 | rm:43, stress-ng-pthre:25, bash:11 |
| page_owner stackdepot (observer) | 37022 | 37211 | +189 | 92 | 16 | 4 | stress-ng-vm:16, ld:16, rm:12 |
| ext4 inode slab | 266 | 370 | +104 | 88 | 6 | 5 | cat:48, rm:40 |
| other inode slab (debugfs, tracefs, shmem, sock, pipe) | 555 | 664 | +109 | 87 | 19 | 5 | stat:56, gcc:16, bash:15 |
| block I/O (bio, request, mempool) | 421 | 511 | +90 | 77 | 11 | 4 | sync:28, kworker/u32:4:16, cat:10 |
| task: vma / maple tree slab | 293 | 441 | +148 | 72 | 30 | 5 | stress-ng-fork:48, stress-ng-pthre:21, as:1 |
| jbd2 journal structures | 44 | 153 | +109 | 62 | 23 | 5 | rm:25, bash:14, cat:11 |
| vmalloc page tables (kernel PTEs for vmap areas, permanent) | 6 | 254 | +248 | 54 | 20 | 4 | stress-ng-pthre:53, stress-ng-fork:1 |
| bdev page cache: ext4 directory blocks (__getblk_slow) | 554 | 524 | -30 | 44 | 31 | 5 | rm:22, cat:10, xargs:5 |
| xarray / radix tree nodes | 300 | 312 | +12 | 36 | 9 | 4 | stress-ng-fork:12, stress-ng-pthre:12, stress-ng:4 |
| bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) | 291 | 237 | -54 | 36 | 11 | 3 | sync:36 |
| proc inodes / proc | 291 | 350 | +59 | 32 | 7 | 5 | stress-ng-pthre:28, stress-ng-fork:4 |
| kmalloc other (unknown caller) | 668 | 722 | +54 | 21 | 7 | 4 | stress-ng-pthre:15, stress-ng-fork:4, ?:1 |
| workqueue / RCU / kthread | 66 | 94 | +28 | 16 | 4 | 3 | stress-ng-pthre:16 |
| boot/static (hashes, btf, bpf pack, cma, its, mempool init, ring buffer, probes) | 6475 | 6513 | +38 | 14 | 11 | 5 | rm:7, cat:6, pkill:1 |
| ext4 buddy cache (ext4_mb_init_group) | 332 | 40 | -292 | 14 | 12 | 4 | rm:14 |
| memcg slab obj_ext | 77 | 122 | +45 | 9 | 4 | 2 | bash:9 |
| task: page tables | 50 | 48 | -2 | 6 | 6 | 4 | sshd-session:4, cat:1, bash:1 |
| kernfs/sysfs/cgroup (node, inode) | 2592 | 1616 | -976 | 0 | 0 | 0 |  |
| network (sk, skb, sockets, page_pool, netlink) | 423 | 439 | +16 | 0 | 0 | 0 |  |
| percpu chunks | 364 | 364 | +0 | 0 | 0 | 0 |  |
| vfs other (files, mounts, names, pipes, epoll) | 163 | 183 | +20 | 0 | 0 | 0 |  |
| vmalloc other | 123 | 123 | +0 | 0 | 0 | 0 |  |
| other | 106 | 106 | +0 | 0 | 0 | 0 |  |
| tracing / ftrace / tracefs | 34 | 34 | +0 | 0 | 0 | 0 |  |
| nsfs / pidfs stashed inodes and dentries | 7 | 7 | +0 | 0 | 0 | 0 |  |
| bdev page cache: ext4 bitmaps / group desc / extents (__getblk_slow) | 4 | 4 | +0 | 0 | 0 | 0 |  |

New blocks whose only non-movable content is one category: exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs): 1, buffer_head slab: 1

Greedy: categories whose removal cleans the most remaining new blocks (ZONE_NORMAL = regions ≥ 4):

| step | remove category | new blocks cleaned | new blocks left | ZONE_NORMAL regions still tainted by new blocks | left per region |
|---|---|---|---|---|---|
| 1 | buffer_head slab | 1 | 71 | 5 | 4:8,5:18,6:20,7:19,8:6 |
| 2 | exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) | 1 | 70 | 5 | 4:8,5:18,6:19,7:19,8:6 |

Blocks left need several categories at once: {dentry slab, ext4 other (extent status, mballoc prealloc, jinode, xattr)} ×4; {bdev page cache: ext4 inode table (__getblk_slow), ext4 other (extent status, mballoc prealloc, jinode, xattr), task: task_struct/mm/signal/files/cred slab (copy_process), vmap_area slab (vmalloc bookkeeping)} ×2; {dentry slab, ext4 inode slab, ext4 other (extent status, mballoc prealloc, jinode, xattr), jbd2 journal structures, other inode slab (debugfs, tracefs, shmem, sock, pipe), proc inodes / proc} ×2; {dentry slab, ext4 other (extent status, mballoc prealloc, jinode, xattr), jbd2 journal structures, xarray / radix tree nodes} ×2; {dentry slab, ext4 other (extent status, mballoc prealloc, jinode, xattr), jbd2 journal structures, other inode slab (debugfs, tracefs, shmem, sock, pipe)} ×2; {dentry slab, ext4 other (extent status, mballoc prealloc, jinode, xattr), other inode slab (debugfs, tracefs, shmem, sock, pipe)} ×2

New blocks in ZONE_NORMAL (block: pages, categories):

- region 4 block 2270 (Unmovable): 25 pages; bdev page cache: ext4 inode table (__getblk_slow) 15; task: task_struct/mm/signal/files/cred slab (copy_process) 8; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:9, rm:7, cat:6
- region 4 block 2271 (Unmovable): 12 pages; bdev page cache: ext4 inode table (__getblk_slow) 6; vmap_area slab (vmalloc bookkeeping) 3; task: task_struct/mm/signal/files/cred slab (copy_process) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 1 — comms stress-ng-pthre:3, cat:3, rm:3
- region 4 block 2323 (Reclaimable): 27 pages; ext4 inode slab 8; dentry slab 5; xarray / radix tree nodes 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 4; proc inodes / proc 4; jbd2 journal structures 1; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1 — comms rm:10, bash:6, stress-ng:4
- region 4 block 2334 (Unmovable): 4 pages; vmap_area slab (vmalloc bookkeeping) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 1; boot/static (hashes, btf, bpf pack, cma, its, mempool init, ring buffer, probes) 1 — comms rm:2, stress-ng-fork:1, stress-ng-pthre:1
- region 4 block 2358 (Unmovable): 40 pages; bdev page cache: ext4 inode table (__getblk_slow) 20; task: SVE state 8; task: vma / maple tree slab 4; vmap_area slab (vmalloc bookkeeping) 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; bdev page cache: ext4 directory blocks (__getblk_slow) 2 — comms stress-ng-pthre:13, cat:13, bash:5
- region 4 block 2518 (Reclaimable): 20 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 7; buffer_head slab 6; dentry slab 4; other inode slab (debugfs, tracefs, shmem, sock, pipe) 3 — comms rm:10, bash:8, jbd2/vdb-8:2
- region 4 block 2519 (Reclaimable): 10 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 4; dentry slab 3; other inode slab (debugfs, tracefs, shmem, sock, pipe) 2; jbd2 journal structures 1 — comms bash:4, kworker/u32:3:3, stress-ng-pthre:2
- region 4 block 2521 (Unmovable): 19 pages; block I/O (bio, request, mempool) 8; bdev page cache: ext4 inode table (__getblk_slow) 7; vmap_area slab (vmalloc bookkeeping) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms kworker/u32:1:8, cat:5, stress-ng-pthre:2
- region 5 block 2588 (Reclaimable): 29 pages; ext4 inode slab 16; other inode slab (debugfs, tracefs, shmem, sock, pipe) 8; jbd2 journal structures 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; dentry slab 1; buffer_head slab 1 — comms stat:9, rm:9, cat:8
- region 5 block 2634 (Unmovable): 22 pages; bdev page cache: ext4 inode table (__getblk_slow) 9; task: task_struct/mm/signal/files/cred slab (copy_process) 8; vmap_area slab (vmalloc bookkeeping) 3; bdev page cache: ext4 directory blocks (__getblk_slow) 2 — comms stress-ng-pthre:11, cat:3, rm:3
- region 5 block 2782 (Unmovable): 39 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 10; bdev page cache: ext4 inode table (__getblk_slow) 9; task: SVE state 8; page_owner stackdepot (observer) 4; vmap_area slab (vmalloc bookkeeping) 3; ext4 buddy cache (ext4_mb_init_group) 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; dentry slab 1; task: vma / maple tree slab 1 — comms stress-ng-pthre:21, cat:9, rm:6
- region 5 block 2783 (Unmovable): 79 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 45; bdev page cache: ext4 inode table (__getblk_slow) 23; page_owner stackdepot (observer) 4; task: vma / maple tree slab 2; bdev page cache: ext4 directory blocks (__getblk_slow) 2; vmap_area slab (vmalloc bookkeeping) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:20, cat:15, xargs:10
- region 5 block 2784 (Reclaimable): 13 pages; dentry slab 8; buffer_head slab 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms rm:5, jbd2/vdb-8:3, bash:2
- region 5 block 2785 (Reclaimable): 5 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; jbd2 journal structures 2; buffer_head slab 1 — comms bash:3, kworker/u32:0:1, cat:1
- region 5 block 2816 (Unmovable): 71 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 34; bdev page cache: ext4 inode table (__getblk_slow) 15; vmap_area slab (vmalloc bookkeeping) 12; buffer_head slab 4; dentry slab 2; task: vma / maple tree slab 2; bdev page cache: ext4 directory blocks (__getblk_slow) 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms stress-ng-fork:27, stress-ng-pthre:22, cat:7
- region 5 block 2817 (Unmovable): 47 pages; bdev page cache: ext4 inode table (__getblk_slow) 19; vmap_area slab (vmalloc bookkeeping) 5; block I/O (bio, request, mempool) 4; other inode slab (debugfs, tracefs, shmem, sock, pipe) 4; buffer_head slab 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; task: vma / maple tree slab 2; task: task_struct/mm/signal/files/cred slab (copy_process) 1; task: page tables 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1 — comms stress-ng-pthre:10, rm:7, cat:7
- region 5 block 2824 (Reclaimable): 44 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 18; dentry slab 9; buffer_head slab 5; xarray / radix tree nodes 4; proc inodes / proc 4; jbd2 journal structures 3; block I/O (bio, request, mempool) 1 — comms stat:18, bash:9, stress-ng-pthre:6
- region 5 block 2838 (Unmovable): 15 pages; bdev page cache: ext4 inode table (__getblk_slow) 7; vmap_area slab (vmalloc bookkeeping) 3; bdev page cache: ext4 directory blocks (__getblk_slow) 2; dentry slab 1; task: vma / maple tree slab 1; boot/static (hashes, btf, bpf pack, cma, its, mempool init, ring buffer, probes) 1 — comms rm:4, stress-ng-pthre:2, sshd-session:2
- region 5 block 2956 (Reclaimable): 43 pages; ext4 inode slab 16; proc inodes / proc 8; other inode slab (debugfs, tracefs, shmem, sock, pipe) 8; ext4 other (extent status, mballoc prealloc, jinode, xattr) 5; dentry slab 3; buffer_head slab 2; jbd2 journal structures 1 — comms cat:16, stress-ng-pthre:9, stat:8
- region 5 block 2957 (Reclaimable): 23 pages; dentry slab 9; buffer_head slab 7; xarray / radix tree nodes 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; jbd2 journal structures 1 — comms rm:6, bash:5, stress-ng-fork:4
- region 5 block 2968 (Reclaimable): 19 pages; dentry slab 6; ext4 other (extent status, mballoc prealloc, jinode, xattr) 5; xarray / radix tree nodes 4; buffer_head slab 3; jbd2 journal structures 1 — comms jbd2/vdb-8:6, rm:5, bash:4
- region 5 block 2969 (Reclaimable): 12 pages; buffer_head slab 5; dentry slab 5; jbd2 journal structures 1; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1 — comms jbd2/vdb-8:3, bash:3, rm:3
- region 5 block 2970 (Reclaimable): 6 pages; buffer_head slab 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; dentry slab 2 — comms rm:3, jbd2/vdb-8:2, bash:1
- region 5 block 2971 (Reclaimable): 10 pages; dentry slab 5; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; jbd2 journal structures 1; buffer_head slab 1 — comms rm:4, bash:2, stress-ng-pthre:1
- region 5 block 3034 (Unmovable): 91 pages; bdev page cache: ext4 inode table (__getblk_slow) 19; task: SVE state 16; buffer_head slab 16; block I/O (bio, request, mempool) 10; ext4 other (extent status, mballoc prealloc, jinode, xattr) 5; vmalloc page tables (kernel PTEs for vmap areas, permanent) 5; vmap_area slab (vmalloc bookkeeping) 4; workqueue / RCU / kthread 4; page_owner stackdepot (observer) 4; memcg slab obj_ext 3; ext4 buddy cache (ext4_mb_init_group) 2; task: vma / maple tree slab 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; task: task_struct/mm/signal/files/cred slab (copy_process) 1 — comms stress-ng-pthre:29, dd:16, cat:11
- region 5 block 3035 (Unmovable): 113 pages; bdev page cache: ext4 inode table (__getblk_slow) 47; vmap_area slab (vmalloc bookkeeping) 12; vmalloc page tables (kernel PTEs for vmap areas, permanent) 12; task: task_struct/mm/signal/files/cred slab (copy_process) 10; kmalloc other (unknown caller) 6; task: vma / maple tree slab 4; other inode slab (debugfs, tracefs, shmem, sock, pipe) 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; buffer_head slab 4; boot/static (hashes, btf, bpf pack, cma, its, mempool init, ring buffer, probes) 3; memcg slab obj_ext 2; ext4 buddy cache (ext4_mb_init_group) 2; dentry slab 1; task: page tables 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1 — comms stress-ng-pthre:36, cat:25, rm:18
- region 6 block 3088 (Reclaimable): 45 pages; ext4 inode slab 24; buffer_head slab 6; ext4 other (extent status, mballoc prealloc, jinode, xattr) 5; proc inodes / proc 4; dentry slab 3; jbd2 journal structures 2; block I/O (bio, request, mempool) 1 — comms rm:26, bash:6, stress-ng-pthre:5
- region 6 block 3089 (Reclaimable): 14 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 7; buffer_head slab 5; dentry slab 2 — comms bash:11, jbd2/vdb-8:1, rm:1
- region 6 block 3138 (Reclaimable): 9 pages; xarray / radix tree nodes 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; buffer_head slab 2; jbd2 journal structures 1 — comms bash:4, dd:4, systemd-journal:1
- region 6 block 3139 (Reclaimable): 4 pages; buffer_head slab 4 — comms bash:2, jbd2/vdb-8:2
- region 6 block 3168 (Unmovable): 46 pages; bdev page cache: ext4 inode table (__getblk_slow) 14; jbd2 journal structures 8; task: SVE state 8; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 6; page_owner stackdepot (observer) 4; vmap_area slab (vmalloc bookkeeping) 3; task: vma / maple tree slab 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; boot/static (hashes, btf, bpf pack, cma, its, mempool init, ring buffer, probes) 1 — comms stress-ng-pthre:11, rm:11, cat:10
- region 6 block 3176 (Unmovable): 27 pages; bdev page cache: ext4 inode table (__getblk_slow) 9; page_owner stackdepot (observer) 8; task: vma / maple tree slab 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:7, stress-ng-fork:6, cat:6
- region 6 block 3177 (Unmovable): 48 pages; bdev page cache: ext4 inode table (__getblk_slow) 18; task: task_struct/mm/signal/files/cred slab (copy_process) 9; buffer_head slab 8; vmap_area slab (vmalloc bookkeeping) 7; dentry slab 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; task: vma / maple tree slab 2 — comms stress-ng-pthre:15, cat:9, dd:8
- region 6 block 3186 (Unmovable): 2 pages; vmap_area slab (vmalloc bookkeeping) 1; bdev page cache: ext4 inode table (__getblk_slow) 1 — comms stress-ng-pthre:1, cat:1
- region 6 block 3248 (Unmovable): 512 pages; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 512 — comms stress-ng-vm:512
- region 6 block 3368 (Reclaimable): 11 pages; jbd2 journal structures 4; dentry slab 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; buffer_head slab 1 — comms bash:4, stress-ng-pthre:2, rm:2
- region 6 block 3388 (Unmovable): 72 pages; bdev page cache: ext4 inode table (__getblk_slow) 20; task: task_struct/mm/signal/files/cred slab (copy_process) 17; vmap_area slab (vmalloc bookkeeping) 12; block I/O (bio, request, mempool) 8; task: vma / maple tree slab 5; page_owner stackdepot (observer) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; memcg slab obj_ext 1; ext4 buddy cache (ext4_mb_init_group) 1 — comms stress-ng-pthre:15, stress-ng-fork:13, cat:13
- region 6 block 3389 (Unmovable): 92 pages; bdev page cache: ext4 inode table (__getblk_slow) 32; task: task_struct/mm/signal/files/cred slab (copy_process) 14; vmap_area slab (vmalloc bookkeeping) 10; buffer_head slab 8; task: SVE state 8; workqueue / RCU / kthread 4; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 4; bdev page cache: ext4 directory blocks (__getblk_slow) 3; task: vma / maple tree slab 3; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; boot/static (hashes, btf, bpf pack, cma, its, mempool init, ring buffer, probes) 1; kmalloc other (unknown caller) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; task: page tables 1 — comms stress-ng-pthre:38, cat:18, rm:8
- region 6 block 3417 (Unmovable): 52 pages; task: SVE state 16; task: task_struct/mm/signal/files/cred slab (copy_process) 12; bdev page cache: ext4 inode table (__getblk_slow) 11; vmap_area slab (vmalloc bookkeeping) 7; page_owner stackdepot (observer) 4; bdev page cache: ext4 directory blocks (__getblk_slow) 1; task: vma / maple tree slab 1 — comms stress-ng-pthre:31, rm:5, sshd-session:4
- region 6 block 3424 (Unmovable): 51 pages; bdev page cache: ext4 inode table (__getblk_slow) 21; jbd2 journal structures 8; task: task_struct/mm/signal/files/cred slab (copy_process) 8; vmap_area slab (vmalloc bookkeeping) 6; task: vma / maple tree slab 3; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; ext4 buddy cache (ext4_mb_init_group) 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1; task: page tables 1 — comms cat:16, stress-ng-pthre:16, rm:13
- region 6 block 3425 (Unmovable): 28 pages; bdev page cache: ext4 inode table (__getblk_slow) 13; vmap_area slab (vmalloc bookkeeping) 6; task: task_struct/mm/signal/files/cred slab (copy_process) 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms stress-ng-pthre:11, cat:6, rm:5
- region 6 block 3482 (Unmovable): 45 pages; bdev page cache: ext4 inode table (__getblk_slow) 20; page_owner stackdepot (observer) 8; vmap_area slab (vmalloc bookkeeping) 7; task: vma / maple tree slab 3; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; boot/static (hashes, btf, bpf pack, cma, its, mempool init, ring buffer, probes) 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms cat:18, stress-ng-pthre:8, stress-ng-vm:4
- region 6 block 3483 (Unmovable): 22 pages; bdev page cache: ext4 inode table (__getblk_slow) 9; page_owner stackdepot (observer) 8; vmap_area slab (vmalloc bookkeeping) 3; task: vma / maple tree slab 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms cat:5, kworker/u32:1:4, stress-ng-pthre:4
- region 6 block 3488 (Unmovable): 58 pages; bdev page cache: ext4 inode table (__getblk_slow) 19; task: task_struct/mm/signal/files/cred slab (copy_process) 12; block I/O (bio, request, mempool) 8; page_owner stackdepot (observer) 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; memcg slab obj_ext 3; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; bdev page cache: ext4 directory blocks (__getblk_slow) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vmap_area slab (vmalloc bookkeeping) 1; dentry slab 1 — comms stress-ng-pthre:12, sync:10, cat:8
- region 6 block 3489 (Unmovable): 112 pages; bdev page cache: ext4 inode table (__getblk_slow) 36; task: SVE state 16; page_owner stackdepot (observer) 12; buffer_head slab 12; task: task_struct/mm/signal/files/cred slab (copy_process) 8; block I/O (bio, request, mempool) 8; vmap_area slab (vmalloc bookkeeping) 6; vmalloc page tables (kernel PTEs for vmap areas, permanent) 5; other inode slab (debugfs, tracefs, shmem, sock, pipe) 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 1; ext4 buddy cache (ext4_mb_init_group) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:31, cat:18, dd:12
- region 6 block 3524 (Unmovable): 50 pages; bdev page cache: ext4 inode table (__getblk_slow) 15; task: task_struct/mm/signal/files/cred slab (copy_process) 9; task: SVE state 8; workqueue / RCU / kthread 4; kmalloc other (unknown caller) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; bdev page cache: ext4 directory blocks (__getblk_slow) 2; task: vma / maple tree slab 2; vmap_area slab (vmalloc bookkeeping) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; ext4 buddy cache (ext4_mb_init_group) 1 — comms stress-ng-pthre:26, bash:7, rm:5
- region 6 block 3525 (Unmovable): 63 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 17; task: SVE state 16; bdev page cache: ext4 inode table (__getblk_slow) 10; buffer_head slab 4; page_owner stackdepot (observer) 4; kmalloc other (unknown caller) 4; vmap_area slab (vmalloc bookkeeping) 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; task: vma / maple tree slab 2; ext4 buddy cache (ext4_mb_init_group) 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1 — comms stress-ng-pthre:43, cat:4, dd:4
- region 7 block 3598 (Reclaimable): 10 pages; proc inodes / proc 4; buffer_head slab 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3 — comms bash:4, stress-ng-pthre:4, jbd2/vdb-8:1
- region 7 block 3599 (Reclaimable): 22 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 8; ext4 other (extent status, mballoc prealloc, jinode, xattr) 4; proc inodes / proc 4; buffer_head slab 3; dentry slab 2; jbd2 journal structures 1 — comms stat:8, rm:4, bash:4
- region 7 block 3608 (Unmovable): 52 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 12; bdev page cache: ext4 inode table (__getblk_slow) 10; page_owner stackdepot (observer) 8; vmap_area slab (vmalloc bookkeeping) 7; task: vma / maple tree slab 4; workqueue / RCU / kthread 4; buffer_head slab 4; bdev page cache: ext4 directory blocks (__getblk_slow) 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms stress-ng-pthre:20, rm:8, stress-ng-fork:8
- region 7 block 3609 (Unmovable): 70 pages; bdev page cache: ext4 inode table (__getblk_slow) 22; task: task_struct/mm/signal/files/cred slab (copy_process) 10; vmap_area slab (vmalloc bookkeeping) 9; page_owner stackdepot (observer) 8; vmalloc page tables (kernel PTEs for vmap areas, permanent) 5; buffer_head slab 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; task: vma / maple tree slab 3; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 2; boot/static (hashes, btf, bpf pack, cma, its, mempool init, ring buffer, probes) 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1; task: page tables 1; ext4 buddy cache (ext4_mb_init_group) 1 — comms stress-ng-pthre:24, cat:16, rm:7
- region 7 block 3730 (Reclaimable): 16 pages; buffer_head slab 5; dentry slab 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 4; other inode slab (debugfs, tracefs, shmem, sock, pipe) 2; jbd2 journal structures 1 — comms bash:7, rm:4, stress-ng-pthre:3
- region 7 block 3731 (Reclaimable): 5 pages; buffer_head slab 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1; dentry slab 1 — comms bash:3, jbd2/vdb-8:1, rm:1
- region 7 block 3821 (Reclaimable): 17 pages; ext4 inode slab 8; xarray / radix tree nodes 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; buffer_head slab 1; block I/O (bio, request, mempool) 1; dentry slab 1 — comms cat:9, stress-ng-pthre:4, bash:2
- region 7 block 3828 (Reclaimable): 7 pages; buffer_head slab 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; dentry slab 1 — comms bash:3, rm:2, jbd2/vdb-8:2
- region 7 block 3829 (Reclaimable): 11 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 8; buffer_head slab 2; dentry slab 1 — comms stat:8, bash:2, stress-ng-pthre:1
- region 7 block 3875 (Unmovable): 14 pages; bdev page cache: ext4 inode table (__getblk_slow) 7; task: task_struct/mm/signal/files/cred slab (copy_process) 4; task: vma / maple tree slab 1; vmap_area slab (vmalloc bookkeeping) 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1 — comms stress-ng-pthre:5, cat:3, xargs:2
- region 7 block 3900 (Reclaimable): 16 pages; xarray / radix tree nodes 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 4; dentry slab 3; jbd2 journal structures 2; buffer_head slab 2; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1 — comms stress-ng-pthre:5, bash:3, cat:2
- region 7 block 3901 (Reclaimable): 16 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 8; xarray / radix tree nodes 4; jbd2 journal structures 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2 — comms stat:8, bash:4, stress-ng-pthre:4
- region 7 block 3972 (Unmovable): 38 pages; bdev page cache: ext4 inode table (__getblk_slow) 18; task: task_struct/mm/signal/files/cred slab (copy_process) 8; vmap_area slab (vmalloc bookkeeping) 7; task: vma / maple tree slab 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1; dentry slab 1 — comms stress-ng-pthre:17, cat:12, rm:3
- region 7 block 3973 (Unmovable): 31 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 16; bdev page cache: ext4 inode table (__getblk_slow) 8; vmap_area slab (vmalloc bookkeeping) 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3 — comms stress-ng-pthre:20, cat:6, bash:3
- region 7 block 3992 (Reclaimable): 7 pages; xarray / radix tree nodes 4; jbd2 journal structures 1; dentry slab 1; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1 — comms stress-ng-fork:4, kworker/u32:0:1, rm:1
- region 7 block 4082 (Unmovable): 35 pages; bdev page cache: ext4 inode table (__getblk_slow) 16; task: task_struct/mm/signal/files/cred slab (copy_process) 9; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; vmap_area slab (vmalloc bookkeeping) 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1 — comms stress-ng-pthre:11, rm:5, cat:5
- region 7 block 4084 (Unmovable): 26 pages; bdev page cache: ext4 inode table (__getblk_slow) 12; task: task_struct/mm/signal/files/cred slab (copy_process) 4; block I/O (bio, request, mempool) 4; kmalloc other (unknown caller) 1; task: vma / maple tree slab 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1; dentry slab 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1 — comms cat:7, kthreadd:4, bash:4
- region 7 block 4085 (Unmovable): 42 pages; bdev page cache: ext4 inode table (__getblk_slow) 11; task: task_struct/mm/signal/files/cred slab (copy_process) 8; vmap_area slab (vmalloc bookkeeping) 6; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 6; task: vma / maple tree slab 5; page_owner stackdepot (observer) 4; bdev page cache: ext4 directory blocks (__getblk_slow) 1; boot/static (hashes, btf, bpf pack, cma, its, mempool init, ring buffer, probes) 1 — comms stress-ng-pthre:16, cat:10, sync:6
- region 7 block 4090 (Unmovable): 68 pages; block I/O (bio, request, mempool) 24; bdev page cache: ext4 inode table (__getblk_slow) 22; task: SVE state 8; task: task_struct/mm/signal/files/cred slab (copy_process) 4; buffer_head slab 4; vmap_area slab (vmalloc bookkeeping) 3; bdev page cache: ext4 directory blocks (__getblk_slow) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms cat:18, stress-ng-pthre:11, sync:8
- region 8 block 4101 (Unmovable): 39 pages; bdev page cache: ext4 inode table (__getblk_slow) 31; task: vma / maple tree slab 2; vmap_area slab (vmalloc bookkeeping) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1; boot/static (hashes, btf, bpf pack, cma, its, mempool init, ring buffer, probes) 1 — comms cat:17, rm:9, stress-ng-pthre:3
- region 8 block 4118 (Unmovable): 67 pages; bdev page cache: ext4 inode table (__getblk_slow) 24; task: task_struct/mm/signal/files/cred slab (copy_process) 12; task: SVE state 8; jbd2 journal structures 8; buffer_head slab 4; other inode slab (debugfs, tracefs, shmem, sock, pipe) 4; task: vma / maple tree slab 3; dentry slab 1; kmalloc other (unknown caller) 1; vmap_area slab (vmalloc bookkeeping) 1; ext4 buddy cache (ext4_mb_init_group) 1 — comms cat:22, stress-ng-pthre:20, rm:5
- region 8 block 4119 (Unmovable): 47 pages; bdev page cache: ext4 inode table (__getblk_slow) 27; vmap_area slab (vmalloc bookkeeping) 7; kmalloc other (unknown caller) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; boot/static (hashes, btf, bpf pack, cma, its, mempool init, ring buffer, probes) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 2; ext4 buddy cache (ext4_mb_init_group) 1; task: vma / maple tree slab 1 — comms cat:22, stress-ng-pthre:14, rm:5
- region 8 block 4142 (Reclaimable): 39 pages; ext4 inode slab 16; ext4 other (extent status, mballoc prealloc, jinode, xattr) 7; buffer_head slab 5; dentry slab 4; proc inodes / proc 4; jbd2 journal structures 2; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1 — comms cat:16, bash:15, rm:4
- region 8 block 4494 (Unmovable): 20 pages; bdev page cache: ext4 inode table (__getblk_slow) 11; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; vmap_area slab (vmalloc bookkeeping) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 2; task: vma / maple tree slab 2; boot/static (hashes, btf, bpf pack, cma, its, mempool init, ring buffer, probes) 1 — comms cat:6, rm:5, bash:2
- region 8 block 4495 (Unmovable): 62 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 20; bdev page cache: ext4 inode table (__getblk_slow) 14; jbd2 journal structures 8; vmap_area slab (vmalloc bookkeeping) 5; page_owner stackdepot (observer) 4; task: vma / maple tree slab 4; bdev page cache: ext4 directory blocks (__getblk_slow) 2; ext4 buddy cache (ext4_mb_init_group) 1; task: page tables 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1; dentry slab 1 — comms stress-ng-pthre:26, rm:12, cat:8

| category | site (first 3 frames) | pages in new blocks | blocks |
|---|---|---|---|
| bdev page cache: ext4 inode table (__getblk_slow) | `filemap_alloc_folio_noprof.part.0 <- __filemap_get_folio_mpol <- __getblk_slow` | 677 | 41 |
| exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) | `mm_get_huge_zero_folio <- do_huge_pmd_anonymous_page <- __handle_mm_fault` | 512 | 1 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `copy_process <- kernel_clone <- __do_sys_clone3` | 215 | 24 |
| vmap_area slab (vmalloc bookkeeping) | `alloc_vmap_area <- __get_vm_area_node <- copy_process` | 178 | 41 |
| task: SVE state | `sve_alloc <- do_sve_acc <- el0_sve_acc` | 120 | 11 |
| page_owner stackdepot (observer) | `register_dummy_stack <- init_page_owner <- page_ext_init` | 92 | 16 |
| ext4 inode slab | `ext4_alloc_inode <- alloc_inode <- iget_locked` | 88 | 6 |
| buffer_head slab | `alloc_slab_obj_exts <- __memcg_slab_post_alloc_hook <- alloc_buffer_head` | 76 | 12 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `copy_process <- kernel_clone <- __do_sys_clone` | 64 | 6 |
| other inode slab (debugfs, tracefs, shmem, sock, pipe) | `sock_alloc_inode <- alloc_inode <- sock_alloc` | 56 | 6 |
| vmalloc page tables (kernel PTEs for vmap areas, permanent) | `__pte_alloc_kernel <- vmap_small_pages_range_noflush <- __vmap_pages_range_noflush` | 54 | 20 |
| task: vma / maple tree slab | `vm_area_dup <- dup_mmap <- copy_process` | 49 | 23 |
| buffer_head slab | `alloc_buffer_head <- create_empty_buffers <- ext4_block_write_begin` | 45 | 20 |
| bdev page cache: ext4 directory blocks (__getblk_slow) | `filemap_alloc_folio_noprof.part.0 <- __filemap_get_folio_mpol <- __getblk_slow` | 44 | 31 |
| dentry slab | `__d_alloc <- d_alloc <- lookup_one_qstr_excl` | 43 | 20 |
| bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) | `bio_alloc_bioset <- __bh_submit <- __block_write_full_folio` | 36 | 11 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `ext4_inode_attach_jinode <- ext4_file_open <- do_dentry_open` | 32 | 22 |
| buffer_head slab | `alloc_buffer_head <- jbd2_journal_write_metadata_buffer <- jbd2_journal_commit_transaction` | 32 | 17 |
| jbd2 journal structures | `do_get_write_access <- jbd2_journal_get_write_access <- __ext4_journal_get_write_access` | 32 | 4 |
| block I/O (bio, request, mempool) | `bio_alloc_bioset <- ext4_bio_write_folio <- mpage_submit_folio` | 32 | 4 |
| proc inodes / proc | `alloc_inode <- path_from_stashed <- ns_get_path` | 28 | 6 |
| dentry slab | `__d_alloc <- d_alloc_anon <- path_from_stashed` | 25 | 16 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `__es_insert_extent <- ext4_es_cache_extent <- ext4_ext_map_blocks` | 25 | 16 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `ext4_free_blocks <- ext4_ext_remove_space <- ext4_ext_truncate` | 25 | 14 |
| xarray / radix tree nodes | `radix_tree_node_alloc.constprop.0 <- idr_get_free <- idr_alloc_u32` | 24 | 6 |
| block I/O (bio, request, mempool) | `virtqueue_add_split <- virtqueue_add_sgs <- virtblk_add_req` | 24 | 2 |
| task: vma / maple tree slab | `__prefill_sheaf_pfmemalloc <- kmem_cache_prefill_sheaf <- mas_preallocate` | 20 | 10 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `__es_insert_extent <- ext4_es_insert_delayed_extent <- ext4_da_get_block_prep` | 20 | 14 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `alloc_pid <- copy_process <- kernel_clone` | 16 | 9 |
| other inode slab (debugfs, tracefs, shmem, sock, pipe) | `shmem_alloc_inode <- alloc_inode <- new_inode` | 16 | 4 |

## `s2-drop3`: 56865 non-movable pages in 216 blocks, 6 regions (Δ vs `s1-churned`: -1034 pages, -1 blocks)

Per region (pages / blocks; new blocks = non-movable here, clean in `s0-boot`):

| region | `s0-boot` pages / blocks | `s2-drop3` pages / blocks | new blocks |
|---|---|---|---|
| 3 | 512 / 1 | 512 / 1 | 0 |
| 4 | 55372 / 145 | 54245 / 152 | 8 |
| 5 | 0 / 0 | 624 / 18 | 18 |
| 6 | 0 / 0 | 781 / 20 | 20 |
| 7 | 0 / 0 | 464 / 19 | 19 |
| 8 | 0 / 0 | 239 / 6 | 6 |

71 new blocks in regions {4: 8, 5: 18, 6: 20, 7: 19, 8: 6}; 1 reference blocks now clean.

| site category | pages `s0-boot` | pages `s2-drop3` | Δ vs `s1-churned` | pages in new blocks | new blocks touched | regions | top comms in new blocks (pages) |
|---|---|---|---|---|---|---|---|
| bdev page cache: ext4 inode table (__getblk_slow) | 721 | 1700 | -2 | 659 | 41 | 5 | cat:347, rm:137, bash:69 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | 1280 | 1993 | +4 | 336 | 31 | 5 | stress-ng-pthre:227, stress-ng-fork:65, collect2:12 |
| buffer_head slab | 1089 | 417 | +0 | 157 | 37 | 5 | dd:76, bash:46, jbd2/vdb-8:32 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | 43 | 228 | +0 | 121 | 46 | 5 | bash:82, rm:29, kworker/u32:3:7 |
| task: SVE state | 0 | 232 | +0 | 120 | 11 | 5 | stress-ng-pthre:120 |
| page_owner stackdepot (observer) | 37022 | 37211 | +0 | 92 | 16 | 4 | stress-ng-vm:16, ld:16, rm:12 |
| other inode slab (debugfs, tracefs, shmem, sock, pipe) | 555 | 664 | +0 | 87 | 19 | 5 | stat:56, gcc:16, bash:15 |
| dentry slab | 944 | 583 | -20 | 82 | 30 | 5 | rm:40, stress-ng-pthre:23, bash:8 |
| ext4 inode slab | 266 | 322 | -48 | 80 | 5 | 4 | cat:40, rm:40 |
| block I/O (bio, request, mempool) | 421 | 511 | +0 | 77 | 11 | 4 | sync:28, kworker/u32:4:16, cat:10 |
| task: vma / maple tree slab | 293 | 437 | -4 | 70 | 30 | 5 | stress-ng-fork:48, stress-ng-pthre:19, as:1 |
| jbd2 journal structures | 44 | 153 | +0 | 62 | 23 | 5 | rm:25, bash:14, cat:11 |
| vmap_area slab (vmalloc bookkeeping) | 59 | 222 | -277 | 60 | 27 | 5 | stress-ng-pthre:57, stress-ng-fork:3 |
| vmalloc page tables (kernel PTEs for vmap areas, permanent) | 6 | 254 | +0 | 54 | 20 | 4 | stress-ng-pthre:53, stress-ng-fork:1 |
| proc inodes / proc | 291 | 354 | +4 | 36 | 8 | 5 | stress-ng-pthre:28, stress-ng-fork:4, systemd-journal:4 |
| xarray / radix tree nodes | 300 | 312 | +0 | 36 | 9 | 4 | stress-ng-fork:12, stress-ng-pthre:12, stress-ng:4 |
| bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) | 291 | 237 | +0 | 36 | 11 | 3 | sync:36 |
| kmalloc other (unknown caller) | 668 | 722 | +0 | 21 | 7 | 4 | stress-ng-pthre:15, stress-ng-fork:4, ?:1 |
| bdev page cache: ext4 directory blocks (__getblk_slow) | 554 | 426 | -98 | 16 | 11 | 4 | python3:9, bash:6, sleep:1 |
| workqueue / RCU / kthread | 66 | 94 | +0 | 16 | 4 | 3 | stress-ng-pthre:16 |
| exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) | 221 | 275 | -512 | 14 | 9 | 4 | bash:6, sshd-session:3, gzip:2 |
| memcg slab obj_ext | 77 | 122 | +0 | 9 | 4 | 2 | bash:9 |
| task: page tables | 50 | 49 | +1 | 2 | 2 | 2 | sshd-session:2 |
| boot/static (hashes, btf, bpf pack, cma, its, mempool init, ring buffer, probes) | 6475 | 6473 | -40 | 1 | 1 | 1 | bash:1 |
| kernfs/sysfs/cgroup (node, inode) | 2592 | 1616 | +0 | 0 | 0 | 0 |  |
| network (sk, skb, sockets, page_pool, netlink) | 423 | 439 | +0 | 0 | 0 | 0 |  |
| percpu chunks | 364 | 364 | +0 | 0 | 0 | 0 |  |
| vfs other (files, mounts, names, pipes, epoll) | 163 | 181 | -2 | 0 | 0 | 0 |  |
| vmalloc other | 123 | 123 | +0 | 0 | 0 | 0 |  |
| other | 106 | 106 | +0 | 0 | 0 | 0 |  |
| tracing / ftrace / tracefs | 34 | 34 | +0 | 0 | 0 | 0 |  |
| nsfs / pidfs stashed inodes and dentries | 7 | 7 | +0 | 0 | 0 | 0 |  |
| bdev page cache: ext4 bitmaps / group desc / extents (__getblk_slow) | 4 | 4 | +0 | 0 | 0 | 0 |  |
| ext4 buddy cache (ext4_mb_init_group) | 332 | 0 | -40 | 0 | 0 | 0 |  |

New blocks whose only non-movable content is one category: bdev page cache: ext4 inode table (__getblk_slow): 1, buffer_head slab: 1, vmap_area slab (vmalloc bookkeeping): 1

Greedy: categories whose removal cleans the most remaining new blocks (ZONE_NORMAL = regions ≥ 4):

| step | remove category | new blocks cleaned | new blocks left | ZONE_NORMAL regions still tainted by new blocks | left per region |
|---|---|---|---|---|---|
| 1 | vmap_area slab (vmalloc bookkeeping) | 1 | 70 | 5 | 4:8,5:18,6:19,7:19,8:6 |
| 2 | buffer_head slab | 1 | 69 | 5 | 4:8,5:18,6:18,7:19,8:6 |
| 3 | bdev page cache: ext4 inode table (__getblk_slow) | 1 | 68 | 5 | 4:7,5:18,6:18,7:19,8:6 |
| 4 | task: vma / maple tree slab | 1 | 67 | 5 | 4:7,5:17,6:18,7:19,8:6 |
| 5 | task: task_struct/mm/signal/files/cred slab (copy_process) | 1 | 66 | 5 | 4:6,5:17,6:18,7:19,8:6 |
| 6 | ext4 other (extent status, mballoc prealloc, jinode, xattr) | 2 | 64 | 5 | 4:5,5:17,6:18,7:18,8:6 |
| 7 | bdev page cache: ext4 directory blocks (__getblk_slow) | 3 | 61 | 5 | 4:5,5:16,6:18,7:17,8:5 |
| 8 | dentry slab | 3 | 58 | 5 | 4:5,5:14,6:17,7:17,8:5 |
| 9 | other inode slab (debugfs, tracefs, shmem, sock, pipe) | 3 | 55 | 5 | 4:4,5:14,6:17,7:15,8:5 |
| 10 | jbd2 journal structures | 6 | 49 | 5 | 4:3,5:11,6:16,7:14,8:5 |
| 11 | xarray / radix tree nodes | 6 | 43 | 5 | 4:3,5:9,6:15,7:11,8:5 |
| 12 | vmalloc page tables (kernel PTEs for vmap areas, permanent) | 3 | 40 | 5 | 4:3,5:9,6:13,7:11,8:4 |
| 13 | proc inodes / proc | 3 | 37 | 5 | 4:3,5:9,6:13,7:8,8:4 |
| 14 | ext4 inode slab | 4 | 33 | 5 | 4:2,5:7,6:13,7:8,8:3 |
| 15 | page_owner stackdepot (observer) | 3 | 30 | 5 | 4:2,5:6,6:12,7:8,8:2 |
| 16 | task: SVE state | 3 | 27 | 5 | 4:1,5:5,6:11,7:8,8:2 |
| 17 | block I/O (bio, request, mempool) | 4 | 23 | 5 | 4:1,5:4,6:10,7:6,8:2 |
| 18 | bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) | 5 | 18 | 5 | 4:1,5:3,6:8,7:4,8:2 |
| 19 | exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) | 5 | 13 | 4 | 5:3,6:5,7:3,8:2 |
| 20 | kmalloc other (unknown caller) | 4 | 9 | 3 | 5:3,6:4,7:2 |
| 21 | workqueue / RCU / kthread | 3 | 6 | 3 | 5:3,6:2,7:1 |
| 22 | memcg slab obj_ext | 4 | 2 | 2 | 5:1,7:1 |
| 23 | task: page tables | 1 | 1 | 1 | 7:1 |
| 24 | boot/static (hashes, btf, bpf pack, cma, its, mempool init, ring buffer, probes) | 1 | 0 | 0 |  |

New blocks in ZONE_NORMAL (block: pages, categories):

- region 4 block 2270 (Unmovable): 22 pages; bdev page cache: ext4 inode table (__getblk_slow) 13; task: task_struct/mm/signal/files/cred slab (copy_process) 8; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:8, rm:7, cat:6
- region 4 block 2271 (Unmovable): 7 pages; bdev page cache: ext4 inode table (__getblk_slow) 5; task: task_struct/mm/signal/files/cred slab (copy_process) 2 — comms cat:2, rm:2, stress-ng-fork:2
- region 4 block 2323 (Reclaimable): 26 pages; ext4 inode slab 8; xarray / radix tree nodes 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 4; proc inodes / proc 4; dentry slab 4; jbd2 journal structures 1; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1 — comms rm:10, bash:6, stress-ng:4
- region 4 block 2334 (Unmovable): 2 pages; bdev page cache: ext4 inode table (__getblk_slow) 2 — comms bash:1, sleep:1
- region 4 block 2358 (Unmovable): 36 pages; bdev page cache: ext4 inode table (__getblk_slow) 19; task: SVE state 8; task: vma / maple tree slab 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; vmap_area slab (vmalloc bookkeeping) 1; dentry slab 1 — comms cat:12, stress-ng-pthre:11, bash:5
- region 4 block 2518 (Reclaimable): 20 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 7; buffer_head slab 6; dentry slab 4; other inode slab (debugfs, tracefs, shmem, sock, pipe) 3 — comms rm:10, bash:8, jbd2/vdb-8:2
- region 4 block 2519 (Reclaimable): 9 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 4; other inode slab (debugfs, tracefs, shmem, sock, pipe) 2; dentry slab 2; jbd2 journal structures 1 — comms bash:4, kworker/u32:3:3, stress-ng-pthre:2
- region 4 block 2521 (Unmovable): 14 pages; block I/O (bio, request, mempool) 8; bdev page cache: ext4 inode table (__getblk_slow) 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1 — comms kworker/u32:1:8, cat:4, bash:1
- region 5 block 2588 (Reclaimable): 29 pages; ext4 inode slab 16; other inode slab (debugfs, tracefs, shmem, sock, pipe) 8; jbd2 journal structures 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; dentry slab 1; buffer_head slab 1 — comms stat:9, rm:9, cat:8
- region 5 block 2634 (Unmovable): 19 pages; bdev page cache: ext4 inode table (__getblk_slow) 9; task: task_struct/mm/signal/files/cred slab (copy_process) 8; vmap_area slab (vmalloc bookkeeping) 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1 — comms stress-ng-pthre:9, cat:3, rm:3
- region 5 block 2782 (Unmovable): 35 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 10; bdev page cache: ext4 inode table (__getblk_slow) 10; task: SVE state 8; page_owner stackdepot (observer) 4; vmap_area slab (vmalloc bookkeeping) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; task: vma / maple tree slab 1 — comms stress-ng-pthre:19, cat:7, rm:5
- region 5 block 2783 (Unmovable): 70 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 41; bdev page cache: ext4 inode table (__getblk_slow) 22; page_owner stackdepot (observer) 4; task: vma / maple tree slab 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:18, cat:15, stress-ng-fork:9
- region 5 block 2784 (Reclaimable): 13 pages; dentry slab 8; buffer_head slab 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms rm:5, jbd2/vdb-8:3, bash:2
- region 5 block 2785 (Reclaimable): 5 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; jbd2 journal structures 2; buffer_head slab 1 — comms bash:3, kworker/u32:0:1, cat:1
- region 5 block 2816 (Unmovable): 63 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 34; bdev page cache: ext4 inode table (__getblk_slow) 17; buffer_head slab 4; bdev page cache: ext4 directory blocks (__getblk_slow) 2; task: vma / maple tree slab 2; vmap_area slab (vmalloc bookkeeping) 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1; task: page tables 1 — comms stress-ng-fork:27, stress-ng-pthre:12, cat:6
- region 5 block 2817 (Unmovable): 47 pages; bdev page cache: ext4 inode table (__getblk_slow) 21; block I/O (bio, request, mempool) 4; other inode slab (debugfs, tracefs, shmem, sock, pipe) 4; vmap_area slab (vmalloc bookkeeping) 4; buffer_head slab 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; task: vma / maple tree slab 2; task: task_struct/mm/signal/files/cred slab (copy_process) 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1 — comms stress-ng-pthre:9, rm:7, cat:6
- region 5 block 2824 (Reclaimable): 44 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 18; dentry slab 9; buffer_head slab 5; xarray / radix tree nodes 4; proc inodes / proc 4; jbd2 journal structures 3; block I/O (bio, request, mempool) 1 — comms stat:18, bash:9, stress-ng-pthre:6
- region 5 block 2838 (Unmovable): 6 pages; bdev page cache: ext4 inode table (__getblk_slow) 3; vmap_area slab (vmalloc bookkeeping) 2; task: vma / maple tree slab 1 — comms stress-ng-pthre:1, as:1, sleep:1
- region 5 block 2956 (Reclaimable): 43 pages; ext4 inode slab 16; proc inodes / proc 8; other inode slab (debugfs, tracefs, shmem, sock, pipe) 8; ext4 other (extent status, mballoc prealloc, jinode, xattr) 5; dentry slab 3; buffer_head slab 2; jbd2 journal structures 1 — comms cat:16, stress-ng-pthre:9, stat:8
- region 5 block 2957 (Reclaimable): 20 pages; buffer_head slab 7; dentry slab 6; xarray / radix tree nodes 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; jbd2 journal structures 1 — comms rm:6, bash:5, stress-ng-fork:4
- region 5 block 2968 (Reclaimable): 18 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 5; dentry slab 5; xarray / radix tree nodes 4; buffer_head slab 3; jbd2 journal structures 1 — comms jbd2/vdb-8:6, rm:5, bash:4
- region 5 block 2969 (Reclaimable): 11 pages; buffer_head slab 5; dentry slab 4; jbd2 journal structures 1; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1 — comms jbd2/vdb-8:3, bash:3, rm:3
- region 5 block 2970 (Reclaimable): 6 pages; buffer_head slab 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; dentry slab 2 — comms rm:3, jbd2/vdb-8:2, bash:1
- region 5 block 2971 (Reclaimable): 10 pages; dentry slab 5; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; jbd2 journal structures 1; buffer_head slab 1 — comms rm:4, bash:2, stress-ng-pthre:1
- region 5 block 3034 (Unmovable): 85 pages; bdev page cache: ext4 inode table (__getblk_slow) 18; task: SVE state 16; buffer_head slab 16; block I/O (bio, request, mempool) 10; ext4 other (extent status, mballoc prealloc, jinode, xattr) 5; vmalloc page tables (kernel PTEs for vmap areas, permanent) 5; workqueue / RCU / kthread 4; page_owner stackdepot (observer) 4; memcg slab obj_ext 3; vmap_area slab (vmalloc bookkeeping) 2; task: vma / maple tree slab 1; task: task_struct/mm/signal/files/cred slab (copy_process) 1 — comms stress-ng-pthre:27, dd:16, cat:10
- region 5 block 3035 (Unmovable): 100 pages; bdev page cache: ext4 inode table (__getblk_slow) 47; vmalloc page tables (kernel PTEs for vmap areas, permanent) 12; task: task_struct/mm/signal/files/cred slab (copy_process) 10; vmap_area slab (vmalloc bookkeeping) 7; kmalloc other (unknown caller) 6; task: vma / maple tree slab 4; other inode slab (debugfs, tracefs, shmem, sock, pipe) 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; buffer_head slab 4; memcg slab obj_ext 2 — comms stress-ng-pthre:31, cat:23, rm:15
- region 6 block 3088 (Reclaimable): 45 pages; ext4 inode slab 24; buffer_head slab 6; ext4 other (extent status, mballoc prealloc, jinode, xattr) 5; proc inodes / proc 4; dentry slab 3; jbd2 journal structures 2; block I/O (bio, request, mempool) 1 — comms rm:26, bash:6, stress-ng-pthre:5
- region 6 block 3089 (Reclaimable): 14 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 7; buffer_head slab 5; dentry slab 2 — comms bash:11, jbd2/vdb-8:1, rm:1
- region 6 block 3138 (Reclaimable): 9 pages; xarray / radix tree nodes 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; buffer_head slab 2; jbd2 journal structures 1 — comms bash:4, dd:4, systemd-journal:1
- region 6 block 3139 (Reclaimable): 4 pages; buffer_head slab 4 — comms bash:2, jbd2/vdb-8:2
- region 6 block 3168 (Unmovable): 43 pages; bdev page cache: ext4 inode table (__getblk_slow) 14; jbd2 journal structures 8; task: SVE state 8; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 6; page_owner stackdepot (observer) 4; task: vma / maple tree slab 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1 — comms rm:10, cat:10, stress-ng-pthre:8
- region 6 block 3176 (Unmovable): 23 pages; page_owner stackdepot (observer) 8; bdev page cache: ext4 inode table (__getblk_slow) 7; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; task: vma / maple tree slab 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1 — comms stress-ng-fork:6, cat:6, sync:4
- region 6 block 3177 (Unmovable): 46 pages; bdev page cache: ext4 inode table (__getblk_slow) 22; task: task_struct/mm/signal/files/cred slab (copy_process) 9; buffer_head slab 8; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; task: vma / maple tree slab 2; vmap_area slab (vmalloc bookkeeping) 2; dentry slab 1 — comms stress-ng-pthre:11, cat:9, dd:8
- region 6 block 3186 (Unmovable): 1 pages; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:1
- region 6 block 3368 (Reclaimable): 11 pages; jbd2 journal structures 4; dentry slab 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; buffer_head slab 1 — comms bash:4, stress-ng-pthre:2, rm:2
- region 6 block 3388 (Unmovable): 65 pages; bdev page cache: ext4 inode table (__getblk_slow) 20; task: task_struct/mm/signal/files/cred slab (copy_process) 17; block I/O (bio, request, mempool) 8; vmap_area slab (vmalloc bookkeeping) 5; task: vma / maple tree slab 5; page_owner stackdepot (observer) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; memcg slab obj_ext 1; dentry slab 1 — comms stress-ng-fork:13, cat:13, stress-ng-pthre:8
- region 6 block 3389 (Unmovable): 85 pages; bdev page cache: ext4 inode table (__getblk_slow) 34; task: task_struct/mm/signal/files/cred slab (copy_process) 14; buffer_head slab 8; task: SVE state 8; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 5; workqueue / RCU / kthread 4; vmap_area slab (vmalloc bookkeeping) 3; task: vma / maple tree slab 3; bdev page cache: ext4 directory blocks (__getblk_slow) 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; kmalloc other (unknown caller) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:31, cat:17, bash:11
- region 6 block 3417 (Unmovable): 47 pages; task: SVE state 16; task: task_struct/mm/signal/files/cred slab (copy_process) 12; bdev page cache: ext4 inode table (__getblk_slow) 10; page_owner stackdepot (observer) 4; bdev page cache: ext4 directory blocks (__getblk_slow) 2; vmap_area slab (vmalloc bookkeeping) 2; task: vma / maple tree slab 1 — comms stress-ng-pthre:26, sshd-session:4, rm:4
- region 6 block 3424 (Unmovable): 46 pages; bdev page cache: ext4 inode table (__getblk_slow) 22; jbd2 journal structures 8; task: task_struct/mm/signal/files/cred slab (copy_process) 8; task: vma / maple tree slab 3; vmap_area slab (vmalloc bookkeeping) 3; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2 — comms cat:15, stress-ng-pthre:13, rm:12
- region 6 block 3425 (Unmovable): 23 pages; bdev page cache: ext4 inode table (__getblk_slow) 14; task: task_struct/mm/signal/files/cred slab (copy_process) 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; vmap_area slab (vmalloc bookkeeping) 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms stress-ng-pthre:6, bash:5, cat:5
- region 6 block 3482 (Unmovable): 42 pages; bdev page cache: ext4 inode table (__getblk_slow) 24; page_owner stackdepot (observer) 8; vmap_area slab (vmalloc bookkeeping) 3; task: vma / maple tree slab 3; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms cat:16, bash:5, stress-ng-pthre:5
- region 6 block 3483 (Unmovable): 19 pages; page_owner stackdepot (observer) 8; bdev page cache: ext4 inode table (__getblk_slow) 8; vmap_area slab (vmalloc bookkeeping) 1; task: vma / maple tree slab 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms cat:5, kworker/u32:1:4, stat:4
- region 6 block 3488 (Unmovable): 51 pages; bdev page cache: ext4 inode table (__getblk_slow) 15; task: task_struct/mm/signal/files/cred slab (copy_process) 12; block I/O (bio, request, mempool) 8; page_owner stackdepot (observer) 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; memcg slab obj_ext 3; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:12, sync:10, cat:8
- region 6 block 3489 (Unmovable): 104 pages; bdev page cache: ext4 inode table (__getblk_slow) 33; task: SVE state 16; page_owner stackdepot (observer) 12; buffer_head slab 12; task: task_struct/mm/signal/files/cred slab (copy_process) 8; block I/O (bio, request, mempool) 8; vmalloc page tables (kernel PTEs for vmap areas, permanent) 5; other inode slab (debugfs, tracefs, shmem, sock, pipe) 4; vmap_area slab (vmalloc bookkeeping) 3; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:28, cat:18, dd:12
- region 6 block 3524 (Unmovable): 45 pages; bdev page cache: ext4 inode table (__getblk_slow) 12; task: task_struct/mm/signal/files/cred slab (copy_process) 9; task: SVE state 8; workqueue / RCU / kthread 4; kmalloc other (unknown caller) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; task: vma / maple tree slab 2; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1 — comms stress-ng-pthre:25, cat:5, stress-ng-fork:5
- region 6 block 3525 (Unmovable): 58 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 17; task: SVE state 16; bdev page cache: ext4 inode table (__getblk_slow) 8; buffer_head slab 4; page_owner stackdepot (observer) 4; kmalloc other (unknown caller) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; task: vma / maple tree slab 2; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:42, cat:4, dd:4
- region 7 block 3598 (Reclaimable): 10 pages; proc inodes / proc 4; buffer_head slab 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3 — comms bash:4, stress-ng-pthre:4, jbd2/vdb-8:1
- region 7 block 3599 (Reclaimable): 21 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 8; ext4 other (extent status, mballoc prealloc, jinode, xattr) 4; proc inodes / proc 4; buffer_head slab 3; dentry slab 1; jbd2 journal structures 1 — comms stat:8, bash:4, stress-ng-pthre:4
- region 7 block 3608 (Unmovable): 51 pages; bdev page cache: ext4 inode table (__getblk_slow) 14; task: task_struct/mm/signal/files/cred slab (copy_process) 12; page_owner stackdepot (observer) 8; task: vma / maple tree slab 4; workqueue / RCU / kthread 4; buffer_head slab 4; vmap_area slab (vmalloc bookkeeping) 2; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms stress-ng-pthre:15, stress-ng-fork:8, rm:7
- region 7 block 3609 (Unmovable): 61 pages; bdev page cache: ext4 inode table (__getblk_slow) 22; task: task_struct/mm/signal/files/cred slab (copy_process) 10; page_owner stackdepot (observer) 8; vmalloc page tables (kernel PTEs for vmap areas, permanent) 5; buffer_head slab 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; task: vma / maple tree slab 3; dentry slab 2; vmap_area slab (vmalloc bookkeeping) 2; task: page tables 1; boot/static (hashes, btf, bpf pack, cma, its, mempool init, ring buffer, probes) 1 — comms stress-ng-pthre:17, cat:15, rm:6
- region 7 block 3730 (Reclaimable): 15 pages; buffer_head slab 5; ext4 other (extent status, mballoc prealloc, jinode, xattr) 4; dentry slab 3; other inode slab (debugfs, tracefs, shmem, sock, pipe) 2; jbd2 journal structures 1 — comms bash:7, rm:4, jbd2/vdb-8:2
- region 7 block 3731 (Reclaimable): 5 pages; buffer_head slab 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1; dentry slab 1 — comms bash:3, jbd2/vdb-8:1, rm:1
- region 7 block 3821 (Reclaimable): 9 pages; xarray / radix tree nodes 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; buffer_head slab 1; block I/O (bio, request, mempool) 1; dentry slab 1 — comms stress-ng-pthre:4, bash:2, jbd2/vdb-8:1
- region 7 block 3828 (Reclaimable): 11 pages; proc inodes / proc 4; buffer_head slab 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; dentry slab 1 — comms systemd-journal:4, bash:3, rm:2
- region 7 block 3829 (Reclaimable): 11 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 8; buffer_head slab 2; dentry slab 1 — comms stat:8, bash:2, stress-ng-pthre:1
- region 7 block 3875 (Unmovable): 16 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; bdev page cache: ext4 inode table (__getblk_slow) 6; task: vma / maple tree slab 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1 — comms bash:5, stress-ng-pthre:4, cat:3
- region 7 block 3900 (Reclaimable): 16 pages; xarray / radix tree nodes 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 4; dentry slab 3; jbd2 journal structures 2; buffer_head slab 2; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1 — comms stress-ng-pthre:5, bash:3, cat:2
- region 7 block 3901 (Reclaimable): 16 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 8; xarray / radix tree nodes 4; jbd2 journal structures 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2 — comms stat:8, bash:4, stress-ng-pthre:4
- region 7 block 3972 (Unmovable): 36 pages; bdev page cache: ext4 inode table (__getblk_slow) 20; task: task_struct/mm/signal/files/cred slab (copy_process) 8; vmap_area slab (vmalloc bookkeeping) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 2; task: vma / maple tree slab 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1 — comms stress-ng-pthre:12, cat:12, python3:4
- region 7 block 3973 (Unmovable): 29 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 16; bdev page cache: ext4 inode table (__getblk_slow) 9; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:17, cat:6, bash:5
- region 7 block 3992 (Reclaimable): 7 pages; xarray / radix tree nodes 4; jbd2 journal structures 1; dentry slab 1; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1 — comms stress-ng-fork:4, kworker/u32:0:1, rm:1
- region 7 block 4082 (Unmovable): 27 pages; bdev page cache: ext4 inode table (__getblk_slow) 11; task: task_struct/mm/signal/files/cred slab (copy_process) 9; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1; dentry slab 1 — comms stress-ng-pthre:9, rm:5, bash:4
- region 7 block 4084 (Unmovable): 20 pages; bdev page cache: ext4 inode table (__getblk_slow) 9; task: task_struct/mm/signal/files/cred slab (copy_process) 4; block I/O (bio, request, mempool) 4; kmalloc other (unknown caller) 1; task: vma / maple tree slab 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms cat:7, kthreadd:4, sync:4
- region 7 block 4085 (Unmovable): 41 pages; bdev page cache: ext4 inode table (__getblk_slow) 15; task: task_struct/mm/signal/files/cred slab (copy_process) 8; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 6; task: vma / maple tree slab 5; page_owner stackdepot (observer) 4; vmap_area slab (vmalloc bookkeeping) 3 — comms stress-ng-pthre:13, cat:10, sync:6
- region 7 block 4090 (Unmovable): 62 pages; block I/O (bio, request, mempool) 24; bdev page cache: ext4 inode table (__getblk_slow) 20; task: SVE state 8; task: task_struct/mm/signal/files/cred slab (copy_process) 4; buffer_head slab 4; vmap_area slab (vmalloc bookkeeping) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms cat:17, stress-ng-pthre:9, sync:8
- region 8 block 4101 (Unmovable): 34 pages; bdev page cache: ext4 inode table (__getblk_slow) 29; task: vma / maple tree slab 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms cat:16, rm:9, python3:3
- region 8 block 4118 (Unmovable): 61 pages; bdev page cache: ext4 inode table (__getblk_slow) 20; task: task_struct/mm/signal/files/cred slab (copy_process) 12; task: SVE state 8; jbd2 journal structures 8; buffer_head slab 4; other inode slab (debugfs, tracefs, shmem, sock, pipe) 4; task: vma / maple tree slab 3; dentry slab 1; kmalloc other (unknown caller) 1 — comms cat:21, stress-ng-pthre:19, stress-ng-fork:5
- region 8 block 4119 (Unmovable): 44 pages; bdev page cache: ext4 inode table (__getblk_slow) 27; task: task_struct/mm/signal/files/cred slab (copy_process) 4; kmalloc other (unknown caller) 4; vmap_area slab (vmalloc bookkeeping) 3; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 2; task: vma / maple tree slab 1 — comms cat:20, stress-ng-pthre:10, bash:7
- region 8 block 4142 (Reclaimable): 37 pages; ext4 inode slab 16; ext4 other (extent status, mballoc prealloc, jinode, xattr) 7; buffer_head slab 5; proc inodes / proc 4; dentry slab 2; jbd2 journal structures 2; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1 — comms cat:16, bash:15, stress-ng-pthre:4
- region 8 block 4494 (Unmovable): 18 pages; bdev page cache: ext4 inode table (__getblk_slow) 12; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 2; task: vma / maple tree slab 2 — comms cat:5, rm:4, bash:3
- region 8 block 4495 (Unmovable): 45 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 16; bdev page cache: ext4 inode table (__getblk_slow) 12; jbd2 journal structures 8; page_owner stackdepot (observer) 4; task: vma / maple tree slab 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms stress-ng-pthre:17, rm:10, cat:8

| category | site (first 3 frames) | pages in new blocks | blocks |
|---|---|---|---|
| bdev page cache: ext4 inode table (__getblk_slow) | `filemap_alloc_folio_noprof.part.0 <- __filemap_get_folio_mpol <- __getblk_slow` | 659 | 41 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `copy_process <- kernel_clone <- __do_sys_clone3` | 215 | 24 |
| task: SVE state | `sve_alloc <- do_sve_acc <- el0_sve_acc` | 120 | 11 |
| page_owner stackdepot (observer) | `register_dummy_stack <- init_page_owner <- page_ext_init` | 92 | 16 |
| ext4 inode slab | `ext4_alloc_inode <- alloc_inode <- iget_locked` | 80 | 5 |
| buffer_head slab | `alloc_slab_obj_exts <- __memcg_slab_post_alloc_hook <- alloc_buffer_head` | 76 | 12 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `copy_process <- kernel_clone <- __do_sys_clone` | 64 | 7 |
| other inode slab (debugfs, tracefs, shmem, sock, pipe) | `sock_alloc_inode <- alloc_inode <- sock_alloc` | 56 | 6 |
| vmalloc page tables (kernel PTEs for vmap areas, permanent) | `__pte_alloc_kernel <- vmap_small_pages_range_noflush <- __vmap_pages_range_noflush` | 54 | 20 |
| vmap_area slab (vmalloc bookkeeping) | `alloc_vmap_area <- __get_vm_area_node <- copy_process` | 53 | 27 |
| task: vma / maple tree slab | `vm_area_dup <- dup_mmap <- copy_process` | 49 | 23 |
| buffer_head slab | `alloc_buffer_head <- create_empty_buffers <- ext4_block_write_begin` | 45 | 20 |
| dentry slab | `__d_alloc <- d_alloc <- lookup_one_qstr_excl` | 40 | 19 |
| bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) | `bio_alloc_bioset <- __bh_submit <- __block_write_full_folio` | 36 | 11 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `ext4_inode_attach_jinode <- ext4_file_open <- do_dentry_open` | 32 | 22 |
| buffer_head slab | `alloc_buffer_head <- jbd2_journal_write_metadata_buffer <- jbd2_journal_commit_transaction` | 32 | 17 |
| jbd2 journal structures | `do_get_write_access <- jbd2_journal_get_write_access <- __ext4_journal_get_write_access` | 32 | 4 |
| block I/O (bio, request, mempool) | `bio_alloc_bioset <- ext4_bio_write_folio <- mpage_submit_folio` | 32 | 4 |
| proc inodes / proc | `alloc_inode <- path_from_stashed <- ns_get_path` | 28 | 6 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `__es_insert_extent <- ext4_es_cache_extent <- ext4_ext_map_blocks` | 25 | 16 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `ext4_free_blocks <- ext4_ext_remove_space <- ext4_ext_truncate` | 25 | 14 |
| xarray / radix tree nodes | `radix_tree_node_alloc.constprop.0 <- idr_get_free <- idr_alloc_u32` | 24 | 6 |
| block I/O (bio, request, mempool) | `virtqueue_add_split <- virtqueue_add_sgs <- virtblk_add_req` | 24 | 2 |
| dentry slab | `__d_alloc <- d_alloc_anon <- path_from_stashed` | 23 | 16 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `__es_insert_extent <- ext4_es_insert_delayed_extent <- ext4_da_get_block_prep` | 20 | 14 |
| task: vma / maple tree slab | `__prefill_sheaf_pfmemalloc <- kmem_cache_prefill_sheaf <- mas_preallocate` | 18 | 9 |
| bdev page cache: ext4 directory blocks (__getblk_slow) | `filemap_alloc_folio_noprof.part.0 <- __filemap_get_folio_mpol <- __getblk_slow` | 16 | 11 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `alloc_pid <- copy_process <- kernel_clone` | 16 | 9 |
| other inode slab (debugfs, tracefs, shmem, sock, pipe) | `shmem_alloc_inode <- alloc_inode <- new_inode` | 16 | 4 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `futex_hash_allocate <- futex_hash_allocate_default <- copy_process` | 16 | 2 |

## `s3-umount`: 55242 non-movable pages in 216 blocks, 6 regions (Δ vs `s2-drop3`: -1623 pages, +0 blocks)

Per region (pages / blocks; new blocks = non-movable here, clean in `s0-boot`):

| region | `s0-boot` pages / blocks | `s3-umount` pages / blocks | new blocks |
|---|---|---|---|
| 3 | 512 / 1 | 512 / 1 | 0 |
| 4 | 55372 / 145 | 53087 / 152 | 8 |
| 5 | 0 / 0 | 512 / 18 | 18 |
| 6 | 0 / 0 | 597 / 20 | 20 |
| 7 | 0 / 0 | 378 / 19 | 19 |
| 8 | 0 / 0 | 156 / 6 | 6 |

71 new blocks in regions {4: 8, 5: 18, 6: 20, 7: 19, 8: 6}; 1 reference blocks now clean.

| site category | pages `s0-boot` | pages `s3-umount` | Δ vs `s2-drop3` | pages in new blocks | new blocks touched | regions | top comms in new blocks (pages) |
|---|---|---|---|---|---|---|---|
| task: task_struct/mm/signal/files/cred slab (copy_process) | 1280 | 1977 | -16 | 336 | 31 | 5 | stress-ng-pthre:223, stress-ng-fork:65, collect2:12 |
| bdev page cache: ext4 inode table (__getblk_slow) | 721 | 502 | -1198 | 162 | 39 | 5 | bash:69, python3:52, sleep:41 |
| buffer_head slab | 1089 | 390 | -27 | 138 | 36 | 5 | dd:76, bash:33, jbd2/vdb-8:27 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | 43 | 228 | +0 | 121 | 46 | 5 | bash:82, rm:29, kworker/u32:3:7 |
| task: SVE state | 0 | 232 | +0 | 120 | 11 | 5 | stress-ng-pthre:120 |
| page_owner stackdepot (observer) | 37022 | 37211 | +0 | 92 | 16 | 4 | stress-ng-vm:16, ld:16, rm:12 |
| other inode slab (debugfs, tracefs, shmem, sock, pipe) | 555 | 664 | +0 | 87 | 19 | 5 | stat:56, gcc:16, bash:15 |
| dentry slab | 944 | 579 | -4 | 85 | 33 | 5 | rm:40, stress-ng-pthre:23, bash:10 |
| ext4 inode slab | 266 | 322 | +0 | 80 | 5 | 4 | cat:40, rm:40 |
| block I/O (bio, request, mempool) | 421 | 511 | +0 | 77 | 11 | 4 | sync:28, kworker/u32:4:16, cat:10 |
| task: vma / maple tree slab | 293 | 435 | -2 | 70 | 30 | 5 | stress-ng-fork:48, stress-ng-pthre:19, as:1 |
| jbd2 journal structures | 44 | 153 | +0 | 62 | 23 | 5 | rm:25, bash:14, cat:11 |
| vmap_area slab (vmalloc bookkeeping) | 59 | 222 | +0 | 60 | 27 | 5 | stress-ng-pthre:57, stress-ng-fork:3 |
| vmalloc page tables (kernel PTEs for vmap areas, permanent) | 6 | 254 | +0 | 54 | 20 | 4 | stress-ng-pthre:53, stress-ng-fork:1 |
| proc inodes / proc | 291 | 354 | +0 | 36 | 8 | 5 | stress-ng-pthre:28, stress-ng-fork:4, systemd-journal:4 |
| xarray / radix tree nodes | 300 | 312 | +0 | 36 | 9 | 4 | stress-ng-fork:12, stress-ng-pthre:12, stress-ng:4 |
| bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) | 291 | 237 | +0 | 36 | 11 | 3 | sync:36 |
| kmalloc other (unknown caller) | 668 | 722 | +0 | 21 | 7 | 4 | stress-ng-pthre:15, stress-ng-fork:4, ?:1 |
| bdev page cache: ext4 directory blocks (__getblk_slow) | 554 | 56 | -370 | 19 | 14 | 4 | python3:9, bash:6, sshd-session:3 |
| workqueue / RCU / kthread | 66 | 94 | +0 | 16 | 4 | 3 | stress-ng-pthre:16 |
| exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) | 221 | 271 | -4 | 9 | 6 | 3 | bash:6, sshd-session:1, gcc:1 |
| memcg slab obj_ext | 77 | 122 | +0 | 9 | 4 | 2 | bash:9 |
| network (sk, skb, sockets, page_pool, netlink) | 423 | 439 | +0 | 8 | 1 | 1 | sshd-session:8 |
| task: page tables | 50 | 48 | -1 | 5 | 5 | 4 | sshd-session:4, bash:1 |
| boot/static (hashes, btf, bpf pack, cma, its, mempool init, ring buffer, probes) | 6475 | 6473 | +0 | 1 | 1 | 1 | bash:1 |
| kernfs/sysfs/cgroup (node, inode) | 2592 | 1616 | +0 | 0 | 0 | 0 |  |
| percpu chunks | 364 | 364 | +0 | 0 | 0 | 0 |  |
| vfs other (files, mounts, names, pipes, epoll) | 163 | 182 | +1 | 0 | 0 | 0 |  |
| vmalloc other | 123 | 123 | +0 | 0 | 0 | 0 |  |
| other | 106 | 106 | +0 | 0 | 0 | 0 |  |
| tracing / ftrace / tracefs | 34 | 34 | +0 | 0 | 0 | 0 |  |
| nsfs / pidfs stashed inodes and dentries | 7 | 7 | +0 | 0 | 0 | 0 |  |
| bdev page cache: ext4 bitmaps / group desc / extents (__getblk_slow) | 4 | 2 | -2 | 0 | 0 | 0 |  |
| ext4 buddy cache (ext4_mb_init_group) | 332 | 0 | +0 | 0 | 0 | 0 |  |

New blocks whose only non-movable content is one category: bdev page cache: ext4 inode table (__getblk_slow): 1, buffer_head slab: 1, vmap_area slab (vmalloc bookkeeping): 1

Greedy: categories whose removal cleans the most remaining new blocks (ZONE_NORMAL = regions ≥ 4):

| step | remove category | new blocks cleaned | new blocks left | ZONE_NORMAL regions still tainted by new blocks | left per region |
|---|---|---|---|---|---|
| 1 | vmap_area slab (vmalloc bookkeeping) | 1 | 70 | 5 | 4:8,5:18,6:19,7:19,8:6 |
| 2 | buffer_head slab | 1 | 69 | 5 | 4:8,5:18,6:18,7:19,8:6 |
| 3 | bdev page cache: ext4 inode table (__getblk_slow) | 1 | 68 | 5 | 4:7,5:18,6:18,7:19,8:6 |
| 4 | task: vma / maple tree slab | 1 | 67 | 5 | 4:7,5:17,6:18,7:19,8:6 |

Blocks left need several categories at once: {dentry slab, ext4 other (extent status, mballoc prealloc, jinode, xattr)} ×3; {ext4 other (extent status, mballoc prealloc, jinode, xattr), task: task_struct/mm/signal/files/cred slab (copy_process)} ×2; {dentry slab, ext4 inode slab, ext4 other (extent status, mballoc prealloc, jinode, xattr), jbd2 journal structures, other inode slab (debugfs, tracefs, shmem, sock, pipe), proc inodes / proc} ×2; {dentry slab, ext4 other (extent status, mballoc prealloc, jinode, xattr), jbd2 journal structures, xarray / radix tree nodes} ×2; {dentry slab, ext4 other (extent status, mballoc prealloc, jinode, xattr), jbd2 journal structures, other inode slab (debugfs, tracefs, shmem, sock, pipe)} ×2; {dentry slab, ext4 other (extent status, mballoc prealloc, jinode, xattr), other inode slab (debugfs, tracefs, shmem, sock, pipe)} ×2

New blocks in ZONE_NORMAL (block: pages, categories):

- region 4 block 2270 (Unmovable): 9 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:8, bash:1
- region 4 block 2271 (Unmovable): 4 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 2; bdev page cache: ext4 inode table (__getblk_slow) 1; task: page tables 1 — comms stress-ng-fork:2, bash:1, sshd-session:1
- region 4 block 2323 (Reclaimable): 26 pages; ext4 inode slab 8; xarray / radix tree nodes 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 4; proc inodes / proc 4; dentry slab 4; jbd2 journal structures 1; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1 — comms rm:10, bash:6, stress-ng:4
- region 4 block 2334 (Unmovable): 2 pages; bdev page cache: ext4 inode table (__getblk_slow) 2 — comms bash:1, sleep:1
- region 4 block 2358 (Unmovable): 18 pages; task: SVE state 8; task: vma / maple tree slab 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; bdev page cache: ext4 inode table (__getblk_slow) 2; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:11, bash:4, collect2:1
- region 4 block 2518 (Reclaimable): 19 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 7; buffer_head slab 5; dentry slab 4; other inode slab (debugfs, tracefs, shmem, sock, pipe) 3 — comms rm:10, bash:7, jbd2/vdb-8:2
- region 4 block 2519 (Reclaimable): 9 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 4; other inode slab (debugfs, tracefs, shmem, sock, pipe) 2; dentry slab 2; jbd2 journal structures 1 — comms bash:4, kworker/u32:3:3, stress-ng-pthre:2
- region 4 block 2521 (Unmovable): 10 pages; block I/O (bio, request, mempool) 8; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; task: page tables 1 — comms kworker/u32:1:8, bash:2
- region 5 block 2588 (Reclaimable): 29 pages; ext4 inode slab 16; other inode slab (debugfs, tracefs, shmem, sock, pipe) 8; jbd2 journal structures 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; dentry slab 1; buffer_head slab 1 — comms stat:9, rm:9, cat:8
- region 5 block 2634 (Unmovable): 12 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; bdev page cache: ext4 inode table (__getblk_slow) 2; vmap_area slab (vmalloc bookkeeping) 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1 — comms stress-ng-pthre:9, python3:2, bash:1
- region 5 block 2782 (Unmovable): 27 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 10; task: SVE state 8; page_owner stackdepot (observer) 4; bdev page cache: ext4 inode table (__getblk_slow) 2; vmap_area slab (vmalloc bookkeeping) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; task: vma / maple tree slab 1 — comms stress-ng-pthre:19, rm:4, bash:2
- region 5 block 2783 (Unmovable): 51 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 41; page_owner stackdepot (observer) 4; bdev page cache: ext4 inode table (__getblk_slow) 3; task: vma / maple tree slab 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:18, stress-ng-fork:9, collect2:8
- region 5 block 2784 (Reclaimable): 12 pages; dentry slab 8; buffer_head slab 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms rm:5, jbd2/vdb-8:3, stress-ng-pthre:2
- region 5 block 2785 (Reclaimable): 5 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; jbd2 journal structures 2; buffer_head slab 1 — comms bash:3, kworker/u32:0:1, cat:1
- region 5 block 2816 (Unmovable): 53 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 34; bdev page cache: ext4 inode table (__getblk_slow) 6; buffer_head slab 4; bdev page cache: ext4 directory blocks (__getblk_slow) 2; task: vma / maple tree slab 2; vmap_area slab (vmalloc bookkeeping) 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; dentry slab 1 — comms stress-ng-fork:27, stress-ng-pthre:12, bash:6
- region 5 block 2817 (Unmovable): 33 pages; bdev page cache: ext4 inode table (__getblk_slow) 6; block I/O (bio, request, mempool) 4; other inode slab (debugfs, tracefs, shmem, sock, pipe) 4; vmap_area slab (vmalloc bookkeeping) 4; buffer_head slab 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; task: vma / maple tree slab 2; dentry slab 1; task: task_struct/mm/signal/files/cred slab (copy_process) 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1 — comms stress-ng-pthre:9, bash:5, jbd2/vdb-8:4
- region 5 block 2824 (Reclaimable): 43 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 18; dentry slab 9; xarray / radix tree nodes 4; buffer_head slab 4; proc inodes / proc 4; jbd2 journal structures 3; block I/O (bio, request, mempool) 1 — comms stat:18, bash:8, stress-ng-pthre:6
- region 5 block 2838 (Unmovable): 4 pages; vmap_area slab (vmalloc bookkeeping) 2; task: vma / maple tree slab 1; bdev page cache: ext4 inode table (__getblk_slow) 1 — comms stress-ng-pthre:1, as:1, sleep:1
- region 5 block 2956 (Reclaimable): 42 pages; ext4 inode slab 16; proc inodes / proc 8; other inode slab (debugfs, tracefs, shmem, sock, pipe) 8; ext4 other (extent status, mballoc prealloc, jinode, xattr) 5; dentry slab 3; buffer_head slab 1; jbd2 journal structures 1 — comms cat:16, stress-ng-pthre:9, stat:8
- region 5 block 2957 (Reclaimable): 18 pages; dentry slab 6; buffer_head slab 5; xarray / radix tree nodes 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; jbd2 journal structures 1 — comms rm:6, bash:5, stress-ng-fork:4
- region 5 block 2968 (Reclaimable): 18 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 5; dentry slab 5; xarray / radix tree nodes 4; buffer_head slab 3; jbd2 journal structures 1 — comms jbd2/vdb-8:6, rm:5, bash:4
- region 5 block 2969 (Reclaimable): 10 pages; buffer_head slab 4; dentry slab 4; jbd2 journal structures 1; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1 — comms bash:3, rm:3, jbd2/vdb-8:2
- region 5 block 2970 (Reclaimable): 6 pages; buffer_head slab 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; dentry slab 2 — comms rm:3, jbd2/vdb-8:2, bash:1
- region 5 block 2971 (Reclaimable): 10 pages; dentry slab 5; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; jbd2 journal structures 1; buffer_head slab 1 — comms rm:4, bash:2, stress-ng-pthre:1
- region 5 block 3034 (Unmovable): 74 pages; task: SVE state 16; buffer_head slab 16; block I/O (bio, request, mempool) 10; bdev page cache: ext4 inode table (__getblk_slow) 6; ext4 other (extent status, mballoc prealloc, jinode, xattr) 5; vmalloc page tables (kernel PTEs for vmap areas, permanent) 5; workqueue / RCU / kthread 4; page_owner stackdepot (observer) 4; memcg slab obj_ext 3; vmap_area slab (vmalloc bookkeeping) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 1; task: vma / maple tree slab 1; task: task_struct/mm/signal/files/cred slab (copy_process) 1 — comms stress-ng-pthre:27, dd:16, sync:8
- region 5 block 3035 (Unmovable): 65 pages; vmalloc page tables (kernel PTEs for vmap areas, permanent) 12; task: task_struct/mm/signal/files/cred slab (copy_process) 10; bdev page cache: ext4 inode table (__getblk_slow) 9; vmap_area slab (vmalloc bookkeeping) 7; kmalloc other (unknown caller) 6; task: vma / maple tree slab 4; other inode slab (debugfs, tracefs, shmem, sock, pipe) 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; buffer_head slab 4; memcg slab obj_ext 2; dentry slab 2; task: page tables 1 — comms stress-ng-pthre:31, stress-ng-fork:7, bash:6
- region 6 block 3088 (Reclaimable): 42 pages; ext4 inode slab 24; ext4 other (extent status, mballoc prealloc, jinode, xattr) 5; proc inodes / proc 4; dentry slab 3; buffer_head slab 3; jbd2 journal structures 2; block I/O (bio, request, mempool) 1 — comms rm:26, bash:5, stress-ng-pthre:5
- region 6 block 3089 (Reclaimable): 12 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 7; buffer_head slab 3; dentry slab 2 — comms bash:9, jbd2/vdb-8:1, rm:1
- region 6 block 3138 (Reclaimable): 9 pages; xarray / radix tree nodes 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; buffer_head slab 2; jbd2 journal structures 1 — comms bash:4, dd:4, systemd-journal:1
- region 6 block 3139 (Reclaimable): 4 pages; buffer_head slab 4 — comms bash:2, jbd2/vdb-8:2
- region 6 block 3168 (Unmovable): 30 pages; jbd2 journal structures 8; task: SVE state 8; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 6; page_owner stackdepot (observer) 4; bdev page cache: ext4 inode table (__getblk_slow) 2; task: vma / maple tree slab 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms rm:8, stress-ng-pthre:8, sync:6
- region 6 block 3176 (Unmovable): 16 pages; page_owner stackdepot (observer) 8; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; task: vma / maple tree slab 2; bdev page cache: ext4 inode table (__getblk_slow) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-fork:6, sync:4, stress-ng-pthre:4
- region 6 block 3177 (Unmovable): 32 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 9; bdev page cache: ext4 inode table (__getblk_slow) 9; buffer_head slab 8; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; task: vma / maple tree slab 2; vmap_area slab (vmalloc bookkeeping) 2 — comms stress-ng-pthre:11, dd:8, bash:6
- region 6 block 3186 (Unmovable): 1 pages; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:1
- region 6 block 3368 (Reclaimable): 11 pages; jbd2 journal structures 4; dentry slab 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; buffer_head slab 1 — comms bash:4, stress-ng-pthre:2, rm:2
- region 6 block 3388 (Unmovable): 51 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 17; block I/O (bio, request, mempool) 8; bdev page cache: ext4 inode table (__getblk_slow) 7; vmap_area slab (vmalloc bookkeeping) 5; task: vma / maple tree slab 5; page_owner stackdepot (observer) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; memcg slab obj_ext 1 — comms stress-ng-fork:13, stress-ng-pthre:8, gcc:8
- region 6 block 3389 (Unmovable): 55 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 10; bdev page cache: ext4 inode table (__getblk_slow) 8; buffer_head slab 8; task: SVE state 8; workqueue / RCU / kthread 4; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 4; vmap_area slab (vmalloc bookkeeping) 3; task: vma / maple tree slab 3; bdev page cache: ext4 directory blocks (__getblk_slow) 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; dentry slab 1; kmalloc other (unknown caller) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:27, bash:12, dd:8
- region 6 block 3417 (Unmovable): 35 pages; task: SVE state 16; task: task_struct/mm/signal/files/cred slab (copy_process) 8; page_owner stackdepot (observer) 4; bdev page cache: ext4 directory blocks (__getblk_slow) 2; vmap_area slab (vmalloc bookkeeping) 2; bdev page cache: ext4 inode table (__getblk_slow) 2; task: vma / maple tree slab 1 — comms stress-ng-pthre:26, stress-ng-vm:4, bash:3
- region 6 block 3424 (Unmovable): 29 pages; jbd2 journal structures 8; task: task_struct/mm/signal/files/cred slab (copy_process) 8; bdev page cache: ext4 inode table (__getblk_slow) 3; task: vma / maple tree slab 3; vmap_area slab (vmalloc bookkeeping) 3; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; dentry slab 1; task: page tables 1 — comms stress-ng-pthre:13, rm:8, stress-ng-fork:3
- region 6 block 3425 (Unmovable): 17 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; bdev page cache: ext4 inode table (__getblk_slow) 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; vmap_area slab (vmalloc bookkeeping) 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms bash:9, stress-ng-pthre:6, python3:2
- region 6 block 3482 (Unmovable): 26 pages; bdev page cache: ext4 inode table (__getblk_slow) 9; page_owner stackdepot (observer) 8; vmap_area slab (vmalloc bookkeeping) 3; task: vma / maple tree slab 3; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms bash:5, stress-ng-pthre:5, stress-ng-vm:4
- region 6 block 3483 (Unmovable): 14 pages; page_owner stackdepot (observer) 8; bdev page cache: ext4 inode table (__getblk_slow) 3; vmap_area slab (vmalloc bookkeeping) 1; task: vma / maple tree slab 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms kworker/u32:1:4, stat:4, stress-ng-pthre:2
- region 6 block 3488 (Unmovable): 40 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 12; block I/O (bio, request, mempool) 8; page_owner stackdepot (observer) 4; bdev page cache: ext4 inode table (__getblk_slow) 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; memcg slab obj_ext 3; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:12, sync:10, bash:5
- region 6 block 3489 (Unmovable): 78 pages; task: SVE state 16; page_owner stackdepot (observer) 12; buffer_head slab 12; task: task_struct/mm/signal/files/cred slab (copy_process) 8; block I/O (bio, request, mempool) 8; bdev page cache: ext4 inode table (__getblk_slow) 7; vmalloc page tables (kernel PTEs for vmap areas, permanent) 5; other inode slab (debugfs, tracefs, shmem, sock, pipe) 4; vmap_area slab (vmalloc bookkeeping) 3; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:28, dd:12, ld:8
- region 6 block 3524 (Unmovable): 42 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 13; task: SVE state 8; bdev page cache: ext4 inode table (__getblk_slow) 6; workqueue / RCU / kthread 4; kmalloc other (unknown caller) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; task: vma / maple tree slab 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1 — comms stress-ng-pthre:25, stress-ng-fork:5, bash:4
- region 6 block 3525 (Unmovable): 53 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 17; task: SVE state 16; buffer_head slab 4; page_owner stackdepot (observer) 4; kmalloc other (unknown caller) 4; bdev page cache: ext4 inode table (__getblk_slow) 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; task: vma / maple tree slab 2; vmap_area slab (vmalloc bookkeeping) 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1 — comms stress-ng-pthre:42, dd:4, stress-ng-vm:4
- region 7 block 3598 (Reclaimable): 9 pages; proc inodes / proc 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; buffer_head slab 2 — comms stress-ng-pthre:4, bash:3, jbd2/vdb-8:1
- region 7 block 3599 (Reclaimable): 21 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 8; ext4 other (extent status, mballoc prealloc, jinode, xattr) 4; proc inodes / proc 4; buffer_head slab 3; dentry slab 1; jbd2 journal structures 1 — comms stat:8, bash:4, stress-ng-pthre:4
- region 7 block 3608 (Unmovable): 44 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 12; page_owner stackdepot (observer) 8; bdev page cache: ext4 inode table (__getblk_slow) 7; task: vma / maple tree slab 4; workqueue / RCU / kthread 4; buffer_head slab 4; vmap_area slab (vmalloc bookkeeping) 2; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms stress-ng-pthre:15, stress-ng-fork:8, python3:4
- region 7 block 3609 (Unmovable): 44 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 10; page_owner stackdepot (observer) 8; bdev page cache: ext4 inode table (__getblk_slow) 6; vmalloc page tables (kernel PTEs for vmap areas, permanent) 5; buffer_head slab 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; task: vma / maple tree slab 3; vmap_area slab (vmalloc bookkeeping) 2; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1; boot/static (hashes, btf, bpf pack, cma, its, mempool init, ring buffer, probes) 1 — comms stress-ng-pthre:17, bash:7, dd:4
- region 7 block 3730 (Reclaimable): 13 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 4; buffer_head slab 3; dentry slab 3; other inode slab (debugfs, tracefs, shmem, sock, pipe) 2; jbd2 journal structures 1 — comms bash:5, rm:4, jbd2/vdb-8:2
- region 7 block 3731 (Reclaimable): 3 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1; dentry slab 1 — comms bash:2, rm:1
- region 7 block 3821 (Reclaimable): 9 pages; xarray / radix tree nodes 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; buffer_head slab 1; block I/O (bio, request, mempool) 1; dentry slab 1 — comms stress-ng-pthre:4, bash:2, jbd2/vdb-8:1
- region 7 block 3828 (Reclaimable): 11 pages; proc inodes / proc 4; buffer_head slab 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; dentry slab 1 — comms systemd-journal:4, bash:3, rm:2
- region 7 block 3829 (Reclaimable): 10 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 8; dentry slab 1; buffer_head slab 1 — comms stat:8, stress-ng-pthre:1, bash:1
- region 7 block 3875 (Unmovable): 11 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; task: vma / maple tree slab 1; bdev page cache: ext4 inode table (__getblk_slow) 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1 — comms bash:5, stress-ng-pthre:4, stress-ng-fork:1
- region 7 block 3900 (Reclaimable): 16 pages; xarray / radix tree nodes 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 4; dentry slab 3; jbd2 journal structures 2; buffer_head slab 2; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1 — comms stress-ng-pthre:5, bash:3, cat:2
- region 7 block 3901 (Reclaimable): 16 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 8; xarray / radix tree nodes 4; jbd2 journal structures 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2 — comms stat:8, bash:4, stress-ng-pthre:4
- region 7 block 3972 (Unmovable): 30 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; network (sk, skb, sockets, page_pool, netlink) 8; bdev page cache: ext4 inode table (__getblk_slow) 6; vmap_area slab (vmalloc bookkeeping) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 2; task: vma / maple tree slab 2; task: page tables 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:12, sshd-session:9, python3:4
- region 7 block 3973 (Unmovable): 22 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 16; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; bdev page cache: ext4 inode table (__getblk_slow) 2; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:17, bash:5
- region 7 block 3992 (Reclaimable): 7 pages; xarray / radix tree nodes 4; jbd2 journal structures 1; dentry slab 1; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1 — comms stress-ng-fork:4, kworker/u32:0:1, rm:1
- region 7 block 4082 (Unmovable): 19 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 9; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; bdev page cache: ext4 inode table (__getblk_slow) 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1; dentry slab 1 — comms stress-ng-pthre:9, sync:4, bash:3
- region 7 block 4084 (Unmovable): 13 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 4; block I/O (bio, request, mempool) 4; bdev page cache: ext4 inode table (__getblk_slow) 2; kmalloc other (unknown caller) 1; task: vma / maple tree slab 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms kthreadd:4, sync:4, stress-ng-pthre:1
- region 7 block 4085 (Unmovable): 31 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 6; task: vma / maple tree slab 5; bdev page cache: ext4 inode table (__getblk_slow) 5; page_owner stackdepot (observer) 4; vmap_area slab (vmalloc bookkeeping) 3 — comms stress-ng-pthre:13, sync:6, cat:4
- region 7 block 4090 (Unmovable): 49 pages; block I/O (bio, request, mempool) 24; task: SVE state 8; bdev page cache: ext4 inode table (__getblk_slow) 6; task: task_struct/mm/signal/files/cred slab (copy_process) 4; buffer_head slab 4; vmap_area slab (vmalloc bookkeeping) 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:9, cat:9, sync:8
- region 8 block 4101 (Unmovable): 9 pages; bdev page cache: ext4 inode table (__getblk_slow) 4; task: vma / maple tree slab 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms python3:3, stress-ng-fork:2, bash:2
- region 8 block 4118 (Unmovable): 44 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 12; task: SVE state 8; jbd2 journal structures 8; buffer_head slab 4; other inode slab (debugfs, tracefs, shmem, sock, pipe) 4; bdev page cache: ext4 inode table (__getblk_slow) 3; task: vma / maple tree slab 3; dentry slab 1; kmalloc other (unknown caller) 1 — comms stress-ng-pthre:19, cat:8, stress-ng-fork:5
- region 8 block 4119 (Unmovable): 23 pages; bdev page cache: ext4 inode table (__getblk_slow) 6; task: task_struct/mm/signal/files/cred slab (copy_process) 4; kmalloc other (unknown caller) 4; vmap_area slab (vmalloc bookkeeping) 3; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; dentry slab 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1; task: vma / maple tree slab 1 — comms stress-ng-pthre:10, bash:6, python3:3
- region 8 block 4142 (Reclaimable): 36 pages; ext4 inode slab 16; ext4 other (extent status, mballoc prealloc, jinode, xattr) 7; buffer_head slab 4; proc inodes / proc 4; dentry slab 2; jbd2 journal structures 2; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1 — comms cat:16, bash:14, stress-ng-pthre:4
- region 8 block 4494 (Unmovable): 9 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 2; bdev page cache: ext4 inode table (__getblk_slow) 2; task: vma / maple tree slab 2; dentry slab 1 — comms bash:3, python3:2, stress-ng-fork:2
- region 8 block 4495 (Unmovable): 35 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 16; jbd2 journal structures 8; page_owner stackdepot (observer) 4; task: vma / maple tree slab 4; bdev page cache: ext4 inode table (__getblk_slow) 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms stress-ng-pthre:17, rm:8, stress-ng-vm:4

| category | site (first 3 frames) | pages in new blocks | blocks |
|---|---|---|---|
| task: task_struct/mm/signal/files/cred slab (copy_process) | `copy_process <- kernel_clone <- __do_sys_clone3` | 207 | 24 |
| bdev page cache: ext4 inode table (__getblk_slow) | `filemap_alloc_folio_noprof.part.0 <- __filemap_get_folio_mpol <- __getblk_slow` | 162 | 39 |
| task: SVE state | `sve_alloc <- do_sve_acc <- el0_sve_acc` | 120 | 11 |
| page_owner stackdepot (observer) | `register_dummy_stack <- init_page_owner <- page_ext_init` | 92 | 16 |
| ext4 inode slab | `ext4_alloc_inode <- alloc_inode <- iget_locked` | 80 | 5 |
| buffer_head slab | `alloc_slab_obj_exts <- __memcg_slab_post_alloc_hook <- alloc_buffer_head` | 76 | 12 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `copy_process <- kernel_clone <- __do_sys_clone` | 68 | 8 |
| other inode slab (debugfs, tracefs, shmem, sock, pipe) | `sock_alloc_inode <- alloc_inode <- sock_alloc` | 56 | 6 |
| vmalloc page tables (kernel PTEs for vmap areas, permanent) | `__pte_alloc_kernel <- vmap_small_pages_range_noflush <- __vmap_pages_range_noflush` | 54 | 20 |
| vmap_area slab (vmalloc bookkeeping) | `alloc_vmap_area <- __get_vm_area_node <- copy_process` | 53 | 27 |
| task: vma / maple tree slab | `vm_area_dup <- dup_mmap <- copy_process` | 49 | 23 |
| dentry slab | `__d_alloc <- d_alloc <- lookup_one_qstr_excl` | 40 | 19 |
| bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) | `bio_alloc_bioset <- __bh_submit <- __block_write_full_folio` | 36 | 11 |
| buffer_head slab | `alloc_buffer_head <- create_empty_buffers <- ext4_block_write_begin` | 33 | 18 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `ext4_inode_attach_jinode <- ext4_file_open <- do_dentry_open` | 32 | 22 |
| jbd2 journal structures | `do_get_write_access <- jbd2_journal_get_write_access <- __ext4_journal_get_write_access` | 32 | 4 |
| block I/O (bio, request, mempool) | `bio_alloc_bioset <- ext4_bio_write_folio <- mpage_submit_folio` | 32 | 4 |
| proc inodes / proc | `alloc_inode <- path_from_stashed <- ns_get_path` | 28 | 6 |
| buffer_head slab | `alloc_buffer_head <- jbd2_journal_write_metadata_buffer <- jbd2_journal_commit_transaction` | 27 | 16 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `__es_insert_extent <- ext4_es_cache_extent <- ext4_ext_map_blocks` | 25 | 16 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `ext4_free_blocks <- ext4_ext_remove_space <- ext4_ext_truncate` | 25 | 14 |
| xarray / radix tree nodes | `radix_tree_node_alloc.constprop.0 <- idr_get_free <- idr_alloc_u32` | 24 | 6 |
| block I/O (bio, request, mempool) | `virtqueue_add_split <- virtqueue_add_sgs <- virtblk_add_req` | 24 | 2 |
| dentry slab | `__d_alloc <- d_alloc_anon <- path_from_stashed` | 23 | 16 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `__es_insert_extent <- ext4_es_insert_delayed_extent <- ext4_da_get_block_prep` | 20 | 14 |
| bdev page cache: ext4 directory blocks (__getblk_slow) | `filemap_alloc_folio_noprof.part.0 <- __filemap_get_folio_mpol <- __getblk_slow` | 19 | 14 |
| task: vma / maple tree slab | `__prefill_sheaf_pfmemalloc <- kmem_cache_prefill_sheaf <- mas_preallocate` | 18 | 9 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `alloc_pid <- copy_process <- kernel_clone` | 16 | 9 |
| other inode slab (debugfs, tracefs, shmem, sock, pipe) | `shmem_alloc_inode <- alloc_inode <- new_inode` | 16 | 4 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `futex_hash_allocate <- futex_hash_allocate_default <- copy_process` | 16 | 2 |

## `s4-drop3b`: 55234 non-movable pages in 215 blocks, 6 regions (Δ vs `s3-umount`: -8 pages, -1 blocks)

Per region (pages / blocks; new blocks = non-movable here, clean in `s0-boot`):

| region | `s0-boot` pages / blocks | `s4-drop3b` pages / blocks | new blocks |
|---|---|---|---|
| 3 | 512 / 1 | 512 / 1 | 0 |
| 4 | 55372 / 145 | 53165 / 151 | 7 |
| 5 | 0 / 0 | 498 / 18 | 18 |
| 6 | 0 / 0 | 550 / 20 | 20 |
| 7 | 0 / 0 | 356 / 19 | 19 |
| 8 | 0 / 0 | 153 / 6 | 6 |

70 new blocks in regions {4: 7, 5: 18, 6: 20, 7: 19, 8: 6}; 1 reference blocks now clean.

| site category | pages `s0-boot` | pages `s4-drop3b` | Δ vs `s3-umount` | pages in new blocks | new blocks touched | regions | top comms in new blocks (pages) |
|---|---|---|---|---|---|---|---|
| task: task_struct/mm/signal/files/cred slab (copy_process) | 1280 | 1989 | +12 | 332 | 31 | 5 | stress-ng-pthre:219, stress-ng-fork:65, collect2:12 |
| buffer_head slab | 1089 | 375 | -15 | 130 | 36 | 5 | dd:76, bash:28, jbd2/vdb-8:24 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | 43 | 228 | +0 | 121 | 46 | 5 | bash:82, rm:29, kworker/u32:3:7 |
| task: SVE state | 0 | 232 | +0 | 120 | 11 | 5 | stress-ng-pthre:120 |
| bdev page cache: ext4 inode table (__getblk_slow) | 721 | 500 | -2 | 96 | 34 | 5 | python3:49, bash:32, sleep:15 |
| block I/O (bio, request, mempool) | 421 | 543 | +32 | 93 | 13 | 5 | sync:28, kworker/u32:3:24, kworker/u32:4:16 |
| page_owner stackdepot (observer) | 37022 | 37211 | +0 | 92 | 16 | 4 | stress-ng-vm:16, ld:16, rm:12 |
| other inode slab (debugfs, tracefs, shmem, sock, pipe) | 555 | 664 | +0 | 87 | 19 | 5 | stat:56, gcc:16, bash:15 |
| dentry slab | 944 | 580 | +1 | 81 | 29 | 5 | rm:40, stress-ng-pthre:23, bash:7 |
| ext4 inode slab | 266 | 298 | -24 | 72 | 5 | 4 | rm:40, cat:32 |
| task: vma / maple tree slab | 293 | 429 | -6 | 70 | 30 | 5 | stress-ng-fork:48, stress-ng-pthre:19, as:1 |
| jbd2 journal structures | 44 | 153 | +0 | 62 | 23 | 5 | rm:25, bash:14, cat:11 |
| vmap_area slab (vmalloc bookkeeping) | 59 | 222 | +0 | 60 | 27 | 5 | stress-ng-pthre:57, stress-ng-fork:3 |
| vmalloc page tables (kernel PTEs for vmap areas, permanent) | 6 | 254 | +0 | 54 | 20 | 4 | stress-ng-pthre:53, stress-ng-fork:1 |
| proc inodes / proc | 291 | 354 | +0 | 36 | 8 | 5 | stress-ng-pthre:28, stress-ng-fork:4, systemd-journal:4 |
| xarray / radix tree nodes | 300 | 312 | +0 | 36 | 9 | 4 | stress-ng-fork:12, stress-ng-pthre:12, stress-ng:4 |
| bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) | 291 | 237 | +0 | 36 | 11 | 3 | sync:36 |
| kmalloc other (unknown caller) | 668 | 722 | +0 | 21 | 7 | 4 | stress-ng-pthre:15, stress-ng-fork:4, ?:1 |
| workqueue / RCU / kthread | 66 | 94 | +0 | 16 | 4 | 3 | stress-ng-pthre:16 |
| bdev page cache: ext4 directory blocks (__getblk_slow) | 554 | 41 | -15 | 10 | 8 | 5 | python3:6, bash:3, mkdir:1 |
| memcg slab obj_ext | 77 | 122 | +0 | 9 | 4 | 2 | bash:9 |
| exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) | 221 | 272 | +1 | 8 | 5 | 4 | bash:4, sshd-session:2, gcc:1 |
| task: page tables | 50 | 50 | +2 | 6 | 4 | 3 | sshd-session:4, bash:1, cat:1 |
| vfs other (files, mounts, names, pipes, epoll) | 163 | 192 | +10 | 3 | 2 | 1 | cat:3 |
| boot/static (hashes, btf, bpf pack, cma, its, mempool init, ring buffer, probes) | 6475 | 6473 | +0 | 0 | 0 | 0 |  |
| kernfs/sysfs/cgroup (node, inode) | 2592 | 1612 | -4 | 0 | 0 | 0 |  |
| network (sk, skb, sockets, page_pool, netlink) | 423 | 439 | +0 | 0 | 0 | 0 |  |
| percpu chunks | 364 | 364 | +0 | 0 | 0 | 0 |  |
| vmalloc other | 123 | 123 | +0 | 0 | 0 | 0 |  |
| other | 106 | 106 | +0 | 0 | 0 | 0 |  |
| tracing / ftrace / tracefs | 34 | 34 | +0 | 0 | 0 | 0 |  |
| nsfs / pidfs stashed inodes and dentries | 7 | 7 | +0 | 0 | 0 | 0 |  |
| bdev page cache: ext4 bitmaps / group desc / extents (__getblk_slow) | 4 | 2 | +0 | 0 | 0 | 0 |  |
| ext4 buddy cache (ext4_mb_init_group) | 332 | 0 | +0 | 0 | 0 | 0 |  |

New blocks whose only non-movable content is one category: buffer_head slab: 1, vmap_area slab (vmalloc bookkeeping): 1

Greedy: categories whose removal cleans the most remaining new blocks (ZONE_NORMAL = regions ≥ 4):

| step | remove category | new blocks cleaned | new blocks left | ZONE_NORMAL regions still tainted by new blocks | left per region |
|---|---|---|---|---|---|
| 1 | vmap_area slab (vmalloc bookkeeping) | 1 | 69 | 5 | 4:7,5:18,6:19,7:19,8:6 |
| 2 | task: task_struct/mm/signal/files/cred slab (copy_process) | 1 | 68 | 5 | 4:7,5:17,6:19,7:19,8:6 |
| 3 | ext4 other (extent status, mballoc prealloc, jinode, xattr) | 1 | 67 | 5 | 4:6,5:17,6:19,7:19,8:6 |
| 4 | task: vma / maple tree slab | 2 | 65 | 5 | 4:6,5:17,6:19,7:18,8:5 |
| 5 | bdev page cache: ext4 inode table (__getblk_slow) | 2 | 63 | 5 | 4:6,5:16,6:19,7:17,8:5 |
| 6 | block I/O (bio, request, mempool) | 2 | 61 | 5 | 4:5,5:16,6:19,7:16,8:5 |
| 7 | vmalloc page tables (kernel PTEs for vmap areas, permanent) | 1 | 60 | 5 | 4:5,5:16,6:19,7:16,8:4 |
| 8 | page_owner stackdepot (observer) | 2 | 58 | 5 | 4:5,5:15,6:18,7:16,8:4 |
| 9 | jbd2 journal structures | 2 | 56 | 5 | 4:5,5:15,6:17,7:16,8:3 |
| 10 | task: SVE state | 2 | 54 | 5 | 4:4,5:15,6:16,7:16,8:3 |
| 11 | buffer_head slab | 3 | 51 | 5 | 4:4,5:14,6:15,7:15,8:3 |
| 12 | dentry slab | 5 | 46 | 5 | 4:4,5:11,6:13,7:15,8:3 |
| 13 | other inode slab (debugfs, tracefs, shmem, sock, pipe) | 6 | 40 | 5 | 4:2,5:10,6:13,7:12,8:3 |
| 14 | xarray / radix tree nodes | 7 | 33 | 5 | 4:2,5:8,6:12,7:8,8:3 |
| 15 | bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) | 6 | 27 | 5 | 4:2,5:7,6:7,7:8,8:3 |
| 16 | bdev page cache: ext4 directory blocks (__getblk_slow) | 4 | 23 | 5 | 4:1,5:5,6:7,7:7,8:3 |
| 17 | proc inodes / proc | 4 | 19 | 5 | 4:1,5:4,6:7,7:4,8:3 |
| 18 | ext4 inode slab | 5 | 14 | 4 | 5:2,6:6,7:4,8:2 |
| 19 | kmalloc other (unknown caller) | 3 | 11 | 4 | 5:2,6:5,7:3,8:1 |
| 20 | workqueue / RCU / kthread | 1 | 10 | 4 | 5:2,6:4,7:3,8:1 |
| 21 | exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) | 3 | 7 | 3 | 5:2,6:3,7:2 |
| 22 | memcg slab obj_ext | 2 | 5 | 3 | 5:2,6:1,7:2 |
| 23 | task: page tables | 3 | 2 | 1 | 7:2 |
| 24 | vfs other (files, mounts, names, pipes, epoll) | 2 | 0 | 0 |  |

New blocks in ZONE_NORMAL (block: pages, categories):

- region 4 block 2270 (Unmovable): 9 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:8, bash:1
- region 4 block 2271 (Unmovable): 3 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 1 — comms stress-ng-fork:2, bash:1
- region 4 block 2323 (Reclaimable): 26 pages; ext4 inode slab 8; xarray / radix tree nodes 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 4; proc inodes / proc 4; dentry slab 4; jbd2 journal structures 1; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1 — comms rm:10, bash:6, stress-ng:4
- region 4 block 2358 (Unmovable): 18 pages; task: SVE state 8; task: vma / maple tree slab 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; bdev page cache: ext4 inode table (__getblk_slow) 2; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:11, bash:3, python3:2
- region 4 block 2518 (Reclaimable): 18 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 7; buffer_head slab 4; dentry slab 4; other inode slab (debugfs, tracefs, shmem, sock, pipe) 3 — comms rm:10, bash:6, jbd2/vdb-8:2
- region 4 block 2519 (Reclaimable): 9 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 4; other inode slab (debugfs, tracefs, shmem, sock, pipe) 2; dentry slab 2; jbd2 journal structures 1 — comms bash:4, kworker/u32:3:3, stress-ng-pthre:2
- region 4 block 2521 (Unmovable): 11 pages; block I/O (bio, request, mempool) 8; bdev page cache: ext4 inode table (__getblk_slow) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms kworker/u32:1:8, bash:2, sleep:1
- region 5 block 2588 (Reclaimable): 29 pages; ext4 inode slab 16; other inode slab (debugfs, tracefs, shmem, sock, pipe) 8; jbd2 journal structures 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; dentry slab 1; buffer_head slab 1 — comms stat:9, rm:9, cat:8
- region 5 block 2634 (Unmovable): 9 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:9
- region 5 block 2782 (Unmovable): 27 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 10; task: SVE state 8; page_owner stackdepot (observer) 4; vmap_area slab (vmalloc bookkeeping) 1; bdev page cache: ext4 inode table (__getblk_slow) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1; task: vma / maple tree slab 1 — comms stress-ng-pthre:19, rm:4, bash:2
- region 5 block 2783 (Unmovable): 53 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 45; page_owner stackdepot (observer) 4; task: vma / maple tree slab 2; bdev page cache: ext4 inode table (__getblk_slow) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:18, stress-ng-fork:9, collect2:8
- region 5 block 2784 (Reclaimable): 12 pages; dentry slab 8; buffer_head slab 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms rm:5, jbd2/vdb-8:3, stress-ng-pthre:2
- region 5 block 2785 (Reclaimable): 5 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; jbd2 journal structures 2; buffer_head slab 1 — comms bash:3, kworker/u32:0:1, cat:1
- region 5 block 2816 (Unmovable): 47 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 34; buffer_head slab 4; bdev page cache: ext4 inode table (__getblk_slow) 3; task: vma / maple tree slab 2; vmap_area slab (vmalloc bookkeeping) 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1 — comms stress-ng-fork:27, stress-ng-pthre:12, dd:4
- region 5 block 2817 (Unmovable): 32 pages; bdev page cache: ext4 inode table (__getblk_slow) 6; block I/O (bio, request, mempool) 4; other inode slab (debugfs, tracefs, shmem, sock, pipe) 4; vmap_area slab (vmalloc bookkeeping) 4; buffer_head slab 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; task: vma / maple tree slab 2; task: task_struct/mm/signal/files/cred slab (copy_process) 1; dentry slab 1 — comms stress-ng-pthre:9, jbd2/vdb-8:4, python3:4
- region 5 block 2824 (Reclaimable): 42 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 18; dentry slab 9; xarray / radix tree nodes 4; proc inodes / proc 4; jbd2 journal structures 3; buffer_head slab 3; block I/O (bio, request, mempool) 1 — comms stat:18, bash:7, stress-ng-pthre:6
- region 5 block 2838 (Unmovable): 4 pages; vmap_area slab (vmalloc bookkeeping) 2; task: vma / maple tree slab 1; bdev page cache: ext4 inode table (__getblk_slow) 1 — comms stress-ng-pthre:1, as:1, bash:1
- region 5 block 2956 (Reclaimable): 34 pages; proc inodes / proc 8; ext4 inode slab 8; other inode slab (debugfs, tracefs, shmem, sock, pipe) 8; ext4 other (extent status, mballoc prealloc, jinode, xattr) 5; dentry slab 3; buffer_head slab 1; jbd2 journal structures 1 — comms stress-ng-pthre:9, cat:8, stat:8
- region 5 block 2957 (Reclaimable): 17 pages; dentry slab 6; buffer_head slab 4; xarray / radix tree nodes 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; jbd2 journal structures 1 — comms rm:6, bash:4, stress-ng-fork:4
- region 5 block 2968 (Reclaimable): 18 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 5; dentry slab 5; xarray / radix tree nodes 4; buffer_head slab 3; jbd2 journal structures 1 — comms jbd2/vdb-8:6, rm:5, bash:4
- region 5 block 2969 (Reclaimable): 9 pages; dentry slab 4; buffer_head slab 3; jbd2 journal structures 1; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1 — comms bash:3, rm:3, jbd2/vdb-8:1
- region 5 block 2970 (Reclaimable): 6 pages; buffer_head slab 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; dentry slab 2 — comms rm:3, jbd2/vdb-8:2, bash:1
- region 5 block 2971 (Reclaimable): 10 pages; dentry slab 5; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; jbd2 journal structures 1; buffer_head slab 1 — comms rm:4, bash:2, stress-ng-pthre:1
- region 5 block 3034 (Unmovable): 74 pages; task: SVE state 16; buffer_head slab 16; block I/O (bio, request, mempool) 10; ext4 other (extent status, mballoc prealloc, jinode, xattr) 5; vmalloc page tables (kernel PTEs for vmap areas, permanent) 5; bdev page cache: ext4 inode table (__getblk_slow) 4; workqueue / RCU / kthread 4; page_owner stackdepot (observer) 4; memcg slab obj_ext 3; vmap_area slab (vmalloc bookkeeping) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 2; task: vma / maple tree slab 1; task: task_struct/mm/signal/files/cred slab (copy_process) 1; task: page tables 1 — comms stress-ng-pthre:27, dd:16, sync:8
- region 5 block 3035 (Unmovable): 70 pages; bdev page cache: ext4 inode table (__getblk_slow) 13; vmalloc page tables (kernel PTEs for vmap areas, permanent) 12; task: task_struct/mm/signal/files/cred slab (copy_process) 10; vmap_area slab (vmalloc bookkeeping) 7; kmalloc other (unknown caller) 6; task: vma / maple tree slab 4; other inode slab (debugfs, tracefs, shmem, sock, pipe) 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; buffer_head slab 4; task: page tables 3; memcg slab obj_ext 2; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1 — comms stress-ng-pthre:31, bash:7, stress-ng-fork:7
- region 6 block 3088 (Reclaimable): 42 pages; ext4 inode slab 24; ext4 other (extent status, mballoc prealloc, jinode, xattr) 5; proc inodes / proc 4; dentry slab 3; buffer_head slab 3; jbd2 journal structures 2; block I/O (bio, request, mempool) 1 — comms rm:26, bash:5, stress-ng-pthre:5
- region 6 block 3089 (Reclaimable): 11 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 7; buffer_head slab 2; dentry slab 2 — comms bash:9, rm:1, stress-ng-pthre:1
- region 6 block 3138 (Reclaimable): 9 pages; xarray / radix tree nodes 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; buffer_head slab 2; jbd2 journal structures 1 — comms bash:4, dd:4, systemd-journal:1
- region 6 block 3139 (Reclaimable): 4 pages; buffer_head slab 4 — comms bash:2, jbd2/vdb-8:2
- region 6 block 3168 (Unmovable): 30 pages; jbd2 journal structures 8; task: SVE state 8; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 6; page_owner stackdepot (observer) 4; bdev page cache: ext4 inode table (__getblk_slow) 2; task: vma / maple tree slab 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms rm:8, stress-ng-pthre:8, sync:6
- region 6 block 3176 (Unmovable): 16 pages; page_owner stackdepot (observer) 8; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; task: vma / maple tree slab 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; bdev page cache: ext4 inode table (__getblk_slow) 1 — comms stress-ng-fork:6, sync:4, stress-ng-pthre:4
- region 6 block 3177 (Unmovable): 26 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 9; buffer_head slab 8; bdev page cache: ext4 inode table (__getblk_slow) 3; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; task: vma / maple tree slab 2; vmap_area slab (vmalloc bookkeeping) 2 — comms stress-ng-pthre:11, dd:8, sync:2
- region 6 block 3186 (Unmovable): 1 pages; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:1
- region 6 block 3368 (Reclaimable): 11 pages; jbd2 journal structures 4; dentry slab 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; buffer_head slab 1 — comms bash:4, stress-ng-pthre:2, rm:2
- region 6 block 3388 (Unmovable): 49 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 17; block I/O (bio, request, mempool) 8; vmap_area slab (vmalloc bookkeeping) 5; task: vma / maple tree slab 5; bdev page cache: ext4 inode table (__getblk_slow) 4; page_owner stackdepot (observer) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; memcg slab obj_ext 1; dentry slab 1 — comms stress-ng-fork:13, stress-ng-pthre:8, gcc:8
- region 6 block 3389 (Unmovable): 49 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 10; buffer_head slab 8; task: SVE state 8; bdev page cache: ext4 inode table (__getblk_slow) 5; workqueue / RCU / kthread 4; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 4; vmap_area slab (vmalloc bookkeeping) 3; task: vma / maple tree slab 3; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; kmalloc other (unknown caller) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:27, dd:8, bash:6
- region 6 block 3417 (Unmovable): 32 pages; task: SVE state 16; task: task_struct/mm/signal/files/cred slab (copy_process) 8; page_owner stackdepot (observer) 4; vmap_area slab (vmalloc bookkeeping) 2; task: vma / maple tree slab 1; bdev page cache: ext4 inode table (__getblk_slow) 1 — comms stress-ng-pthre:26, stress-ng-vm:4, stress-ng-fork:1
- region 6 block 3424 (Unmovable): 28 pages; jbd2 journal structures 8; task: task_struct/mm/signal/files/cred slab (copy_process) 8; bdev page cache: ext4 inode table (__getblk_slow) 4; task: vma / maple tree slab 3; vmap_area slab (vmalloc bookkeeping) 3; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2 — comms stress-ng-pthre:13, rm:8, stress-ng-fork:3
- region 6 block 3425 (Unmovable): 10 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; task: page tables 1; vmap_area slab (vmalloc bookkeeping) 1; bdev page cache: ext4 inode table (__getblk_slow) 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms stress-ng-pthre:6, bash:3, sshd-session:1
- region 6 block 3482 (Unmovable): 22 pages; page_owner stackdepot (observer) 8; bdev page cache: ext4 inode table (__getblk_slow) 5; vmap_area slab (vmalloc bookkeeping) 3; task: vma / maple tree slab 3; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms stress-ng-pthre:5, python3:4, stress-ng-vm:4
- region 6 block 3483 (Unmovable): 11 pages; page_owner stackdepot (observer) 8; vmap_area slab (vmalloc bookkeeping) 1; task: vma / maple tree slab 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms kworker/u32:1:4, stat:4, stress-ng-pthre:2
- region 6 block 3488 (Unmovable): 40 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 12; block I/O (bio, request, mempool) 8; page_owner stackdepot (observer) 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; memcg slab obj_ext 3; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; bdev page cache: ext4 inode table (__getblk_slow) 3; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vmap_area slab (vmalloc bookkeeping) 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1 — comms stress-ng-pthre:12, sync:10, bash:8
- region 6 block 3489 (Unmovable): 70 pages; task: SVE state 16; page_owner stackdepot (observer) 12; buffer_head slab 12; block I/O (bio, request, mempool) 8; vmalloc page tables (kernel PTEs for vmap areas, permanent) 5; other inode slab (debugfs, tracefs, shmem, sock, pipe) 4; task: task_struct/mm/signal/files/cred slab (copy_process) 4; vmap_area slab (vmalloc bookkeeping) 3; bdev page cache: ext4 inode table (__getblk_slow) 3; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:24, dd:12, ld:8
- region 6 block 3524 (Unmovable): 37 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 13; task: SVE state 8; workqueue / RCU / kthread 4; kmalloc other (unknown caller) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; task: vma / maple tree slab 2; bdev page cache: ext4 inode table (__getblk_slow) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1 — comms stress-ng-pthre:25, stress-ng-fork:5, kthreadd:4
- region 6 block 3525 (Unmovable): 52 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 17; task: SVE state 16; buffer_head slab 4; page_owner stackdepot (observer) 4; kmalloc other (unknown caller) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; bdev page cache: ext4 inode table (__getblk_slow) 2; task: vma / maple tree slab 2; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:42, dd:4, stress-ng-vm:4
- region 7 block 3598 (Reclaimable): 9 pages; proc inodes / proc 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; buffer_head slab 2 — comms stress-ng-pthre:4, bash:3, jbd2/vdb-8:1
- region 7 block 3599 (Reclaimable): 21 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 8; ext4 other (extent status, mballoc prealloc, jinode, xattr) 4; proc inodes / proc 4; buffer_head slab 3; dentry slab 1; jbd2 journal structures 1 — comms stat:8, bash:4, stress-ng-pthre:4
- region 7 block 3608 (Unmovable): 39 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 12; page_owner stackdepot (observer) 8; task: vma / maple tree slab 4; workqueue / RCU / kthread 4; buffer_head slab 4; bdev page cache: ext4 inode table (__getblk_slow) 3; vmap_area slab (vmalloc bookkeeping) 2; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms stress-ng-pthre:15, stress-ng-fork:8, rm:4
- region 7 block 3609 (Unmovable): 44 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 10; page_owner stackdepot (observer) 8; bdev page cache: ext4 inode table (__getblk_slow) 7; vmalloc page tables (kernel PTEs for vmap areas, permanent) 5; buffer_head slab 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; task: vma / maple tree slab 3; vmap_area slab (vmalloc bookkeeping) 2; task: page tables 1; vfs other (files, mounts, names, pipes, epoll) 1 — comms stress-ng-pthre:17, bash:6, dd:4
- region 7 block 3730 (Reclaimable): 13 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 4; buffer_head slab 3; dentry slab 3; other inode slab (debugfs, tracefs, shmem, sock, pipe) 2; jbd2 journal structures 1 — comms bash:5, rm:4, jbd2/vdb-8:2
- region 7 block 3731 (Reclaimable): 3 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1; dentry slab 1 — comms bash:2, rm:1
- region 7 block 3821 (Reclaimable): 9 pages; xarray / radix tree nodes 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; buffer_head slab 1; block I/O (bio, request, mempool) 1; dentry slab 1 — comms stress-ng-pthre:4, bash:2, jbd2/vdb-8:1
- region 7 block 3828 (Reclaimable): 10 pages; proc inodes / proc 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; buffer_head slab 2; dentry slab 1 — comms systemd-journal:4, rm:2, jbd2/vdb-8:2
- region 7 block 3829 (Reclaimable): 10 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 8; dentry slab 1; buffer_head slab 1 — comms stat:8, stress-ng-pthre:1, bash:1
- region 7 block 3875 (Unmovable): 9 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; task: vma / maple tree slab 1 — comms bash:4, stress-ng-pthre:4, stress-ng-fork:1
- region 7 block 3900 (Reclaimable): 15 pages; xarray / radix tree nodes 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 4; dentry slab 3; jbd2 journal structures 2; buffer_head slab 1; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1 — comms stress-ng-pthre:5, bash:3, cat:2
- region 7 block 3901 (Reclaimable): 16 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 8; xarray / radix tree nodes 4; jbd2 journal structures 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2 — comms stat:8, bash:4, stress-ng-pthre:4
- region 7 block 3972 (Unmovable): 23 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; block I/O (bio, request, mempool) 8; vmap_area slab (vmalloc bookkeeping) 2; bdev page cache: ext4 inode table (__getblk_slow) 2; task: vma / maple tree slab 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:12, kworker/u32:3:8, bash:3
- region 7 block 3973 (Unmovable): 22 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 16; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; bdev page cache: ext4 inode table (__getblk_slow) 2; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:17, bash:4, python3:1
- region 7 block 3992 (Reclaimable): 7 pages; xarray / radix tree nodes 4; jbd2 journal structures 1; dentry slab 1; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1 — comms stress-ng-fork:4, kworker/u32:0:1, rm:1
- region 7 block 4082 (Unmovable): 19 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 9; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; vfs other (files, mounts, names, pipes, epoll) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1; bdev page cache: ext4 inode table (__getblk_slow) 1; dentry slab 1 — comms stress-ng-pthre:9, sync:4, bash:2
- region 7 block 4084 (Unmovable): 14 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 4; block I/O (bio, request, mempool) 4; bdev page cache: ext4 inode table (__getblk_slow) 3; kmalloc other (unknown caller) 1; task: vma / maple tree slab 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms kthreadd:4, sync:4, bash:3
- region 7 block 4085 (Unmovable): 29 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 6; task: vma / maple tree slab 5; page_owner stackdepot (observer) 4; vmap_area slab (vmalloc bookkeeping) 3; bdev page cache: ext4 inode table (__getblk_slow) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 1 — comms stress-ng-pthre:13, sync:6, cat:4
- region 7 block 4090 (Unmovable): 44 pages; block I/O (bio, request, mempool) 24; task: SVE state 8; task: task_struct/mm/signal/files/cred slab (copy_process) 4; buffer_head slab 4; bdev page cache: ext4 inode table (__getblk_slow) 2; vmap_area slab (vmalloc bookkeeping) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:9, cat:8, sync:8
- region 8 block 4101 (Unmovable): 6 pages; task: vma / maple tree slab 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; bdev page cache: ext4 inode table (__getblk_slow) 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms stress-ng-fork:2, bash:2, sleep:1
- region 8 block 4118 (Unmovable): 47 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 12; task: SVE state 8; jbd2 journal structures 8; buffer_head slab 4; other inode slab (debugfs, tracefs, shmem, sock, pipe) 4; task: vma / maple tree slab 3; bdev page cache: ext4 directory blocks (__getblk_slow) 2; bdev page cache: ext4 inode table (__getblk_slow) 2; dentry slab 2; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; kmalloc other (unknown caller) 1 — comms stress-ng-pthre:19, cat:8, stress-ng-fork:5
- region 8 block 4119 (Unmovable): 27 pages; block I/O (bio, request, mempool) 8; task: task_struct/mm/signal/files/cred slab (copy_process) 4; kmalloc other (unknown caller) 4; vmap_area slab (vmalloc bookkeeping) 3; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; bdev page cache: ext4 inode table (__getblk_slow) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 1; dentry slab 1; task: vma / maple tree slab 1 — comms stress-ng-pthre:10, kworker/u32:3:8, bash:5
- region 8 block 4142 (Reclaimable): 35 pages; ext4 inode slab 16; ext4 other (extent status, mballoc prealloc, jinode, xattr) 7; proc inodes / proc 4; buffer_head slab 3; dentry slab 2; jbd2 journal structures 2; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1 — comms cat:16, bash:13, stress-ng-pthre:4
- region 8 block 4494 (Unmovable): 4 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; task: vma / maple tree slab 2 — comms bash:2, stress-ng-fork:2
- region 8 block 4495 (Unmovable): 34 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 16; jbd2 journal structures 8; page_owner stackdepot (observer) 4; task: vma / maple tree slab 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1; bdev page cache: ext4 inode table (__getblk_slow) 1 — comms stress-ng-pthre:17, rm:8, stress-ng-vm:4

| category | site (first 3 frames) | pages in new blocks | blocks |
|---|---|---|---|
| task: task_struct/mm/signal/files/cred slab (copy_process) | `copy_process <- kernel_clone <- __do_sys_clone3` | 203 | 23 |
| task: SVE state | `sve_alloc <- do_sve_acc <- el0_sve_acc` | 120 | 11 |
| bdev page cache: ext4 inode table (__getblk_slow) | `filemap_alloc_folio_noprof.part.0 <- __filemap_get_folio_mpol <- __getblk_slow` | 96 | 34 |
| page_owner stackdepot (observer) | `register_dummy_stack <- init_page_owner <- page_ext_init` | 92 | 16 |
| buffer_head slab | `alloc_slab_obj_exts <- __memcg_slab_post_alloc_hook <- alloc_buffer_head` | 76 | 12 |
| ext4 inode slab | `ext4_alloc_inode <- alloc_inode <- iget_locked` | 72 | 5 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `copy_process <- kernel_clone <- __do_sys_clone` | 68 | 7 |
| other inode slab (debugfs, tracefs, shmem, sock, pipe) | `sock_alloc_inode <- alloc_inode <- sock_alloc` | 56 | 6 |
| vmalloc page tables (kernel PTEs for vmap areas, permanent) | `__pte_alloc_kernel <- vmap_small_pages_range_noflush <- __vmap_pages_range_noflush` | 54 | 20 |
| vmap_area slab (vmalloc bookkeeping) | `alloc_vmap_area <- __get_vm_area_node <- copy_process` | 53 | 27 |
| task: vma / maple tree slab | `vm_area_dup <- dup_mmap <- copy_process` | 49 | 23 |
| block I/O (bio, request, mempool) | `bio_alloc_bioset <- ext4_bio_write_folio <- mpage_submit_folio` | 48 | 6 |
| dentry slab | `__d_alloc <- d_alloc <- lookup_one_qstr_excl` | 40 | 19 |
| bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) | `bio_alloc_bioset <- __bh_submit <- __block_write_full_folio` | 36 | 11 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `ext4_inode_attach_jinode <- ext4_file_open <- do_dentry_open` | 32 | 22 |
| jbd2 journal structures | `do_get_write_access <- jbd2_journal_get_write_access <- __ext4_journal_get_write_access` | 32 | 4 |
| buffer_head slab | `alloc_buffer_head <- create_empty_buffers <- ext4_block_write_begin` | 28 | 17 |
| proc inodes / proc | `alloc_inode <- path_from_stashed <- ns_get_path` | 28 | 6 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `__es_insert_extent <- ext4_es_cache_extent <- ext4_ext_map_blocks` | 25 | 16 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `ext4_free_blocks <- ext4_ext_remove_space <- ext4_ext_truncate` | 25 | 14 |
| xarray / radix tree nodes | `radix_tree_node_alloc.constprop.0 <- idr_get_free <- idr_alloc_u32` | 24 | 6 |
| buffer_head slab | `alloc_buffer_head <- jbd2_journal_write_metadata_buffer <- jbd2_journal_commit_transaction` | 24 | 15 |
| block I/O (bio, request, mempool) | `virtqueue_add_split <- virtqueue_add_sgs <- virtblk_add_req` | 24 | 2 |
| dentry slab | `__d_alloc <- d_alloc_anon <- path_from_stashed` | 23 | 16 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `__es_insert_extent <- ext4_es_insert_delayed_extent <- ext4_da_get_block_prep` | 20 | 14 |
| task: vma / maple tree slab | `__prefill_sheaf_pfmemalloc <- kmem_cache_prefill_sheaf <- mas_preallocate` | 18 | 9 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `alloc_pid <- copy_process <- kernel_clone` | 16 | 9 |
| other inode slab (debugfs, tracefs, shmem, sock, pipe) | `shmem_alloc_inode <- alloc_inode <- new_inode` | 16 | 4 |
| workqueue / RCU / kthread | `__alloc_empty_sheaf <- __kfree_rcu_sheaf <- kvfree_call_rcu` | 16 | 4 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `futex_hash_allocate <- futex_hash_allocate_default <- copy_process` | 16 | 2 |

## `s5-remount`: 55694 non-movable pages in 215 blocks, 6 regions (Δ vs `s4-drop3b`: +460 pages, +0 blocks)

Per region (pages / blocks; new blocks = non-movable here, clean in `s0-boot`):

| region | `s0-boot` pages / blocks | `s5-remount` pages / blocks | new blocks |
|---|---|---|---|
| 3 | 512 / 1 | 512 / 1 | 0 |
| 4 | 55372 / 145 | 53513 / 151 | 7 |
| 5 | 0 / 0 | 519 / 18 | 18 |
| 6 | 0 / 0 | 606 / 20 | 20 |
| 7 | 0 / 0 | 386 / 19 | 19 |
| 8 | 0 / 0 | 158 / 6 | 6 |

70 new blocks in regions {4: 7, 5: 18, 6: 20, 7: 19, 8: 6}; 1 reference blocks now clean.

| site category | pages `s0-boot` | pages `s5-remount` | Δ vs `s4-drop3b` | pages in new blocks | new blocks touched | regions | top comms in new blocks (pages) |
|---|---|---|---|---|---|---|---|
| task: task_struct/mm/signal/files/cred slab (copy_process) | 1280 | 1972 | -17 | 331 | 30 | 5 | stress-ng-pthre:219, stress-ng-fork:64, bash:12 |
| buffer_head slab | 1089 | 375 | +0 | 130 | 36 | 5 | dd:76, bash:28, jbd2/vdb-8:24 |
| task: SVE state | 0 | 232 | +0 | 120 | 11 | 5 | stress-ng-pthre:120 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | 43 | 227 | -1 | 120 | 46 | 5 | bash:81, rm:29, kworker/u32:3:7 |
| bdev page cache: ext4 directory blocks (__getblk_slow) | 554 | 425 | +384 | 118 | 31 | 5 | mount:114, python3:4 |
| block I/O (bio, request, mempool) | 421 | 543 | +0 | 93 | 13 | 5 | sync:28, kworker/u32:3:24, kworker/u32:4:16 |
| page_owner stackdepot (observer) | 37022 | 37211 | +0 | 92 | 16 | 4 | stress-ng-vm:16, ld:16, rm:12 |
| other inode slab (debugfs, tracefs, shmem, sock, pipe) | 555 | 672 | +8 | 91 | 20 | 5 | stat:56, bash:19, gcc:16 |
| bdev page cache: ext4 inode table (__getblk_slow) | 721 | 501 | +1 | 87 | 30 | 5 | python3:43, sleep:25, bash:19 |
| dentry slab | 944 | 577 | -3 | 80 | 29 | 5 | rm:39, stress-ng-pthre:22, bash:7 |
| ext4 inode slab | 266 | 290 | -8 | 72 | 5 | 4 | rm:40, cat:32 |
| task: vma / maple tree slab | 293 | 427 | -2 | 70 | 30 | 5 | stress-ng-fork:48, stress-ng-pthre:19, as:1 |
| jbd2 journal structures | 44 | 153 | +0 | 62 | 23 | 5 | rm:25, bash:14, cat:11 |
| vmap_area slab (vmalloc bookkeeping) | 59 | 222 | +0 | 60 | 27 | 5 | stress-ng-pthre:57, stress-ng-fork:3 |
| vmalloc page tables (kernel PTEs for vmap areas, permanent) | 6 | 254 | +0 | 54 | 20 | 4 | stress-ng-pthre:53, stress-ng-fork:1 |
| bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) | 291 | 239 | +2 | 37 | 12 | 4 | sync:36, mount:1 |
| proc inodes / proc | 291 | 354 | +0 | 36 | 8 | 5 | stress-ng-pthre:28, stress-ng-fork:4, systemd-journal:4 |
| xarray / radix tree nodes | 300 | 312 | +0 | 36 | 9 | 4 | stress-ng-fork:12, stress-ng-pthre:12, stress-ng:4 |
| kmalloc other (unknown caller) | 668 | 722 | +0 | 21 | 7 | 4 | stress-ng-pthre:15, stress-ng-fork:4, ?:1 |
| ext4 buddy cache (ext4_mb_init_group) | 332 | 96 | +96 | 18 | 17 | 4 | ext4lazyinit:18 |
| workqueue / RCU / kthread | 66 | 94 | +0 | 16 | 4 | 3 | stress-ng-pthre:16 |
| exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) | 221 | 274 | +2 | 10 | 7 | 4 | bash:4, cat:2, gzip:2 |
| memcg slab obj_ext | 77 | 122 | +0 | 9 | 4 | 2 | bash:9 |
| vfs other (files, mounts, names, pipes, epoll) | 163 | 190 | -2 | 3 | 2 | 2 | cat:3 |
| task: page tables | 50 | 48 | -2 | 2 | 1 | 1 | cat:1, bash:1 |
| bdev page cache: ext4 bitmaps / group desc / extents (__getblk_slow) | 4 | 4 | +2 | 2 | 2 | 1 | mount:2 |
| boot/static (hashes, btf, bpf pack, cma, its, mempool init, ring buffer, probes) | 6475 | 6473 | +0 | 0 | 0 | 0 |  |
| kernfs/sysfs/cgroup (node, inode) | 2592 | 1612 | +0 | 0 | 0 | 0 |  |
| network (sk, skb, sockets, page_pool, netlink) | 423 | 439 | +0 | 0 | 0 | 0 |  |
| percpu chunks | 364 | 364 | +0 | 0 | 0 | 0 |  |
| vmalloc other | 123 | 123 | +0 | 0 | 0 | 0 |  |
| other | 106 | 106 | +0 | 0 | 0 | 0 |  |
| tracing / ftrace / tracefs | 34 | 34 | +0 | 0 | 0 | 0 |  |
| nsfs / pidfs stashed inodes and dentries | 7 | 7 | +0 | 0 | 0 | 0 |  |

New blocks whose only non-movable content is one category: buffer_head slab: 1, vmap_area slab (vmalloc bookkeeping): 1

Greedy: categories whose removal cleans the most remaining new blocks (ZONE_NORMAL = regions ≥ 4):

| step | remove category | new blocks cleaned | new blocks left | ZONE_NORMAL regions still tainted by new blocks | left per region |
|---|---|---|---|---|---|
| 1 | vmap_area slab (vmalloc bookkeeping) | 1 | 69 | 5 | 4:7,5:18,6:19,7:19,8:6 |
| 2 | task: task_struct/mm/signal/files/cred slab (copy_process) | 1 | 68 | 5 | 4:7,5:17,6:19,7:19,8:6 |
| 3 | ext4 other (extent status, mballoc prealloc, jinode, xattr) | 1 | 67 | 5 | 4:6,5:17,6:19,7:19,8:6 |
| 4 | task: vma / maple tree slab | 1 | 66 | 5 | 4:6,5:17,6:19,7:18,8:6 |
| 5 | buffer_head slab | 1 | 65 | 5 | 4:6,5:17,6:18,7:18,8:6 |
| 6 | dentry slab | 3 | 62 | 5 | 4:6,5:15,6:17,7:18,8:6 |
| 7 | jbd2 journal structures | 3 | 59 | 5 | 4:6,5:13,6:16,7:18,8:6 |
| 8 | other inode slab (debugfs, tracefs, shmem, sock, pipe) | 5 | 54 | 5 | 4:5,5:12,6:16,7:15,8:6 |
| 9 | xarray / radix tree nodes | 6 | 48 | 5 | 4:5,5:10,6:15,7:12,8:6 |
| 10 | proc inodes / proc | 3 | 45 | 5 | 4:5,5:10,6:15,7:9,8:6 |
| 11 | ext4 inode slab | 4 | 41 | 5 | 4:4,5:8,6:15,7:9,8:5 |
| 12 | block I/O (bio, request, mempool) | 3 | 38 | 5 | 4:4,5:7,6:14,7:8,8:5 |
| 13 | bdev page cache: ext4 directory blocks (__getblk_slow) | 1 | 37 | 5 | 4:3,5:7,6:14,7:8,8:5 |
| 14 | ext4 buddy cache (ext4_mb_init_group) | 2 | 35 | 5 | 4:3,5:7,6:14,7:7,8:4 |
| 15 | bdev page cache: ext4 inode table (__getblk_slow) | 3 | 32 | 5 | 4:2,5:6,6:14,7:6,8:4 |
| 16 | vmalloc page tables (kernel PTEs for vmap areas, permanent) | 4 | 28 | 5 | 4:2,5:5,6:12,7:6,8:3 |
| 17 | page_owner stackdepot (observer) | 3 | 25 | 5 | 4:2,5:4,6:11,7:6,8:2 |
| 18 | bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) | 6 | 19 | 5 | 4:1,5:4,6:8,7:4,8:2 |
| 19 | task: SVE state | 4 | 15 | 4 | 5:3,6:7,7:3,8:2 |
| 20 | kmalloc other (unknown caller) | 3 | 12 | 4 | 5:3,6:6,7:2,8:1 |
| 21 | exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) | 3 | 9 | 3 | 5:2,6:5,7:2 |
| 22 | workqueue / RCU / kthread | 3 | 6 | 3 | 5:2,6:3,7:1 |
| 23 | vfs other (files, mounts, names, pipes, epoll) | 2 | 4 | 2 | 5:2,6:2 |
| 24 | memcg slab obj_ext | 2 | 2 | 1 | 5:2 |
| 25 | bdev page cache: ext4 bitmaps / group desc / extents (__getblk_slow) | 1 | 1 | 1 | 5:1 |
| 26 | task: page tables | 1 | 0 | 0 |  |

New blocks in ZONE_NORMAL (block: pages, categories):

- region 4 block 2270 (Unmovable): 9 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:8, bash:1
- region 4 block 2271 (Unmovable): 4 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 1; bdev page cache: ext4 inode table (__getblk_slow) 1 — comms stress-ng-fork:2, mount:1, python3:1
- region 4 block 2323 (Reclaimable): 26 pages; ext4 inode slab 8; xarray / radix tree nodes 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 4; proc inodes / proc 4; dentry slab 4; jbd2 journal structures 1; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1 — comms rm:10, bash:6, stress-ng:4
- region 4 block 2358 (Unmovable): 23 pages; task: SVE state 8; task: vma / maple tree slab 4; bdev page cache: ext4 directory blocks (__getblk_slow) 4; bdev page cache: ext4 inode table (__getblk_slow) 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:11, bash:4, mount:4
- region 4 block 2518 (Reclaimable): 19 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 7; buffer_head slab 4; dentry slab 4; other inode slab (debugfs, tracefs, shmem, sock, pipe) 3; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 1 — comms rm:10, bash:6, jbd2/vdb-8:2
- region 4 block 2519 (Reclaimable): 9 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 4; other inode slab (debugfs, tracefs, shmem, sock, pipe) 2; dentry slab 2; jbd2 journal structures 1 — comms bash:4, kworker/u32:3:3, stress-ng-pthre:2
- region 4 block 2521 (Unmovable): 11 pages; block I/O (bio, request, mempool) 8; bdev page cache: ext4 directory blocks (__getblk_slow) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms kworker/u32:1:8, mount:2, bash:1
- region 5 block 2588 (Reclaimable): 29 pages; ext4 inode slab 16; other inode slab (debugfs, tracefs, shmem, sock, pipe) 8; jbd2 journal structures 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; dentry slab 1; buffer_head slab 1 — comms stat:9, rm:9, cat:8
- region 5 block 2634 (Unmovable): 9 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:9
- region 5 block 2782 (Unmovable): 31 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 10; task: SVE state 8; bdev page cache: ext4 directory blocks (__getblk_slow) 4; page_owner stackdepot (observer) 4; bdev page cache: ext4 inode table (__getblk_slow) 2; vmap_area slab (vmalloc bookkeeping) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; task: vma / maple tree slab 1 — comms stress-ng-pthre:19, mount:4, rm:4
- region 5 block 2783 (Unmovable): 52 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 44; page_owner stackdepot (observer) 4; task: vma / maple tree slab 2; bdev page cache: ext4 inode table (__getblk_slow) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:18, collect2:8, xargs:8
- region 5 block 2784 (Reclaimable): 12 pages; dentry slab 8; buffer_head slab 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms rm:5, jbd2/vdb-8:3, stress-ng-pthre:2
- region 5 block 2785 (Reclaimable): 5 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; jbd2 journal structures 2; buffer_head slab 1 — comms bash:3, kworker/u32:0:1, cat:1
- region 5 block 2816 (Unmovable): 49 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 34; bdev page cache: ext4 inode table (__getblk_slow) 5; buffer_head slab 4; task: vma / maple tree slab 2; vmap_area slab (vmalloc bookkeeping) 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1 — comms stress-ng-fork:27, stress-ng-pthre:12, python3:5
- region 5 block 2817 (Unmovable): 32 pages; block I/O (bio, request, mempool) 4; other inode slab (debugfs, tracefs, shmem, sock, pipe) 4; vmap_area slab (vmalloc bookkeeping) 4; buffer_head slab 4; bdev page cache: ext4 inode table (__getblk_slow) 3; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; task: vma / maple tree slab 2; bdev page cache: ext4 directory blocks (__getblk_slow) 2; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; ext4 buddy cache (ext4_mb_init_group) 1; task: task_struct/mm/signal/files/cred slab (copy_process) 1 — comms stress-ng-pthre:9, jbd2/vdb-8:4, gcc:4
- region 5 block 2824 (Reclaimable): 41 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 18; dentry slab 8; xarray / radix tree nodes 4; proc inodes / proc 4; jbd2 journal structures 3; buffer_head slab 3; block I/O (bio, request, mempool) 1 — comms stat:18, bash:7, stress-ng-pthre:5
- region 5 block 2838 (Unmovable): 8 pages; bdev page cache: ext4 directory blocks (__getblk_slow) 3; vmap_area slab (vmalloc bookkeeping) 2; bdev page cache: ext4 inode table (__getblk_slow) 1; task: vma / maple tree slab 1; ext4 buddy cache (ext4_mb_init_group) 1 — comms mount:3, bash:1, stress-ng-pthre:1
- region 5 block 2956 (Reclaimable): 34 pages; proc inodes / proc 8; ext4 inode slab 8; other inode slab (debugfs, tracefs, shmem, sock, pipe) 8; ext4 other (extent status, mballoc prealloc, jinode, xattr) 5; dentry slab 3; buffer_head slab 1; jbd2 journal structures 1 — comms stress-ng-pthre:9, cat:8, stat:8
- region 5 block 2957 (Reclaimable): 17 pages; dentry slab 6; buffer_head slab 4; xarray / radix tree nodes 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; jbd2 journal structures 1 — comms rm:6, bash:4, stress-ng-fork:4
- region 5 block 2968 (Reclaimable): 18 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 5; dentry slab 5; xarray / radix tree nodes 4; buffer_head slab 3; jbd2 journal structures 1 — comms jbd2/vdb-8:6, rm:5, bash:4
- region 5 block 2969 (Reclaimable): 9 pages; dentry slab 4; buffer_head slab 3; jbd2 journal structures 1; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1 — comms bash:3, rm:3, jbd2/vdb-8:1
- region 5 block 2970 (Reclaimable): 6 pages; buffer_head slab 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; dentry slab 2 — comms rm:3, jbd2/vdb-8:2, bash:1
- region 5 block 2971 (Reclaimable): 10 pages; dentry slab 5; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; jbd2 journal structures 1; buffer_head slab 1 — comms rm:4, bash:2, stress-ng-pthre:1
- region 5 block 3034 (Unmovable): 78 pages; task: SVE state 16; buffer_head slab 16; block I/O (bio, request, mempool) 10; bdev page cache: ext4 inode table (__getblk_slow) 6; ext4 other (extent status, mballoc prealloc, jinode, xattr) 5; vmalloc page tables (kernel PTEs for vmap areas, permanent) 5; workqueue / RCU / kthread 4; page_owner stackdepot (observer) 4; memcg slab obj_ext 3; bdev page cache: ext4 directory blocks (__getblk_slow) 3; vmap_area slab (vmalloc bookkeeping) 2; task: vma / maple tree slab 1; task: task_struct/mm/signal/files/cred slab (copy_process) 1; ext4 buddy cache (ext4_mb_init_group) 1; bdev page cache: ext4 bitmaps / group desc / extents (__getblk_slow) 1 — comms stress-ng-pthre:27, dd:16, sync:8
- region 5 block 3035 (Unmovable): 79 pages; bdev page cache: ext4 inode table (__getblk_slow) 14; vmalloc page tables (kernel PTEs for vmap areas, permanent) 12; task: task_struct/mm/signal/files/cred slab (copy_process) 10; bdev page cache: ext4 directory blocks (__getblk_slow) 8; vmap_area slab (vmalloc bookkeeping) 7; kmalloc other (unknown caller) 6; task: vma / maple tree slab 4; other inode slab (debugfs, tracefs, shmem, sock, pipe) 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; buffer_head slab 4; memcg slab obj_ext 2; task: page tables 2; ext4 buddy cache (ext4_mb_init_group) 1; bdev page cache: ext4 bitmaps / group desc / extents (__getblk_slow) 1 — comms stress-ng-pthre:31, python3:12, mount:7
- region 6 block 3088 (Reclaimable): 46 pages; ext4 inode slab 24; ext4 other (extent status, mballoc prealloc, jinode, xattr) 5; proc inodes / proc 4; other inode slab (debugfs, tracefs, shmem, sock, pipe) 4; dentry slab 3; buffer_head slab 3; jbd2 journal structures 2; block I/O (bio, request, mempool) 1 — comms rm:26, bash:9, stress-ng-pthre:5
- region 6 block 3089 (Reclaimable): 11 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 7; buffer_head slab 2; dentry slab 2 — comms bash:9, rm:1, stress-ng-pthre:1
- region 6 block 3138 (Reclaimable): 9 pages; xarray / radix tree nodes 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; buffer_head slab 2; jbd2 journal structures 1 — comms bash:4, dd:4, systemd-journal:1
- region 6 block 3139 (Reclaimable): 4 pages; buffer_head slab 4 — comms bash:2, jbd2/vdb-8:2
- region 6 block 3168 (Unmovable): 35 pages; jbd2 journal structures 8; task: SVE state 8; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 6; page_owner stackdepot (observer) 4; bdev page cache: ext4 directory blocks (__getblk_slow) 3; ext4 buddy cache (ext4_mb_init_group) 1; task: vma / maple tree slab 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; dentry slab 1; bdev page cache: ext4 inode table (__getblk_slow) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms rm:8, stress-ng-pthre:8, sync:6
- region 6 block 3176 (Unmovable): 19 pages; page_owner stackdepot (observer) 8; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; task: vma / maple tree slab 2; bdev page cache: ext4 directory blocks (__getblk_slow) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; bdev page cache: ext4 inode table (__getblk_slow) 1; ext4 buddy cache (ext4_mb_init_group) 1 — comms stress-ng-fork:6, sync:4, stress-ng-pthre:4
- region 6 block 3177 (Unmovable): 26 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 9; buffer_head slab 8; bdev page cache: ext4 inode table (__getblk_slow) 3; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; task: vma / maple tree slab 2; vmap_area slab (vmalloc bookkeeping) 2 — comms stress-ng-pthre:11, dd:8, sync:2
- region 6 block 3186 (Unmovable): 1 pages; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:1
- region 6 block 3368 (Reclaimable): 11 pages; jbd2 journal structures 4; dentry slab 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; buffer_head slab 1 — comms bash:4, stress-ng-pthre:2, rm:2
- region 6 block 3388 (Unmovable): 58 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 17; bdev page cache: ext4 directory blocks (__getblk_slow) 10; block I/O (bio, request, mempool) 8; vmap_area slab (vmalloc bookkeeping) 5; task: vma / maple tree slab 5; bdev page cache: ext4 inode table (__getblk_slow) 4; page_owner stackdepot (observer) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; memcg slab obj_ext 1 — comms stress-ng-fork:13, mount:10, stress-ng-pthre:8
- region 6 block 3389 (Unmovable): 57 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 10; bdev page cache: ext4 directory blocks (__getblk_slow) 8; buffer_head slab 8; task: SVE state 8; bdev page cache: ext4 inode table (__getblk_slow) 5; workqueue / RCU / kthread 4; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 4; vmap_area slab (vmalloc bookkeeping) 3; task: vma / maple tree slab 3; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; kmalloc other (unknown caller) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:27, mount:8, dd:8
- region 6 block 3417 (Unmovable): 31 pages; task: SVE state 16; task: task_struct/mm/signal/files/cred slab (copy_process) 8; page_owner stackdepot (observer) 4; vmap_area slab (vmalloc bookkeeping) 2; task: vma / maple tree slab 1 — comms stress-ng-pthre:26, stress-ng-vm:4, stress-ng-fork:1
- region 6 block 3424 (Unmovable): 29 pages; jbd2 journal structures 8; task: task_struct/mm/signal/files/cred slab (copy_process) 8; task: vma / maple tree slab 3; bdev page cache: ext4 inode table (__getblk_slow) 3; vmap_area slab (vmalloc bookkeeping) 3; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 2 — comms stress-ng-pthre:13, rm:8, stress-ng-fork:3
- region 6 block 3425 (Unmovable): 14 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 4; bdev page cache: ext4 directory blocks (__getblk_slow) 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; bdev page cache: ext4 inode table (__getblk_slow) 1; vmap_area slab (vmalloc bookkeeping) 1; ext4 buddy cache (ext4_mb_init_group) 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms stress-ng-pthre:6, mount:4, bash:3
- region 6 block 3482 (Unmovable): 23 pages; page_owner stackdepot (observer) 8; vmap_area slab (vmalloc bookkeeping) 3; task: vma / maple tree slab 3; bdev page cache: ext4 inode table (__getblk_slow) 3; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 2; ext4 buddy cache (ext4_mb_init_group) 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms stress-ng-pthre:5, stress-ng-vm:4, cat:4
- region 6 block 3483 (Unmovable): 17 pages; page_owner stackdepot (observer) 8; dentry slab 2; bdev page cache: ext4 inode table (__getblk_slow) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 2; vmap_area slab (vmalloc bookkeeping) 1; task: vma / maple tree slab 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms kworker/u32:1:4, stat:4, python3:2
- region 6 block 3488 (Unmovable): 40 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 12; block I/O (bio, request, mempool) 8; page_owner stackdepot (observer) 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; memcg slab obj_ext 3; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; bdev page cache: ext4 directory blocks (__getblk_slow) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vmap_area slab (vmalloc bookkeeping) 1; bdev page cache: ext4 inode table (__getblk_slow) 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1 — comms stress-ng-pthre:12, sync:10, bash:5
- region 6 block 3489 (Unmovable): 72 pages; task: SVE state 16; page_owner stackdepot (observer) 12; buffer_head slab 12; block I/O (bio, request, mempool) 8; vmalloc page tables (kernel PTEs for vmap areas, permanent) 5; other inode slab (debugfs, tracefs, shmem, sock, pipe) 4; task: task_struct/mm/signal/files/cred slab (copy_process) 4; vmap_area slab (vmalloc bookkeeping) 3; bdev page cache: ext4 inode table (__getblk_slow) 3; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; ext4 buddy cache (ext4_mb_init_group) 1; vfs other (files, mounts, names, pipes, epoll) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:24, dd:12, ld:8
- region 6 block 3524 (Unmovable): 45 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 13; task: SVE state 8; bdev page cache: ext4 directory blocks (__getblk_slow) 5; workqueue / RCU / kthread 4; bdev page cache: ext4 inode table (__getblk_slow) 4; kmalloc other (unknown caller) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; task: vma / maple tree slab 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1 — comms stress-ng-pthre:25, mount:5, stress-ng-fork:5
- region 6 block 3525 (Unmovable): 58 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 17; task: SVE state 16; bdev page cache: ext4 directory blocks (__getblk_slow) 6; buffer_head slab 4; page_owner stackdepot (observer) 4; kmalloc other (unknown caller) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; task: vma / maple tree slab 2; vmap_area slab (vmalloc bookkeeping) 1; dentry slab 1; bdev page cache: ext4 inode table (__getblk_slow) 1 — comms stress-ng-pthre:42, mount:6, dd:4
- region 7 block 3598 (Reclaimable): 9 pages; proc inodes / proc 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; buffer_head slab 2 — comms stress-ng-pthre:4, bash:3, jbd2/vdb-8:1
- region 7 block 3599 (Reclaimable): 21 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 8; ext4 other (extent status, mballoc prealloc, jinode, xattr) 4; proc inodes / proc 4; buffer_head slab 3; dentry slab 1; jbd2 journal structures 1 — comms stat:8, bash:4, stress-ng-pthre:4
- region 7 block 3608 (Unmovable): 55 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 16; bdev page cache: ext4 directory blocks (__getblk_slow) 10; page_owner stackdepot (observer) 8; bdev page cache: ext4 inode table (__getblk_slow) 5; task: vma / maple tree slab 4; workqueue / RCU / kthread 4; buffer_head slab 4; vmap_area slab (vmalloc bookkeeping) 2; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms stress-ng-pthre:15, mount:10, stress-ng-fork:8
- region 7 block 3609 (Unmovable): 56 pages; bdev page cache: ext4 directory blocks (__getblk_slow) 15; task: task_struct/mm/signal/files/cred slab (copy_process) 10; page_owner stackdepot (observer) 8; vmalloc page tables (kernel PTEs for vmap areas, permanent) 5; buffer_head slab 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; task: vma / maple tree slab 3; ext4 buddy cache (ext4_mb_init_group) 2; bdev page cache: ext4 inode table (__getblk_slow) 2; vfs other (files, mounts, names, pipes, epoll) 2; vmap_area slab (vmalloc bookkeeping) 2 — comms stress-ng-pthre:17, mount:15, dd:4
- region 7 block 3730 (Reclaimable): 13 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 4; buffer_head slab 3; dentry slab 3; other inode slab (debugfs, tracefs, shmem, sock, pipe) 2; jbd2 journal structures 1 — comms bash:5, rm:4, jbd2/vdb-8:2
- region 7 block 3731 (Reclaimable): 3 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1; dentry slab 1 — comms bash:2, rm:1
- region 7 block 3821 (Reclaimable): 9 pages; xarray / radix tree nodes 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; buffer_head slab 1; block I/O (bio, request, mempool) 1; dentry slab 1 — comms stress-ng-pthre:4, bash:2, jbd2/vdb-8:1
- region 7 block 3828 (Reclaimable): 10 pages; proc inodes / proc 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; buffer_head slab 2; dentry slab 1 — comms systemd-journal:4, rm:2, jbd2/vdb-8:2
- region 7 block 3829 (Reclaimable): 10 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 8; dentry slab 1; buffer_head slab 1 — comms stat:8, stress-ng-pthre:1, bash:1
- region 7 block 3875 (Unmovable): 9 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; task: vma / maple tree slab 1 — comms bash:4, stress-ng-pthre:4, stress-ng-fork:1
- region 7 block 3900 (Reclaimable): 14 pages; xarray / radix tree nodes 4; dentry slab 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; jbd2 journal structures 2; buffer_head slab 1; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1 — comms stress-ng-pthre:5, cat:2, rm:2
- region 7 block 3901 (Reclaimable): 16 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 8; xarray / radix tree nodes 4; jbd2 journal structures 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2 — comms stat:8, bash:4, stress-ng-pthre:4
- region 7 block 3972 (Unmovable): 26 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; block I/O (bio, request, mempool) 8; vmap_area slab (vmalloc bookkeeping) 2; task: vma / maple tree slab 2; bdev page cache: ext4 inode table (__getblk_slow) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 2; ext4 buddy cache (ext4_mb_init_group) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:12, kworker/u32:3:8, bash:2
- region 7 block 3973 (Unmovable): 23 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 16; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; bdev page cache: ext4 directory blocks (__getblk_slow) 2; ext4 buddy cache (ext4_mb_init_group) 1; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:17, bash:3, mount:2
- region 7 block 3992 (Reclaimable): 6 pages; xarray / radix tree nodes 4; jbd2 journal structures 1; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1 — comms stress-ng-fork:4, kworker/u32:0:1, bash:1
- region 7 block 4082 (Unmovable): 18 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 9; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; bdev page cache: ext4 directory blocks (__getblk_slow) 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms stress-ng-pthre:9, sync:4, mount:3
- region 7 block 4084 (Unmovable): 16 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 4; block I/O (bio, request, mempool) 4; bdev page cache: ext4 inode table (__getblk_slow) 3; kmalloc other (unknown caller) 1; ext4 buddy cache (ext4_mb_init_group) 1; task: vma / maple tree slab 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1 — comms kthreadd:4, sync:4, bash:3
- region 7 block 4085 (Unmovable): 29 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 6; task: vma / maple tree slab 5; page_owner stackdepot (observer) 4; vmap_area slab (vmalloc bookkeeping) 3; bdev page cache: ext4 inode table (__getblk_slow) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 1 — comms stress-ng-pthre:13, sync:6, cat:4
- region 7 block 4090 (Unmovable): 43 pages; block I/O (bio, request, mempool) 24; task: SVE state 8; task: task_struct/mm/signal/files/cred slab (copy_process) 4; buffer_head slab 4; dentry slab 1; vmap_area slab (vmalloc bookkeeping) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:9, cat:8, sync:8
- region 8 block 4101 (Unmovable): 7 pages; task: vma / maple tree slab 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; ext4 buddy cache (ext4_mb_init_group) 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms stress-ng-fork:2, bash:2, ext4lazyinit:1
- region 8 block 4118 (Unmovable): 47 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 12; task: SVE state 8; jbd2 journal structures 8; buffer_head slab 4; other inode slab (debugfs, tracefs, shmem, sock, pipe) 4; bdev page cache: ext4 inode table (__getblk_slow) 3; task: vma / maple tree slab 3; ext4 buddy cache (ext4_mb_init_group) 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1; dentry slab 1; kmalloc other (unknown caller) 1 — comms stress-ng-pthre:19, cat:9, stress-ng-fork:5
- region 8 block 4119 (Unmovable): 28 pages; block I/O (bio, request, mempool) 8; bdev page cache: ext4 directory blocks (__getblk_slow) 7; kmalloc other (unknown caller) 4; vmap_area slab (vmalloc bookkeeping) 3; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; ext4 buddy cache (ext4_mb_init_group) 1; bdev page cache: ext4 inode table (__getblk_slow) 1; task: vma / maple tree slab 1 — comms stress-ng-pthre:10, kworker/u32:3:8, mount:7
- region 8 block 4142 (Reclaimable): 35 pages; ext4 inode slab 16; ext4 other (extent status, mballoc prealloc, jinode, xattr) 7; proc inodes / proc 4; buffer_head slab 3; dentry slab 2; jbd2 journal structures 2; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1 — comms cat:16, bash:13, stress-ng-pthre:4
- region 8 block 4494 (Unmovable): 5 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; task: vma / maple tree slab 2; ext4 buddy cache (ext4_mb_init_group) 1 — comms bash:2, stress-ng-fork:2, ext4lazyinit:1
- region 8 block 4495 (Unmovable): 36 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 16; jbd2 journal structures 8; page_owner stackdepot (observer) 4; task: vma / maple tree slab 4; dentry slab 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1; bdev page cache: ext4 inode table (__getblk_slow) 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms stress-ng-pthre:17, rm:8, stress-ng-vm:4

| category | site (first 3 frames) | pages in new blocks | blocks |
|---|---|---|---|
| task: task_struct/mm/signal/files/cred slab (copy_process) | `copy_process <- kernel_clone <- __do_sys_clone3` | 203 | 23 |
| task: SVE state | `sve_alloc <- do_sve_acc <- el0_sve_acc` | 120 | 11 |
| bdev page cache: ext4 directory blocks (__getblk_slow) | `filemap_alloc_folio_noprof.part.0 <- __filemap_get_folio_mpol <- __getblk_slow` | 118 | 31 |
| page_owner stackdepot (observer) | `register_dummy_stack <- init_page_owner <- page_ext_init` | 92 | 16 |
| bdev page cache: ext4 inode table (__getblk_slow) | `filemap_alloc_folio_noprof.part.0 <- __filemap_get_folio_mpol <- __getblk_slow` | 87 | 30 |
| buffer_head slab | `alloc_slab_obj_exts <- __memcg_slab_post_alloc_hook <- alloc_buffer_head` | 76 | 12 |
| ext4 inode slab | `ext4_alloc_inode <- alloc_inode <- iget_locked` | 72 | 5 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `copy_process <- kernel_clone <- __do_sys_clone` | 68 | 7 |
| other inode slab (debugfs, tracefs, shmem, sock, pipe) | `sock_alloc_inode <- alloc_inode <- sock_alloc` | 56 | 6 |
| vmalloc page tables (kernel PTEs for vmap areas, permanent) | `__pte_alloc_kernel <- vmap_small_pages_range_noflush <- __vmap_pages_range_noflush` | 54 | 20 |
| vmap_area slab (vmalloc bookkeeping) | `alloc_vmap_area <- __get_vm_area_node <- copy_process` | 53 | 27 |
| task: vma / maple tree slab | `vm_area_dup <- dup_mmap <- copy_process` | 49 | 23 |
| block I/O (bio, request, mempool) | `bio_alloc_bioset <- ext4_bio_write_folio <- mpage_submit_folio` | 48 | 6 |
| dentry slab | `__d_alloc <- d_alloc <- lookup_one_qstr_excl` | 39 | 18 |
| bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) | `bio_alloc_bioset <- __bh_submit <- __block_write_full_folio` | 36 | 11 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `ext4_inode_attach_jinode <- ext4_file_open <- do_dentry_open` | 32 | 22 |
| jbd2 journal structures | `do_get_write_access <- jbd2_journal_get_write_access <- __ext4_journal_get_write_access` | 32 | 4 |
| buffer_head slab | `alloc_buffer_head <- create_empty_buffers <- ext4_block_write_begin` | 28 | 17 |
| proc inodes / proc | `alloc_inode <- path_from_stashed <- ns_get_path` | 28 | 6 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `ext4_free_blocks <- ext4_ext_remove_space <- ext4_ext_truncate` | 25 | 14 |
| xarray / radix tree nodes | `radix_tree_node_alloc.constprop.0 <- idr_get_free <- idr_alloc_u32` | 24 | 6 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `__es_insert_extent <- ext4_es_cache_extent <- ext4_ext_map_blocks` | 24 | 16 |
| buffer_head slab | `alloc_buffer_head <- jbd2_journal_write_metadata_buffer <- jbd2_journal_commit_transaction` | 24 | 15 |
| block I/O (bio, request, mempool) | `virtqueue_add_split <- virtqueue_add_sgs <- virtblk_add_req` | 24 | 2 |
| dentry slab | `__d_alloc <- d_alloc_anon <- path_from_stashed` | 22 | 16 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `__es_insert_extent <- ext4_es_insert_delayed_extent <- ext4_da_get_block_prep` | 20 | 14 |
| ext4 buddy cache (ext4_mb_init_group) | `filemap_alloc_folio_noprof.part.0 <- __filemap_get_folio_mpol <- ext4_mb_init_group` | 18 | 17 |
| task: vma / maple tree slab | `__prefill_sheaf_pfmemalloc <- kmem_cache_prefill_sheaf <- mas_preallocate` | 18 | 9 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `alloc_pid <- copy_process <- kernel_clone` | 16 | 9 |
| other inode slab (debugfs, tracefs, shmem, sock, pipe) | `shmem_alloc_inode <- alloc_inode <- new_inode` | 16 | 4 |

## `s6-compact`: 55070 non-movable pages in 215 blocks, 6 regions (Δ vs `s5-remount`: -624 pages, +0 blocks)

Per region (pages / blocks; new blocks = non-movable here, clean in `s0-boot`):

| region | `s0-boot` pages / blocks | `s6-compact` pages / blocks | new blocks |
|---|---|---|---|
| 3 | 512 / 1 | 512 / 1 | 0 |
| 4 | 55372 / 145 | 52963 / 151 | 7 |
| 5 | 0 / 0 | 504 / 18 | 18 |
| 6 | 0 / 0 | 575 / 20 | 20 |
| 7 | 0 / 0 | 364 / 19 | 19 |
| 8 | 0 / 0 | 152 / 6 | 6 |

70 new blocks in regions {4: 7, 5: 18, 6: 20, 7: 19, 8: 6}; 1 reference blocks now clean.

| site category | pages `s0-boot` | pages `s6-compact` | Δ vs `s5-remount` | pages in new blocks | new blocks touched | regions | top comms in new blocks (pages) |
|---|---|---|---|---|---|---|---|
| task: task_struct/mm/signal/files/cred slab (copy_process) | 1280 | 1976 | +4 | 335 | 30 | 5 | stress-ng-pthre:219, stress-ng-fork:64, bash:16 |
| buffer_head slab | 1089 | 375 | +0 | 130 | 36 | 5 | dd:76, bash:28, jbd2/vdb-8:24 |
| task: SVE state | 0 | 232 | +0 | 120 | 11 | 5 | stress-ng-pthre:120 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | 43 | 227 | +0 | 120 | 46 | 5 | bash:81, rm:29, kworker/u32:3:7 |
| bdev page cache: ext4 directory blocks (__getblk_slow) | 554 | 385 | -40 | 115 | 30 | 5 | mount:114, python3:1 |
| block I/O (bio, request, mempool) | 421 | 543 | +0 | 93 | 13 | 5 | sync:28, kworker/u32:3:24, kworker/u32:4:16 |
| page_owner stackdepot (observer) | 37022 | 37211 | +0 | 92 | 16 | 4 | stress-ng-vm:16, ld:16, rm:12 |
| other inode slab (debugfs, tracefs, shmem, sock, pipe) | 555 | 672 | +0 | 91 | 20 | 5 | stat:56, bash:19, gcc:16 |
| dentry slab | 944 | 579 | +2 | 88 | 36 | 5 | rm:39, stress-ng-pthre:22, bash:14 |
| ext4 inode slab | 266 | 290 | +0 | 72 | 5 | 4 | rm:40, cat:32 |
| task: vma / maple tree slab | 293 | 426 | -1 | 70 | 30 | 5 | stress-ng-fork:48, stress-ng-pthre:19, as:1 |
| jbd2 journal structures | 44 | 153 | +0 | 62 | 23 | 5 | rm:25, bash:14, cat:11 |
| vmap_area slab (vmalloc bookkeeping) | 59 | 222 | +0 | 60 | 27 | 5 | stress-ng-pthre:57, stress-ng-fork:3 |
| vmalloc page tables (kernel PTEs for vmap areas, permanent) | 6 | 254 | +0 | 54 | 20 | 4 | stress-ng-pthre:53, stress-ng-fork:1 |
| bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) | 291 | 239 | +0 | 37 | 12 | 4 | sync:36, mount:1 |
| proc inodes / proc | 291 | 354 | +0 | 36 | 8 | 5 | stress-ng-pthre:28, stress-ng-fork:4, systemd-journal:4 |
| xarray / radix tree nodes | 300 | 312 | +0 | 36 | 9 | 4 | stress-ng-fork:12, stress-ng-pthre:12, stress-ng:4 |
| kmalloc other (unknown caller) | 668 | 722 | +0 | 21 | 7 | 4 | stress-ng-pthre:15, stress-ng-fork:4, ?:1 |
| workqueue / RCU / kthread | 66 | 94 | +0 | 16 | 4 | 3 | stress-ng-pthre:16 |
| exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) | 221 | 274 | +0 | 13 | 9 | 3 | bash:10, sshd-session:1, gcc:1 |
| memcg slab obj_ext | 77 | 122 | +0 | 9 | 4 | 2 | bash:9 |
| network (sk, skb, sockets, page_pool, netlink) | 423 | 439 | +0 | 8 | 1 | 1 | sshd-session:8 |
| vfs other (files, mounts, names, pipes, epoll) | 163 | 193 | +3 | 6 | 3 | 2 | cat:6 |
| task: page tables | 50 | 50 | +2 | 4 | 4 | 3 | sshd-session:3, bash:1 |
| bdev page cache: ext4 bitmaps / group desc / extents (__getblk_slow) | 4 | 4 | +0 | 2 | 2 | 1 | mount:2 |
| bdev page cache: ext4 inode table (__getblk_slow) | 721 | 4 | -497 | 1 | 1 | 1 | python3:1 |
| ext4 buddy cache (ext4_mb_init_group) | 332 | 1 | -95 | 1 | 1 | 1 | ext4lazyinit:1 |
| boot/static (hashes, btf, bpf pack, cma, its, mempool init, ring buffer, probes) | 6475 | 6471 | -2 | 0 | 0 | 0 |  |
| kernfs/sysfs/cgroup (node, inode) | 2592 | 1612 | +0 | 0 | 0 | 0 |  |
| percpu chunks | 364 | 364 | +0 | 0 | 0 | 0 |  |
| vmalloc other | 123 | 123 | +0 | 0 | 0 | 0 |  |
| other | 106 | 106 | +0 | 0 | 0 | 0 |  |
| tracing / ftrace / tracefs | 34 | 34 | +0 | 0 | 0 | 0 |  |
| nsfs / pidfs stashed inodes and dentries | 7 | 7 | +0 | 0 | 0 | 0 |  |

New blocks whose only non-movable content is one category: buffer_head slab: 1, vmap_area slab (vmalloc bookkeeping): 1

Greedy: categories whose removal cleans the most remaining new blocks (ZONE_NORMAL = regions ≥ 4):

| step | remove category | new blocks cleaned | new blocks left | ZONE_NORMAL regions still tainted by new blocks | left per region |
|---|---|---|---|---|---|
| 1 | vmap_area slab (vmalloc bookkeeping) | 1 | 69 | 5 | 4:7,5:18,6:19,7:19,8:6 |
| 2 | task: task_struct/mm/signal/files/cred slab (copy_process) | 1 | 68 | 5 | 4:7,5:17,6:19,7:19,8:6 |
| 3 | ext4 other (extent status, mballoc prealloc, jinode, xattr) | 1 | 67 | 5 | 4:6,5:17,6:19,7:19,8:6 |
| 4 | bdev page cache: ext4 directory blocks (__getblk_slow) | 1 | 66 | 5 | 4:5,5:17,6:19,7:19,8:6 |
| 5 | task: vma / maple tree slab | 2 | 64 | 5 | 4:5,5:16,6:19,7:18,8:6 |
| 6 | block I/O (bio, request, mempool) | 2 | 62 | 5 | 4:4,5:16,6:19,7:17,8:6 |
| 7 | vmalloc page tables (kernel PTEs for vmap areas, permanent) | 1 | 61 | 5 | 4:4,5:16,6:19,7:17,8:5 |
| 8 | kmalloc other (unknown caller) | 1 | 60 | 5 | 4:4,5:16,6:19,7:16,8:5 |
| 9 | dentry slab | 1 | 59 | 5 | 4:4,5:16,6:19,7:16,8:4 |
| 10 | buffer_head slab | 4 | 55 | 5 | 4:4,5:14,6:17,7:16,8:4 |
| 11 | jbd2 journal structures | 3 | 52 | 5 | 4:4,5:12,6:16,7:16,8:4 |
| 12 | other inode slab (debugfs, tracefs, shmem, sock, pipe) | 5 | 47 | 5 | 4:3,5:11,6:16,7:13,8:4 |
| 13 | xarray / radix tree nodes | 7 | 40 | 5 | 4:3,5:9,6:15,7:9,8:4 |
| 14 | proc inodes / proc | 4 | 36 | 5 | 4:3,5:8,6:15,7:6,8:4 |
| 15 | ext4 inode slab | 5 | 31 | 5 | 4:2,5:6,6:14,7:6,8:3 |
| 16 | bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) | 4 | 27 | 5 | 4:1,5:5,6:13,7:5,8:3 |
| 17 | page_owner stackdepot (observer) | 4 | 23 | 5 | 4:1,5:4,6:11,7:4,8:3 |
| 18 | task: SVE state | 6 | 17 | 4 | 5:3,6:8,7:3,8:3 |
| 19 | exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) | 3 | 14 | 4 | 5:3,6:7,7:1,8:3 |
| 20 | workqueue / RCU / kthread | 3 | 11 | 3 | 5:3,6:5,8:3 |
| 21 | task: page tables | 3 | 8 | 3 | 5:3,6:3,8:2 |
| 22 | memcg slab obj_ext | 2 | 6 | 3 | 5:3,6:1,8:2 |
| 23 | vfs other (files, mounts, names, pipes, epoll) | 1 | 5 | 2 | 5:3,8:2 |
| 24 | bdev page cache: ext4 bitmaps / group desc / extents (__getblk_slow) | 2 | 3 | 2 | 5:1,8:2 |
| 25 | bdev page cache: ext4 inode table (__getblk_slow) | 1 | 2 | 2 | 5:1,8:1 |
| 26 | network (sk, skb, sockets, page_pool, netlink) | 1 | 1 | 1 | 8:1 |
| 27 | ext4 buddy cache (ext4_mb_init_group) | 1 | 0 | 0 |  |

New blocks in ZONE_NORMAL (block: pages, categories):

- region 4 block 2270 (Unmovable): 9 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:8, bash:1
- region 4 block 2271 (Unmovable): 3 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 1 — comms stress-ng-fork:2, mount:1
- region 4 block 2323 (Reclaimable): 26 pages; ext4 inode slab 8; xarray / radix tree nodes 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 4; proc inodes / proc 4; dentry slab 4; jbd2 journal structures 1; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1 — comms rm:10, bash:6, stress-ng:4
- region 4 block 2358 (Unmovable): 20 pages; task: SVE state 8; task: vma / maple tree slab 4; bdev page cache: ext4 directory blocks (__getblk_slow) 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:11, mount:4, bash:3
- region 4 block 2518 (Reclaimable): 19 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 7; buffer_head slab 4; dentry slab 4; other inode slab (debugfs, tracefs, shmem, sock, pipe) 3; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 1 — comms rm:10, bash:6, jbd2/vdb-8:2
- region 4 block 2519 (Reclaimable): 9 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 4; other inode slab (debugfs, tracefs, shmem, sock, pipe) 2; dentry slab 2; jbd2 journal structures 1 — comms bash:4, kworker/u32:3:3, stress-ng-pthre:2
- region 4 block 2521 (Unmovable): 11 pages; block I/O (bio, request, mempool) 8; bdev page cache: ext4 directory blocks (__getblk_slow) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms kworker/u32:1:8, mount:2, bash:1
- region 5 block 2588 (Reclaimable): 29 pages; ext4 inode slab 16; other inode slab (debugfs, tracefs, shmem, sock, pipe) 8; jbd2 journal structures 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; dentry slab 1; buffer_head slab 1 — comms stat:9, rm:9, cat:8
- region 5 block 2634 (Unmovable): 9 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:9
- region 5 block 2782 (Unmovable): 29 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 10; task: SVE state 8; bdev page cache: ext4 directory blocks (__getblk_slow) 4; page_owner stackdepot (observer) 4; vmap_area slab (vmalloc bookkeeping) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; task: vma / maple tree slab 1 — comms stress-ng-pthre:19, mount:4, rm:4
- region 5 block 2783 (Unmovable): 51 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 44; page_owner stackdepot (observer) 4; task: vma / maple tree slab 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:18, collect2:8, xargs:8
- region 5 block 2784 (Reclaimable): 12 pages; dentry slab 8; buffer_head slab 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms rm:5, jbd2/vdb-8:3, stress-ng-pthre:2
- region 5 block 2785 (Reclaimable): 5 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; jbd2 journal structures 2; buffer_head slab 1 — comms bash:3, kworker/u32:0:1, cat:1
- region 5 block 2816 (Unmovable): 53 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 34; network (sk, skb, sockets, page_pool, netlink) 8; buffer_head slab 4; task: vma / maple tree slab 2; vmap_area slab (vmalloc bookkeeping) 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1; dentry slab 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1 — comms stress-ng-fork:27, stress-ng-pthre:12, sshd-session:8
- region 5 block 2817 (Unmovable): 28 pages; block I/O (bio, request, mempool) 4; other inode slab (debugfs, tracefs, shmem, sock, pipe) 4; vmap_area slab (vmalloc bookkeeping) 4; buffer_head slab 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; task: vma / maple tree slab 2; bdev page cache: ext4 directory blocks (__getblk_slow) 2; dentry slab 1; task: task_struct/mm/signal/files/cred slab (copy_process) 1 — comms stress-ng-pthre:9, jbd2/vdb-8:4, gcc:4
- region 5 block 2824 (Reclaimable): 41 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 18; dentry slab 8; xarray / radix tree nodes 4; proc inodes / proc 4; jbd2 journal structures 3; buffer_head slab 3; block I/O (bio, request, mempool) 1 — comms stat:18, bash:7, stress-ng-pthre:5
- region 5 block 2838 (Unmovable): 6 pages; bdev page cache: ext4 directory blocks (__getblk_slow) 3; vmap_area slab (vmalloc bookkeeping) 2; task: vma / maple tree slab 1 — comms mount:3, stress-ng-pthre:1, as:1
- region 5 block 2956 (Reclaimable): 34 pages; proc inodes / proc 8; ext4 inode slab 8; other inode slab (debugfs, tracefs, shmem, sock, pipe) 8; ext4 other (extent status, mballoc prealloc, jinode, xattr) 5; dentry slab 3; buffer_head slab 1; jbd2 journal structures 1 — comms stress-ng-pthre:9, cat:8, stat:8
- region 5 block 2957 (Reclaimable): 17 pages; dentry slab 6; buffer_head slab 4; xarray / radix tree nodes 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; jbd2 journal structures 1 — comms rm:6, bash:4, stress-ng-fork:4
- region 5 block 2968 (Reclaimable): 18 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 5; dentry slab 5; xarray / radix tree nodes 4; buffer_head slab 3; jbd2 journal structures 1 — comms jbd2/vdb-8:6, rm:5, bash:4
- region 5 block 2969 (Reclaimable): 9 pages; dentry slab 4; buffer_head slab 3; jbd2 journal structures 1; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1 — comms bash:3, rm:3, jbd2/vdb-8:1
- region 5 block 2970 (Reclaimable): 6 pages; buffer_head slab 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; dentry slab 2 — comms rm:3, jbd2/vdb-8:2, bash:1
- region 5 block 2971 (Reclaimable): 10 pages; dentry slab 5; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; jbd2 journal structures 1; buffer_head slab 1 — comms rm:4, bash:2, stress-ng-pthre:1
- region 5 block 3034 (Unmovable): 82 pages; task: SVE state 16; buffer_head slab 16; block I/O (bio, request, mempool) 10; task: task_struct/mm/signal/files/cred slab (copy_process) 9; ext4 other (extent status, mballoc prealloc, jinode, xattr) 5; vmalloc page tables (kernel PTEs for vmap areas, permanent) 5; workqueue / RCU / kthread 4; page_owner stackdepot (observer) 4; memcg slab obj_ext 3; bdev page cache: ext4 directory blocks (__getblk_slow) 3; vfs other (files, mounts, names, pipes, epoll) 2; vmap_area slab (vmalloc bookkeeping) 2; task: page tables 1; task: vma / maple tree slab 1; bdev page cache: ext4 bitmaps / group desc / extents (__getblk_slow) 1 — comms stress-ng-pthre:27, dd:16, bash:12
- region 5 block 3035 (Unmovable): 65 pages; vmalloc page tables (kernel PTEs for vmap areas, permanent) 12; task: task_struct/mm/signal/files/cred slab (copy_process) 10; vmap_area slab (vmalloc bookkeeping) 7; bdev page cache: ext4 directory blocks (__getblk_slow) 6; kmalloc other (unknown caller) 6; task: vma / maple tree slab 4; other inode slab (debugfs, tracefs, shmem, sock, pipe) 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; buffer_head slab 4; memcg slab obj_ext 2; dentry slab 2; vfs other (files, mounts, names, pipes, epoll) 2; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; bdev page cache: ext4 bitmaps / group desc / extents (__getblk_slow) 1 — comms stress-ng-pthre:31, mount:7, stress-ng-fork:7
- region 6 block 3088 (Reclaimable): 46 pages; ext4 inode slab 24; ext4 other (extent status, mballoc prealloc, jinode, xattr) 5; proc inodes / proc 4; other inode slab (debugfs, tracefs, shmem, sock, pipe) 4; dentry slab 3; buffer_head slab 3; jbd2 journal structures 2; block I/O (bio, request, mempool) 1 — comms rm:26, bash:9, stress-ng-pthre:5
- region 6 block 3089 (Reclaimable): 11 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 7; buffer_head slab 2; dentry slab 2 — comms bash:9, rm:1, stress-ng-pthre:1
- region 6 block 3138 (Reclaimable): 9 pages; xarray / radix tree nodes 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; buffer_head slab 2; jbd2 journal structures 1 — comms bash:4, dd:4, systemd-journal:1
- region 6 block 3139 (Reclaimable): 4 pages; buffer_head slab 4 — comms bash:2, jbd2/vdb-8:2
- region 6 block 3168 (Unmovable): 32 pages; jbd2 journal structures 8; task: SVE state 8; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 6; page_owner stackdepot (observer) 4; bdev page cache: ext4 directory blocks (__getblk_slow) 3; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; task: vma / maple tree slab 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms rm:8, stress-ng-pthre:8, sync:6
- region 6 block 3176 (Unmovable): 19 pages; page_owner stackdepot (observer) 8; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; task: vma / maple tree slab 2; bdev page cache: ext4 directory blocks (__getblk_slow) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; dentry slab 1; task: page tables 1 — comms stress-ng-fork:6, sync:4, stress-ng-pthre:4
- region 6 block 3177 (Unmovable): 23 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 9; buffer_head slab 8; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; task: vma / maple tree slab 2; vmap_area slab (vmalloc bookkeeping) 2 — comms stress-ng-pthre:11, dd:8, sync:2
- region 6 block 3186 (Unmovable): 1 pages; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:1
- region 6 block 3368 (Reclaimable): 11 pages; jbd2 journal structures 4; dentry slab 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; buffer_head slab 1 — comms bash:4, stress-ng-pthre:2, rm:2
- region 6 block 3388 (Unmovable): 55 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 17; bdev page cache: ext4 directory blocks (__getblk_slow) 10; block I/O (bio, request, mempool) 8; vmap_area slab (vmalloc bookkeeping) 5; task: vma / maple tree slab 5; page_owner stackdepot (observer) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; memcg slab obj_ext 1 — comms stress-ng-fork:13, mount:10, stress-ng-pthre:8
- region 6 block 3389 (Unmovable): 52 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 10; bdev page cache: ext4 directory blocks (__getblk_slow) 8; buffer_head slab 8; task: SVE state 8; workqueue / RCU / kthread 4; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 4; vmap_area slab (vmalloc bookkeeping) 3; task: vma / maple tree slab 3; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; kmalloc other (unknown caller) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:27, mount:8, dd:8
- region 6 block 3417 (Unmovable): 31 pages; task: SVE state 16; task: task_struct/mm/signal/files/cred slab (copy_process) 8; page_owner stackdepot (observer) 4; vmap_area slab (vmalloc bookkeeping) 2; task: vma / maple tree slab 1 — comms stress-ng-pthre:26, stress-ng-vm:4, stress-ng-fork:1
- region 6 block 3424 (Unmovable): 29 pages; jbd2 journal structures 8; task: task_struct/mm/signal/files/cred slab (copy_process) 8; task: vma / maple tree slab 3; vmap_area slab (vmalloc bookkeeping) 3; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 2; task: page tables 1 — comms stress-ng-pthre:13, rm:8, stress-ng-fork:3
- region 6 block 3425 (Unmovable): 16 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 4; bdev page cache: ext4 directory blocks (__getblk_slow) 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; vfs other (files, mounts, names, pipes, epoll) 2; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; vmap_area slab (vmalloc bookkeeping) 1; dentry slab 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms stress-ng-pthre:6, mount:4, bash:4
- region 6 block 3482 (Unmovable): 20 pages; page_owner stackdepot (observer) 8; vmap_area slab (vmalloc bookkeeping) 3; task: vma / maple tree slab 3; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 2; dentry slab 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms stress-ng-pthre:5, stress-ng-vm:4, cat:4
- region 6 block 3483 (Unmovable): 14 pages; page_owner stackdepot (observer) 8; bdev page cache: ext4 directory blocks (__getblk_slow) 2; vmap_area slab (vmalloc bookkeeping) 1; task: vma / maple tree slab 1; dentry slab 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms kworker/u32:1:4, stat:4, stress-ng-pthre:2
- region 6 block 3488 (Unmovable): 38 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 12; block I/O (bio, request, mempool) 8; page_owner stackdepot (observer) 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; memcg slab obj_ext 3; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; bdev page cache: ext4 directory blocks (__getblk_slow) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:12, sync:10, bash:5
- region 6 block 3489 (Unmovable): 67 pages; task: SVE state 16; page_owner stackdepot (observer) 12; buffer_head slab 12; block I/O (bio, request, mempool) 8; vmalloc page tables (kernel PTEs for vmap areas, permanent) 5; other inode slab (debugfs, tracefs, shmem, sock, pipe) 4; task: task_struct/mm/signal/files/cred slab (copy_process) 4; vmap_area slab (vmalloc bookkeeping) 3; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:24, dd:12, ld:8
- region 6 block 3524 (Unmovable): 40 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 13; task: SVE state 8; bdev page cache: ext4 directory blocks (__getblk_slow) 5; workqueue / RCU / kthread 4; kmalloc other (unknown caller) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; task: vma / maple tree slab 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:25, mount:5, stress-ng-fork:5
- region 6 block 3525 (Unmovable): 57 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 17; task: SVE state 16; bdev page cache: ext4 directory blocks (__getblk_slow) 6; buffer_head slab 4; page_owner stackdepot (observer) 4; kmalloc other (unknown caller) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; task: vma / maple tree slab 2; vmap_area slab (vmalloc bookkeeping) 1; dentry slab 1 — comms stress-ng-pthre:42, mount:6, dd:4
- region 7 block 3598 (Reclaimable): 9 pages; proc inodes / proc 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; buffer_head slab 2 — comms stress-ng-pthre:4, bash:3, jbd2/vdb-8:1
- region 7 block 3599 (Reclaimable): 21 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 8; ext4 other (extent status, mballoc prealloc, jinode, xattr) 4; proc inodes / proc 4; buffer_head slab 3; dentry slab 1; jbd2 journal structures 1 — comms stat:8, bash:4, stress-ng-pthre:4
- region 7 block 3608 (Unmovable): 47 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 12; bdev page cache: ext4 directory blocks (__getblk_slow) 10; page_owner stackdepot (observer) 8; task: vma / maple tree slab 4; workqueue / RCU / kthread 4; buffer_head slab 4; vmap_area slab (vmalloc bookkeeping) 2; dentry slab 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms stress-ng-pthre:15, mount:10, stress-ng-fork:8
- region 7 block 3609 (Unmovable): 52 pages; bdev page cache: ext4 directory blocks (__getblk_slow) 15; task: task_struct/mm/signal/files/cred slab (copy_process) 10; page_owner stackdepot (observer) 8; vmalloc page tables (kernel PTEs for vmap areas, permanent) 5; buffer_head slab 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; task: vma / maple tree slab 3; dentry slab 2; vmap_area slab (vmalloc bookkeeping) 2 — comms stress-ng-pthre:17, mount:15, bash:4
- region 7 block 3730 (Reclaimable): 13 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 4; buffer_head slab 3; dentry slab 3; other inode slab (debugfs, tracefs, shmem, sock, pipe) 2; jbd2 journal structures 1 — comms bash:5, rm:4, jbd2/vdb-8:2
- region 7 block 3731 (Reclaimable): 3 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1; dentry slab 1 — comms bash:2, rm:1
- region 7 block 3821 (Reclaimable): 9 pages; xarray / radix tree nodes 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; buffer_head slab 1; block I/O (bio, request, mempool) 1; dentry slab 1 — comms stress-ng-pthre:4, bash:2, jbd2/vdb-8:1
- region 7 block 3828 (Reclaimable): 10 pages; proc inodes / proc 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; buffer_head slab 2; dentry slab 1 — comms systemd-journal:4, rm:2, jbd2/vdb-8:2
- region 7 block 3829 (Reclaimable): 10 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 8; dentry slab 1; buffer_head slab 1 — comms stat:8, stress-ng-pthre:1, bash:1
- region 7 block 3875 (Unmovable): 9 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; task: vma / maple tree slab 1 — comms bash:4, stress-ng-pthre:4, stress-ng-fork:1
- region 7 block 3900 (Reclaimable): 14 pages; xarray / radix tree nodes 4; dentry slab 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; jbd2 journal structures 2; buffer_head slab 1; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1 — comms stress-ng-pthre:5, cat:2, rm:2
- region 7 block 3901 (Reclaimable): 16 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 8; xarray / radix tree nodes 4; jbd2 journal structures 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2 — comms stat:8, bash:4, stress-ng-pthre:4
- region 7 block 3972 (Unmovable): 23 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; block I/O (bio, request, mempool) 8; vmap_area slab (vmalloc bookkeeping) 2; task: vma / maple tree slab 2; bdev page cache: ext4 directory blocks (__getblk_slow) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:12, kworker/u32:3:8, mount:2
- region 7 block 3973 (Unmovable): 23 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 16; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; bdev page cache: ext4 directory blocks (__getblk_slow) 2; vmap_area slab (vmalloc bookkeeping) 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1 — comms stress-ng-pthre:17, bash:3, mount:2
- region 7 block 3992 (Reclaimable): 6 pages; xarray / radix tree nodes 4; jbd2 journal structures 1; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1 — comms stress-ng-fork:4, kworker/u32:0:1, bash:1
- region 7 block 4082 (Unmovable): 18 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 9; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; bdev page cache: ext4 directory blocks (__getblk_slow) 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms stress-ng-pthre:9, sync:4, mount:3
- region 7 block 4084 (Unmovable): 12 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 4; block I/O (bio, request, mempool) 4; kmalloc other (unknown caller) 1; task: vma / maple tree slab 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1 — comms kthreadd:4, sync:4, stress-ng-pthre:1
- region 7 block 4085 (Unmovable): 27 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 6; task: vma / maple tree slab 5; page_owner stackdepot (observer) 4; vmap_area slab (vmalloc bookkeeping) 3; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1 — comms stress-ng-pthre:13, sync:6, cat:5
- region 7 block 4090 (Unmovable): 42 pages; block I/O (bio, request, mempool) 24; task: SVE state 8; task: task_struct/mm/signal/files/cred slab (copy_process) 4; buffer_head slab 4; vmap_area slab (vmalloc bookkeeping) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:9, cat:8, sync:8
- region 8 block 4101 (Unmovable): 6 pages; task: vma / maple tree slab 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms stress-ng-fork:2, bash:2, mount:1
- region 8 block 4118 (Unmovable): 43 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 12; task: SVE state 8; jbd2 journal structures 8; buffer_head slab 4; other inode slab (debugfs, tracefs, shmem, sock, pipe) 4; task: vma / maple tree slab 3; task: page tables 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1; kmalloc other (unknown caller) 1; dentry slab 1 — comms stress-ng-pthre:19, cat:8, stress-ng-fork:5
- region 8 block 4119 (Unmovable): 27 pages; block I/O (bio, request, mempool) 8; bdev page cache: ext4 directory blocks (__getblk_slow) 7; kmalloc other (unknown caller) 4; vmap_area slab (vmalloc bookkeeping) 3; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; dentry slab 1; task: vma / maple tree slab 1 — comms stress-ng-pthre:10, kworker/u32:3:8, mount:7
- region 8 block 4142 (Reclaimable): 35 pages; ext4 inode slab 16; ext4 other (extent status, mballoc prealloc, jinode, xattr) 7; proc inodes / proc 4; buffer_head slab 3; dentry slab 2; jbd2 journal structures 2; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1 — comms cat:16, bash:13, stress-ng-pthre:4
- region 8 block 4494 (Unmovable): 5 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; task: vma / maple tree slab 2; ext4 buddy cache (ext4_mb_init_group) 1 — comms bash:2, stress-ng-fork:2, ext4lazyinit:1
- region 8 block 4495 (Unmovable): 36 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 16; jbd2 journal structures 8; page_owner stackdepot (observer) 4; task: vma / maple tree slab 4; dentry slab 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1; bdev page cache: ext4 inode table (__getblk_slow) 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms stress-ng-pthre:17, rm:8, stress-ng-vm:4

| category | site (first 3 frames) | pages in new blocks | blocks |
|---|---|---|---|
| task: task_struct/mm/signal/files/cred slab (copy_process) | `copy_process <- kernel_clone <- __do_sys_clone3` | 203 | 23 |
| task: SVE state | `sve_alloc <- do_sve_acc <- el0_sve_acc` | 120 | 11 |
| bdev page cache: ext4 directory blocks (__getblk_slow) | `filemap_alloc_folio_noprof.part.0 <- __filemap_get_folio_mpol <- __getblk_slow` | 115 | 30 |
| page_owner stackdepot (observer) | `register_dummy_stack <- init_page_owner <- page_ext_init` | 92 | 16 |
| buffer_head slab | `alloc_slab_obj_exts <- __memcg_slab_post_alloc_hook <- alloc_buffer_head` | 76 | 12 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `copy_process <- kernel_clone <- __do_sys_clone` | 72 | 7 |
| ext4 inode slab | `ext4_alloc_inode <- alloc_inode <- iget_locked` | 72 | 5 |
| other inode slab (debugfs, tracefs, shmem, sock, pipe) | `sock_alloc_inode <- alloc_inode <- sock_alloc` | 56 | 6 |
| vmalloc page tables (kernel PTEs for vmap areas, permanent) | `__pte_alloc_kernel <- vmap_small_pages_range_noflush <- __vmap_pages_range_noflush` | 54 | 20 |
| vmap_area slab (vmalloc bookkeeping) | `alloc_vmap_area <- __get_vm_area_node <- copy_process` | 53 | 27 |
| task: vma / maple tree slab | `vm_area_dup <- dup_mmap <- copy_process` | 49 | 23 |
| block I/O (bio, request, mempool) | `bio_alloc_bioset <- ext4_bio_write_folio <- mpage_submit_folio` | 48 | 6 |
| dentry slab | `__d_alloc <- d_alloc <- lookup_one_qstr_excl` | 39 | 18 |
| bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) | `bio_alloc_bioset <- __bh_submit <- __block_write_full_folio` | 36 | 11 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `ext4_inode_attach_jinode <- ext4_file_open <- do_dentry_open` | 32 | 22 |
| jbd2 journal structures | `do_get_write_access <- jbd2_journal_get_write_access <- __ext4_journal_get_write_access` | 32 | 4 |
| buffer_head slab | `alloc_buffer_head <- create_empty_buffers <- ext4_block_write_begin` | 28 | 17 |
| proc inodes / proc | `alloc_inode <- path_from_stashed <- ns_get_path` | 28 | 6 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `ext4_free_blocks <- ext4_ext_remove_space <- ext4_ext_truncate` | 25 | 14 |
| xarray / radix tree nodes | `radix_tree_node_alloc.constprop.0 <- idr_get_free <- idr_alloc_u32` | 24 | 6 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `__es_insert_extent <- ext4_es_cache_extent <- ext4_ext_map_blocks` | 24 | 16 |
| buffer_head slab | `alloc_buffer_head <- jbd2_journal_write_metadata_buffer <- jbd2_journal_commit_transaction` | 24 | 15 |
| block I/O (bio, request, mempool) | `virtqueue_add_split <- virtqueue_add_sgs <- virtblk_add_req` | 24 | 2 |
| dentry slab | `__d_alloc <- d_alloc_anon <- path_from_stashed` | 22 | 16 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `__es_insert_extent <- ext4_es_insert_delayed_extent <- ext4_da_get_block_prep` | 20 | 14 |
| task: vma / maple tree slab | `__prefill_sheaf_pfmemalloc <- kmem_cache_prefill_sheaf <- mas_preallocate` | 18 | 9 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `alloc_pid <- copy_process <- kernel_clone` | 16 | 9 |
| other inode slab (debugfs, tracefs, shmem, sock, pipe) | `shmem_alloc_inode <- alloc_inode <- new_inode` | 16 | 4 |
| workqueue / RCU / kthread | `__alloc_empty_sheaf <- __kfree_rcu_sheaf <- kvfree_call_rcu` | 16 | 4 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `futex_hash_allocate <- futex_hash_allocate_default <- copy_process` | 16 | 2 |

