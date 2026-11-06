#!/bin/bash
# suite_peak.sh ARM OUTDIR [SCALE] — the peak study of findings/22: one datacenter-like workload for PEAK_T seconds (default 4200)
# on a guest booted from the peak22 image (nginx, wrk, memcached, memcaslap, redis installed; /root/linux-v7.3.tar.gz), with
#   * guest/peak_sampler.py every SAMPLE s (default 10): /proc/meminfo, /proc/vmstat, sockstat, dentry/inode counts, pageblock labels, steer
#   * a page_owner census every CENSUS s (default 120; 300 on guests of 16 GiB or more): guest/peak_census.py -> census.jsonl, the raw dump
#     kept gzipped at boot, at the running maximum of live non-movable pages (peak.dump.gz) and at the end; /proc/slabinfo and the
#     kpageflags region census (region_movable.py) next to every census
#   * TAIL_T s (default 300) of idle after the load, a census, then drop_caches and a last census
# Tokens in ARM: peakweb | peakkv | peakbuild | peakmix select the workload (see the functions below), -<N>g is the guest RAM (host side),
# and the steer tokens of suite_wm.sh (rsv<N>, strict, wm[<N>]) apply unchanged.  A new file: guest/suite_wm.sh is never edited while
# another VM executes it.
#   web   DjangoBench / Mediawiki stand-in: nginx (8 workers) serving 50 k small files, an 8-process Python application tier of
#         320 MB anon each with a look-through memcached (1 GiB) cache, wrk loaders with keep-alive and with per-request connections,
#         5-min access-log rotation, a 15-min "deploy" (application tier restart)
#   kv    TaoBench stand-in: memcached -t 8 with 50 % of RAM of items, memcaslap 8 threads x 48 connections 9:1 get:set and a second
#         1024-connection client at a low rate (TLS off: memcaslap has none)
#   build build/CI: untar the v7.3 source, make -j8 defconfig + Image + modules time-boxed to 25 min, rm, repeat; a second source copy
#         extracted / stat'ed / read / deleted in a loop; a gcc hello-world loop
#   mix   the suite's phase-A production mix (anon rounds 25-50 % of RAM, fork/pthread, compile loop, 20 k-file tree churn,
#         1/4-of-RAM page-cache file with drop_caches every 4th pass), verbatim from guest/suite_wm.sh
set -u
ARM=$1; OUT=$2; SCALE=${3:-1}
G=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$OUT/census" "$OUT/slab" "$OUT/wl"; exec >> "$OUT/suite.log" 2>&1
say() { echo "=== [$(date +%T) up=$(cut -d. -f1 /proc/uptime)s] $*"; }
WORK=/var/tmp/peakwork; rm -rf $WORK; mkdir -p $WORK
PEAK_T=${PEAK_T:-4200}; TAIL_T=${TAIL_T:-300}; SAMPLE=${SAMPLE:-10}
MEMM=$(( $(awk '/MemTotal/{print $2}' /proc/meminfo) / 1024 ))
CENSUS=${CENSUS:-$([ $MEMM -ge 15000 ] && echo 300 || echo 120)}
WL=""; case "$ARM" in *peakweb*) WL=web ;; *peakkv*) WL=kv ;; *peakbuild*) WL=build ;; *peakmix*) WL=mix ;; esac
[ -n "$WL" ] || { say "no workload token in arm $ARM"; touch "$OUT/DONE"; exit 1; }

say "suite_peak start arm=$ARM wl=$WL kernel=$(uname -r) mem=${MEMM}M PEAK_T=$PEAK_T TAIL_T=$TAIL_T SAMPLE=$SAMPLE CENSUS=$CENSUS"
{ uname -a; cat /proc/cmdline; sysctl vm.defrag_mode vm.min_free_kbytes 2>/dev/null; cat /sys/kernel/mm/transparent_hugepage/enabled
  nproc; free -m; dpkg-query -W -f='${Package} ${Version}\n' nginx-light wrk memcached libmemcached-tools redis-server stress-ng gcc 2>/dev/null; } > "$OUT/env.txt"
