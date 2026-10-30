## Reference `s0-boot`: 54924 non-movable pages in 146 blocks, 2 regions

## `s1-churned`: 57283 non-movable pages in 201 blocks, 6 regions (Δ vs `s0-boot`: +2359 pages, +55 blocks)

Per region (pages / blocks; new blocks = non-movable here, clean in `s0-boot`):

| region | `s0-boot` pages / blocks | `s1-churned` pages / blocks | new blocks |
|---|---|---|---|
| 3 | 512 / 1 | 512 / 1 | 0 |
| 4 | 54412 / 145 | 53993 / 150 | 6 |
| 5 | 0 / 0 | 525 / 10 | 10 |
| 6 | 0 / 0 | 499 / 13 | 13 |
| 7 | 0 / 0 | 1588 / 22 | 22 |
| 8 | 0 / 0 | 166 / 5 | 5 |

56 new blocks in regions {4: 6, 5: 10, 6: 13, 7: 22, 8: 5}; 1 reference blocks now clean.

| site category | pages `s0-boot` | pages `s1-churned` | Δ vs `s0-boot` | pages in new blocks | new blocks touched | regions | top comms in new blocks (pages) |
|---|---|---|---|---|---|---|---|
| bdev page cache: ext4 inode table (__getblk_slow) | 720 | 1715 | +995 | 579 | 38 | 5 | cat:272, rm:168, sleep:38 |
| exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) | 233 | 783 | +550 | 522 | 10 | 4 | stress-ng-vm:512, sshd-session:4, cat:2 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | 1250 | 2008 | +758 | 329 | 27 | 5 | stress-ng-pthre:200, stress-ng-fork:81, collect2:40 |
| buffer_head slab | 1064 | 455 | -609 | 174 | 25 | 4 | bash:84, dd:52, jbd2/vda-8:36 |
| ext4 inode slab | 266 | 394 | +128 | 168 | 10 | 3 | rm:56, bash:40, cat:40 |
| vmap_area slab (vmalloc bookkeeping) | 61 | 469 | +408 | 137 | 37 | 5 | stress-ng-pthre:134, stress-ng-fork:2, gcc:1 |
| task: SVE state | 8 | 320 | +312 | 136 | 12 | 4 | stress-ng-pthre:136 |
| block I/O (bio, request, mempool) | 399 | 532 | +133 | 103 | 20 | 5 | kworker/u32:3:43, kworker/u32:4:24, cat:10 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | 32 | 218 | +186 | 103 | 32 | 4 | bash:60, rm:19, kworker/u32:3:12 |
| page_owner stackdepot (observer) | 37014 | 37239 | +225 | 96 | 17 | 5 | stress-ng-vm:12, bash:12, stress-ng-pthre:12 |
| task: vma / maple tree slab | 280 | 479 | +199 | 82 | 26 | 5 | stress-ng-pthre:44, stress-ng-fork:35, cat:2 |
| other inode slab (debugfs, tracefs, shmem, sock, pipe) | 531 | 635 | +104 | 81 | 11 | 3 | stat:56, bash:9, mkdir:8 |
| bdev page cache: ext4 directory blocks (__getblk_slow) | 171 | 167 | -4 | 68 | 31 | 5 | bash:30, cat:9, mkdir:9 |
| dentry slab | 928 | 573 | -355 | 64 | 21 | 4 | stress-ng-pthre:25, rm:24, bash:6 |
| jbd2 journal structures | 33 | 121 | +88 | 58 | 16 | 4 | bash:13, kworker/u32:0:11, rm:11 |
| xarray / radix tree nodes | 300 | 288 | -12 | 56 | 11 | 4 | stress-ng-pthre:12, jbd2/vda-8:12, cc1:8 |
| proc inodes / proc | 283 | 341 | +58 | 53 | 11 | 4 | stress-ng-pthre:49, pgrep:4 |
| vmalloc page tables (kernel PTEs for vmap areas, permanent) | 6 | 223 | +217 | 53 | 17 | 4 | stress-ng-pthre:53 |
| bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) | 283 | 223 | -60 | 42 | 14 | 4 | sync:42 |
| network (sk, skb, sockets, page_pool, netlink) | 438 | 454 | +16 | 24 | 3 | 2 | sshd-session:16, stat:8 |
| kmalloc other (unknown caller) | 658 | 710 | +52 | 16 | 6 | 4 | stress-ng-pthre:14, stress-ng-vm:2 |
| ext4 buddy cache (ext4_mb_init_group) | 236 | 40 | -196 | 14 | 11 | 4 | rm:14 |
| workqueue / RCU / kthread | 60 | 107 | +47 | 12 | 2 | 2 | kworker/1:1:8, stress-ng-pthre:4 |
| vfs other (files, mounts, names, pipes, epoll) | 169 | 198 | +29 | 8 | 6 | 3 | ld:3, gcc:3, find:2 |
| boot/static (hashes, btf, bpf pack, cma, its, mempool init, ring buffer, probes) | 6184 | 6195 | +11 | 7 | 7 | 5 | cat:5, rm:2 |
| task: page tables | 48 | 47 | -1 | 4 | 3 | 1 | sshd-session:2, gzip:1, bash:1 |
| nsfs / pidfs stashed inodes and dentries | 8 | 9 | +1 | 1 | 1 | 1 | stat:1 |
| kernfs/sysfs/cgroup (node, inode) | 2601 | 1625 | -976 | 0 | 0 | 0 |  |
| percpu chunks | 340 | 340 | +0 | 0 | 0 | 0 |  |
| memcg slab obj_ext | 81 | 136 | +55 | 0 | 0 | 0 |  |
| vmalloc other | 129 | 129 | +0 | 0 | 0 | 0 |  |
| other | 90 | 90 | +0 | 0 | 0 | 0 |  |
| tracing / ftrace / tracefs | 18 | 18 | +0 | 0 | 0 | 0 |  |
| bdev page cache: ext4 bitmaps / group desc / extents (__getblk_slow) | 2 | 2 | +0 | 0 | 0 | 0 |  |

New blocks whose only non-movable content is one category: other inode slab (debugfs, tracefs, shmem, sock, pipe): 1, exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs): 1

Greedy: categories whose removal cleans the most remaining new blocks (ZONE_NORMAL = regions ≥ 4):

| step | remove category | new blocks cleaned | new blocks left | ZONE_NORMAL regions still tainted by new blocks | left per region |
|---|---|---|---|---|---|
| 1 | other inode slab (debugfs, tracefs, shmem, sock, pipe) | 1 | 55 | 5 | 4:6,5:10,6:13,7:21,8:5 |
| 2 | exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) | 1 | 54 | 5 | 4:6,5:10,6:13,7:20,8:5 |

Blocks left need several categories at once: {block I/O (bio, request, mempool), buffer_head slab, dentry slab, ext4 inode slab, ext4 other (extent status, mballoc prealloc, jinode, xattr), jbd2 journal structures, proc inodes / proc, xarray / radix tree nodes} ×2; {bdev page cache: ext4 directory blocks (__getblk_slow), bdev page cache: ext4 inode table (__getblk_slow), task: vma / maple tree slab, vmap_area slab (vmalloc bookkeeping)} ×2; {buffer_head slab, dentry slab, ext4 inode slab, ext4 other (extent status, mballoc prealloc, jinode, xattr), jbd2 journal structures, proc inodes / proc, xarray / radix tree nodes} ×2; {buffer_head slab, dentry slab, ext4 inode slab, ext4 other (extent status, mballoc prealloc, jinode, xattr), jbd2 journal structures} ×1; {bdev page cache: ext4 directory blocks (__getblk_slow), bdev page cache: ext4 inode table (__getblk_slow), vmalloc page tables (kernel PTEs for vmap areas, permanent), vmap_area slab (vmalloc bookkeeping)} ×1; {bdev page cache: ext4 directory blocks (__getblk_slow), bdev page cache: ext4 inode table (__getblk_slow), bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk), task: SVE state, task: task_struct/mm/signal/files/cred slab (copy_process), task: vma / maple tree slab, vmap_area slab (vmalloc bookkeeping)} ×1

New blocks in ZONE_NORMAL (block: pages, categories):

- region 4 block 2323 (Reclaimable): 49 pages; xarray / radix tree nodes 12; buffer_head slab 9; proc inodes / proc 8; ext4 inode slab 8; dentry slab 4; jbd2 journal structures 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; block I/O (bio, request, mempool) 2 — comms stress-ng-pthre:11, bash:10, cat:10
- region 4 block 2424 (Reclaimable): 50 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 16; buffer_head slab 12; ext4 inode slab 8; dentry slab 6; proc inodes / proc 4; block I/O (bio, request, mempool) 2; jbd2 journal structures 2 — comms bash:22, rm:12, stress-ng-pthre:7
- region 4 block 2476 (Unmovable): 40 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 16; network (sk, skb, sockets, page_pool, netlink) 8; page_owner stackdepot (observer) 8; bdev page cache: ext4 inode table (__getblk_slow) 3; vmap_area slab (vmalloc bookkeeping) 2; ext4 buddy cache (ext4_mb_init_group) 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:10, sshd-session:9, collect2:8
- region 4 block 2477 (Unmovable): 18 pages; jbd2 journal structures 8; vmap_area slab (vmalloc bookkeeping) 3; bdev page cache: ext4 inode table (__getblk_slow) 3; bdev page cache: ext4 directory blocks (__getblk_slow) 2; task: vma / maple tree slab 1; boot/static (hashes, btf, bpf pack, cma, its, mempool init, ring buffer, probes) 1 — comms rm:9, stress-ng-pthre:3, cat:2
- region 4 block 2486 (Reclaimable): 29 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 7; dentry slab 6; buffer_head slab 6; proc inodes / proc 4; jbd2 journal structures 3; other inode slab (debugfs, tracefs, shmem, sock, pipe) 2; block I/O (bio, request, mempool) 1 — comms rm:8, stress-ng-pthre:7, bash:7
- region 4 block 2487 (Reclaimable): 26 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 8; ext4 other (extent status, mballoc prealloc, jinode, xattr) 6; xarray / radix tree nodes 4; proc inodes / proc 4; buffer_head slab 3; dentry slab 1 — comms kworker/u32:3:8, stat:8, stress-ng-pthre:4
- region 5 block 2600 (Unmovable): 120 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 42; bdev page cache: ext4 inode table (__getblk_slow) 29; task: SVE state 16; vmap_area slab (vmalloc bookkeeping) 12; vmalloc page tables (kernel PTEs for vmap areas, permanent) 8; other inode slab (debugfs, tracefs, shmem, sock, pipe) 4; buffer_head slab 4; bdev page cache: ext4 directory blocks (__getblk_slow) 2; ext4 buddy cache (ext4_mb_init_group) 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:57, stress-ng-fork:22, cat:9
- region 5 block 2601 (Unmovable): 56 pages; bdev page cache: ext4 inode table (__getblk_slow) 15; task: vma / maple tree slab 10; vmap_area slab (vmalloc bookkeeping) 9; task: task_struct/mm/signal/files/cred slab (copy_process) 9; page_owner stackdepot (observer) 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 2; block I/O (bio, request, mempool) 2; vfs other (files, mounts, names, pipes, epoll) 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; ext4 buddy cache (ext4_mb_init_group) 1 — comms stress-ng-pthre:23, cat:8, rm:7
- region 5 block 2664 (Reclaimable): 10 pages; buffer_head slab 4; xarray / radix tree nodes 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; dentry slab 1 — comms dd:4, jbd2/vda-8:3, bash:2
- region 5 block 2665 (Reclaimable): 38 pages; ext4 inode slab 24; xarray / radix tree nodes 4; buffer_head slab 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; block I/O (bio, request, mempool) 2; jbd2 journal structures 1; dentry slab 1 — comms bash:21, rm:10, as:4
- region 5 block 2822 (Reclaimable): 49 pages; ext4 inode slab 16; buffer_head slab 11; dentry slab 8; jbd2 journal structures 8; ext4 other (extent status, mballoc prealloc, jinode, xattr) 6 — comms bash:17, mkdir:9, rm:6
- region 5 block 2876 (Unmovable): 12 pages; bdev page cache: ext4 inode table (__getblk_slow) 6; vmap_area slab (vmalloc bookkeeping) 3; task: vma / maple tree slab 2; bdev page cache: ext4 directory blocks (__getblk_slow) 1 — comms stress-ng-pthre:5, cat:3, rm:2
- region 5 block 2931 (Reclaimable): 46 pages; ext4 inode slab 16; ext4 other (extent status, mballoc prealloc, jinode, xattr) 9; buffer_head slab 7; dentry slab 6; jbd2 journal structures 6; block I/O (bio, request, mempool) 1; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1 — comms rm:20, bash:18, stress-ng-pthre:3
- region 5 block 2962 (Unmovable): 135 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 45; bdev page cache: ext4 inode table (__getblk_slow) 30; buffer_head slab 16; block I/O (bio, request, mempool) 10; vmap_area slab (vmalloc bookkeeping) 8; task: SVE state 8; task: vma / maple tree slab 4; page_owner stackdepot (observer) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; ext4 buddy cache (ext4_mb_init_group) 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1; vfs other (files, mounts, names, pipes, epoll) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; boot/static (hashes, btf, bpf pack, cma, its, mempool init, ring buffer, probes) 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1 — comms stress-ng-pthre:33, cat:18, bash:17
- region 5 block 2963 (Unmovable): 40 pages; bdev page cache: ext4 inode table (__getblk_slow) 16; buffer_head slab 16; kmalloc other (unknown caller) 4; vmap_area slab (vmalloc bookkeeping) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 2 — comms cat:13, bash:9, dd:8
- region 5 block 2991 (Unmovable): 19 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 12; bdev page cache: ext4 inode table (__getblk_slow) 3; task: vma / maple tree slab 3; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:11, stress-ng-fork:5, cat:3
- region 6 block 3190 (Unmovable): 68 pages; bdev page cache: ext4 inode table (__getblk_slow) 17; task: SVE state 16; task: task_struct/mm/signal/files/cred slab (copy_process) 10; block I/O (bio, request, mempool) 8; vmap_area slab (vmalloc bookkeeping) 5; page_owner stackdepot (observer) 4; bdev page cache: ext4 directory blocks (__getblk_slow) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; task: vma / maple tree slab 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1; dentry slab 1 — comms stress-ng-pthre:32, cat:12, kworker/u32:3:8
- region 6 block 3191 (Unmovable): 34 pages; bdev page cache: ext4 inode table (__getblk_slow) 15; block I/O (bio, request, mempool) 8; vmap_area slab (vmalloc bookkeeping) 4; page_owner stackdepot (observer) 4; bdev page cache: ext4 directory blocks (__getblk_slow) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms cat:9, kworker/u32:4:8, xargs:5
- region 6 block 3214 (Unmovable): 84 pages; bdev page cache: ext4 inode table (__getblk_slow) 28; page_owner stackdepot (observer) 8; task: SVE state 8; vmalloc page tables (kernel PTEs for vmap areas, permanent) 6; bdev page cache: ext4 directory blocks (__getblk_slow) 6; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 6; task: task_struct/mm/signal/files/cred slab (copy_process) 5; buffer_head slab 4; task: vma / maple tree slab 4; vmap_area slab (vmalloc bookkeeping) 3; block I/O (bio, request, mempool) 3; vfs other (files, mounts, names, pipes, epoll) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:21, cat:11, rm:11
- region 6 block 3215 (Unmovable): 72 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 25; bdev page cache: ext4 inode table (__getblk_slow) 19; buffer_head slab 8; block I/O (bio, request, mempool) 8; page_owner stackdepot (observer) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; vmap_area slab (vmalloc bookkeeping) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 1 — comms stress-ng-pthre:26, cat:9, dd:8
- region 6 block 3240 (Unmovable): 17 pages; task: SVE state 8; task: task_struct/mm/signal/files/cred slab (copy_process) 4; bdev page cache: ext4 inode table (__getblk_slow) 3; task: vma / maple tree slab 1; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:13, rm:1, cat:1
- region 6 block 3384 (Unmovable): 21 pages; bdev page cache: ext4 inode table (__getblk_slow) 15; vmap_area slab (vmalloc bookkeeping) 3; bdev page cache: ext4 directory blocks (__getblk_slow) 1; kmalloc other (unknown caller) 1; boot/static (hashes, btf, bpf pack, cma, its, mempool init, ring buffer, probes) 1 — comms cat:10, stress-ng-pthre:3, bash:2
- region 6 block 3414 (Unmovable): 7 pages; bdev page cache: ext4 inode table (__getblk_slow) 5; vmap_area slab (vmalloc bookkeeping) 2 — comms cat:4, stress-ng-pthre:2, xargs:1
- region 6 block 3440 (Unmovable): 35 pages; bdev page cache: ext4 inode table (__getblk_slow) 15; task: SVE state 8; page_owner stackdepot (observer) 4; task: vma / maple tree slab 3; vmap_area slab (vmalloc bookkeeping) 3; bdev page cache: ext4 directory blocks (__getblk_slow) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:17, cat:5, sshd-session:3
- region 6 block 3441 (Unmovable): 27 pages; bdev page cache: ext4 inode table (__getblk_slow) 11; bdev page cache: ext4 directory blocks (__getblk_slow) 5; page_owner stackdepot (observer) 4; task: task_struct/mm/signal/files/cred slab (copy_process) 3; vmap_area slab (vmalloc bookkeeping) 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms bash:10, stress-ng-pthre:6, rm:6
- region 6 block 3540 (Unmovable): 43 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 12; bdev page cache: ext4 inode table (__getblk_slow) 10; proc inodes / proc 4; task: vma / maple tree slab 4; xarray / radix tree nodes 4; buffer_head slab 3; vmap_area slab (vmalloc bookkeeping) 2; jbd2 journal structures 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; ext4 buddy cache (ext4_mb_init_group) 1; dentry slab 1 — comms stress-ng-pthre:10, collect2:8, cat:6
- region 6 block 3541 (Reclaimable): 15 pages; proc inodes / proc 4; xarray / radix tree nodes 4; jbd2 journal structures 3; buffer_head slab 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; nsfs / pidfs stashed inodes and dentries 1 — comms stress-ng-pthre:8, bash:3, rm:1
- region 6 block 3564 (Unmovable): 19 pages; bdev page cache: ext4 inode table (__getblk_slow) 12; vmap_area slab (vmalloc bookkeeping) 4; bdev page cache: ext4 directory blocks (__getblk_slow) 2; task: vma / maple tree slab 1 — comms rm:5, cat:5, stress-ng-pthre:4
- region 6 block 3565 (Unmovable): 57 pages; bdev page cache: ext4 inode table (__getblk_slow) 23; task: task_struct/mm/signal/files/cred slab (copy_process) 10; workqueue / RCU / kthread 8; vmap_area slab (vmalloc bookkeeping) 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; task: vma / maple tree slab 3; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 1; ext4 buddy cache (ext4_mb_init_group) 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1 — comms stress-ng-pthre:13, cat:11, rm:10
- region 7 block 3734 (Reclaimable): 36 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 16; ext4 inode slab 8; xarray / radix tree nodes 8; buffer_head slab 2; dentry slab 1; jbd2 journal structures 1 — comms stat:24, jbd2/vda-8:6, stress-ng-pthre:5
- region 7 block 3735 (Reclaimable): 8 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 8 — comms stat:8
- region 7 block 3740 (Unmovable): 47 pages; bdev page cache: ext4 inode table (__getblk_slow) 17; task: SVE state 8; vmap_area slab (vmalloc bookkeeping) 6; bdev page cache: ext4 directory blocks (__getblk_slow) 4; task: task_struct/mm/signal/files/cred slab (copy_process) 3; dentry slab 2; task: vma / maple tree slab 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1; vfs other (files, mounts, names, pipes, epoll) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:17, cat:12, rm:5
- region 7 block 3741 (Unmovable): 39 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 12; bdev page cache: ext4 inode table (__getblk_slow) 11; block I/O (bio, request, mempool) 8; vmap_area slab (vmalloc bookkeeping) 4; kmalloc other (unknown caller) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2 — comms stress-ng-pthre:9, collect2:8, kworker/u32:3:8
- region 7 block 3744 (Unmovable): 512 pages; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 512 — comms stress-ng-vm:512
- region 7 block 3746 (Unmovable): 43 pages; bdev page cache: ext4 inode table (__getblk_slow) 19; task: task_struct/mm/signal/files/cred slab (copy_process) 8; block I/O (bio, request, mempool) 8; ext4 buddy cache (ext4_mb_init_group) 2; vmap_area slab (vmalloc bookkeeping) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 2; task: vma / maple tree slab 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1 — comms cat:11, rm:9, stress-ng-fork:9
- region 7 block 3780 (Unmovable): 82 pages; bdev page cache: ext4 inode table (__getblk_slow) 22; block I/O (bio, request, mempool) 10; task: task_struct/mm/signal/files/cred slab (copy_process) 8; task: SVE state 8; task: vma / maple tree slab 6; vmap_area slab (vmalloc bookkeeping) 4; workqueue / RCU / kthread 4; page_owner stackdepot (observer) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; ext4 buddy cache (ext4_mb_init_group) 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; bdev page cache: ext4 directory blocks (__getblk_slow) 2; dentry slab 1; task: page tables 1; kmalloc other (unknown caller) 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; vfs other (files, mounts, names, pipes, epoll) 1 — comms stress-ng-pthre:29, rm:12, cat:12
- region 7 block 3781 (Unmovable): 63 pages; bdev page cache: ext4 inode table (__getblk_slow) 24; task: task_struct/mm/signal/files/cred slab (copy_process) 13; task: vma / maple tree slab 6; buffer_head slab 4; other inode slab (debugfs, tracefs, shmem, sock, pipe) 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; bdev page cache: ext4 directory blocks (__getblk_slow) 3; vmap_area slab (vmalloc bookkeeping) 2; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms stress-ng-pthre:11, collect2:8, cat:8
- region 7 block 3782 (Unmovable): 74 pages; bdev page cache: ext4 inode table (__getblk_slow) 24; task: task_struct/mm/signal/files/cred slab (copy_process) 14; vmap_area slab (vmalloc bookkeeping) 10; page_owner stackdepot (observer) 8; vmalloc page tables (kernel PTEs for vmap areas, permanent) 5; ext4 other (extent status, mballoc prealloc, jinode, xattr) 5; task: page tables 2; task: vma / maple tree slab 2; block I/O (bio, request, mempool) 2; boot/static (hashes, btf, bpf pack, cma, its, mempool init, ring buffer, probes) 1; dentry slab 1 — comms stress-ng-pthre:25, cat:11, bash:10
- region 7 block 3783 (Unmovable): 81 pages; bdev page cache: ext4 inode table (__getblk_slow) 31; block I/O (bio, request, mempool) 10; task: task_struct/mm/signal/files/cred slab (copy_process) 8; jbd2 journal structures 8; task: vma / maple tree slab 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; page_owner stackdepot (observer) 4; vmap_area slab (vmalloc bookkeeping) 3; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; bdev page cache: ext4 directory blocks (__getblk_slow) 2; vfs other (files, mounts, names, pipes, epoll) 2; boot/static (hashes, btf, bpf pack, cma, its, mempool init, ring buffer, probes) 1; ext4 buddy cache (ext4_mb_init_group) 1 — comms stress-ng-pthre:18, cat:15, kworker/u32:3:8
- region 7 block 3790 (Reclaimable): 29 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 9; buffer_head slab 6; dentry slab 5; xarray / radix tree nodes 4; jbd2 journal structures 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2 — comms bash:9, stat:8, stress-ng-fork:4
- region 7 block 3791 (Reclaimable): 83 pages; ext4 inode slab 40; buffer_head slab 9; dentry slab 7; ext4 other (extent status, mballoc prealloc, jinode, xattr) 7; jbd2 journal structures 6; other inode slab (debugfs, tracefs, shmem, sock, pipe) 6; xarray / radix tree nodes 4; proc inodes / proc 4 — comms rm:30, bash:14, stat:9
- region 7 block 3796 (Reclaimable): 46 pages; ext4 inode slab 16; other inode slab (debugfs, tracefs, shmem, sock, pipe) 6; ext4 other (extent status, mballoc prealloc, jinode, xattr) 6; buffer_head slab 6; xarray / radix tree nodes 4; proc inodes / proc 4; dentry slab 3; jbd2 journal structures 1 — comms cat:16, bash:8, stress-ng-pthre:6
- region 7 block 3797 (Reclaimable): 50 pages; ext4 inode slab 16; buffer_head slab 11; proc inodes / proc 8; ext4 other (extent status, mballoc prealloc, jinode, xattr) 4; dentry slab 4; xarray / radix tree nodes 4; jbd2 journal structures 2; block I/O (bio, request, mempool) 1 — comms bash:18, jbd2/vda-8:9, stress-ng-pthre:9
- region 7 block 3816 (Unmovable): 56 pages; task: SVE state 16; bdev page cache: ext4 inode table (__getblk_slow) 12; buffer_head slab 8; vmalloc page tables (kernel PTEs for vmap areas, permanent) 6; page_owner stackdepot (observer) 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 4; vmap_area slab (vmalloc bookkeeping) 3; dentry slab 1; task: vma / maple tree slab 1; ext4 buddy cache (ext4_mb_init_group) 1 — comms stress-ng-pthre:29, dd:8, rm:7
- region 7 block 3817 (Unmovable): 77 pages; bdev page cache: ext4 inode table (__getblk_slow) 10; task: task_struct/mm/signal/files/cred slab (copy_process) 9; buffer_head slab 8; block I/O (bio, request, mempool) 8; task: SVE state 8; page_owner stackdepot (observer) 8; network (sk, skb, sockets, page_pool, netlink) 8; task: vma / maple tree slab 6; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; task: page tables 1 — comms stress-ng-pthre:24, sshd-session:15, dd:8
- region 7 block 3828 (Unmovable): 73 pages; bdev page cache: ext4 inode table (__getblk_slow) 38; task: task_struct/mm/signal/files/cred slab (copy_process) 8; vmap_area slab (vmalloc bookkeeping) 6; vmalloc page tables (kernel PTEs for vmap areas, permanent) 6; task: vma / maple tree slab 5; page_owner stackdepot (observer) 4; bdev page cache: ext4 directory blocks (__getblk_slow) 3; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:24, cat:20, rm:10
- region 7 block 3829 (Unmovable): 60 pages; bdev page cache: ext4 inode table (__getblk_slow) 21; page_owner stackdepot (observer) 8; network (sk, skb, sockets, page_pool, netlink) 8; task: task_struct/mm/signal/files/cred slab (copy_process) 8; vmap_area slab (vmalloc bookkeeping) 5; bdev page cache: ext4 directory blocks (__getblk_slow) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; task: vma / maple tree slab 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; ext4 buddy cache (ext4_mb_init_group) 1; boot/static (hashes, btf, bpf pack, cma, its, mempool init, ring buffer, probes) 1 — comms stress-ng-pthre:15, cat:13, stat:8
- region 7 block 3846 (Unmovable): 14 pages; bdev page cache: ext4 inode table (__getblk_slow) 9; vmap_area slab (vmalloc bookkeeping) 3; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1 — comms rm:5, stress-ng-pthre:4, sleep:2
- region 7 block 3847 (Unmovable): 53 pages; bdev page cache: ext4 inode table (__getblk_slow) 20; task: task_struct/mm/signal/files/cred slab (copy_process) 16; task: SVE state 8; bdev page cache: ext4 directory blocks (__getblk_slow) 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vmap_area slab (vmalloc bookkeeping) 2; task: vma / maple tree slab 1 — comms stress-ng-pthre:26, cat:10, rm:6
- region 7 block 3852 (Reclaimable): 5 pages; buffer_head slab 2; block I/O (bio, request, mempool) 1; dentry slab 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms bash:3, cat:1, rm:1
- region 7 block 3853 (Reclaimable): 57 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 17; ext4 inode slab 16; buffer_head slab 10; proc inodes / proc 8; dentry slab 3; jbd2 journal structures 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stat:17, bash:16, stress-ng-pthre:9
- region 8 block 4108 (Unmovable): 24 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; task: vma / maple tree slab 6; bdev page cache: ext4 inode table (__getblk_slow) 5; bdev page cache: ext4 directory blocks (__getblk_slow) 3; vmap_area slab (vmalloc bookkeeping) 2 — comms stress-ng-pthre:12, stress-ng-fork:4, cat:4
- region 8 block 4109 (Unmovable): 13 pages; bdev page cache: ext4 inode table (__getblk_slow) 7; vmap_area slab (vmalloc bookkeeping) 3; proc inodes / proc 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1 — comms stress-ng-pthre:4, rm:3, cat:3
- region 8 block 4124 (Unmovable): 55 pages; task: SVE state 24; task: task_struct/mm/signal/files/cred slab (copy_process) 12; bdev page cache: ext4 inode table (__getblk_slow) 8; kmalloc other (unknown caller) 4; vmap_area slab (vmalloc bookkeeping) 3; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; task: vma / maple tree slab 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1 — comms stress-ng-pthre:39, stress-ng-fork:5, cat:4
- region 8 block 4125 (Unmovable): 56 pages; bdev page cache: ext4 inode table (__getblk_slow) 14; page_owner stackdepot (observer) 12; task: task_struct/mm/signal/files/cred slab (copy_process) 8; block I/O (bio, request, mempool) 8; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 6; vmap_area slab (vmalloc bookkeeping) 3; task: vma / maple tree slab 2; bdev page cache: ext4 directory blocks (__getblk_slow) 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms stress-ng-pthre:12, kworker/u32:3:8, rm:7
- region 8 block 4330 (Unmovable): 18 pages; bdev page cache: ext4 inode table (__getblk_slow) 9; kmalloc other (unknown caller) 4; bdev page cache: ext4 directory blocks (__getblk_slow) 2; boot/static (hashes, btf, bpf pack, cma, its, mempool init, ring buffer, probes) 1; task: task_struct/mm/signal/files/cred slab (copy_process) 1; vmap_area slab (vmalloc bookkeeping) 1 — comms cat:5, stress-ng-pthre:5, rm:3

| category | site (first 3 frames) | pages in new blocks | blocks |
|---|---|---|---|
| bdev page cache: ext4 inode table (__getblk_slow) | `filemap_alloc_folio_noprof.part.0 <- __filemap_get_folio_mpol <- __getblk_slow` | 579 | 38 |
| exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) | `mm_get_huge_zero_folio <- do_huge_pmd_anonymous_page <- __handle_mm_fault` | 512 | 1 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `copy_process <- kernel_clone <- __do_sys_clone3` | 202 | 21 |
| task: SVE state | `sve_alloc <- do_sve_acc <- el0_sve_acc` | 136 | 12 |
| vmap_area slab (vmalloc bookkeeping) | `alloc_vmap_area <- __get_vm_area_node <- copy_process` | 129 | 37 |
| ext4 inode slab | `ext4_alloc_inode <- alloc_inode <- iget_locked` | 120 | 9 |
| page_owner stackdepot (observer) | `register_dummy_stack <- init_page_owner <- page_ext_init` | 96 | 17 |
| block I/O (bio, request, mempool) | `bio_alloc_bioset <- ext4_bio_write_folio <- mpage_submit_folio` | 74 | 10 |
| bdev page cache: ext4 directory blocks (__getblk_slow) | `filemap_alloc_folio_noprof.part.0 <- __filemap_get_folio_mpol <- __getblk_slow` | 68 | 31 |
| buffer_head slab | `alloc_slab_obj_exts <- __memcg_slab_post_alloc_hook <- alloc_buffer_head` | 68 | 8 |
| buffer_head slab | `alloc_buffer_head <- create_empty_buffers <- ext4_block_write_begin` | 67 | 16 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `copy_process <- kernel_clone <- __do_sys_clone` | 60 | 7 |
| other inode slab (debugfs, tracefs, shmem, sock, pipe) | `sock_alloc_inode <- alloc_inode <- sock_alloc` | 56 | 5 |
| vmalloc page tables (kernel PTEs for vmap areas, permanent) | `__pte_alloc_kernel <- vmap_small_pages_range_noflush <- __vmap_pages_range_noflush` | 53 | 17 |
| ext4 inode slab | `ext4_alloc_inode <- alloc_inode <- new_inode` | 48 | 4 |
| proc inodes / proc | `alloc_inode <- path_from_stashed <- ns_get_path` | 48 | 9 |
| bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) | `bio_alloc_bioset <- __bh_submit <- __block_write_full_folio` | 42 | 14 |
| buffer_head slab | `alloc_buffer_head <- jbd2_journal_write_metadata_buffer <- jbd2_journal_commit_transaction` | 36 | 14 |
| xarray / radix tree nodes | `xas_alloc <- xas_create <- xas_store` | 36 | 7 |
| task: vma / maple tree slab | `vm_area_dup <- dup_mmap <- copy_process` | 35 | 18 |
| dentry slab | `__d_alloc <- d_alloc_anon <- path_from_stashed` | 25 | 12 |
| dentry slab | `__d_alloc <- d_alloc <- lookup_one_qstr_excl` | 24 | 11 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `alloc_pid <- copy_process <- kernel_clone` | 22 | 7 |
| task: vma / maple tree slab | `__prefill_sheaf_pfmemalloc <- kmem_cache_prefill_sheaf <- mas_preallocate` | 22 | 8 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `ext4_inode_attach_jinode <- ext4_file_open <- do_dentry_open` | 21 | 14 |
| xarray / radix tree nodes | `radix_tree_node_alloc.constprop.0 <- idr_get_free <- idr_alloc_u32` | 20 | 5 |
| jbd2 journal structures | `jbd2_journal_add_journal_head <- jbd2_journal_get_create_access <- __ext4_journal_get_create_access` | 19 | 10 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `ext4_free_blocks <- ext4_ext_remove_space <- ext4_ext_truncate` | 19 | 10 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `__es_insert_extent <- ext4_es_insert_delayed_extent <- ext4_da_get_block_prep` | 17 | 8 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `ext4_mb_new_blocks <- ext4_ext_map_blocks <- ext4_map_create_blocks` | 17 | 3 |

## `s2-drop1`: 55308 non-movable pages in 201 blocks, 6 regions (Δ vs `s1-churned`: -1975 pages, +0 blocks)

Per region (pages / blocks; new blocks = non-movable here, clean in `s0-boot`):

| region | `s0-boot` pages / blocks | `s2-drop1` pages / blocks | new blocks |
|---|---|---|---|
| 3 | 512 / 1 | 512 / 1 | 0 |
| 4 | 54412 / 145 | 52692 / 150 | 6 |
| 5 | 0 / 0 | 406 / 10 | 10 |
| 6 | 0 / 0 | 304 / 13 | 13 |
| 7 | 0 / 0 | 1281 / 22 | 22 |
| 8 | 0 / 0 | 113 / 5 | 5 |

56 new blocks in regions {4: 6, 5: 10, 6: 13, 7: 22, 8: 5}; 1 reference blocks now clean.

| site category | pages `s0-boot` | pages `s2-drop1` | Δ vs `s1-churned` | pages in new blocks | new blocks touched | regions | top comms in new blocks (pages) |
|---|---|---|---|---|---|---|---|
| exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) | 233 | 781 | -2 | 522 | 9 | 4 | stress-ng-vm:512, sshd-session:3, cat:2 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | 1250 | 2006 | -2 | 325 | 27 | 5 | stress-ng-pthre:200, stress-ng-fork:73, collect2:40 |
| ext4 inode slab | 266 | 394 | +0 | 168 | 10 | 3 | rm:56, bash:40, cat:40 |
| buffer_head slab | 1064 | 406 | -49 | 146 | 25 | 4 | bash:64, dd:52, jbd2/vda-8:28 |
| vmap_area slab (vmalloc bookkeeping) | 61 | 470 | +1 | 138 | 37 | 5 | stress-ng-pthre:134, stress-ng-fork:2, gcc:1 |
| task: SVE state | 8 | 320 | +0 | 136 | 12 | 4 | stress-ng-pthre:136 |
| block I/O (bio, request, mempool) | 399 | 532 | +0 | 103 | 20 | 5 | kworker/u32:3:43, kworker/u32:4:24, cat:10 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | 32 | 218 | +0 | 103 | 32 | 4 | bash:60, rm:19, kworker/u32:3:12 |
| page_owner stackdepot (observer) | 37014 | 37239 | +0 | 96 | 17 | 5 | stress-ng-vm:12, bash:12, stress-ng-pthre:12 |
| task: vma / maple tree slab | 280 | 475 | -4 | 82 | 26 | 5 | stress-ng-pthre:44, stress-ng-fork:35, cat:2 |
| other inode slab (debugfs, tracefs, shmem, sock, pipe) | 531 | 635 | +0 | 81 | 11 | 3 | stat:56, bash:9, mkdir:8 |
| dentry slab | 928 | 572 | -1 | 64 | 21 | 3 | stress-ng-pthre:25, rm:24, bash:6 |
| jbd2 journal structures | 33 | 121 | +0 | 58 | 16 | 4 | bash:13, kworker/u32:0:11, rm:11 |
| proc inodes / proc | 283 | 345 | +4 | 57 | 11 | 4 | stress-ng-pthre:49, pgrep:4, ps:4 |
| xarray / radix tree nodes | 300 | 288 | +0 | 56 | 11 | 4 | stress-ng-pthre:12, jbd2/vda-8:12, cc1:8 |
| vmalloc page tables (kernel PTEs for vmap areas, permanent) | 6 | 223 | +0 | 53 | 17 | 4 | stress-ng-pthre:53 |
| bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) | 283 | 223 | +0 | 42 | 14 | 4 | sync:42 |
| network (sk, skb, sockets, page_pool, netlink) | 438 | 458 | +4 | 24 | 3 | 2 | sshd-session:16, stat:8 |
| kmalloc other (unknown caller) | 658 | 710 | +0 | 16 | 6 | 4 | stress-ng-pthre:14, stress-ng-vm:2 |
| workqueue / RCU / kthread | 60 | 107 | +0 | 12 | 2 | 2 | kworker/1:1:8, stress-ng-pthre:4 |
| vfs other (files, mounts, names, pipes, epoll) | 169 | 198 | +0 | 10 | 8 | 3 | ld:3, gcc:3, find:2 |
| task: page tables | 48 | 49 | +2 | 5 | 4 | 2 | cat:2, sshd-session:2, bash:1 |
| nsfs / pidfs stashed inodes and dentries | 8 | 9 | +0 | 1 | 1 | 1 | stat:1 |
| bdev page cache: ext4 directory blocks (__getblk_slow) | 171 | 7 | -160 | 1 | 1 | 1 | python3:1 |
| boot/static (hashes, btf, bpf pack, cma, its, mempool init, ring buffer, probes) | 6184 | 6180 | -15 | 0 | 0 | 0 |  |
| kernfs/sysfs/cgroup (node, inode) | 2601 | 1625 | +0 | 0 | 0 | 0 |  |
| percpu chunks | 340 | 340 | +0 | 0 | 0 | 0 |  |
| memcg slab obj_ext | 81 | 136 | +0 | 0 | 0 | 0 |  |
| vmalloc other | 129 | 129 | +0 | 0 | 0 | 0 |  |
| other | 90 | 90 | +0 | 0 | 0 | 0 |  |
| tracing / ftrace / tracefs | 18 | 18 | +0 | 0 | 0 | 0 |  |
| bdev page cache: ext4 inode table (__getblk_slow) | 720 | 2 | -1713 | 0 | 0 | 0 |  |
| bdev page cache: ext4 bitmaps / group desc / extents (__getblk_slow) | 2 | 2 | +0 | 0 | 0 | 0 |  |
| ext4 buddy cache (ext4_mb_init_group) | 236 | 0 | -40 | 0 | 0 | 0 |  |

New blocks whose only non-movable content is one category: other inode slab (debugfs, tracefs, shmem, sock, pipe): 1, exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs): 1

Greedy: categories whose removal cleans the most remaining new blocks (ZONE_NORMAL = regions ≥ 4):

| step | remove category | new blocks cleaned | new blocks left | ZONE_NORMAL regions still tainted by new blocks | left per region |
|---|---|---|---|---|---|
| 1 | other inode slab (debugfs, tracefs, shmem, sock, pipe) | 1 | 55 | 5 | 4:6,5:10,6:13,7:21,8:5 |
| 2 | exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) | 1 | 54 | 5 | 4:6,5:10,6:13,7:20,8:5 |

Blocks left need several categories at once: {bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk), block I/O (bio, request, mempool), buffer_head slab, ext4 other (extent status, mballoc prealloc, jinode, xattr), page_owner stackdepot (observer), task: SVE state, task: task_struct/mm/signal/files/cred slab (copy_process), task: vma / maple tree slab, vfs other (files, mounts, names, pipes, epoll), vmalloc page tables (kernel PTEs for vmap areas, permanent), vmap_area slab (vmalloc bookkeeping)} ×2; {task: task_struct/mm/signal/files/cred slab (copy_process), task: vma / maple tree slab, vmap_area slab (vmalloc bookkeeping)} ×2; {block I/O (bio, request, mempool), buffer_head slab, dentry slab, ext4 inode slab, ext4 other (extent status, mballoc prealloc, jinode, xattr), jbd2 journal structures, proc inodes / proc, xarray / radix tree nodes} ×2; {buffer_head slab, dentry slab, ext4 inode slab, ext4 other (extent status, mballoc prealloc, jinode, xattr), jbd2 journal structures, proc inodes / proc, xarray / radix tree nodes} ×2; {buffer_head slab, dentry slab, ext4 inode slab, ext4 other (extent status, mballoc prealloc, jinode, xattr), jbd2 journal structures} ×1; {dentry slab, vmalloc page tables (kernel PTEs for vmap areas, permanent), vmap_area slab (vmalloc bookkeeping)} ×1

New blocks in ZONE_NORMAL (block: pages, categories):

- region 4 block 2323 (Reclaimable): 47 pages; xarray / radix tree nodes 12; proc inodes / proc 8; ext4 inode slab 8; buffer_head slab 7; dentry slab 4; jbd2 journal structures 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; block I/O (bio, request, mempool) 2 — comms stress-ng-pthre:11, cat:10, bash:9
- region 4 block 2424 (Reclaimable): 47 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 16; buffer_head slab 9; ext4 inode slab 8; dentry slab 6; proc inodes / proc 4; block I/O (bio, request, mempool) 2; jbd2 journal structures 2 — comms bash:19, rm:12, stress-ng-pthre:7
- region 4 block 2476 (Unmovable): 35 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 16; network (sk, skb, sockets, page_pool, netlink) 8; page_owner stackdepot (observer) 8; vmap_area slab (vmalloc bookkeeping) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:10, sshd-session:8, collect2:8
- region 4 block 2477 (Unmovable): 13 pages; jbd2 journal structures 8; vmap_area slab (vmalloc bookkeeping) 4; task: vma / maple tree slab 1 — comms rm:8, stress-ng-pthre:3, ld:1
- region 4 block 2486 (Reclaimable): 28 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 7; dentry slab 6; buffer_head slab 5; proc inodes / proc 4; jbd2 journal structures 3; other inode slab (debugfs, tracefs, shmem, sock, pipe) 2; block I/O (bio, request, mempool) 1 — comms rm:8, stress-ng-pthre:7, bash:6
- region 4 block 2487 (Reclaimable): 25 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 8; ext4 other (extent status, mballoc prealloc, jinode, xattr) 6; xarray / radix tree nodes 4; proc inodes / proc 4; buffer_head slab 2; dentry slab 1 — comms kworker/u32:3:8, stat:8, stress-ng-pthre:4
- region 5 block 2600 (Unmovable): 86 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 38; task: SVE state 16; vmap_area slab (vmalloc bookkeeping) 12; vmalloc page tables (kernel PTEs for vmap areas, permanent) 8; other inode slab (debugfs, tracefs, shmem, sock, pipe) 4; buffer_head slab 4; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 2; dentry slab 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:57, stress-ng-fork:18, collect2:4
- region 5 block 2601 (Unmovable): 39 pages; task: vma / maple tree slab 10; vmap_area slab (vmalloc bookkeeping) 9; task: task_struct/mm/signal/files/cred slab (copy_process) 9; page_owner stackdepot (observer) 4; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; block I/O (bio, request, mempool) 2; vfs other (files, mounts, names, pipes, epoll) 1 — comms stress-ng-pthre:23, systemd-journal:5, stress-ng-fork:5
- region 5 block 2664 (Reclaimable): 10 pages; buffer_head slab 4; xarray / radix tree nodes 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; dentry slab 1 — comms dd:4, jbd2/vda-8:3, bash:2
- region 5 block 2665 (Reclaimable): 37 pages; ext4 inode slab 24; xarray / radix tree nodes 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; buffer_head slab 2; block I/O (bio, request, mempool) 2; jbd2 journal structures 1; dentry slab 1 — comms bash:20, rm:10, as:4
- region 5 block 2822 (Reclaimable): 44 pages; ext4 inode slab 16; dentry slab 8; jbd2 journal structures 8; buffer_head slab 6; ext4 other (extent status, mballoc prealloc, jinode, xattr) 6 — comms bash:14, mkdir:9, rm:6
- region 5 block 2876 (Unmovable): 7 pages; vmap_area slab (vmalloc bookkeeping) 3; task: vma / maple tree slab 2; vfs other (files, mounts, names, pipes, epoll) 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1 — comms stress-ng-pthre:5, cat:1, sshd-session:1
- region 5 block 2931 (Reclaimable): 44 pages; ext4 inode slab 16; ext4 other (extent status, mballoc prealloc, jinode, xattr) 9; dentry slab 6; jbd2 journal structures 6; buffer_head slab 5; block I/O (bio, request, mempool) 1; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1 — comms rm:20, bash:16, stress-ng-pthre:3
- region 5 block 2962 (Unmovable): 101 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 45; buffer_head slab 16; block I/O (bio, request, mempool) 10; vmap_area slab (vmalloc bookkeeping) 8; task: SVE state 8; task: vma / maple tree slab 4; page_owner stackdepot (observer) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vfs other (files, mounts, names, pipes, epoll) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:33, bash:17, stress-ng-fork:17
- region 5 block 2963 (Unmovable): 22 pages; buffer_head slab 16; kmalloc other (unknown caller) 4; vmap_area slab (vmalloc bookkeeping) 2 — comms bash:8, dd:8, stress-ng-pthre:6
- region 5 block 2991 (Unmovable): 16 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 12; task: vma / maple tree slab 3; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:11, stress-ng-fork:5
- region 6 block 3190 (Unmovable): 48 pages; task: SVE state 16; task: task_struct/mm/signal/files/cred slab (copy_process) 10; block I/O (bio, request, mempool) 8; vmap_area slab (vmalloc bookkeeping) 5; page_owner stackdepot (observer) 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; task: vma / maple tree slab 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms stress-ng-pthre:32, kworker/u32:3:8, bash:4
- region 6 block 3191 (Unmovable): 17 pages; block I/O (bio, request, mempool) 8; vmap_area slab (vmalloc bookkeeping) 4; page_owner stackdepot (observer) 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms kworker/u32:4:8, stress-ng-pthre:4, xargs:4
- region 6 block 3214 (Unmovable): 50 pages; page_owner stackdepot (observer) 8; task: SVE state 8; vmalloc page tables (kernel PTEs for vmap areas, permanent) 6; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 6; task: task_struct/mm/signal/files/cred slab (copy_process) 5; buffer_head slab 4; task: vma / maple tree slab 4; vmap_area slab (vmalloc bookkeeping) 3; block I/O (bio, request, mempool) 3; vfs other (files, mounts, names, pipes, epoll) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:21, sync:6, stress-ng-fork:5
- region 6 block 3215 (Unmovable): 52 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 25; buffer_head slab 8; block I/O (bio, request, mempool) 8; page_owner stackdepot (observer) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; vmap_area slab (vmalloc bookkeeping) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2 — comms stress-ng-pthre:26, dd:8, kworker/u32:1:8
- region 6 block 3240 (Unmovable): 14 pages; task: SVE state 8; task: task_struct/mm/signal/files/cred slab (copy_process) 4; task: vma / maple tree slab 1; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:13, stress-ng-fork:1
- region 6 block 3384 (Unmovable): 4 pages; vmap_area slab (vmalloc bookkeeping) 3; kmalloc other (unknown caller) 1 — comms stress-ng-pthre:3, stress-ng-vm:1
- region 6 block 3414 (Unmovable): 4 pages; vmap_area slab (vmalloc bookkeeping) 2; task: page tables 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1 — comms stress-ng-pthre:2, cat:1, python3:1
- region 6 block 3440 (Unmovable): 19 pages; task: SVE state 8; page_owner stackdepot (observer) 4; task: vma / maple tree slab 3; vmap_area slab (vmalloc bookkeeping) 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:17, bash:1, stress-ng-fork:1
- region 6 block 3441 (Unmovable): 11 pages; page_owner stackdepot (observer) 4; task: task_struct/mm/signal/files/cred slab (copy_process) 3; vmap_area slab (vmalloc bookkeeping) 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:6, bash:5
- region 6 block 3540 (Unmovable): 28 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; proc inodes / proc 4; task: vma / maple tree slab 4; xarray / radix tree nodes 4; buffer_head slab 3; vmap_area slab (vmalloc bookkeeping) 2; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; jbd2 journal structures 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:10, collect2:8, pgrep:4
- region 6 block 3541 (Reclaimable): 19 pages; proc inodes / proc 8; xarray / radix tree nodes 4; jbd2 journal structures 3; buffer_head slab 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; nsfs / pidfs stashed inodes and dentries 1 — comms stress-ng-pthre:8, ps:4, bash:3
- region 6 block 3564 (Unmovable): 5 pages; vmap_area slab (vmalloc bookkeeping) 4; task: vma / maple tree slab 1 — comms stress-ng-pthre:4, stress-ng-fork:1
- region 6 block 3565 (Unmovable): 33 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 10; workqueue / RCU / kthread 8; vmap_area slab (vmalloc bookkeeping) 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; task: vma / maple tree slab 3; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; task: page tables 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2 — comms stress-ng-pthre:13, kworker/1:1:8, stress-ng-fork:5
- region 7 block 3734 (Reclaimable): 36 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 16; ext4 inode slab 8; xarray / radix tree nodes 8; buffer_head slab 2; dentry slab 1; jbd2 journal structures 1 — comms stat:24, jbd2/vda-8:6, stress-ng-pthre:5
- region 7 block 3735 (Reclaimable): 8 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 8 — comms stat:8
- region 7 block 3740 (Unmovable): 25 pages; task: SVE state 8; vmap_area slab (vmalloc bookkeeping) 6; task: task_struct/mm/signal/files/cred slab (copy_process) 3; task: vma / maple tree slab 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1; vfs other (files, mounts, names, pipes, epoll) 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:17, stress-ng-fork:3, sync:2
- region 7 block 3741 (Unmovable): 28 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 12; block I/O (bio, request, mempool) 8; vmap_area slab (vmalloc bookkeeping) 4; kmalloc other (unknown caller) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2 — comms stress-ng-pthre:9, collect2:8, kworker/u32:3:8
- region 7 block 3744 (Unmovable): 512 pages; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 512 — comms stress-ng-vm:512
- region 7 block 3746 (Unmovable): 21 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; block I/O (bio, request, mempool) 8; vmap_area slab (vmalloc bookkeeping) 2; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; task: vma / maple tree slab 1; task: page tables 1 — comms stress-ng-fork:9, kworker/u32:3:8, stress-ng-pthre:2
- region 7 block 3780 (Unmovable): 58 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 12; block I/O (bio, request, mempool) 10; task: SVE state 8; task: vma / maple tree slab 6; vmap_area slab (vmalloc bookkeeping) 4; workqueue / RCU / kthread 4; page_owner stackdepot (observer) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; dentry slab 2; kmalloc other (unknown caller) 1; vfs other (files, mounts, names, pipes, epoll) 1 — comms stress-ng-pthre:29, kworker/u32:4:8, sshd-session:5
- region 7 block 3781 (Unmovable): 35 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 13; task: vma / maple tree slab 6; buffer_head slab 4; other inode slab (debugfs, tracefs, shmem, sock, pipe) 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; vmap_area slab (vmalloc bookkeeping) 2; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms stress-ng-pthre:11, collect2:8, stress-ng-fork:4
- region 7 block 3782 (Unmovable): 47 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 14; vmap_area slab (vmalloc bookkeeping) 10; page_owner stackdepot (observer) 8; vmalloc page tables (kernel PTEs for vmap areas, permanent) 5; ext4 other (extent status, mballoc prealloc, jinode, xattr) 5; task: vma / maple tree slab 2; block I/O (bio, request, mempool) 2; dentry slab 1 — comms stress-ng-pthre:25, bash:9, stress-ng-fork:6
- region 7 block 3783 (Unmovable): 47 pages; block I/O (bio, request, mempool) 10; task: task_struct/mm/signal/files/cred slab (copy_process) 8; jbd2 journal structures 8; task: vma / maple tree slab 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; page_owner stackdepot (observer) 4; vmap_area slab (vmalloc bookkeeping) 3; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; vfs other (files, mounts, names, pipes, epoll) 2; dentry slab 1 — comms stress-ng-pthre:18, kworker/u32:3:8, kworker/u32:0:8
- region 7 block 3790 (Reclaimable): 28 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 9; dentry slab 5; buffer_head slab 5; xarray / radix tree nodes 4; jbd2 journal structures 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2 — comms stat:8, bash:8, stress-ng-fork:4
- region 7 block 3791 (Reclaimable): 81 pages; ext4 inode slab 40; dentry slab 7; ext4 other (extent status, mballoc prealloc, jinode, xattr) 7; buffer_head slab 7; jbd2 journal structures 6; other inode slab (debugfs, tracefs, shmem, sock, pipe) 6; xarray / radix tree nodes 4; proc inodes / proc 4 — comms rm:30, bash:12, stat:9
- region 7 block 3796 (Reclaimable): 45 pages; ext4 inode slab 16; other inode slab (debugfs, tracefs, shmem, sock, pipe) 6; ext4 other (extent status, mballoc prealloc, jinode, xattr) 6; buffer_head slab 5; xarray / radix tree nodes 4; proc inodes / proc 4; dentry slab 3; jbd2 journal structures 1 — comms cat:16, bash:7, stress-ng-pthre:6
- region 7 block 3797 (Reclaimable): 47 pages; ext4 inode slab 16; buffer_head slab 8; proc inodes / proc 8; ext4 other (extent status, mballoc prealloc, jinode, xattr) 4; dentry slab 4; xarray / radix tree nodes 4; jbd2 journal structures 2; block I/O (bio, request, mempool) 1 — comms bash:16, stress-ng-pthre:9, jbd2/vda-8:8
- region 7 block 3816 (Unmovable): 43 pages; task: SVE state 16; buffer_head slab 8; vmalloc page tables (kernel PTEs for vmap areas, permanent) 6; page_owner stackdepot (observer) 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 4; vmap_area slab (vmalloc bookkeeping) 3; task: vma / maple tree slab 1; dentry slab 1 — comms stress-ng-pthre:29, dd:8, bash:3
- region 7 block 3817 (Unmovable): 63 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 9; buffer_head slab 8; block I/O (bio, request, mempool) 8; task: SVE state 8; page_owner stackdepot (observer) 8; network (sk, skb, sockets, page_pool, netlink) 8; task: vma / maple tree slab 6; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2 — comms stress-ng-pthre:24, sshd-session:12, dd:8
- region 7 block 3828 (Unmovable): 34 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; vmap_area slab (vmalloc bookkeeping) 6; vmalloc page tables (kernel PTEs for vmap areas, permanent) 6; task: vma / maple tree slab 5; page_owner stackdepot (observer) 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; vfs other (files, mounts, names, pipes, epoll) 1; task: page tables 1 — comms stress-ng-pthre:24, ld:4, sync:2
- region 7 block 3829 (Unmovable): 33 pages; page_owner stackdepot (observer) 8; network (sk, skb, sockets, page_pool, netlink) 8; task: task_struct/mm/signal/files/cred slab (copy_process) 8; vmap_area slab (vmalloc bookkeeping) 5; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; task: vma / maple tree slab 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:15, stat:8, mkdir:4
- region 7 block 3846 (Unmovable): 5 pages; vmap_area slab (vmalloc bookkeeping) 3; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1; dentry slab 1 — comms stress-ng-pthre:4, bash:1
- region 7 block 3847 (Unmovable): 29 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 16; task: SVE state 8; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vmap_area slab (vmalloc bookkeeping) 2; task: vma / maple tree slab 1 — comms stress-ng-pthre:26, sync:2, stress-ng-fork:1
- region 7 block 3852 (Reclaimable): 5 pages; buffer_head slab 2; block I/O (bio, request, mempool) 1; dentry slab 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms bash:3, cat:1, rm:1
- region 7 block 3853 (Reclaimable): 51 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 17; ext4 inode slab 16; proc inodes / proc 8; buffer_head slab 4; dentry slab 3; jbd2 journal structures 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stat:17, bash:13, stress-ng-pthre:9
- region 8 block 4108 (Unmovable): 16 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; task: vma / maple tree slab 6; vmap_area slab (vmalloc bookkeeping) 2 — comms stress-ng-pthre:12, stress-ng-fork:4
- region 8 block 4109 (Unmovable): 5 pages; vmap_area slab (vmalloc bookkeeping) 3; proc inodes / proc 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1 — comms stress-ng-pthre:4, cat:1
- region 8 block 4124 (Unmovable): 46 pages; task: SVE state 24; task: task_struct/mm/signal/files/cred slab (copy_process) 12; kmalloc other (unknown caller) 4; vmap_area slab (vmalloc bookkeeping) 3; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; task: vma / maple tree slab 1 — comms stress-ng-pthre:39, stress-ng-fork:5, sync:2
- region 8 block 4125 (Unmovable): 40 pages; page_owner stackdepot (observer) 12; task: task_struct/mm/signal/files/cred slab (copy_process) 8; block I/O (bio, request, mempool) 8; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 6; vmap_area slab (vmalloc bookkeeping) 3; task: vma / maple tree slab 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms stress-ng-pthre:12, kworker/u32:3:8, sync:6
- region 8 block 4330 (Unmovable): 6 pages; kmalloc other (unknown caller) 4; task: task_struct/mm/signal/files/cred slab (copy_process) 1; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:5, stress-ng-fork:1

| category | site (first 3 frames) | pages in new blocks | blocks |
|---|---|---|---|
| exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) | `mm_get_huge_zero_folio <- do_huge_pmd_anonymous_page <- __handle_mm_fault` | 512 | 1 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `copy_process <- kernel_clone <- __do_sys_clone3` | 202 | 21 |
| task: SVE state | `sve_alloc <- do_sve_acc <- el0_sve_acc` | 136 | 12 |
| vmap_area slab (vmalloc bookkeeping) | `alloc_vmap_area <- __get_vm_area_node <- copy_process` | 130 | 37 |
| ext4 inode slab | `ext4_alloc_inode <- alloc_inode <- iget_locked` | 120 | 9 |
| page_owner stackdepot (observer) | `register_dummy_stack <- init_page_owner <- page_ext_init` | 96 | 17 |
| block I/O (bio, request, mempool) | `bio_alloc_bioset <- ext4_bio_write_folio <- mpage_submit_folio` | 74 | 10 |
| buffer_head slab | `alloc_slab_obj_exts <- __memcg_slab_post_alloc_hook <- alloc_buffer_head` | 68 | 8 |
| other inode slab (debugfs, tracefs, shmem, sock, pipe) | `sock_alloc_inode <- alloc_inode <- sock_alloc` | 56 | 5 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `copy_process <- kernel_clone <- __do_sys_clone` | 56 | 7 |
| vmalloc page tables (kernel PTEs for vmap areas, permanent) | `__pte_alloc_kernel <- vmap_small_pages_range_noflush <- __vmap_pages_range_noflush` | 53 | 17 |
| ext4 inode slab | `ext4_alloc_inode <- alloc_inode <- new_inode` | 48 | 4 |
| buffer_head slab | `alloc_buffer_head <- create_empty_buffers <- ext4_block_write_begin` | 48 | 16 |
| proc inodes / proc | `alloc_inode <- path_from_stashed <- ns_get_path` | 48 | 9 |
| bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) | `bio_alloc_bioset <- __bh_submit <- __block_write_full_folio` | 42 | 14 |
| xarray / radix tree nodes | `xas_alloc <- xas_create <- xas_store` | 36 | 7 |
| task: vma / maple tree slab | `vm_area_dup <- dup_mmap <- copy_process` | 35 | 18 |
| buffer_head slab | `alloc_buffer_head <- jbd2_journal_write_metadata_buffer <- jbd2_journal_commit_transaction` | 28 | 14 |
| dentry slab | `__d_alloc <- d_alloc_anon <- path_from_stashed` | 25 | 12 |
| dentry slab | `__d_alloc <- d_alloc <- lookup_one_qstr_excl` | 24 | 11 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `alloc_pid <- copy_process <- kernel_clone` | 22 | 7 |
| task: vma / maple tree slab | `__prefill_sheaf_pfmemalloc <- kmem_cache_prefill_sheaf <- mas_preallocate` | 22 | 8 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `ext4_inode_attach_jinode <- ext4_file_open <- do_dentry_open` | 21 | 14 |
| xarray / radix tree nodes | `radix_tree_node_alloc.constprop.0 <- idr_get_free <- idr_alloc_u32` | 20 | 5 |
| jbd2 journal structures | `jbd2_journal_add_journal_head <- jbd2_journal_get_create_access <- __ext4_journal_get_create_access` | 19 | 10 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `ext4_free_blocks <- ext4_ext_remove_space <- ext4_ext_truncate` | 19 | 10 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `__es_insert_extent <- ext4_es_insert_delayed_extent <- ext4_da_get_block_prep` | 17 | 8 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `ext4_mb_new_blocks <- ext4_ext_map_blocks <- ext4_map_create_blocks` | 17 | 3 |
| jbd2 journal structures | `jbd2__journal_start <- __ext4_journal_start_sb <- ext4_do_writepages` | 16 | 10 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `dup_fd <- copy_process <- kernel_clone` | 16 | 3 |

## `s3-drop2`: 55161 non-movable pages in 200 blocks, 6 regions (Δ vs `s2-drop1`: -147 pages, -1 blocks)

Per region (pages / blocks; new blocks = non-movable here, clean in `s0-boot`):

| region | `s0-boot` pages / blocks | `s3-drop2` pages / blocks | new blocks |
|---|---|---|---|
| 3 | 512 / 1 | 512 / 1 | 0 |
| 4 | 54412 / 145 | 52973 / 150 | 6 |
| 5 | 0 / 0 | 421 / 10 | 10 |
| 6 | 0 / 0 | 326 / 13 | 13 |
| 7 | 0 / 0 | 811 / 21 | 21 |
| 8 | 0 / 0 | 118 / 5 | 5 |

55 new blocks in regions {4: 6, 5: 10, 6: 13, 7: 21, 8: 5}; 1 reference blocks now clean.

| site category | pages `s0-boot` | pages `s3-drop2` | Δ vs `s2-drop1` | pages in new blocks | new blocks touched | regions | top comms in new blocks (pages) |
|---|---|---|---|---|---|---|---|
| task: task_struct/mm/signal/files/cred slab (copy_process) | 1250 | 2002 | -4 | 317 | 27 | 5 | stress-ng-pthre:200, stress-ng-fork:69, collect2:40 |
| ext4 inode slab | 266 | 394 | +0 | 168 | 10 | 3 | rm:56, bash:40, cat:40 |
| buffer_head slab | 1064 | 406 | +0 | 146 | 25 | 4 | bash:64, dd:52, jbd2/vda-8:28 |
| bdev page cache: ext4 inode table (__getblk_slow) | 720 | 468 | +466 | 141 | 35 | 5 | python3:60, bash:41, sleep:32 |
| task: SVE state | 8 | 320 | +0 | 136 | 12 | 4 | stress-ng-pthre:136 |
| block I/O (bio, request, mempool) | 399 | 532 | +0 | 103 | 20 | 5 | kworker/u32:3:43, kworker/u32:4:24, cat:10 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | 32 | 218 | +0 | 103 | 32 | 4 | bash:60, rm:19, kworker/u32:3:12 |
| page_owner stackdepot (observer) | 37014 | 37239 | +0 | 96 | 17 | 5 | stress-ng-vm:12, bash:12, stress-ng-pthre:12 |
| task: vma / maple tree slab | 280 | 475 | +0 | 82 | 26 | 5 | stress-ng-pthre:44, stress-ng-fork:35, cat:2 |
| vmap_area slab (vmalloc bookkeeping) | 61 | 333 | -137 | 82 | 35 | 5 | stress-ng-pthre:78, stress-ng-fork:2, gcc:1 |
| other inode slab (debugfs, tracefs, shmem, sock, pipe) | 531 | 635 | +0 | 81 | 11 | 3 | stat:56, bash:9, mkdir:8 |
| dentry slab | 928 | 571 | -1 | 63 | 21 | 4 | stress-ng-pthre:25, rm:24, bash:8 |
| jbd2 journal structures | 33 | 121 | +0 | 58 | 16 | 4 | bash:13, kworker/u32:0:11, rm:11 |
| proc inodes / proc | 283 | 349 | +4 | 57 | 11 | 4 | stress-ng-pthre:49, pgrep:4, ps:4 |
| xarray / radix tree nodes | 300 | 288 | +0 | 56 | 11 | 4 | stress-ng-pthre:12, jbd2/vda-8:12, cc1:8 |
| vmalloc page tables (kernel PTEs for vmap areas, permanent) | 6 | 223 | +0 | 53 | 17 | 4 | stress-ng-pthre:53 |
| bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) | 283 | 223 | +0 | 42 | 14 | 4 | sync:42 |
| kmalloc other (unknown caller) | 658 | 710 | +0 | 16 | 6 | 4 | stress-ng-pthre:14, stress-ng-vm:2 |
| network (sk, skb, sockets, page_pool, netlink) | 438 | 458 | +0 | 16 | 2 | 1 | sshd-session:8, stat:8 |
| bdev page cache: ext4 directory blocks (__getblk_slow) | 171 | 44 | +37 | 15 | 13 | 5 | python3:7, bash:6, mkdir:1 |
| workqueue / RCU / kthread | 60 | 107 | +0 | 12 | 2 | 2 | kworker/1:1:8, stress-ng-pthre:4 |
| exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) | 233 | 268 | -513 | 8 | 6 | 4 | stress-ng-pthre:2, gzip:2, bash:1 |
| vfs other (files, mounts, names, pipes, epoll) | 169 | 199 | +1 | 8 | 6 | 3 | ld:3, gcc:3, find:2 |
| task: page tables | 48 | 47 | -2 | 4 | 4 | 3 | sshd-session:2, bash:1, cat:1 |
| nsfs / pidfs stashed inodes and dentries | 8 | 9 | +0 | 1 | 1 | 1 | stat:1 |
| boot/static (hashes, btf, bpf pack, cma, its, mempool init, ring buffer, probes) | 6184 | 6182 | +2 | 0 | 0 | 0 |  |
| kernfs/sysfs/cgroup (node, inode) | 2601 | 1625 | +0 | 0 | 0 | 0 |  |
| percpu chunks | 340 | 340 | +0 | 0 | 0 | 0 |  |
| memcg slab obj_ext | 81 | 136 | +0 | 0 | 0 | 0 |  |
| vmalloc other | 129 | 129 | +0 | 0 | 0 | 0 |  |
| other | 90 | 90 | +0 | 0 | 0 | 0 |  |
| tracing / ftrace / tracefs | 18 | 18 | +0 | 0 | 0 | 0 |  |
| bdev page cache: ext4 bitmaps / group desc / extents (__getblk_slow) | 2 | 2 | +0 | 0 | 0 | 0 |  |
| ext4 buddy cache (ext4_mb_init_group) | 236 | 0 | +0 | 0 | 0 | 0 |  |

New blocks whose only non-movable content is one category: other inode slab (debugfs, tracefs, shmem, sock, pipe): 1

Greedy: categories whose removal cleans the most remaining new blocks (ZONE_NORMAL = regions ≥ 4):

| step | remove category | new blocks cleaned | new blocks left | ZONE_NORMAL regions still tainted by new blocks | left per region |
|---|---|---|---|---|---|
| 1 | other inode slab (debugfs, tracefs, shmem, sock, pipe) | 1 | 54 | 5 | 4:6,5:10,6:13,7:20,8:5 |

Blocks left need several categories at once: {bdev page cache: ext4 inode table (__getblk_slow), bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk), block I/O (bio, request, mempool), buffer_head slab, ext4 other (extent status, mballoc prealloc, jinode, xattr), page_owner stackdepot (observer), task: SVE state, task: task_struct/mm/signal/files/cred slab (copy_process), task: vma / maple tree slab, vfs other (files, mounts, names, pipes, epoll), vmalloc page tables (kernel PTEs for vmap areas, permanent), vmap_area slab (vmalloc bookkeeping)} ×2; {block I/O (bio, request, mempool), buffer_head slab, dentry slab, ext4 inode slab, ext4 other (extent status, mballoc prealloc, jinode, xattr), jbd2 journal structures, proc inodes / proc, xarray / radix tree nodes} ×2; {bdev page cache: ext4 inode table (__getblk_slow), task: vma / maple tree slab, vmap_area slab (vmalloc bookkeeping)} ×2; {buffer_head slab, dentry slab, ext4 inode slab, ext4 other (extent status, mballoc prealloc, jinode, xattr), jbd2 journal structures, proc inodes / proc, xarray / radix tree nodes} ×2; {buffer_head slab, dentry slab, ext4 inode slab, ext4 other (extent status, mballoc prealloc, jinode, xattr), jbd2 journal structures} ×1; {bdev page cache: ext4 inode table (__getblk_slow), dentry slab, vmalloc page tables (kernel PTEs for vmap areas, permanent), vmap_area slab (vmalloc bookkeeping)} ×1

New blocks in ZONE_NORMAL (block: pages, categories):

- region 4 block 2323 (Reclaimable): 47 pages; xarray / radix tree nodes 12; proc inodes / proc 8; ext4 inode slab 8; buffer_head slab 7; dentry slab 4; jbd2 journal structures 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; block I/O (bio, request, mempool) 2 — comms stress-ng-pthre:11, cat:10, bash:9
- region 4 block 2424 (Reclaimable): 47 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 16; buffer_head slab 9; ext4 inode slab 8; dentry slab 6; proc inodes / proc 4; block I/O (bio, request, mempool) 2; jbd2 journal structures 2 — comms bash:19, rm:12, stress-ng-pthre:7
- region 4 block 2476 (Unmovable): 28 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 16; page_owner stackdepot (observer) 8; vmap_area slab (vmalloc bookkeeping) 2; bdev page cache: ext4 inode table (__getblk_slow) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:10, collect2:8, stat:4
- region 4 block 2477 (Unmovable): 13 pages; jbd2 journal structures 8; bdev page cache: ext4 inode table (__getblk_slow) 2; task: vma / maple tree slab 1; vmap_area slab (vmalloc bookkeeping) 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1 — comms rm:8, bash:2, python3:2
- region 4 block 2486 (Reclaimable): 28 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 7; dentry slab 6; buffer_head slab 5; proc inodes / proc 4; jbd2 journal structures 3; other inode slab (debugfs, tracefs, shmem, sock, pipe) 2; block I/O (bio, request, mempool) 1 — comms rm:8, stress-ng-pthre:7, bash:6
- region 4 block 2487 (Reclaimable): 25 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 8; ext4 other (extent status, mballoc prealloc, jinode, xattr) 6; xarray / radix tree nodes 4; proc inodes / proc 4; buffer_head slab 2; dentry slab 1 — comms kworker/u32:3:8, stat:8, stress-ng-pthre:4
- region 5 block 2600 (Unmovable): 95 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 38; task: SVE state 16; bdev page cache: ext4 inode table (__getblk_slow) 13; vmalloc page tables (kernel PTEs for vmap areas, permanent) 8; vmap_area slab (vmalloc bookkeeping) 8; other inode slab (debugfs, tracefs, shmem, sock, pipe) 4; buffer_head slab 4; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; dentry slab 1 — comms stress-ng-pthre:53, stress-ng-fork:18, python3:9
- region 5 block 2601 (Unmovable): 47 pages; bdev page cache: ext4 inode table (__getblk_slow) 11; task: vma / maple tree slab 10; task: task_struct/mm/signal/files/cred slab (copy_process) 9; vmap_area slab (vmalloc bookkeeping) 6; page_owner stackdepot (observer) 4; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; block I/O (bio, request, mempool) 2; vfs other (files, mounts, names, pipes, epoll) 1 — comms stress-ng-pthre:20, python3:6, systemd-journal:5
- region 5 block 2664 (Reclaimable): 10 pages; buffer_head slab 4; xarray / radix tree nodes 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; dentry slab 1 — comms dd:4, jbd2/vda-8:3, bash:2
- region 5 block 2665 (Reclaimable): 37 pages; ext4 inode slab 24; xarray / radix tree nodes 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; buffer_head slab 2; block I/O (bio, request, mempool) 2; jbd2 journal structures 1; dentry slab 1 — comms bash:20, rm:10, as:4
- region 5 block 2822 (Reclaimable): 44 pages; ext4 inode slab 16; dentry slab 8; jbd2 journal structures 8; buffer_head slab 6; ext4 other (extent status, mballoc prealloc, jinode, xattr) 6 — comms bash:14, mkdir:9, rm:6
- region 5 block 2876 (Unmovable): 4 pages; task: vma / maple tree slab 2; vmap_area slab (vmalloc bookkeeping) 1; bdev page cache: ext4 inode table (__getblk_slow) 1 — comms stress-ng-pthre:3, mkdir:1
- region 5 block 2931 (Reclaimable): 44 pages; ext4 inode slab 16; ext4 other (extent status, mballoc prealloc, jinode, xattr) 9; dentry slab 6; jbd2 journal structures 6; buffer_head slab 5; block I/O (bio, request, mempool) 1; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1 — comms rm:20, bash:16, stress-ng-pthre:3
- region 5 block 2962 (Unmovable): 104 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 45; buffer_head slab 16; block I/O (bio, request, mempool) 10; task: SVE state 8; bdev page cache: ext4 inode table (__getblk_slow) 7; vmap_area slab (vmalloc bookkeeping) 4; task: vma / maple tree slab 4; page_owner stackdepot (observer) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vfs other (files, mounts, names, pipes, epoll) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:29, bash:20, stress-ng-fork:17
- region 5 block 2963 (Unmovable): 23 pages; buffer_head slab 16; kmalloc other (unknown caller) 4; task: page tables 1; bdev page cache: ext4 inode table (__getblk_slow) 1; vmap_area slab (vmalloc bookkeeping) 1 — comms bash:10, dd:8, stress-ng-pthre:5
- region 5 block 2991 (Unmovable): 13 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; task: vma / maple tree slab 3; bdev page cache: ext4 inode table (__getblk_slow) 2 — comms stress-ng-pthre:10, stress-ng-fork:1, python3:1
- region 6 block 3190 (Unmovable): 48 pages; task: SVE state 16; task: task_struct/mm/signal/files/cred slab (copy_process) 10; block I/O (bio, request, mempool) 8; page_owner stackdepot (observer) 4; bdev page cache: ext4 inode table (__getblk_slow) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; task: vma / maple tree slab 2; vmap_area slab (vmalloc bookkeeping) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms stress-ng-pthre:29, kworker/u32:3:8, bash:6
- region 6 block 3191 (Unmovable): 17 pages; block I/O (bio, request, mempool) 8; page_owner stackdepot (observer) 4; bdev page cache: ext4 inode table (__getblk_slow) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1; vmap_area slab (vmalloc bookkeeping) 1 — comms kworker/u32:4:8, xargs:4, bash:2
- region 6 block 3214 (Unmovable): 53 pages; page_owner stackdepot (observer) 8; task: SVE state 8; vmalloc page tables (kernel PTEs for vmap areas, permanent) 6; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 6; task: task_struct/mm/signal/files/cred slab (copy_process) 5; bdev page cache: ext4 inode table (__getblk_slow) 4; buffer_head slab 4; task: vma / maple tree slab 4; block I/O (bio, request, mempool) 3; vmap_area slab (vmalloc bookkeeping) 2; vfs other (files, mounts, names, pipes, epoll) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:20, sync:6, stress-ng-fork:5
- region 6 block 3215 (Unmovable): 54 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 25; buffer_head slab 8; block I/O (bio, request, mempool) 8; page_owner stackdepot (observer) 4; bdev page cache: ext4 inode table (__getblk_slow) 3; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:25, dd:8, kworker/u32:1:8
- region 6 block 3240 (Unmovable): 14 pages; task: SVE state 8; task: task_struct/mm/signal/files/cred slab (copy_process) 4; task: vma / maple tree slab 1; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:13, stress-ng-fork:1
- region 6 block 3384 (Unmovable): 5 pages; vmap_area slab (vmalloc bookkeeping) 3; kmalloc other (unknown caller) 1; bdev page cache: ext4 inode table (__getblk_slow) 1 — comms stress-ng-pthre:3, stress-ng-vm:1, bash:1
- region 6 block 3414 (Unmovable): 3 pages; vmap_area slab (vmalloc bookkeeping) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 1 — comms stress-ng-pthre:2, python3:1
- region 6 block 3440 (Unmovable): 23 pages; task: SVE state 8; bdev page cache: ext4 inode table (__getblk_slow) 4; page_owner stackdepot (observer) 4; task: vma / maple tree slab 3; vmap_area slab (vmalloc bookkeeping) 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:17, python3:2, sleep:2
- region 6 block 3441 (Unmovable): 16 pages; bdev page cache: ext4 inode table (__getblk_slow) 6; page_owner stackdepot (observer) 4; task: task_struct/mm/signal/files/cred slab (copy_process) 3; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; vmap_area slab (vmalloc bookkeeping) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms bash:9, stress-ng-pthre:4, gzip:1
- region 6 block 3540 (Unmovable): 31 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; proc inodes / proc 4; task: vma / maple tree slab 4; xarray / radix tree nodes 4; buffer_head slab 3; bdev page cache: ext4 inode table (__getblk_slow) 3; task: page tables 1; vmap_area slab (vmalloc bookkeeping) 1; jbd2 journal structures 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1 — comms stress-ng-pthre:9, collect2:8, pgrep:4
- region 6 block 3541 (Reclaimable): 19 pages; proc inodes / proc 8; xarray / radix tree nodes 4; jbd2 journal structures 3; buffer_head slab 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; nsfs / pidfs stashed inodes and dentries 1 — comms stress-ng-pthre:8, ps:4, bash:3
- region 6 block 3564 (Unmovable): 7 pages; bdev page cache: ext4 inode table (__getblk_slow) 5; task: vma / maple tree slab 1; vmap_area slab (vmalloc bookkeeping) 1 — comms sleep:3, bash:2, stress-ng-fork:1
- region 6 block 3565 (Unmovable): 36 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 10; workqueue / RCU / kthread 8; bdev page cache: ext4 inode table (__getblk_slow) 6; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; task: vma / maple tree slab 3; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vmap_area slab (vmalloc bookkeeping) 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1 — comms stress-ng-pthre:11, kworker/1:1:8, bash:6
- region 7 block 3734 (Reclaimable): 36 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 16; ext4 inode slab 8; xarray / radix tree nodes 8; buffer_head slab 2; dentry slab 1; jbd2 journal structures 1 — comms stat:24, jbd2/vda-8:6, stress-ng-pthre:5
- region 7 block 3735 (Reclaimable): 8 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 8 — comms stat:8
- region 7 block 3740 (Unmovable): 28 pages; task: SVE state 8; bdev page cache: ext4 inode table (__getblk_slow) 4; vmap_area slab (vmalloc bookkeeping) 4; task: task_struct/mm/signal/files/cred slab (copy_process) 3; task: vma / maple tree slab 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1; vfs other (files, mounts, names, pipes, epoll) 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1; task: page tables 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:15, sleep:3, stress-ng-fork:3
- region 7 block 3741 (Unmovable): 28 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 12; block I/O (bio, request, mempool) 8; vmap_area slab (vmalloc bookkeeping) 3; kmalloc other (unknown caller) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; bdev page cache: ext4 inode table (__getblk_slow) 1 — comms stress-ng-pthre:8, collect2:8, kworker/u32:3:8
- region 7 block 3746 (Unmovable): 22 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; block I/O (bio, request, mempool) 8; bdev page cache: ext4 inode table (__getblk_slow) 3; task: vma / maple tree slab 1; dentry slab 1; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-fork:9, kworker/u32:3:8, python3:2
- region 7 block 3780 (Unmovable): 58 pages; block I/O (bio, request, mempool) 10; task: task_struct/mm/signal/files/cred slab (copy_process) 8; task: SVE state 8; task: vma / maple tree slab 6; bdev page cache: ext4 inode table (__getblk_slow) 5; workqueue / RCU / kthread 4; page_owner stackdepot (observer) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; vmap_area slab (vmalloc bookkeeping) 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; bdev page cache: ext4 directory blocks (__getblk_slow) 2; kmalloc other (unknown caller) 1; vfs other (files, mounts, names, pipes, epoll) 1 — comms stress-ng-pthre:28, kworker/u32:4:8, stress-ng-vm:4
- region 7 block 3781 (Unmovable): 38 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 13; task: vma / maple tree slab 6; buffer_head slab 4; other inode slab (debugfs, tracefs, shmem, sock, pipe) 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; bdev page cache: ext4 inode table (__getblk_slow) 3; vmap_area slab (vmalloc bookkeeping) 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms stress-ng-pthre:10, collect2:8, stress-ng-fork:4
- region 7 block 3782 (Unmovable): 58 pages; bdev page cache: ext4 inode table (__getblk_slow) 15; task: task_struct/mm/signal/files/cred slab (copy_process) 14; page_owner stackdepot (observer) 8; vmap_area slab (vmalloc bookkeeping) 5; vmalloc page tables (kernel PTEs for vmap areas, permanent) 5; ext4 other (extent status, mballoc prealloc, jinode, xattr) 5; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 2; task: vma / maple tree slab 2; block I/O (bio, request, mempool) 2 — comms stress-ng-pthre:20, bash:14, python3:9
- region 7 block 3783 (Unmovable): 50 pages; block I/O (bio, request, mempool) 10; task: task_struct/mm/signal/files/cred slab (copy_process) 8; jbd2 journal structures 8; task: vma / maple tree slab 4; bdev page cache: ext4 inode table (__getblk_slow) 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; page_owner stackdepot (observer) 4; vmap_area slab (vmalloc bookkeeping) 3; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; vfs other (files, mounts, names, pipes, epoll) 2 — comms stress-ng-pthre:18, kworker/u32:3:8, kworker/u32:0:8
- region 7 block 3790 (Reclaimable): 28 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 9; dentry slab 5; buffer_head slab 5; xarray / radix tree nodes 4; jbd2 journal structures 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2 — comms stat:8, bash:8, stress-ng-fork:4
- region 7 block 3791 (Reclaimable): 81 pages; ext4 inode slab 40; dentry slab 7; ext4 other (extent status, mballoc prealloc, jinode, xattr) 7; buffer_head slab 7; jbd2 journal structures 6; other inode slab (debugfs, tracefs, shmem, sock, pipe) 6; xarray / radix tree nodes 4; proc inodes / proc 4 — comms rm:30, bash:12, stat:9
- region 7 block 3796 (Reclaimable): 45 pages; ext4 inode slab 16; other inode slab (debugfs, tracefs, shmem, sock, pipe) 6; ext4 other (extent status, mballoc prealloc, jinode, xattr) 6; buffer_head slab 5; xarray / radix tree nodes 4; proc inodes / proc 4; dentry slab 3; jbd2 journal structures 1 — comms cat:16, bash:7, stress-ng-pthre:6
- region 7 block 3797 (Reclaimable): 47 pages; ext4 inode slab 16; buffer_head slab 8; proc inodes / proc 8; ext4 other (extent status, mballoc prealloc, jinode, xattr) 4; dentry slab 4; xarray / radix tree nodes 4; jbd2 journal structures 2; block I/O (bio, request, mempool) 1 — comms bash:16, stress-ng-pthre:9, jbd2/vda-8:8
- region 7 block 3816 (Unmovable): 47 pages; task: SVE state 16; buffer_head slab 8; bdev page cache: ext4 inode table (__getblk_slow) 6; vmalloc page tables (kernel PTEs for vmap areas, permanent) 6; page_owner stackdepot (observer) 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 4; vmap_area slab (vmalloc bookkeeping) 1; task: vma / maple tree slab 1; dentry slab 1 — comms stress-ng-pthre:27, dd:8, bash:4
- region 7 block 3817 (Unmovable): 65 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 9; buffer_head slab 8; block I/O (bio, request, mempool) 8; task: SVE state 8; page_owner stackdepot (observer) 8; network (sk, skb, sockets, page_pool, netlink) 8; task: vma / maple tree slab 6; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; bdev page cache: ext4 inode table (__getblk_slow) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2 — comms stress-ng-pthre:24, sshd-session:12, dd:8
- region 7 block 3828 (Unmovable): 40 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; bdev page cache: ext4 inode table (__getblk_slow) 7; vmalloc page tables (kernel PTEs for vmap areas, permanent) 6; vmap_area slab (vmalloc bookkeeping) 5; task: vma / maple tree slab 5; page_owner stackdepot (observer) 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; task: page tables 1; dentry slab 1 — comms stress-ng-pthre:23, ld:4, python3:3
- region 7 block 3829 (Unmovable): 36 pages; page_owner stackdepot (observer) 8; network (sk, skb, sockets, page_pool, netlink) 8; task: task_struct/mm/signal/files/cred slab (copy_process) 8; vmap_area slab (vmalloc bookkeeping) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; bdev page cache: ext4 inode table (__getblk_slow) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 2; task: vma / maple tree slab 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:14, stat:8, mkdir:4
- region 7 block 3846 (Unmovable): 7 pages; bdev page cache: ext4 inode table (__getblk_slow) 3; vmap_area slab (vmalloc bookkeeping) 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1; dentry slab 1 — comms stress-ng-pthre:3, python3:2, bash:2
- region 7 block 3847 (Unmovable): 33 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 16; task: SVE state 8; bdev page cache: ext4 inode table (__getblk_slow) 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; task: vma / maple tree slab 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:25, bash:3, sync:2
- region 7 block 3852 (Reclaimable): 5 pages; buffer_head slab 2; block I/O (bio, request, mempool) 1; dentry slab 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms bash:3, cat:1, rm:1
- region 7 block 3853 (Reclaimable): 51 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 17; ext4 inode slab 16; proc inodes / proc 8; buffer_head slab 4; dentry slab 3; jbd2 journal structures 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stat:17, bash:13, stress-ng-pthre:9
- region 8 block 4108 (Unmovable): 20 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; task: vma / maple tree slab 6; bdev page cache: ext4 inode table (__getblk_slow) 5; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:11, stress-ng-fork:4, sleep:2
- region 8 block 4109 (Unmovable): 5 pages; proc inodes / proc 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1; vmap_area slab (vmalloc bookkeeping) 1; dentry slab 1; bdev page cache: ext4 inode table (__getblk_slow) 1 — comms stress-ng-pthre:2, bash:2, mkdir:1
- region 8 block 4124 (Unmovable): 47 pages; task: SVE state 24; task: task_struct/mm/signal/files/cred slab (copy_process) 12; kmalloc other (unknown caller) 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vmap_area slab (vmalloc bookkeeping) 2; task: vma / maple tree slab 1; bdev page cache: ext4 inode table (__getblk_slow) 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1 — comms stress-ng-pthre:38, stress-ng-fork:5, sync:2
- region 8 block 4125 (Unmovable): 41 pages; page_owner stackdepot (observer) 12; task: task_struct/mm/signal/files/cred slab (copy_process) 8; block I/O (bio, request, mempool) 8; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 6; vmap_area slab (vmalloc bookkeeping) 3; task: vma / maple tree slab 2; bdev page cache: ext4 inode table (__getblk_slow) 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms stress-ng-pthre:12, kworker/u32:3:8, sync:6
- region 8 block 4330 (Unmovable): 5 pages; kmalloc other (unknown caller) 4; task: task_struct/mm/signal/files/cred slab (copy_process) 1 — comms stress-ng-pthre:4, stress-ng-fork:1

| category | site (first 3 frames) | pages in new blocks | blocks |
|---|---|---|---|
| task: task_struct/mm/signal/files/cred slab (copy_process) | `copy_process <- kernel_clone <- __do_sys_clone3` | 202 | 21 |
| bdev page cache: ext4 inode table (__getblk_slow) | `filemap_alloc_folio_noprof.part.0 <- __filemap_get_folio_mpol <- __getblk_slow` | 141 | 35 |
| task: SVE state | `sve_alloc <- do_sve_acc <- el0_sve_acc` | 136 | 12 |
| ext4 inode slab | `ext4_alloc_inode <- alloc_inode <- iget_locked` | 120 | 9 |
| page_owner stackdepot (observer) | `register_dummy_stack <- init_page_owner <- page_ext_init` | 96 | 17 |
| vmap_area slab (vmalloc bookkeeping) | `alloc_vmap_area <- __get_vm_area_node <- copy_process` | 74 | 34 |
| block I/O (bio, request, mempool) | `bio_alloc_bioset <- ext4_bio_write_folio <- mpage_submit_folio` | 74 | 10 |
| buffer_head slab | `alloc_slab_obj_exts <- __memcg_slab_post_alloc_hook <- alloc_buffer_head` | 68 | 8 |
| other inode slab (debugfs, tracefs, shmem, sock, pipe) | `sock_alloc_inode <- alloc_inode <- sock_alloc` | 56 | 5 |
| vmalloc page tables (kernel PTEs for vmap areas, permanent) | `__pte_alloc_kernel <- vmap_small_pages_range_noflush <- __vmap_pages_range_noflush` | 53 | 17 |
| ext4 inode slab | `ext4_alloc_inode <- alloc_inode <- new_inode` | 48 | 4 |
| buffer_head slab | `alloc_buffer_head <- create_empty_buffers <- ext4_block_write_begin` | 48 | 16 |
| proc inodes / proc | `alloc_inode <- path_from_stashed <- ns_get_path` | 48 | 9 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `copy_process <- kernel_clone <- __do_sys_clone` | 48 | 5 |
| bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) | `bio_alloc_bioset <- __bh_submit <- __block_write_full_folio` | 42 | 14 |
| xarray / radix tree nodes | `xas_alloc <- xas_create <- xas_store` | 36 | 7 |
| task: vma / maple tree slab | `vm_area_dup <- dup_mmap <- copy_process` | 35 | 18 |
| buffer_head slab | `alloc_buffer_head <- jbd2_journal_write_metadata_buffer <- jbd2_journal_commit_transaction` | 28 | 14 |
| dentry slab | `__d_alloc <- d_alloc_anon <- path_from_stashed` | 25 | 12 |
| dentry slab | `__d_alloc <- d_alloc <- lookup_one_qstr_excl` | 24 | 11 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `alloc_pid <- copy_process <- kernel_clone` | 22 | 7 |
| task: vma / maple tree slab | `__prefill_sheaf_pfmemalloc <- kmem_cache_prefill_sheaf <- mas_preallocate` | 22 | 8 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `ext4_inode_attach_jinode <- ext4_file_open <- do_dentry_open` | 21 | 14 |
| xarray / radix tree nodes | `radix_tree_node_alloc.constprop.0 <- idr_get_free <- idr_alloc_u32` | 20 | 5 |
| jbd2 journal structures | `jbd2_journal_add_journal_head <- jbd2_journal_get_create_access <- __ext4_journal_get_create_access` | 19 | 10 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `ext4_free_blocks <- ext4_ext_remove_space <- ext4_ext_truncate` | 19 | 10 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `__es_insert_extent <- ext4_es_insert_delayed_extent <- ext4_da_get_block_prep` | 17 | 8 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `ext4_mb_new_blocks <- ext4_ext_map_blocks <- ext4_map_create_blocks` | 17 | 3 |
| jbd2 journal structures | `jbd2__journal_start <- __ext4_journal_start_sb <- ext4_do_writepages` | 16 | 10 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `dup_fd <- copy_process <- kernel_clone` | 16 | 3 |

## `s4-drop3`: 55150 non-movable pages in 200 blocks, 6 regions (Δ vs `s3-drop2`: -11 pages, +0 blocks)

Per region (pages / blocks; new blocks = non-movable here, clean in `s0-boot`):

| region | `s0-boot` pages / blocks | `s4-drop3` pages / blocks | new blocks |
|---|---|---|---|
| 3 | 512 / 1 | 512 / 1 | 0 |
| 4 | 54412 / 145 | 53016 / 150 | 6 |
| 5 | 0 / 0 | 406 / 10 | 10 |
| 6 | 0 / 0 | 316 / 13 | 13 |
| 7 | 0 / 0 | 781 / 21 | 21 |
| 8 | 0 / 0 | 119 / 5 | 5 |

55 new blocks in regions {4: 6, 5: 10, 6: 13, 7: 21, 8: 5}; 1 reference blocks now clean.

| site category | pages `s0-boot` | pages `s4-drop3` | Δ vs `s3-drop2` | pages in new blocks | new blocks touched | regions | top comms in new blocks (pages) |
|---|---|---|---|---|---|---|---|
| task: task_struct/mm/signal/files/cred slab (copy_process) | 1250 | 2010 | +8 | 321 | 27 | 5 | stress-ng-pthre:200, stress-ng-fork:69, collect2:40 |
| buffer_head slab | 1064 | 406 | +0 | 146 | 25 | 4 | bash:64, dd:52, jbd2/vda-8:28 |
| ext4 inode slab | 266 | 346 | -48 | 144 | 8 | 3 | rm:48, cat:40, bash:32 |
| task: SVE state | 8 | 320 | +0 | 136 | 12 | 4 | stress-ng-pthre:136 |
| block I/O (bio, request, mempool) | 399 | 536 | +4 | 103 | 20 | 5 | kworker/u32:3:43, kworker/u32:4:24, cat:10 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | 32 | 218 | +0 | 103 | 32 | 4 | bash:60, rm:19, kworker/u32:3:12 |
| page_owner stackdepot (observer) | 37014 | 37239 | +0 | 96 | 17 | 5 | stress-ng-vm:12, bash:12, stress-ng-pthre:12 |
| bdev page cache: ext4 inode table (__getblk_slow) | 720 | 500 | +32 | 89 | 29 | 4 | python3:38, bash:30, sleep:21 |
| task: vma / maple tree slab | 280 | 473 | -2 | 82 | 26 | 5 | stress-ng-pthre:44, stress-ng-fork:35, cat:2 |
| vmap_area slab (vmalloc bookkeeping) | 61 | 333 | +0 | 82 | 35 | 5 | stress-ng-pthre:78, stress-ng-fork:2, gcc:1 |
| other inode slab (debugfs, tracefs, shmem, sock, pipe) | 531 | 635 | +0 | 81 | 11 | 3 | stat:56, bash:9, mkdir:8 |
| dentry slab | 928 | 566 | -5 | 61 | 23 | 5 | stress-ng-pthre:24, rm:21, bash:6 |
| jbd2 journal structures | 33 | 121 | +0 | 58 | 16 | 4 | bash:13, kworker/u32:0:11, rm:11 |
| proc inodes / proc | 283 | 349 | +0 | 57 | 11 | 4 | stress-ng-pthre:49, pgrep:4, ps:4 |
| xarray / radix tree nodes | 300 | 288 | +0 | 56 | 11 | 4 | stress-ng-pthre:12, jbd2/vda-8:12, cc1:8 |
| vmalloc page tables (kernel PTEs for vmap areas, permanent) | 6 | 223 | +0 | 53 | 17 | 4 | stress-ng-pthre:53 |
| bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) | 283 | 223 | +0 | 42 | 14 | 4 | sync:42 |
| network (sk, skb, sockets, page_pool, netlink) | 438 | 458 | +0 | 24 | 3 | 1 | sshd-session:16, stat:8 |
| kmalloc other (unknown caller) | 658 | 710 | +0 | 16 | 6 | 4 | stress-ng-pthre:14, stress-ng-vm:2 |
| bdev page cache: ext4 directory blocks (__getblk_slow) | 171 | 41 | -3 | 13 | 10 | 4 | python3:8, bash:4, sleep:1 |
| workqueue / RCU / kthread | 60 | 107 | +0 | 12 | 2 | 2 | kworker/1:1:8, stress-ng-pthre:4 |
| exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) | 233 | 272 | +4 | 10 | 9 | 4 | sshd-session:3, cat:3, stress-ng-pthre:2 |
| vfs other (files, mounts, names, pipes, epoll) | 169 | 198 | -1 | 9 | 7 | 3 | ld:3, gcc:3, find:2 |
| task: page tables | 48 | 47 | +0 | 3 | 3 | 3 | sshd-session:3 |
| nsfs / pidfs stashed inodes and dentries | 8 | 9 | +0 | 1 | 1 | 1 | stat:1 |
| boot/static (hashes, btf, bpf pack, cma, its, mempool init, ring buffer, probes) | 6184 | 6182 | +0 | 0 | 0 | 0 |  |
| kernfs/sysfs/cgroup (node, inode) | 2601 | 1625 | +0 | 0 | 0 | 0 |  |
| percpu chunks | 340 | 340 | +0 | 0 | 0 | 0 |  |
| memcg slab obj_ext | 81 | 136 | +0 | 0 | 0 | 0 |  |
| vmalloc other | 129 | 129 | +0 | 0 | 0 | 0 |  |
| other | 90 | 90 | +0 | 0 | 0 | 0 |  |
| tracing / ftrace / tracefs | 18 | 18 | +0 | 0 | 0 | 0 |  |
| bdev page cache: ext4 bitmaps / group desc / extents (__getblk_slow) | 2 | 2 | +0 | 0 | 0 | 0 |  |
| ext4 buddy cache (ext4_mb_init_group) | 236 | 0 | +0 | 0 | 0 | 0 |  |

New blocks whose only non-movable content is one category: other inode slab (debugfs, tracefs, shmem, sock, pipe): 1

Greedy: categories whose removal cleans the most remaining new blocks (ZONE_NORMAL = regions ≥ 4):

| step | remove category | new blocks cleaned | new blocks left | ZONE_NORMAL regions still tainted by new blocks | left per region |
|---|---|---|---|---|---|
| 1 | other inode slab (debugfs, tracefs, shmem, sock, pipe) | 1 | 54 | 5 | 4:6,5:10,6:13,7:20,8:5 |

Blocks left need several categories at once: {block I/O (bio, request, mempool), buffer_head slab, dentry slab, ext4 other (extent status, mballoc prealloc, jinode, xattr), jbd2 journal structures, proc inodes / proc} ×2; {task: vma / maple tree slab, vmap_area slab (vmalloc bookkeeping)} ×2; {buffer_head slab, dentry slab, ext4 inode slab, ext4 other (extent status, mballoc prealloc, jinode, xattr), jbd2 journal structures, proc inodes / proc, xarray / radix tree nodes} ×2; {buffer_head slab, dentry slab, ext4 inode slab, ext4 other (extent status, mballoc prealloc, jinode, xattr), jbd2 journal structures} ×1; {bdev page cache: ext4 inode table (__getblk_slow), vmalloc page tables (kernel PTEs for vmap areas, permanent), vmap_area slab (vmalloc bookkeeping)} ×1; {bdev page cache: ext4 inode table (__getblk_slow), bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk), dentry slab, task: SVE state, task: task_struct/mm/signal/files/cred slab (copy_process), task: vma / maple tree slab, vmap_area slab (vmalloc bookkeeping)} ×1

New blocks in ZONE_NORMAL (block: pages, categories):

- region 4 block 2323 (Reclaimable): 47 pages; xarray / radix tree nodes 12; proc inodes / proc 8; ext4 inode slab 8; buffer_head slab 7; dentry slab 4; jbd2 journal structures 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; block I/O (bio, request, mempool) 2 — comms stress-ng-pthre:11, cat:10, bash:9
- region 4 block 2424 (Reclaimable): 39 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 16; buffer_head slab 9; dentry slab 6; proc inodes / proc 4; block I/O (bio, request, mempool) 2; jbd2 journal structures 2 — comms bash:19, stress-ng-pthre:7, mkdir:5
- region 4 block 2476 (Unmovable): 27 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 16; page_owner stackdepot (observer) 8; vmap_area slab (vmalloc bookkeeping) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:10, collect2:8, stat:4
- region 4 block 2477 (Unmovable): 10 pages; jbd2 journal structures 8; task: vma / maple tree slab 1; vmap_area slab (vmalloc bookkeeping) 1 — comms rm:8, ld:1, bash:1
- region 4 block 2486 (Reclaimable): 28 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 7; dentry slab 6; buffer_head slab 5; proc inodes / proc 4; jbd2 journal structures 3; other inode slab (debugfs, tracefs, shmem, sock, pipe) 2; block I/O (bio, request, mempool) 1 — comms rm:8, stress-ng-pthre:7, bash:6
- region 4 block 2487 (Reclaimable): 25 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 8; ext4 other (extent status, mballoc prealloc, jinode, xattr) 6; xarray / radix tree nodes 4; proc inodes / proc 4; buffer_head slab 2; dentry slab 1 — comms kworker/u32:3:8, stat:8, stress-ng-pthre:4
- region 5 block 2600 (Unmovable): 91 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 38; task: SVE state 16; vmalloc page tables (kernel PTEs for vmap areas, permanent) 8; vmap_area slab (vmalloc bookkeeping) 8; bdev page cache: ext4 inode table (__getblk_slow) 6; other inode slab (debugfs, tracefs, shmem, sock, pipe) 4; buffer_head slab 4; bdev page cache: ext4 directory blocks (__getblk_slow) 2; dentry slab 2; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; vfs other (files, mounts, names, pipes, epoll) 1 — comms stress-ng-pthre:53, stress-ng-fork:18, bash:5
- region 5 block 2601 (Unmovable): 41 pages; task: vma / maple tree slab 10; task: task_struct/mm/signal/files/cred slab (copy_process) 9; vmap_area slab (vmalloc bookkeeping) 6; bdev page cache: ext4 inode table (__getblk_slow) 5; page_owner stackdepot (observer) 4; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; block I/O (bio, request, mempool) 2; vfs other (files, mounts, names, pipes, epoll) 1 — comms stress-ng-pthre:20, systemd-journal:5, stress-ng-fork:5
- region 5 block 2664 (Reclaimable): 10 pages; buffer_head slab 4; xarray / radix tree nodes 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; dentry slab 1 — comms dd:4, jbd2/vda-8:3, bash:2
- region 5 block 2665 (Reclaimable): 37 pages; ext4 inode slab 24; xarray / radix tree nodes 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; buffer_head slab 2; block I/O (bio, request, mempool) 2; jbd2 journal structures 1; dentry slab 1 — comms bash:20, rm:10, as:4
- region 5 block 2822 (Reclaimable): 44 pages; ext4 inode slab 16; dentry slab 8; jbd2 journal structures 8; buffer_head slab 6; ext4 other (extent status, mballoc prealloc, jinode, xattr) 6 — comms bash:14, mkdir:9, rm:6
- region 5 block 2876 (Unmovable): 3 pages; task: vma / maple tree slab 2; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:3
- region 5 block 2931 (Reclaimable): 43 pages; ext4 inode slab 16; ext4 other (extent status, mballoc prealloc, jinode, xattr) 9; jbd2 journal structures 6; buffer_head slab 5; dentry slab 5; block I/O (bio, request, mempool) 1; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1 — comms rm:19, bash:16, stress-ng-pthre:3
- region 5 block 2962 (Unmovable): 101 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 45; buffer_head slab 16; block I/O (bio, request, mempool) 10; task: SVE state 8; vmap_area slab (vmalloc bookkeeping) 4; task: vma / maple tree slab 4; page_owner stackdepot (observer) 4; bdev page cache: ext4 inode table (__getblk_slow) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vfs other (files, mounts, names, pipes, epoll) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:29, bash:19, stress-ng-fork:17
- region 5 block 2963 (Unmovable): 25 pages; buffer_head slab 16; kmalloc other (unknown caller) 4; bdev page cache: ext4 inode table (__getblk_slow) 3; task: page tables 1; vmap_area slab (vmalloc bookkeeping) 1 — comms bash:9, dd:8, stress-ng-pthre:5
- region 5 block 2991 (Unmovable): 11 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; task: vma / maple tree slab 3 — comms stress-ng-pthre:10, stress-ng-fork:1
- region 6 block 3190 (Unmovable): 46 pages; task: SVE state 16; task: task_struct/mm/signal/files/cred slab (copy_process) 10; block I/O (bio, request, mempool) 8; page_owner stackdepot (observer) 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; task: vma / maple tree slab 2; vmap_area slab (vmalloc bookkeeping) 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1; dentry slab 1 — comms stress-ng-pthre:29, kworker/u32:3:8, bash:4
- region 6 block 3191 (Unmovable): 15 pages; block I/O (bio, request, mempool) 8; page_owner stackdepot (observer) 4; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; vmap_area slab (vmalloc bookkeeping) 1 — comms kworker/u32:4:8, xargs:4, sshd-session:1
- region 6 block 3214 (Unmovable): 56 pages; page_owner stackdepot (observer) 8; task: SVE state 8; vmalloc page tables (kernel PTEs for vmap areas, permanent) 6; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 6; task: task_struct/mm/signal/files/cred slab (copy_process) 5; bdev page cache: ext4 inode table (__getblk_slow) 5; buffer_head slab 4; task: vma / maple tree slab 4; block I/O (bio, request, mempool) 3; vmap_area slab (vmalloc bookkeeping) 2; vfs other (files, mounts, names, pipes, epoll) 2; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; dentry slab 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:20, sync:6, stress-ng-fork:5
- region 6 block 3215 (Unmovable): 54 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 25; buffer_head slab 8; block I/O (bio, request, mempool) 8; page_owner stackdepot (observer) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; bdev page cache: ext4 inode table (__getblk_slow) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; task: page tables 1; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:25, dd:8, kworker/u32:1:8
- region 6 block 3240 (Unmovable): 14 pages; task: SVE state 8; task: task_struct/mm/signal/files/cred slab (copy_process) 4; task: vma / maple tree slab 1; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:13, stress-ng-fork:1
- region 6 block 3384 (Unmovable): 7 pages; vmap_area slab (vmalloc bookkeeping) 3; bdev page cache: ext4 inode table (__getblk_slow) 2; kmalloc other (unknown caller) 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1 — comms stress-ng-pthre:3, python3:2, sleep:1
- region 6 block 3414 (Unmovable): 5 pages; bdev page cache: ext4 inode table (__getblk_slow) 2; vmap_area slab (vmalloc bookkeeping) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 1 — comms sleep:3, stress-ng-pthre:2
- region 6 block 3440 (Unmovable): 20 pages; task: SVE state 8; page_owner stackdepot (observer) 4; task: vma / maple tree slab 3; vmap_area slab (vmalloc bookkeeping) 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; bdev page cache: ext4 inode table (__getblk_slow) 1 — comms stress-ng-pthre:17, bash:2, stress-ng-fork:1
- region 6 block 3441 (Unmovable): 12 pages; page_owner stackdepot (observer) 4; task: task_struct/mm/signal/files/cred slab (copy_process) 3; bdev page cache: ext4 inode table (__getblk_slow) 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; vmap_area slab (vmalloc bookkeeping) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; dentry slab 1 — comms bash:7, stress-ng-pthre:4, sshd-session:1
- region 6 block 3540 (Unmovable): 33 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; bdev page cache: ext4 inode table (__getblk_slow) 6; proc inodes / proc 4; task: vma / maple tree slab 4; xarray / radix tree nodes 4; buffer_head slab 3; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; vmap_area slab (vmalloc bookkeeping) 1; jbd2 journal structures 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:9, collect2:8, pgrep:4
- region 6 block 3541 (Reclaimable): 19 pages; proc inodes / proc 8; xarray / radix tree nodes 4; jbd2 journal structures 3; buffer_head slab 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; nsfs / pidfs stashed inodes and dentries 1 — comms stress-ng-pthre:8, ps:4, bash:3
- region 6 block 3564 (Unmovable): 2 pages; task: vma / maple tree slab 1; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-fork:1, stress-ng-pthre:1
- region 6 block 3565 (Unmovable): 33 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 10; workqueue / RCU / kthread 8; bdev page cache: ext4 inode table (__getblk_slow) 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; task: vma / maple tree slab 3; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:11, kworker/1:1:8, stress-ng-fork:5
- region 7 block 3734 (Reclaimable): 36 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 16; ext4 inode slab 8; xarray / radix tree nodes 8; buffer_head slab 2; dentry slab 1; jbd2 journal structures 1 — comms stat:24, jbd2/vda-8:6, stress-ng-pthre:5
- region 7 block 3735 (Reclaimable): 8 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 8 — comms stat:8
- region 7 block 3740 (Unmovable): 26 pages; task: SVE state 8; vmap_area slab (vmalloc bookkeeping) 4; bdev page cache: ext4 inode table (__getblk_slow) 3; task: task_struct/mm/signal/files/cred slab (copy_process) 3; task: vma / maple tree slab 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; vfs other (files, mounts, names, pipes, epoll) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:15, stress-ng-fork:3, bash:2
- region 7 block 3741 (Unmovable): 30 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 12; block I/O (bio, request, mempool) 8; vmap_area slab (vmalloc bookkeeping) 3; bdev page cache: ext4 inode table (__getblk_slow) 2; kmalloc other (unknown caller) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 1 — comms stress-ng-pthre:8, collect2:8, kworker/u32:3:8
- region 7 block 3746 (Unmovable): 20 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; block I/O (bio, request, mempool) 8; task: vma / maple tree slab 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1; bdev page cache: ext4 inode table (__getblk_slow) 1; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-fork:9, kworker/u32:3:8, bash:2
- region 7 block 3780 (Unmovable): 66 pages; block I/O (bio, request, mempool) 10; task: task_struct/mm/signal/files/cred slab (copy_process) 8; network (sk, skb, sockets, page_pool, netlink) 8; task: SVE state 8; task: vma / maple tree slab 6; bdev page cache: ext4 inode table (__getblk_slow) 5; workqueue / RCU / kthread 4; page_owner stackdepot (observer) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; vmap_area slab (vmalloc bookkeeping) 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; dentry slab 2; kmalloc other (unknown caller) 1; vfs other (files, mounts, names, pipes, epoll) 1 — comms stress-ng-pthre:28, sshd-session:9, kworker/u32:4:8
- region 7 block 3781 (Unmovable): 37 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 13; task: vma / maple tree slab 6; buffer_head slab 4; other inode slab (debugfs, tracefs, shmem, sock, pipe) 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; bdev page cache: ext4 inode table (__getblk_slow) 3; vmap_area slab (vmalloc bookkeeping) 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms stress-ng-pthre:10, collect2:8, stress-ng-fork:4
- region 7 block 3782 (Unmovable): 54 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 18; bdev page cache: ext4 inode table (__getblk_slow) 9; page_owner stackdepot (observer) 8; vmap_area slab (vmalloc bookkeeping) 5; vmalloc page tables (kernel PTEs for vmap areas, permanent) 5; ext4 other (extent status, mballoc prealloc, jinode, xattr) 5; task: vma / maple tree slab 2; block I/O (bio, request, mempool) 2 — comms stress-ng-pthre:20, bash:15, stress-ng-fork:6
- region 7 block 3783 (Unmovable): 49 pages; block I/O (bio, request, mempool) 10; task: task_struct/mm/signal/files/cred slab (copy_process) 8; jbd2 journal structures 8; task: vma / maple tree slab 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; page_owner stackdepot (observer) 4; vmap_area slab (vmalloc bookkeeping) 3; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; bdev page cache: ext4 inode table (__getblk_slow) 2; vfs other (files, mounts, names, pipes, epoll) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 1 — comms stress-ng-pthre:18, kworker/u32:3:8, kworker/u32:0:8
- region 7 block 3790 (Reclaimable): 28 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 9; dentry slab 5; buffer_head slab 5; xarray / radix tree nodes 4; jbd2 journal structures 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2 — comms stat:8, bash:8, stress-ng-fork:4
- region 7 block 3791 (Reclaimable): 80 pages; ext4 inode slab 40; ext4 other (extent status, mballoc prealloc, jinode, xattr) 7; buffer_head slab 7; dentry slab 6; jbd2 journal structures 6; other inode slab (debugfs, tracefs, shmem, sock, pipe) 6; xarray / radix tree nodes 4; proc inodes / proc 4 — comms rm:30, bash:12, stat:8
- region 7 block 3796 (Reclaimable): 43 pages; ext4 inode slab 16; other inode slab (debugfs, tracefs, shmem, sock, pipe) 6; ext4 other (extent status, mballoc prealloc, jinode, xattr) 6; buffer_head slab 5; xarray / radix tree nodes 4; proc inodes / proc 4; dentry slab 1; jbd2 journal structures 1 — comms cat:16, bash:7, jbd2/vda-8:5
- region 7 block 3797 (Reclaimable): 29 pages; buffer_head slab 8; proc inodes / proc 8; ext4 other (extent status, mballoc prealloc, jinode, xattr) 4; xarray / radix tree nodes 4; dentry slab 2; jbd2 journal structures 2; block I/O (bio, request, mempool) 1 — comms stress-ng-pthre:9, bash:8, jbd2/vda-8:8
- region 7 block 3816 (Unmovable): 46 pages; task: SVE state 16; buffer_head slab 8; vmalloc page tables (kernel PTEs for vmap areas, permanent) 6; bdev page cache: ext4 inode table (__getblk_slow) 5; page_owner stackdepot (observer) 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 4; vmap_area slab (vmalloc bookkeeping) 1; task: vma / maple tree slab 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1 — comms stress-ng-pthre:27, dd:8, bash:4
- region 7 block 3817 (Unmovable): 63 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 9; buffer_head slab 8; block I/O (bio, request, mempool) 8; task: SVE state 8; page_owner stackdepot (observer) 8; network (sk, skb, sockets, page_pool, netlink) 8; task: vma / maple tree slab 6; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2 — comms stress-ng-pthre:24, sshd-session:12, dd:8
- region 7 block 3828 (Unmovable): 37 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; vmalloc page tables (kernel PTEs for vmap areas, permanent) 6; vmap_area slab (vmalloc bookkeeping) 5; task: vma / maple tree slab 5; page_owner stackdepot (observer) 4; bdev page cache: ext4 directory blocks (__getblk_slow) 3; bdev page cache: ext4 inode table (__getblk_slow) 3; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:23, bash:5, ld:4
- region 7 block 3829 (Unmovable): 39 pages; page_owner stackdepot (observer) 8; network (sk, skb, sockets, page_pool, netlink) 8; task: task_struct/mm/signal/files/cred slab (copy_process) 8; bdev page cache: ext4 inode table (__getblk_slow) 7; vmap_area slab (vmalloc bookkeeping) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; task: vma / maple tree slab 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:14, stat:8, bash:4
- region 7 block 3846 (Unmovable): 4 pages; vmap_area slab (vmalloc bookkeeping) 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1; bdev page cache: ext4 inode table (__getblk_slow) 1 — comms stress-ng-pthre:3, python3:1
- region 7 block 3847 (Unmovable): 30 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 16; task: SVE state 8; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; bdev page cache: ext4 inode table (__getblk_slow) 1; task: vma / maple tree slab 1; dentry slab 1; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:25, sync:2, bash:2
- region 7 block 3852 (Reclaimable): 5 pages; buffer_head slab 2; block I/O (bio, request, mempool) 1; dentry slab 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms bash:3, cat:1, rm:1
- region 7 block 3853 (Reclaimable): 51 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 17; ext4 inode slab 16; proc inodes / proc 8; buffer_head slab 4; dentry slab 3; jbd2 journal structures 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stat:17, bash:13, stress-ng-pthre:9
- region 8 block 4108 (Unmovable): 16 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; task: vma / maple tree slab 6; bdev page cache: ext4 inode table (__getblk_slow) 1; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:11, stress-ng-fork:4, python3:1
- region 8 block 4109 (Unmovable): 6 pages; proc inodes / proc 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1; dentry slab 1; bdev page cache: ext4 inode table (__getblk_slow) 1; vmap_area slab (vmalloc bookkeeping) 1; task: page tables 1 — comms stress-ng-pthre:2, python3:1, gzip:1
- region 8 block 4124 (Unmovable): 48 pages; task: SVE state 24; task: task_struct/mm/signal/files/cred slab (copy_process) 12; kmalloc other (unknown caller) 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vmap_area slab (vmalloc bookkeeping) 2; task: vma / maple tree slab 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; bdev page cache: ext4 inode table (__getblk_slow) 1; dentry slab 1 — comms stress-ng-pthre:38, stress-ng-fork:5, sync:2
- region 8 block 4125 (Unmovable): 43 pages; page_owner stackdepot (observer) 12; task: task_struct/mm/signal/files/cred slab (copy_process) 8; block I/O (bio, request, mempool) 8; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 6; vmap_area slab (vmalloc bookkeeping) 3; bdev page cache: ext4 inode table (__getblk_slow) 2; task: vma / maple tree slab 2; bdev page cache: ext4 directory blocks (__getblk_slow) 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms stress-ng-pthre:12, kworker/u32:3:8, sync:6
- region 8 block 4330 (Unmovable): 6 pages; kmalloc other (unknown caller) 4; bdev page cache: ext4 inode table (__getblk_slow) 1; task: task_struct/mm/signal/files/cred slab (copy_process) 1 — comms stress-ng-pthre:4, python3:1, stress-ng-fork:1

| category | site (first 3 frames) | pages in new blocks | blocks |
|---|---|---|---|
| task: task_struct/mm/signal/files/cred slab (copy_process) | `copy_process <- kernel_clone <- __do_sys_clone3` | 202 | 21 |
| task: SVE state | `sve_alloc <- do_sve_acc <- el0_sve_acc` | 136 | 12 |
| ext4 inode slab | `ext4_alloc_inode <- alloc_inode <- iget_locked` | 104 | 7 |
| page_owner stackdepot (observer) | `register_dummy_stack <- init_page_owner <- page_ext_init` | 96 | 17 |
| bdev page cache: ext4 inode table (__getblk_slow) | `filemap_alloc_folio_noprof.part.0 <- __filemap_get_folio_mpol <- __getblk_slow` | 89 | 29 |
| vmap_area slab (vmalloc bookkeeping) | `alloc_vmap_area <- __get_vm_area_node <- copy_process` | 74 | 34 |
| block I/O (bio, request, mempool) | `bio_alloc_bioset <- ext4_bio_write_folio <- mpage_submit_folio` | 74 | 10 |
| buffer_head slab | `alloc_slab_obj_exts <- __memcg_slab_post_alloc_hook <- alloc_buffer_head` | 68 | 8 |
| other inode slab (debugfs, tracefs, shmem, sock, pipe) | `sock_alloc_inode <- alloc_inode <- sock_alloc` | 56 | 5 |
| vmalloc page tables (kernel PTEs for vmap areas, permanent) | `__pte_alloc_kernel <- vmap_small_pages_range_noflush <- __vmap_pages_range_noflush` | 53 | 17 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `copy_process <- kernel_clone <- __do_sys_clone` | 52 | 5 |
| buffer_head slab | `alloc_buffer_head <- create_empty_buffers <- ext4_block_write_begin` | 48 | 16 |
| proc inodes / proc | `alloc_inode <- path_from_stashed <- ns_get_path` | 48 | 9 |
| bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) | `bio_alloc_bioset <- __bh_submit <- __block_write_full_folio` | 42 | 14 |
| ext4 inode slab | `ext4_alloc_inode <- alloc_inode <- new_inode` | 40 | 3 |
| xarray / radix tree nodes | `xas_alloc <- xas_create <- xas_store` | 36 | 7 |
| task: vma / maple tree slab | `vm_area_dup <- dup_mmap <- copy_process` | 35 | 18 |
| buffer_head slab | `alloc_buffer_head <- jbd2_journal_write_metadata_buffer <- jbd2_journal_commit_transaction` | 28 | 14 |
| dentry slab | `__d_alloc <- d_alloc_anon <- path_from_stashed` | 24 | 12 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `alloc_pid <- copy_process <- kernel_clone` | 22 | 7 |
| task: vma / maple tree slab | `__prefill_sheaf_pfmemalloc <- kmem_cache_prefill_sheaf <- mas_preallocate` | 22 | 8 |
| dentry slab | `__d_alloc <- d_alloc <- lookup_one_qstr_excl` | 21 | 11 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `ext4_inode_attach_jinode <- ext4_file_open <- do_dentry_open` | 21 | 14 |
| xarray / radix tree nodes | `radix_tree_node_alloc.constprop.0 <- idr_get_free <- idr_alloc_u32` | 20 | 5 |
| jbd2 journal structures | `jbd2_journal_add_journal_head <- jbd2_journal_get_create_access <- __ext4_journal_get_create_access` | 19 | 10 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `ext4_free_blocks <- ext4_ext_remove_space <- ext4_ext_truncate` | 19 | 10 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `__es_insert_extent <- ext4_es_insert_delayed_extent <- ext4_da_get_block_prep` | 17 | 8 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `ext4_mb_new_blocks <- ext4_ext_map_blocks <- ext4_map_create_blocks` | 17 | 3 |
| jbd2 journal structures | `jbd2__journal_start <- __ext4_journal_start_sb <- ext4_do_writepages` | 16 | 10 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `dup_fd <- copy_process <- kernel_clone` | 16 | 3 |

## `s5-idle6m`: 55088 non-movable pages in 200 blocks, 6 regions (Δ vs `s4-drop3`: -62 pages, +0 blocks)

Per region (pages / blocks; new blocks = non-movable here, clean in `s0-boot`):

| region | `s0-boot` pages / blocks | `s5-idle6m` pages / blocks | new blocks |
|---|---|---|---|
| 3 | 512 / 1 | 512 / 1 | 0 |
| 4 | 54412 / 145 | 53010 / 150 | 6 |
| 5 | 0 / 0 | 389 / 10 | 10 |
| 6 | 0 / 0 | 311 / 13 | 13 |
| 7 | 0 / 0 | 748 / 21 | 21 |
| 8 | 0 / 0 | 118 / 5 | 5 |

55 new blocks in regions {4: 6, 5: 10, 6: 13, 7: 21, 8: 5}; 1 reference blocks now clean.

| site category | pages `s0-boot` | pages `s5-idle6m` | Δ vs `s4-drop3` | pages in new blocks | new blocks touched | regions | top comms in new blocks (pages) |
|---|---|---|---|---|---|---|---|
| task: task_struct/mm/signal/files/cred slab (copy_process) | 1250 | 1998 | -12 | 321 | 27 | 5 | stress-ng-pthre:200, stress-ng-fork:69, collect2:40 |
| buffer_head slab | 1064 | 405 | -1 | 146 | 25 | 4 | bash:64, dd:52, jbd2/vda-8:28 |
| task: SVE state | 8 | 320 | +0 | 136 | 12 | 4 | stress-ng-pthre:136 |
| ext4 inode slab | 266 | 298 | -48 | 104 | 7 | 3 | rm:48, cat:32, stat:16 |
| block I/O (bio, request, mempool) | 399 | 536 | +0 | 103 | 20 | 5 | kworker/u32:3:43, kworker/u32:4:24, cat:10 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | 32 | 218 | +0 | 103 | 32 | 4 | bash:60, rm:19, kworker/u32:3:12 |
| page_owner stackdepot (observer) | 37014 | 37239 | +0 | 96 | 17 | 5 | stress-ng-vm:12, bash:12, stress-ng-pthre:12 |
| bdev page cache: ext4 inode table (__getblk_slow) | 720 | 503 | +3 | 84 | 24 | 4 | python3:39, bash:27, sleep:17 |
| vmap_area slab (vmalloc bookkeeping) | 61 | 333 | +0 | 82 | 35 | 5 | stress-ng-pthre:78, stress-ng-fork:2, gcc:1 |
| other inode slab (debugfs, tracefs, shmem, sock, pipe) | 531 | 639 | +4 | 81 | 11 | 3 | stat:56, bash:9, mkdir:8 |
| task: vma / maple tree slab | 280 | 461 | -12 | 72 | 26 | 5 | stress-ng-pthre:36, stress-ng-fork:35, ld:1 |
| proc inodes / proc | 283 | 357 | +8 | 65 | 12 | 4 | stress-ng-pthre:49, 9:8, pgrep:4 |
| jbd2 journal structures | 33 | 121 | +0 | 58 | 16 | 4 | bash:13, kworker/u32:0:11, rm:11 |
| xarray / radix tree nodes | 300 | 288 | +0 | 56 | 11 | 4 | stress-ng-pthre:12, jbd2/vda-8:12, cc1:8 |
| dentry slab | 928 | 559 | -7 | 54 | 18 | 3 | stress-ng-pthre:21, rm:18, apt-get:5 |
| vmalloc page tables (kernel PTEs for vmap areas, permanent) | 6 | 223 | +0 | 53 | 17 | 4 | stress-ng-pthre:53 |
| bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) | 283 | 223 | +0 | 42 | 14 | 4 | sync:42 |
| network (sk, skb, sockets, page_pool, netlink) | 438 | 458 | +0 | 24 | 3 | 2 | sshd-session:16, stat:8 |
| kmalloc other (unknown caller) | 658 | 710 | +0 | 16 | 6 | 4 | stress-ng-pthre:14, stress-ng-vm:2 |
| workqueue / RCU / kthread | 60 | 107 | +0 | 12 | 2 | 2 | kworker/1:1:8, stress-ng-pthre:4 |
| vfs other (files, mounts, names, pipes, epoll) | 169 | 197 | -1 | 10 | 8 | 3 | ld:3, gcc:3, find:2 |
| exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) | 233 | 272 | +0 | 8 | 7 | 3 | stress-ng-pthre:2, sshd-session:2, gzip:2 |
| bdev page cache: ext4 directory blocks (__getblk_slow) | 171 | 44 | +3 | 7 | 6 | 4 | python3:4, bash:2, mkdir:1 |
| task: page tables | 48 | 46 | -1 | 6 | 5 | 3 | sshd-session:5, gzip:1 |
| boot/static (hashes, btf, bpf pack, cma, its, mempool init, ring buffer, probes) | 6184 | 6182 | +0 | 1 | 1 | 1 | bash:1 |
| nsfs / pidfs stashed inodes and dentries | 8 | 9 | +0 | 1 | 1 | 1 | stat:1 |
| kernfs/sysfs/cgroup (node, inode) | 2601 | 1627 | +2 | 0 | 0 | 0 |  |
| percpu chunks | 340 | 340 | +0 | 0 | 0 | 0 |  |
| memcg slab obj_ext | 81 | 136 | +0 | 0 | 0 | 0 |  |
| vmalloc other | 129 | 129 | +0 | 0 | 0 | 0 |  |
| other | 90 | 90 | +0 | 0 | 0 | 0 |  |
| tracing / ftrace / tracefs | 18 | 18 | +0 | 0 | 0 | 0 |  |
| bdev page cache: ext4 bitmaps / group desc / extents (__getblk_slow) | 2 | 2 | +0 | 0 | 0 | 0 |  |
| ext4 buddy cache (ext4_mb_init_group) | 236 | 0 | +0 | 0 | 0 | 0 |  |

New blocks whose only non-movable content is one category: other inode slab (debugfs, tracefs, shmem, sock, pipe): 1

Greedy: categories whose removal cleans the most remaining new blocks (ZONE_NORMAL = regions ≥ 4):

| step | remove category | new blocks cleaned | new blocks left | ZONE_NORMAL regions still tainted by new blocks | left per region |
|---|---|---|---|---|---|
| 1 | other inode slab (debugfs, tracefs, shmem, sock, pipe) | 1 | 54 | 5 | 4:6,5:10,6:13,7:20,8:5 |

Blocks left need several categories at once: {block I/O (bio, request, mempool), buffer_head slab, dentry slab, ext4 other (extent status, mballoc prealloc, jinode, xattr), jbd2 journal structures, proc inodes / proc} ×2; {task: vma / maple tree slab, vmap_area slab (vmalloc bookkeeping)} ×2; {buffer_head slab, dentry slab, ext4 inode slab, ext4 other (extent status, mballoc prealloc, jinode, xattr), jbd2 journal structures, proc inodes / proc, xarray / radix tree nodes} ×2; {buffer_head slab, dentry slab, ext4 other (extent status, mballoc prealloc, jinode, xattr), jbd2 journal structures} ×1; {task: page tables, vmalloc page tables (kernel PTEs for vmap areas, permanent), vmap_area slab (vmalloc bookkeeping)} ×1; {bdev page cache: ext4 inode table (__getblk_slow), bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk), task: SVE state, task: task_struct/mm/signal/files/cred slab (copy_process), task: vma / maple tree slab, vmap_area slab (vmalloc bookkeeping)} ×1

New blocks in ZONE_NORMAL (block: pages, categories):

- region 4 block 2323 (Reclaimable): 47 pages; xarray / radix tree nodes 12; proc inodes / proc 8; ext4 inode slab 8; buffer_head slab 7; dentry slab 4; jbd2 journal structures 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; block I/O (bio, request, mempool) 2 — comms stress-ng-pthre:11, cat:10, bash:9
- region 4 block 2424 (Reclaimable): 38 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 16; buffer_head slab 9; dentry slab 5; proc inodes / proc 4; block I/O (bio, request, mempool) 2; jbd2 journal structures 2 — comms bash:19, stress-ng-pthre:7, mkdir:5
- region 4 block 2476 (Unmovable): 27 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 16; page_owner stackdepot (observer) 8; vmap_area slab (vmalloc bookkeeping) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:10, collect2:8, stat:4
- region 4 block 2477 (Unmovable): 10 pages; jbd2 journal structures 8; task: vma / maple tree slab 1; vmap_area slab (vmalloc bookkeeping) 1 — comms rm:8, ld:1, bash:1
- region 4 block 2486 (Reclaimable): 28 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 7; dentry slab 6; buffer_head slab 5; proc inodes / proc 4; jbd2 journal structures 3; other inode slab (debugfs, tracefs, shmem, sock, pipe) 2; block I/O (bio, request, mempool) 1 — comms rm:8, stress-ng-pthre:7, bash:6
- region 4 block 2487 (Reclaimable): 25 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 8; ext4 other (extent status, mballoc prealloc, jinode, xattr) 6; xarray / radix tree nodes 4; proc inodes / proc 4; buffer_head slab 2; dentry slab 1 — comms kworker/u32:3:8, stat:8, stress-ng-pthre:4
- region 5 block 2600 (Unmovable): 86 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 38; task: SVE state 16; vmalloc page tables (kernel PTEs for vmap areas, permanent) 8; vmap_area slab (vmalloc bookkeeping) 8; bdev page cache: ext4 inode table (__getblk_slow) 4; other inode slab (debugfs, tracefs, shmem, sock, pipe) 4; buffer_head slab 4; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1; task: page tables 1 — comms stress-ng-pthre:53, stress-ng-fork:18, bash:4
- region 5 block 2601 (Unmovable): 53 pages; bdev page cache: ext4 inode table (__getblk_slow) 13; task: task_struct/mm/signal/files/cred slab (copy_process) 13; task: vma / maple tree slab 10; vmap_area slab (vmalloc bookkeeping) 6; page_owner stackdepot (observer) 4; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; block I/O (bio, request, mempool) 2; vfs other (files, mounts, names, pipes, epoll) 1 — comms stress-ng-pthre:20, python3:6, systemd-journal:5
- region 5 block 2664 (Reclaimable): 10 pages; buffer_head slab 4; xarray / radix tree nodes 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; dentry slab 1 — comms dd:4, jbd2/vda-8:3, bash:2
- region 5 block 2665 (Reclaimable): 29 pages; ext4 inode slab 16; xarray / radix tree nodes 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; buffer_head slab 2; block I/O (bio, request, mempool) 2; jbd2 journal structures 1; dentry slab 1 — comms bash:12, rm:10, as:4
- region 5 block 2822 (Reclaimable): 29 pages; dentry slab 9; jbd2 journal structures 8; buffer_head slab 6; ext4 other (extent status, mballoc prealloc, jinode, xattr) 6 — comms rm:6, bash:6, jbd2/vda-8:4
- region 5 block 2876 (Unmovable): 3 pages; task: vma / maple tree slab 2; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:3
- region 5 block 2931 (Reclaimable): 43 pages; ext4 inode slab 16; ext4 other (extent status, mballoc prealloc, jinode, xattr) 9; jbd2 journal structures 6; buffer_head slab 5; dentry slab 5; block I/O (bio, request, mempool) 1; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1 — comms rm:19, bash:16, stress-ng-pthre:3
- region 5 block 2962 (Unmovable): 106 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 45; buffer_head slab 16; block I/O (bio, request, mempool) 10; task: SVE state 8; bdev page cache: ext4 inode table (__getblk_slow) 6; vmap_area slab (vmalloc bookkeeping) 4; task: vma / maple tree slab 4; page_owner stackdepot (observer) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; vfs other (files, mounts, names, pipes, epoll) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:29, bash:20, stress-ng-fork:17
- region 5 block 2963 (Unmovable): 21 pages; buffer_head slab 16; kmalloc other (unknown caller) 4; vmap_area slab (vmalloc bookkeeping) 1 — comms bash:8, dd:8, stress-ng-pthre:5
- region 5 block 2991 (Unmovable): 9 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; task: vma / maple tree slab 1 — comms stress-ng-pthre:8, stress-ng-fork:1
- region 6 block 3190 (Unmovable): 46 pages; task: SVE state 16; task: task_struct/mm/signal/files/cred slab (copy_process) 10; block I/O (bio, request, mempool) 8; page_owner stackdepot (observer) 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; task: vma / maple tree slab 2; vmap_area slab (vmalloc bookkeeping) 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1; bdev page cache: ext4 inode table (__getblk_slow) 1 — comms stress-ng-pthre:29, kworker/u32:3:8, bash:4
- region 6 block 3191 (Unmovable): 14 pages; block I/O (bio, request, mempool) 8; page_owner stackdepot (observer) 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; vmap_area slab (vmalloc bookkeeping) 1 — comms kworker/u32:4:8, xargs:4, bash:1
- region 6 block 3214 (Unmovable): 55 pages; page_owner stackdepot (observer) 8; task: SVE state 8; bdev page cache: ext4 inode table (__getblk_slow) 6; vmalloc page tables (kernel PTEs for vmap areas, permanent) 6; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 6; task: task_struct/mm/signal/files/cred slab (copy_process) 5; buffer_head slab 4; task: vma / maple tree slab 4; block I/O (bio, request, mempool) 3; vmap_area slab (vmalloc bookkeeping) 2; vfs other (files, mounts, names, pipes, epoll) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:20, sync:6, stress-ng-fork:5
- region 6 block 3215 (Unmovable): 54 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 25; buffer_head slab 8; block I/O (bio, request, mempool) 8; page_owner stackdepot (observer) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; bdev page cache: ext4 inode table (__getblk_slow) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; task: page tables 1; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:25, dd:8, kworker/u32:1:8
- region 6 block 3240 (Unmovable): 14 pages; task: SVE state 8; task: task_struct/mm/signal/files/cred slab (copy_process) 4; task: vma / maple tree slab 1; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:13, stress-ng-fork:1
- region 6 block 3384 (Unmovable): 5 pages; vmap_area slab (vmalloc bookkeeping) 3; bdev page cache: ext4 inode table (__getblk_slow) 1; kmalloc other (unknown caller) 1 — comms stress-ng-pthre:3, sleep:1, stress-ng-vm:1
- region 6 block 3414 (Unmovable): 4 pages; bdev page cache: ext4 inode table (__getblk_slow) 2; vmap_area slab (vmalloc bookkeeping) 2 — comms sleep:2, stress-ng-pthre:2
- region 6 block 3440 (Unmovable): 18 pages; task: SVE state 8; page_owner stackdepot (observer) 4; vmap_area slab (vmalloc bookkeeping) 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; task: vma / maple tree slab 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1 — comms stress-ng-pthre:15, bash:1, stress-ng-fork:1
- region 6 block 3441 (Unmovable): 11 pages; page_owner stackdepot (observer) 4; task: task_struct/mm/signal/files/cred slab (copy_process) 3; bdev page cache: ext4 inode table (__getblk_slow) 2; vmap_area slab (vmalloc bookkeeping) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms bash:5, stress-ng-pthre:4, python3:1
- region 6 block 3540 (Unmovable): 27 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; proc inodes / proc 4; task: vma / maple tree slab 4; xarray / radix tree nodes 4; buffer_head slab 3; bdev page cache: ext4 directory blocks (__getblk_slow) 1; vmap_area slab (vmalloc bookkeeping) 1; jbd2 journal structures 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:9, collect2:8, pgrep:4
- region 6 block 3541 (Reclaimable): 19 pages; proc inodes / proc 8; xarray / radix tree nodes 4; jbd2 journal structures 3; buffer_head slab 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; nsfs / pidfs stashed inodes and dentries 1 — comms stress-ng-pthre:8, ps:4, bash:3
- region 6 block 3564 (Unmovable): 2 pages; task: vma / maple tree slab 1; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-fork:1, stress-ng-pthre:1
- region 6 block 3565 (Unmovable): 42 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 10; network (sk, skb, sockets, page_pool, netlink) 8; workqueue / RCU / kthread 8; bdev page cache: ext4 inode table (__getblk_slow) 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; task: vma / maple tree slab 3; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vmap_area slab (vmalloc bookkeeping) 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1 — comms stress-ng-pthre:11, sshd-session:8, kworker/1:1:8
- region 7 block 3734 (Reclaimable): 36 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 16; ext4 inode slab 8; xarray / radix tree nodes 8; buffer_head slab 2; dentry slab 1; jbd2 journal structures 1 — comms stat:24, jbd2/vda-8:6, stress-ng-pthre:5
- region 7 block 3735 (Reclaimable): 8 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 8 — comms stat:8
- region 7 block 3740 (Unmovable): 26 pages; task: SVE state 8; vmap_area slab (vmalloc bookkeeping) 4; task: task_struct/mm/signal/files/cred slab (copy_process) 3; dentry slab 2; task: vma / maple tree slab 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1; vfs other (files, mounts, names, pipes, epoll) 1; bdev page cache: ext4 inode table (__getblk_slow) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; boot/static (hashes, btf, bpf pack, cma, its, mempool init, ring buffer, probes) 1 — comms stress-ng-pthre:15, stress-ng-fork:3, sync:2
- region 7 block 3741 (Unmovable): 30 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 12; block I/O (bio, request, mempool) 8; bdev page cache: ext4 inode table (__getblk_slow) 3; vmap_area slab (vmalloc bookkeeping) 3; kmalloc other (unknown caller) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2 — comms stress-ng-pthre:8, collect2:8, kworker/u32:3:8
- region 7 block 3746 (Unmovable): 18 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; block I/O (bio, request, mempool) 8; task: vma / maple tree slab 1; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-fork:9, kworker/u32:3:8, stress-ng-pthre:1
- region 7 block 3780 (Unmovable): 55 pages; block I/O (bio, request, mempool) 10; task: task_struct/mm/signal/files/cred slab (copy_process) 8; task: SVE state 8; bdev page cache: ext4 inode table (__getblk_slow) 6; task: vma / maple tree slab 4; workqueue / RCU / kthread 4; page_owner stackdepot (observer) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; vmap_area slab (vmalloc bookkeeping) 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; kmalloc other (unknown caller) 1; vfs other (files, mounts, names, pipes, epoll) 1 — comms stress-ng-pthre:28, kworker/u32:4:8, python3:4
- region 7 block 3781 (Unmovable): 37 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 13; task: vma / maple tree slab 6; buffer_head slab 4; other inode slab (debugfs, tracefs, shmem, sock, pipe) 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; bdev page cache: ext4 inode table (__getblk_slow) 2; vmap_area slab (vmalloc bookkeeping) 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1; task: page tables 1 — comms stress-ng-pthre:10, collect2:8, stress-ng-fork:4
- region 7 block 3782 (Unmovable): 51 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 14; page_owner stackdepot (observer) 8; bdev page cache: ext4 inode table (__getblk_slow) 7; vmap_area slab (vmalloc bookkeeping) 5; vmalloc page tables (kernel PTEs for vmap areas, permanent) 5; ext4 other (extent status, mballoc prealloc, jinode, xattr) 5; task: vma / maple tree slab 2; block I/O (bio, request, mempool) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 1; vfs other (files, mounts, names, pipes, epoll) 1; dentry slab 1 — comms stress-ng-pthre:20, bash:11, stress-ng-fork:6
- region 7 block 3783 (Unmovable): 47 pages; block I/O (bio, request, mempool) 10; task: task_struct/mm/signal/files/cred slab (copy_process) 8; jbd2 journal structures 8; task: vma / maple tree slab 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; page_owner stackdepot (observer) 4; vmap_area slab (vmalloc bookkeeping) 3; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; vfs other (files, mounts, names, pipes, epoll) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 1 — comms stress-ng-pthre:18, kworker/u32:3:8, kworker/u32:0:8
- region 7 block 3790 (Reclaimable): 26 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 9; buffer_head slab 5; xarray / radix tree nodes 4; dentry slab 3; jbd2 journal structures 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2 — comms stat:8, bash:8, stress-ng-fork:4
- region 7 block 3791 (Reclaimable): 71 pages; ext4 inode slab 32; ext4 other (extent status, mballoc prealloc, jinode, xattr) 7; buffer_head slab 7; jbd2 journal structures 6; other inode slab (debugfs, tracefs, shmem, sock, pipe) 6; dentry slab 5; xarray / radix tree nodes 4; proc inodes / proc 4 — comms rm:30, bash:12, stat:8
- region 7 block 3796 (Reclaimable): 44 pages; ext4 inode slab 16; other inode slab (debugfs, tracefs, shmem, sock, pipe) 6; ext4 other (extent status, mballoc prealloc, jinode, xattr) 6; buffer_head slab 5; xarray / radix tree nodes 4; proc inodes / proc 4; dentry slab 2; jbd2 journal structures 1 — comms cat:16, bash:7, jbd2/vda-8:5
- region 7 block 3797 (Reclaimable): 30 pages; buffer_head slab 8; proc inodes / proc 8; ext4 other (extent status, mballoc prealloc, jinode, xattr) 4; xarray / radix tree nodes 4; dentry slab 3; jbd2 journal structures 2; block I/O (bio, request, mempool) 1 — comms stress-ng-pthre:9, bash:8, jbd2/vda-8:8
- region 7 block 3816 (Unmovable): 49 pages; task: SVE state 16; buffer_head slab 8; bdev page cache: ext4 inode table (__getblk_slow) 7; vmalloc page tables (kernel PTEs for vmap areas, permanent) 6; page_owner stackdepot (observer) 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 4; vmap_area slab (vmalloc bookkeeping) 1; task: vma / maple tree slab 1; dentry slab 1; vfs other (files, mounts, names, pipes, epoll) 1 — comms stress-ng-pthre:27, dd:8, bash:5
- region 7 block 3817 (Unmovable): 61 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 9; buffer_head slab 8; block I/O (bio, request, mempool) 8; task: SVE state 8; page_owner stackdepot (observer) 8; network (sk, skb, sockets, page_pool, netlink) 8; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; task: vma / maple tree slab 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; bdev page cache: ext4 inode table (__getblk_slow) 1; dentry slab 1 — comms stress-ng-pthre:20, sshd-session:12, dd:8
- region 7 block 3828 (Unmovable): 33 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; vmalloc page tables (kernel PTEs for vmap areas, permanent) 6; vmap_area slab (vmalloc bookkeeping) 5; task: vma / maple tree slab 5; page_owner stackdepot (observer) 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; task: page tables 1; bdev page cache: ext4 inode table (__getblk_slow) 1 — comms stress-ng-pthre:23, ld:4, sync:2
- region 7 block 3829 (Unmovable): 45 pages; proc inodes / proc 8; page_owner stackdepot (observer) 8; network (sk, skb, sockets, page_pool, netlink) 8; task: task_struct/mm/signal/files/cred slab (copy_process) 8; bdev page cache: ext4 inode table (__getblk_slow) 4; vmap_area slab (vmalloc bookkeeping) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; task: vma / maple tree slab 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:14, 9:8, stat:8
- region 7 block 3846 (Unmovable): 5 pages; task: page tables 2; vmap_area slab (vmalloc bookkeeping) 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms stress-ng-pthre:3, sshd-session:1, gzip:1
- region 7 block 3847 (Unmovable): 29 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 16; task: SVE state 8; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; task: vma / maple tree slab 1; bdev page cache: ext4 inode table (__getblk_slow) 1; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:25, sync:2, stress-ng-fork:1
- region 7 block 3852 (Reclaimable): 4 pages; buffer_head slab 2; block I/O (bio, request, mempool) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms bash:3, cat:1
- region 7 block 3853 (Reclaimable): 43 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 17; proc inodes / proc 8; ext4 inode slab 8; buffer_head slab 4; dentry slab 3; jbd2 journal structures 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stat:17, stress-ng-pthre:9, cat:8
- region 8 block 4108 (Unmovable): 19 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; task: vma / maple tree slab 6; bdev page cache: ext4 inode table (__getblk_slow) 3; bdev page cache: ext4 directory blocks (__getblk_slow) 1; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:11, stress-ng-fork:4, bash:3
- region 8 block 4109 (Unmovable): 3 pages; proc inodes / proc 1; bdev page cache: ext4 inode table (__getblk_slow) 1; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:2, sleep:1
- region 8 block 4124 (Unmovable): 47 pages; task: SVE state 24; task: task_struct/mm/signal/files/cred slab (copy_process) 12; kmalloc other (unknown caller) 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vmap_area slab (vmalloc bookkeeping) 2; bdev page cache: ext4 inode table (__getblk_slow) 2; task: vma / maple tree slab 1 — comms stress-ng-pthre:38, stress-ng-fork:5, sync:2
- region 8 block 4125 (Unmovable): 44 pages; page_owner stackdepot (observer) 12; task: task_struct/mm/signal/files/cred slab (copy_process) 8; block I/O (bio, request, mempool) 8; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 6; bdev page cache: ext4 inode table (__getblk_slow) 4; vmap_area slab (vmalloc bookkeeping) 3; task: vma / maple tree slab 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms stress-ng-pthre:12, kworker/u32:3:8, sync:6
- region 8 block 4330 (Unmovable): 5 pages; kmalloc other (unknown caller) 4; task: task_struct/mm/signal/files/cred slab (copy_process) 1 — comms stress-ng-pthre:4, stress-ng-fork:1

| category | site (first 3 frames) | pages in new blocks | blocks |
|---|---|---|---|
| task: task_struct/mm/signal/files/cred slab (copy_process) | `copy_process <- kernel_clone <- __do_sys_clone3` | 202 | 21 |
| task: SVE state | `sve_alloc <- do_sve_acc <- el0_sve_acc` | 136 | 12 |
| ext4 inode slab | `ext4_alloc_inode <- alloc_inode <- iget_locked` | 96 | 7 |
| page_owner stackdepot (observer) | `register_dummy_stack <- init_page_owner <- page_ext_init` | 96 | 17 |
| bdev page cache: ext4 inode table (__getblk_slow) | `filemap_alloc_folio_noprof.part.0 <- __filemap_get_folio_mpol <- __getblk_slow` | 84 | 24 |
| vmap_area slab (vmalloc bookkeeping) | `alloc_vmap_area <- __get_vm_area_node <- copy_process` | 74 | 34 |
| block I/O (bio, request, mempool) | `bio_alloc_bioset <- ext4_bio_write_folio <- mpage_submit_folio` | 74 | 10 |
| buffer_head slab | `alloc_slab_obj_exts <- __memcg_slab_post_alloc_hook <- alloc_buffer_head` | 68 | 8 |
| other inode slab (debugfs, tracefs, shmem, sock, pipe) | `sock_alloc_inode <- alloc_inode <- sock_alloc` | 56 | 5 |
| vmalloc page tables (kernel PTEs for vmap areas, permanent) | `__pte_alloc_kernel <- vmap_small_pages_range_noflush <- __vmap_pages_range_noflush` | 53 | 17 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `copy_process <- kernel_clone <- __do_sys_clone` | 52 | 6 |
| buffer_head slab | `alloc_buffer_head <- create_empty_buffers <- ext4_block_write_begin` | 48 | 16 |
| proc inodes / proc | `alloc_inode <- path_from_stashed <- ns_get_path` | 48 | 9 |
| bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) | `bio_alloc_bioset <- __bh_submit <- __block_write_full_folio` | 42 | 14 |
| xarray / radix tree nodes | `xas_alloc <- xas_create <- xas_store` | 36 | 7 |
| task: vma / maple tree slab | `vm_area_dup <- dup_mmap <- copy_process` | 35 | 18 |
| buffer_head slab | `alloc_buffer_head <- jbd2_journal_write_metadata_buffer <- jbd2_journal_commit_transaction` | 28 | 14 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `alloc_pid <- copy_process <- kernel_clone` | 22 | 7 |
| dentry slab | `__d_alloc <- d_alloc_anon <- path_from_stashed` | 21 | 12 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `ext4_inode_attach_jinode <- ext4_file_open <- do_dentry_open` | 21 | 14 |
| xarray / radix tree nodes | `radix_tree_node_alloc.constprop.0 <- idr_get_free <- idr_alloc_u32` | 20 | 5 |
| jbd2 journal structures | `jbd2_journal_add_journal_head <- jbd2_journal_get_create_access <- __ext4_journal_get_create_access` | 19 | 10 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `ext4_free_blocks <- ext4_ext_remove_space <- ext4_ext_truncate` | 19 | 10 |
| dentry slab | `__d_alloc <- d_alloc <- lookup_one_qstr_excl` | 18 | 9 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `__es_insert_extent <- ext4_es_insert_delayed_extent <- ext4_da_get_block_prep` | 17 | 8 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `ext4_mb_new_blocks <- ext4_ext_map_blocks <- ext4_map_create_blocks` | 17 | 3 |
| jbd2 journal structures | `jbd2__journal_start <- __ext4_journal_start_sb <- ext4_do_writepages` | 16 | 10 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `dup_fd <- copy_process <- kernel_clone` | 16 | 3 |
| task: vma / maple tree slab | `__alloc_empty_sheaf <- __kfree_rcu_sheaf <- kvfree_call_rcu` | 16 | 4 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `futex_hash_allocate <- futex_hash_allocate_default <- copy_process` | 16 | 2 |

## `s6-killnew`: 55039 non-movable pages in 200 blocks, 6 regions (Δ vs `s5-idle6m`: -49 pages, +0 blocks)

Per region (pages / blocks; new blocks = non-movable here, clean in `s0-boot`):

| region | `s0-boot` pages / blocks | `s6-killnew` pages / blocks | new blocks |
|---|---|---|---|
| 3 | 512 / 1 | 512 / 1 | 0 |
| 4 | 54412 / 145 | 52975 / 150 | 6 |
| 5 | 0 / 0 | 371 / 10 | 10 |
| 6 | 0 / 0 | 309 / 13 | 13 |
| 7 | 0 / 0 | 761 / 21 | 21 |
| 8 | 0 / 0 | 111 / 5 | 5 |

55 new blocks in regions {4: 6, 5: 10, 6: 13, 7: 21, 8: 5}; 1 reference blocks now clean.

| site category | pages `s0-boot` | pages `s6-killnew` | Δ vs `s5-idle6m` | pages in new blocks | new blocks touched | regions | top comms in new blocks (pages) |
|---|---|---|---|---|---|---|---|
| task: task_struct/mm/signal/files/cred slab (copy_process) | 1250 | 1974 | -24 | 313 | 27 | 5 | stress-ng-pthre:200, stress-ng-fork:61, collect2:40 |
| buffer_head slab | 1064 | 397 | -8 | 141 | 25 | 4 | bash:62, dd:52, jbd2/vda-8:25 |
| task: SVE state | 8 | 320 | +0 | 136 | 12 | 4 | stress-ng-pthre:136 |
| bdev page cache: ext4 inode table (__getblk_slow) | 720 | 500 | -3 | 105 | 29 | 5 | python3:51, bash:31, sleep:23 |
| ext4 inode slab | 266 | 298 | +0 | 104 | 7 | 3 | rm:48, cat:32, stat:16 |
| block I/O (bio, request, mempool) | 399 | 536 | +0 | 103 | 20 | 5 | kworker/u32:3:43, kworker/u32:4:24, cat:10 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | 32 | 218 | +0 | 103 | 32 | 4 | bash:60, rm:19, kworker/u32:3:12 |
| page_owner stackdepot (observer) | 37014 | 37239 | +0 | 96 | 17 | 5 | stress-ng-vm:12, bash:12, stress-ng-pthre:12 |
| vmap_area slab (vmalloc bookkeeping) | 61 | 333 | +0 | 82 | 35 | 5 | stress-ng-pthre:78, stress-ng-fork:2, gcc:1 |
| other inode slab (debugfs, tracefs, shmem, sock, pipe) | 531 | 639 | +0 | 81 | 11 | 3 | stat:56, bash:9, mkdir:8 |
| task: vma / maple tree slab | 280 | 454 | -7 | 66 | 24 | 5 | stress-ng-fork:33, stress-ng-pthre:32, ld:1 |
| proc inodes / proc | 283 | 357 | +0 | 65 | 12 | 4 | stress-ng-pthre:49, 9:8, pgrep:4 |
| jbd2 journal structures | 33 | 121 | +0 | 58 | 16 | 4 | bash:13, kworker/u32:0:11, rm:11 |
| dentry slab | 928 | 558 | -1 | 56 | 20 | 5 | stress-ng-pthre:21, rm:18, apt-get:5 |
| xarray / radix tree nodes | 300 | 288 | +0 | 56 | 11 | 4 | stress-ng-pthre:12, jbd2/vda-8:12, cc1:8 |
| vmalloc page tables (kernel PTEs for vmap areas, permanent) | 6 | 223 | +0 | 53 | 17 | 4 | stress-ng-pthre:53 |
| bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) | 283 | 223 | +0 | 42 | 14 | 4 | sync:42 |
| kmalloc other (unknown caller) | 658 | 710 | +0 | 16 | 6 | 4 | stress-ng-pthre:14, stress-ng-vm:2 |
| network (sk, skb, sockets, page_pool, netlink) | 438 | 458 | +0 | 16 | 2 | 1 | sshd-session:8, stat:8 |
| workqueue / RCU / kthread | 60 | 107 | +0 | 12 | 2 | 2 | kworker/1:1:8, stress-ng-pthre:4 |
| vfs other (files, mounts, names, pipes, epoll) | 169 | 196 | -1 | 8 | 6 | 3 | ld:3, gcc:3, find:2 |
| bdev page cache: ext4 directory blocks (__getblk_slow) | 171 | 41 | -3 | 8 | 6 | 3 | python3:7, bash:1 |
| exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) | 233 | 268 | -4 | 5 | 5 | 3 | stress-ng-pthre:2, sshd-session:1, systemd-journal:1 |
| task: page tables | 48 | 48 | +2 | 3 | 3 | 2 | sshd-session:3 |
| boot/static (hashes, btf, bpf pack, cma, its, mempool init, ring buffer, probes) | 6184 | 6182 | +0 | 1 | 1 | 1 | bash:1 |
| nsfs / pidfs stashed inodes and dentries | 8 | 9 | +0 | 1 | 1 | 1 | stat:1 |
| kernfs/sysfs/cgroup (node, inode) | 2601 | 1627 | +0 | 0 | 0 | 0 |  |
| percpu chunks | 340 | 340 | +0 | 0 | 0 | 0 |  |
| memcg slab obj_ext | 81 | 136 | +0 | 0 | 0 | 0 |  |
| vmalloc other | 129 | 129 | +0 | 0 | 0 | 0 |  |
| other | 90 | 90 | +0 | 0 | 0 | 0 |  |
| tracing / ftrace / tracefs | 18 | 18 | +0 | 0 | 0 | 0 |  |
| bdev page cache: ext4 bitmaps / group desc / extents (__getblk_slow) | 2 | 2 | +0 | 0 | 0 | 0 |  |
| ext4 buddy cache (ext4_mb_init_group) | 236 | 0 | +0 | 0 | 0 | 0 |  |

New blocks whose only non-movable content is one category: other inode slab (debugfs, tracefs, shmem, sock, pipe): 1

Greedy: categories whose removal cleans the most remaining new blocks (ZONE_NORMAL = regions ≥ 4):

| step | remove category | new blocks cleaned | new blocks left | ZONE_NORMAL regions still tainted by new blocks | left per region |
|---|---|---|---|---|---|
| 1 | other inode slab (debugfs, tracefs, shmem, sock, pipe) | 1 | 54 | 5 | 4:6,5:10,6:13,7:20,8:5 |

Blocks left need several categories at once: {block I/O (bio, request, mempool), buffer_head slab, dentry slab, ext4 other (extent status, mballoc prealloc, jinode, xattr), jbd2 journal structures, proc inodes / proc} ×2; {buffer_head slab, dentry slab, ext4 inode slab, ext4 other (extent status, mballoc prealloc, jinode, xattr), jbd2 journal structures, proc inodes / proc, xarray / radix tree nodes} ×2; {buffer_head slab, dentry slab, ext4 other (extent status, mballoc prealloc, jinode, xattr), jbd2 journal structures} ×1; {boot/static (hashes, btf, bpf pack, cma, its, mempool init, ring buffer, probes), vmalloc page tables (kernel PTEs for vmap areas, permanent), vmap_area slab (vmalloc bookkeeping)} ×1; {bdev page cache: ext4 inode table (__getblk_slow), bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk), task: SVE state, task: task_struct/mm/signal/files/cred slab (copy_process), task: vma / maple tree slab, vmap_area slab (vmalloc bookkeeping)} ×1; {block I/O (bio, request, mempool), buffer_head slab, ext4 other (extent status, mballoc prealloc, jinode, xattr)} ×1

New blocks in ZONE_NORMAL (block: pages, categories):

- region 4 block 2323 (Reclaimable): 47 pages; xarray / radix tree nodes 12; proc inodes / proc 8; ext4 inode slab 8; buffer_head slab 7; dentry slab 4; jbd2 journal structures 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; block I/O (bio, request, mempool) 2 — comms stress-ng-pthre:11, cat:10, bash:9
- region 4 block 2424 (Reclaimable): 38 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 16; buffer_head slab 9; dentry slab 5; proc inodes / proc 4; block I/O (bio, request, mempool) 2; jbd2 journal structures 2 — comms bash:19, stress-ng-pthre:7, mkdir:5
- region 4 block 2476 (Unmovable): 30 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 16; page_owner stackdepot (observer) 8; bdev page cache: ext4 inode table (__getblk_slow) 2; vmap_area slab (vmalloc bookkeeping) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; dentry slab 1 — comms stress-ng-pthre:10, collect2:8, stat:4
- region 4 block 2477 (Unmovable): 11 pages; jbd2 journal structures 8; task: vma / maple tree slab 1; bdev page cache: ext4 inode table (__getblk_slow) 1; vmap_area slab (vmalloc bookkeeping) 1 — comms rm:8, ld:1, python3:1
- region 4 block 2486 (Reclaimable): 27 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 7; dentry slab 6; buffer_head slab 4; proc inodes / proc 4; jbd2 journal structures 3; other inode slab (debugfs, tracefs, shmem, sock, pipe) 2; block I/O (bio, request, mempool) 1 — comms rm:8, stress-ng-pthre:7, bash:6
- region 4 block 2487 (Reclaimable): 25 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 8; ext4 other (extent status, mballoc prealloc, jinode, xattr) 6; xarray / radix tree nodes 4; proc inodes / proc 4; buffer_head slab 2; dentry slab 1 — comms kworker/u32:3:8, stat:8, stress-ng-pthre:4
- region 5 block 2600 (Unmovable): 79 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 30; task: SVE state 16; vmalloc page tables (kernel PTEs for vmap areas, permanent) 8; vmap_area slab (vmalloc bookkeeping) 8; bdev page cache: ext4 inode table (__getblk_slow) 6; other inode slab (debugfs, tracefs, shmem, sock, pipe) 4; buffer_head slab 4; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1 — comms stress-ng-pthre:53, stress-ng-fork:10, python3:5
- region 5 block 2601 (Unmovable): 44 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 13; task: vma / maple tree slab 10; vmap_area slab (vmalloc bookkeeping) 6; bdev page cache: ext4 inode table (__getblk_slow) 5; page_owner stackdepot (observer) 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; block I/O (bio, request, mempool) 2; vfs other (files, mounts, names, pipes, epoll) 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1 — comms stress-ng-pthre:20, systemd-journal:5, stress-ng-fork:5
- region 5 block 2664 (Reclaimable): 9 pages; xarray / radix tree nodes 4; buffer_head slab 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; dentry slab 1 — comms dd:4, bash:2, jbd2/vda-8:2
- region 5 block 2665 (Reclaimable): 29 pages; ext4 inode slab 16; xarray / radix tree nodes 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; buffer_head slab 2; block I/O (bio, request, mempool) 2; jbd2 journal structures 1; dentry slab 1 — comms bash:12, rm:10, as:4
- region 5 block 2822 (Reclaimable): 29 pages; dentry slab 9; jbd2 journal structures 8; buffer_head slab 6; ext4 other (extent status, mballoc prealloc, jinode, xattr) 6 — comms rm:6, bash:6, jbd2/vda-8:4
- region 5 block 2876 (Unmovable): 4 pages; task: vma / maple tree slab 2; vmap_area slab (vmalloc bookkeeping) 1; bdev page cache: ext4 inode table (__getblk_slow) 1 — comms stress-ng-pthre:3, bash:1
- region 5 block 2931 (Reclaimable): 43 pages; ext4 inode slab 16; ext4 other (extent status, mballoc prealloc, jinode, xattr) 9; jbd2 journal structures 6; buffer_head slab 5; dentry slab 5; block I/O (bio, request, mempool) 1; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1 — comms rm:19, bash:16, stress-ng-pthre:3
- region 5 block 2962 (Unmovable): 103 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 45; buffer_head slab 16; block I/O (bio, request, mempool) 10; task: SVE state 8; bdev page cache: ext4 inode table (__getblk_slow) 6; vmap_area slab (vmalloc bookkeeping) 4; task: vma / maple tree slab 4; page_owner stackdepot (observer) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vfs other (files, mounts, names, pipes, epoll) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:29, bash:21, stress-ng-fork:17
- region 5 block 2963 (Unmovable): 22 pages; buffer_head slab 16; kmalloc other (unknown caller) 4; bdev page cache: ext4 inode table (__getblk_slow) 1; vmap_area slab (vmalloc bookkeeping) 1 — comms bash:8, dd:8, stress-ng-pthre:5
- region 5 block 2991 (Unmovable): 9 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; task: vma / maple tree slab 1 — comms stress-ng-pthre:8, stress-ng-fork:1
- region 6 block 3190 (Unmovable): 44 pages; task: SVE state 16; task: task_struct/mm/signal/files/cred slab (copy_process) 10; block I/O (bio, request, mempool) 8; page_owner stackdepot (observer) 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vmap_area slab (vmalloc bookkeeping) 2; dentry slab 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms stress-ng-pthre:27, kworker/u32:3:8, bash:4
- region 6 block 3191 (Unmovable): 15 pages; block I/O (bio, request, mempool) 8; page_owner stackdepot (observer) 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1; vmap_area slab (vmalloc bookkeeping) 1 — comms kworker/u32:4:8, xargs:4, bash:1
- region 6 block 3214 (Unmovable): 56 pages; page_owner stackdepot (observer) 8; task: SVE state 8; vmalloc page tables (kernel PTEs for vmap areas, permanent) 6; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 6; task: task_struct/mm/signal/files/cred slab (copy_process) 5; bdev page cache: ext4 inode table (__getblk_slow) 5; buffer_head slab 4; task: vma / maple tree slab 4; block I/O (bio, request, mempool) 3; vmap_area slab (vmalloc bookkeeping) 2; vfs other (files, mounts, names, pipes, epoll) 2; task: page tables 1; dentry slab 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:20, sync:6, stress-ng-fork:5
- region 6 block 3215 (Unmovable): 54 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 25; buffer_head slab 8; block I/O (bio, request, mempool) 8; page_owner stackdepot (observer) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; bdev page cache: ext4 inode table (__getblk_slow) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vmap_area slab (vmalloc bookkeeping) 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1 — comms stress-ng-pthre:25, dd:8, kworker/u32:1:8
- region 6 block 3240 (Unmovable): 13 pages; task: SVE state 8; task: task_struct/mm/signal/files/cred slab (copy_process) 4; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:13
- region 6 block 3384 (Unmovable): 6 pages; vmap_area slab (vmalloc bookkeeping) 3; bdev page cache: ext4 inode table (__getblk_slow) 2; kmalloc other (unknown caller) 1 — comms stress-ng-pthre:3, stress-ng-vm:1, python3:1
- region 6 block 3414 (Unmovable): 4 pages; bdev page cache: ext4 inode table (__getblk_slow) 2; vmap_area slab (vmalloc bookkeeping) 2 — comms bash:2, stress-ng-pthre:2
- region 6 block 3440 (Unmovable): 21 pages; task: SVE state 8; bdev page cache: ext4 inode table (__getblk_slow) 4; page_owner stackdepot (observer) 4; vmap_area slab (vmalloc bookkeeping) 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; task: vma / maple tree slab 1 — comms stress-ng-pthre:15, python3:3, bash:1
- region 6 block 3441 (Unmovable): 11 pages; page_owner stackdepot (observer) 4; task: task_struct/mm/signal/files/cred slab (copy_process) 3; bdev page cache: ext4 inode table (__getblk_slow) 2; vmap_area slab (vmalloc bookkeeping) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms bash:5, stress-ng-pthre:4, sleep:1
- region 6 block 3540 (Unmovable): 27 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; proc inodes / proc 4; xarray / radix tree nodes 4; bdev page cache: ext4 inode table (__getblk_slow) 3; buffer_head slab 3; task: vma / maple tree slab 2; vmap_area slab (vmalloc bookkeeping) 1; jbd2 journal structures 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms collect2:8, stress-ng-pthre:7, pgrep:4
- region 6 block 3541 (Reclaimable): 19 pages; proc inodes / proc 8; xarray / radix tree nodes 4; jbd2 journal structures 3; buffer_head slab 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; nsfs / pidfs stashed inodes and dentries 1 — comms stress-ng-pthre:8, ps:4, bash:3
- region 6 block 3564 (Unmovable): 3 pages; bdev page cache: ext4 directory blocks (__getblk_slow) 1; task: vma / maple tree slab 1; vmap_area slab (vmalloc bookkeeping) 1 — comms python3:1, stress-ng-fork:1, stress-ng-pthre:1
- region 6 block 3565 (Unmovable): 36 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 10; workqueue / RCU / kthread 8; bdev page cache: ext4 inode table (__getblk_slow) 6; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; task: vma / maple tree slab 3; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vmap_area slab (vmalloc bookkeeping) 1; dentry slab 1 — comms stress-ng-pthre:11, kworker/1:1:8, stress-ng-fork:5
- region 7 block 3734 (Reclaimable): 36 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 16; ext4 inode slab 8; xarray / radix tree nodes 8; buffer_head slab 2; dentry slab 1; jbd2 journal structures 1 — comms stat:24, jbd2/vda-8:6, stress-ng-pthre:5
- region 7 block 3735 (Reclaimable): 8 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 8 — comms stat:8
- region 7 block 3740 (Unmovable): 29 pages; task: SVE state 8; bdev page cache: ext4 inode table (__getblk_slow) 6; vmap_area slab (vmalloc bookkeeping) 4; task: task_struct/mm/signal/files/cred slab (copy_process) 3; task: vma / maple tree slab 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1; vfs other (files, mounts, names, pipes, epoll) 1; task: page tables 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:15, bash:4, stress-ng-fork:3
- region 7 block 3741 (Unmovable): 31 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 12; block I/O (bio, request, mempool) 8; bdev page cache: ext4 inode table (__getblk_slow) 4; vmap_area slab (vmalloc bookkeeping) 3; kmalloc other (unknown caller) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2 — comms stress-ng-pthre:8, collect2:8, kworker/u32:3:8
- region 7 block 3746 (Unmovable): 19 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; block I/O (bio, request, mempool) 8; task: vma / maple tree slab 1; bdev page cache: ext4 inode table (__getblk_slow) 1; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-fork:9, kworker/u32:3:8, python3:1
- region 7 block 3780 (Unmovable): 54 pages; block I/O (bio, request, mempool) 10; task: task_struct/mm/signal/files/cred slab (copy_process) 8; task: SVE state 8; bdev page cache: ext4 inode table (__getblk_slow) 4; workqueue / RCU / kthread 4; page_owner stackdepot (observer) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; vmap_area slab (vmalloc bookkeeping) 3; task: vma / maple tree slab 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; bdev page cache: ext4 directory blocks (__getblk_slow) 2; kmalloc other (unknown caller) 1; vfs other (files, mounts, names, pipes, epoll) 1 — comms stress-ng-pthre:28, kworker/u32:4:8, python3:5
- region 7 block 3781 (Unmovable): 41 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 13; bdev page cache: ext4 inode table (__getblk_slow) 7; task: vma / maple tree slab 6; buffer_head slab 4; other inode slab (debugfs, tracefs, shmem, sock, pipe) 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; vmap_area slab (vmalloc bookkeeping) 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms stress-ng-pthre:10, collect2:8, stress-ng-fork:4
- region 7 block 3782 (Unmovable): 50 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 14; page_owner stackdepot (observer) 8; bdev page cache: ext4 inode table (__getblk_slow) 7; vmap_area slab (vmalloc bookkeeping) 5; vmalloc page tables (kernel PTEs for vmap areas, permanent) 5; ext4 other (extent status, mballoc prealloc, jinode, xattr) 5; task: vma / maple tree slab 2; block I/O (bio, request, mempool) 2; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1 — comms stress-ng-pthre:20, bash:13, stress-ng-fork:6
- region 7 block 3783 (Unmovable): 51 pages; block I/O (bio, request, mempool) 10; task: task_struct/mm/signal/files/cred slab (copy_process) 8; jbd2 journal structures 8; task: vma / maple tree slab 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; page_owner stackdepot (observer) 4; vmap_area slab (vmalloc bookkeeping) 3; bdev page cache: ext4 inode table (__getblk_slow) 3; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; dentry slab 2; vfs other (files, mounts, names, pipes, epoll) 2 — comms stress-ng-pthre:18, kworker/u32:3:8, kworker/u32:0:8
- region 7 block 3790 (Reclaimable): 25 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 9; buffer_head slab 4; xarray / radix tree nodes 4; dentry slab 3; jbd2 journal structures 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2 — comms stat:8, bash:7, stress-ng-fork:4
- region 7 block 3791 (Reclaimable): 70 pages; ext4 inode slab 32; ext4 other (extent status, mballoc prealloc, jinode, xattr) 7; buffer_head slab 6; jbd2 journal structures 6; other inode slab (debugfs, tracefs, shmem, sock, pipe) 6; dentry slab 5; xarray / radix tree nodes 4; proc inodes / proc 4 — comms rm:30, bash:12, stat:8
- region 7 block 3796 (Reclaimable): 44 pages; ext4 inode slab 16; other inode slab (debugfs, tracefs, shmem, sock, pipe) 6; ext4 other (extent status, mballoc prealloc, jinode, xattr) 6; buffer_head slab 5; xarray / radix tree nodes 4; proc inodes / proc 4; dentry slab 2; jbd2 journal structures 1 — comms cat:16, bash:7, jbd2/vda-8:5
- region 7 block 3797 (Reclaimable): 30 pages; buffer_head slab 8; proc inodes / proc 8; ext4 other (extent status, mballoc prealloc, jinode, xattr) 4; xarray / radix tree nodes 4; dentry slab 3; jbd2 journal structures 2; block I/O (bio, request, mempool) 1 — comms stress-ng-pthre:9, bash:8, jbd2/vda-8:8
- region 7 block 3816 (Unmovable): 47 pages; task: SVE state 16; buffer_head slab 8; bdev page cache: ext4 inode table (__getblk_slow) 7; vmalloc page tables (kernel PTEs for vmap areas, permanent) 6; page_owner stackdepot (observer) 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 4; vmap_area slab (vmalloc bookkeeping) 1; task: vma / maple tree slab 1 — comms stress-ng-pthre:27, dd:8, python3:5
- region 7 block 3817 (Unmovable): 60 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 9; buffer_head slab 8; block I/O (bio, request, mempool) 8; task: SVE state 8; page_owner stackdepot (observer) 8; network (sk, skb, sockets, page_pool, netlink) 8; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; task: vma / maple tree slab 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; bdev page cache: ext4 inode table (__getblk_slow) 1 — comms stress-ng-pthre:20, sshd-session:12, dd:8
- region 7 block 3828 (Unmovable): 39 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; vmalloc page tables (kernel PTEs for vmap areas, permanent) 6; vmap_area slab (vmalloc bookkeeping) 5; bdev page cache: ext4 inode table (__getblk_slow) 5; task: vma / maple tree slab 5; page_owner stackdepot (observer) 4; bdev page cache: ext4 directory blocks (__getblk_slow) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; task: page tables 1 — comms stress-ng-pthre:23, bash:4, python3:4
- region 7 block 3829 (Unmovable): 48 pages; bdev page cache: ext4 inode table (__getblk_slow) 8; proc inodes / proc 8; page_owner stackdepot (observer) 8; network (sk, skb, sockets, page_pool, netlink) 8; task: task_struct/mm/signal/files/cred slab (copy_process) 8; vmap_area slab (vmalloc bookkeeping) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; task: vma / maple tree slab 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:14, 9:8, stat:8
- region 7 block 3846 (Unmovable): 4 pages; vmap_area slab (vmalloc bookkeeping) 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1; boot/static (hashes, btf, bpf pack, cma, its, mempool init, ring buffer, probes) 1 — comms stress-ng-pthre:3, bash:1
- region 7 block 3847 (Unmovable): 29 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 16; task: SVE state 8; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; bdev page cache: ext4 inode table (__getblk_slow) 1; task: vma / maple tree slab 1; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:25, sync:2, python3:1
- region 7 block 3852 (Reclaimable): 4 pages; buffer_head slab 2; block I/O (bio, request, mempool) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms bash:3, cat:1
- region 7 block 3853 (Reclaimable): 42 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 17; proc inodes / proc 8; ext4 inode slab 8; dentry slab 3; buffer_head slab 3; jbd2 journal structures 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stat:17, stress-ng-pthre:9, cat:8
- region 8 block 4108 (Unmovable): 15 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; task: vma / maple tree slab 6; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:11, stress-ng-fork:4
- region 8 block 4109 (Unmovable): 2 pages; proc inodes / proc 1; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:2
- region 8 block 4124 (Unmovable): 47 pages; task: SVE state 24; task: task_struct/mm/signal/files/cred slab (copy_process) 12; kmalloc other (unknown caller) 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; bdev page cache: ext4 inode table (__getblk_slow) 2; vmap_area slab (vmalloc bookkeeping) 2; task: vma / maple tree slab 1 — comms stress-ng-pthre:38, stress-ng-fork:5, sync:2
- region 8 block 4125 (Unmovable): 42 pages; page_owner stackdepot (observer) 12; task: task_struct/mm/signal/files/cred slab (copy_process) 8; block I/O (bio, request, mempool) 8; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 6; vmap_area slab (vmalloc bookkeeping) 3; task: vma / maple tree slab 2; bdev page cache: ext4 inode table (__getblk_slow) 1; dentry slab 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms stress-ng-pthre:12, kworker/u32:3:8, sync:6
- region 8 block 4330 (Unmovable): 5 pages; kmalloc other (unknown caller) 4; task: task_struct/mm/signal/files/cred slab (copy_process) 1 — comms stress-ng-pthre:4, stress-ng-fork:1

| category | site (first 3 frames) | pages in new blocks | blocks |
|---|---|---|---|
| task: task_struct/mm/signal/files/cred slab (copy_process) | `copy_process <- kernel_clone <- __do_sys_clone3` | 202 | 21 |
| task: SVE state | `sve_alloc <- do_sve_acc <- el0_sve_acc` | 136 | 12 |
| bdev page cache: ext4 inode table (__getblk_slow) | `filemap_alloc_folio_noprof.part.0 <- __filemap_get_folio_mpol <- __getblk_slow` | 105 | 29 |
| ext4 inode slab | `ext4_alloc_inode <- alloc_inode <- iget_locked` | 96 | 7 |
| page_owner stackdepot (observer) | `register_dummy_stack <- init_page_owner <- page_ext_init` | 96 | 17 |
| vmap_area slab (vmalloc bookkeeping) | `alloc_vmap_area <- __get_vm_area_node <- copy_process` | 74 | 34 |
| block I/O (bio, request, mempool) | `bio_alloc_bioset <- ext4_bio_write_folio <- mpage_submit_folio` | 74 | 10 |
| buffer_head slab | `alloc_slab_obj_exts <- __memcg_slab_post_alloc_hook <- alloc_buffer_head` | 68 | 8 |
| other inode slab (debugfs, tracefs, shmem, sock, pipe) | `sock_alloc_inode <- alloc_inode <- sock_alloc` | 56 | 5 |
| vmalloc page tables (kernel PTEs for vmap areas, permanent) | `__pte_alloc_kernel <- vmap_small_pages_range_noflush <- __vmap_pages_range_noflush` | 53 | 17 |
| proc inodes / proc | `alloc_inode <- path_from_stashed <- ns_get_path` | 48 | 9 |
| buffer_head slab | `alloc_buffer_head <- create_empty_buffers <- ext4_block_write_begin` | 47 | 16 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `copy_process <- kernel_clone <- __do_sys_clone` | 44 | 6 |
| bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) | `bio_alloc_bioset <- __bh_submit <- __block_write_full_folio` | 42 | 14 |
| xarray / radix tree nodes | `xas_alloc <- xas_create <- xas_store` | 36 | 7 |
| task: vma / maple tree slab | `vm_area_dup <- dup_mmap <- copy_process` | 33 | 17 |
| buffer_head slab | `alloc_buffer_head <- jbd2_journal_write_metadata_buffer <- jbd2_journal_commit_transaction` | 25 | 14 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `alloc_pid <- copy_process <- kernel_clone` | 22 | 7 |
| dentry slab | `__d_alloc <- d_alloc_anon <- path_from_stashed` | 21 | 12 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `ext4_inode_attach_jinode <- ext4_file_open <- do_dentry_open` | 21 | 14 |
| xarray / radix tree nodes | `radix_tree_node_alloc.constprop.0 <- idr_get_free <- idr_alloc_u32` | 20 | 5 |
| jbd2 journal structures | `jbd2_journal_add_journal_head <- jbd2_journal_get_create_access <- __ext4_journal_get_create_access` | 19 | 10 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `ext4_free_blocks <- ext4_ext_remove_space <- ext4_ext_truncate` | 19 | 10 |
| dentry slab | `__d_alloc <- d_alloc <- lookup_one_qstr_excl` | 18 | 9 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `__es_insert_extent <- ext4_es_insert_delayed_extent <- ext4_da_get_block_prep` | 17 | 8 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `ext4_mb_new_blocks <- ext4_ext_map_blocks <- ext4_map_create_blocks` | 17 | 3 |
| jbd2 journal structures | `jbd2__journal_start <- __ext4_journal_start_sb <- ext4_do_writepages` | 16 | 10 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `dup_fd <- copy_process <- kernel_clone` | 16 | 3 |
| task: vma / maple tree slab | `__alloc_empty_sheaf <- __kfree_rcu_sheaf <- kvfree_call_rcu` | 16 | 4 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `futex_hash_allocate <- futex_hash_allocate_default <- copy_process` | 16 | 2 |

## `s7-pressure`: 55009 non-movable pages in 200 blocks, 6 regions (Δ vs `s6-killnew`: -30 pages, +0 blocks)

Per region (pages / blocks; new blocks = non-movable here, clean in `s0-boot`):

| region | `s0-boot` pages / blocks | `s7-pressure` pages / blocks | new blocks |
|---|---|---|---|
| 3 | 512 / 1 | 512 / 1 | 0 |
| 4 | 54412 / 145 | 52986 / 150 | 6 |
| 5 | 0 / 0 | 379 / 10 | 10 |
| 6 | 0 / 0 | 297 / 13 | 13 |
| 7 | 0 / 0 | 728 / 21 | 21 |
| 8 | 0 / 0 | 107 / 5 | 5 |

55 new blocks in regions {4: 6, 5: 10, 6: 13, 7: 21, 8: 5}; 1 reference blocks now clean.

| site category | pages `s0-boot` | pages `s7-pressure` | Δ vs `s6-killnew` | pages in new blocks | new blocks touched | regions | top comms in new blocks (pages) |
|---|---|---|---|---|---|---|---|
| task: task_struct/mm/signal/files/cred slab (copy_process) | 1250 | 1970 | -4 | 321 | 27 | 5 | stress-ng-pthre:200, stress-ng-fork:61, collect2:40 |
| buffer_head slab | 1064 | 397 | +0 | 141 | 25 | 4 | bash:62, dd:52, jbd2/vda-8:25 |
| task: SVE state | 8 | 320 | +0 | 136 | 12 | 4 | stress-ng-pthre:136 |
| ext4 inode slab | 266 | 290 | -8 | 104 | 7 | 3 | rm:48, cat:32, stat:16 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | 32 | 218 | +0 | 103 | 32 | 4 | bash:60, rm:19, kworker/u32:3:12 |
| page_owner stackdepot (observer) | 37014 | 37239 | +0 | 96 | 17 | 5 | stress-ng-vm:12, bash:12, stress-ng-pthre:12 |
| block I/O (bio, request, mempool) | 399 | 528 | -8 | 95 | 19 | 4 | kworker/u32:3:35, kworker/u32:4:24, cat:10 |
| vmap_area slab (vmalloc bookkeeping) | 61 | 333 | +0 | 82 | 35 | 5 | stress-ng-pthre:78, stress-ng-fork:2, gcc:1 |
| other inode slab (debugfs, tracefs, shmem, sock, pipe) | 531 | 639 | +0 | 81 | 11 | 3 | stat:56, bash:9, mkdir:8 |
| proc inodes / proc | 283 | 357 | +0 | 65 | 12 | 4 | stress-ng-pthre:49, 9:8, pgrep:4 |
| task: vma / maple tree slab | 280 | 452 | -2 | 64 | 24 | 5 | stress-ng-fork:33, stress-ng-pthre:30, ld:1 |
| bdev page cache: ext4 inode table (__getblk_slow) | 720 | 500 | +0 | 63 | 22 | 5 | python3:24, bash:23, sleep:16 |
| jbd2 journal structures | 33 | 121 | +0 | 58 | 16 | 4 | bash:13, kworker/u32:0:11, rm:11 |
| xarray / radix tree nodes | 300 | 288 | +0 | 56 | 11 | 4 | stress-ng-pthre:12, jbd2/vda-8:12, cc1:8 |
| vmalloc page tables (kernel PTEs for vmap areas, permanent) | 6 | 223 | +0 | 53 | 17 | 4 | stress-ng-pthre:53 |
| dentry slab | 928 | 544 | -14 | 45 | 15 | 4 | stress-ng-pthre:18, rm:16, apt-get:5 |
| bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) | 283 | 223 | +0 | 42 | 14 | 4 | sync:42 |
| network (sk, skb, sockets, page_pool, netlink) | 438 | 458 | +0 | 24 | 3 | 2 | sshd-session:16, stat:8 |
| kmalloc other (unknown caller) | 658 | 710 | +0 | 16 | 6 | 4 | stress-ng-pthre:14, stress-ng-vm:2 |
| workqueue / RCU / kthread | 60 | 107 | +0 | 12 | 2 | 2 | kworker/1:1:8, stress-ng-pthre:4 |
| vfs other (files, mounts, names, pipes, epoll) | 169 | 198 | +2 | 9 | 7 | 3 | ld:3, gcc:3, find:2 |
| bdev page cache: ext4 directory blocks (__getblk_slow) | 171 | 41 | +0 | 7 | 7 | 3 | python3:5, bash:1, sleep:1 |
| exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) | 233 | 271 | +3 | 6 | 6 | 4 | stress-ng-pthre:2, gzip:1, bash:1 |
| task: page tables | 48 | 49 | +1 | 6 | 6 | 3 | sshd-session:4, gzip:2 |
| nsfs / pidfs stashed inodes and dentries | 8 | 9 | +0 | 1 | 1 | 1 | stat:1 |
| boot/static (hashes, btf, bpf pack, cma, its, mempool init, ring buffer, probes) | 6184 | 6182 | +0 | 0 | 0 | 0 |  |
| kernfs/sysfs/cgroup (node, inode) | 2601 | 1627 | +0 | 0 | 0 | 0 |  |
| percpu chunks | 340 | 340 | +0 | 0 | 0 | 0 |  |
| memcg slab obj_ext | 81 | 136 | +0 | 0 | 0 | 0 |  |
| vmalloc other | 129 | 129 | +0 | 0 | 0 | 0 |  |
| other | 90 | 90 | +0 | 0 | 0 | 0 |  |
| tracing / ftrace / tracefs | 18 | 18 | +0 | 0 | 0 | 0 |  |
| bdev page cache: ext4 bitmaps / group desc / extents (__getblk_slow) | 2 | 2 | +0 | 0 | 0 | 0 |  |
| ext4 buddy cache (ext4_mb_init_group) | 236 | 0 | +0 | 0 | 0 | 0 |  |

New blocks whose only non-movable content is one category: other inode slab (debugfs, tracefs, shmem, sock, pipe): 1

Greedy: categories whose removal cleans the most remaining new blocks (ZONE_NORMAL = regions ≥ 4):

| step | remove category | new blocks cleaned | new blocks left | ZONE_NORMAL regions still tainted by new blocks | left per region |
|---|---|---|---|---|---|
| 1 | other inode slab (debugfs, tracefs, shmem, sock, pipe) | 1 | 54 | 5 | 4:6,5:10,6:13,7:20,8:5 |

Blocks left need several categories at once: {bdev page cache: ext4 inode table (__getblk_slow), ext4 other (extent status, mballoc prealloc, jinode, xattr), page_owner stackdepot (observer), task: task_struct/mm/signal/files/cred slab (copy_process), vmap_area slab (vmalloc bookkeeping)} ×2; {block I/O (bio, request, mempool), buffer_head slab, dentry slab, ext4 other (extent status, mballoc prealloc, jinode, xattr), jbd2 journal structures, proc inodes / proc} ×2; {buffer_head slab, dentry slab, ext4 inode slab, ext4 other (extent status, mballoc prealloc, jinode, xattr), jbd2 journal structures, proc inodes / proc, xarray / radix tree nodes} ×2; {buffer_head slab, dentry slab, ext4 other (extent status, mballoc prealloc, jinode, xattr), jbd2 journal structures} ×1; {bdev page cache: ext4 directory blocks (__getblk_slow), vmalloc page tables (kernel PTEs for vmap areas, permanent), vmap_area slab (vmalloc bookkeeping)} ×1; {bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk), task: SVE state, task: task_struct/mm/signal/files/cred slab (copy_process), task: vma / maple tree slab, vmap_area slab (vmalloc bookkeeping)} ×1

New blocks in ZONE_NORMAL (block: pages, categories):

- region 4 block 2323 (Reclaimable): 47 pages; xarray / radix tree nodes 12; proc inodes / proc 8; ext4 inode slab 8; buffer_head slab 7; dentry slab 4; jbd2 journal structures 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; block I/O (bio, request, mempool) 2 — comms stress-ng-pthre:11, cat:10, bash:9
- region 4 block 2424 (Reclaimable): 38 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 16; buffer_head slab 9; dentry slab 5; proc inodes / proc 4; block I/O (bio, request, mempool) 2; jbd2 journal structures 2 — comms bash:19, stress-ng-pthre:7, mkdir:5
- region 4 block 2476 (Unmovable): 28 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 16; page_owner stackdepot (observer) 8; vmap_area slab (vmalloc bookkeeping) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; bdev page cache: ext4 inode table (__getblk_slow) 1 — comms stress-ng-pthre:10, collect2:8, stat:4
- region 4 block 2477 (Unmovable): 10 pages; jbd2 journal structures 8; task: vma / maple tree slab 1; vmap_area slab (vmalloc bookkeeping) 1 — comms rm:8, ld:1, bash:1
- region 4 block 2486 (Reclaimable): 27 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 7; dentry slab 6; buffer_head slab 4; proc inodes / proc 4; jbd2 journal structures 3; other inode slab (debugfs, tracefs, shmem, sock, pipe) 2; block I/O (bio, request, mempool) 1 — comms rm:8, stress-ng-pthre:7, bash:6
- region 4 block 2487 (Reclaimable): 25 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 8; ext4 other (extent status, mballoc prealloc, jinode, xattr) 6; xarray / radix tree nodes 4; proc inodes / proc 4; buffer_head slab 2; dentry slab 1 — comms kworker/u32:3:8, stat:8, stress-ng-pthre:4
- region 5 block 2600 (Unmovable): 86 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 34; task: SVE state 16; vmalloc page tables (kernel PTEs for vmap areas, permanent) 8; vmap_area slab (vmalloc bookkeeping) 8; bdev page cache: ext4 inode table (__getblk_slow) 7; other inode slab (debugfs, tracefs, shmem, sock, pipe) 4; buffer_head slab 4; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1; task: page tables 1; vfs other (files, mounts, names, pipes, epoll) 1 — comms stress-ng-pthre:53, stress-ng-fork:10, bash:7
- region 5 block 2601 (Unmovable): 45 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 13; task: vma / maple tree slab 8; bdev page cache: ext4 inode table (__getblk_slow) 7; vmap_area slab (vmalloc bookkeeping) 6; page_owner stackdepot (observer) 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; block I/O (bio, request, mempool) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 1; vfs other (files, mounts, names, pipes, epoll) 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1 — comms stress-ng-pthre:18, systemd-journal:5, stress-ng-fork:5
- region 5 block 2664 (Reclaimable): 9 pages; xarray / radix tree nodes 4; buffer_head slab 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; dentry slab 1 — comms dd:4, bash:2, jbd2/vda-8:2
- region 5 block 2665 (Reclaimable): 28 pages; ext4 inode slab 16; xarray / radix tree nodes 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; buffer_head slab 2; block I/O (bio, request, mempool) 2; jbd2 journal structures 1 — comms bash:11, rm:10, as:4
- region 5 block 2822 (Reclaimable): 28 pages; dentry slab 8; jbd2 journal structures 8; buffer_head slab 6; ext4 other (extent status, mballoc prealloc, jinode, xattr) 6 — comms rm:6, bash:6, jbd2/vda-8:4
- region 5 block 2876 (Unmovable): 3 pages; task: vma / maple tree slab 2; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:3
- region 5 block 2931 (Reclaimable): 41 pages; ext4 inode slab 16; ext4 other (extent status, mballoc prealloc, jinode, xattr) 9; jbd2 journal structures 6; buffer_head slab 5; dentry slab 3; block I/O (bio, request, mempool) 1; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1 — comms rm:18, bash:16, kworker/u32:3:3
- region 5 block 2962 (Unmovable): 107 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 49; buffer_head slab 16; block I/O (bio, request, mempool) 10; task: SVE state 8; bdev page cache: ext4 inode table (__getblk_slow) 5; vmap_area slab (vmalloc bookkeeping) 4; task: vma / maple tree slab 4; page_owner stackdepot (observer) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 1; vfs other (files, mounts, names, pipes, epoll) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:29, bash:18, stress-ng-fork:17
- region 5 block 2963 (Unmovable): 22 pages; buffer_head slab 16; kmalloc other (unknown caller) 4; bdev page cache: ext4 inode table (__getblk_slow) 1; vmap_area slab (vmalloc bookkeeping) 1 — comms bash:8, dd:8, stress-ng-pthre:5
- region 5 block 2991 (Unmovable): 10 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; task: vma / maple tree slab 1; task: page tables 1 — comms stress-ng-pthre:8, stress-ng-fork:1, sshd-session:1
- region 6 block 3190 (Unmovable): 43 pages; task: SVE state 16; task: task_struct/mm/signal/files/cred slab (copy_process) 10; block I/O (bio, request, mempool) 8; page_owner stackdepot (observer) 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vmap_area slab (vmalloc bookkeeping) 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms stress-ng-pthre:27, kworker/u32:3:8, bash:4
- region 6 block 3191 (Unmovable): 14 pages; block I/O (bio, request, mempool) 8; page_owner stackdepot (observer) 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; vmap_area slab (vmalloc bookkeeping) 1 — comms kworker/u32:4:8, xargs:4, bash:1
- region 6 block 3214 (Unmovable): 53 pages; page_owner stackdepot (observer) 8; task: SVE state 8; vmalloc page tables (kernel PTEs for vmap areas, permanent) 6; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 6; task: task_struct/mm/signal/files/cred slab (copy_process) 5; buffer_head slab 4; task: vma / maple tree slab 4; block I/O (bio, request, mempool) 3; bdev page cache: ext4 inode table (__getblk_slow) 2; vmap_area slab (vmalloc bookkeeping) 2; vfs other (files, mounts, names, pipes, epoll) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 1; dentry slab 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:20, sync:6, stress-ng-fork:5
- region 6 block 3215 (Unmovable): 60 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 25; buffer_head slab 8; block I/O (bio, request, mempool) 8; network (sk, skb, sockets, page_pool, netlink) 8; page_owner stackdepot (observer) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vmap_area slab (vmalloc bookkeeping) 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1 — comms stress-ng-pthre:25, dd:8, kworker/u32:1:8
- region 6 block 3240 (Unmovable): 13 pages; task: SVE state 8; task: task_struct/mm/signal/files/cred slab (copy_process) 4; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:13
- region 6 block 3384 (Unmovable): 6 pages; vmap_area slab (vmalloc bookkeeping) 3; bdev page cache: ext4 inode table (__getblk_slow) 2; kmalloc other (unknown caller) 1 — comms stress-ng-pthre:3, python3:2, stress-ng-vm:1
- region 6 block 3414 (Unmovable): 4 pages; bdev page cache: ext4 inode table (__getblk_slow) 2; vmap_area slab (vmalloc bookkeeping) 2 — comms sleep:2, stress-ng-pthre:2
- region 6 block 3440 (Unmovable): 18 pages; task: SVE state 8; page_owner stackdepot (observer) 4; vmap_area slab (vmalloc bookkeeping) 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; task: vma / maple tree slab 1; task: page tables 1 — comms stress-ng-pthre:15, bash:1, stress-ng-fork:1
- region 6 block 3441 (Unmovable): 10 pages; page_owner stackdepot (observer) 4; task: task_struct/mm/signal/files/cred slab (copy_process) 3; vmap_area slab (vmalloc bookkeeping) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; bdev page cache: ext4 inode table (__getblk_slow) 1 — comms bash:5, stress-ng-pthre:4, python3:1
- region 6 block 3540 (Unmovable): 25 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; proc inodes / proc 4; xarray / radix tree nodes 4; buffer_head slab 3; task: vma / maple tree slab 2; bdev page cache: ext4 inode table (__getblk_slow) 1; vmap_area slab (vmalloc bookkeeping) 1; jbd2 journal structures 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms collect2:8, stress-ng-pthre:7, pgrep:4
- region 6 block 3541 (Reclaimable): 19 pages; proc inodes / proc 8; xarray / radix tree nodes 4; jbd2 journal structures 3; buffer_head slab 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; nsfs / pidfs stashed inodes and dentries 1 — comms stress-ng-pthre:8, ps:4, bash:3
- region 6 block 3564 (Unmovable): 3 pages; task: vma / maple tree slab 1; task: page tables 1; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-fork:1, gzip:1, stress-ng-pthre:1
- region 6 block 3565 (Unmovable): 29 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 10; workqueue / RCU / kthread 8; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; task: vma / maple tree slab 3; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:11, kworker/1:1:8, stress-ng-fork:5
- region 7 block 3734 (Reclaimable): 35 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 16; ext4 inode slab 8; xarray / radix tree nodes 8; buffer_head slab 2; jbd2 journal structures 1 — comms stat:24, jbd2/vda-8:6, stress-ng-pthre:4
- region 7 block 3735 (Reclaimable): 8 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 8 — comms stat:8
- region 7 block 3740 (Unmovable): 27 pages; task: SVE state 8; bdev page cache: ext4 inode table (__getblk_slow) 5; vmap_area slab (vmalloc bookkeeping) 4; task: task_struct/mm/signal/files/cred slab (copy_process) 3; task: vma / maple tree slab 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1; vfs other (files, mounts, names, pipes, epoll) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:15, bash:3, stress-ng-fork:3
- region 7 block 3741 (Unmovable): 29 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 12; block I/O (bio, request, mempool) 8; vmap_area slab (vmalloc bookkeeping) 3; bdev page cache: ext4 inode table (__getblk_slow) 2; kmalloc other (unknown caller) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2 — comms stress-ng-pthre:8, collect2:8, kworker/u32:3:8
- region 7 block 3746 (Unmovable): 18 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; block I/O (bio, request, mempool) 8; task: vma / maple tree slab 1; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-fork:9, kworker/u32:3:8, stress-ng-pthre:1
- region 7 block 3780 (Unmovable): 52 pages; block I/O (bio, request, mempool) 10; task: task_struct/mm/signal/files/cred slab (copy_process) 8; task: SVE state 8; bdev page cache: ext4 inode table (__getblk_slow) 4; workqueue / RCU / kthread 4; page_owner stackdepot (observer) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; vmap_area slab (vmalloc bookkeeping) 3; task: vma / maple tree slab 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; kmalloc other (unknown caller) 1; vfs other (files, mounts, names, pipes, epoll) 1 — comms stress-ng-pthre:28, kworker/u32:4:8, stress-ng-vm:4
- region 7 block 3781 (Unmovable): 35 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 13; task: vma / maple tree slab 6; buffer_head slab 4; other inode slab (debugfs, tracefs, shmem, sock, pipe) 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; vmap_area slab (vmalloc bookkeeping) 1; bdev page cache: ext4 inode table (__getblk_slow) 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms stress-ng-pthre:10, collect2:8, stress-ng-fork:4
- region 7 block 3782 (Unmovable): 51 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 14; bdev page cache: ext4 inode table (__getblk_slow) 8; page_owner stackdepot (observer) 8; vmap_area slab (vmalloc bookkeeping) 5; vmalloc page tables (kernel PTEs for vmap areas, permanent) 5; ext4 other (extent status, mballoc prealloc, jinode, xattr) 5; dentry slab 2; task: vma / maple tree slab 2; block I/O (bio, request, mempool) 2 — comms stress-ng-pthre:20, bash:12, stress-ng-fork:6
- region 7 block 3783 (Unmovable): 50 pages; block I/O (bio, request, mempool) 10; task: task_struct/mm/signal/files/cred slab (copy_process) 8; jbd2 journal structures 8; task: vma / maple tree slab 4; bdev page cache: ext4 inode table (__getblk_slow) 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; page_owner stackdepot (observer) 4; vmap_area slab (vmalloc bookkeeping) 3; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; vfs other (files, mounts, names, pipes, epoll) 2 — comms stress-ng-pthre:18, kworker/u32:3:8, kworker/u32:0:8
- region 7 block 3790 (Reclaimable): 24 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 9; buffer_head slab 4; xarray / radix tree nodes 4; jbd2 journal structures 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; dentry slab 2 — comms stat:8, bash:6, stress-ng-fork:4
- region 7 block 3791 (Reclaimable): 68 pages; ext4 inode slab 32; ext4 other (extent status, mballoc prealloc, jinode, xattr) 7; buffer_head slab 6; jbd2 journal structures 6; other inode slab (debugfs, tracefs, shmem, sock, pipe) 6; xarray / radix tree nodes 4; proc inodes / proc 4; dentry slab 3 — comms rm:29, bash:12, stat:8
- region 7 block 3796 (Reclaimable): 44 pages; ext4 inode slab 16; other inode slab (debugfs, tracefs, shmem, sock, pipe) 6; ext4 other (extent status, mballoc prealloc, jinode, xattr) 6; buffer_head slab 5; xarray / radix tree nodes 4; proc inodes / proc 4; dentry slab 2; jbd2 journal structures 1 — comms cat:16, bash:7, jbd2/vda-8:5
- region 7 block 3797 (Reclaimable): 30 pages; buffer_head slab 8; proc inodes / proc 8; ext4 other (extent status, mballoc prealloc, jinode, xattr) 4; xarray / radix tree nodes 4; dentry slab 3; jbd2 journal structures 2; block I/O (bio, request, mempool) 1 — comms stress-ng-pthre:9, bash:8, jbd2/vda-8:8
- region 7 block 3816 (Unmovable): 42 pages; task: SVE state 16; buffer_head slab 8; vmalloc page tables (kernel PTEs for vmap areas, permanent) 6; page_owner stackdepot (observer) 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 4; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; vmap_area slab (vmalloc bookkeeping) 1; task: vma / maple tree slab 1; bdev page cache: ext4 inode table (__getblk_slow) 1 — comms stress-ng-pthre:27, dd:8, bash:3
- region 7 block 3817 (Unmovable): 60 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 9; buffer_head slab 8; block I/O (bio, request, mempool) 8; task: SVE state 8; page_owner stackdepot (observer) 8; network (sk, skb, sockets, page_pool, netlink) 8; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; task: vma / maple tree slab 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 1 — comms stress-ng-pthre:20, sshd-session:12, dd:8
- region 7 block 3828 (Unmovable): 33 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; vmalloc page tables (kernel PTEs for vmap areas, permanent) 6; vmap_area slab (vmalloc bookkeeping) 5; task: vma / maple tree slab 5; page_owner stackdepot (observer) 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; bdev page cache: ext4 inode table (__getblk_slow) 1; dentry slab 1 — comms stress-ng-pthre:23, ld:4, sync:2
- region 7 block 3829 (Unmovable): 44 pages; proc inodes / proc 8; page_owner stackdepot (observer) 8; network (sk, skb, sockets, page_pool, netlink) 8; task: task_struct/mm/signal/files/cred slab (copy_process) 8; vmap_area slab (vmalloc bookkeeping) 4; bdev page cache: ext4 inode table (__getblk_slow) 3; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 1; task: vma / maple tree slab 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:14, 9:8, stat:8
- region 7 block 3846 (Unmovable): 4 pages; vmap_area slab (vmalloc bookkeeping) 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1 — comms stress-ng-pthre:3, python3:1
- region 7 block 3847 (Unmovable): 28 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 16; task: SVE state 8; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; task: vma / maple tree slab 1; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:25, sync:2, stress-ng-fork:1
- region 7 block 3852 (Reclaimable): 4 pages; buffer_head slab 2; block I/O (bio, request, mempool) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms bash:3, cat:1
- region 7 block 3853 (Reclaimable): 42 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 17; proc inodes / proc 8; ext4 inode slab 8; dentry slab 3; buffer_head slab 3; jbd2 journal structures 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stat:17, stress-ng-pthre:9, cat:8
- region 8 block 4108 (Unmovable): 16 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; task: vma / maple tree slab 6; bdev page cache: ext4 inode table (__getblk_slow) 1; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:11, stress-ng-fork:4, python3:1
- region 8 block 4109 (Unmovable): 6 pages; bdev page cache: ext4 inode table (__getblk_slow) 2; proc inodes / proc 1; task: page tables 1; vmap_area slab (vmalloc bookkeeping) 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1 — comms stress-ng-pthre:2, bash:2, sshd-session:1
- region 8 block 4124 (Unmovable): 45 pages; task: SVE state 24; task: task_struct/mm/signal/files/cred slab (copy_process) 12; kmalloc other (unknown caller) 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vmap_area slab (vmalloc bookkeeping) 2; task: vma / maple tree slab 1 — comms stress-ng-pthre:38, stress-ng-fork:5, sync:2
- region 8 block 4125 (Unmovable): 35 pages; page_owner stackdepot (observer) 12; task: task_struct/mm/signal/files/cred slab (copy_process) 8; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 6; vmap_area slab (vmalloc bookkeeping) 3; bdev page cache: ext4 inode table (__getblk_slow) 2; task: vma / maple tree slab 2; task: page tables 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms stress-ng-pthre:12, sync:6, kworker/u32:1:4
- region 8 block 4330 (Unmovable): 5 pages; kmalloc other (unknown caller) 4; task: task_struct/mm/signal/files/cred slab (copy_process) 1 — comms stress-ng-pthre:4, stress-ng-fork:1

| category | site (first 3 frames) | pages in new blocks | blocks |
|---|---|---|---|
| task: task_struct/mm/signal/files/cred slab (copy_process) | `copy_process <- kernel_clone <- __do_sys_clone3` | 202 | 21 |
| task: SVE state | `sve_alloc <- do_sve_acc <- el0_sve_acc` | 136 | 12 |
| ext4 inode slab | `ext4_alloc_inode <- alloc_inode <- iget_locked` | 96 | 7 |
| page_owner stackdepot (observer) | `register_dummy_stack <- init_page_owner <- page_ext_init` | 96 | 17 |
| vmap_area slab (vmalloc bookkeeping) | `alloc_vmap_area <- __get_vm_area_node <- copy_process` | 74 | 34 |
| buffer_head slab | `alloc_slab_obj_exts <- __memcg_slab_post_alloc_hook <- alloc_buffer_head` | 68 | 8 |
| block I/O (bio, request, mempool) | `bio_alloc_bioset <- ext4_bio_write_folio <- mpage_submit_folio` | 66 | 9 |
| bdev page cache: ext4 inode table (__getblk_slow) | `filemap_alloc_folio_noprof.part.0 <- __filemap_get_folio_mpol <- __getblk_slow` | 63 | 22 |
| other inode slab (debugfs, tracefs, shmem, sock, pipe) | `sock_alloc_inode <- alloc_inode <- sock_alloc` | 56 | 5 |
| vmalloc page tables (kernel PTEs for vmap areas, permanent) | `__pte_alloc_kernel <- vmap_small_pages_range_noflush <- __vmap_pages_range_noflush` | 53 | 17 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `copy_process <- kernel_clone <- __do_sys_clone` | 52 | 6 |
| proc inodes / proc | `alloc_inode <- path_from_stashed <- ns_get_path` | 48 | 9 |
| buffer_head slab | `alloc_buffer_head <- create_empty_buffers <- ext4_block_write_begin` | 47 | 16 |
| bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) | `bio_alloc_bioset <- __bh_submit <- __block_write_full_folio` | 42 | 14 |
| xarray / radix tree nodes | `xas_alloc <- xas_create <- xas_store` | 36 | 7 |
| task: vma / maple tree slab | `vm_area_dup <- dup_mmap <- copy_process` | 33 | 17 |
| buffer_head slab | `alloc_buffer_head <- jbd2_journal_write_metadata_buffer <- jbd2_journal_commit_transaction` | 25 | 14 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `alloc_pid <- copy_process <- kernel_clone` | 22 | 7 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `ext4_inode_attach_jinode <- ext4_file_open <- do_dentry_open` | 21 | 14 |
| xarray / radix tree nodes | `radix_tree_node_alloc.constprop.0 <- idr_get_free <- idr_alloc_u32` | 20 | 5 |
| jbd2 journal structures | `jbd2_journal_add_journal_head <- jbd2_journal_get_create_access <- __ext4_journal_get_create_access` | 19 | 10 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `ext4_free_blocks <- ext4_ext_remove_space <- ext4_ext_truncate` | 19 | 10 |
| dentry slab | `__d_alloc <- d_alloc_anon <- path_from_stashed` | 18 | 11 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `__es_insert_extent <- ext4_es_insert_delayed_extent <- ext4_da_get_block_prep` | 17 | 8 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `ext4_mb_new_blocks <- ext4_ext_map_blocks <- ext4_map_create_blocks` | 17 | 3 |
| dentry slab | `__d_alloc <- d_alloc <- lookup_one_qstr_excl` | 16 | 9 |
| jbd2 journal structures | `jbd2__journal_start <- __ext4_journal_start_sb <- ext4_do_writepages` | 16 | 10 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `dup_fd <- copy_process <- kernel_clone` | 16 | 3 |
| task: vma / maple tree slab | `__alloc_empty_sheaf <- __kfree_rcu_sheaf <- kvfree_call_rcu` | 16 | 4 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `futex_hash_allocate <- futex_hash_allocate_default <- copy_process` | 16 | 2 |

## `s8-compact`: 54464 non-movable pages in 200 blocks, 6 regions (Δ vs `s7-pressure`: -545 pages, +0 blocks)

Per region (pages / blocks; new blocks = non-movable here, clean in `s0-boot`):

| region | `s0-boot` pages / blocks | `s8-compact` pages / blocks | new blocks |
|---|---|---|---|
| 3 | 512 / 1 | 512 / 1 | 0 |
| 4 | 54412 / 145 | 52508 / 150 | 6 |
| 5 | 0 / 0 | 351 / 10 | 10 |
| 6 | 0 / 0 | 287 / 13 | 13 |
| 7 | 0 / 0 | 703 / 21 | 21 |
| 8 | 0 / 0 | 103 / 5 | 5 |

55 new blocks in regions {4: 6, 5: 10, 6: 13, 7: 21, 8: 5}; 1 reference blocks now clean.

| site category | pages `s0-boot` | pages `s8-compact` | Δ vs `s7-pressure` | pages in new blocks | new blocks touched | regions | top comms in new blocks (pages) |
|---|---|---|---|---|---|---|---|
| task: task_struct/mm/signal/files/cred slab (copy_process) | 1250 | 1970 | +0 | 317 | 27 | 5 | stress-ng-pthre:200, stress-ng-fork:61, collect2:40 |
| buffer_head slab | 1064 | 397 | +0 | 141 | 25 | 4 | bash:62, dd:52, jbd2/vda-8:25 |
| task: SVE state | 8 | 320 | +0 | 136 | 12 | 4 | stress-ng-pthre:136 |
| ext4 inode slab | 266 | 290 | +0 | 104 | 7 | 3 | rm:48, cat:32, stat:16 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | 32 | 218 | +0 | 103 | 32 | 4 | bash:60, rm:19, kworker/u32:3:12 |
| page_owner stackdepot (observer) | 37014 | 37239 | +0 | 96 | 17 | 5 | stress-ng-vm:12, bash:12, stress-ng-pthre:12 |
| block I/O (bio, request, mempool) | 399 | 528 | +0 | 95 | 19 | 4 | kworker/u32:3:35, kworker/u32:4:24, cat:10 |
| vmap_area slab (vmalloc bookkeeping) | 61 | 333 | +0 | 82 | 35 | 5 | stress-ng-pthre:78, stress-ng-fork:2, gcc:1 |
| other inode slab (debugfs, tracefs, shmem, sock, pipe) | 531 | 639 | +0 | 81 | 11 | 3 | stat:56, bash:9, mkdir:8 |
| proc inodes / proc | 283 | 357 | +0 | 65 | 12 | 4 | stress-ng-pthre:49, 9:8, pgrep:4 |
| task: vma / maple tree slab | 280 | 452 | +0 | 64 | 24 | 5 | stress-ng-fork:33, stress-ng-pthre:30, ld:1 |
| jbd2 journal structures | 33 | 121 | +0 | 58 | 16 | 4 | bash:13, kworker/u32:0:11, rm:11 |
| xarray / radix tree nodes | 300 | 288 | +0 | 56 | 11 | 4 | stress-ng-pthre:12, jbd2/vda-8:12, cc1:8 |
| vmalloc page tables (kernel PTEs for vmap areas, permanent) | 6 | 223 | +0 | 53 | 17 | 4 | stress-ng-pthre:53 |
| dentry slab | 928 | 542 | -2 | 47 | 18 | 4 | stress-ng-pthre:18, rm:16, apt-get:5 |
| bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) | 283 | 223 | +0 | 42 | 14 | 4 | sync:42 |
| network (sk, skb, sockets, page_pool, netlink) | 438 | 458 | +0 | 24 | 3 | 2 | sshd-session:16, stat:8 |
| kmalloc other (unknown caller) | 658 | 710 | +0 | 16 | 6 | 4 | stress-ng-pthre:14, stress-ng-vm:2 |
| workqueue / RCU / kthread | 60 | 107 | +0 | 12 | 2 | 2 | kworker/1:1:8, stress-ng-pthre:4 |
| task: page tables | 48 | 48 | -1 | 10 | 8 | 4 | sshd-session:6, cat:2, bash:1 |
| exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) | 233 | 269 | -2 | 8 | 7 | 3 | sshd-session:3, stress-ng-pthre:2, systemd-journal:1 |
| vfs other (files, mounts, names, pipes, epoll) | 169 | 199 | +1 | 8 | 6 | 3 | ld:3, gcc:3, find:2 |
| nsfs / pidfs stashed inodes and dentries | 8 | 9 | +0 | 1 | 1 | 1 | stat:1 |
| boot/static (hashes, btf, bpf pack, cma, its, mempool init, ring buffer, probes) | 6184 | 6180 | -2 | 0 | 0 | 0 |  |
| kernfs/sysfs/cgroup (node, inode) | 2601 | 1627 | +0 | 0 | 0 | 0 |  |
| percpu chunks | 340 | 340 | +0 | 0 | 0 | 0 |  |
| memcg slab obj_ext | 81 | 136 | +0 | 0 | 0 | 0 |  |
| vmalloc other | 129 | 129 | +0 | 0 | 0 | 0 |  |
| other | 90 | 90 | +0 | 0 | 0 | 0 |  |
| tracing / ftrace / tracefs | 18 | 18 | +0 | 0 | 0 | 0 |  |
| bdev page cache: ext4 inode table (__getblk_slow) | 720 | 2 | -498 | 0 | 0 | 0 |  |
| bdev page cache: ext4 bitmaps / group desc / extents (__getblk_slow) | 2 | 2 | +0 | 0 | 0 | 0 |  |
| ext4 buddy cache (ext4_mb_init_group) | 236 | 0 | +0 | 0 | 0 | 0 |  |
| bdev page cache: ext4 directory blocks (__getblk_slow) | 171 | 0 | -41 | 0 | 0 | 0 |  |

New blocks whose only non-movable content is one category: other inode slab (debugfs, tracefs, shmem, sock, pipe): 1

Greedy: categories whose removal cleans the most remaining new blocks (ZONE_NORMAL = regions ≥ 4):

| step | remove category | new blocks cleaned | new blocks left | ZONE_NORMAL regions still tainted by new blocks | left per region |
|---|---|---|---|---|---|
| 1 | other inode slab (debugfs, tracefs, shmem, sock, pipe) | 1 | 54 | 5 | 4:6,5:10,6:13,7:20,8:5 |

Blocks left need several categories at once: {block I/O (bio, request, mempool), buffer_head slab, dentry slab, ext4 other (extent status, mballoc prealloc, jinode, xattr), jbd2 journal structures, proc inodes / proc} ×2; {task: vma / maple tree slab, vmap_area slab (vmalloc bookkeeping)} ×2; {buffer_head slab, dentry slab, ext4 inode slab, ext4 other (extent status, mballoc prealloc, jinode, xattr), jbd2 journal structures, proc inodes / proc, xarray / radix tree nodes} ×2; {buffer_head slab, dentry slab, ext4 other (extent status, mballoc prealloc, jinode, xattr), jbd2 journal structures} ×1; {exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs), vmalloc page tables (kernel PTEs for vmap areas, permanent), vmap_area slab (vmalloc bookkeeping)} ×1; {bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk), task: SVE state, task: task_struct/mm/signal/files/cred slab (copy_process), task: vma / maple tree slab, vmap_area slab (vmalloc bookkeeping)} ×1

New blocks in ZONE_NORMAL (block: pages, categories):

- region 4 block 2323 (Reclaimable): 47 pages; xarray / radix tree nodes 12; proc inodes / proc 8; ext4 inode slab 8; buffer_head slab 7; dentry slab 4; jbd2 journal structures 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; block I/O (bio, request, mempool) 2 — comms stress-ng-pthre:11, cat:10, bash:9
- region 4 block 2424 (Reclaimable): 38 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 16; buffer_head slab 9; dentry slab 5; proc inodes / proc 4; block I/O (bio, request, mempool) 2; jbd2 journal structures 2 — comms bash:19, stress-ng-pthre:7, mkdir:5
- region 4 block 2476 (Unmovable): 28 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 16; page_owner stackdepot (observer) 8; vmap_area slab (vmalloc bookkeeping) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; dentry slab 1 — comms stress-ng-pthre:10, collect2:8, stat:4
- region 4 block 2477 (Unmovable): 10 pages; jbd2 journal structures 8; task: vma / maple tree slab 1; vmap_area slab (vmalloc bookkeeping) 1 — comms rm:8, ld:1, bash:1
- region 4 block 2486 (Reclaimable): 27 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 7; dentry slab 6; buffer_head slab 4; proc inodes / proc 4; jbd2 journal structures 3; other inode slab (debugfs, tracefs, shmem, sock, pipe) 2; block I/O (bio, request, mempool) 1 — comms rm:8, stress-ng-pthre:7, bash:6
- region 4 block 2487 (Reclaimable): 25 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 8; ext4 other (extent status, mballoc prealloc, jinode, xattr) 6; xarray / radix tree nodes 4; proc inodes / proc 4; buffer_head slab 2; dentry slab 1 — comms kworker/u32:3:8, stat:8, stress-ng-pthre:4
- region 5 block 2600 (Unmovable): 75 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 30; task: SVE state 16; vmalloc page tables (kernel PTEs for vmap areas, permanent) 8; vmap_area slab (vmalloc bookkeeping) 8; other inode slab (debugfs, tracefs, shmem, sock, pipe) 4; buffer_head slab 4; task: page tables 3; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:53, stress-ng-fork:10, collect2:4
- region 5 block 2601 (Unmovable): 39 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 13; task: vma / maple tree slab 8; vmap_area slab (vmalloc bookkeeping) 6; page_owner stackdepot (observer) 4; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; block I/O (bio, request, mempool) 2; vfs other (files, mounts, names, pipes, epoll) 1; dentry slab 1 — comms stress-ng-pthre:18, systemd-journal:5, stress-ng-fork:5
- region 5 block 2664 (Reclaimable): 9 pages; xarray / radix tree nodes 4; buffer_head slab 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; dentry slab 1 — comms dd:4, bash:2, jbd2/vda-8:2
- region 5 block 2665 (Reclaimable): 28 pages; ext4 inode slab 16; xarray / radix tree nodes 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; buffer_head slab 2; block I/O (bio, request, mempool) 2; jbd2 journal structures 1 — comms bash:11, rm:10, as:4
- region 5 block 2822 (Reclaimable): 28 pages; dentry slab 8; jbd2 journal structures 8; buffer_head slab 6; ext4 other (extent status, mballoc prealloc, jinode, xattr) 6 — comms rm:6, bash:6, jbd2/vda-8:4
- region 5 block 2876 (Unmovable): 3 pages; task: vma / maple tree slab 2; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:3
- region 5 block 2931 (Reclaimable): 41 pages; ext4 inode slab 16; ext4 other (extent status, mballoc prealloc, jinode, xattr) 9; jbd2 journal structures 6; buffer_head slab 5; dentry slab 3; block I/O (bio, request, mempool) 1; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1 — comms rm:18, bash:16, kworker/u32:3:3
- region 5 block 2962 (Unmovable): 98 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 45; buffer_head slab 16; block I/O (bio, request, mempool) 10; task: SVE state 8; vmap_area slab (vmalloc bookkeeping) 4; task: vma / maple tree slab 4; page_owner stackdepot (observer) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; task: page tables 1; vfs other (files, mounts, names, pipes, epoll) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:29, bash:17, stress-ng-fork:17
- region 5 block 2963 (Unmovable): 21 pages; buffer_head slab 16; kmalloc other (unknown caller) 4; vmap_area slab (vmalloc bookkeeping) 1 — comms bash:8, dd:8, stress-ng-pthre:5
- region 5 block 2991 (Unmovable): 9 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; task: vma / maple tree slab 1 — comms stress-ng-pthre:8, stress-ng-fork:1
- region 6 block 3190 (Unmovable): 43 pages; task: SVE state 16; task: task_struct/mm/signal/files/cred slab (copy_process) 10; block I/O (bio, request, mempool) 8; page_owner stackdepot (observer) 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vmap_area slab (vmalloc bookkeeping) 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms stress-ng-pthre:27, kworker/u32:3:8, bash:4
- region 6 block 3191 (Unmovable): 14 pages; block I/O (bio, request, mempool) 8; page_owner stackdepot (observer) 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; vmap_area slab (vmalloc bookkeeping) 1 — comms kworker/u32:4:8, xargs:4, bash:1
- region 6 block 3214 (Unmovable): 49 pages; page_owner stackdepot (observer) 8; task: SVE state 8; vmalloc page tables (kernel PTEs for vmap areas, permanent) 6; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 6; task: task_struct/mm/signal/files/cred slab (copy_process) 5; buffer_head slab 4; task: vma / maple tree slab 4; block I/O (bio, request, mempool) 3; vmap_area slab (vmalloc bookkeeping) 2; vfs other (files, mounts, names, pipes, epoll) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:20, sync:6, stress-ng-fork:5
- region 6 block 3215 (Unmovable): 60 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 25; buffer_head slab 8; block I/O (bio, request, mempool) 8; network (sk, skb, sockets, page_pool, netlink) 8; page_owner stackdepot (observer) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vmap_area slab (vmalloc bookkeeping) 1; task: page tables 1 — comms stress-ng-pthre:25, dd:8, kworker/u32:1:8
- region 6 block 3240 (Unmovable): 13 pages; task: SVE state 8; task: task_struct/mm/signal/files/cred slab (copy_process) 4; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:13
- region 6 block 3384 (Unmovable): 4 pages; vmap_area slab (vmalloc bookkeeping) 3; kmalloc other (unknown caller) 1 — comms stress-ng-pthre:3, stress-ng-vm:1
- region 6 block 3414 (Unmovable): 3 pages; vmap_area slab (vmalloc bookkeeping) 2; task: page tables 1 — comms stress-ng-pthre:2, cat:1
- region 6 block 3440 (Unmovable): 17 pages; task: SVE state 8; page_owner stackdepot (observer) 4; vmap_area slab (vmalloc bookkeeping) 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; task: vma / maple tree slab 1 — comms stress-ng-pthre:15, bash:1, stress-ng-fork:1
- region 6 block 3441 (Unmovable): 9 pages; page_owner stackdepot (observer) 4; task: task_struct/mm/signal/files/cred slab (copy_process) 3; vmap_area slab (vmalloc bookkeeping) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms bash:5, stress-ng-pthre:4
- region 6 block 3540 (Unmovable): 24 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; proc inodes / proc 4; xarray / radix tree nodes 4; buffer_head slab 3; task: vma / maple tree slab 2; vmap_area slab (vmalloc bookkeeping) 1; jbd2 journal structures 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms collect2:8, stress-ng-pthre:7, pgrep:4
- region 6 block 3541 (Reclaimable): 19 pages; proc inodes / proc 8; xarray / radix tree nodes 4; jbd2 journal structures 3; buffer_head slab 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; nsfs / pidfs stashed inodes and dentries 1 — comms stress-ng-pthre:8, ps:4, bash:3
- region 6 block 3564 (Unmovable): 2 pages; task: vma / maple tree slab 1; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-fork:1, stress-ng-pthre:1
- region 6 block 3565 (Unmovable): 30 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 10; workqueue / RCU / kthread 8; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; task: vma / maple tree slab 3; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vmap_area slab (vmalloc bookkeeping) 1; task: page tables 1 — comms stress-ng-pthre:11, kworker/1:1:8, stress-ng-fork:5
- region 7 block 3734 (Reclaimable): 35 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 16; ext4 inode slab 8; xarray / radix tree nodes 8; buffer_head slab 2; jbd2 journal structures 1 — comms stat:24, jbd2/vda-8:6, stress-ng-pthre:4
- region 7 block 3735 (Reclaimable): 8 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 8 — comms stat:8
- region 7 block 3740 (Unmovable): 23 pages; task: SVE state 8; vmap_area slab (vmalloc bookkeeping) 4; task: task_struct/mm/signal/files/cred slab (copy_process) 3; task: vma / maple tree slab 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1; vfs other (files, mounts, names, pipes, epoll) 1; dentry slab 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:15, stress-ng-fork:3, bash:2
- region 7 block 3741 (Unmovable): 28 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 12; block I/O (bio, request, mempool) 8; vmap_area slab (vmalloc bookkeeping) 3; kmalloc other (unknown caller) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; task: page tables 1 — comms stress-ng-pthre:8, collect2:8, kworker/u32:3:8
- region 7 block 3746 (Unmovable): 18 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; block I/O (bio, request, mempool) 8; task: vma / maple tree slab 1; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-fork:9, kworker/u32:3:8, stress-ng-pthre:1
- region 7 block 3780 (Unmovable): 49 pages; block I/O (bio, request, mempool) 10; task: task_struct/mm/signal/files/cred slab (copy_process) 8; task: SVE state 8; workqueue / RCU / kthread 4; page_owner stackdepot (observer) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; vmap_area slab (vmalloc bookkeeping) 3; task: vma / maple tree slab 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; kmalloc other (unknown caller) 1; vfs other (files, mounts, names, pipes, epoll) 1 — comms stress-ng-pthre:28, kworker/u32:4:8, stress-ng-vm:4
- region 7 block 3781 (Unmovable): 34 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 13; task: vma / maple tree slab 6; buffer_head slab 4; other inode slab (debugfs, tracefs, shmem, sock, pipe) 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; vmap_area slab (vmalloc bookkeeping) 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms stress-ng-pthre:10, collect2:8, stress-ng-fork:4
- region 7 block 3782 (Unmovable): 45 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 18; page_owner stackdepot (observer) 8; vmap_area slab (vmalloc bookkeeping) 5; vmalloc page tables (kernel PTEs for vmap areas, permanent) 5; ext4 other (extent status, mballoc prealloc, jinode, xattr) 5; task: vma / maple tree slab 2; block I/O (bio, request, mempool) 2 — comms stress-ng-pthre:20, bash:13, stress-ng-fork:6
- region 7 block 3783 (Unmovable): 47 pages; block I/O (bio, request, mempool) 10; task: task_struct/mm/signal/files/cred slab (copy_process) 8; jbd2 journal structures 8; task: vma / maple tree slab 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; page_owner stackdepot (observer) 4; vmap_area slab (vmalloc bookkeeping) 3; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; vfs other (files, mounts, names, pipes, epoll) 2; dentry slab 1 — comms stress-ng-pthre:18, kworker/u32:3:8, kworker/u32:0:8
- region 7 block 3790 (Reclaimable): 24 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 9; buffer_head slab 4; xarray / radix tree nodes 4; jbd2 journal structures 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; dentry slab 2 — comms stat:8, bash:6, stress-ng-fork:4
- region 7 block 3791 (Reclaimable): 68 pages; ext4 inode slab 32; ext4 other (extent status, mballoc prealloc, jinode, xattr) 7; buffer_head slab 6; jbd2 journal structures 6; other inode slab (debugfs, tracefs, shmem, sock, pipe) 6; xarray / radix tree nodes 4; proc inodes / proc 4; dentry slab 3 — comms rm:29, bash:12, stat:8
- region 7 block 3796 (Reclaimable): 44 pages; ext4 inode slab 16; other inode slab (debugfs, tracefs, shmem, sock, pipe) 6; ext4 other (extent status, mballoc prealloc, jinode, xattr) 6; buffer_head slab 5; xarray / radix tree nodes 4; proc inodes / proc 4; dentry slab 2; jbd2 journal structures 1 — comms cat:16, bash:7, jbd2/vda-8:5
- region 7 block 3797 (Reclaimable): 30 pages; buffer_head slab 8; proc inodes / proc 8; ext4 other (extent status, mballoc prealloc, jinode, xattr) 4; xarray / radix tree nodes 4; dentry slab 3; jbd2 journal structures 2; block I/O (bio, request, mempool) 1 — comms stress-ng-pthre:9, bash:8, jbd2/vda-8:8
- region 7 block 3816 (Unmovable): 40 pages; task: SVE state 16; buffer_head slab 8; vmalloc page tables (kernel PTEs for vmap areas, permanent) 6; page_owner stackdepot (observer) 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 4; vmap_area slab (vmalloc bookkeeping) 1; task: vma / maple tree slab 1 — comms stress-ng-pthre:27, dd:8, kworker/u32:1:2
- region 7 block 3817 (Unmovable): 59 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 9; buffer_head slab 8; block I/O (bio, request, mempool) 8; task: SVE state 8; page_owner stackdepot (observer) 8; network (sk, skb, sockets, page_pool, netlink) 8; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; task: vma / maple tree slab 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2 — comms stress-ng-pthre:20, sshd-session:12, dd:8
- region 7 block 3828 (Unmovable): 33 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; vmalloc page tables (kernel PTEs for vmap areas, permanent) 6; vmap_area slab (vmalloc bookkeeping) 5; task: vma / maple tree slab 5; page_owner stackdepot (observer) 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; task: page tables 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1 — comms stress-ng-pthre:23, ld:4, sync:2
- region 7 block 3829 (Unmovable): 40 pages; proc inodes / proc 8; page_owner stackdepot (observer) 8; network (sk, skb, sockets, page_pool, netlink) 8; task: task_struct/mm/signal/files/cred slab (copy_process) 8; vmap_area slab (vmalloc bookkeeping) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; task: vma / maple tree slab 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:14, 9:8, stat:8
- region 7 block 3846 (Unmovable): 4 pages; vmap_area slab (vmalloc bookkeeping) 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1 — comms stress-ng-pthre:3, sshd-session:1
- region 7 block 3847 (Unmovable): 28 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 16; task: SVE state 8; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; task: vma / maple tree slab 1; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:25, sync:2, stress-ng-fork:1
- region 7 block 3852 (Reclaimable): 4 pages; buffer_head slab 2; block I/O (bio, request, mempool) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms bash:3, cat:1
- region 7 block 3853 (Reclaimable): 42 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 17; proc inodes / proc 8; ext4 inode slab 8; dentry slab 3; buffer_head slab 3; jbd2 journal structures 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stat:17, stress-ng-pthre:9, cat:8
- region 8 block 4108 (Unmovable): 17 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; task: vma / maple tree slab 6; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; vmap_area slab (vmalloc bookkeeping) 1; dentry slab 1 — comms stress-ng-pthre:11, stress-ng-fork:4, sshd-session:1
- region 8 block 4109 (Unmovable): 3 pages; proc inodes / proc 1; dentry slab 1; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:2, bash:1
- region 8 block 4124 (Unmovable): 45 pages; task: SVE state 24; task: task_struct/mm/signal/files/cred slab (copy_process) 12; kmalloc other (unknown caller) 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vmap_area slab (vmalloc bookkeeping) 2; task: vma / maple tree slab 1 — comms stress-ng-pthre:38, stress-ng-fork:5, sync:2
- region 8 block 4125 (Unmovable): 33 pages; page_owner stackdepot (observer) 12; task: task_struct/mm/signal/files/cred slab (copy_process) 8; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 6; vmap_area slab (vmalloc bookkeeping) 3; task: vma / maple tree slab 2; task: page tables 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms stress-ng-pthre:12, sync:6, kworker/u32:1:4
- region 8 block 4330 (Unmovable): 5 pages; kmalloc other (unknown caller) 4; task: task_struct/mm/signal/files/cred slab (copy_process) 1 — comms stress-ng-pthre:4, stress-ng-fork:1

| category | site (first 3 frames) | pages in new blocks | blocks |
|---|---|---|---|
| task: task_struct/mm/signal/files/cred slab (copy_process) | `copy_process <- kernel_clone <- __do_sys_clone3` | 202 | 21 |
| task: SVE state | `sve_alloc <- do_sve_acc <- el0_sve_acc` | 136 | 12 |
| ext4 inode slab | `ext4_alloc_inode <- alloc_inode <- iget_locked` | 96 | 7 |
| page_owner stackdepot (observer) | `register_dummy_stack <- init_page_owner <- page_ext_init` | 96 | 17 |
| vmap_area slab (vmalloc bookkeeping) | `alloc_vmap_area <- __get_vm_area_node <- copy_process` | 74 | 34 |
| buffer_head slab | `alloc_slab_obj_exts <- __memcg_slab_post_alloc_hook <- alloc_buffer_head` | 68 | 8 |
| block I/O (bio, request, mempool) | `bio_alloc_bioset <- ext4_bio_write_folio <- mpage_submit_folio` | 66 | 9 |
| other inode slab (debugfs, tracefs, shmem, sock, pipe) | `sock_alloc_inode <- alloc_inode <- sock_alloc` | 56 | 5 |
| vmalloc page tables (kernel PTEs for vmap areas, permanent) | `__pte_alloc_kernel <- vmap_small_pages_range_noflush <- __vmap_pages_range_noflush` | 53 | 17 |
| proc inodes / proc | `alloc_inode <- path_from_stashed <- ns_get_path` | 48 | 9 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `copy_process <- kernel_clone <- __do_sys_clone` | 48 | 6 |
| buffer_head slab | `alloc_buffer_head <- create_empty_buffers <- ext4_block_write_begin` | 47 | 16 |
| bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) | `bio_alloc_bioset <- __bh_submit <- __block_write_full_folio` | 42 | 14 |
| xarray / radix tree nodes | `xas_alloc <- xas_create <- xas_store` | 36 | 7 |
| task: vma / maple tree slab | `vm_area_dup <- dup_mmap <- copy_process` | 33 | 17 |
| buffer_head slab | `alloc_buffer_head <- jbd2_journal_write_metadata_buffer <- jbd2_journal_commit_transaction` | 25 | 14 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `alloc_pid <- copy_process <- kernel_clone` | 22 | 7 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `ext4_inode_attach_jinode <- ext4_file_open <- do_dentry_open` | 21 | 14 |
| xarray / radix tree nodes | `radix_tree_node_alloc.constprop.0 <- idr_get_free <- idr_alloc_u32` | 20 | 5 |
| jbd2 journal structures | `jbd2_journal_add_journal_head <- jbd2_journal_get_create_access <- __ext4_journal_get_create_access` | 19 | 10 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `ext4_free_blocks <- ext4_ext_remove_space <- ext4_ext_truncate` | 19 | 10 |
| dentry slab | `__d_alloc <- d_alloc_anon <- path_from_stashed` | 18 | 11 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `__es_insert_extent <- ext4_es_insert_delayed_extent <- ext4_da_get_block_prep` | 17 | 8 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `ext4_mb_new_blocks <- ext4_ext_map_blocks <- ext4_map_create_blocks` | 17 | 3 |
| dentry slab | `__d_alloc <- d_alloc <- lookup_one_qstr_excl` | 16 | 9 |
| jbd2 journal structures | `jbd2__journal_start <- __ext4_journal_start_sb <- ext4_do_writepages` | 16 | 10 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `dup_fd <- copy_process <- kernel_clone` | 16 | 3 |
| task: vma / maple tree slab | `__alloc_empty_sheaf <- __kfree_rcu_sheaf <- kvfree_call_rcu` | 16 | 4 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `futex_hash_allocate <- futex_hash_allocate_default <- copy_process` | 16 | 2 |
| jbd2 journal structures | `do_get_write_access <- jbd2_journal_get_write_access <- __ext4_journal_get_write_access` | 16 | 2 |

## `s9-slabshrink`: 52746 non-movable pages in 200 blocks, 6 regions (Δ vs `s8-compact`: -1718 pages, +0 blocks)

Per region (pages / blocks; new blocks = non-movable here, clean in `s0-boot`):

| region | `s0-boot` pages / blocks | `s9-slabshrink` pages / blocks | new blocks |
|---|---|---|---|
| 3 | 512 / 1 | 512 / 1 | 0 |
| 4 | 54412 / 145 | 51235 / 150 | 6 |
| 5 | 0 / 0 | 218 / 10 | 10 |
| 6 | 0 / 0 | 217 / 13 | 13 |
| 7 | 0 / 0 | 501 / 21 | 21 |
| 8 | 0 / 0 | 63 / 5 | 5 |

55 new blocks in regions {4: 6, 5: 10, 6: 13, 7: 21, 8: 5}; 1 reference blocks now clean.

| site category | pages `s0-boot` | pages `s9-slabshrink` | Δ vs `s8-compact` | pages in new blocks | new blocks touched | regions | top comms in new blocks (pages) |
|---|---|---|---|---|---|---|---|
| buffer_head slab | 1064 | 383 | -14 | 138 | 25 | 4 | bash:59, dd:52, jbd2/vda-8:25 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | 1250 | 1381 | -589 | 124 | 15 | 5 | stress-ng-pthre:83, stress-ng-fork:17, collect2:16 |
| ext4 inode slab | 266 | 282 | -8 | 104 | 7 | 3 | rm:48, cat:32, stat:16 |
| page_owner stackdepot (observer) | 37014 | 37231 | -8 | 96 | 17 | 5 | stress-ng-vm:12, bash:12, stress-ng-pthre:12 |
| task: SVE state | 8 | 216 | -104 | 80 | 8 | 4 | stress-ng-pthre:80 |
| vmap_area slab (vmalloc bookkeeping) | 61 | 323 | -10 | 79 | 34 | 5 | stress-ng-pthre:75, stress-ng-fork:2, gcc:1 |
| bdev page cache: ext4 inode table (__getblk_slow) | 720 | 500 | +498 | 71 | 28 | 5 | sleep:46, python3:15, bash:10 |
| proc inodes / proc | 283 | 327 | -30 | 57 | 11 | 4 | stress-ng-pthre:48, pgrep:4, ps:4 |
| vmalloc page tables (kernel PTEs for vmap areas, permanent) | 6 | 223 | +0 | 53 | 17 | 4 | stress-ng-pthre:53 |
| xarray / radix tree nodes | 300 | 276 | -12 | 52 | 10 | 4 | stress-ng-pthre:12, jbd2/vda-8:12, cc1:8 |
| other inode slab (debugfs, tracefs, shmem, sock, pipe) | 531 | 549 | -90 | 49 | 6 | 3 | stat:40, bash:9 |
| task: vma / maple tree slab | 280 | 378 | -74 | 45 | 20 | 5 | stress-ng-fork:22, stress-ng-pthre:22, ld:1 |
| dentry slab | 928 | 527 | -15 | 42 | 16 | 3 | stress-ng-pthre:18, rm:16, sshd-session:3 |
| bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) | 283 | 215 | -8 | 42 | 14 | 4 | sync:42 |
| block I/O (bio, request, mempool) | 399 | 216 | -312 | 41 | 14 | 4 | kworker/u32:1:8, sleep:8, bash:8 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | 32 | 51 | -167 | 25 | 17 | 3 | bash:17, find:4, kworker/u32:1:2 |
| network (sk, skb, sockets, page_pool, netlink) | 438 | 385 | -73 | 16 | 2 | 2 | sshd-session:8, stat:8 |
| exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) | 233 | 254 | -15 | 6 | 5 | 3 | sshd-session:3, cat:1, stress-ng-pthre:1 |
| task: page tables | 48 | 49 | +1 | 5 | 5 | 3 | sshd-session:4, gzip:1 |
| jbd2 journal structures | 33 | 5 | -116 | 5 | 3 | 3 | bash:2, systemd-journal:2, ld:1 |
| workqueue / RCU / kthread | 60 | 96 | -11 | 4 | 1 | 1 | stress-ng-pthre:4 |
| bdev page cache: ext4 directory blocks (__getblk_slow) | 171 | 41 | +41 | 4 | 4 | 3 | python3:2, bash:1, sleep:1 |
| vfs other (files, mounts, names, pipes, epoll) | 169 | 163 | -36 | 3 | 3 | 3 | ld:2, bash:1 |
| nsfs / pidfs stashed inodes and dentries | 8 | 6 | -3 | 1 | 1 | 1 | stat:1 |
| boot/static (hashes, btf, bpf pack, cma, its, mempool init, ring buffer, probes) | 6184 | 6174 | -6 | 0 | 0 | 0 |  |
| kernfs/sysfs/cgroup (node, inode) | 2601 | 1464 | -163 | 0 | 0 | 0 |  |
| kmalloc other (unknown caller) | 658 | 356 | -354 | 0 | 0 | 0 |  |
| percpu chunks | 340 | 340 | +0 | 0 | 0 | 0 |  |
| memcg slab obj_ext | 81 | 128 | -8 | 0 | 0 | 0 |  |
| vmalloc other | 129 | 97 | -32 | 0 | 0 | 0 |  |
| other | 90 | 90 | +0 | 0 | 0 | 0 |  |
| tracing / ftrace / tracefs | 18 | 18 | +0 | 0 | 0 | 0 |  |
| bdev page cache: ext4 bitmaps / group desc / extents (__getblk_slow) | 2 | 2 | +0 | 0 | 0 | 0 |  |
| ext4 buddy cache (ext4_mb_init_group) | 236 | 0 | +0 | 0 | 0 | 0 |  |

New blocks whose only non-movable content is one category: other inode slab (debugfs, tracefs, shmem, sock, pipe): 1, task: vma / maple tree slab: 1, vmap_area slab (vmalloc bookkeeping): 1, bdev page cache: ext4 directory blocks (__getblk_slow): 1, page_owner stackdepot (observer): 1

Greedy: categories whose removal cleans the most remaining new blocks (ZONE_NORMAL = regions ≥ 4):

| step | remove category | new blocks cleaned | new blocks left | ZONE_NORMAL regions still tainted by new blocks | left per region |
|---|---|---|---|---|---|
| 1 | task: vma / maple tree slab | 1 | 54 | 5 | 4:6,5:9,6:13,7:21,8:5 |
| 2 | vmap_area slab (vmalloc bookkeeping) | 2 | 52 | 5 | 4:5,5:9,6:12,7:21,8:5 |
| 3 | bdev page cache: ext4 inode table (__getblk_slow) | 4 | 48 | 5 | 4:5,5:8,6:11,7:20,8:4 |
| 4 | page_owner stackdepot (observer) | 2 | 46 | 5 | 4:5,5:8,6:9,7:20,8:4 |
| 5 | vfs other (files, mounts, names, pipes, epoll) | 1 | 45 | 5 | 4:5,5:8,6:9,7:20,8:3 |
| 6 | vmalloc page tables (kernel PTEs for vmap areas, permanent) | 1 | 44 | 5 | 4:5,5:8,6:9,7:19,8:3 |
| 7 | other inode slab (debugfs, tracefs, shmem, sock, pipe) | 1 | 43 | 5 | 4:5,5:8,6:9,7:18,8:3 |
| 8 | network (sk, skb, sockets, page_pool, netlink) | 1 | 42 | 5 | 4:5,5:8,6:9,7:17,8:3 |
| 9 | bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) | 1 | 41 | 5 | 4:5,5:8,6:9,7:17,8:2 |
| 10 | exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) | 2 | 39 | 5 | 4:5,5:8,6:8,7:16,8:2 |
| 11 | task: task_struct/mm/signal/files/cred slab (copy_process) | 1 | 38 | 5 | 4:5,5:8,6:7,7:16,8:2 |
| 12 | task: SVE state | 2 | 36 | 5 | 4:5,5:8,6:5,7:16,8:2 |
| 13 | task: page tables | 2 | 34 | 5 | 4:5,5:8,6:4,7:15,8:2 |
| 14 | block I/O (bio, request, mempool) | 2 | 32 | 5 | 4:5,5:8,6:4,7:13,8:2 |
| 15 | buffer_head slab | 5 | 27 | 5 | 4:5,5:6,6:2,7:12,8:2 |
| 16 | ext4 other (extent status, mballoc prealloc, jinode, xattr) | 3 | 24 | 5 | 4:5,5:5,6:2,7:10,8:2 |
| 17 | dentry slab | 3 | 21 | 5 | 4:4,5:4,6:2,7:9,8:2 |
| 18 | bdev page cache: ext4 directory blocks (__getblk_slow) | 4 | 17 | 5 | 4:4,5:3,6:2,7:7,8:1 |
| 19 | proc inodes / proc | 2 | 15 | 4 | 4:3,5:3,6:2,7:7 |
| 20 | xarray / radix tree nodes | 3 | 12 | 4 | 4:2,5:3,6:1,7:6 |
| 21 | ext4 inode slab | 7 | 5 | 4 | 4:1,5:1,6:1,7:2 |
| 22 | jbd2 journal structures | 3 | 2 | 2 | 6:1,7:1 |
| 23 | nsfs / pidfs stashed inodes and dentries | 1 | 1 | 1 | 7:1 |
| 24 | workqueue / RCU / kthread | 1 | 0 | 0 |  |

New blocks in ZONE_NORMAL (block: pages, categories):

- region 4 block 2323 (Reclaimable): 45 pages; xarray / radix tree nodes 12; proc inodes / proc 8; ext4 inode slab 8; buffer_head slab 7; other inode slab (debugfs, tracefs, shmem, sock, pipe) 4; dentry slab 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; block I/O (bio, request, mempool) 1 — comms stress-ng-pthre:11, bash:10, cat:9
- region 4 block 2424 (Reclaimable): 27 pages; buffer_head slab 8; dentry slab 5; ext4 other (extent status, mballoc prealloc, jinode, xattr) 5; proc inodes / proc 4; jbd2 journal structures 3; block I/O (bio, request, mempool) 2 — comms bash:11, stress-ng-pthre:7, rm:2
- region 4 block 2476 (Unmovable): 29 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 16; page_owner stackdepot (observer) 8; vmap_area slab (vmalloc bookkeeping) 2; bdev page cache: ext4 inode table (__getblk_slow) 1; task: page tables 1; dentry slab 1 — comms stress-ng-pthre:10, collect2:8, stat:4
- region 4 block 2477 (Unmovable): 2 pages; task: vma / maple tree slab 1; vmap_area slab (vmalloc bookkeeping) 1 — comms ld:1, bash:1
- region 4 block 2486 (Reclaimable): 16 pages; dentry slab 6; proc inodes / proc 4; buffer_head slab 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; block I/O (bio, request, mempool) 1 — comms stress-ng-pthre:7, rm:3, bash:3
- region 4 block 2487 (Reclaimable): 24 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 12; xarray / radix tree nodes 4; proc inodes / proc 4; buffer_head slab 2; dentry slab 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stat:8, kworker/u32:3:5, bash:5
- region 5 block 2600 (Unmovable): 30 pages; vmalloc page tables (kernel PTEs for vmap areas, permanent) 8; vmap_area slab (vmalloc bookkeeping) 7; buffer_head slab 4; bdev page cache: ext4 inode table (__getblk_slow) 3; task: task_struct/mm/signal/files/cred slab (copy_process) 3; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 2; dentry slab 2; bdev page cache: ext4 directory blocks (__getblk_slow) 1 — comms stress-ng-pthre:17, dd:4, sshd-session:2
- region 5 block 2601 (Unmovable): 33 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; task: vma / maple tree slab 7; vmap_area slab (vmalloc bookkeeping) 6; bdev page cache: ext4 inode table (__getblk_slow) 4; page_owner stackdepot (observer) 4; block I/O (bio, request, mempool) 2; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:18, systemd-journal:5, sleep:4
- region 5 block 2664 (Reclaimable): 5 pages; buffer_head slab 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; dentry slab 1 — comms bash:2, jbd2/vda-8:2, stress-ng-pthre:1
- region 5 block 2665 (Reclaimable): 24 pages; ext4 inode slab 16; xarray / radix tree nodes 4; buffer_head slab 2; block I/O (bio, request, mempool) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms bash:11, rm:8, as:4
- region 5 block 2822 (Reclaimable): 15 pages; dentry slab 7; buffer_head slab 6; jbd2 journal structures 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms rm:5, jbd2/vda-8:4, bash:3
- region 5 block 2876 (Unmovable): 2 pages; vmap_area slab (vmalloc bookkeeping) 1; bdev page cache: ext4 inode table (__getblk_slow) 1 — comms stress-ng-pthre:1, sleep:1
- region 5 block 2931 (Reclaimable): 26 pages; ext4 inode slab 16; buffer_head slab 5; dentry slab 3; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms rm:17, bash:7, stress-ng-pthre:2
- region 5 block 2962 (Unmovable): 64 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 21; buffer_head slab 16; task: SVE state 8; vmap_area slab (vmalloc bookkeeping) 4; task: vma / maple tree slab 4; page_owner stackdepot (observer) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; block I/O (bio, request, mempool) 2; bdev page cache: ext4 inode table (__getblk_slow) 1 — comms stress-ng-pthre:29, bash:9, dd:8
- region 5 block 2963 (Unmovable): 18 pages; buffer_head slab 16; bdev page cache: ext4 inode table (__getblk_slow) 1; vmap_area slab (vmalloc bookkeeping) 1 — comms bash:8, dd:8, sleep:1
- region 5 block 2991 (Unmovable): 1 pages; task: vma / maple tree slab 1 — comms stress-ng-fork:1
- region 6 block 3190 (Unmovable): 39 pages; task: SVE state 16; task: task_struct/mm/signal/files/cred slab (copy_process) 10; page_owner stackdepot (observer) 4; bdev page cache: ext4 inode table (__getblk_slow) 3; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vmap_area slab (vmalloc bookkeeping) 2; task: page tables 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms stress-ng-pthre:27, bash:4, python3:3
- region 6 block 3191 (Unmovable): 5 pages; page_owner stackdepot (observer) 4; vmap_area slab (vmalloc bookkeeping) 1 — comms xargs:4, stress-ng-pthre:1
- region 6 block 3214 (Unmovable): 39 pages; page_owner stackdepot (observer) 8; vmalloc page tables (kernel PTEs for vmap areas, permanent) 6; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 6; bdev page cache: ext4 inode table (__getblk_slow) 5; buffer_head slab 4; task: vma / maple tree slab 4; vmap_area slab (vmalloc bookkeeping) 2; block I/O (bio, request, mempool) 2; task: task_struct/mm/signal/files/cred slab (copy_process) 1; vfs other (files, mounts, names, pipes, epoll) 1 — comms stress-ng-pthre:12, sync:6, sleep:5
- region 6 block 3215 (Unmovable): 51 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 16; buffer_head slab 8; block I/O (bio, request, mempool) 8; network (sk, skb, sockets, page_pool, netlink) 8; page_owner stackdepot (observer) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vmap_area slab (vmalloc bookkeeping) 1; bdev page cache: ext4 inode table (__getblk_slow) 1 — comms stress-ng-pthre:12, sshd-session:12, dd:8
- region 6 block 3240 (Unmovable): 13 pages; task: SVE state 8; task: task_struct/mm/signal/files/cred slab (copy_process) 4; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:13
- region 6 block 3384 (Unmovable): 6 pages; vmap_area slab (vmalloc bookkeeping) 3; bdev page cache: ext4 inode table (__getblk_slow) 3 — comms stress-ng-pthre:3, sleep:3
- region 6 block 3414 (Unmovable): 4 pages; vmap_area slab (vmalloc bookkeeping) 2; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; bdev page cache: ext4 inode table (__getblk_slow) 1 — comms stress-ng-pthre:2, sshd-session:1, python3:1
- region 6 block 3440 (Unmovable): 16 pages; task: SVE state 8; page_owner stackdepot (observer) 4; vmap_area slab (vmalloc bookkeeping) 3; task: vma / maple tree slab 1 — comms stress-ng-pthre:15, stress-ng-fork:1
- region 6 block 3441 (Unmovable): 4 pages; page_owner stackdepot (observer) 4 — comms bash:4
- region 6 block 3540 (Unmovable): 14 pages; proc inodes / proc 4; xarray / radix tree nodes 4; buffer_head slab 3; bdev page cache: ext4 inode table (__getblk_slow) 2; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:5, pgrep:4, bash:3
- region 6 block 3541 (Reclaimable): 15 pages; proc inodes / proc 8; xarray / radix tree nodes 4; buffer_head slab 2; nsfs / pidfs stashed inodes and dentries 1 — comms stress-ng-pthre:8, ps:4, bash:1
- region 6 block 3564 (Unmovable): 1 pages; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:1
- region 6 block 3565 (Unmovable): 10 pages; bdev page cache: ext4 inode table (__getblk_slow) 2; task: vma / maple tree slab 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vmap_area slab (vmalloc bookkeeping) 1; task: task_struct/mm/signal/files/cred slab (copy_process) 1 — comms stress-ng-pthre:3, stress-ng-fork:3, sleep:2
- region 7 block 3734 (Reclaimable): 26 pages; ext4 inode slab 8; xarray / radix tree nodes 8; other inode slab (debugfs, tracefs, shmem, sock, pipe) 8; buffer_head slab 2 — comms stat:16, jbd2/vda-8:6, stress-ng-pthre:4
- region 7 block 3735 (Reclaimable): 8 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 8 — comms stat:8
- region 7 block 3740 (Unmovable): 23 pages; task: SVE state 8; bdev page cache: ext4 inode table (__getblk_slow) 4; vmap_area slab (vmalloc bookkeeping) 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; task: vma / maple tree slab 1; task: task_struct/mm/signal/files/cred slab (copy_process) 1; task: page tables 1 — comms stress-ng-pthre:13, sleep:3, stress-ng-fork:2
- region 7 block 3741 (Unmovable): 16 pages; block I/O (bio, request, mempool) 8; vmap_area slab (vmalloc bookkeeping) 3; bdev page cache: ext4 inode table (__getblk_slow) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; dentry slab 1 — comms bash:10, stress-ng-pthre:3, sync:2
- region 7 block 3746 (Unmovable): 3 pages; task: vma / maple tree slab 1; bdev page cache: ext4 inode table (__getblk_slow) 1; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-fork:1, python3:1, stress-ng-pthre:1
- region 7 block 3780 (Unmovable): 22 pages; bdev page cache: ext4 inode table (__getblk_slow) 4; workqueue / RCU / kthread 4; page_owner stackdepot (observer) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; vmap_area slab (vmalloc bookkeeping) 3; task: vma / maple tree slab 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; vfs other (files, mounts, names, pipes, epoll) 1 — comms stress-ng-pthre:11, stress-ng-vm:4, sleep:3
- region 7 block 3781 (Unmovable): 20 pages; task: vma / maple tree slab 5; buffer_head slab 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; bdev page cache: ext4 inode table (__getblk_slow) 3; vmap_area slab (vmalloc bookkeeping) 1; task: page tables 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1; task: task_struct/mm/signal/files/cred slab (copy_process) 1 — comms stress-ng-pthre:6, dd:4, sync:4
- region 7 block 3782 (Unmovable): 44 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 17; page_owner stackdepot (observer) 8; vmap_area slab (vmalloc bookkeeping) 5; vmalloc page tables (kernel PTEs for vmap areas, permanent) 5; bdev page cache: ext4 inode table (__getblk_slow) 3; dentry slab 2; block I/O (bio, request, mempool) 2; task: vma / maple tree slab 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1 — comms stress-ng-pthre:19, bash:12, stress-ng-fork:5
- region 7 block 3783 (Unmovable): 32 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; bdev page cache: ext4 inode table (__getblk_slow) 5; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; page_owner stackdepot (observer) 4; task: vma / maple tree slab 3; vmap_area slab (vmalloc bookkeeping) 3; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; block I/O (bio, request, mempool) 2 — comms stress-ng-pthre:18, sync:4, stress-ng-fork:3
- region 7 block 3790 (Reclaimable): 11 pages; buffer_head slab 4; xarray / radix tree nodes 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; jbd2 journal structures 1; dentry slab 1 — comms bash:5, stress-ng-fork:4, jbd2/vda-8:1
- region 7 block 3791 (Reclaimable): 50 pages; ext4 inode slab 32; buffer_head slab 6; xarray / radix tree nodes 4; proc inodes / proc 4; dentry slab 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2 — comms rm:25, stat:8, bash:6
- region 7 block 3796 (Reclaimable): 29 pages; ext4 inode slab 16; xarray / radix tree nodes 4; proc inodes / proc 4; buffer_head slab 4; dentry slab 1 — comms cat:16, jbd2/vda-8:5, stress-ng-pthre:5
- region 7 block 3797 (Reclaimable): 24 pages; buffer_head slab 8; proc inodes / proc 8; xarray / radix tree nodes 4; dentry slab 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; block I/O (bio, request, mempool) 1 — comms stress-ng-pthre:9, jbd2/vda-8:8, bash:5
- region 7 block 3816 (Unmovable): 33 pages; buffer_head slab 8; task: SVE state 8; vmalloc page tables (kernel PTEs for vmap areas, permanent) 6; page_owner stackdepot (observer) 4; bdev page cache: ext4 inode table (__getblk_slow) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; vmap_area slab (vmalloc bookkeeping) 1; task: vma / maple tree slab 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1 — comms stress-ng-pthre:19, dd:8, sleep:2
- region 7 block 3817 (Unmovable): 35 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 9; buffer_head slab 8; page_owner stackdepot (observer) 8; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; task: page tables 1; bdev page cache: ext4 inode table (__getblk_slow) 1 — comms stress-ng-pthre:10, dd:8, sshd-session:5
- region 7 block 3828 (Unmovable): 29 pages; bdev page cache: ext4 inode table (__getblk_slow) 7; vmalloc page tables (kernel PTEs for vmap areas, permanent) 6; vmap_area slab (vmalloc bookkeeping) 5; page_owner stackdepot (observer) 4; task: vma / maple tree slab 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1 — comms stress-ng-pthre:15, sleep:6, ld:4
- region 7 block 3829 (Unmovable): 27 pages; page_owner stackdepot (observer) 8; network (sk, skb, sockets, page_pool, netlink) 8; bdev page cache: ext4 inode table (__getblk_slow) 5; vmap_area slab (vmalloc bookkeeping) 3; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; task: vma / maple tree slab 1 — comms stat:8, stress-ng-pthre:5, sleep:5
- region 7 block 3846 (Unmovable): 5 pages; vmap_area slab (vmalloc bookkeeping) 2; bdev page cache: ext4 inode table (__getblk_slow) 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms stress-ng-pthre:3, sleep:1, python3:1
- region 7 block 3847 (Unmovable): 21 pages; block I/O (bio, request, mempool) 8; task: SVE state 8; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; bdev page cache: ext4 inode table (__getblk_slow) 1; task: vma / maple tree slab 1; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:9, kworker/u32:1:8, sync:2
- region 7 block 3852 (Reclaimable): 4 pages; buffer_head slab 2; block I/O (bio, request, mempool) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms bash:3, cat:1
- region 7 block 3853 (Reclaimable): 39 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 16; proc inodes / proc 8; ext4 inode slab 8; dentry slab 3; buffer_head slab 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stat:17, stress-ng-pthre:9, cat:8
- region 8 block 4108 (Unmovable): 5 pages; task: vma / maple tree slab 3; vfs other (files, mounts, names, pipes, epoll) 1; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-fork:3, bash:1, stress-ng-pthre:1
- region 8 block 4109 (Unmovable): 2 pages; bdev page cache: ext4 inode table (__getblk_slow) 1; vmap_area slab (vmalloc bookkeeping) 1 — comms python3:1, stress-ng-pthre:1
- region 8 block 4124 (Unmovable): 30 pages; task: SVE state 16; task: task_struct/mm/signal/files/cred slab (copy_process) 8; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vmap_area slab (vmalloc bookkeeping) 2; task: vma / maple tree slab 1; proc inodes / proc 1 — comms stress-ng-pthre:26, sync:2, stress-ng-fork:1
- region 8 block 4125 (Unmovable): 25 pages; page_owner stackdepot (observer) 12; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 6; vmap_area slab (vmalloc bookkeeping) 3; bdev page cache: ext4 inode table (__getblk_slow) 2; task: vma / maple tree slab 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms sync:6, stress-ng-pthre:4, kworker/u32:1:4
- region 8 block 4330 (Unmovable): 1 pages; bdev page cache: ext4 directory blocks (__getblk_slow) 1 — comms python3:1

| category | site (first 3 frames) | pages in new blocks | blocks |
|---|---|---|---|
| ext4 inode slab | `ext4_alloc_inode <- alloc_inode <- iget_locked` | 96 | 7 |
| page_owner stackdepot (observer) | `register_dummy_stack <- init_page_owner <- page_ext_init` | 96 | 17 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `copy_process <- kernel_clone <- __do_sys_clone3` | 89 | 10 |
| task: SVE state | `sve_alloc <- do_sve_acc <- el0_sve_acc` | 80 | 8 |
| vmap_area slab (vmalloc bookkeeping) | `alloc_vmap_area <- __get_vm_area_node <- copy_process` | 72 | 33 |
| bdev page cache: ext4 inode table (__getblk_slow) | `filemap_alloc_folio_noprof.part.0 <- __filemap_get_folio_mpol <- __getblk_slow` | 71 | 28 |
| buffer_head slab | `alloc_slab_obj_exts <- __memcg_slab_post_alloc_hook <- alloc_buffer_head` | 68 | 8 |
| vmalloc page tables (kernel PTEs for vmap areas, permanent) | `__pte_alloc_kernel <- vmap_small_pages_range_noflush <- __vmap_pages_range_noflush` | 53 | 17 |
| proc inodes / proc | `alloc_inode <- path_from_stashed <- ns_get_path` | 48 | 9 |
| buffer_head slab | `alloc_buffer_head <- create_empty_buffers <- ext4_block_write_begin` | 44 | 16 |
| bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) | `bio_alloc_bioset <- __bh_submit <- __block_write_full_folio` | 42 | 14 |
| other inode slab (debugfs, tracefs, shmem, sock, pipe) | `sock_alloc_inode <- alloc_inode <- sock_alloc` | 40 | 4 |
| xarray / radix tree nodes | `xas_alloc <- xas_create <- xas_store` | 32 | 6 |
| buffer_head slab | `alloc_buffer_head <- jbd2_journal_write_metadata_buffer <- jbd2_journal_commit_transaction` | 25 | 14 |
| task: vma / maple tree slab | `vm_area_dup <- dup_mmap <- copy_process` | 22 | 15 |
| xarray / radix tree nodes | `radix_tree_node_alloc.constprop.0 <- idr_get_free <- idr_alloc_u32` | 20 | 5 |
| dentry slab | `__d_alloc <- d_alloc_anon <- path_from_stashed` | 18 | 11 |
| dentry slab | `__d_alloc <- d_alloc <- lookup_one_qstr_excl` | 16 | 9 |
| task: vma / maple tree slab | `__alloc_empty_sheaf <- __kfree_rcu_sheaf <- kvfree_call_rcu` | 16 | 4 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `copy_process <- kernel_clone <- __do_sys_clone` | 16 | 2 |
| block I/O (bio, request, mempool) | `mempool_alloc_slab <- mempool_alloc_noprof <- sg_pool_alloc` | 16 | 2 |
| block I/O (bio, request, mempool) | `bio_alloc_bioset <- ext4_bio_write_folio <- mpage_submit_folio` | 10 | 2 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `__es_insert_extent <- ext4_es_cache_extent <- ext4_ext_map_blocks` | 9 | 9 |
| network (sk, skb, sockets, page_pool, netlink) | `skb_page_frag_refill <- sk_page_frag_refill <- tcp_sendmsg_locked` | 8 | 1 |
| other inode slab (debugfs, tracefs, shmem, sock, pipe) | `v9fs_alloc_inode <- alloc_inode <- iget5_locked` | 8 | 2 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `futex_hash_allocate <- futex_hash_allocate_default <- copy_process` | 8 | 1 |
| proc inodes / proc | `proc_alloc_inode <- alloc_inode <- new_inode` | 8 | 2 |
| ext4 inode slab | `ext4_alloc_inode <- alloc_inode <- new_inode` | 8 | 1 |
| network (sk, skb, sockets, page_pool, netlink) | `sk_prot_alloc.isra.0 <- sk_alloc <- unix_create1` | 8 | 1 |
| block I/O (bio, request, mempool) | `__es_insert_extent <- ext4_es_cache_extent <- ext4_cache_extents` | 7 | 6 |

## `s10-fsfreeze`: 52977 non-movable pages in 200 blocks, 6 regions (Δ vs `s9-slabshrink`: +231 pages, +0 blocks)

Per region (pages / blocks; new blocks = non-movable here, clean in `s0-boot`):

| region | `s0-boot` pages / blocks | `s10-fsfreeze` pages / blocks | new blocks |
|---|---|---|---|
| 3 | 512 / 1 | 512 / 1 | 0 |
| 4 | 54412 / 145 | 51425 / 150 | 6 |
| 5 | 0 / 0 | 232 / 10 | 10 |
| 6 | 0 / 0 | 223 / 13 | 13 |
| 7 | 0 / 0 | 516 / 21 | 21 |
| 8 | 0 / 0 | 69 / 5 | 5 |

55 new blocks in regions {4: 6, 5: 10, 6: 13, 7: 21, 8: 5}; 1 reference blocks now clean.

| site category | pages `s0-boot` | pages `s10-fsfreeze` | Δ vs `s9-slabshrink` | pages in new blocks | new blocks touched | regions | top comms in new blocks (pages) |
|---|---|---|---|---|---|---|---|
| buffer_head slab | 1064 | 383 | +0 | 138 | 25 | 4 | bash:59, dd:52, jbd2/vda-8:25 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | 1250 | 1389 | +8 | 124 | 15 | 5 | stress-ng-pthre:83, stress-ng-fork:17, collect2:16 |
| ext4 inode slab | 266 | 282 | +0 | 104 | 7 | 3 | rm:48, cat:32, stat:16 |
| page_owner stackdepot (observer) | 37014 | 37231 | +0 | 96 | 17 | 5 | stress-ng-vm:12, bash:12, stress-ng-pthre:12 |
| bdev page cache: ext4 inode table (__getblk_slow) | 720 | 532 | +32 | 84 | 28 | 5 | python3:30, sleep:26, bash:24 |
| task: SVE state | 8 | 216 | +0 | 80 | 8 | 4 | stress-ng-pthre:80 |
| vmap_area slab (vmalloc bookkeeping) | 61 | 323 | +0 | 79 | 34 | 5 | stress-ng-pthre:75, stress-ng-fork:2, gcc:1 |
| block I/O (bio, request, mempool) | 399 | 325 | +109 | 73 | 16 | 4 | sleep:16, kworker/u32:1:8, sshd-session:8 |
| proc inodes / proc | 283 | 349 | +22 | 57 | 11 | 4 | stress-ng-pthre:48, pgrep:4, ps:4 |
| vmalloc page tables (kernel PTEs for vmap areas, permanent) | 6 | 223 | +0 | 53 | 17 | 4 | stress-ng-pthre:53 |
| xarray / radix tree nodes | 300 | 276 | +0 | 52 | 10 | 4 | stress-ng-pthre:12, jbd2/vda-8:12, cc1:8 |
| other inode slab (debugfs, tracefs, shmem, sock, pipe) | 531 | 561 | +12 | 49 | 6 | 3 | stat:40, bash:9 |
| task: vma / maple tree slab | 280 | 378 | +0 | 45 | 20 | 5 | stress-ng-fork:22, stress-ng-pthre:22, ld:1 |
| bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) | 283 | 215 | +0 | 42 | 14 | 4 | sync:42 |
| dentry slab | 928 | 518 | -9 | 36 | 15 | 3 | rm:16, stress-ng-pthre:15, bash:2 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | 32 | 53 | +2 | 26 | 17 | 3 | bash:17, find:4, kworker/u32:1:2 |
| bdev page cache: ext4 directory blocks (__getblk_slow) | 171 | 41 | +0 | 9 | 7 | 2 | python3:8, bash:1 |
| network (sk, skb, sockets, page_pool, netlink) | 438 | 424 | +39 | 8 | 1 | 1 | stat:8 |
| exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) | 233 | 257 | +3 | 8 | 6 | 4 | sshd-session:4, cat:1, stress-ng-pthre:1 |
| jbd2 journal structures | 33 | 10 | +5 | 6 | 4 | 3 | bash:2, systemd-journal:2, ld:1 |
| workqueue / RCU / kthread | 60 | 99 | +3 | 5 | 2 | 1 | stress-ng-pthre:4, kworker/u32:2:1 |
| vfs other (files, mounts, names, pipes, epoll) | 169 | 167 | +4 | 3 | 3 | 3 | ld:2, bash:1 |
| task: page tables | 48 | 46 | -3 | 3 | 2 | 2 | sshd-session:3 |
| boot/static (hashes, btf, bpf pack, cma, its, mempool init, ring buffer, probes) | 6184 | 6174 | +0 | 1 | 1 | 1 | bash:1 |
| nsfs / pidfs stashed inodes and dentries | 8 | 6 | +0 | 1 | 1 | 1 | stat:1 |
| kernfs/sysfs/cgroup (node, inode) | 2601 | 1464 | +0 | 0 | 0 | 0 |  |
| kmalloc other (unknown caller) | 658 | 360 | +4 | 0 | 0 | 0 |  |
| percpu chunks | 340 | 340 | +0 | 0 | 0 | 0 |  |
| memcg slab obj_ext | 81 | 128 | +0 | 0 | 0 | 0 |  |
| vmalloc other | 129 | 97 | +0 | 0 | 0 | 0 |  |
| other | 90 | 90 | +0 | 0 | 0 | 0 |  |
| tracing / ftrace / tracefs | 18 | 18 | +0 | 0 | 0 | 0 |  |
| bdev page cache: ext4 bitmaps / group desc / extents (__getblk_slow) | 2 | 2 | +0 | 0 | 0 | 0 |  |
| ext4 buddy cache (ext4_mb_init_group) | 236 | 0 | +0 | 0 | 0 | 0 |  |

New blocks whose only non-movable content is one category: vmap_area slab (vmalloc bookkeeping): 2, other inode slab (debugfs, tracefs, shmem, sock, pipe): 1, task: vma / maple tree slab: 1, bdev page cache: ext4 inode table (__getblk_slow): 1, page_owner stackdepot (observer): 1

Greedy: categories whose removal cleans the most remaining new blocks (ZONE_NORMAL = regions ≥ 4):

| step | remove category | new blocks cleaned | new blocks left | ZONE_NORMAL regions still tainted by new blocks | left per region |
|---|---|---|---|---|---|
| 1 | vmap_area slab (vmalloc bookkeeping) | 2 | 53 | 5 | 4:6,5:9,6:12,7:21,8:5 |
| 2 | bdev page cache: ext4 inode table (__getblk_slow) | 3 | 50 | 5 | 4:6,5:9,6:11,7:21,8:3 |
| 3 | task: vma / maple tree slab | 2 | 48 | 5 | 4:5,5:8,6:11,7:21,8:3 |
| 4 | page_owner stackdepot (observer) | 2 | 46 | 5 | 4:5,5:8,6:9,7:21,8:3 |
| 5 | other inode slab (debugfs, tracefs, shmem, sock, pipe) | 1 | 45 | 5 | 4:5,5:8,6:9,7:20,8:3 |
| 6 | task: task_struct/mm/signal/files/cred slab (copy_process) | 1 | 44 | 5 | 4:4,5:8,6:9,7:20,8:3 |
| 7 | task: SVE state | 2 | 42 | 5 | 4:4,5:8,6:7,7:20,8:3 |
| 8 | buffer_head slab | 1 | 41 | 5 | 4:4,5:7,6:7,7:20,8:3 |
| 9 | bdev page cache: ext4 directory blocks (__getblk_slow) | 1 | 40 | 5 | 4:4,5:7,6:7,7:19,8:3 |
| 10 | vmalloc page tables (kernel PTEs for vmap areas, permanent) | 1 | 39 | 5 | 4:4,5:7,6:7,7:18,8:3 |
| 11 | bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) | 3 | 36 | 5 | 4:4,5:7,6:5,7:17,8:3 |
| 12 | block I/O (bio, request, mempool) | 3 | 33 | 5 | 4:4,5:7,6:4,7:15,8:3 |
| 13 | ext4 other (extent status, mballoc prealloc, jinode, xattr) | 3 | 30 | 5 | 4:4,5:7,6:4,7:12,8:3 |
| 14 | exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) | 4 | 26 | 5 | 4:4,5:5,6:3,7:12,8:2 |
| 15 | dentry slab | 3 | 23 | 5 | 4:4,5:4,6:3,7:10,8:2 |
| 16 | vfs other (files, mounts, names, pipes, epoll) | 2 | 21 | 5 | 4:4,5:4,6:2,7:10,8:1 |
| 17 | proc inodes / proc | 2 | 19 | 4 | 4:3,5:4,6:2,7:10 |
| 18 | xarray / radix tree nodes | 3 | 16 | 4 | 4:2,5:4,6:1,7:9 |
| 19 | ext4 inode slab | 6 | 10 | 4 | 4:1,5:3,6:1,7:5 |
| 20 | jbd2 journal structures | 4 | 6 | 3 | 5:1,6:1,7:4 |
| 21 | workqueue / RCU / kthread | 2 | 4 | 3 | 5:1,6:1,7:2 |
| 22 | network (sk, skb, sockets, page_pool, netlink) | 1 | 3 | 3 | 5:1,6:1,7:1 |
| 23 | nsfs / pidfs stashed inodes and dentries | 1 | 2 | 2 | 5:1,7:1 |
| 24 | task: page tables | 1 | 1 | 1 | 7:1 |
| 25 | boot/static (hashes, btf, bpf pack, cma, its, mempool init, ring buffer, probes) | 1 | 0 | 0 |  |

New blocks in ZONE_NORMAL (block: pages, categories):

- region 4 block 2323 (Reclaimable): 45 pages; xarray / radix tree nodes 12; proc inodes / proc 8; ext4 inode slab 8; buffer_head slab 7; other inode slab (debugfs, tracefs, shmem, sock, pipe) 4; dentry slab 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; block I/O (bio, request, mempool) 1 — comms stress-ng-pthre:11, bash:10, cat:9
- region 4 block 2424 (Reclaimable): 28 pages; buffer_head slab 8; ext4 other (extent status, mballoc prealloc, jinode, xattr) 6; dentry slab 5; proc inodes / proc 4; jbd2 journal structures 3; block I/O (bio, request, mempool) 2 — comms bash:11, stress-ng-pthre:7, rm:2
- region 4 block 2476 (Unmovable): 27 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 16; page_owner stackdepot (observer) 8; vmap_area slab (vmalloc bookkeeping) 2; bdev page cache: ext4 inode table (__getblk_slow) 1 — comms stress-ng-pthre:10, collect2:8, stat:4
- region 4 block 2477 (Unmovable): 3 pages; task: vma / maple tree slab 1; bdev page cache: ext4 inode table (__getblk_slow) 1; vmap_area slab (vmalloc bookkeeping) 1 — comms bash:2, ld:1
- region 4 block 2486 (Reclaimable): 15 pages; dentry slab 5; proc inodes / proc 4; buffer_head slab 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; block I/O (bio, request, mempool) 1 — comms stress-ng-pthre:6, rm:3, bash:3
- region 4 block 2487 (Reclaimable): 24 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 12; xarray / radix tree nodes 4; proc inodes / proc 4; buffer_head slab 2; dentry slab 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stat:8, kworker/u32:3:5, bash:5
- region 5 block 2600 (Unmovable): 40 pages; vmalloc page tables (kernel PTEs for vmap areas, permanent) 8; block I/O (bio, request, mempool) 8; bdev page cache: ext4 inode table (__getblk_slow) 7; vmap_area slab (vmalloc bookkeeping) 7; buffer_head slab 4; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 3; task: task_struct/mm/signal/files/cred slab (copy_process) 3 — comms stress-ng-pthre:17, kworker/u32:2:8, dd:4
- region 5 block 2601 (Unmovable): 35 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; task: vma / maple tree slab 7; vmap_area slab (vmalloc bookkeeping) 6; bdev page cache: ext4 inode table (__getblk_slow) 6; page_owner stackdepot (observer) 4; block I/O (bio, request, mempool) 2; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:18, python3:5, systemd-journal:5
- region 5 block 2664 (Reclaimable): 5 pages; buffer_head slab 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; dentry slab 1 — comms bash:2, jbd2/vda-8:2, stress-ng-pthre:1
- region 5 block 2665 (Reclaimable): 24 pages; ext4 inode slab 16; xarray / radix tree nodes 4; buffer_head slab 2; block I/O (bio, request, mempool) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms bash:11, rm:8, as:4
- region 5 block 2822 (Reclaimable): 14 pages; dentry slab 6; buffer_head slab 6; jbd2 journal structures 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms rm:5, jbd2/vda-8:4, bash:3
- region 5 block 2876 (Unmovable): 1 pages; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:1
- region 5 block 2931 (Reclaimable): 26 pages; ext4 inode slab 16; buffer_head slab 5; dentry slab 2; jbd2 journal structures 1; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms rm:17, bash:7, stress-ng-pthre:1
- region 5 block 2962 (Unmovable): 68 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 21; buffer_head slab 16; task: SVE state 8; vmap_area slab (vmalloc bookkeeping) 4; task: vma / maple tree slab 4; page_owner stackdepot (observer) 4; bdev page cache: ext4 inode table (__getblk_slow) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; block I/O (bio, request, mempool) 2; task: page tables 1 — comms stress-ng-pthre:29, bash:9, dd:8
- region 5 block 2963 (Unmovable): 18 pages; buffer_head slab 16; bdev page cache: ext4 inode table (__getblk_slow) 1; vmap_area slab (vmalloc bookkeeping) 1 — comms bash:9, dd:8, stress-ng-pthre:1
- region 5 block 2991 (Unmovable): 1 pages; task: vma / maple tree slab 1 — comms stress-ng-fork:1
- region 6 block 3190 (Unmovable): 39 pages; task: SVE state 16; task: task_struct/mm/signal/files/cred slab (copy_process) 10; page_owner stackdepot (observer) 4; bdev page cache: ext4 inode table (__getblk_slow) 3; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vmap_area slab (vmalloc bookkeeping) 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1 — comms stress-ng-pthre:27, bash:4, python3:3
- region 6 block 3191 (Unmovable): 5 pages; page_owner stackdepot (observer) 4; vmap_area slab (vmalloc bookkeeping) 1 — comms xargs:4, stress-ng-pthre:1
- region 6 block 3214 (Unmovable): 40 pages; page_owner stackdepot (observer) 8; vmalloc page tables (kernel PTEs for vmap areas, permanent) 6; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 6; bdev page cache: ext4 inode table (__getblk_slow) 5; buffer_head slab 4; task: vma / maple tree slab 4; vmap_area slab (vmalloc bookkeeping) 2; block I/O (bio, request, mempool) 2; task: task_struct/mm/signal/files/cred slab (copy_process) 1; vfs other (files, mounts, names, pipes, epoll) 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1 — comms stress-ng-pthre:12, sync:6, dd:4
- region 6 block 3215 (Unmovable): 54 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 16; block I/O (bio, request, mempool) 16; buffer_head slab 8; bdev page cache: ext4 inode table (__getblk_slow) 4; page_owner stackdepot (observer) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:12, sshd-session:12, sleep:10
- region 6 block 3240 (Unmovable): 14 pages; task: SVE state 8; task: task_struct/mm/signal/files/cred slab (copy_process) 4; bdev page cache: ext4 inode table (__getblk_slow) 1; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:13, bash:1
- region 6 block 3384 (Unmovable): 6 pages; vmap_area slab (vmalloc bookkeeping) 3; bdev page cache: ext4 inode table (__getblk_slow) 3 — comms stress-ng-pthre:3, python3:2, bash:1
- region 6 block 3414 (Unmovable): 4 pages; vmap_area slab (vmalloc bookkeeping) 2; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; bdev page cache: ext4 inode table (__getblk_slow) 1 — comms stress-ng-pthre:2, sshd-session:1, sleep:1
- region 6 block 3440 (Unmovable): 16 pages; task: SVE state 8; page_owner stackdepot (observer) 4; vmap_area slab (vmalloc bookkeeping) 3; task: vma / maple tree slab 1 — comms stress-ng-pthre:15, stress-ng-fork:1
- region 6 block 3441 (Unmovable): 4 pages; page_owner stackdepot (observer) 4 — comms bash:4
- region 6 block 3540 (Unmovable): 15 pages; proc inodes / proc 4; xarray / radix tree nodes 4; buffer_head slab 3; bdev page cache: ext4 inode table (__getblk_slow) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 1; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:5, pgrep:4, bash:3
- region 6 block 3541 (Reclaimable): 15 pages; proc inodes / proc 8; xarray / radix tree nodes 4; buffer_head slab 2; nsfs / pidfs stashed inodes and dentries 1 — comms stress-ng-pthre:8, ps:4, bash:1
- region 6 block 3564 (Unmovable): 1 pages; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:1
- region 6 block 3565 (Unmovable): 10 pages; task: vma / maple tree slab 2; bdev page cache: ext4 inode table (__getblk_slow) 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vmap_area slab (vmalloc bookkeeping) 1; task: task_struct/mm/signal/files/cred slab (copy_process) 1 — comms stress-ng-pthre:3, stress-ng-fork:3, sleep:2
- region 7 block 3734 (Reclaimable): 26 pages; ext4 inode slab 8; xarray / radix tree nodes 8; other inode slab (debugfs, tracefs, shmem, sock, pipe) 8; buffer_head slab 2 — comms stat:16, jbd2/vda-8:6, stress-ng-pthre:4
- region 7 block 3735 (Reclaimable): 8 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 8 — comms stat:8
- region 7 block 3740 (Unmovable): 22 pages; task: SVE state 8; vmap_area slab (vmalloc bookkeeping) 4; bdev page cache: ext4 directory blocks (__getblk_slow) 3; bdev page cache: ext4 inode table (__getblk_slow) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1; task: vma / maple tree slab 1; task: task_struct/mm/signal/files/cred slab (copy_process) 1 — comms stress-ng-pthre:13, python3:3, stress-ng-fork:2
- region 7 block 3741 (Unmovable): 17 pages; block I/O (bio, request, mempool) 8; vmap_area slab (vmalloc bookkeeping) 3; task: page tables 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; boot/static (hashes, btf, bpf pack, cma, its, mempool init, ring buffer, probes) 1; dentry slab 1 — comms bash:10, stress-ng-pthre:3, sshd-session:2
- region 7 block 3746 (Unmovable): 3 pages; task: vma / maple tree slab 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-fork:1, python3:1, stress-ng-pthre:1
- region 7 block 3780 (Unmovable): 25 pages; bdev page cache: ext4 inode table (__getblk_slow) 7; workqueue / RCU / kthread 4; page_owner stackdepot (observer) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; vmap_area slab (vmalloc bookkeeping) 3; task: vma / maple tree slab 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; vfs other (files, mounts, names, pipes, epoll) 1 — comms stress-ng-pthre:11, stress-ng-vm:4, python3:3
- region 7 block 3781 (Unmovable): 27 pages; block I/O (bio, request, mempool) 8; task: vma / maple tree slab 5; buffer_head slab 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; bdev page cache: ext4 inode table (__getblk_slow) 3; vmap_area slab (vmalloc bookkeeping) 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1; task: task_struct/mm/signal/files/cred slab (copy_process) 1 — comms sleep:9, stress-ng-pthre:6, dd:4
- region 7 block 3782 (Unmovable): 59 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 17; bdev page cache: ext4 inode table (__getblk_slow) 12; block I/O (bio, request, mempool) 10; page_owner stackdepot (observer) 8; vmap_area slab (vmalloc bookkeeping) 5; vmalloc page tables (kernel PTEs for vmap areas, permanent) 5; workqueue / RCU / kthread 1; task: vma / maple tree slab 1 — comms stress-ng-pthre:19, mkdir:12, bash:11
- region 7 block 3783 (Unmovable): 31 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; page_owner stackdepot (observer) 4; task: vma / maple tree slab 3; vmap_area slab (vmalloc bookkeeping) 3; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; bdev page cache: ext4 inode table (__getblk_slow) 2; block I/O (bio, request, mempool) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 1; dentry slab 1 — comms stress-ng-pthre:18, sync:4, stress-ng-fork:3
- region 7 block 3790 (Reclaimable): 11 pages; buffer_head slab 4; xarray / radix tree nodes 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; jbd2 journal structures 1; dentry slab 1 — comms bash:5, stress-ng-fork:4, jbd2/vda-8:1
- region 7 block 3791 (Reclaimable): 50 pages; ext4 inode slab 32; buffer_head slab 6; xarray / radix tree nodes 4; proc inodes / proc 4; dentry slab 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2 — comms rm:25, stat:8, bash:6
- region 7 block 3796 (Reclaimable): 29 pages; ext4 inode slab 16; xarray / radix tree nodes 4; proc inodes / proc 4; buffer_head slab 4; dentry slab 1 — comms cat:16, jbd2/vda-8:5, stress-ng-pthre:5
- region 7 block 3797 (Reclaimable): 24 pages; buffer_head slab 8; proc inodes / proc 8; xarray / radix tree nodes 4; dentry slab 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; block I/O (bio, request, mempool) 1 — comms stress-ng-pthre:9, jbd2/vda-8:8, bash:5
- region 7 block 3816 (Unmovable): 34 pages; buffer_head slab 8; task: SVE state 8; vmalloc page tables (kernel PTEs for vmap areas, permanent) 6; page_owner stackdepot (observer) 4; bdev page cache: ext4 inode table (__getblk_slow) 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; vmap_area slab (vmalloc bookkeeping) 1; task: vma / maple tree slab 1 — comms stress-ng-pthre:19, dd:8, kworker/u32:1:2
- region 7 block 3817 (Unmovable): 34 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 9; buffer_head slab 8; page_owner stackdepot (observer) 8; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; bdev page cache: ext4 inode table (__getblk_slow) 1 — comms stress-ng-pthre:10, dd:8, sshd-session:4
- region 7 block 3828 (Unmovable): 26 pages; vmalloc page tables (kernel PTEs for vmap areas, permanent) 6; vmap_area slab (vmalloc bookkeeping) 5; page_owner stackdepot (observer) 4; task: vma / maple tree slab 4; bdev page cache: ext4 inode table (__getblk_slow) 3; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; dentry slab 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1 — comms stress-ng-pthre:15, ld:4, sshd-session:2
- region 7 block 3829 (Unmovable): 22 pages; page_owner stackdepot (observer) 8; network (sk, skb, sockets, page_pool, netlink) 8; vmap_area slab (vmalloc bookkeeping) 3; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; task: vma / maple tree slab 1 — comms stat:8, stress-ng-pthre:5, mkdir:4
- region 7 block 3846 (Unmovable): 5 pages; vmap_area slab (vmalloc bookkeeping) 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1; bdev page cache: ext4 inode table (__getblk_slow) 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1 — comms stress-ng-pthre:3, python3:2
- region 7 block 3847 (Unmovable): 20 pages; block I/O (bio, request, mempool) 8; task: SVE state 8; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; task: vma / maple tree slab 1; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:9, kworker/u32:1:8, sync:2
- region 7 block 3852 (Reclaimable): 4 pages; buffer_head slab 2; block I/O (bio, request, mempool) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms bash:3, cat:1
- region 7 block 3853 (Reclaimable): 39 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 16; proc inodes / proc 8; ext4 inode slab 8; dentry slab 3; buffer_head slab 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stat:17, stress-ng-pthre:9, cat:8
- region 8 block 4108 (Unmovable): 9 pages; bdev page cache: ext4 inode table (__getblk_slow) 3; task: vma / maple tree slab 3; vfs other (files, mounts, names, pipes, epoll) 1; vmap_area slab (vmalloc bookkeeping) 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1 — comms stress-ng-fork:3, bash:2, sleep:1
- region 8 block 4109 (Unmovable): 2 pages; bdev page cache: ext4 inode table (__getblk_slow) 1; vmap_area slab (vmalloc bookkeeping) 1 — comms python3:1, stress-ng-pthre:1
- region 8 block 4124 (Unmovable): 31 pages; task: SVE state 16; task: task_struct/mm/signal/files/cred slab (copy_process) 8; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vmap_area slab (vmalloc bookkeeping) 2; task: vma / maple tree slab 1; proc inodes / proc 1; bdev page cache: ext4 inode table (__getblk_slow) 1 — comms stress-ng-pthre:26, sync:2, stress-ng-fork:1
- region 8 block 4125 (Unmovable): 26 pages; page_owner stackdepot (observer) 12; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 6; vmap_area slab (vmalloc bookkeeping) 3; bdev page cache: ext4 inode table (__getblk_slow) 2; task: vma / maple tree slab 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1 — comms sync:6, stress-ng-pthre:4, kworker/u32:1:4
- region 8 block 4330 (Unmovable): 1 pages; bdev page cache: ext4 inode table (__getblk_slow) 1 — comms python3:1

| category | site (first 3 frames) | pages in new blocks | blocks |
|---|---|---|---|
| ext4 inode slab | `ext4_alloc_inode <- alloc_inode <- iget_locked` | 96 | 7 |
| page_owner stackdepot (observer) | `register_dummy_stack <- init_page_owner <- page_ext_init` | 96 | 17 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `copy_process <- kernel_clone <- __do_sys_clone3` | 89 | 10 |
| bdev page cache: ext4 inode table (__getblk_slow) | `filemap_alloc_folio_noprof.part.0 <- __filemap_get_folio_mpol <- __getblk_slow` | 84 | 28 |
| task: SVE state | `sve_alloc <- do_sve_acc <- el0_sve_acc` | 80 | 8 |
| vmap_area slab (vmalloc bookkeeping) | `alloc_vmap_area <- __get_vm_area_node <- copy_process` | 72 | 33 |
| buffer_head slab | `alloc_slab_obj_exts <- __memcg_slab_post_alloc_hook <- alloc_buffer_head` | 68 | 8 |
| vmalloc page tables (kernel PTEs for vmap areas, permanent) | `__pte_alloc_kernel <- vmap_small_pages_range_noflush <- __vmap_pages_range_noflush` | 53 | 17 |
| proc inodes / proc | `alloc_inode <- path_from_stashed <- ns_get_path` | 48 | 9 |
| buffer_head slab | `alloc_buffer_head <- create_empty_buffers <- ext4_block_write_begin` | 44 | 16 |
| bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) | `bio_alloc_bioset <- __bh_submit <- __block_write_full_folio` | 42 | 14 |
| other inode slab (debugfs, tracefs, shmem, sock, pipe) | `sock_alloc_inode <- alloc_inode <- sock_alloc` | 40 | 4 |
| xarray / radix tree nodes | `xas_alloc <- xas_create <- xas_store` | 32 | 6 |
| buffer_head slab | `alloc_buffer_head <- jbd2_journal_write_metadata_buffer <- jbd2_journal_commit_transaction` | 25 | 14 |
| block I/O (bio, request, mempool) | `mempool_alloc_slab <- mempool_alloc_noprof <- sg_pool_alloc` | 24 | 3 |
| task: vma / maple tree slab | `vm_area_dup <- dup_mmap <- copy_process` | 22 | 15 |
| xarray / radix tree nodes | `radix_tree_node_alloc.constprop.0 <- idr_get_free <- idr_alloc_u32` | 20 | 5 |
| block I/O (bio, request, mempool) | `bio_alloc_bioset <- ext4_bio_write_folio <- mpage_submit_folio` | 18 | 3 |
| dentry slab | `__d_alloc <- d_alloc <- lookup_one_qstr_excl` | 16 | 9 |
| task: vma / maple tree slab | `__alloc_empty_sheaf <- __kfree_rcu_sheaf <- kvfree_call_rcu` | 16 | 4 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `copy_process <- kernel_clone <- __do_sys_clone` | 16 | 2 |
| dentry slab | `__d_alloc <- d_alloc_anon <- path_from_stashed` | 15 | 10 |
| block I/O (bio, request, mempool) | `virtqueue_add_split <- virtqueue_add_sgs <- virtblk_add_req` | 10 | 2 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `__es_insert_extent <- ext4_es_cache_extent <- ext4_ext_map_blocks` | 9 | 9 |
| bdev page cache: ext4 directory blocks (__getblk_slow) | `filemap_alloc_folio_noprof.part.0 <- __filemap_get_folio_mpol <- __getblk_slow` | 9 | 7 |
| block I/O (bio, request, mempool) | `bio_alloc_bioset <- ext4_mpage_readpages.constprop.0 <- ext4_readahead` | 8 | 1 |
| other inode slab (debugfs, tracefs, shmem, sock, pipe) | `v9fs_alloc_inode <- alloc_inode <- iget5_locked` | 8 | 2 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `futex_hash_allocate <- futex_hash_allocate_default <- copy_process` | 8 | 1 |
| proc inodes / proc | `proc_alloc_inode <- alloc_inode <- new_inode` | 8 | 2 |
| ext4 inode slab | `ext4_alloc_inode <- alloc_inode <- new_inode` | 8 | 1 |

## `s11-compact`: 52415 non-movable pages in 199 blocks, 6 regions (Δ vs `s10-fsfreeze`: -562 pages, -1 blocks)

Per region (pages / blocks; new blocks = non-movable here, clean in `s0-boot`):

| region | `s0-boot` pages / blocks | `s11-compact` pages / blocks | new blocks |
|---|---|---|---|
| 3 | 512 / 1 | 512 / 1 | 0 |
| 4 | 54412 / 145 | 50957 / 150 | 6 |
| 5 | 0 / 0 | 212 / 10 | 10 |
| 6 | 0 / 0 | 198 / 13 | 13 |
| 7 | 0 / 0 | 477 / 21 | 21 |
| 8 | 0 / 0 | 59 / 4 | 4 |

54 new blocks in regions {4: 6, 5: 10, 6: 13, 7: 21, 8: 4}; 1 reference blocks now clean.

| site category | pages `s0-boot` | pages `s11-compact` | Δ vs `s10-fsfreeze` | pages in new blocks | new blocks touched | regions | top comms in new blocks (pages) |
|---|---|---|---|---|---|---|---|
| buffer_head slab | 1064 | 383 | +0 | 138 | 25 | 4 | bash:59, dd:52, jbd2/vda-8:25 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | 1250 | 1389 | +0 | 124 | 15 | 5 | stress-ng-pthre:83, stress-ng-fork:17, collect2:16 |
| ext4 inode slab | 266 | 282 | +0 | 104 | 7 | 3 | rm:48, cat:32, stat:16 |
| page_owner stackdepot (observer) | 37014 | 37231 | +0 | 96 | 17 | 5 | stress-ng-vm:12, bash:12, stress-ng-pthre:12 |
| task: SVE state | 8 | 216 | +0 | 80 | 8 | 4 | stress-ng-pthre:80 |
| vmap_area slab (vmalloc bookkeeping) | 61 | 323 | +0 | 79 | 34 | 5 | stress-ng-pthre:75, stress-ng-fork:2, gcc:1 |
| block I/O (bio, request, mempool) | 399 | 329 | +4 | 73 | 16 | 4 | sleep:16, kworker/u32:1:8, sshd-session:8 |
| proc inodes / proc | 283 | 358 | +9 | 57 | 11 | 4 | stress-ng-pthre:48, pgrep:4, ps:4 |
| vmalloc page tables (kernel PTEs for vmap areas, permanent) | 6 | 223 | +0 | 53 | 17 | 4 | stress-ng-pthre:53 |
| xarray / radix tree nodes | 300 | 276 | +0 | 52 | 10 | 4 | stress-ng-pthre:12, jbd2/vda-8:12, cc1:8 |
| other inode slab (debugfs, tracefs, shmem, sock, pipe) | 531 | 561 | +0 | 49 | 6 | 3 | stat:40, bash:9 |
| task: vma / maple tree slab | 280 | 376 | -2 | 45 | 20 | 5 | stress-ng-fork:22, stress-ng-pthre:22, ld:1 |
| bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) | 283 | 215 | +0 | 42 | 14 | 4 | sync:42 |
| dentry slab | 928 | 518 | +0 | 38 | 16 | 3 | rm:16, stress-ng-pthre:15, bash:3 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | 32 | 53 | +0 | 26 | 17 | 3 | bash:17, find:4, kworker/u32:1:2 |
| network (sk, skb, sockets, page_pool, netlink) | 438 | 424 | +0 | 8 | 1 | 1 | stat:8 |
| jbd2 journal structures | 33 | 10 | +0 | 6 | 4 | 3 | bash:2, systemd-journal:2, ld:1 |
| workqueue / RCU / kthread | 60 | 99 | +0 | 5 | 2 | 1 | stress-ng-pthre:4, kworker/u32:2:1 |
| exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) | 233 | 257 | +0 | 4 | 4 | 2 | gzip:2, stress-ng-pthre:1, systemd-journal:1 |
| vfs other (files, mounts, names, pipes, epoll) | 169 | 165 | -2 | 4 | 4 | 3 | ld:2, bash:1, cat:1 |
| task: page tables | 48 | 47 | +1 | 2 | 2 | 1 | gzip:1, sshd-session:1 |
| nsfs / pidfs stashed inodes and dentries | 8 | 7 | +1 | 1 | 1 | 1 | stat:1 |
| boot/static (hashes, btf, bpf pack, cma, its, mempool init, ring buffer, probes) | 6184 | 6172 | -2 | 0 | 0 | 0 |  |
| kernfs/sysfs/cgroup (node, inode) | 2601 | 1464 | +0 | 0 | 0 | 0 |  |
| kmalloc other (unknown caller) | 658 | 360 | +0 | 0 | 0 | 0 |  |
| percpu chunks | 340 | 340 | +0 | 0 | 0 | 0 |  |
| memcg slab obj_ext | 81 | 128 | +0 | 0 | 0 | 0 |  |
| vmalloc other | 129 | 97 | +0 | 0 | 0 | 0 |  |
| other | 90 | 90 | +0 | 0 | 0 | 0 |  |
| tracing / ftrace / tracefs | 18 | 18 | +0 | 0 | 0 | 0 |  |
| bdev page cache: ext4 inode table (__getblk_slow) | 720 | 2 | -530 | 0 | 0 | 0 |  |
| bdev page cache: ext4 bitmaps / group desc / extents (__getblk_slow) | 2 | 2 | +0 | 0 | 0 | 0 |  |
| ext4 buddy cache (ext4_mb_init_group) | 236 | 0 | +0 | 0 | 0 | 0 |  |
| bdev page cache: ext4 directory blocks (__getblk_slow) | 171 | 0 | -41 | 0 | 0 | 0 |  |

New blocks whose only non-movable content is one category: vmap_area slab (vmalloc bookkeeping): 5, other inode slab (debugfs, tracefs, shmem, sock, pipe): 1, task: vma / maple tree slab: 1, page_owner stackdepot (observer): 1

Greedy: categories whose removal cleans the most remaining new blocks (ZONE_NORMAL = regions ≥ 4):

| step | remove category | new blocks cleaned | new blocks left | ZONE_NORMAL regions still tainted by new blocks | left per region |
|---|---|---|---|---|---|
| 1 | vmap_area slab (vmalloc bookkeeping) | 5 | 49 | 5 | 4:6,5:9,6:10,7:21,8:3 |
| 2 | task: vma / maple tree slab | 3 | 46 | 5 | 4:5,5:8,6:10,7:20,8:3 |
| 3 | page_owner stackdepot (observer) | 2 | 44 | 5 | 4:5,5:8,6:8,7:20,8:3 |
| 4 | vfs other (files, mounts, names, pipes, epoll) | 1 | 43 | 5 | 4:5,5:8,6:8,7:20,8:2 |
| 5 | vmalloc page tables (kernel PTEs for vmap areas, permanent) | 1 | 42 | 5 | 4:5,5:8,6:8,7:19,8:2 |
| 6 | other inode slab (debugfs, tracefs, shmem, sock, pipe) | 1 | 41 | 5 | 4:5,5:8,6:8,7:18,8:2 |
| 7 | network (sk, skb, sockets, page_pool, netlink) | 1 | 40 | 5 | 4:5,5:8,6:8,7:17,8:2 |
| 8 | task: task_struct/mm/signal/files/cred slab (copy_process) | 1 | 39 | 5 | 4:4,5:8,6:8,7:17,8:2 |
| 9 | bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) | 2 | 37 | 5 | 4:4,5:8,6:7,7:17,8:1 |
| 10 | task: SVE state | 4 | 33 | 5 | 4:4,5:8,6:4,7:16,8:1 |
| 11 | proc inodes / proc | 1 | 32 | 4 | 4:4,5:8,6:4,7:16 |
| 12 | block I/O (bio, request, mempool) | 1 | 31 | 4 | 4:4,5:8,6:4,7:15 |
| 13 | buffer_head slab | 4 | 27 | 4 | 4:4,5:6,6:2,7:15 |
| 14 | ext4 other (extent status, mballoc prealloc, jinode, xattr) | 2 | 25 | 4 | 4:4,5:6,6:2,7:13 |
| 15 | dentry slab | 3 | 22 | 4 | 4:3,5:5,6:2,7:12 |
| 16 | exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) | 4 | 18 | 4 | 4:3,5:3,6:2,7:10 |
| 17 | xarray / radix tree nodes | 3 | 15 | 4 | 4:2,5:3,6:1,7:9 |
| 18 | ext4 inode slab | 6 | 9 | 4 | 4:1,5:2,6:1,7:5 |
| 19 | jbd2 journal structures | 4 | 5 | 2 | 6:1,7:4 |
| 20 | task: page tables | 2 | 3 | 2 | 6:1,7:2 |
| 21 | workqueue / RCU / kthread | 2 | 1 | 1 | 6:1 |
| 22 | nsfs / pidfs stashed inodes and dentries | 1 | 0 | 0 |  |

New blocks in ZONE_NORMAL (block: pages, categories):

- region 4 block 2323 (Reclaimable): 45 pages; xarray / radix tree nodes 12; proc inodes / proc 8; ext4 inode slab 8; buffer_head slab 7; other inode slab (debugfs, tracefs, shmem, sock, pipe) 4; dentry slab 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; block I/O (bio, request, mempool) 1 — comms stress-ng-pthre:11, bash:10, cat:9
- region 4 block 2424 (Reclaimable): 28 pages; buffer_head slab 8; ext4 other (extent status, mballoc prealloc, jinode, xattr) 6; dentry slab 5; proc inodes / proc 4; jbd2 journal structures 3; block I/O (bio, request, mempool) 2 — comms bash:11, stress-ng-pthre:7, rm:2
- region 4 block 2476 (Unmovable): 26 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 16; page_owner stackdepot (observer) 8; vmap_area slab (vmalloc bookkeeping) 2 — comms stress-ng-pthre:10, collect2:8, stat:4
- region 4 block 2477 (Unmovable): 2 pages; task: vma / maple tree slab 1; vmap_area slab (vmalloc bookkeeping) 1 — comms ld:1, bash:1
- region 4 block 2486 (Reclaimable): 15 pages; dentry slab 5; proc inodes / proc 4; buffer_head slab 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; block I/O (bio, request, mempool) 1 — comms stress-ng-pthre:6, rm:3, bash:3
- region 4 block 2487 (Reclaimable): 24 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 12; xarray / radix tree nodes 4; proc inodes / proc 4; buffer_head slab 2; dentry slab 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stat:8, kworker/u32:3:5, bash:5
- region 5 block 2600 (Unmovable): 31 pages; vmalloc page tables (kernel PTEs for vmap areas, permanent) 8; block I/O (bio, request, mempool) 8; vmap_area slab (vmalloc bookkeeping) 7; buffer_head slab 4; task: task_struct/mm/signal/files/cred slab (copy_process) 3; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1 — comms stress-ng-pthre:17, kworker/u32:2:8, dd:4
- region 5 block 2601 (Unmovable): 30 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; task: vma / maple tree slab 7; vmap_area slab (vmalloc bookkeeping) 6; page_owner stackdepot (observer) 4; block I/O (bio, request, mempool) 2; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; dentry slab 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:18, systemd-journal:5, stress-ng-fork:3
- region 5 block 2664 (Reclaimable): 5 pages; buffer_head slab 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; dentry slab 1 — comms bash:2, jbd2/vda-8:2, stress-ng-pthre:1
- region 5 block 2665 (Reclaimable): 24 pages; ext4 inode slab 16; xarray / radix tree nodes 4; buffer_head slab 2; block I/O (bio, request, mempool) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms bash:11, rm:8, as:4
- region 5 block 2822 (Reclaimable): 14 pages; dentry slab 6; buffer_head slab 6; jbd2 journal structures 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms rm:5, jbd2/vda-8:4, bash:3
- region 5 block 2876 (Unmovable): 1 pages; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:1
- region 5 block 2931 (Reclaimable): 26 pages; ext4 inode slab 16; buffer_head slab 5; dentry slab 2; jbd2 journal structures 1; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms rm:17, bash:7, stress-ng-pthre:1
- region 5 block 2962 (Unmovable): 63 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 21; buffer_head slab 16; task: SVE state 8; vmap_area slab (vmalloc bookkeeping) 4; task: vma / maple tree slab 4; page_owner stackdepot (observer) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; block I/O (bio, request, mempool) 2 — comms stress-ng-pthre:29, bash:8, dd:8
- region 5 block 2963 (Unmovable): 17 pages; buffer_head slab 16; vmap_area slab (vmalloc bookkeeping) 1 — comms bash:8, dd:8, stress-ng-pthre:1
- region 5 block 2991 (Unmovable): 1 pages; task: vma / maple tree slab 1 — comms stress-ng-fork:1
- region 6 block 3190 (Unmovable): 35 pages; task: SVE state 16; task: task_struct/mm/signal/files/cred slab (copy_process) 10; page_owner stackdepot (observer) 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vmap_area slab (vmalloc bookkeeping) 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms stress-ng-pthre:27, bash:4, stress-ng-fork:2
- region 6 block 3191 (Unmovable): 5 pages; page_owner stackdepot (observer) 4; vmap_area slab (vmalloc bookkeeping) 1 — comms xargs:4, stress-ng-pthre:1
- region 6 block 3214 (Unmovable): 34 pages; page_owner stackdepot (observer) 8; vmalloc page tables (kernel PTEs for vmap areas, permanent) 6; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 6; buffer_head slab 4; task: vma / maple tree slab 4; vmap_area slab (vmalloc bookkeeping) 2; block I/O (bio, request, mempool) 2; task: task_struct/mm/signal/files/cred slab (copy_process) 1; vfs other (files, mounts, names, pipes, epoll) 1 — comms stress-ng-pthre:12, sync:6, dd:4
- region 6 block 3215 (Unmovable): 50 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 16; block I/O (bio, request, mempool) 16; buffer_head slab 8; page_owner stackdepot (observer) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:12, sshd-session:12, dd:8
- region 6 block 3240 (Unmovable): 13 pages; task: SVE state 8; task: task_struct/mm/signal/files/cred slab (copy_process) 4; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:13
- region 6 block 3384 (Unmovable): 3 pages; vmap_area slab (vmalloc bookkeeping) 3 — comms stress-ng-pthre:3
- region 6 block 3414 (Unmovable): 2 pages; vmap_area slab (vmalloc bookkeeping) 2 — comms stress-ng-pthre:2
- region 6 block 3440 (Unmovable): 16 pages; task: SVE state 8; page_owner stackdepot (observer) 4; vmap_area slab (vmalloc bookkeeping) 3; task: vma / maple tree slab 1 — comms stress-ng-pthre:15, stress-ng-fork:1
- region 6 block 3441 (Unmovable): 4 pages; page_owner stackdepot (observer) 4 — comms bash:4
- region 6 block 3540 (Unmovable): 12 pages; proc inodes / proc 4; xarray / radix tree nodes 4; buffer_head slab 3; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:5, pgrep:4, bash:2
- region 6 block 3541 (Reclaimable): 15 pages; proc inodes / proc 8; xarray / radix tree nodes 4; buffer_head slab 2; nsfs / pidfs stashed inodes and dentries 1 — comms stress-ng-pthre:8, ps:4, bash:1
- region 6 block 3564 (Unmovable): 1 pages; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:1
- region 6 block 3565 (Unmovable): 8 pages; task: vma / maple tree slab 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vmap_area slab (vmalloc bookkeeping) 1; task: task_struct/mm/signal/files/cred slab (copy_process) 1 — comms stress-ng-pthre:3, stress-ng-fork:3, sync:2
- region 7 block 3734 (Reclaimable): 26 pages; ext4 inode slab 8; xarray / radix tree nodes 8; other inode slab (debugfs, tracefs, shmem, sock, pipe) 8; buffer_head slab 2 — comms stat:16, jbd2/vda-8:6, stress-ng-pthre:4
- region 7 block 3735 (Reclaimable): 8 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 8 — comms stat:8
- region 7 block 3740 (Unmovable): 17 pages; task: SVE state 8; vmap_area slab (vmalloc bookkeeping) 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1; task: vma / maple tree slab 1; task: task_struct/mm/signal/files/cred slab (copy_process) 1 — comms stress-ng-pthre:13, stress-ng-fork:2, sync:2
- region 7 block 3741 (Unmovable): 15 pages; block I/O (bio, request, mempool) 8; vmap_area slab (vmalloc bookkeeping) 3; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; dentry slab 1 — comms bash:9, stress-ng-pthre:3, sync:2
- region 7 block 3746 (Unmovable): 2 pages; task: vma / maple tree slab 1; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-fork:1, stress-ng-pthre:1
- region 7 block 3780 (Unmovable): 18 pages; workqueue / RCU / kthread 4; page_owner stackdepot (observer) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; vmap_area slab (vmalloc bookkeeping) 3; task: vma / maple tree slab 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; vfs other (files, mounts, names, pipes, epoll) 1 — comms stress-ng-pthre:11, stress-ng-vm:4, find:1
- region 7 block 3781 (Unmovable): 27 pages; block I/O (bio, request, mempool) 8; task: vma / maple tree slab 5; buffer_head slab 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; dentry slab 2; vmap_area slab (vmalloc bookkeeping) 1; task: page tables 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1; task: task_struct/mm/signal/files/cred slab (copy_process) 1 — comms sleep:8, stress-ng-pthre:6, dd:4
- region 7 block 3782 (Unmovable): 48 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 17; block I/O (bio, request, mempool) 10; page_owner stackdepot (observer) 8; vmap_area slab (vmalloc bookkeeping) 5; vmalloc page tables (kernel PTEs for vmap areas, permanent) 5; vfs other (files, mounts, names, pipes, epoll) 1; workqueue / RCU / kthread 1; task: vma / maple tree slab 1 — comms stress-ng-pthre:19, mkdir:12, bash:8
- region 7 block 3783 (Unmovable): 28 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; page_owner stackdepot (observer) 4; task: vma / maple tree slab 3; vmap_area slab (vmalloc bookkeeping) 3; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; block I/O (bio, request, mempool) 2; dentry slab 1 — comms stress-ng-pthre:18, sync:4, stress-ng-fork:3
- region 7 block 3790 (Reclaimable): 11 pages; buffer_head slab 4; xarray / radix tree nodes 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; jbd2 journal structures 1; dentry slab 1 — comms bash:5, stress-ng-fork:4, jbd2/vda-8:1
- region 7 block 3791 (Reclaimable): 50 pages; ext4 inode slab 32; buffer_head slab 6; xarray / radix tree nodes 4; proc inodes / proc 4; dentry slab 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2 — comms rm:25, stat:8, bash:6
- region 7 block 3796 (Reclaimable): 29 pages; ext4 inode slab 16; xarray / radix tree nodes 4; proc inodes / proc 4; buffer_head slab 4; dentry slab 1 — comms cat:16, jbd2/vda-8:5, stress-ng-pthre:5
- region 7 block 3797 (Reclaimable): 24 pages; buffer_head slab 8; proc inodes / proc 8; xarray / radix tree nodes 4; dentry slab 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; block I/O (bio, request, mempool) 1 — comms stress-ng-pthre:9, jbd2/vda-8:8, bash:5
- region 7 block 3816 (Unmovable): 31 pages; buffer_head slab 8; task: SVE state 8; vmalloc page tables (kernel PTEs for vmap areas, permanent) 6; page_owner stackdepot (observer) 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; task: page tables 1; vmap_area slab (vmalloc bookkeeping) 1; task: vma / maple tree slab 1 — comms stress-ng-pthre:19, dd:8, kworker/u32:1:2
- region 7 block 3817 (Unmovable): 33 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 9; buffer_head slab 8; page_owner stackdepot (observer) 8; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2 — comms stress-ng-pthre:10, dd:8, sshd-session:4
- region 7 block 3828 (Unmovable): 22 pages; vmalloc page tables (kernel PTEs for vmap areas, permanent) 6; vmap_area slab (vmalloc bookkeeping) 5; page_owner stackdepot (observer) 4; task: vma / maple tree slab 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1 — comms stress-ng-pthre:15, ld:4, sync:2
- region 7 block 3829 (Unmovable): 22 pages; page_owner stackdepot (observer) 8; network (sk, skb, sockets, page_pool, netlink) 8; vmap_area slab (vmalloc bookkeeping) 3; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; task: vma / maple tree slab 1 — comms stat:8, stress-ng-pthre:5, mkdir:4
- region 7 block 3846 (Unmovable): 3 pages; vmap_area slab (vmalloc bookkeeping) 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms stress-ng-pthre:3
- region 7 block 3847 (Unmovable): 20 pages; block I/O (bio, request, mempool) 8; task: SVE state 8; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; task: vma / maple tree slab 1; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:9, kworker/u32:1:8, sync:2
- region 7 block 3852 (Reclaimable): 4 pages; buffer_head slab 2; block I/O (bio, request, mempool) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms bash:3, cat:1
- region 7 block 3853 (Reclaimable): 39 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 16; proc inodes / proc 8; ext4 inode slab 8; dentry slab 3; buffer_head slab 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stat:17, stress-ng-pthre:9, cat:8
- region 8 block 4108 (Unmovable): 5 pages; task: vma / maple tree slab 3; vfs other (files, mounts, names, pipes, epoll) 1; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-fork:3, bash:1, stress-ng-pthre:1
- region 8 block 4109 (Unmovable): 1 pages; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:1
- region 8 block 4124 (Unmovable): 30 pages; task: SVE state 16; task: task_struct/mm/signal/files/cred slab (copy_process) 8; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vmap_area slab (vmalloc bookkeeping) 2; task: vma / maple tree slab 1; proc inodes / proc 1 — comms stress-ng-pthre:26, sync:2, stress-ng-fork:1
- region 8 block 4125 (Unmovable): 23 pages; page_owner stackdepot (observer) 12; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 6; vmap_area slab (vmalloc bookkeeping) 3; task: vma / maple tree slab 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms sync:6, stress-ng-pthre:4, kworker/u32:1:4

| category | site (first 3 frames) | pages in new blocks | blocks |
|---|---|---|---|
| ext4 inode slab | `ext4_alloc_inode <- alloc_inode <- iget_locked` | 96 | 7 |
| page_owner stackdepot (observer) | `register_dummy_stack <- init_page_owner <- page_ext_init` | 96 | 17 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `copy_process <- kernel_clone <- __do_sys_clone3` | 89 | 10 |
| task: SVE state | `sve_alloc <- do_sve_acc <- el0_sve_acc` | 80 | 8 |
| vmap_area slab (vmalloc bookkeeping) | `alloc_vmap_area <- __get_vm_area_node <- copy_process` | 72 | 33 |
| buffer_head slab | `alloc_slab_obj_exts <- __memcg_slab_post_alloc_hook <- alloc_buffer_head` | 68 | 8 |
| vmalloc page tables (kernel PTEs for vmap areas, permanent) | `__pte_alloc_kernel <- vmap_small_pages_range_noflush <- __vmap_pages_range_noflush` | 53 | 17 |
| proc inodes / proc | `alloc_inode <- path_from_stashed <- ns_get_path` | 48 | 9 |
| buffer_head slab | `alloc_buffer_head <- create_empty_buffers <- ext4_block_write_begin` | 44 | 16 |
| bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) | `bio_alloc_bioset <- __bh_submit <- __block_write_full_folio` | 42 | 14 |
| other inode slab (debugfs, tracefs, shmem, sock, pipe) | `sock_alloc_inode <- alloc_inode <- sock_alloc` | 40 | 4 |
| xarray / radix tree nodes | `xas_alloc <- xas_create <- xas_store` | 32 | 6 |
| buffer_head slab | `alloc_buffer_head <- jbd2_journal_write_metadata_buffer <- jbd2_journal_commit_transaction` | 25 | 14 |
| block I/O (bio, request, mempool) | `mempool_alloc_slab <- mempool_alloc_noprof <- sg_pool_alloc` | 24 | 3 |
| task: vma / maple tree slab | `vm_area_dup <- dup_mmap <- copy_process` | 22 | 15 |
| xarray / radix tree nodes | `radix_tree_node_alloc.constprop.0 <- idr_get_free <- idr_alloc_u32` | 20 | 5 |
| block I/O (bio, request, mempool) | `bio_alloc_bioset <- ext4_bio_write_folio <- mpage_submit_folio` | 18 | 3 |
| dentry slab | `__d_alloc <- d_alloc <- lookup_one_qstr_excl` | 16 | 9 |
| task: vma / maple tree slab | `__alloc_empty_sheaf <- __kfree_rcu_sheaf <- kvfree_call_rcu` | 16 | 4 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `copy_process <- kernel_clone <- __do_sys_clone` | 16 | 2 |
| dentry slab | `__d_alloc <- d_alloc_anon <- path_from_stashed` | 15 | 10 |
| block I/O (bio, request, mempool) | `virtqueue_add_split <- virtqueue_add_sgs <- virtblk_add_req` | 10 | 2 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `__es_insert_extent <- ext4_es_cache_extent <- ext4_ext_map_blocks` | 9 | 9 |
| block I/O (bio, request, mempool) | `bio_alloc_bioset <- ext4_mpage_readpages.constprop.0 <- ext4_readahead` | 8 | 1 |
| other inode slab (debugfs, tracefs, shmem, sock, pipe) | `v9fs_alloc_inode <- alloc_inode <- iget5_locked` | 8 | 2 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `futex_hash_allocate <- futex_hash_allocate_default <- copy_process` | 8 | 1 |
| proc inodes / proc | `proc_alloc_inode <- alloc_inode <- new_inode` | 8 | 2 |
| ext4 inode slab | `ext4_alloc_inode <- alloc_inode <- new_inode` | 8 | 1 |
| network (sk, skb, sockets, page_pool, netlink) | `sk_prot_alloc.isra.0 <- sk_alloc <- unix_create1` | 8 | 1 |
| block I/O (bio, request, mempool) | `__es_insert_extent <- ext4_es_cache_extent <- ext4_cache_extents` | 7 | 6 |

