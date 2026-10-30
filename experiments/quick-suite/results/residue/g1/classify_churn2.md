## Reference `s0-boot`: 54924 non-movable pages in 146 blocks, 2 regions

## `s11-compact`: 52415 non-movable pages in 199 blocks, 6 regions (Δ vs `s0-boot`: -2509 pages, +53 blocks)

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

| site category | pages `s0-boot` | pages `s11-compact` | Δ vs `s0-boot` | pages in new blocks | new blocks touched | regions | top comms in new blocks (pages) |
|---|---|---|---|---|---|---|---|
| buffer_head slab | 1064 | 383 | -681 | 138 | 25 | 4 | bash:59, dd:52, jbd2/vda-8:25 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | 1250 | 1389 | +139 | 124 | 15 | 5 | stress-ng-pthre:83, stress-ng-fork:17, collect2:16 |
| ext4 inode slab | 266 | 282 | +16 | 104 | 7 | 3 | rm:48, cat:32, stat:16 |
| page_owner stackdepot (observer) | 37014 | 37231 | +217 | 96 | 17 | 5 | stress-ng-vm:12, bash:12, stress-ng-pthre:12 |
| task: SVE state | 8 | 216 | +208 | 80 | 8 | 4 | stress-ng-pthre:80 |
| vmap_area slab (vmalloc bookkeeping) | 61 | 323 | +262 | 79 | 34 | 5 | stress-ng-pthre:75, stress-ng-fork:2, gcc:1 |
| block I/O (bio, request, mempool) | 399 | 329 | -70 | 73 | 16 | 4 | sleep:16, kworker/u32:1:8, sshd-session:8 |
| proc inodes / proc | 283 | 358 | +75 | 57 | 11 | 4 | stress-ng-pthre:48, pgrep:4, ps:4 |
| vmalloc page tables (kernel PTEs for vmap areas, permanent) | 6 | 223 | +217 | 53 | 17 | 4 | stress-ng-pthre:53 |
| xarray / radix tree nodes | 300 | 276 | -24 | 52 | 10 | 4 | stress-ng-pthre:12, jbd2/vda-8:12, cc1:8 |
| other inode slab (debugfs, tracefs, shmem, sock, pipe) | 531 | 561 | +30 | 49 | 6 | 3 | stat:40, bash:9 |
| task: vma / maple tree slab | 280 | 376 | +96 | 45 | 20 | 5 | stress-ng-fork:22, stress-ng-pthre:22, ld:1 |
| bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) | 283 | 215 | -68 | 42 | 14 | 4 | sync:42 |
| dentry slab | 928 | 518 | -410 | 38 | 16 | 3 | rm:16, stress-ng-pthre:15, bash:3 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | 32 | 53 | +21 | 26 | 17 | 3 | bash:17, find:4, kworker/u32:1:2 |
| network (sk, skb, sockets, page_pool, netlink) | 438 | 424 | -14 | 8 | 1 | 1 | stat:8 |
| jbd2 journal structures | 33 | 10 | -23 | 6 | 4 | 3 | bash:2, systemd-journal:2, ld:1 |
| workqueue / RCU / kthread | 60 | 99 | +39 | 5 | 2 | 1 | stress-ng-pthre:4, kworker/u32:2:1 |
| exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) | 233 | 257 | +24 | 4 | 4 | 2 | gzip:2, stress-ng-pthre:1, systemd-journal:1 |
| vfs other (files, mounts, names, pipes, epoll) | 169 | 165 | -4 | 4 | 4 | 3 | ld:2, bash:1, cat:1 |
| task: page tables | 48 | 47 | -1 | 2 | 2 | 1 | gzip:1, sshd-session:1 |
| nsfs / pidfs stashed inodes and dentries | 8 | 7 | -1 | 1 | 1 | 1 | stat:1 |
| boot/static (hashes, btf, bpf pack, cma, its, mempool init, ring buffer, probes) | 6184 | 6172 | -12 | 0 | 0 | 0 |  |
| kernfs/sysfs/cgroup (node, inode) | 2601 | 1464 | -1137 | 0 | 0 | 0 |  |
| kmalloc other (unknown caller) | 658 | 360 | -298 | 0 | 0 | 0 |  |
| percpu chunks | 340 | 340 | +0 | 0 | 0 | 0 |  |
| memcg slab obj_ext | 81 | 128 | +47 | 0 | 0 | 0 |  |
| vmalloc other | 129 | 97 | -32 | 0 | 0 | 0 |  |
| other | 90 | 90 | +0 | 0 | 0 | 0 |  |
| tracing / ftrace / tracefs | 18 | 18 | +0 | 0 | 0 | 0 |  |
| bdev page cache: ext4 inode table (__getblk_slow) | 720 | 2 | -718 | 0 | 0 | 0 |  |
| bdev page cache: ext4 bitmaps / group desc / extents (__getblk_slow) | 2 | 2 | +0 | 0 | 0 | 0 |  |
| bdev page cache: ext4 directory blocks (__getblk_slow) | 171 | 0 | -171 | 0 | 0 | 0 |  |
| ext4 buddy cache (ext4_mb_init_group) | 236 | 0 | -236 | 0 | 0 | 0 |  |

New blocks whose only non-movable content is one category: vmap_area slab (vmalloc bookkeeping): 5, other inode slab (debugfs, tracefs, shmem, sock, pipe): 1, task: vma / maple tree slab: 1, page_owner stackdepot (observer): 1

Greedy: categories whose removal cleans the most remaining new blocks (ZONE_NORMAL = regions ≥ 4):

| step | remove category | new blocks cleaned | new blocks left | ZONE_NORMAL regions still tainted by new blocks | left per region |
|---|---|---|---|---|---|
| 1 | vmap_area slab (vmalloc bookkeeping) | 5 | 49 | 5 | 4:6,5:9,6:10,7:21,8:3 |
| 2 | task: vma / maple tree slab | 3 | 46 | 5 | 4:5,5:8,6:10,7:20,8:3 |
| 3 | page_owner stackdepot (observer) | 2 | 44 | 5 | 4:5,5:8,6:8,7:20,8:3 |
| 4 | task: SVE state | 1 | 43 | 5 | 4:5,5:8,6:7,7:20,8:3 |
| 5 | task: task_struct/mm/signal/files/cred slab (copy_process) | 2 | 41 | 5 | 4:4,5:8,6:6,7:20,8:3 |
| 6 | vfs other (files, mounts, names, pipes, epoll) | 1 | 40 | 5 | 4:4,5:8,6:6,7:20,8:2 |
| 7 | vmalloc page tables (kernel PTEs for vmap areas, permanent) | 1 | 39 | 5 | 4:4,5:8,6:6,7:19,8:2 |
| 8 | bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) | 4 | 35 | 5 | 4:4,5:8,6:4,7:18,8:1 |
| 9 | proc inodes / proc | 1 | 34 | 4 | 4:4,5:8,6:4,7:18 |
| 10 | exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) | 1 | 33 | 4 | 4:4,5:8,6:4,7:17 |
| 11 | network (sk, skb, sockets, page_pool, netlink) | 1 | 32 | 4 | 4:4,5:8,6:4,7:16 |
| 12 | buffer_head slab | 1 | 31 | 4 | 4:4,5:7,6:4,7:16 |
| 13 | block I/O (bio, request, mempool) | 5 | 26 | 4 | 4:4,5:5,6:2,7:15 |
| 14 | dentry slab | 2 | 24 | 4 | 4:4,5:5,6:2,7:13 |
| 15 | ext4 other (extent status, mballoc prealloc, jinode, xattr) | 5 | 19 | 4 | 4:3,5:3,6:2,7:11 |
| 16 | jbd2 journal structures | 2 | 17 | 4 | 4:2,5:2,6:2,7:11 |
| 17 | xarray / radix tree nodes | 3 | 14 | 4 | 4:2,5:2,6:1,7:9 |
| 18 | ext4 inode slab | 3 | 11 | 4 | 4:2,5:1,6:1,7:7 |
| 19 | other inode slab (debugfs, tracefs, shmem, sock, pipe) | 6 | 5 | 2 | 6:1,7:4 |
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

## `s12-churn2`: 56904 non-movable pages in 214 blocks, 6 regions (Δ vs `s11-compact`: +4489 pages, +15 blocks)

Per region (pages / blocks; new blocks = non-movable here, clean in `s0-boot`):

| region | `s0-boot` pages / blocks | `s12-churn2` pages / blocks | new blocks |
|---|---|---|---|
| 3 | 512 / 1 | 512 / 1 | 0 |
| 4 | 54412 / 145 | 53680 / 152 | 8 |
| 5 | 0 / 0 | 682 / 17 | 17 |
| 6 | 0 / 0 | 653 / 14 | 14 |
| 7 | 0 / 0 | 1144 / 24 | 24 |
| 8 | 0 / 0 | 233 / 6 | 6 |

69 new blocks in regions {4: 8, 5: 17, 6: 14, 7: 24, 8: 6}; 1 reference blocks now clean.

| site category | pages `s0-boot` | pages `s12-churn2` | Δ vs `s11-compact` | pages in new blocks | new blocks touched | regions | top comms in new blocks (pages) |
|---|---|---|---|---|---|---|---|
| bdev page cache: ext4 inode table (__getblk_slow) | 720 | 1765 | +1763 | 642 | 40 | 5 | rm:336, cat:108, cc1:60 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | 1250 | 2119 | +730 | 425 | 32 | 5 | stress-ng-pthre:306, stress-ng-fork:75, collect2:40 |
| ext4 inode slab | 266 | 554 | +272 | 312 | 17 | 3 | cat:112, bash:88, rm:64 |
| buffer_head slab | 1064 | 637 | +254 | 283 | 43 | 5 | bash:122, dd:108, jbd2/vda-8:50 |
| block I/O (bio, request, mempool) | 399 | 518 | +189 | 179 | 26 | 5 | kworker/u32:1:51, kworker/u32:0:34, kworker/u32:3:24 |
| vmap_area slab (vmalloc bookkeeping) | 61 | 540 | +217 | 177 | 36 | 5 | stress-ng-pthre:162, stress-ng-fork:13, bash:2 |
| task: SVE state | 8 | 360 | +144 | 136 | 14 | 4 | stress-ng-pthre:136 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | 32 | 237 | +184 | 113 | 38 | 5 | bash:55, rm:24, kworker/u32:1:13 |
| page_owner stackdepot (observer) | 37014 | 37251 | +20 | 104 | 18 | 5 | stress-ng-vm:16, rm:12, bash:12 |
| dentry slab | 928 | 596 | +78 | 101 | 29 | 5 | stress-ng-pthre:42, stat:35, bash:10 |
| task: vma / maple tree slab | 280 | 486 | +110 | 91 | 29 | 5 | stress-ng-pthre:39, stress-ng-fork:29, cat:16 |
| other inode slab (debugfs, tracefs, shmem, sock, pipe) | 531 | 628 | +67 | 77 | 13 | 4 | stat:48, bash:26, mkdir:3 |
| proc inodes / proc | 283 | 356 | -2 | 73 | 14 | 5 | stress-ng-pthre:64, pgrep:4, ps:4 |
| bdev page cache: ext4 directory blocks (__getblk_slow) | 171 | 189 | +189 | 64 | 30 | 5 | bash:31, mkdir:15, python3:5 |
| jbd2 journal structures | 33 | 104 | +94 | 54 | 21 | 5 | rm:22, bash:12, ld:6 |
| vmalloc page tables (kernel PTEs for vmap areas, permanent) | 6 | 224 | +1 | 53 | 17 | 4 | stress-ng-pthre:53 |
| xarray / radix tree nodes | 300 | 276 | +0 | 52 | 10 | 4 | stress-ng-pthre:12, jbd2/vda-8:12, cc1:8 |
| bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) | 283 | 217 | +2 | 44 | 16 | 4 | sync:44 |
| exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) | 233 | 304 | +47 | 31 | 14 | 5 | bash:12, sshd-session:6, stress-ng-pthre:5 |
| workqueue / RCU / kthread | 60 | 127 | +28 | 21 | 6 | 4 | stress-ng-pthre:20, kworker/u32:2:1 |
| network (sk, skb, sockets, page_pool, netlink) | 438 | 432 | +8 | 16 | 2 | 2 | sshd-session:8, stat:8 |
| ext4 buddy cache (ext4_mb_init_group) | 236 | 38 | +38 | 10 | 9 | 3 | rm:9, bash:1 |
| kmalloc other (unknown caller) | 658 | 398 | +38 | 9 | 6 | 4 | stress-ng-pthre:8, stress-ng-vm:1 |
| task: page tables | 48 | 47 | +0 | 6 | 5 | 4 | bash:2, sshd-session:2, cat:1 |
| vfs other (files, mounts, names, pipes, epoll) | 169 | 177 | +12 | 5 | 5 | 4 | ld:2, bash:1, stress-ng-pthre:1 |
| nsfs / pidfs stashed inodes and dentries | 8 | 11 | +4 | 4 | 4 | 3 | stat:3, stress-ng:1 |
| boot/static (hashes, btf, bpf pack, cma, its, mempool init, ring buffer, probes) | 6184 | 6174 | +2 | 1 | 1 | 1 | stat:1 |
| kernfs/sysfs/cgroup (node, inode) | 2601 | 1464 | +0 | 0 | 0 | 0 |  |
| percpu chunks | 340 | 340 | +0 | 0 | 0 | 0 |  |
| memcg slab obj_ext | 81 | 128 | +0 | 0 | 0 | 0 |  |
| vmalloc other | 129 | 97 | +0 | 0 | 0 | 0 |  |
| other | 90 | 90 | +0 | 0 | 0 | 0 |  |
| tracing / ftrace / tracefs | 18 | 18 | +0 | 0 | 0 | 0 |  |
| bdev page cache: ext4 bitmaps / group desc / extents (__getblk_slow) | 2 | 2 | +0 | 0 | 0 | 0 |  |

