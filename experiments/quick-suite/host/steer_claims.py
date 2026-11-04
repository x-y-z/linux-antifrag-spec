#!/usr/bin/env python3
"""Steered claims by cause, relabel ping-pong, and the forced-claim dumps (findings/08 §3.4, 12 §4; steer-wm patch 13).

Reads results/<arm>/run*/extfrag.raw.gz (the whole-run trace of mm_page_alloc_extfrag plus, on the steer13 kernel, the
mm_steer_claim / mm_steer_claim_forced events that are on from boot) and suite.log for the phase bounds.
Per run and phase (churn = phase A, storm = phase 1, rest):
  claims      non-movable claims (change_ownership=1, alloc_migratetype 0/2), split by the steer rule when the kernel traced
              it (0 tainted region, 1 fresh forced, 2 list head), and the requester's own free pool at the claim
              (pool_pages buckets, highest free order) — "cause": pool empty, pool in fragments below the order, or none traced;
  relabel     movable claims of non-movable-labelled blocks (alloc_migratetype 1 <- 0/2, change_ownership=1): the typed pool
              handed back; movable steals from typed blocks (change_ownership=0);
  ping-pong   per pageblock, the claim sequence: blocks claimed non-movable once / several times, non-movable claims that
              re-claim a block the movable side had taken back earlier in the run, and the distinct blocks behind all claims;
  forced      one row per mm_steer_claim_forced event (and the count of 'steer: forced fresh claim' lines in dmesg.txt):
              per region of the zone the non-movable blocks, whole free claimable blocks, free pages, free Movable buddies of
              order 9 and 10 — tainted regions marked T.
Usage: steer_claims.py RESULTS_DIR ARM.. [--md]"""
import sys, os, glob, gzip, re, collections, statistics
root, args = sys.argv[1], [a for a in sys.argv[2:] if not a.startswith('--')]
NM = (0, 2)
POOL_BUCKETS = [(0, 0, '0'), (1, 63, '1-63'), (64, 511, '64-511'), (512, 4095, '512-4095'), (4096, 1 << 40, '>=4096')]

def phases(run):
    ups = {}
    try:
        for line in open(os.path.join(run, 'suite.log'), errors='replace'):
            m = re.match(r'=== \[\S+ up=(\d+)s\] (phase \w+|suite done)', line)
            if m: ups.setdefault(m.group(2), int(m.group(1)))
    except OSError: pass
    b = []
    if 'phase A' in ups: b.append(('churn', ups['phase A'], ups.get('phase 1', 1e18)))
    if 'phase 1' in ups: b.append(('storm', ups['phase 1'], ups.get('phase 2', 1e18)))
    t0 = ups.get('phase A', ups.get('phase 1', 0))
    return b, t0

def phase_of(b, t):
    for name, lo, hi in b:
        if lo <= t < hi: return name
    return 'rest'

def kv(line):
    return {k: v for k, v in re.findall(r'(\w+)=(\{[^}]*\}|\S+)', line)}

def arr(s):
    return [int(x, 0) for x in s.strip('{}').split(',') if x != '']

def bucket(n):
    for lo, hi, name in POOL_BUCKETS:
        if lo <= n <= hi: return name
    return '?'

def analyse(run):
    p = os.path.join(run, 'extfrag.raw.gz')
    if not os.path.exists(p): return None
    bounds, t0 = phases(run)
    claims = collections.defaultdict(collections.Counter)    # phase -> counter of kinds
    pool = collections.defaultdict(lambda: collections.defaultdict(list))   # phase -> rule -> [pool_pages]
    maxo = collections.defaultdict(collections.Counter)      # phase -> highest free order bucket
    steer = {}                                               # pfn -> (t, rule, pool_pages, pool_max_order, nm_blocks, free_blocks)
    seq = collections.defaultdict(list)                      # block -> [(t, 'nm'|'mov')]
    forced = []
    region_claims = collections.defaultdict(collections.Counter)
    for line in gzip.open(p, 'rt', errors='replace'):
        m = re.search(r'\s(\d+\.\d+): (mm_page_alloc_extfrag|mm_steer_claim_forced|mm_steer_claim): ', line)
        if not m: continue
        t, ev = float(m.group(1)), m.group(2)
        d = kv(line[m.end():])
        if ev == 'mm_steer_claim':
            steer[int(d['pfn'], 16)] = (t, int(d['rule']), int(d['pool_pages']), int(d['pool_max_order']), int(d['nm_blocks']), int(d['free_blocks']))
            continue
        if ev == 'mm_steer_claim_forced':
            forced.append({'t': t, 'rel': t - t0, 'phase': phase_of(bounds, t), 'zone': d['zone'], 'region': int(d['region']),
                           'order': int(d['fallback_order']), 'mt': int(d['alloc_migratetype']), 'first': int(d['first_region']),
                           'nm': arr(d['nm']), 'fb': arr(d['free_blocks']), 'fp': arr(d['free_pages']), 'o9': arr(d['o9_movable']), 'o10': arr(d['o10_movable'])})
            continue
        pfn = int(d['pfn'], 16); amt = int(d['alloc_migratetype']); fmt_ = int(d['fallback_migratetype'])
        own = d['change_ownership'] == '1'; ph = phase_of(bounds, t); blk = pfn >> 9
        if amt in NM and own:
            claims[ph]['nm claims'] += 1
            s = steer.pop(pfn, None)
            if s and abs(s[0] - t) < 0.01:
                rule = {0: 'tainted', 1: 'fresh forced', 2: 'list head'}.get(s[1], str(s[1]))
                claims[ph]['rule ' + rule] += 1
                pool[ph][rule].append(s[2]); pool[ph]['all'].append(s[2])
                claims[ph]['pool ' + bucket(s[2])] += 1
                maxo[ph]['pool max order ' + ('none' if s[3] < 0 else ('<9' if s[3] < 9 else '>=9'))] += 1
            else:
                claims[ph]['rule untraced'] += 1
            prev = [k for _, k in seq[blk]]
            if 'nm' in prev and prev[-1] == 'mov': claims[ph]['nm re-claims after a movable claim-back'] += 1
            elif 'nm' in prev: claims[ph]['nm re-claims (block never handed back)'] += 1
            seq[blk].append((t, 'nm')); region_claims[ph][pfn >> 18] += 1
        elif amt in NM and not own:
            claims[ph]['nm steals'] += 1
        elif amt == 1 and fmt_ in NM:
            if own:
                claims[ph]['movable claims of typed blocks'] += 1
                seq[blk].append((t, 'mov'))
                if any(k == 'nm' for _, k in seq[blk][:-1]): claims[ph]['  of blocks the trace saw claimed non-movable'] += 1
            else:
                claims[ph]['movable steals from typed blocks'] += 1
    nmblocks = {b: [k for _, k in s] for b, s in seq.items() if 'nm' in [k for _, k in s]}
    pp = {'blocks claimed non-movable': len(nmblocks),
          'claimed once': sum(1 for s in nmblocks.values() if s.count('nm') == 1),
          'claimed 2-3 times': sum(1 for s in nmblocks.values() if 2 <= s.count('nm') <= 3),
          'claimed >=4 times': sum(1 for s in nmblocks.values() if s.count('nm') >= 4),
          'max claims of one block': max((s.count('nm') for s in nmblocks.values()), default=0),
          'nm claims total': sum(s.count('nm') for s in nmblocks.values()),
          'handed back by a movable claim at least once': sum(1 for s in nmblocks.values() if 'mov' in s)}
    dm = 0
    try: dm = sum(1 for l in open(os.path.join(run, 'dmesg.txt'), errors='replace') if 'steer: forced fresh claim' in l)
    except OSError: pass
    return {'claims': claims, 'pool': pool, 'maxo': maxo, 'pingpong': pp, 'forced': forced, 'dmesg_forced': dm, 'regions': region_claims}

