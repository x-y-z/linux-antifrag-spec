#!/bin/bash
# run-arm-gigaidx.sh ARM REP [SCALE] — run-arm-wm.sh with guest/suite_gigaidx.sh as the guest suite (findings/17): the GigaBlocks
#   index runs (arms gigaidx* / gigastrict* on the `gigaidx` kernel, kernels/gigablock-index) and the giga / steer10 controls run in
#   the same batch, all with the same capture. Same env as run-arm-wm.sh: PORT, KERNEL, KBUILDS, MAXT, SUITE_ENV. Pass KERNEL=<stem>
#   for arms whose tokens run-arm-wm.sh does not strip (noseed, noidx, relgate) and for the stem gigastrict (build linux-gigaidx).
#   A new file so that host/run-arm-wm.sh and host/run-arm-giga.sh are not edited while other runs use them.
SUITE=${SUITE:-suite_gigaidx.sh} exec "$(cd "$(dirname "$0")" && pwd)/run-arm-wm.sh" "$@"