New blocks whose only non-movable content is one category: bdev page cache: ext4 directory blocks (__getblk_slow): 2, bdev page cache: ext4 inode table (__getblk_slow): 1

Greedy: categories whose removal cleans the most remaining new blocks (ZONE_NORMAL = regions ≥ 4):

| step | remove category | new blocks cleaned | new blocks left | ZONE_NORMAL regions still tainted by new blocks | left per region |
|---|---|---|---|---|---|
| 1 | bdev page cache: ext4 directory blocks (__getblk_slow) | 2 | 67 | 5 | 4:8,5:17,6:13,7:24,8:5 |
| 2 | bdev page cache: ext4 inode table (__getblk_slow) | 2 | 65 | 5 | 4:8,5:16,6:12,7:24,8:5 |
| 3 | vmap_area slab (vmalloc bookkeeping) | 1 | 64 | 5 | 4:7,5:16,6:12,7:24,8:5 |
| 4 | task: page tables | 1 | 63 | 5 | 4:6,5:16,6:12,7:24,8:5 |

Blocks left need several categories at once: {buffer_head slab, dentry slab, ext4 inode slab, ext4 other (extent status, mballoc prealloc, jinode, xattr), other inode slab (debugfs, tracefs, shmem, sock, pipe)} ×2; {buffer_head slab, dentry slab, ext4 inode slab, ext4 other (extent status, mballoc prealloc, jinode, xattr), jbd2 journal structures, proc inodes / proc, xarray / radix tree nodes} ×2; {block I/O (bio, request, mempool), buffer_head slab, dentry slab, ext4 other (extent status, mballoc prealloc, jinode, xattr), jbd2 journal structures} ×1; {ext4 buddy cache (ext4_mb_init_group), task: task_struct/mm/signal/files/cred slab (copy_process), task: vma / maple tree slab, vmalloc page tables (kernel PTEs for vmap areas, permanent)} ×1; {bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk), task: SVE state, task: task_struct/mm/signal/files/cred slab (copy_process), task: vma / maple tree slab} ×1; {block I/O (bio, request, mempool), buffer_head slab, nsfs / pidfs stashed inodes and dentries, other inode slab (debugfs, tracefs, shmem, sock, pipe)} ×1

New blocks in ZONE_NORMAL (block: pages, categories):