def fmtmed(xs):
    return '%d' % statistics.median(xs) if xs else '—'

for arm in args:
    for run in sorted(glob.glob(os.path.join(root, arm, 'run[0-9]*'))):
        a = analyse(run)
        if not a: continue
        print(f'\n#### `{arm}/{os.path.basename(run)}`\n')
        keys = ['nm claims', 'rule tainted', 'rule fresh forced', 'rule list head', 'rule untraced',
                'pool 0', 'pool 1-63', 'pool 64-511', 'pool 512-4095', 'pool >=4096',
                'nm re-claims after a movable claim-back', 'nm re-claims (block never handed back)', 'nm steals',
                'movable claims of typed blocks', '  of blocks the trace saw claimed non-movable', 'movable steals from typed blocks']
        phs = [p for p in ('churn', 'storm', 'rest') if p in a['claims']]
        print('| per phase | ' + ' | '.join(phs) + ' |'); print('|---|' + '---|' * len(phs))
        for k in keys:
            if any(a['claims'][p].get(k) for p in phs):
                print(f'| {k.strip()} | ' + ' | '.join(str(a['claims'][p].get(k, 0)) for p in phs) + ' |')
        for p in phs:
            for k, v in sorted(a['maxo'][p].items()):
                print(f'| {k} ({p}) | {v} |' if False else '', end='')
        if any(a['pool'][p]['all'] for p in phs):
            print('| median pool pages at a claim (all / tainted / fresh forced / list head) | ' + ' | '.join(
                ' / '.join(fmtmed(a['pool'][p][k]) for k in ('all', 'tainted', 'fresh forced', 'list head')) for p in phs) + ' |')
            print('| highest free order of the pool at a claim: none / <9 / >=9 | ' + ' | '.join(
                ' / '.join(str(a['maxo'][p].get('pool max order ' + k, 0)) for k in ('none', '<9', '>=9')) for p in phs) + ' |')
        print('| nm claims per region | ' + ' | '.join(' '.join(f'{r}:{n}' for r, n in sorted(a['regions'][p].items())) for p in phs) + ' |')
        pp = a['pingpong']
        print('\n| ping-pong (whole run) | ' + ' | '.join(pp.keys()) + ' |'); print('|---|' + '---|' * len(pp))
        print('| blocks | ' + ' | '.join(str(v) for v in pp.values()) + ' |')
        if a['forced'] or a['dmesg_forced']:
            print(f"\nforced fresh claims traced: {len(a['forced'])} (dmesg lines: {a['dmesg_forced']})\n")
            print('| t from churn start | phase | zone | region (abs) | order | mt | per region (abs): nm blocks / whole free blocks / free pages / o9 Movable / o10 Movable (T = tainted) |')
            print('|---|---|---|---|---|---|---|')
            for f in a['forced']:
                cells = []
                for i in range(len(f['nm'])):
                    cells.append('**%d**: %d%s / %d / %d / %d / %d' % (f['first'] + i, f['nm'][i], 'T' if f['nm'][i] else '', f['fb'][i], f['fp'][i], f['o9'][i], f['o10'][i]))
                print('| %+.1f s | %s | %s | %d | %d | %d | %s |' % (f['rel'], f['phase'], f['zone'], f['first'] + f['region'], f['order'], f['mt'], '; '.join(cells)))
