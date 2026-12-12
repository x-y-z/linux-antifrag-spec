#!/bin/bash
# suite_dry36.sh ARM OUT [SCALE] — the calling convention of host/run-arm-wm.sh for guest/dry_bench36.sh (findings/36 §5):
# no suite phases, only the dry-zone bench; ROUNDS (default 6) and IPERF_T pass through SUITE_ENV. Writes OUT/DONE.
ARM=$1; OUT=$2; G=$(cd "$(dirname "$0")" && pwd); mkdir -p "$OUT"
{ uname -a; cat /proc/cmdline; free -m; echo "arm=$ARM script $(basename "$0")"; } > "$OUT/env.txt"
exec bash "$G/dry_bench36.sh" "$OUT" "${ROUNDS:-6}" > "$OUT/suite.log" 2>&1