- region 4 block 2216 (Unmovable): 8 pages; bdev page cache: ext4 inode table (__getblk_slow) 5; bdev page cache: ext4 directory blocks (__getblk_slow) 2; vmap_area slab (vmalloc bookkeeping) 1 — comms cat:4, bash:2, stress-ng-pthre:1
- region 4 block 2217 (Unmovable): 8 pages; bdev page cache: ext4 inode table (__getblk_slow) 5; vmap_area slab (vmalloc bookkeeping) 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1; task: page tables 1 — comms cat:4, stress-ng-pthre:1, mkdir:1
- region 4 block 2323 (Reclaimable): 69 pages; ext4 inode slab 24; xarray / radix tree nodes 12; dentry slab 8; buffer_head slab 8; proc inodes / proc 8; other inode slab (debugfs, tracefs, shmem, sock, pipe) 6; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; block I/O (bio, request, mempool) 1 — comms bash:22, cat:9, cc1:8
- region 4 block 2424 (Reclaimable): 70 pages; dentry slab 19; ext4 inode slab 16; ext4 other (extent status, mballoc prealloc, jinode, xattr) 12; buffer_head slab 11; proc inodes / proc 8; jbd2 journal structures 3; block I/O (bio, request, mempool) 1 — comms bash:22, stat:16, stress-ng-pthre:10
- region 4 block 2476 (Unmovable): 56 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 28; page_owner stackdepot (observer) 8; bdev page cache: ext4 inode table (__getblk_slow) 7; workqueue / RCU / kthread 4; buffer_head slab 4; vmap_area slab (vmalloc bookkeeping) 3; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; kmalloc other (unknown caller) 1 — comms stress-ng-pthre:25, collect2:8, stat:4
- region 4 block 2477 (Unmovable): 68 pages; block I/O (bio, request, mempool) 32; bdev page cache: ext4 inode table (__getblk_slow) 13; task: task_struct/mm/signal/files/cred slab (copy_process) 8; vmap_area slab (vmalloc bookkeeping) 7; buffer_head slab 4; bdev page cache: ext4 directory blocks (__getblk_slow) 2; task: vma / maple tree slab 1; kmalloc other (unknown caller) 1 — comms kworker/u32:3:16, stress-ng-pthre:15, kworker/u32:1:8
- region 4 block 2486 (Reclaimable): 53 pages; ext4 inode slab 32; buffer_head slab 7; ext4 other (extent status, mballoc prealloc, jinode, xattr) 6; dentry slab 3; jbd2 journal structures 2; block I/O (bio, request, mempool) 2; nsfs / pidfs stashed inodes and dentries 1 — comms stat:17, bash:10, cat:9
- region 4 block 2487 (Reclaimable): 39 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 15; buffer_head slab 8; xarray / radix tree nodes 4; proc inodes / proc 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 4; dentry slab 2; jbd2 journal structures 1; block I/O (bio, request, mempool) 1 — comms bash:15, stat:8, kworker/u32:3:5
- region 5 block 2588 (Reclaimable): 10 pages; ext4 inode slab 8; dentry slab 1; jbd2 journal structures 1 — comms cat:8, stress-ng-pthre:1, mkdir:1
- region 5 block 2589 (Reclaimable): 35 pages; ext4 inode slab 24; ext4 other (extent status, mballoc prealloc, jinode, xattr) 5; other inode slab (debugfs, tracefs, shmem, sock, pipe) 3; buffer_head slab 2; dentry slab 1 — comms bash:24, cat:8, rm:2
- region 5 block 2600 (Unmovable): 101 pages; bdev page cache: ext4 inode table (__getblk_slow) 25; task: task_struct/mm/signal/files/cred slab (copy_process) 24; vmap_area slab (vmalloc bookkeeping) 8; vmalloc page tables (kernel PTEs for vmap areas, permanent) 8; task: SVE state 8; network (sk, skb, sockets, page_pool, netlink) 8; buffer_head slab 8; workqueue / RCU / kthread 4; page_owner stackdepot (observer) 4; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 2; ext4 buddy cache (ext4_mb_init_group) 1; kmalloc other (unknown caller) 1 — comms stress-ng-pthre:45, rm:13, sshd-session:12
- region 5 block 2601 (Unmovable): 73 pages; bdev page cache: ext4 inode table (__getblk_slow) 16; task: task_struct/mm/signal/files/cred slab (copy_process) 16; task: vma / maple tree slab 10; block I/O (bio, request, mempool) 10; page_owner stackdepot (observer) 8; vmap_area slab (vmalloc bookkeeping) 5; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 2; ext4 buddy cache (ext4_mb_init_group) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:25, rm:11, kworker/u32:0:8
- region 5 block 2664 (Reclaimable): 19 pages; buffer_head slab 7; dentry slab 4; proc inodes / proc 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1; jbd2 journal structures 1 — comms bash:8, stress-ng-pthre:5, jbd2/vda-8:3
- region 5 block 2665 (Reclaimable): 68 pages; ext4 inode slab 40; other inode slab (debugfs, tracefs, shmem, sock, pipe) 10; buffer_head slab 5; xarray / radix tree nodes 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; dentry slab 3; jbd2 journal structures 2; block I/O (bio, request, mempool) 1 — comms bash:25, rm:19, cat:9
- region 5 block 2700 (Reclaimable): 21 pages; ext4 inode slab 8; proc inodes / proc 4; jbd2 journal structures 3; buffer_head slab 2; dentry slab 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2 — comms cat:8, stress-ng-pthre:6, bash:5
- region 5 block 2701 (Reclaimable): 23 pages; proc inodes / proc 8; buffer_head slab 7; jbd2 journal structures 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; block I/O (bio, request, mempool) 2; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1; dentry slab 1 — comms stress-ng-pthre:9, bash:6, jbd2/vda-8:4
- region 5 block 2822 (Reclaimable): 18 pages; buffer_head slab 6; dentry slab 5; jbd2 journal structures 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; block I/O (bio, request, mempool) 1 — comms bash:7, rm:3, ld:2
- region 5 block 2876 (Unmovable): 34 pages; bdev page cache: ext4 inode table (__getblk_slow) 18; task: task_struct/mm/signal/files/cred slab (copy_process) 4; bdev page cache: ext4 directory blocks (__getblk_slow) 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; vmap_area slab (vmalloc bookkeeping) 2; task: page tables 2; vfs other (files, mounts, names, pipes, epoll) 1; ext4 buddy cache (ext4_mb_init_group) 1; task: vma / maple tree slab 1 — comms rm:10, stress-ng-pthre:6, cc1:6
- region 5 block 2931 (Reclaimable): 19 pages; buffer_head slab 5; ext4 other (extent status, mballoc prealloc, jinode, xattr) 4; dentry slab 4; proc inodes / proc 4; jbd2 journal structures 2 — comms stress-ng-pthre:8, bash:4, jbd2/vda-8:3
- region 5 block 2962 (Unmovable): 109 pages; bdev page cache: ext4 inode table (__getblk_slow) 24; task: task_struct/mm/signal/files/cred slab (copy_process) 24; buffer_head slab 16; task: SVE state 16; block I/O (bio, request, mempool) 10; vmap_area slab (vmalloc bookkeeping) 6; task: vma / maple tree slab 5; page_owner stackdepot (observer) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2 — comms stress-ng-pthre:41, rm:14, bash:8
- region 5 block 2963 (Unmovable): 49 pages; buffer_head slab 16; bdev page cache: ext4 inode table (__getblk_slow) 14; task: task_struct/mm/signal/files/cred slab (copy_process) 9; vmap_area slab (vmalloc bookkeeping) 6; bdev page cache: ext4 directory blocks (__getblk_slow) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; dentry slab 1 — comms stress-ng-pthre:15, bash:12, rm:9
- region 5 block 2974 (Reclaimable): 40 pages; ext4 inode slab 16; dentry slab 11; ext4 other (extent status, mballoc prealloc, jinode, xattr) 7; jbd2 journal structures 4; buffer_head slab 2 — comms rm:15, bash:13, stat:6
- region 5 block 2975 (Reclaimable): 17 pages; ext4 inode slab 8; buffer_head slab 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; dentry slab 2; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1 — comms rm:10, bash:4, stat:2
- region 5 block 2991 (Unmovable): 40 pages; bdev page cache: ext4 inode table (__getblk_slow) 21; task: task_struct/mm/signal/files/cred slab (copy_process) 8; bdev page cache: ext4 directory blocks (__getblk_slow) 4; task: vma / maple tree slab 3; vmap_area slab (vmalloc bookkeeping) 2; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; ext4 buddy cache (ext4_mb_init_group) 1 — comms rm:13, stress-ng-pthre:10, cat:9
- region 5 block 3026 (Unmovable): 6 pages; bdev page cache: ext4 inode table (__getblk_slow) 6 — comms cat:3, gcc:1, rm:1
- region 6 block 3190 (Unmovable): 82 pages; bdev page cache: ext4 inode table (__getblk_slow) 17; block I/O (bio, request, mempool) 17; task: SVE state 16; task: task_struct/mm/signal/files/cred slab (copy_process) 10; page_owner stackdepot (observer) 4; workqueue / RCU / kthread 4; buffer_head slab 4; vmap_area slab (vmalloc bookkeeping) 3; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 2; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1; task: vma / maple tree slab 1 — comms stress-ng-pthre:32, kworker/u32:1:17, cc1:6
- region 6 block 3191 (Unmovable): 44 pages; bdev page cache: ext4 inode table (__getblk_slow) 19; task: task_struct/mm/signal/files/cred slab (copy_process) 8; vmap_area slab (vmalloc bookkeeping) 6; task: vma / maple tree slab 4; page_owner stackdepot (observer) 4; bdev page cache: ext4 directory blocks (__getblk_slow) 2; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1 — comms rm:10, stress-ng-fork:9, stress-ng-pthre:6
- region 6 block 3214 (Unmovable): 99 pages; bdev page cache: ext4 inode table (__getblk_slow) 37; task: task_struct/mm/signal/files/cred slab (copy_process) 9; vmap_area slab (vmalloc bookkeeping) 8; page_owner stackdepot (observer) 8; task: SVE state 8; task: vma / maple tree slab 7; vmalloc page tables (kernel PTEs for vmap areas, permanent) 6; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 6; buffer_head slab 4; block I/O (bio, request, mempool) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 1; dentry slab 1; vfs other (files, mounts, names, pipes, epoll) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:25, rm:24, stress-ng-fork:12
- region 6 block 3215 (Unmovable): 98 pages; block I/O (bio, request, mempool) 24; task: task_struct/mm/signal/files/cred slab (copy_process) 21; bdev page cache: ext4 inode table (__getblk_slow) 17; buffer_head slab 8; vmap_area slab (vmalloc bookkeeping) 8; task: SVE state 8; page_owner stackdepot (observer) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; task: vma / maple tree slab 1 — comms stress-ng-pthre:39, rm:9, kworker/u32:0:8
- region 6 block 3236 (Unmovable): 3 pages; bdev page cache: ext4 inode table (__getblk_slow) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 1 — comms rm:2, mkdir:1
- region 6 block 3237 (Unmovable): 1 pages; bdev page cache: ext4 directory blocks (__getblk_slow) 1 — comms bash:1
- region 6 block 3240 (Unmovable): 44 pages; bdev page cache: ext4 inode table (__getblk_slow) 17; task: task_struct/mm/signal/files/cred slab (copy_process) 12; task: SVE state 8; vmap_area slab (vmalloc bookkeeping) 3; task: vma / maple tree slab 2; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:22, rm:9, cat:6
- region 6 block 3384 (Unmovable): 70 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 25; bdev page cache: ext4 inode table (__getblk_slow) 16; task: SVE state 8; vmap_area slab (vmalloc bookkeeping) 5; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 5; bdev page cache: ext4 directory blocks (__getblk_slow) 4; task: vma / maple tree slab 3; block I/O (bio, request, mempool) 2; ext4 buddy cache (ext4_mb_init_group) 2 — comms stress-ng-pthre:32, rm:11, collect2:8
- region 6 block 3440 (Unmovable): 21 pages; task: SVE state 8; bdev page cache: ext4 inode table (__getblk_slow) 6; page_owner stackdepot (observer) 4; vmap_area slab (vmalloc bookkeeping) 2; task: page tables 1 — comms stress-ng-pthre:13, rm:5, stress-ng-fork:1
- region 6 block 3441 (Unmovable): 30 pages; bdev page cache: ext4 inode table (__getblk_slow) 15; vmap_area slab (vmalloc bookkeeping) 4; page_owner stackdepot (observer) 4; bdev page cache: ext4 directory blocks (__getblk_slow) 2; task: task_struct/mm/signal/files/cred slab (copy_process) 2; task: vma / maple tree slab 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms rm:12, bash:6, stress-ng-pthre:3
- region 6 block 3540 (Unmovable): 37 pages; buffer_head slab 7; bdev page cache: ext4 inode table (__getblk_slow) 7; task: vma / maple tree slab 6; proc inodes / proc 4; bdev page cache: ext4 directory blocks (__getblk_slow) 4; xarray / radix tree nodes 4; vmap_area slab (vmalloc bookkeeping) 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2 — comms stress-ng-pthre:7, bash:7, cat:6
- region 6 block 3541 (Reclaimable): 16 pages; proc inodes / proc 4; xarray / radix tree nodes 4; buffer_head slab 3; dentry slab 2; block I/O (bio, request, mempool) 1; nsfs / pidfs stashed inodes and dentries 1; jbd2 journal structures 1 — comms stress-ng-pthre:6, ps:4, jbd2/vda-8:2
- region 6 block 3564 (Unmovable): 24 pages; block I/O (bio, request, mempool) 8; task: SVE state 8; bdev page cache: ext4 inode table (__getblk_slow) 5; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms kworker/u32:1:8, stress-ng-pthre:8, cat:4
- region 6 block 3565 (Unmovable): 84 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 27; bdev page cache: ext4 inode table (__getblk_slow) 13; buffer_head slab 8; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 8; task: SVE state 8; vmap_area slab (vmalloc bookkeeping) 5; ext4 other (extent status, mballoc prealloc, jinode, xattr) 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; task: vma / maple tree slab 3; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; ext4 buddy cache (ext4_mb_init_group) 1; dentry slab 1 — comms stress-ng-pthre:27, bash:12, stress-ng-fork:10
- region 7 block 3734 (Reclaimable): 27 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 10; xarray / radix tree nodes 8; buffer_head slab 6; dentry slab 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stat:8, bash:7, jbd2/vda-8:6
- region 7 block 3735 (Reclaimable): 18 pages; ext4 inode slab 8; other inode slab (debugfs, tracefs, shmem, sock, pipe) 8; jbd2 journal structures 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms cat:8, stat:8, bash:1
- region 7 block 3740 (Unmovable): 75 pages; bdev page cache: ext4 inode table (__getblk_slow) 24; vmap_area slab (vmalloc bookkeeping) 10; block I/O (bio, request, mempool) 9; buffer_head slab 8; task: SVE state 8; task: task_struct/mm/signal/files/cred slab (copy_process) 7; bdev page cache: ext4 directory blocks (__getblk_slow) 3; dentry slab 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1; task: vma / maple tree slab 1 — comms stress-ng-pthre:19, rm:12, kworker/u32:1:9
- region 7 block 3741 (Unmovable): 51 pages; bdev page cache: ext4 inode table (__getblk_slow) 18; task: task_struct/mm/signal/files/cred slab (copy_process) 8; block I/O (bio, request, mempool) 8; vmap_area slab (vmalloc bookkeeping) 6; buffer_head slab 4; task: vma / maple tree slab 2; bdev page cache: ext4 directory blocks (__getblk_slow) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; task: page tables 1 — comms stress-ng-pthre:13, rm:11, bash:10
- region 7 block 3746 (Unmovable): 26 pages; bdev page cache: ext4 inode table (__getblk_slow) 12; vmap_area slab (vmalloc bookkeeping) 7; buffer_head slab 4; task: vma / maple tree slab 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:7, rm:6, dd:4
- region 7 block 3780 (Unmovable): 63 pages; bdev page cache: ext4 inode table (__getblk_slow) 20; block I/O (bio, request, mempool) 8; task: task_struct/mm/signal/files/cred slab (copy_process) 8; task: vma / maple tree slab 5; workqueue / RCU / kthread 4; page_owner stackdepot (observer) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; vmap_area slab (vmalloc bookkeeping) 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; bdev page cache: ext4 directory blocks (__getblk_slow) 2; ext4 buddy cache (ext4_mb_init_group) 1; vfs other (files, mounts, names, pipes, epoll) 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1 — comms stress-ng-pthre:23, cat:12, rm:8
- region 7 block 3781 (Unmovable): 60 pages; bdev page cache: ext4 inode table (__getblk_slow) 26; block I/O (bio, request, mempool) 8; buffer_head slab 8; vmap_area slab (vmalloc bookkeeping) 5; task: vma / maple tree slab 5; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; bdev page cache: ext4 directory blocks (__getblk_slow) 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1; task: task_struct/mm/signal/files/cred slab (copy_process) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms rm:16, stress-ng-pthre:10, sleep:8
- region 7 block 3782 (Unmovable): 82 pages; bdev page cache: ext4 inode table (__getblk_slow) 20; block I/O (bio, request, mempool) 10; vmap_area slab (vmalloc bookkeeping) 8; page_owner stackdepot (observer) 8; task: SVE state 8; vmalloc page tables (kernel PTEs for vmap areas, permanent) 5; task: task_struct/mm/signal/files/cred slab (copy_process) 5; task: vma / maple tree slab 4; kmalloc other (unknown caller) 4; buffer_head slab 4; bdev page cache: ext4 directory blocks (__getblk_slow) 3; dentry slab 1; workqueue / RCU / kthread 1; ext4 buddy cache (ext4_mb_init_group) 1 — comms stress-ng-pthre:30, mkdir:12, rm:11
- region 7 block 3783 (Unmovable): 66 pages; bdev page cache: ext4 inode table (__getblk_slow) 20; task: task_struct/mm/signal/files/cred slab (copy_process) 17; vmap_area slab (vmalloc bookkeeping) 6; page_owner stackdepot (observer) 4; workqueue / RCU / kthread 4; task: vma / maple tree slab 3; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; bdev page cache: ext4 directory blocks (__getblk_slow) 2; block I/O (bio, request, mempool) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2 — comms stress-ng-pthre:26, rm:12, stress-ng-fork:11
- region 7 block 3790 (Reclaimable): 40 pages; proc inodes / proc 8; ext4 inode slab 8; buffer_head slab 7; ext4 other (extent status, mballoc prealloc, jinode, xattr) 6; dentry slab 4; xarray / radix tree nodes 4; jbd2 journal structures 3 — comms stress-ng-pthre:12, cat:8, bash:7
- region 7 block 3791 (Reclaimable): 48 pages; ext4 inode slab 32; buffer_head slab 10; xarray / radix tree nodes 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2 — comms rm:25, bash:16, stress-ng-fork:4
- region 7 block 3796 (Reclaimable): 32 pages; ext4 inode slab 16; xarray / radix tree nodes 4; proc inodes / proc 4; buffer_head slab 4; dentry slab 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; jbd2 journal structures 1 — comms bash:14, cat:8, jbd2/vda-8:5
- region 7 block 3797 (Reclaimable): 90 pages; ext4 inode slab 40; buffer_head slab 17; ext4 other (extent status, mballoc prealloc, jinode, xattr) 13; proc inodes / proc 8; jbd2 journal structures 4; xarray / radix tree nodes 4; dentry slab 3; block I/O (bio, request, mempool) 1 — comms bash:22, cat:17, jbd2/vda-8:12
- region 7 block 3816 (Unmovable): 70 pages; bdev page cache: ext4 inode table (__getblk_slow) 26; task: task_struct/mm/signal/files/cred slab (copy_process) 9; buffer_head slab 8; task: vma / maple tree slab 7; vmalloc page tables (kernel PTEs for vmap areas, permanent) 6; vmap_area slab (vmalloc bookkeeping) 5; page_owner stackdepot (observer) 4; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; dentry slab 1 — comms stress-ng-pthre:23, rm:18, dd:8
- region 7 block 3817 (Unmovable): 86 pages; bdev page cache: ext4 inode table (__getblk_slow) 28; vmap_area slab (vmalloc bookkeeping) 12; buffer_head slab 8; jbd2 journal structures 8; page_owner stackdepot (observer) 8; task: task_struct/mm/signal/files/cred slab (copy_process) 6; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; bdev page cache: ext4 directory blocks (__getblk_slow) 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; task: vma / maple tree slab 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; task: page tables 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1 — comms rm:30, stress-ng-pthre:18, dd:8
- region 7 block 3828 (Unmovable): 67 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 24; bdev page cache: ext4 inode table (__getblk_slow) 14; vmap_area slab (vmalloc bookkeeping) 7; vmalloc page tables (kernel PTEs for vmap areas, permanent) 6; page_owner stackdepot (observer) 4; task: vma / maple tree slab 4; buffer_head slab 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 1; boot/static (hashes, btf, bpf pack, cma, its, mempool init, ring buffer, probes) 1 — comms stress-ng-pthre:41, rm:8, ld:4
- region 7 block 3829 (Unmovable): 52 pages; bdev page cache: ext4 inode table (__getblk_slow) 16; task: task_struct/mm/signal/files/cred slab (copy_process) 12; page_owner stackdepot (observer) 8; network (sk, skb, sockets, page_pool, netlink) 8; buffer_head slab 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1 — comms rm:12, stress-ng-pthre:10, stat:9
- region 7 block 3846 (Unmovable): 37 pages; bdev page cache: ext4 inode table (__getblk_slow) 16; task: task_struct/mm/signal/files/cred slab (copy_process) 10; vmap_area slab (vmalloc bookkeeping) 5; bdev page cache: ext4 directory blocks (__getblk_slow) 3; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1; task: vma / maple tree slab 1; ext4 buddy cache (ext4_mb_init_group) 1 — comms stress-ng-pthre:14, rm:10, stress-ng-fork:3
- region 7 block 3847 (Unmovable): 50 pages; bdev page cache: ext4 inode table (__getblk_slow) 17; task: task_struct/mm/signal/files/cred slab (copy_process) 14; task: SVE state 8; vmap_area slab (vmalloc bookkeeping) 5; bdev page cache: ext4 directory blocks (__getblk_slow) 3; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; task: vma / maple tree slab 1 — comms stress-ng-pthre:25, rm:6, cat:4
- region 7 block 3852 (Reclaimable): 18 pages; ext4 inode slab 8; buffer_head slab 6; dentry slab 2; nsfs / pidfs stashed inodes and dentries 1; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1 — comms bash:12, jbd2/vda-8:4, stat:1
- region 7 block 3853 (Reclaimable): 50 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 18; ext4 inode slab 16; buffer_head slab 6; proc inodes / proc 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; dentry slab 2; jbd2 journal structures 1 — comms stat:18, cat:16, bash:9
- region 7 block 3974 (Reclaimable): 9 pages; buffer_head slab 6; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1; block I/O (bio, request, mempool) 1; nsfs / pidfs stashed inodes and dentries 1 — comms jbd2/vda-8:4, bash:3, cat:1
- region 7 block 3975 (Reclaimable): 12 pages; dentry slab 9; jbd2 journal structures 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:8, cat:1, ld:1
- region 7 block 4035 (Reclaimable): 15 pages; ext4 inode slab 8; buffer_head slab 6; jbd2 journal structures 1 — comms stat:8, bash:4, jbd2/vda-8:2
- region 8 block 4108 (Unmovable): 50 pages; bdev page cache: ext4 inode table (__getblk_slow) 17; task: task_struct/mm/signal/files/cred slab (copy_process) 16; block I/O (bio, request, mempool) 8; vmap_area slab (vmalloc bookkeeping) 3; task: vma / maple tree slab 3; vfs other (files, mounts, names, pipes, epoll) 1; kmalloc other (unknown caller) 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1 — comms stress-ng-pthre:19, rm:9, kworker/2:1H:8
- region 8 block 4109 (Unmovable): 50 pages; bdev page cache: ext4 inode table (__getblk_slow) 17; task: task_struct/mm/signal/files/cred slab (copy_process) 12; block I/O (bio, request, mempool) 9; jbd2 journal structures 8; vmap_area slab (vmalloc bookkeeping) 3; kmalloc other (unknown caller) 1 — comms stress-ng-pthre:16, rm:15, kworker/u32:1:9
- region 8 block 4124 (Unmovable): 64 pages; bdev page cache: ext4 inode table (__getblk_slow) 17; task: task_struct/mm/signal/files/cred slab (copy_process) 17; task: SVE state 16; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 4; bdev page cache: ext4 directory blocks (__getblk_slow) 3; vmap_area slab (vmalloc bookkeeping) 3; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; task: vma / maple tree slab 1; proc inodes / proc 1 — comms stress-ng-pthre:27, collect2:8, rm:7
- region 8 block 4125 (Unmovable): 61 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 24; page_owner stackdepot (observer) 12; bdev page cache: ext4 inode table (__getblk_slow) 9; buffer_head slab 8; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; vmap_area slab (vmalloc bookkeeping) 1; task: vma / maple tree slab 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1; vfs other (files, mounts, names, pipes, epoll) 1 — comms stress-ng-pthre:27, dd:8, rm:6
- region 8 block 4331 (Reclaimable): 6 pages; dentry slab 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; other inode slab (debugfs, tracefs, shmem, sock, pipe) 2 — comms bash:3, stat:1, rm:1
- region 8 block 4403 (Unmovable): 2 pages; bdev page cache: ext4 directory blocks (__getblk_slow) 2 — comms mkdir:1, bash:1

