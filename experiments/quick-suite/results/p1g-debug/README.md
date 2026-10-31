# Ad hoc guest runs behind findings/13 (2026-10-31)

Debug guest (8 GiB, 8 vCPU, overlay `/raid/ziy/vmrun/probe-debug.qcow2`), `guest/probe_1g.sh` output per tag:

| tags | kernel | what |
|---|---|---|
| `boot`, `boot2`, `boot3`, `p4a`–`p4d`, `e0`–`e2` | steer9 (`steer-r5` patches 5–9, `7.3.0-kdev-00009-gcdc3074c4f3c`) | idle guest; after a 60 s mini phase 4 (memcg fio randread + anon); 10 s later; after `lru_add_drain_all` via fadvise; after `compact_memory`; after a 40 s fio pinned to CPUs 4–7. `boot*` and `p4*` are the one-pass version of the probe (file names without `.asis`), `e*` the two-pass version |
| `f0`–`f4`, `g1` | probe-debug (`steer-r5` + `lru_add_drain_all()` in `alloc_contig_frozen_pages()`, `7.3.0-kdev-00010-g59354f28fbf8`) | idle; after a mini phase 4; after `compact_memory`; after `fsfreeze -f / ; fsfreeze -u /`; 10 s later; `g1` = the three-pass probe (as is / drain / flush) after a mini phase 4 |