sysctl -w vm.defrag_mode=0 >/dev/null
SB=1; RSV=0; STRICT=0; WM=0
case "$ARM" in *rsv[0-9]*) RSV=$(echo "$ARM" | sed -E 's/.*rsv([0-9]+).*/\1/'); SB=$((SB|8)) ;; esac
case "$ARM" in *strict*) STRICT=1; SB=$((SB|65536)) ;; esac
case "$ARM" in *nowm*) ;; *wm*) WM=$(echo "$ARM" | sed -E 's/.*wm([0-9]*).*/\1/'); [ -z "$WM" ] && WM=32 ;; esac
if [ $SB -ne 1 ]; then sysctl -w vm.steer_nonmovable=$SB; fi
[ $RSV -gt 0 ] && { sysctl -w vm.steer_reserve=$RSV || echo "WARN: no vm.steer_reserve"; }
[ $STRICT = 1 ] && { sysctl -w vm.steer_reserve_strict=1 || echo "WARN: no vm.steer_reserve_strict"; }
[ $WM -gt 0 ] && { sysctl -w vm.steer_wm_blocks=$WM || echo "WARN: no vm.steer_wm_blocks"; }
sysctl vm.steer_nonmovable vm.steer_reserve vm.steer_reserve_strict vm.steer_wm_blocks vm.steer_r4 >> "$OUT/env.txt" 2>/dev/null
echo "wl=$WL reserve=$RSV strict=$STRICT wm=$WM PEAK_T=$PEAK_T TAIL_T=$TAIL_T SAMPLE=$SAMPLE CENSUS=$CENSUS" >> "$OUT/env.txt"
echo "script $(basename "$0") sha256 $(sha256sum "$0" | cut -c1-16) census $(sha256sum "$G/peak_census.py" | cut -c1-16)" >> "$OUT/env.txt"
ulimit -n 1048576; sysctl -w net.ipv4.ip_local_port_range="10000 65000" net.core.somaxconn=4096 net.ipv4.tcp_tw_reuse=1 >/dev/null
cp /proc/vmstat "$OUT/vmstat-start.txt"

# ---- instruments -------------------------------------------------------------------------------------------------------------------
napu() { local e=$((SECONDS+$1)); while [ $SECONDS -lt $e ]; do [ $SECONDS -lt $LEND ] || return 1; sleep 5; done; [ $SECONDS -lt $LEND ]; }
PEAKMAX=0; CN=0
census() {  # census TAG [keep]: one page_owner census; the raw dump is kept at boot/end and whenever nm_pages is a new maximum
  local tag=$1 keep=${2:-}; local n=$(printf %03d $CN); CN=$((CN+1))
  python3 -I "$G/peak_census.py" --dump $WORK/census.dump.gz > $WORK/census.json 2>"$OUT/census/$n.err" || { echo "census $tag failed"; return; }
  python3 -I -c 'import json,sys; json.load(open(sys.argv[1]))' $WORK/census.json 2>>"$OUT/census/$n.err" || { cp $WORK/census.json "$OUT/census/$n.bad.json"; echo "census $tag: bad json (kept $n.bad.json)"; return; }
  python3 -I - "$tag" "$n" "$WORK/census.json" >> "$OUT/census.jsonl" <<'PY'
import sys, json; tag, n, path = sys.argv[1:4]; d = json.load(open(path)); d['tag'] = tag; d['n'] = int(n); print(json.dumps(d, separators=(',', ':')))
PY
  local nm=$(python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1]))["nm_pages"])' $WORK/census.json)
  cp /proc/slabinfo "$OUT/slab/$n.slabinfo" 2>/dev/null
  python3 -I "$G/region_movable.py" --json > "$OUT/census/$n.movable.json" 2>/dev/null
  { echo "### tag=$tag n=$n up=$(cut -d' ' -f1 /proc/uptime) nm_pages=$nm"; grep -E 'MemFree|^Cached|AnonPages|^Slab|SReclaimable|SUnreclaim|KernelStack|PageTables|VmallocUsed|Percpu' /proc/meminfo
    cat /sys/kernel/debug/steer 2>/dev/null; } > "$OUT/census/$n.txt"
  if [ "$nm" -gt "$PEAKMAX" ]; then PEAKMAX=$nm; cp $WORK/census.dump.gz "$OUT/peak.dump.gz"; echo "$tag $n $nm" > "$OUT/peak.dump.tag"; fi
  [ -n "$keep" ] && cp $WORK/census.dump.gz "$OUT/$keep.dump.gz"
  echo "[census $tag n=$n] nm_pages=$nm peak=$PEAKMAX $(python3 -I -c 'import json,sys; d=json.load(open(sys.argv[1])); print("regions=%d blocks=%d read=%ss top=%s"%(d["nm_regions"],d["nm_blocks"],d["read_s"],",".join("%s:%d"%(c,v["pages"]) for c,v in list(d["by_class"].items())[:5])))' $WORK/census.json)"
}
echo 1000 > /sys/kernel/debug/page_owner_stacks/count_threshold 2>/dev/null
python3 -I "$G/peak_sampler.py" $SAMPLE >> "$OUT/samples.jsonl" 2>"$OUT/sampler.err" &
SAMPLERPID=$!
DRV=""
sleep 2
say "boot census"; census boot boot