| category | site (first 3 frames) | pages in new blocks | blocks |
|---|---|---|---|
| bdev page cache: ext4 inode table (__getblk_slow) | `filemap_alloc_folio_noprof.part.0 <- __filemap_get_folio_mpol <- __getblk_slow` | 642 | 40 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `copy_process <- kernel_clone <- __do_sys_clone3` | 306 | 27 |
| ext4 inode slab | `ext4_alloc_inode <- alloc_inode <- iget_locked` | 224 | 16 |
| vmap_area slab (vmalloc bookkeeping) | `alloc_vmap_area <- __get_vm_area_node <- copy_process` | 170 | 36 |
| task: SVE state | `sve_alloc <- do_sve_acc <- el0_sve_acc` | 136 | 14 |
| buffer_head slab | `alloc_slab_obj_exts <- __memcg_slab_post_alloc_hook <- alloc_buffer_head` | 136 | 20 |
| page_owner stackdepot (observer) | `register_dummy_stack <- init_page_owner <- page_ext_init` | 104 | 18 |
| block I/O (bio, request, mempool) | `bio_alloc_bioset <- ext4_bio_write_folio <- mpage_submit_folio` | 98 | 10 |
| buffer_head slab | `alloc_buffer_head <- create_empty_buffers <- ext4_block_write_begin` | 94 | 24 |
| ext4 inode slab | `ext4_alloc_inode <- alloc_inode <- new_inode` | 88 | 9 |
| bdev page cache: ext4 directory blocks (__getblk_slow) | `filemap_alloc_folio_noprof.part.0 <- __filemap_get_folio_mpol <- __getblk_slow` | 64 | 30 |
| proc inodes / proc | `alloc_inode <- path_from_stashed <- ns_get_path` | 64 | 11 |
| vmalloc page tables (kernel PTEs for vmap areas, permanent) | `__pte_alloc_kernel <- vmap_small_pages_range_noflush <- __vmap_pages_range_noflush` | 53 | 17 |
| buffer_head slab | `alloc_buffer_head <- jbd2_journal_write_metadata_buffer <- jbd2_journal_commit_transaction` | 50 | 20 |
| other inode slab (debugfs, tracefs, shmem, sock, pipe) | `sock_alloc_inode <- alloc_inode <- sock_alloc` | 48 | 5 |
| bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) | `bio_alloc_bioset <- __bh_submit <- __block_write_full_folio` | 44 | 16 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `copy_process <- kernel_clone <- __do_sys_clone` | 44 | 7 |
| dentry slab | `__d_alloc <- d_alloc_anon <- path_from_stashed` | 42 | 18 |
| block I/O (bio, request, mempool) | `mempool_alloc_slab <- mempool_alloc_noprof <- sg_pool_alloc` | 40 | 5 |
| dentry slab | `__d_alloc <- d_alloc_parallel <- __lookup_slow` | 36 | 7 |
| task: vma / maple tree slab | `vm_area_dup <- dup_mmap <- copy_process` | 33 | 22 |
| xarray / radix tree nodes | `xas_alloc <- xas_create <- xas_store` | 32 | 6 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `ext4_free_blocks <- ext4_ext_remove_space <- ext4_ext_truncate` | 24 | 17 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `futex_hash_allocate <- futex_hash_allocate_default <- copy_process` | 24 | 3 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `__es_insert_extent <- ext4_es_cache_extent <- ext4_ext_map_blocks` | 21 | 13 |
| xarray / radix tree nodes | `radix_tree_node_alloc.constprop.0 <- idr_get_free <- idr_alloc_u32` | 20 | 5 |
| workqueue / RCU / kthread | `__alloc_empty_sheaf <- __kfree_rcu_sheaf <- kvfree_call_rcu` | 20 | 5 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `ext4_inode_attach_jinode <- ext4_file_open <- do_dentry_open` | 19 | 14 |
| other inode slab (debugfs, tracefs, shmem, sock, pipe) | `jbd2_journal_add_journal_head <- jbd2_journal_get_write_access <- __ext4_journal_get_write_access` | 18 | 12 |
| task: vma / maple tree slab | `__alloc_empty_sheaf <- __kfree_rcu_sheaf <- kvfree_call_rcu` | 16 | 4 |

## `s13-drop3b`: 55066 non-movable pages in 210 blocks, 6 regions (Δ vs `s12-churn2`: -1838 pages, -4 blocks)

Per region (pages / blocks; new blocks = non-movable here, clean in `s0-boot`):

| region | `s0-boot` pages / blocks | `s13-drop3b` pages / blocks | new blocks |
|---|---|---|---|
| 3 | 512 / 1 | 512 / 1 | 0 |
| 4 | 54412 / 145 | 52568 / 152 | 8 |
| 5 | 0 / 0 | 522 / 16 | 16 |
| 6 | 0 / 0 | 472 / 12 | 12 |
| 7 | 0 / 0 | 821 / 24 | 24 |
| 8 | 0 / 0 | 171 / 5 | 5 |

65 new blocks in regions {4: 8, 5: 16, 6: 12, 7: 24, 8: 5}; 1 reference blocks now clean.

| site category | pages `s0-boot` | pages `s13-drop3b` | Δ vs `s12-churn2` | pages in new blocks | new blocks touched | regions | top comms in new blocks (pages) |
|---|---|---|---|---|---|---|---|
| task: task_struct/mm/signal/files/cred slab (copy_process) | 1250 | 2131 | +12 | 425 | 32 | 5 | stress-ng-pthre:306, stress-ng-fork:75, collect2:40 |
| buffer_head slab | 1064 | 569 | -68 | 244 | 42 | 5 | dd:108, bash:97, jbd2/vda-8:37 |
| ext4 inode slab | 266 | 466 | -88 | 240 | 16 | 3 | cat:80, bash:72, rm:48 |
| block I/O (bio, request, mempool) | 399 | 518 | +0 | 179 | 26 | 5 | kworker/u32:1:51, kworker/u32:0:34, kworker/u32:3:24 |
| task: SVE state | 8 | 360 | +0 | 136 | 14 | 4 | stress-ng-pthre:136 |
| bdev page cache: ext4 inode table (__getblk_slow) | 720 | 501 | -1264 | 120 | 32 | 5 | sleep:42, python3:41, bash:37 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | 32 | 236 | -1 | 112 | 38 | 5 | bash:54, rm:24, kworker/u32:1:13 |
| page_owner stackdepot (observer) | 37014 | 37251 | +0 | 104 | 18 | 5 | stress-ng-vm:16, rm:12, bash:12 |
| dentry slab | 928 | 597 | +1 | 102 | 31 | 5 | stress-ng-pthre:42, stat:34, bash:12 |
| task: vma / maple tree slab | 280 | 484 | -2 | 91 | 29 | 5 | stress-ng-pthre:39, stress-ng-fork:29, cat:16 |
| vmap_area slab (vmalloc bookkeeping) | 61 | 294 | -246 | 89 | 32 | 5 | stress-ng-pthre:79, stress-ng-fork:8, bash:2 |
| other inode slab (debugfs, tracefs, shmem, sock, pipe) | 531 | 632 | +4 | 77 | 13 | 4 | stat:48, bash:26, mkdir:3 |
| proc inodes / proc | 283 | 356 | +0 | 73 | 14 | 5 | stress-ng-pthre:64, pgrep:4, ps:4 |
| jbd2 journal structures | 33 | 104 | +0 | 54 | 21 | 5 | rm:22, bash:12, ld:6 |
| vmalloc page tables (kernel PTEs for vmap areas, permanent) | 6 | 224 | +0 | 53 | 17 | 4 | stress-ng-pthre:53 |
| xarray / radix tree nodes | 300 | 276 | +0 | 52 | 10 | 4 | stress-ng-pthre:12, jbd2/vda-8:12, cc1:8 |
| bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) | 283 | 217 | +0 | 44 | 16 | 4 | sync:44 |
| exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) | 233 | 306 | +2 | 31 | 14 | 5 | bash:14, sshd-session:6, stress-ng-pthre:5 |
| workqueue / RCU / kthread | 60 | 127 | +0 | 21 | 6 | 4 | stress-ng-pthre:20, kworker/u32:2:1 |
| network (sk, skb, sockets, page_pool, netlink) | 438 | 432 | +0 | 16 | 2 | 2 | sshd-session:8, stat:8 |
| bdev page cache: ext4 directory blocks (__getblk_slow) | 171 | 42 | -147 | 12 | 9 | 3 | python3:8, bash:3, sleep:1 |
| kmalloc other (unknown caller) | 658 | 398 | +0 | 9 | 6 | 4 | stress-ng-pthre:8, stress-ng-vm:1 |
| vfs other (files, mounts, names, pipes, epoll) | 169 | 174 | -3 | 4 | 4 | 3 | ld:2, bash:1, stress-ng-pthre:1 |
| task: page tables | 48 | 47 | +0 | 4 | 4 | 3 | bash:2, sshd-session:2 |
| nsfs / pidfs stashed inodes and dentries | 8 | 11 | +0 | 4 | 4 | 3 | stat:3, stress-ng:1 |
| boot/static (hashes, btf, bpf pack, cma, its, mempool init, ring buffer, probes) | 6184 | 6174 | +0 | 0 | 0 | 0 |  |
| kernfs/sysfs/cgroup (node, inode) | 2601 | 1464 | +0 | 0 | 0 | 0 |  |
| percpu chunks | 340 | 340 | +0 | 0 | 0 | 0 |  |
| memcg slab obj_ext | 81 | 128 | +0 | 0 | 0 | 0 |  |
| vmalloc other | 129 | 97 | +0 | 0 | 0 | 0 |  |
| other | 90 | 90 | +0 | 0 | 0 | 0 |  |
| tracing / ftrace / tracefs | 18 | 18 | +0 | 0 | 0 | 0 |  |
| bdev page cache: ext4 bitmaps / group desc / extents (__getblk_slow) | 2 | 2 | +0 | 0 | 0 | 0 |  |
| ext4 buddy cache (ext4_mb_init_group) | 236 | 0 | -38 | 0 | 0 | 0 |  |

New blocks whose only non-movable content is one category: vmap_area slab (vmalloc bookkeeping): 1

Greedy: categories whose removal cleans the most remaining new blocks (ZONE_NORMAL = regions ≥ 4):

| step | remove category | new blocks cleaned | new blocks left | ZONE_NORMAL regions still tainted by new blocks | left per region |
|---|---|---|---|---|---|
| 1 | vmap_area slab (vmalloc bookkeeping) | 1 | 64 | 5 | 4:7,5:16,6:12,7:24,8:5 |

Blocks left need several categories at once: {buffer_head slab, dentry slab, ext4 inode slab, ext4 other (extent status, mballoc prealloc, jinode, xattr), other inode slab (debugfs, tracefs, shmem, sock, pipe)} ×2; {block I/O (bio, request, mempool), buffer_head slab, dentry slab, ext4 other (extent status, mballoc prealloc, jinode, xattr), jbd2 journal structures} ×1; {bdev page cache: ext4 inode table (__getblk_slow), task: task_struct/mm/signal/files/cred slab (copy_process), task: vma / maple tree slab, vmalloc page tables (kernel PTEs for vmap areas, permanent)} ×1; {bdev page cache: ext4 inode table (__getblk_slow), bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk), task: SVE state, task: task_struct/mm/signal/files/cred slab (copy_process), task: vma / maple tree slab} ×1; {block I/O (bio, request, mempool), buffer_head slab, nsfs / pidfs stashed inodes and dentries, other inode slab (debugfs, tracefs, shmem, sock, pipe)} ×1; {dentry slab, ext4 other (extent status, mballoc prealloc, jinode, xattr), jbd2 journal structures} ×1

New blocks in ZONE_NORMAL (block: pages, categories):

