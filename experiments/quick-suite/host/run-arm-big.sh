#!/bin/bash
# run-arm-big.sh ARM REP [SCALE] — run-arm-wm.sh for the large guests of findings/19 (scaling): the guest is booted directly
#   (not through qemu-img/run.sh) so that it can get -smp 16, -m 64G and a second virtio disk for the suite's work directory, and the
#   guest runs $SUITE (default guest/suite_big.sh). A new file so that host/run-arm-wm.sh and qemu-img/run.sh stay untouched while
#   other runs use them.
#   ARM = <stem><tokens>-<N>g, e.g. steer10agecaprsv32wmstrict-64g, steer4agecap-64g, gigaagecap-64g: -<N>g sets the guest RAM
#   (default 64G); vCPUs = 16 for >= 32 GiB (CPUS= overrides); the kernel is /raid/ziy/build/linux-<stem>/arch/arm64/boot/Image
#   with the tokens stripped as in run-arm-wm.sh (KERNEL=<path|stem> overrides).
#   The second disk (DISK2, default 3 x RAM, sparse qcow2 under $OVLDIR) appears as /dev/vdb; suite_big.sh formats and mounts it at
#   /var/tmp/fragwork so that the page-cache file (1/4 or 3/8 of RAM), the extfrag trace and the page_owner dump fit (the root image
#   has 16 GiB). Results in experiments/quick-suite/results/<ARM>/run<REP>/; host record in host-start.txt / host-end.txt.
# Env: PORT (ssh forward, default 2222), KERNEL, KBUILDS (default /raid/ziy/build), VMDIR, OVLDIR, MAXT (s, default 18000), CPUS, DISK2,
#      SUITE (guest script name), SUITE_ENV (extra VAR=val for the guest suite).
set -euo pipefail
SUITE=${SUITE:-suite_big.sh}
ARM=$1; REP=$2; SCALE=${3:-1}
HERE=$(cd "$(dirname "$0")" && pwd); ROOT=$(dirname "$HERE")
VMDIR=${VMDIR:-$HOME/workspace1/qemu-img}
OVLDIR=${OVLDIR:-/raid/ziy/vmrun}
PORT=${PORT:-2222}
MAXT=${MAXT:-18000}
RES=$ROOT/results/$ARM/run$REP; rm -rf "$RES"; mkdir -p "$RES"
KEY=$HERE/id_vmkey
SSH="ssh -i $KEY -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o ConnectTimeout=5 -p $PORT root@localhost"
log() { echo "[host $(date +%T) $ARM/run$REP] $*"; }

case "$ARM" in *-[0-9]g|*-[0-9][0-9]g|*-[0-9][0-9][0-9]g) MEM=${ARM##*-}; MEM=${MEM%g}G ;; *) MEM=${MEM:-64G} ;; esac
MEMG=${MEM%G}
CPUS=${CPUS:-$([ "$MEMG" -ge 32 ] && echo 16 || echo 8)}
DISK2=${DISK2:-$((MEMG * 3))G}
KSTEM=${ARM%%-*}
KSTEM=$(echo "$KSTEM" | sed -E "s/(defrag|cap|nosteal|pack|age|pilot|rsv[0-9]+|wm[0-9]*|strict|nowm)//g")
case "${KERNEL:-}" in */*|"") ;; *) KERNEL=${KBUILDS:-/raid/ziy/build}/linux-$KERNEL/arch/arm64/boot/Image ;; esac
if [ -z "${KERNEL:-}" ] && [ -n "$KSTEM" ] && [ "$KSTEM" != base ]; then
  KERNEL=${KBUILDS:-/raid/ziy/build}/linux-$KSTEM/arch/arm64/boot/Image
fi
[ -z "${KERNEL:-}" ] && KERNEL=/raid/ziy/build/linux/arch/arm64/boot/Image
[ -f "$KERNEL" ] || { log "no kernel image for arm '$ARM': $KERNEL"; exit 1; }
mkdir -p "$OVLDIR"; OVL=$OVLDIR/$ARM-run$REP.qcow2; D2=$OVLDIR/$ARM-run$REP-disk2.qcow2
qemu-img create -q -f qcow2 -b "$VMDIR/debian-trixie-arm64.img" -F raw "$OVL"
qemu-img create -q -f qcow2 "$D2" "$DISK2"
{ echo "arm=$ARM mem=$MEM cpus=$CPUS disk2=$DISK2 kernel=$KERNEL suite=$SUITE"; sha256sum "$KERNEL"; } > "$RES/kernel.txt"
args=(-accel kvm -cpu host -machine virt,gic-version=host -smp "$CPUS" -m "$MEM" -nographic -no-reboot
      -kernel "$KERNEL"
      -append "root=/dev/vda rw rootfstype=ext4 console=ttyAMA0,115200 earlycon=pl011,0x9000000 loglevel=7 page_owner=on transparent_hugepage=madvise"
      -drive file="$OVL",format=qcow2,if=none,id=hd0,cache=writeback -device virtio-blk-pci,drive=hd0
      -drive file="$D2",format=qcow2,if=none,id=hd1,cache=writeback -device virtio-blk-pci,drive=hd1
      -netdev user,id=net0,hostfwd=tcp::"$PORT"-:22 -device virtio-net-pci,netdev=net0
      -virtfs local,path="$ROOT",mount_tag=hostshare,security_model=none,id=hostshare -device virtio-rng-pci)
log "booting VM port=$PORT mem=$MEM cpus=$CPUS kernel=$KERNEL overlay=$OVL disk2=$D2 ($DISK2) share=$ROOT"
( timeout $((MAXT+900)) qemu-system-aarch64 "${args[@]}" </dev/null > "$RES/console.log" 2>&1 || true ) &
QPID=$!
cleanup() { kill $QPID 2>/dev/null || true; sleep 1; rm -f "$OVL" "$D2"; }
trap cleanup EXIT
for i in $(seq 1 120); do $SSH true 2>/dev/null && break; sleep 3; done
$SSH true || { log "ssh never came up"; exit 1; }
"$HERE/host_record.sh" "$OVL" "$RES/host-start.txt" || true
log "guest up; starting $SUITE detached (scale=$SCALE)"
$SSH "cd /root && nohup setsid env ${SUITE_ENV:-} bash /mnt/host/guest/$SUITE $ARM /mnt/host/results/$ARM/run$REP $SCALE >/dev/null 2>&1 </dev/null &"
t0=$(date +%s)
while [ ! -f "$RES/DONE" ]; do
  sleep 30
  kill -0 $QPID 2>/dev/null || { log "VM exited before suite finished"; exit 1; }
  [ $(( $(date +%s) - t0 )) -lt $MAXT ] || { log "suite timed out after ${MAXT}s"; $SSH "dmesg > /mnt/host/results/$ARM/run$REP/dmesg.txt" || true; exit 1; }
done
"$HERE/host_record.sh" "$OVL" "$RES/host-end.txt" || true
log "suite finished in $(( $(date +%s) - t0 ))s; collecting dmesg and powering off"
$SSH "dmesg > /mnt/host/results/$ARM/run$REP/dmesg.txt; poweroff" 2>/dev/null || true
for i in $(seq 1 60); do kill -0 $QPID 2>/dev/null || break; sleep 2; done
wait $QPID || true
log "done: $RES"
