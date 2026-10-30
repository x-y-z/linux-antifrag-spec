#!/bin/bash
# residue_steps.sh NAME PORT MODE — the removal steps of the churn-residue experiment (findings/09), run from the host
# over ssh after guest/residue_probe.sh churn has finished in guest NAME (port PORT).  Each step acts, waits 3 s and takes
# a snapshot (residue_probe.sh snap) into results/residue/NAME/snap/.  MODE = root (churn was on the root fs: drop_caches
# 1 / 2 / 3, a 6-min idle wait, kill the churn's leftover processes, global memory pressure, compaction) or
# disk2 (churn was on /mnt/churn = /dev/vdb: drop_caches 3, umount, drop again, remount, compaction), or root2 (after root:
# SLUB sysfs shrink, jbd2 checkpoint via fsfreeze, compaction).
set -u
NAME=$1; PORT=$2; MODE=$3
HERE=$(cd "$(dirname "$0")" && pwd); ROOT=$(dirname "$HERE"); RES=$ROOT/results/residue/$NAME
SSH="ssh -i $HERE/id_vmkey -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o ConnectTimeout=5 -p $PORT root@localhost"
G=/mnt/host/guest/residue_probe.sh; O=/mnt/host/results/residue/$NAME
log() { echo "[steps $(date +%T) $NAME] $*" | tee -a "$RES/steps.log"; }
step() { tag=$1; shift; log "step $tag: $*"; $SSH "$*; sleep 3; bash $G snap $O $tag" 2>&1 | tee -a "$RES/steps.log"; }
log "mode=$MODE"
[ "$MODE" = root2 ] || step s1-churned "true"
case $MODE in
root)
  step s2-drop1   "sync; echo 1 > /proc/sys/vm/drop_caches"
  step s3-drop2   "echo 2 > /proc/sys/vm/drop_caches"
  step s4-drop3   "sync; echo 3 > /proc/sys/vm/drop_caches"                                   # = the suite's pA-aged state
  step s5-idle6m  "sleep 360; sync; echo 3 > /proc/sys/vm/drop_caches"                        # idle kworkers die after 300 s
  $SSH "bash $G newprocs $O s0-boot" > "$RES/newprocs.txt"; log "new user processes since boot: $(wc -l < "$RES/newprocs.txt") (newprocs.txt)"
  step s6-killnew "for p in \$(bash $G newprocs $O s0-boot | awk '{print \$1}'); do kill -9 \$p 2>/dev/null; done; sleep 2; sync; echo 3 > /proc/sys/vm/drop_caches"
  step s7-pressure "a=\$(awk '/MemAvailable/{print int(\$2/1024)-200}' /proc/meminfo); stress-ng --vm 1 --vm-bytes \${a}M --vm-keep -t 40 -q; sleep 2; sync; echo 3 > /proc/sys/vm/drop_caches"
  step s8-compact "echo 1 > /proc/sys/vm/compact_memory"
  ;;
root2)   # follow-up steps on the same guest after mode root: SLUB sysfs shrink (flushes per-cpu partial slabs and sheaves,
         # frees empty slabs), a journal flush via fsfreeze (checkpoints jbd2's pinned metadata buffers), then drop + compact
  step s9-slabshrink "for f in /sys/kernel/slab/*/shrink; do echo 1 > \$f 2>/dev/null; done; sync; echo 3 > /proc/sys/vm/drop_caches"
  step s10-fsfreeze  "fsfreeze -f / && fsfreeze -u /; sync; echo 3 > /proc/sys/vm/drop_caches"
  step s11-compact   "echo 1 > /proc/sys/vm/compact_memory"
  ;;
disk2)
  step s2-drop3   "sync; echo 3 > /proc/sys/vm/drop_caches"                                   # = pA-aged
  step s3-umount  "umount /mnt/churn"
  step s4-drop3b  "sync; echo 3 > /proc/sys/vm/drop_caches"
  step s5-remount "mount /dev/vdb /mnt/churn; sleep 2; sync; echo 3 > /proc/sys/vm/drop_caches"
  step s6-compact "echo 1 > /proc/sys/vm/compact_memory"
  ;;
esac
log "done"
