#!/bin/bash
# run-arm-peak.sh ARM REP — host/run-arm-wm.sh for the peak study (findings/22): the guest boots from the peak22 image (a qcow2
#   overlay of the Debian image with nginx, wrk, memcached, libmemcached-tools, redis and /root/linux-v7.3.tar.gz installed, see
#   findings/22 §2 and PEAKBASE) and runs guest/suite_peak.sh.  The workload token peak(web|kv|build|mix) and the steer tokens
#   rsv<N>/wm<N>/strict are stripped when the kernel build is derived from the arm name (steer10peakkvrsv32wmstrict -> linux-steer10).
#   ARM = [<kernel>]peak<wl>[rsv<N>][wm[<N>]][strict][-<N>g]; results in experiments/quick-suite/results/<ARM>/run<REP>/
# Env: PORT (default 2222), KERNEL (Image path or build stem), KBUILDS (/raid/ziy/build), PEAKBASE (/raid/ziy/vmrun/peak22-base.qcow2),
#      OVLDIR (/raid/ziy/vmrun), MAXT (default PEAK_T + 1800), SUITE_ENV (e.g. "PEAK_T=4200 CENSUS=120"), CPUS (8)
set -euo pipefail
SUITE=${SUITE:-suite_peak.sh}
ARM=$1; REP=$2
HERE=$(cd "$(dirname "$0")" && pwd); ROOT=$(dirname "$HERE")
VMDIR=${VMDIR:-$HOME/workspace1/qemu-img}
OVLDIR=${OVLDIR:-/raid/ziy/vmrun}
PEAKBASE=${PEAKBASE:-$OVLDIR/peak22-base.qcow2}
PORT=${PORT:-2222}
PT=$(echo "${SUITE_ENV:-}" | grep -oE 'PEAK_T=[0-9]+' | cut -d= -f2); PT=${PT:-4200}
MAXT=${MAXT:-$((PT+1800))}
RES=$ROOT/results/$ARM/run$REP; rm -rf "$RES"; mkdir -p "$RES"
KEY=$HERE/id_vmkey
SSH="ssh -i $KEY -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o ConnectTimeout=5 -p $PORT root@localhost"
log() { echo "[host $(date +%T) $ARM/run$REP] $*"; }
[ -f "$PEAKBASE" ] || { log "no peak22 base image: $PEAKBASE"; exit 1; }
mkdir -p "$OVLDIR"; OVL=$OVLDIR/$ARM-run$REP.qcow2
qemu-img create -q -f qcow2 -b "$PEAKBASE" -F qcow2 "$OVL"
cd "$VMDIR"
case "$ARM" in *-[0-9]g|*-[0-9][0-9]g) MEM=${ARM##*-}; MEM=${MEM%g}G ;; *) MEM=${MEM:-8G} ;; esac
KSTEM=${ARM%%-*}
KSTEM=$(echo "$KSTEM" | sed -E "s/(peak(web|kv|build|mix)|defrag|cap|nosteal|pack|age|pilot|rsv[0-9]+|wm[0-9]*|strict|nowm)//g")
case "${KERNEL:-}" in */*|"") ;; *) KERNEL=${KBUILDS:-/raid/ziy/build}/linux-$KERNEL/arch/arm64/boot/Image ;; esac
if [ -z "${KERNEL:-}" ]; then
  if [ -n "$KSTEM" ] && [ "$KSTEM" != base ]; then KERNEL=${KBUILDS:-/raid/ziy/build}/linux-$KSTEM/arch/arm64/boot/Image
  else KERNEL=${KBUILDS:-/raid/ziy/build}/linux/arch/arm64/boot/Image; fi
fi
[ -f "$KERNEL" ] || { log "no kernel image for arm '$ARM': $KERNEL"; exit 1; }
{ echo "arm=$ARM mem=$MEM kernel=$KERNEL base=$PEAKBASE"; sha256sum "$KERNEL"; } > "$RES/kernel.txt"
log "booting VM port=$PORT mem=$MEM cpus=${CPUS:-8} kernel=$KERNEL overlay=$OVL"
( MEM=$MEM CPUS=${CPUS:-8} IMG=$OVL SHARE=$ROOT SSH_PORT=$PORT timeout $((MAXT+600)) ./run.sh "$KERNEL" page_owner=on transparent_hugepage=madvise </dev/null > "$RES/console.log" 2>&1 || true ) &
QPID=$!
cleanup() { kill $QPID 2>/dev/null || true; rm -f "$OVL"; }
trap cleanup EXIT
for i in $(seq 1 60); do $SSH true 2>/dev/null && break; sleep 3; done
$SSH true || { log "ssh never came up"; exit 1; }
"$HERE/host_record.sh" "$OVL" "$RES/host-start.txt" || true
log "guest up; starting $SUITE detached (${SUITE_ENV:-})"
$SSH "cd /root && nohup setsid env ${SUITE_ENV:-} bash /mnt/host/guest/$SUITE $ARM /mnt/host/results/$ARM/run$REP >/dev/null 2>&1 </dev/null &"
t0=$SECONDS
while [ ! -f "$RES/DONE" ]; do
  sleep 30
  kill -0 $QPID 2>/dev/null || { log "VM exited before suite finished"; exit 1; }
  [ $((SECONDS-t0)) -lt $MAXT ] || { log "suite timed out after ${MAXT}s"; $SSH "dmesg > /mnt/host/results/$ARM/run$REP/dmesg.txt" || true; exit 1; }
done
"$HERE/host_record.sh" "$OVL" "$RES/host-end.txt" || true
log "suite finished in $((SECONDS-t0))s; powering off"
$SSH "poweroff" 2>/dev/null || true
wait $QPID || true
log "done: $RES"
