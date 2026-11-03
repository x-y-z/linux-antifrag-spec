#!/bin/bash
# host_record.sh OVL OUTFILE — what the host looked like for the guest booted on overlay OVL (review item D10, 2026-11-03):
#   the QEMU process's RSS and AnonHugePages (is guest RAM THP-backed?), host THP settings, load, memory, and the other guests.
OVL=$1; OUT=$2
{
  echo "date $(date -u +%FT%TZ) host $(hostname) nproc $(nproc)"
  echo "loadavg $(cat /proc/loadavg)"
  free -m | sed 's/^/free: /'
  for f in enabled defrag khugepaged/defrag; do echo "thp/$f: $(cat /sys/kernel/mm/transparent_hugepage/$f 2>/dev/null)"; done
  QP=$(pgrep -f "qemu-system-aarch64.*$OVL" | head -1)
  if [ -n "$QP" ]; then
    echo "qemu_pid $QP"
    grep -E "^(Rss|AnonHugePages|Pss|Shared_Hugetlb|Private_Hugetlb):" /proc/$QP/smaps_rollup 2>/dev/null | sed 's/^/qemu smaps_rollup: /'
    grep -E "^(VmRSS|VmHWM|Threads):" /proc/$QP/status | sed 's/^/qemu status: /'
  else
    echo "qemu_pid not found for $OVL"
  fi
  echo "guests running ($(pgrep -c -f 'qemu-system-aarch64')):"
  pgrep -af 'qemu-system-aarch64' | sed -E 's/ -append.*//; s/.*-kernel ([^ ]+).*-drive file=([^,]+).*/  kernel=\1 disk=\2/'
} > "$OUT" 2>&1