- region 4 block 2216 (Unmovable): 1 pages; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:1
- region 4 block 2217 (Unmovable): 3 pages; bdev page cache: ext4 inode table (__getblk_slow) 2; task: page tables 1 — comms sleep:1, sshd-session:1, python3:1
- region 4 block 2323 (Reclaimable): 59 pages; ext4 inode slab 16; xarray / radix tree nodes 12; dentry slab 8; proc inodes / proc 8; buffer_head slab 6; other inode slab (debugfs, tracefs, shmem, sock, pipe) 6; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; block I/O (bio, request, mempool) 1 — comms bash:20, cc1:8, find:8
- region 4 block 2424 (Reclaimable): 68 pages; dentry slab 19; ext4 inode slab 16; ext4 other (extent status, mballoc prealloc, jinode, xattr) 12; buffer_head slab 9; proc inodes / proc 8; jbd2 journal structures 3; block I/O (bio, request, mempool) 1 — comms bash:22, stat:16, stress-ng-pthre:10
- region 4 block 2476 (Unmovable): 49 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 28; page_owner stackdepot (observer) 8; workqueue / RCU / kthread 4; buffer_head slab 4; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 2; vmap_area slab (vmalloc bookkeeping) 2; kmalloc other (unknown caller) 1 — comms stress-ng-pthre:24, collect2:8, stat:4
- region 4 block 2477 (Unmovable): 53 pages; block I/O (bio, request, mempool) 32; task: task_struct/mm/signal/files/cred slab (copy_process) 8; vmap_area slab (vmalloc bookkeeping) 4; buffer_head slab 4; bdev page cache: ext4 inode table (__getblk_slow) 3; task: vma / maple tree slab 1; kmalloc other (unknown caller) 1 — comms kworker/u32:3:16, stress-ng-pthre:12, kworker/u32:1:8
- region 4 block 2486 (Reclaimable): 41 pages; ext4 inode slab 24; ext4 other (extent status, mballoc prealloc, jinode, xattr) 6; buffer_head slab 3; dentry slab 3; jbd2 journal structures 2; block I/O (bio, request, mempool) 2; nsfs / pidfs stashed inodes and dentries 1 — comms stat:17, cat:9, bash:7
- region 4 block 2487 (Reclaimable): 36 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 15; buffer_head slab 5; xarray / radix tree nodes 4; proc inodes / proc 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 4; dentry slab 2; jbd2 journal structures 1; block I/O (bio, request, mempool) 1 — comms bash:12, stat:8, kworker/u32:3:5
- region 5 block 2588 (Reclaimable): 10 pages; ext4 inode slab 8; dentry slab 1; jbd2 journal structures 1 — comms cat:8, stress-ng-pthre:1, mkdir:1
- region 5 block 2589 (Reclaimable): 17 pages; ext4 inode slab 8; ext4 other (extent status, mballoc prealloc, jinode, xattr) 4; other inode slab (debugfs, tracefs, shmem, sock, pipe) 3; dentry slab 1; buffer_head slab 1 — comms cat:8, bash:7, rm:2
- region 5 block 2600 (Unmovable): 87 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 24; bdev page cache: ext4 inode table (__getblk_slow) 10; vmalloc page tables (kernel PTEs for vmap areas, permanent) 8; task: SVE state 8; network (sk, skb, sockets, page_pool, netlink) 8; buffer_head slab 8; vmap_area slab (vmalloc bookkeeping) 6; workqueue / RCU / kthread 4; page_owner stackdepot (observer) 4; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 3; bdev page cache: ext4 directory blocks (__getblk_slow) 2; kmalloc other (unknown caller) 1; dentry slab 1 — comms stress-ng-pthre:43, stress-ng-fork:9, sshd-session:8
- region 5 block 2601 (Unmovable): 54 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 16; task: vma / maple tree slab 10; block I/O (bio, request, mempool) 10; page_owner stackdepot (observer) 8; bdev page cache: ext4 inode table (__getblk_slow) 3; vmap_area slab (vmalloc bookkeeping) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; task: page tables 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:24, kworker/u32:0:8, systemd-journal:5
- region 5 block 2664 (Reclaimable): 19 pages; buffer_head slab 7; dentry slab 4; proc inodes / proc 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1; jbd2 journal structures 1 — comms bash:8, stress-ng-pthre:5, jbd2/vda-8:3
- region 5 block 2665 (Reclaimable): 60 pages; ext4 inode slab 32; other inode slab (debugfs, tracefs, shmem, sock, pipe) 10; buffer_head slab 5; xarray / radix tree nodes 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; dentry slab 3; jbd2 journal structures 2; block I/O (bio, request, mempool) 1 — comms bash:25, rm:11, cat:9
- region 5 block 2700 (Reclaimable): 19 pages; ext4 inode slab 8; proc inodes / proc 4; jbd2 journal structures 3; dentry slab 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2 — comms cat:8, stress-ng-pthre:6, bash:3
- region 5 block 2701 (Reclaimable): 22 pages; proc inodes / proc 8; buffer_head slab 6; jbd2 journal structures 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; block I/O (bio, request, mempool) 2; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1; dentry slab 1 — comms stress-ng-pthre:9, bash:5, jbd2/vda-8:4
- region 5 block 2822 (Reclaimable): 14 pages; dentry slab 5; jbd2 journal structures 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; buffer_head slab 2; block I/O (bio, request, mempool) 1 — comms rm:3, bash:3, ld:2
- region 5 block 2876 (Unmovable): 10 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 4; bdev page cache: ext4 inode table (__getblk_slow) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; task: vma / maple tree slab 1; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:5, bash:2, sleep:1
- region 5 block 2931 (Reclaimable): 17 pages; ext4 other (extent status, mballoc prealloc, jinode, xattr) 4; dentry slab 4; proc inodes / proc 4; buffer_head slab 3; jbd2 journal structures 2 — comms stress-ng-pthre:8, bash:4, mkdir:2
- region 5 block 2962 (Unmovable): 86 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 24; buffer_head slab 16; task: SVE state 16; block I/O (bio, request, mempool) 10; task: vma / maple tree slab 5; vmap_area slab (vmalloc bookkeeping) 4; page_owner stackdepot (observer) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 1; bdev page cache: ext4 inode table (__getblk_slow) 1; task: page tables 1 — comms stress-ng-pthre:39, bash:9, kworker/u32:0:8
- region 5 block 2963 (Unmovable): 30 pages; buffer_head slab 16; task: task_struct/mm/signal/files/cred slab (copy_process) 9; vmap_area slab (vmalloc bookkeeping) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; bdev page cache: ext4 inode table (__getblk_slow) 1; dentry slab 1 — comms stress-ng-pthre:11, bash:10, dd:8
- region 5 block 2974 (Reclaimable): 40 pages; ext4 inode slab 16; dentry slab 11; ext4 other (extent status, mballoc prealloc, jinode, xattr) 7; jbd2 journal structures 4; buffer_head slab 2 — comms rm:15, bash:13, stat:6
- region 5 block 2975 (Reclaimable): 16 pages; ext4 inode slab 8; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; buffer_head slab 2; dentry slab 2; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1 — comms rm:10, bash:3, stat:2
- region 5 block 2991 (Unmovable): 21 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 12; bdev page cache: ext4 inode table (__getblk_slow) 4; task: vma / maple tree slab 3; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1 — comms stress-ng-pthre:8, bash:5, sleep:3
- region 6 block 3190 (Unmovable): 68 pages; block I/O (bio, request, mempool) 17; task: SVE state 16; task: task_struct/mm/signal/files/cred slab (copy_process) 10; bdev page cache: ext4 inode table (__getblk_slow) 7; page_owner stackdepot (observer) 4; workqueue / RCU / kthread 4; buffer_head slab 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; vmap_area slab (vmalloc bookkeeping) 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1; task: vma / maple tree slab 1 — comms stress-ng-pthre:30, kworker/u32:1:17, bash:8
- region 6 block 3191 (Unmovable): 22 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; task: vma / maple tree slab 4; page_owner stackdepot (observer) 4; vmap_area slab (vmalloc bookkeeping) 3; bdev page cache: ext4 inode table (__getblk_slow) 2; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1 — comms stress-ng-fork:9, xargs:4, stress-ng-pthre:3
- region 6 block 3214 (Unmovable): 68 pages; bdev page cache: ext4 inode table (__getblk_slow) 10; task: task_struct/mm/signal/files/cred slab (copy_process) 9; page_owner stackdepot (observer) 8; task: SVE state 8; task: vma / maple tree slab 7; vmalloc page tables (kernel PTEs for vmap areas, permanent) 6; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 6; vmap_area slab (vmalloc bookkeeping) 5; buffer_head slab 4; block I/O (bio, request, mempool) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 1; vfs other (files, mounts, names, pipes, epoll) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:22, stress-ng-fork:12, sync:6
- region 6 block 3215 (Unmovable): 82 pages; block I/O (bio, request, mempool) 24; task: task_struct/mm/signal/files/cred slab (copy_process) 21; buffer_head slab 8; task: SVE state 8; bdev page cache: ext4 inode table (__getblk_slow) 5; vmap_area slab (vmalloc bookkeeping) 4; page_owner stackdepot (observer) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; bdev page cache: ext4 directory blocks (__getblk_slow) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; task: vma / maple tree slab 1 — comms stress-ng-pthre:36, sleep:10, kworker/u32:0:8
- region 6 block 3240 (Unmovable): 22 pages; task: SVE state 8; task: task_struct/mm/signal/files/cred slab (copy_process) 8; task: vma / maple tree slab 2; bdev page cache: ext4 inode table (__getblk_slow) 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:20, sleep:1, bash:1
- region 6 block 3384 (Unmovable): 53 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 25; task: SVE state 8; bdev page cache: ext4 inode table (__getblk_slow) 5; vmap_area slab (vmalloc bookkeeping) 4; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 4; task: vma / maple tree slab 3; block I/O (bio, request, mempool) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 1; dentry slab 1 — comms stress-ng-pthre:31, bash:8, collect2:8
- region 6 block 3440 (Unmovable): 15 pages; task: SVE state 8; page_owner stackdepot (observer) 4; vmap_area slab (vmalloc bookkeeping) 2; task: page tables 1 — comms stress-ng-pthre:13, stress-ng-fork:1, sshd-session:1
- region 6 block 3441 (Unmovable): 12 pages; page_owner stackdepot (observer) 4; vmap_area slab (vmalloc bookkeeping) 2; task: task_struct/mm/signal/files/cred slab (copy_process) 2; task: vma / maple tree slab 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; bdev page cache: ext4 inode table (__getblk_slow) 1 — comms bash:5, stress-ng-fork:3, cat:2
- region 6 block 3540 (Unmovable): 25 pages; buffer_head slab 7; task: vma / maple tree slab 6; proc inodes / proc 4; xarray / radix tree nodes 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; bdev page cache: ext4 inode table (__getblk_slow) 1; vmap_area slab (vmalloc bookkeeping) 1 — comms cat:6, bash:5, stress-ng-pthre:5
- region 6 block 3541 (Reclaimable): 15 pages; proc inodes / proc 4; xarray / radix tree nodes 4; buffer_head slab 2; dentry slab 2; block I/O (bio, request, mempool) 1; nsfs / pidfs stashed inodes and dentries 1; jbd2 journal structures 1 — comms stress-ng-pthre:6, ps:4, bash:1
- region 6 block 3564 (Unmovable): 19 pages; block I/O (bio, request, mempool) 8; task: SVE state 8; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms kworker/u32:1:8, stress-ng-pthre:8, sync:2
- region 6 block 3565 (Unmovable): 71 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 27; buffer_head slab 8; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 8; task: SVE state 8; ext4 other (extent status, mballoc prealloc, jinode, xattr) 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; bdev page cache: ext4 inode table (__getblk_slow) 3; task: vma / maple tree slab 3; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 2; dentry slab 1; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:23, bash:13, stress-ng-fork:10
- region 7 block 3734 (Reclaimable): 25 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 10; xarray / radix tree nodes 8; buffer_head slab 4; dentry slab 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stat:8, jbd2/vda-8:6, stress-ng-pthre:5
- region 7 block 3735 (Reclaimable): 18 pages; ext4 inode slab 8; other inode slab (debugfs, tracefs, shmem, sock, pipe) 8; jbd2 journal structures 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms cat:8, stat:8, bash:1
- region 7 block 3740 (Unmovable): 48 pages; block I/O (bio, request, mempool) 9; buffer_head slab 8; task: SVE state 8; bdev page cache: ext4 inode table (__getblk_slow) 7; task: task_struct/mm/signal/files/cred slab (copy_process) 7; vmap_area slab (vmalloc bookkeeping) 3; dentry slab 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1; task: vma / maple tree slab 1 — comms stress-ng-pthre:12, kworker/u32:1:9, bash:7
- region 7 block 3741 (Unmovable): 34 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; block I/O (bio, request, mempool) 8; vmap_area slab (vmalloc bookkeeping) 5; bdev page cache: ext4 inode table (__getblk_slow) 5; buffer_head slab 4; task: vma / maple tree slab 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2 — comms stress-ng-pthre:12, bash:9, sleep:4
- region 7 block 3746 (Unmovable): 12 pages; buffer_head slab 4; vmap_area slab (vmalloc bookkeeping) 3; bdev page cache: ext4 inode table (__getblk_slow) 2; task: vma / maple tree slab 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms dd:4, bash:3, stress-ng-pthre:3
- region 7 block 3780 (Unmovable): 41 pages; block I/O (bio, request, mempool) 8; task: task_struct/mm/signal/files/cred slab (copy_process) 8; task: vma / maple tree slab 5; workqueue / RCU / kthread 4; page_owner stackdepot (observer) 4; bdev page cache: ext4 inode table (__getblk_slow) 3; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; vmap_area slab (vmalloc bookkeeping) 1; vfs other (files, mounts, names, pipes, epoll) 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1 — comms stress-ng-pthre:21, kworker/u32:3:8, stress-ng-vm:4
- region 7 block 3781 (Unmovable): 33 pages; block I/O (bio, request, mempool) 8; buffer_head slab 8; task: vma / maple tree slab 5; vmap_area slab (vmalloc bookkeeping) 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; bdev page cache: ext4 inode table (__getblk_slow) 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1; task: task_struct/mm/signal/files/cred slab (copy_process) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:9, sleep:8, bash:5
- region 7 block 3782 (Unmovable): 60 pages; block I/O (bio, request, mempool) 10; page_owner stackdepot (observer) 8; task: SVE state 8; vmap_area slab (vmalloc bookkeeping) 6; vmalloc page tables (kernel PTEs for vmap areas, permanent) 5; task: task_struct/mm/signal/files/cred slab (copy_process) 5; task: vma / maple tree slab 4; kmalloc other (unknown caller) 4; buffer_head slab 4; bdev page cache: ext4 inode table (__getblk_slow) 2; dentry slab 1; workqueue / RCU / kthread 1; bdev page cache: ext4 directory blocks (__getblk_slow) 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1 — comms stress-ng-pthre:28, mkdir:12, bash:5
- region 7 block 3783 (Unmovable): 47 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 17; bdev page cache: ext4 inode table (__getblk_slow) 8; page_owner stackdepot (observer) 4; workqueue / RCU / kthread 4; task: vma / maple tree slab 3; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; block I/O (bio, request, mempool) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:21, stress-ng-fork:11, bash:5
- region 7 block 3790 (Reclaimable): 32 pages; proc inodes / proc 8; buffer_head slab 7; ext4 other (extent status, mballoc prealloc, jinode, xattr) 6; dentry slab 4; xarray / radix tree nodes 4; jbd2 journal structures 3 — comms stress-ng-pthre:12, bash:7, kworker/u32:1:6
- region 7 block 3791 (Reclaimable): 36 pages; ext4 inode slab 24; buffer_head slab 6; xarray / radix tree nodes 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2 — comms rm:17, bash:13, stress-ng-fork:4
- region 7 block 3796 (Reclaimable): 24 pages; ext4 inode slab 8; xarray / radix tree nodes 4; proc inodes / proc 4; buffer_head slab 4; dentry slab 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; jbd2 journal structures 1 — comms bash:14, jbd2/vda-8:5, stress-ng-pthre:4
- region 7 block 3797 (Reclaimable): 85 pages; ext4 inode slab 40; ext4 other (extent status, mballoc prealloc, jinode, xattr) 13; buffer_head slab 12; proc inodes / proc 8; jbd2 journal structures 4; xarray / radix tree nodes 4; dentry slab 3; block I/O (bio, request, mempool) 1 — comms bash:21, cat:17, stress-ng-pthre:11
- region 7 block 3816 (Unmovable): 47 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 9; buffer_head slab 8; task: vma / maple tree slab 7; vmalloc page tables (kernel PTEs for vmap areas, permanent) 6; bdev page cache: ext4 inode table (__getblk_slow) 6; page_owner stackdepot (observer) 4; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; bdev page cache: ext4 directory blocks (__getblk_slow) 1; dentry slab 1; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:21, dd:8, python3:4
- region 7 block 3817 (Unmovable): 53 pages; buffer_head slab 8; jbd2 journal structures 8; page_owner stackdepot (observer) 8; vmap_area slab (vmalloc bookkeeping) 7; task: task_struct/mm/signal/files/cred slab (copy_process) 6; bdev page cache: ext4 inode table (__getblk_slow) 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; task: vma / maple tree slab 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1 — comms stress-ng-pthre:13, rm:12, dd:8
- region 7 block 3828 (Unmovable): 52 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 24; vmalloc page tables (kernel PTEs for vmap areas, permanent) 6; bdev page cache: ext4 inode table (__getblk_slow) 5; page_owner stackdepot (observer) 4; task: vma / maple tree slab 4; buffer_head slab 4; vmap_area slab (vmalloc bookkeeping) 3; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2 — comms stress-ng-pthre:37, ld:4, dd:4
- region 7 block 3829 (Unmovable): 35 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 12; page_owner stackdepot (observer) 8; network (sk, skb, sockets, page_pool, netlink) 8; buffer_head slab 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:10, stat:8, dd:4
- region 7 block 3846 (Unmovable): 17 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 10; bdev page cache: ext4 inode table (__getblk_slow) 3; vmap_area slab (vmalloc bookkeeping) 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1; task: vma / maple tree slab 1 — comms stress-ng-pthre:11, stress-ng-fork:3, bash:2
- region 7 block 3847 (Unmovable): 32 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 14; task: SVE state 8; vmap_area slab (vmalloc bookkeeping) 4; bdev page cache: ext4 inode table (__getblk_slow) 3; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; task: vma / maple tree slab 1 — comms stress-ng-pthre:24, stress-ng-fork:3, sync:2
- region 7 block 3852 (Reclaimable): 16 pages; ext4 inode slab 8; buffer_head slab 4; dentry slab 2; nsfs / pidfs stashed inodes and dentries 1; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1 — comms bash:11, jbd2/vda-8:3, stat:1
- region 7 block 3853 (Reclaimable): 40 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 18; ext4 inode slab 8; buffer_head slab 5; proc inodes / proc 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 3; dentry slab 1; jbd2 journal structures 1 — comms stat:17, bash:9, cat:8
- region 7 block 3974 (Reclaimable): 7 pages; buffer_head slab 4; other inode slab (debugfs, tracefs, shmem, sock, pipe) 1; block I/O (bio, request, mempool) 1; nsfs / pidfs stashed inodes and dentries 1 — comms jbd2/vda-8:4, bash:1, cat:1
- region 7 block 3975 (Reclaimable): 12 pages; dentry slab 9; jbd2 journal structures 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:8, cat:1, ld:1
- region 7 block 4035 (Reclaimable): 15 pages; ext4 inode slab 8; buffer_head slab 6; jbd2 journal structures 1 — comms stat:8, bash:4, jbd2/vda-8:2
- region 8 block 4108 (Unmovable): 33 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 16; block I/O (bio, request, mempool) 8; task: vma / maple tree slab 3; vmap_area slab (vmalloc bookkeeping) 2; vfs other (files, mounts, names, pipes, epoll) 1; bdev page cache: ext4 inode table (__getblk_slow) 1; dentry slab 1; kmalloc other (unknown caller) 1 — comms stress-ng-pthre:18, kworker/2:1H:8, stress-ng-fork:4
- region 8 block 4109 (Unmovable): 35 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 12; block I/O (bio, request, mempool) 9; jbd2 journal structures 8; bdev page cache: ext4 inode table (__getblk_slow) 4; kmalloc other (unknown caller) 1; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:14, kworker/u32:1:9, rm:8
- region 8 block 4124 (Unmovable): 46 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 17; task: SVE state 16; bdev page cache: ext4 inode table (__getblk_slow) 5; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; task: vma / maple tree slab 1; proc inodes / proc 1 — comms stress-ng-pthre:24, collect2:8, gcc:4
- region 8 block 4125 (Unmovable): 51 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 24; page_owner stackdepot (observer) 12; buffer_head slab 8; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; task: vma / maple tree slab 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1; vfs other (files, mounts, names, pipes, epoll) 1 — comms stress-ng-pthre:26, dd:8, kworker/u32:1:4
- region 8 block 4331 (Reclaimable): 6 pages; dentry slab 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; other inode slab (debugfs, tracefs, shmem, sock, pipe) 2 — comms bash:3, stat:1, rm:1

