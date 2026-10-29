#!/bin/bash
# probe.sh OUTDIR TAG — THP probe (2 GiB madvise) + hugetlb 2M/1G probes; frees everything after
out=$1; tag=$2; G=$(dirname "$0")
mkdir -p "$out/probe"
vm() { awk -v k="$1" '$1==k {print $2}' /proc/vmstat; }
MEMG=$(( $(awk '/MemTotal/{print $2}' /proc/meminfo) / 1048576 ))     # GiB, rounded down
THPG=$(( MEMG / 4 )); [ $THPG -lt 1 ] && THPG=1                          # THP probe: 1/4 of RAM
N2M=$(( MEMG * 64 )); N1G=$(( MEMG / 2 ))                                 # hugetlb: 1/8 of RAM in 2M, 1/2 of RAM in 1G
a0=$(vm thp_fault_alloc); f0=$(vm thp_fault_fallback)
python3 -I "$G/thp_probe.py" $THPG > "$out/probe/$tag.thp.json"
a1=$(vm thp_fault_alloc); f1=$(vm thp_fault_fallback)
H2=/sys/kernel/mm/hugepages/hugepages-2048kB/nr_hugepages
H1=/sys/kernel/mm/hugepages/hugepages-1048576kB/nr_hugepages
echo $N2M > $H2 2>/dev/null; got2=$(cat $H2); echo 0 > $H2
got1=na
if [ -e $H1 ]; then echo $N1G > $H1 2>/dev/null; got1=$(cat $H1); echo 0 > $H1; fi
echo "{\"tag\":\"$tag\",\"thp_fault_alloc_d\":$((a1-a0)),\"thp_fault_fallback_d\":$((f1-f0)),\"hugetlb_2m_got_of_512\":$got2,\"hugetlb_2m_asked\":$N2M,\"hugetlb_1g_got_of_4\":\"$got1\",\"hugetlb_1g_asked\":$N1G,\"thp_probe_gib\":$THPG}" > "$out/probe/$tag.hugetlb.json"
echo "[probe $tag] thp(${THPG}G): $(cat "$out/probe/$tag.thp.json") hugetlb: 2M $got2/$N2M 1G $got1/$N1G (vmstat thp alloc +$((a1-a0)) fallback +$((f1-f0)))"