# ---- workloads --------------------------------------------------------------------------------------------------------------------
LEND=0
wl_web() {
  local www=$WORK/www; mkdir -p $www/logs
  say "web: creating 50k small files"
  python3 -I - $www <<'PY'
import os, random, sys
root = sys.argv[1]; random.seed(22); pat = (b'<html>' + os.urandom(4000) + b'</html>') * 9
for d in range(100):
    os.makedirs(f'{root}/d{d}', exist_ok=True)
    for f in range(500):
        n = random.choice([2048, 4096, 8192, 12288, 16384, 24576, 32768, 65536])
        with open(f'{root}/d{d}/f{f}.html', 'wb') as fh: fh.write(pat[:n])
PY
  cat > $WORK/nginx.conf <<NG
worker_processes 8; worker_rlimit_nofile 65536; pid $WORK/nginx.pid; error_log $www/logs/error.log warn;
events { worker_connections 8192; }
http { include /etc/nginx/mime.types; access_log $www/logs/access.log; sendfile on; tcp_nopush on; keepalive_timeout 5; keepalive_requests 200;
  open_file_cache max=20000 inactive=60s; gzip on; gzip_types application/json;
  upstream app { $(for p in $(seq 9001 9008); do echo -n "server 127.0.0.1:$p; "; done) keepalive 64; }
  server { listen 8080 reuseport backlog=4096; root $www;
    location /app/ { proxy_pass http://app; proxy_http_version 1.1; proxy_set_header Connection ""; }
    location / { try_files \$uri =404; } } }
NG
  memcached -u root -m 1024 -t 4 -c 4096 -p 11311 -l 127.0.0.1 -d -P $WORK/mc.pid
  for p in $(seq 9001 9008); do python3 -I "$G/peak_app.py" $p 320 11311 >/dev/null 2>&1 & done; sleep 20
  nginx -c $WORK/nginx.conf; sleep 1
  cat > $WORK/static.lua <<'LUA'
math.randomseed(os.time()); request = function() return wrk.format("GET", string.format("/d%d/f%d.html", math.random(0,99), math.random(0,499))) end
LUA
  cat > $WORK/app.lua <<'LUA'
math.randomseed(os.time()); request = function() return wrk.format("GET", string.format("/app/%d", math.random(0,999999))) end
LUA
  ( while [ $SECONDS -lt $LEND ]; do t=$((LEND-SECONDS)); [ $t -gt 600 ] && t=600; [ $t -lt 5 ] && break
      wrk -t4 -c256 -d${t}s -s $WORK/static.lua http://127.0.0.1:8080/ >> "$OUT/wl/wrk-static.txt" 2>&1; done ) & DRV="$DRV $!"
  ( while [ $SECONDS -lt $LEND ]; do t=$((LEND-SECONDS)); [ $t -gt 600 ] && t=600; [ $t -lt 5 ] && break
      wrk -t2 -c128 -d${t}s -H "Connection: close" -s $WORK/static.lua http://127.0.0.1:8080/ >> "$OUT/wl/wrk-close.txt" 2>&1; done ) & DRV="$DRV $!"
  ( while [ $SECONDS -lt $LEND ]; do t=$((LEND-SECONDS)); [ $t -gt 600 ] && t=600; [ $t -lt 5 ] && break
      wrk -t2 -c192 -d${t}s -s $WORK/app.lua http://127.0.0.1:8080/app/ >> "$OUT/wl/wrk-app.txt" 2>&1; done ) & DRV="$DRV $!"
  ( n=0; while [ $SECONDS -lt $LEND ]; do napu 300 || break; n=$((n+1))   # log rotation every 5 min
      mv $www/logs/access.log $www/logs/access.log.$n; nginx -c $WORK/nginx.conf -s reopen; gzip -1 $www/logs/access.log.$n; rm -f $www/logs/access.log.$((n-2)).gz; done; echo "web rotations: $n" ) & DRV="$DRV $!"
  ( n=0; while [ $SECONDS -lt $LEND ]; do napu 900 || break; n=$((n+1))   # "deploy": restart the application tier
      pkill -f "peak_app.py" ; sleep 2; for p in $(seq 9001 9008); do python3 -I "$G/peak_app.py" $p 320 11311 >/dev/null 2>&1 & done; done; echo "web deploys: $n" ) & DRV="$DRV $!"
}
wl_web_stop() { pkill -x wrk; nginx -c $WORK/nginx.conf -s quit 2>/dev/null; pkill -f peak_app.py; memcached_stop; sleep 3; rm -rf $WORK/www; }
memcached_stop() { [ -f $WORK/mc.pid ] && kill $(cat $WORK/mc.pid) 2>/dev/null; pkill -x memcached; }
wl_kv() {
  local mb=$(( MEMM / 2 )); local keys=$(( mb * 1024 * 1024 / 2600 * 7 / 10 ))   # ~70 % of the cache with 64-4096-byte values (mean ~2 KB + overhead)
  say "kv: memcached -m $mb -t 8, memcaslap 8x48 + 4x256 connections, $keys keys"
  memcached -u root -m $mb -t 8 -c 8192 -I 4m -p 11211 -l 127.0.0.1 -d -P $WORK/mc.pid; sleep 1
  cat > $WORK/kv.cfg <<CFG
key
20 20 0.5
40 60 0.5
value
64 512 0.4
512 2048 0.4
2048 4096 0.2
cmd
0 0.1
1 0.9
CFG
  cat > $WORK/kvlo.cfg <<CFG
key
20 20 0.5
40 60 0.5
value
64 512 0.4
512 2048 0.4
2048 4096 0.2
cmd
0 0.05
1 0.95
CFG
  ( while [ $SECONDS -lt $LEND ]; do t=$((LEND-SECONDS)); [ $t -gt 600 ] && t=600; [ $t -lt 5 ] && break
      memcaslap -s 127.0.0.1:11211 -T 8 -c 384 -t ${t}s -F $WORK/kv.cfg -w 10k -R -B >> "$OUT/wl/memcaslap-main.txt" 2>&1; done ) & DRV="$DRV $!"
  ( while [ $SECONDS -lt $LEND ]; do t=$((LEND-SECONDS)); [ $t -gt 600 ] && t=600; [ $t -lt 5 ] && break
      memcaslap -s 127.0.0.1:11211 -T 4 -c 1024 -t ${t}s -F $WORK/kvlo.cfg -w 1k -R -P 20k >> "$OUT/wl/memcaslap-many.txt" 2>&1; done ) & DRV="$DRV $!"
  ( while [ $SECONDS -lt $LEND ]; do sleep 60; memcstat --servers=127.0.0.1:11211 2>/dev/null | grep -E "curr_connections|bytes:|curr_items|evictions|get_hits|get_misses" | tr '\n' ' ' >> "$OUT/wl/memcstat.txt"; echo >> "$OUT/wl/memcstat.txt"; done ) & DRV="$DRV $!"
}
wl_kv_stop() { pkill -x memcaslap; sleep 1; memcached_stop; }
wl_build() {
  say "build: v7.3 tree, make -j8 defconfig Image modules (25-min boxes), source-copy churn, gcc loop"
  mkdir -p $WORK/build $WORK/churn $WORK/gcc
  ( n=0; while [ $SECONDS -lt $LEND ]; do t=$((LEND-SECONDS)); [ $t -gt 1500 ] && t=1500; [ $t -lt 60 ] && break
      rm -rf $WORK/build/linux; tar -xzf /root/linux-v7.3.tar.gz -C $WORK/build
      ( cd $WORK/build/linux && make -s -j8 defconfig >/dev/null 2>&1 && timeout $t make -s -j8 Image modules > $WORK/build/make.log 2>&1 ); echo "build $n rc=$? $(date +%T)" >> "$OUT/wl/builds.txt"; n=$((n+1)); done; echo "builds: $n" ) & DRV="$DRV $!"
  ( n=0; while [ $SECONDS -lt $LEND ]; do rm -rf $WORK/churn/linux; tar -xzf /root/linux-v7.3.tar.gz -C $WORK/churn   # "checkout" churn: 90 k files
      find $WORK/churn/linux -type f -print0 | xargs -0 stat >/dev/null; find $WORK/churn/linux -type f -name '*.c' -print0 | xargs -0 cat >/dev/null
      n=$((n+1)); done; echo "source churn cycles: $n" ) & DRV="$DRV $!"
  ( n=0; while [ $SECONDS -lt $LEND ]; do printf 'int main(){return %d;}\n' $n > $WORK/gcc/t.c; gcc -O1 -o $WORK/gcc/t $WORK/gcc/t.c 2>/dev/null; $WORK/gcc/t; n=$((n+1)); done; echo "gcc loop: $n" ) & DRV="$DRV $!"
}
wl_build_stop() { pkill -x make; pkill -x cc1; pkill -x tar; sleep 2; rm -rf $WORK/build $WORK/churn; }
wl_mix() {   # guest/suite_wm.sh phase A, production mix, verbatim apart from the end time
  local AEND=$LEND PCTS="25 50 35 45 30 40" FNUM=1 FDEN=4; mkdir -p $WORK/age
  say "mix: the production mix of suite_wm.sh phase A (anon rounds $PCTS %, fork/pthread + compile loop, tree churn, page-cache $FNUM/$FDEN of RAM)"
  ( i=0; while [ $SECONDS -lt $AEND ]; do for pct in $PCTS; do
        [ $SECONDS -lt $AEND ] || break
        adv=""; [ $((i%2)) = 1 ] && adv="--vm-madvise hugepage"
        stress-ng --vm 4 --vm-bytes $(( MEMM * pct / 100 ))M $adv -t 45 -q; i=$((i+1))
      done; done; echo "age anon rounds: $i" ) & DRV="$DRV $!"
  ( while [ $SECONDS -lt $AEND ]; do stress-ng --fork 2 --pthread 1 -t 60 -q; done ) & DRV="$DRV $!"
  ( n=0; while [ $SECONDS -lt $AEND ]; do printf 'int main(){return %d;}\n' $n > $WORK/age/t.c; gcc -O1 -o $WORK/age/t $WORK/age/t.c 2>/dev/null; $WORK/age/t; n=$((n+1)); done; echo "age compiles: $n" ) & DRV="$DRV $!"
  ( n=0; while [ $SECONDS -lt $AEND ]; do d=$WORK/age/tree; mkdir -p $d
      for i in $(seq 1 40); do mkdir -p $d/d$i; for j in $(seq 1 500); do echo $j > $d/d$i/f$j; done; done
      find $d -type f -print0 | xargs -0 stat > /dev/null; find $d -type f -print0 | xargs -0 cat > /dev/null; rm -rf $d; n=$((n+1)); done; echo "age tree cycles: $n" ) & DRV="$DRV $!"
  dd if=/dev/zero of=$WORK/age/pc.bin bs=1M count=$(( MEMM * FNUM / FDEN )) status=none
  ( n=0; while [ $SECONDS -lt $AEND ]; do cat $WORK/age/pc.bin > /dev/null; n=$((n+1)); if [ $((n%4)) = 0 ]; then sync; echo 3 > /proc/sys/vm/drop_caches; fi; done; echo "age page-cache passes: $n" ) & DRV="$DRV $!"
}
wl_mix_stop() { pkill -x stress-ng; sleep 1; rm -rf $WORK/age; }

# ---- run ---------------------------------------------------------------------------------------------------------------------------
LEND=$((SECONDS+PEAK_T))
echo "load_start_up=$(cut -d' ' -f1 /proc/uptime) load_start_t=$(date +%s)" >> "$OUT/env.txt"
wl_$WL
say "load running for ${PEAK_T}s, census every ${CENSUS}s"
while [ $SECONDS -lt $LEND ]; do s=$((LEND-SECONDS)); [ $s -gt $CENSUS ] && s=$CENSUS; sleep $s; census load; done
wait $DRV   # only the driver loops (they end at LEND); servers are stopped by wl_*_stop
echo "load_end_up=$(cut -d' ' -f1 /proc/uptime) load_end_t=$(date +%s)" >> "$OUT/env.txt"
say "load done; stopping the workload"
wl_${WL}_stop
census stopped
say "idle tail ${TAIL_T}s"
TEND=$((SECONDS+TAIL_T)); while [ $SECONDS -lt $TEND ]; do s=$((TEND-SECONDS)); [ $s -gt $CENSUS ] && s=$CENSUS; sleep $s; census idle; done
census end end
sync; echo 3 > /proc/sys/vm/drop_caches; sleep 3
census dropped dropped
kill $SAMPLERPID 2>/dev/null
cat /sys/kernel/debug/page_owner_stacks/show_stacks > "$OUT/page_owner_stacks.txt" 2>/dev/null
cp /proc/vmstat "$OUT/vmstat-end.txt"; dmesg > "$OUT/dmesg.txt"; dmesg | grep -iE 'oom|warn|bug|error' | tail -20 > "$OUT/dmesg-issues.txt"
rm -rf $WORK
say "suite_peak done (peak nm_pages=$PEAKMAX, $(cat "$OUT/peak.dump.tag"))"
touch "$OUT/DONE"
