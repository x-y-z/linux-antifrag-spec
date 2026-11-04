#!/bin/bash
# geom_big.sh ARM OUTDIR [SCALE] — geometry record for the large guests of findings/19: zone spans and 1 GiB regions per zone, which
#   regions boot taints (label, kpageflags content and page_owner views), the steer / gigablock debugfs reports with the number of
#   regions they list, and how long the suite's per-region census scripts take on this guest (to size the sampler). Applies the arm's
#   sysctl tokens as suite_wm.sh does so that the steer report shows the production form. Writes OUTDIR/geometry.txt and the usual
#   snapshot files for tag p0-boot, then DONE. Runs under host/run-arm-big.sh with SUITE=geom_big.sh.
set -u
ARM=$1; OUT=$2; SCALE=${3:-1}
G=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$OUT"; exec >> "$OUT/suite.log" 2>&1
say() { echo "=== [$(date +%T) up=$(cut -d. -f1 /proc/uptime)s] $*"; }
say "geometry start arm=$ARM kernel=$(uname -r)"
SB=1; case "$ARM" in *nosteal*) SB=$((SB|2)) ;; esac; case "$ARM" in *pack*) SB=$((SB|4)) ;; esac
RSV=0; case "$ARM" in *rsv[0-9]*) RSV=$(echo "$ARM" | sed -E 's/.*rsv([0-9]+).*/\1/'); SB=$((SB|8)) ;; esac
STRICT=0; case "$ARM" in *strict*) STRICT=1; SB=$((SB|65536)) ;; esac
WM=0; case "$ARM" in *nowm*) ;; *wm*) WM=$(echo "$ARM" | sed -E 's/.*wm([0-9]*).*/\1/'); [ -z "$WM" ] && WM=32 ;; esac
if [ $SB -ne 1 ]; then sysctl -w vm.steer_nonmovable=$SB; fi
if [ $RSV -gt 0 ]; then sysctl -w vm.steer_reserve=$RSV || true; fi
if [ $STRICT = 1 ]; then sysctl -w vm.steer_reserve_strict=1 || true; fi
if [ $WM -gt 0 ]; then sysctl -w vm.steer_wm_blocks=$WM || true; fi
{
  echo "### geometry arm=$ARM kernel=$(uname -r) nproc=$(nproc) up=$(cut -d' ' -f1 /proc/uptime)"
  echo "## cmdline"; cat /proc/cmdline
  echo "## meminfo"; grep -E 'MemTotal|MemFree|MemAvailable' /proc/meminfo
  echo "## zones (zoneinfo: start_pfn spanned present managed; 1 GiB regions = pfn >> 18)"
  python3 -I - <<'PY'
import re
zones=[]; cur=None
for line in open('/proc/zoneinfo'):
    m=re.match(r'Node\s+(\d+), zone\s+(\w+)',line)
    if m: cur={'node':int(m.group(1)),'zone':m.group(2)}; zones.append(cur); continue
    m=re.match(r'\s+(spanned|present|managed)\s+(\d+)',line)
    if m and cur: cur[m.group(1)]=int(m.group(2)); continue
    m=re.match(r'\s+start_pfn:\s+(\d+)',line)
    if m and cur: cur['start_pfn']=int(m.group(1))
for z in zones:
    if not z.get('spanned'): print('zone %-8s empty'%z['zone']); continue
    s=z['start_pfn']; e=s+z['spanned']; r0=s>>18; r1=(e-1)>>18
    print('zone %-8s node %d pfn 0x%x-0x%x spanned %d present %d managed %d regions %d..%d (%d regions, %.1f GiB managed)'%(
        z['zone'],z['node'],s,e,z['spanned'],z['present'],z['managed'],r0,r1,r1-r0+1,z['managed']/262144))
PY
  echo "## iomem System RAM"; grep 'System RAM' /proc/iomem
  echo "## buddyinfo"; cat /proc/buddyinfo
  echo "## pagetypeinfo blocks"; grep -A3 'Number of blocks type' /proc/pagetypeinfo
  echo "## steer"; cat /sys/kernel/debug/steer 2>/dev/null || echo "n/a"
  echo "## gigablocks"; cat /sys/kernel/debug/extfrag/gigablocks 2>/dev/null || echo "n/a"
  echo "## giga vmstat"; grep -E '^(gigablock_|contig_frozen_range_)' /proc/vmstat || echo "n/a"
  echo "## giga zoneinfo"; awk '/^Node/ {z=$0} /free_nonmovable/ {print z, $0}' /proc/zoneinfo
  echo "## sysctl"; sysctl vm.steer_nonmovable vm.steer_reserve vm.steer_reserve_strict vm.steer_wm_blocks vm.steer_r4 vm.min_free_kbytes 2>/dev/null
  echo "## tools"; df -h / | tail -1; ls -l /dev/vdb 2>/dev/null; which mkfs.ext4 mke2fs fsfreeze stress-ng fio iperf3 gcc 2>/dev/null; python3 -c 'import numpy; print("numpy", numpy.__version__)' 2>&1 | tail -1
  echo "## page_owner size"; t0=$(date +%s.%N); n=$(cat /sys/kernel/debug/page_owner | wc -c); echo "bytes $n seconds $(python3 -I -c "print(round($(date +%s.%N)-$t0,1))")"
  echo "## census timing (seconds)"
  for s in region_taint.py region_movable.py; do t0=$(date +%s.%N); python3 -I "$G/$s" --json > "$OUT/geom.$s.json"; echo "$s $(python3 -I -c "print(round($(date +%s.%N)-$t0,1))")"; done
  t0=$(date +%s.%N); python3 -I "$G/blockscan.py" > /dev/null; echo "blockscan.py $(python3 -I -c "print(round($(date +%s.%N)-$t0,1))")"
  t0=$(date +%s.%N); python3 -I "$G/pageowner_agg.py" > /dev/null 2>&1; echo "pageowner_agg.py $(python3 -I -c "print(round($(date +%s.%N)-$t0,1))")"
  echo "## region_taint"; python3 -I "$G/region_taint.py"
  echo "## region_movable"; python3 -I "$G/region_movable.py"
} > "$OUT/geometry.txt" 2>&1
say "snapshot p0-boot"
"$G/snap.sh" "$OUT" p0-boot
{ echo "### tag=p0-boot"; echo "## giga gigablocks"; cat /sys/kernel/debug/extfrag/gigablocks 2>/dev/null; } > "$OUT/snap/p0-boot.giga.txt"
[ -e /sys/kernel/debug/extfrag/gigablock_contig ] && cat /sys/kernel/debug/extfrag/gigablock_contig | gzip -c > "$OUT/snap/p0-boot.gigablock_contig.txt.gz"
say "1 GiB probe at boot"
"$G/probe_1g.sh" "$OUT" p0-boot
dmesg > "$OUT/dmesg.txt"
say "geometry done"
touch "$OUT/DONE"
