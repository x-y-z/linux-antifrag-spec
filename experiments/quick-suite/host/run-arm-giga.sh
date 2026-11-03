#!/bin/bash
# run-arm-giga.sh ARM REP [SCALE] — run-arm-wm.sh with guest/suite_giga.sh as the guest suite (findings/16): the GigaBlocks
#   comparison runs (arms gigaagecap / gigapilotcap on the `giga` kernel, and the steer10 arms run in the same batch so that
#   both sides get the gigablock capture and the three-pass 1 GiB probe). Same env as run-arm-wm.sh: PORT, KERNEL, KBUILDS,
#   MAXT, SUITE_ENV. The kernel stem is derived as in run-arm-wm.sh (gigaagecap -> /raid/ziy/build/linux-giga).
#   A new file so that host/run-arm-wm.sh is not edited while other runs use it.
SUITE=${SUITE:-suite_giga.sh} exec "$(cd "$(dirname "$0")" && pwd)/run-arm-wm.sh" "$@"
