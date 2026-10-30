#!/bin/bash
# snap.sh OUTDIR TAG — one snapshot of all fragmentation metrics
out=$1; tag=$2; G=$(dirname "$0")
mkdir -p "$out/snap"
{
  echo "### tag=$tag t=$(date +%s) uptime=$(cut -d' ' -f1 /proc/uptime)"
  echo "## buddyinfo"; cat /proc/buddyinfo
  echo "## pagetypeinfo"; cat /proc/pagetypeinfo
  echo "## unusable_index"; cat /sys/kernel/debug/extfrag/unusable_index
  echo "## extfrag_index"; cat /sys/kernel/debug/extfrag/extfrag_index
  echo "## vmstat"; grep -E '^(nr_free_pages|nr_free_pages_blocks|nr_zone_|nr_slab_|nr_page_table_pages|nr_kernel_stack|nr_anon_transparent|nr_file_hugepages|nr_file_pages|nr_anon_pages|pgmigrate_|compact_|thp_fault_|thp_collapse_|htlb_buddy_|pgsteal_|pgscan_|allocstall)' /proc/vmstat
  echo "## psi"; cat /proc/pressure/memory 2>/dev/null || echo "n/a (CONFIG_PSI off)"
  echo "## meminfo"; grep -E 'MemFree|MemAvailable|Cached|Slab|SReclaimable|SUnreclaim|HugePages_|AnonHugePages|PageTables|KernelStack' /proc/meminfo
  echo "## steer"; cat /sys/kernel/debug/steer 2>/dev/null || echo "n/a"
} > "$out/snap/$tag.txt"
awk -v tag="$tag" '$1=="Node" && $5=="type" { mt=$6; n=0
       for (i=7; i<=NF; i++) { ord=i-7; if (ord>=9) n += $i * 2^(ord-9) }
       tot[mt]+=n }
     END { printf "{\"tag\":\"%s\"", tag; for (m in tot) printf ",\"free2M_%s\":%d", m, tot[m]; print "}" }' /proc/pagetypeinfo > "$out/snap/$tag.free2m.json"
python3 -I "$G/blockscan.py" > "$out/snap/$tag.blocks2m.json"
python3 -I "$G/blockscan.py" --order 18 > "$out/snap/$tag.blocks1g.json"
python3 -I "$G/pageowner_agg.py" > "$out/snap/$tag.po.json" 2>/dev/null     # allocated pages only (no pcp noise), by page type / block type
python3 -I "$G/region_taint.py" --json > "$out/snap/$tag.taint.json" 2>/dev/null   # per-1 GiB-region taint, content and page_owner views (host/taint_table.py)
[ "${LEAK:-0}" = 1 ] && case "$tag" in p1-slab|p4-cache|p5-before|p5-after-compact) cat /sys/kernel/debug/page_owner 2>/dev/null | gzip -c > "$out/po/$tag.dump.gz" ;; esac
echo "[snap $tag] 2M: $(cat "$out/snap/$tag.blocks2m.json" | python3 -I -c 'import json,sys; d=json.load(sys.stdin); print("U=%s A_now=%s A_comp=%s unm_pages=%s scatter=%s"%(d.get("U"),d.get("A_now"),d.get("A_after_compaction"),d["unmovable_pages"],d.get("scatter")))')  1G: $(python3 -I -c 'import json,sys; d=json.load(open(sys.argv[1])); print("FREE=%d MOV=%d UNM=%d of %d"%(d["FREE"],d["MOVABLE_ONLY"],d["HAS_UNMOVABLE"],d["blocks"]))' "$out/snap/$tag.blocks1g.json")  po: $(python3 -I -c 'import json,sys; d=json.load(open(sys.argv[1]))["nonmovable_alloc"]; print("nm_pages=%d nm_blocks=%d nm_regions=%d by_label=%s"%(d["pages"],d["blocks"],d["regions_1g"],d["blocks_by_block_label"]))' "$out/snap/$tag.po.json" 2>/dev/null)"
