#!/bin/bash
# smoke.sh STEM MEM CPUS PORT OUT
STEM=$1; MEM=$2; CPUS=$3; PORT=$4; OUT=$5
HERE=$HOME/workspace1/repos/MM-specs/experiments/quick-suite/host
OVL=/raid/ziy/vmrun/smoke19-$STEM-$MEM.qcow2
qemu-img create -q -f qcow2 -b $HOME/workspace1/qemu-img/debian-trixie-arm64.img -F raw $OVL
SSH="ssh -i $HERE/id_vmkey -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o ConnectTimeout=5 -p $PORT root@localhost"
timeout 600 qemu-system-aarch64 -accel kvm -cpu host -machine virt,gic-version=host -smp $CPUS -m $MEM -nographic -no-reboot \
 -kernel /raid/ziy/build/linux-$STEM/arch/arm64/boot/Image \
 -append "root=/dev/vda rw rootfstype=ext4 console=ttyAMA0,115200 earlycon=pl011,0x9000000 loglevel=7 page_owner=on transparent_hugepage=madvise" \
 -drive file=$OVL,format=qcow2,if=none,id=hd0,cache=writeback -device virtio-blk-pci,drive=hd0 \
 -netdev user,id=net0,hostfwd=tcp::$PORT-:22 -device virtio-net-pci,netdev=net0 -device virtio-rng-pci </dev/null > $OUT.console 2>&1 &
Q=$!
for i in $(seq 1 100); do $SSH true 2>/dev/null && break; sleep 3; done
$SSH 'uname -r; mount -t debugfs none /sys/kernel/debug 2>/dev/null; sysctl -w vm.steer_nonmovable=65545 vm.steer_reserve=32 vm.steer_wm_blocks=32 vm.steer_reserve_strict=1 vm.steer_r4=1 vm.steer_wm_account=1 vm.steer_refuse_kswapd=1; sysctl -a 2>/dev/null | grep steer; cat /sys/kernel/debug/steer; grep -E "Mem(Total|Free)" /proc/meminfo; dd if=/dev/zero of=/root/f bs=1M count=3000 2>&1 | tail -1; stress-ng --vm 4 --vm-bytes 60% --timeout 20 2>&1 | tail -1; echo ---- after; cat /sys/kernel/debug/steer; dmesg | grep -iE "BUG|WARN|Oops|steer" | head; poweroff' > $OUT.txt 2>&1
wait $Q; rm -f $OVL