| category | site (first 3 frames) | pages in new blocks | blocks |
|---|---|---|---|
| task: task_struct/mm/signal/files/cred slab (copy_process) | `copy_process <- kernel_clone <- __do_sys_clone3` | 306 | 27 |
| ext4 inode slab | `ext4_alloc_inode <- alloc_inode <- iget_locked` | 168 | 14 |
| task: SVE state | `sve_alloc <- do_sve_acc <- el0_sve_acc` | 136 | 14 |
| buffer_head slab | `alloc_slab_obj_exts <- __memcg_slab_post_alloc_hook <- alloc_buffer_head` | 136 | 20 |
| bdev page cache: ext4 inode table (__getblk_slow) | `filemap_alloc_folio_noprof.part.0 <- __filemap_get_folio_mpol <- __getblk_slow` | 120 | 32 |
| page_owner stackdepot (observer) | `register_dummy_stack <- init_page_owner <- page_ext_init` | 104 | 18 |
| block I/O (bio, request, mempool) | `bio_alloc_bioset <- ext4_bio_write_folio <- mpage_submit_folio` | 98 | 10 |
| vmap_area slab (vmalloc bookkeeping) | `alloc_vmap_area <- __get_vm_area_node <- copy_process` | 82 | 32 |
| ext4 inode slab | `ext4_alloc_inode <- alloc_inode <- new_inode` | 72 | 8 |
| buffer_head slab | `alloc_buffer_head <- create_empty_buffers <- ext4_block_write_begin` | 70 | 22 |
| proc inodes / proc | `alloc_inode <- path_from_stashed <- ns_get_path` | 64 | 11 |
| vmalloc page tables (kernel PTEs for vmap areas, permanent) | `__pte_alloc_kernel <- vmap_small_pages_range_noflush <- __vmap_pages_range_noflush` | 53 | 17 |
| other inode slab (debugfs, tracefs, shmem, sock, pipe) | `sock_alloc_inode <- alloc_inode <- sock_alloc` | 48 | 5 |
| bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) | `bio_alloc_bioset <- __bh_submit <- __block_write_full_folio` | 44 | 16 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `copy_process <- kernel_clone <- __do_sys_clone` | 44 | 7 |
| dentry slab | `__d_alloc <- d_alloc_anon <- path_from_stashed` | 42 | 18 |
| block I/O (bio, request, mempool) | `mempool_alloc_slab <- mempool_alloc_noprof <- sg_pool_alloc` | 40 | 5 |
| buffer_head slab | `alloc_buffer_head <- jbd2_journal_write_metadata_buffer <- jbd2_journal_commit_transaction` | 37 | 17 |
| dentry slab | `__d_alloc <- d_alloc_parallel <- __lookup_slow` | 35 | 7 |
| task: vma / maple tree slab | `vm_area_dup <- dup_mmap <- copy_process` | 33 | 22 |
| xarray / radix tree nodes | `xas_alloc <- xas_create <- xas_store` | 32 | 6 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `ext4_free_blocks <- ext4_ext_remove_space <- ext4_ext_truncate` | 24 | 17 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `futex_hash_allocate <- futex_hash_allocate_default <- copy_process` | 24 | 3 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `__es_insert_extent <- ext4_es_cache_extent <- ext4_ext_map_blocks` | 20 | 13 |
| xarray / radix tree nodes | `radix_tree_node_alloc.constprop.0 <- idr_get_free <- idr_alloc_u32` | 20 | 5 |
| workqueue / RCU / kthread | `__alloc_empty_sheaf <- __kfree_rcu_sheaf <- kvfree_call_rcu` | 20 | 5 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | `ext4_inode_attach_jinode <- ext4_file_open <- do_dentry_open` | 19 | 14 |
| other inode slab (debugfs, tracefs, shmem, sock, pipe) | `jbd2_journal_add_journal_head <- jbd2_journal_get_write_access <- __ext4_journal_get_write_access` | 18 | 12 |
| task: vma / maple tree slab | `__alloc_empty_sheaf <- __kfree_rcu_sheaf <- kvfree_call_rcu` | 16 | 4 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `alloc_pid <- copy_process <- kernel_clone` | 16 | 8 |

## `s14-shrink-compact`: 52232 non-movable pages in 209 blocks, 6 regions (Δ vs `s13-drop3b`: -2834 pages, -1 blocks)

Per region (pages / blocks; new blocks = non-movable here, clean in `s0-boot`):

| region | `s0-boot` pages / blocks | `s14-shrink-compact` pages / blocks | new blocks |
|---|---|---|---|
| 3 | 512 / 1 | 512 / 1 | 0 |
| 4 | 54412 / 145 | 50670 / 151 | 7 |
| 5 | 0 / 0 | 287 / 16 | 16 |
| 6 | 0 / 0 | 228 / 12 | 12 |
| 7 | 0 / 0 | 468 / 24 | 24 |
| 8 | 0 / 0 | 67 / 5 | 5 |

64 new blocks in regions {4: 7, 5: 16, 6: 12, 7: 24, 8: 5}; 1 reference blocks now clean.

