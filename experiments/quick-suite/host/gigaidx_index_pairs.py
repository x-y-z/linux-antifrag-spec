# gigaidx_index_pairs.py PAIRS.TXT: per back-to-back read pair, cells where the summed index differs from /proc/pagetypeinfo
import sys, re, collections
txt = open(sys.argv[1], errors='replace').read()
pairs = re.split(r'^== pair ', txt, flags=re.M)[1:]
print('| phase | pair | read first | cells off (of N) | by order: 0–2 / 3–5 / 6–8 / 9–10 | index higher / lower | max abs diff | index stale / walk misses (vmstat) |')
print('|---|---|---|---|---|---|---|---|')
tot = collections.Counter()
for p in pairs:
    head, body = p.split('\n', 1)
    phase, n, first = head.split()[0], head.split()[1], head.split()[2].split('=')[1]
    sec = {}
    for name, content in re.findall(r'^-- (\w+)\n(.*?)(?=^-- |\Z)', body, flags=re.S | re.M):
        sec[name] = content
    idx = collections.Counter()
    for line in sec.get('index', '').splitlines():
        m = re.match(r'Node\s+\d+, zone\s+(\w+) gigablock\s+\d+ type\s+(\w+)\s+(.*)', line)
        if m:
            for o, v in enumerate(m.group(3).split()): idx[(m.group(1), m.group(2), o)] += int(v)
    pti = {}
    for line in sec.get('pti', '').splitlines():
        m = re.match(r'Node\s+\d+, zone\s+(\w+), type\s+(\w+)\s+(.*)', line)
        if m:
            for o, v in enumerate(m.group(3).split()):
                if not v.startswith('>'): pti[(m.group(1), m.group(2), o)] = int(v)
    band = collections.Counter(); pos = neg = 0; mx = 0
    for k, v in pti.items():
        d = idx.get(k, 0) - v
        if d:
            b = 0 if k[2] <= 2 else 1 if k[2] <= 5 else 2 if k[2] <= 8 else 3
            band[b] += 1; mx = max(mx, abs(d)); pos += d > 0; neg += d < 0
    off = sum(band.values()); tot[phase] += off
    vm = dict(re.findall(r'^(\S+)\s+(\d+)', sec.get('vmstat', ''), flags=re.M))
    print(f"| {phase} | {n} | {first} | {off} (of {len(pti)}) | {band[0]} / {band[1]} / {band[2]} / {band[3]} | {pos} / {neg} | {mx} | {vm.get('gigablock_claim_index_stale','?')} / {vm.get('gigablock_claim_index_walk_miss','?')} |")
print()
print('cells off summed per phase:', dict(tot))
