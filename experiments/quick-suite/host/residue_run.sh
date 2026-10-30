#!/bin/bash
# residue_run.sh NAME PORT [KERNEL] — boot one 8 GiB guest on a fresh qcow2 overlay for the churn-residue experiment
# (findings/09).  Like run-arm.sh but nothing is started in the guest: the host drives it over ssh (see
# host/residue_steps.sh).  With DISK2=<size> a second, empty virtio disk (/dev/vdb) is attached for the unmount test.
# Env: KERNEL (default /raid/ziy/build/linux/arch/arm64/boot/Image), VMDIR, OVLDIR, DISK2, MEM (8G), CPUS (8).
# Results and the console log go to experiments/quick-suite/results/residue/NAME/.  Needs the kvm group (sg kvm -c ...).
set -euo pipefail
NAME=$1; PORT=$2; KERNEL=${3:-${KERNEL:-/raid/ziy/build/linux/arch/arm64/boot/Image}}
HERE=$(cd "$(dirname "$0")" && pwd); ROOT=$(dirname "$HERE")
VMDIR=${VMDIR:-$HOME/workspace1/qemu-img}; OVLDIR=${OVLDIR:-/raid/ziy/vmrun}
RES=$ROOT/results/residue/$NAME; mkdir -p "$RES"
OVL=$OVLDIR/residue-$NAME.qcow2
qemu-img create -q -f qcow2 -b "$VMDIR/debian-trixie-arm64.img" -F raw "$OVL"
args=(-accel kvm -cpu host -machine virt,gic-version=host -smp "${CPUS:-8}" -m "${MEM:-8G}" -nographic -no-reboot
      -kernel "$KERNEL"
      -append "root=/dev/vda rw rootfstype=ext4 console=ttyAMA0,115200 earlycon=pl011,0x9000000 loglevel=7 page_owner=on transparent_hugepage=madvise"
      -drive file="$OVL",format=qcow2,if=none,id=hd0,cache=writeback -device virtio-blk-pci,drive=hd0
      -netdev user,id=net0,hostfwd=tcp::"$PORT"-:22 -device virtio-net-pci,netdev=net0
      -virtfs local,path="$ROOT",mount_tag=hostshare,security_model=none,id=hostshare -device virtio-rng-pci)
if [ -n "${DISK2:-}" ]; then
  D2=$OVLDIR/residue-$NAME-disk2.qcow2; qemu-img create -q -f qcow2 "$D2" "$DISK2"
  args+=(-drive file="$D2",format=qcow2,if=none,id=hd1,cache=writeback -device virtio-blk-pci,drive=hd1)
fi
{ echo "name=$NAME port=$PORT kernel=$KERNEL disk2=${DISK2:-none}"; sha256sum "$KERNEL"; } > "$RES/kernel.txt"
echo "[residue_run] booting $NAME on port $PORT, console -> $RES/console.log"
exec qemu-system-aarch64 "${args[@]}" > "$RES/console.log" 2>&1 < /dev/null
