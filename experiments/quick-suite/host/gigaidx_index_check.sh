#!/bin/bash
# gigaidx_index_check.sh (2026-11-04, findings/17 §6): boot the gigaidx kernel alone for ~5 min and compare the exact index with
# /proc/pagetypeinfo read back to back (guest/gigaidx_index_check.sh), quiet, under load and quiet again. One guest; counts
# against the host rule. Run as: sg kvm -c './host/gigaidx_index_check.sh'. Writes results/gigaidx-index-check/.
set -u
HERE=$(cd "$(dirname "$0")" && pwd); ROOT=$(dirname "$HERE")
VMDIR=${VMDIR:-$HOME/workspace1/qemu-img}; OVLDIR=${OVLDIR:-/raid/ziy/vmrun}; PORT=${PORT:-2399}
KERNEL=${KERNEL:-/raid/ziy/build/linux-gigaidx/arch/arm64/boot/Image}
RES=$ROOT/results/gigaidx-index-check; mkdir -p "$RES"
KEY=$HERE/id_vmkey
SSH="ssh -i $KEY -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o ConnectTimeout=5 -p $PORT root@localhost"
OVL=$OVLDIR/gigaidx-index-check.qcow2
qemu-img create -q -f qcow2 -b "$VMDIR/debian-trixie-arm64.img" -F raw "$OVL"
cd "$VMDIR"
echo "[$(date -u +%T)] booting port=$PORT kernel=$KERNEL"
( MEM=8G IMG=$OVL SHARE=$ROOT SSH_PORT=$PORT timeout 1500 ./run.sh "$KERNEL" page_owner=on transparent_hugepage=madvise </dev/null > "$RES/console.log" 2>&1 || true ) &
QPID=$!
cleanup() { kill $QPID 2>/dev/null || true; sleep 2; rm -f "$OVL"; echo "[$(date -u +%T)] guest stopped, overlay removed"; }
trap cleanup EXIT
for i in $(seq 1 60); do $SSH true 2>/dev/null && break; sleep 3; done
$SSH true || { echo "ssh never came up"; exit 1; }
echo "[$(date -u +%T)] guest up; running the pairs"
$SSH 'bash -s' < "$ROOT/guest/gigaidx_index_check.sh" > "$RES/pairs.txt" 2> "$RES/guest.err"
echo "[$(date -u +%T)] pairs done ($(grep -c '^== pair' "$RES/pairs.txt") pairs)"
$SSH 'poweroff' 2>/dev/null || true; sleep 5
python3 -I "$HERE/gigaidx_index_pairs.py" "$RES/pairs.txt" > "$RES/summary.md"
cat "$RES/summary.md"