| site category | pages `s0-boot` | pages `s14-shrink-compact` | Δ vs `s13-drop3b` | pages in new blocks | new blocks touched | regions | top comms in new blocks (pages) |
|---|---|---|---|---|---|---|---|
| buffer_head slab | 1064 | 485 | -84 | 210 | 41 | 5 | dd:88, bash:83, jbd2/vda-8:37 |
| ext4 inode slab | 266 | 378 | -88 | 184 | 14 | 3 | bash:64, cat:56, rm:40 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | 1250 | 1392 | -739 | 112 | 18 | 5 | stress-ng-pthre:77, stress-ng-fork:27, collect2:8 |
| page_owner stackdepot (observer) | 37014 | 37251 | +0 | 104 | 18 | 5 | stress-ng-vm:16, rm:12, bash:12 |
| dentry slab | 928 | 577 | -20 | 93 | 31 | 5 | stress-ng-pthre:36, stat:32, bash:10 |
| task: SVE state | 8 | 216 | -144 | 80 | 8 | 4 | stress-ng-pthre:80 |
| vmap_area slab (vmalloc bookkeeping) | 61 | 261 | -33 | 72 | 31 | 5 | stress-ng-pthre:63, stress-ng-fork:7, bash:2 |
| proc inodes / proc | 283 | 308 | -48 | 64 | 13 | 4 | stress-ng-pthre:56, pgrep:4, ps:4 |
| vmalloc page tables (kernel PTEs for vmap areas, permanent) | 6 | 224 | +0 | 53 | 17 | 4 | stress-ng-pthre:53 |
| task: vma / maple tree slab | 280 | 358 | -126 | 52 | 19 | 5 | stress-ng-pthre:26, stress-ng-fork:12, cat:10 |
| xarray / radix tree nodes | 300 | 272 | -4 | 52 | 10 | 4 | stress-ng-pthre:12, jbd2/vda-8:12, cc1:8 |
| bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) | 283 | 217 | +0 | 44 | 16 | 4 | sync:44 |
| exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) | 233 | 266 | -40 | 21 | 11 | 5 | sshd-session:6, bash:5, gcc:4 |
| workqueue / RCU / kthread | 60 | 114 | -13 | 20 | 5 | 4 | stress-ng-pthre:20 |
| block I/O (bio, request, mempool) | 399 | 134 | -384 | 17 | 9 | 4 | jbd2/vda-8:6, cat:4, gzip:4 |
| other inode slab (debugfs, tracefs, shmem, sock, pipe) | 531 | 509 | -123 | 16 | 2 | 1 | stat:16 |
| ext4 other (extent status, mballoc prealloc, jinode, xattr) | 32 | 32 | -204 | 13 | 10 | 3 | bash:5, find:3, mkdir:3 |
| network (sk, skb, sockets, page_pool, netlink) | 438 | 372 | -60 | 8 | 1 | 1 | sshd-session:8 |
| vfs other (files, mounts, names, pipes, epoll) | 169 | 160 | -14 | 5 | 5 | 2 | mkdir:2, ld:2, bash:1 |
| task: page tables | 48 | 45 | -2 | 4 | 4 | 3 | sshd-session:2, gzip:1, cat:1 |
| jbd2 journal structures | 33 | 10 | -94 | 1 | 1 | 1 | ld:1 |
| nsfs / pidfs stashed inodes and dentries | 8 | 6 | -5 | 1 | 1 | 1 | stat:1 |
| boot/static (hashes, btf, bpf pack, cma, its, mempool init, ring buffer, probes) | 6184 | 6170 | -4 | 0 | 0 | 0 |  |
| kernfs/sysfs/cgroup (node, inode) | 2601 | 1442 | -22 | 0 | 0 | 0 |  |
| kmalloc other (unknown caller) | 658 | 358 | -40 | 0 | 0 | 0 |  |
| percpu chunks | 340 | 340 | +0 | 0 | 0 | 0 |  |
| memcg slab obj_ext | 81 | 126 | -2 | 0 | 0 | 0 |  |
| vmalloc other | 129 | 97 | +0 | 0 | 0 | 0 |  |
| other | 90 | 90 | +0 | 0 | 0 | 0 |  |
| tracing / ftrace / tracefs | 18 | 18 | +0 | 0 | 0 | 0 |  |
| bdev page cache: ext4 inode table (__getblk_slow) | 720 | 2 | -499 | 0 | 0 | 0 |  |
| bdev page cache: ext4 bitmaps / group desc / extents (__getblk_slow) | 2 | 2 | +0 | 0 | 0 | 0 |  |
| bdev page cache: ext4 directory blocks (__getblk_slow) | 171 | 0 | -42 | 0 | 0 | 0 |  |
| ext4 buddy cache (ext4_mb_init_group) | 236 | 0 | +0 | 0 | 0 | 0 |  |

New blocks whose only non-movable content is one category: buffer_head slab: 2, dentry slab: 2, ext4 inode slab: 1, task: page tables: 1, exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs): 1, bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk): 1

Greedy: categories whose removal cleans the most remaining new blocks (ZONE_NORMAL = regions ≥ 4):

| step | remove category | new blocks cleaned | new blocks left | ZONE_NORMAL regions still tainted by new blocks | left per region |
|---|---|---|---|---|---|
| 1 | dentry slab | 2 | 62 | 5 | 4:7,5:16,6:12,7:23,8:4 |
| 2 | ext4 inode slab | 2 | 60 | 5 | 4:7,5:15,6:12,7:22,8:4 |
| 3 | buffer_head slab | 5 | 55 | 5 | 4:7,5:13,6:12,7:19,8:4 |
| 4 | proc inodes / proc | 4 | 51 | 5 | 4:7,5:9,6:12,7:19,8:4 |
| 5 | xarray / radix tree nodes | 4 | 47 | 5 | 4:6,5:9,6:12,7:16,8:4 |
| 6 | ext4 other (extent status, mballoc prealloc, jinode, xattr) | 3 | 44 | 5 | 4:5,5:7,6:12,7:16,8:4 |
| 7 | block I/O (bio, request, mempool) | 3 | 41 | 5 | 4:3,5:6,6:12,7:16,8:4 |
| 8 | other inode slab (debugfs, tracefs, shmem, sock, pipe) | 2 | 39 | 5 | 4:3,5:6,6:12,7:14,8:4 |
| 9 | jbd2 journal structures | 1 | 38 | 5 | 4:3,5:6,6:12,7:13,8:4 |
| 10 | nsfs / pidfs stashed inodes and dentries | 1 | 37 | 5 | 4:3,5:6,6:11,7:13,8:4 |
| 11 | task: page tables | 1 | 36 | 5 | 4:2,5:6,6:11,7:13,8:4 |
| 12 | vmap_area slab (vmalloc bookkeeping) | 1 | 35 | 5 | 4:2,5:5,6:11,7:13,8:4 |
| 13 | task: vma / maple tree slab | 4 | 31 | 5 | 4:1,5:5,6:10,7:12,8:3 |
| 14 | task: task_struct/mm/signal/files/cred slab (copy_process) | 2 | 29 | 5 | 4:1,5:4,6:10,7:12,8:2 |
| 15 | bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) | 2 | 27 | 5 | 4:1,5:4,6:9,7:11,8:2 |
| 16 | task: SVE state | 2 | 25 | 5 | 4:1,5:4,6:8,7:10,8:2 |
| 17 | vmalloc page tables (kernel PTEs for vmap areas, permanent) | 3 | 22 | 5 | 4:1,5:4,6:7,7:8,8:2 |
| 18 | page_owner stackdepot (observer) | 8 | 14 | 5 | 4:1,5:3,6:4,7:5,8:1 |
| 19 | exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) | 6 | 8 | 4 | 4:1,5:1,6:3,7:3 |
| 20 | vfs other (files, mounts, names, pipes, epoll) | 3 | 5 | 4 | 4:1,5:1,6:1,7:2 |
| 21 | workqueue / RCU / kthread | 4 | 1 | 1 | 5:1 |
| 22 | network (sk, skb, sockets, page_pool, netlink) | 1 | 0 | 0 |  |

New blocks in ZONE_NORMAL (block: pages, categories):

