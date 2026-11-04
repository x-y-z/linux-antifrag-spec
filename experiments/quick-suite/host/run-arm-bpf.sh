#!/bin/bash
# run-arm-bpf.sh ARM REP [SCALE] — run-arm-wm.sh for the eBPF hook runs (findings/21): the guest runs $SUITE (default
#   guest/suite_bpf.sh) and the tokens fixed / alt are stripped too when the kernel build is derived from the arm name
#   (steerbpfagecaprsv32wmstrictfixed -> /raid/ziy/build/linux-steerbpf). A new file so that host/run-arm-wm.sh is not edited while other runs use it.
# poll for its DONE marker, collect results.
#   ARM = [<kernel>][defrag][-<N>g]:  base | defrag | tfc-3g | tfcdefrag-3g ...
#     <kernel> (anything before "defrag"/"-", other than "base") selects $KBUILDS/linux-<kernel>/arch/arm64/boot/Image;
#     "defrag" makes the guest set vm.defrag_mode=1; -<N>g sets the guest RAM (default 8G).
#   results in experiments/quick-suite/results/<ARM>/run<REP>/
# Env: PORT (ssh forward, default 2222), KERNEL (overrides the arm's kernel), KBUILDS (default /raid/ziy/build),
#      VMDIR, OVLDIR, MAXT (s), SUITE_ENV (extra VAR=val for the guest suite, e.g. LEAK=1)
set -euo pipefail
SUITE=${SUITE:-suite_bpf.sh}
ARM=$1; REP=$2; SCALE=${3:-1}
HERE=$(cd "$(dirname "$0")" && pwd); ROOT=$(dirname "$HERE")
VMDIR=${VMDIR:-$HOME/workspace1/qemu-img}
OVLDIR=${OVLDIR:-/raid/ziy/vmrun}
PORT=${PORT:-2222}
MAXT=${MAXT:-10800}
RES=$ROOT/results/$ARM/run$REP; rm -rf "$RES"; mkdir -p "$RES"
KEY=$HERE/id_vmkey
SSH="ssh -i $KEY -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o ConnectTimeout=5 -p $PORT root@localhost"
log() { echo "[host $(date +%T) $ARM/run$REP] $*"; }

mkdir -p "$OVLDIR"; OVL=$OVLDIR/$ARM-run$REP.qcow2
qemu-img create -q -f qcow2 -b "$VMDIR/debian-trixie-arm64.img" -F raw "$OVL"
cd "$VMDIR"
case "$ARM" in *-[0-9]g|*-[0-9][0-9]g) MEM=${ARM##*-}; MEM=${MEM%g}G ;; *) MEM=${MEM:-8G} ;; esac   # arm suffix -4g => 4 GiB guest
KSTEM=${ARM%%-*}   # arm prefix tfc/steer => kernel build linux-tfc/linux-steer: strip the suffix tokens in any order
KSTEM=$(echo "$KSTEM" | sed -E "s/(defrag|cap|nosteal|pack|age|pilot|rsv[0-9]+|wm[0-9]*|strict|fixed|alt)//g")
case "${KERNEL:-}" in */*|"") ;; *) KERNEL=${KBUILDS:-/raid/ziy/build}/linux-$KERNEL/arch/arm64/boot/Image ;; esac   # KERNEL=steer10 (a stem) means that build (2026-11-03)
if [ -z "${KERNEL:-}" ] && [ -n "$KSTEM" ] && [ "$KSTEM" != base ]; then
  KERNEL=${KBUILDS:-/raid/ziy/build}/linux-$KSTEM/arch/arm64/boot/Image
fi
[ -z "${KERNEL:-}" ] || [ -f "$KERNEL" ] || { log "no kernel image for arm '$ARM': $KERNEL"; exit 1; }
{ echo "arm=$ARM mem=$MEM kernel=${KERNEL:-default(kdev.env)}"; [ -n "${KERNEL:-}" ] && sha256sum "$KERNEL"; } > "$RES/kernel.txt"
log "booting VM port=$PORT mem=$MEM kernel=${KERNEL:-default} overlay=$OVL share=$ROOT"
( MEM=$MEM IMG=$OVL SHARE=$ROOT SSH_PORT=$PORT timeout $((MAXT+600)) ./run.sh "${KERNEL:-}" page_owner=on transparent_hugepage=madvise </dev/null > "$RES/console.log" 2>&1 || true ) &
QPID=$!
cleanup() { kill $QPID 2>/dev/null || true; rm -f "$OVL"; }
trap cleanup EXIT
for i in $(seq 1 60); do $SSH true 2>/dev/null && break; sleep 3; done
$SSH true || { log "ssh never came up"; exit 1; }
"$HERE/host_record.sh" "$OVL" "$RES/host-start.txt" || true   # host side of the run (review D10, 2026-11-03)
log "guest up; starting suite detached (scale=$SCALE)"
$SSH "cd /root && nohup setsid env ${SUITE_ENV:-} bash /mnt/host/guest/${SUITE:-suite_bpf.sh} $ARM /mnt/host/results/$ARM/run$REP $SCALE >/dev/null 2>&1 </dev/null &"
t0=$SECONDS
while [ ! -f "$RES/DONE" ]; do
  sleep 30
  kill -0 $QPID 2>/dev/null || { log "VM exited before suite finished"; exit 1; }
  [ $((SECONDS-t0)) -lt $MAXT ] || { log "suite timed out after ${MAXT}s"; $SSH "dmesg > /mnt/host/results/$ARM/run$REP/dmesg.txt" || true; exit 1; }
done
"$HERE/host_record.sh" "$OVL" "$RES/host-end.txt" || true
log "suite finished in $((SECONDS-t0))s; collecting dmesg and powering off"
$SSH "dmesg > /mnt/host/results/$ARM/run$REP/dmesg.txt; poweroff" 2>/dev/null || true
wait $QPID || true
log "done: $RES"