- region 4 block 2217 (Unmovable): 1 pages; task: page tables 1 — comms sshd-session:1
- region 4 block 2323 (Reclaimable): 44 pages; ext4 inode slab 16; xarray / radix tree nodes 12; dentry slab 7; buffer_head slab 5; proc inodes / proc 4 — comms bash:13, cc1:8, find:8
- region 4 block 2424 (Reclaimable): 51 pages; dentry slab 17; ext4 inode slab 16; proc inodes / proc 8; buffer_head slab 7; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; block I/O (bio, request, mempool) 1 — comms stat:15, bash:13, stress-ng-pthre:9
- region 4 block 2476 (Unmovable): 27 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; page_owner stackdepot (observer) 8; workqueue / RCU / kthread 4; buffer_head slab 4; vmap_area slab (vmalloc bookkeeping) 2; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1 — comms stress-ng-pthre:15, stat:4, dd:4
- region 4 block 2477 (Unmovable): 7 pages; buffer_head slab 4; vmap_area slab (vmalloc bookkeeping) 2; task: vma / maple tree slab 1 — comms bash:5, ld:1, stress-ng-pthre:1
- region 4 block 2486 (Reclaimable): 31 pages; ext4 inode slab 24; buffer_head slab 3; dentry slab 3; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stat:17, cat:8, bash:3
- region 4 block 2487 (Reclaimable): 15 pages; xarray / radix tree nodes 4; proc inodes / proc 4; buffer_head slab 4; dentry slab 2; block I/O (bio, request, mempool) 1 — comms stress-ng-pthre:5, kworker/u32:3:4, bash:4
- region 5 block 2588 (Reclaimable): 9 pages; ext4 inode slab 8; dentry slab 1 — comms cat:8, stress-ng-pthre:1
- region 5 block 2589 (Reclaimable): 10 pages; ext4 inode slab 8; dentry slab 1; buffer_head slab 1 — comms cat:8, bash:2
- region 5 block 2600 (Unmovable): 42 pages; vmalloc page tables (kernel PTEs for vmap areas, permanent) 8; network (sk, skb, sockets, page_pool, netlink) 8; task: task_struct/mm/signal/files/cred slab (copy_process) 7; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 4; workqueue / RCU / kthread 4; page_owner stackdepot (observer) 4; buffer_head slab 4; vmap_area slab (vmalloc bookkeeping) 3 — comms stress-ng-pthre:20, sshd-session:8, stress-ng-fork:4
- region 5 block 2601 (Unmovable): 23 pages; page_owner stackdepot (observer) 8; task: vma / maple tree slab 7; vmap_area slab (vmalloc bookkeeping) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; block I/O (bio, request, mempool) 2; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:6, systemd-journal:5, stress-ng-vm:4
- region 5 block 2664 (Reclaimable): 12 pages; buffer_head slab 4; dentry slab 4; proc inodes / proc 4 — comms stress-ng-pthre:5, jbd2/vda-8:3, bash:2
- region 5 block 2665 (Reclaimable): 36 pages; ext4 inode slab 24; buffer_head slab 5; xarray / radix tree nodes 4; dentry slab 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms bash:22, rm:8, as:4
- region 5 block 2700 (Reclaimable): 14 pages; ext4 inode slab 8; proc inodes / proc 4; dentry slab 2 — comms cat:8, stress-ng-pthre:6
- region 5 block 2701 (Reclaimable): 9 pages; proc inodes / proc 4; buffer_head slab 4; dentry slab 1 — comms stress-ng-pthre:5, jbd2/vda-8:4
- region 5 block 2822 (Reclaimable): 8 pages; dentry slab 5; buffer_head slab 2; block I/O (bio, request, mempool) 1 — comms cat:2, rm:2, bash:2
- region 5 block 2876 (Unmovable): 6 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 4; dentry slab 1; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:5, bash:1
- region 5 block 2931 (Reclaimable): 11 pages; dentry slab 4; proc inodes / proc 4; buffer_head slab 3 — comms stress-ng-pthre:8, bash:2, jbd2/vda-8:1
- region 5 block 2962 (Unmovable): 54 pages; buffer_head slab 16; task: task_struct/mm/signal/files/cred slab (copy_process) 13; task: SVE state 8; task: vma / maple tree slab 5; page_owner stackdepot (observer) 4; vmap_area slab (vmalloc bookkeeping) 3; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; dentry slab 1 — comms stress-ng-pthre:21, bash:8, dd:8
- region 5 block 2963 (Unmovable): 18 pages; buffer_head slab 16; vmap_area slab (vmalloc bookkeeping) 2 — comms bash:8, dd:8, stress-ng-pthre:2
- region 5 block 2974 (Reclaimable): 22 pages; dentry slab 11; ext4 inode slab 8; buffer_head slab 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms bash:11, stat:6, stress-ng-pthre:3
- region 5 block 2975 (Reclaimable): 12 pages; ext4 inode slab 8; buffer_head slab 2; dentry slab 2 — comms rm:8, bash:2, stat:2
- region 5 block 2991 (Unmovable): 1 pages; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1 — comms sshd-session:1
- region 6 block 3190 (Unmovable): 36 pages; task: SVE state 16; page_owner stackdepot (observer) 4; workqueue / RCU / kthread 4; buffer_head slab 4; task: task_struct/mm/signal/files/cred slab (copy_process) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; vfs other (files, mounts, names, pipes, epoll) 1; vmap_area slab (vmalloc bookkeeping) 1; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms stress-ng-pthre:22, bash:4, dd:4
- region 6 block 3191 (Unmovable): 6 pages; page_owner stackdepot (observer) 4; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; vmap_area slab (vmalloc bookkeeping) 1 — comms xargs:4, sshd-session:1, stress-ng-pthre:1
- region 6 block 3214 (Unmovable): 49 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 9; page_owner stackdepot (observer) 8; vmalloc page tables (kernel PTEs for vmap areas, permanent) 6; block I/O (bio, request, mempool) 6; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 6; task: vma / maple tree slab 5; vmap_area slab (vmalloc bookkeeping) 4; buffer_head slab 4; vfs other (files, mounts, names, pipes, epoll) 1 — comms stress-ng-pthre:13, stress-ng-fork:11, sync:6
- region 6 block 3215 (Unmovable): 34 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 12; buffer_head slab 8; vmap_area slab (vmalloc bookkeeping) 4; page_owner stackdepot (observer) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; task: page tables 1 — comms stress-ng-pthre:19, dd:8, jbd2/vda-8:4
- region 6 block 3240 (Unmovable): 19 pages; task: SVE state 8; task: task_struct/mm/signal/files/cred slab (copy_process) 8; task: vma / maple tree slab 2; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:19
- region 6 block 3384 (Unmovable): 8 pages; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 4; vmap_area slab (vmalloc bookkeeping) 3; vfs other (files, mounts, names, pipes, epoll) 1 — comms bash:5, stress-ng-pthre:3
- region 6 block 3440 (Unmovable): 15 pages; task: SVE state 8; page_owner stackdepot (observer) 4; vmap_area slab (vmalloc bookkeeping) 2; task: page tables 1 — comms stress-ng-pthre:13, stress-ng-fork:1, sshd-session:1
- region 6 block 3441 (Unmovable): 8 pages; page_owner stackdepot (observer) 4; vmap_area slab (vmalloc bookkeeping) 2; task: vma / maple tree slab 2 — comms bash:4, cat:2, stress-ng-pthre:1
- region 6 block 3540 (Unmovable): 16 pages; proc inodes / proc 4; task: vma / maple tree slab 4; xarray / radix tree nodes 4; buffer_head slab 3; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:5, pgrep:4, cat:4
- region 6 block 3541 (Reclaimable): 13 pages; proc inodes / proc 4; xarray / radix tree nodes 4; buffer_head slab 2; block I/O (bio, request, mempool) 1; dentry slab 1; nsfs / pidfs stashed inodes and dentries 1 — comms stress-ng-pthre:5, ps:4, bash:1
- region 6 block 3564 (Unmovable): 2 pages; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2 — comms sync:2
- region 6 block 3565 (Unmovable): 22 pages; task: SVE state 8; buffer_head slab 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; dentry slab 1; task: vma / maple tree slab 1; vmap_area slab (vmalloc bookkeeping) 1; task: task_struct/mm/signal/files/cred slab (copy_process) 1 — comms stress-ng-pthre:11, dd:4, sync:4
- region 7 block 3734 (Reclaimable): 22 pages; xarray / radix tree nodes 8; other inode slab (debugfs, tracefs, shmem, sock, pipe) 8; buffer_head slab 4; dentry slab 2 — comms stat:8, jbd2/vda-8:6, stress-ng-pthre:5
- region 7 block 3735 (Reclaimable): 8 pages; ext4 inode slab 8 — comms cat:8
- region 7 block 3740 (Unmovable): 21 pages; task: SVE state 8; buffer_head slab 4; vmap_area slab (vmalloc bookkeeping) 3; dentry slab 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1; task: task_struct/mm/signal/files/cred slab (copy_process) 1 — comms stress-ng-pthre:11, bash:5, sync:2
- region 7 block 3741 (Unmovable): 11 pages; buffer_head slab 4; vmap_area slab (vmalloc bookkeeping) 3; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; dentry slab 1; task: vma / maple tree slab 1 — comms dd:4, stress-ng-pthre:2, sync:2
- region 7 block 3746 (Unmovable): 9 pages; buffer_head slab 4; vmap_area slab (vmalloc bookkeeping) 3; task: page tables 1; task: vma / maple tree slab 1 — comms dd:4, stress-ng-pthre:3, cat:1
- region 7 block 3780 (Unmovable): 16 pages; workqueue / RCU / kthread 4; page_owner stackdepot (observer) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; task: vma / maple tree slab 2; vmap_area slab (vmalloc bookkeeping) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1; vfs other (files, mounts, names, pipes, epoll) 1 — comms stress-ng-pthre:10, stress-ng-vm:4, find:1
- region 7 block 3781 (Unmovable): 21 pages; buffer_head slab 8; vmap_area slab (vmalloc bookkeeping) 4; task: vma / maple tree slab 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms stress-ng-pthre:9, dd:4, bash:4
- region 7 block 3782 (Unmovable): 30 pages; page_owner stackdepot (observer) 8; vmap_area slab (vmalloc bookkeeping) 5; vmalloc page tables (kernel PTEs for vmap areas, permanent) 5; task: task_struct/mm/signal/files/cred slab (copy_process) 5; buffer_head slab 4; block I/O (bio, request, mempool) 2; dentry slab 1 — comms stress-ng-pthre:11, mkdir:4, stress-ng-fork:4
- region 7 block 3783 (Unmovable): 27 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; page_owner stackdepot (observer) 4; workqueue / RCU / kthread 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 3; task: vma / maple tree slab 2; block I/O (bio, request, mempool) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; vmap_area slab (vmalloc bookkeeping) 1; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1 — comms stress-ng-pthre:20, stress-ng-fork:2, jbd2/vda-8:2
- region 7 block 3790 (Reclaimable): 21 pages; proc inodes / proc 8; buffer_head slab 5; dentry slab 4; xarray / radix tree nodes 4 — comms stress-ng-pthre:12, stress-ng-fork:4, jbd2/vda-8:3
- region 7 block 3791 (Reclaimable): 26 pages; ext4 inode slab 16; buffer_head slab 6; xarray / radix tree nodes 4 — comms rm:16, bash:4, stress-ng-fork:4
- region 7 block 3796 (Reclaimable): 21 pages; ext4 inode slab 8; xarray / radix tree nodes 4; proc inodes / proc 4; buffer_head slab 4; dentry slab 1 — comms bash:11, jbd2/vda-8:5, stress-ng-pthre:4
- region 7 block 3797 (Reclaimable): 52 pages; ext4 inode slab 24; buffer_head slab 10; proc inodes / proc 8; xarray / radix tree nodes 4; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; dentry slab 2; block I/O (bio, request, mempool) 1; jbd2 journal structures 1 — comms bash:15, stress-ng-pthre:10, cat:9
- region 7 block 3816 (Unmovable): 29 pages; buffer_head slab 8; vmalloc page tables (kernel PTEs for vmap areas, permanent) 6; task: vma / maple tree slab 5; page_owner stackdepot (observer) 4; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 2; ext4 other (extent status, mballoc prealloc, jinode, xattr) 2; dentry slab 1; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:11, dd:8, cat:4
- region 7 block 3817 (Unmovable): 36 pages; buffer_head slab 8; page_owner stackdepot (observer) 8; vmap_area slab (vmalloc bookkeeping) 5; task: task_struct/mm/signal/files/cred slab (copy_process) 5; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; task: vma / maple tree slab 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stress-ng-pthre:12, dd:8, sshd-session:5
- region 7 block 3828 (Unmovable): 19 pages; vmalloc page tables (kernel PTEs for vmap areas, permanent) 6; page_owner stackdepot (observer) 4; task: vma / maple tree slab 4; vmap_area slab (vmalloc bookkeeping) 2; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; dentry slab 1 — comms stress-ng-pthre:12, ld:4, sync:2
- region 7 block 3829 (Unmovable): 18 pages; page_owner stackdepot (observer) 8; buffer_head slab 4; task: task_struct/mm/signal/files/cred slab (copy_process) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 2 — comms dd:4, mkdir:4, stress-ng-fork:4
- region 7 block 3846 (Unmovable): 13 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 8; vmap_area slab (vmalloc bookkeeping) 2; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1; vfs other (files, mounts, names, pipes, epoll) 1; task: vma / maple tree slab 1 — comms stress-ng-pthre:11, mkdir:1, stress-ng-fork:1
- region 7 block 3847 (Unmovable): 19 pages; task: SVE state 8; vmap_area slab (vmalloc bookkeeping) 4; task: task_struct/mm/signal/files/cred slab (copy_process) 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2; task: vma / maple tree slab 1 — comms stress-ng-pthre:16, sync:2, stress-ng-fork:1
- region 7 block 3852 (Reclaimable): 14 pages; ext4 inode slab 8; buffer_head slab 4; dentry slab 2 — comms bash:10, jbd2/vda-8:3, stress-ng-pthre:1
- region 7 block 3853 (Reclaimable): 18 pages; other inode slab (debugfs, tracefs, shmem, sock, pipe) 8; proc inodes / proc 4; buffer_head slab 4; dentry slab 1; ext4 other (extent status, mballoc prealloc, jinode, xattr) 1 — comms stat:9, bash:5, stress-ng-pthre:4
- region 7 block 3974 (Reclaimable): 4 pages; buffer_head slab 4 — comms jbd2/vda-8:4
- region 7 block 3975 (Reclaimable): 7 pages; dentry slab 7 — comms stress-ng-pthre:6, cat:1
- region 7 block 4035 (Reclaimable): 6 pages; buffer_head slab 6 — comms bash:4, jbd2/vda-8:2
- region 8 block 4108 (Unmovable): 4 pages; task: vma / maple tree slab 2; vmap_area slab (vmalloc bookkeeping) 2 — comms stress-ng-fork:3, stress-ng-pthre:1
- region 8 block 4109 (Unmovable): 5 pages; task: task_struct/mm/signal/files/cred slab (copy_process) 4; vmap_area slab (vmalloc bookkeeping) 1 — comms stress-ng-pthre:5
- region 8 block 4124 (Unmovable): 31 pages; task: SVE state 16; task: task_struct/mm/signal/files/cred slab (copy_process) 9; exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) 4; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 2 — comms stress-ng-pthre:24, gcc:4, sync:2
- region 8 block 4125 (Unmovable): 25 pages; page_owner stackdepot (observer) 12; buffer_head slab 8; bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) 4; vmalloc page tables (kernel PTEs for vmap areas, permanent) 1 — comms dd:8, kworker/u32:1:4, sync:4
- region 8 block 4331 (Reclaimable): 2 pages; dentry slab 2 — comms stat:1, stress-ng-pthre:1

| category | site (first 3 frames) | pages in new blocks | blocks |
|---|---|---|---|
| ext4 inode slab | `ext4_alloc_inode <- alloc_inode <- iget_locked` | 120 | 11 |
| buffer_head slab | `alloc_slab_obj_exts <- __memcg_slab_post_alloc_hook <- alloc_buffer_head` | 116 | 18 |
| page_owner stackdepot (observer) | `register_dummy_stack <- init_page_owner <- page_ext_init` | 104 | 18 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `copy_process <- kernel_clone <- __do_sys_clone3` | 81 | 12 |
| task: SVE state | `sve_alloc <- do_sve_acc <- el0_sve_acc` | 80 | 8 |
| vmap_area slab (vmalloc bookkeeping) | `alloc_vmap_area <- __get_vm_area_node <- copy_process` | 67 | 31 |
| ext4 inode slab | `ext4_alloc_inode <- alloc_inode <- new_inode` | 64 | 7 |
| buffer_head slab | `alloc_buffer_head <- create_empty_buffers <- ext4_block_write_begin` | 56 | 21 |
| proc inodes / proc | `alloc_inode <- path_from_stashed <- ns_get_path` | 56 | 11 |
| vmalloc page tables (kernel PTEs for vmap areas, permanent) | `__pte_alloc_kernel <- vmap_small_pages_range_noflush <- __vmap_pages_range_noflush` | 53 | 17 |
| bdev page cache: jbd2 / other (__getblk_slow, bdev_getblk) | `bio_alloc_bioset <- __bh_submit <- __block_write_full_folio` | 44 | 16 |
| buffer_head slab | `alloc_buffer_head <- jbd2_journal_write_metadata_buffer <- jbd2_journal_commit_transaction` | 37 | 17 |
| dentry slab | `__d_alloc <- d_alloc_anon <- path_from_stashed` | 36 | 18 |
| dentry slab | `__d_alloc <- d_alloc_parallel <- __lookup_slow` | 33 | 7 |
| xarray / radix tree nodes | `xas_alloc <- xas_create <- xas_store` | 32 | 6 |
| xarray / radix tree nodes | `radix_tree_node_alloc.constprop.0 <- idr_get_free <- idr_alloc_u32` | 20 | 5 |
| workqueue / RCU / kthread | `__alloc_empty_sheaf <- __kfree_rcu_sheaf <- kvfree_call_rcu` | 20 | 5 |
| task: vma / maple tree slab | `__alloc_empty_sheaf <- __kfree_rcu_sheaf <- kvfree_call_rcu` | 16 | 4 |
| task: task_struct/mm/signal/files/cred slab (copy_process) | `copy_process <- kernel_clone <- __do_sys_clone` | 16 | 3 |
| other inode slab (debugfs, tracefs, shmem, sock, pipe) | `sock_alloc_inode <- alloc_inode <- sock_alloc` | 16 | 2 |
| task: vma / maple tree slab | `vm_area_dup <- dup_mmap <- copy_process` | 13 | 11 |
| dentry slab | `__d_alloc <- d_alloc_parallel <- lookup_open` | 10 | 9 |
| network (sk, skb, sockets, page_pool, netlink) | `skb_page_frag_refill <- sk_page_frag_refill <- tcp_sendmsg_locked` | 8 | 1 |
| proc inodes / proc | `proc_alloc_inode <- alloc_inode <- new_inode` | 8 | 2 |
| block I/O (bio, request, mempool) | `bio_alloc_bioset <- __bh_submit <- bh_submit` | 6 | 3 |
| exec / mmap / fault (anon kernel: argv pages, uprobes, mm structs) | `__handle_mm_fault <- handle_mm_fault <- do_page_fault` | 6 | 5 |
| dentry slab | `__d_alloc <- d_alloc <- lookup_one_qstr_excl` | 5 | 3 |
| block I/O (bio, request, mempool) | `__es_insert_extent <- ext4_es_cache_extent <- ext4_cache_extents` | 5 | 5 |
| vmap_area slab (vmalloc bookkeeping) | `__get_vm_area_node <- copy_process <- kernel_clone` | 5 | 5 |
| block I/O (bio, request, mempool) | `mempool_alloc_slab <- netfs_alloc_request <- netfs_create_write_req` | 4 | 1 |

