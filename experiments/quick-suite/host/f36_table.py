#!/usr/bin/env python3
"""f36_table.py — tables of findings/36 (the follow-ups of the two-level prototype, patches 23-25).

  f36_table.py extra [NAME=]ARM/runN ...   the counters hier_table.py does not print, at the end of phase A (last churn sample)
                                           and at the end of the suite: the level-1 watermark pass (patch 23), the refused
                                           level-1 claim per walk and per request (patch 24), level 0 (patch 25: units opened,
                                           the pick's outcome, the kernel's fill histogram of labelled units), and the
                                           per-level clean-unit census with the level-0 fill
  f36_table.py dry DIR ...                 DIR = a result directory of guest/dry_bench36.sh: medians per configuration of the
                                           three benches with the refusal counters per second / per request
  f36_table.py big [NAME=]ARM/runN ...     the 64 GiB pilot arms (guest/suite_bighier.sh): containment, clean units per level,
                                           the 1 GiB probe, cost over phase A and the whole run, loopback throughput
Result directories are given relative to results/ or as paths. Run with python3 -I.
"""
import json, os, re, statistics, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hier_table as H


def rdir(d):
    return d if os.path.isdir(d) else os.path.join('results', d)


def split(dirs):
    names = [d.rsplit('=', 1)[0] if '=' in d else d for d in dirs]
    return names, [rdir(d.rsplit('=', 1)[-1]) for d in dirs]


def l0fill(text):
    out = {}
    for ln in text.splitlines():
        m = re.match(r'zone (\w+) l0_fill: full (\d+) q1 (\d+) q2 (\d+) q34 (\d+) free (\d+) free_pages (\d+) cand_blocks (\d+) l0_check (\w+)', ln)
        if m:
            out[m.group(1)] = [int(x) for x in m.groups()[1:8]] + [m.group(9)]
    return out


def steer_text(d, where):
    if where == 'A':
        age = sorted(f for f in os.listdir(os.path.join(d, 'age')) if f.startswith('sample-')) if os.path.isdir(os.path.join(d, 'age')) else []
        return H.section(open(os.path.join(d, 'age', age[-1])).read(), 'steer') if age else ''
    p = os.path.join(d, 'snap', where + '.txt')
    return H.section(open(p).read(), 'steer') if os.path.exists(p) else ''


WM1 = ['wm1_runs', 'wm1_units', 'wm1_noprogress', 'wm1_skip_nogain', 'wm1_expect', 'wm1_mov_pages']
REF = ['nm_refused_strict_1', 'nm_ref1_walks', 'nm_ref1_req', 'nm_ref1_req_served', 'dry1_set', 'dry1_skip', 'nm_ref1_walk_ns',
       'nm_claim_walks', 'nm_claim_walk_ns']
L0 = ['claim_tainted_1', 'claim_fresh_1', 'open_0', 'l0_picks', 'l0_served', 'l0_cache_hits', 'l0_scans', 'l0_scan_blocks',
      'l0_scan_empty', 'scan0_cap', 'nm_partial_mixed', 'mov_frag_nm', 'walk_miss_1', 'fresh_reserve_miss_1', 'viol_1', 'viol_2',
      'walk_miss', 'fresh_reserve_miss', 'mov_breach', 'claim_fresh', 'claim_fresh_forced', 'pcp_stale_nm', 'pcp_stale_mov',
      'relabel_ungated']


def extra(dirs):
    names, dirs = split(dirs)
    print('arms: ' + ', '.join('%s (%s%s)' % (n, d, '' if os.path.exists(os.path.join(d, 'DONE')) else ', NOT DONE') for n, d in zip(names, dirs)))
    for where, title in (('A', 'end of phase A (last churn sample)'), ('p5-after-compact', 'end of the suite')):
        T = [steer_text(d, where) for d in dirs]
        S = [H.steer_of(t) if t else None for t in T]
        cnt = lambda k: [None if not s else s[0].get(k) for s in S]
        H.table('level-1 watermark pass (patch 23) — ' + title, [(k, cnt(k)) for k in WM1] +
                [('no-progress share of passes', [None if not s or not s[0].get('wm1_runs') else '%.1f %%' % (100.0 * s[0].get('wm1_noprogress', 0) / s[0]['wm1_runs']) for s in S])], names)
        H.table('refused level-1 claim (patch 24) — ' + title, [(k, cnt(k)) for k in REF] +
                [('attempts per refused walk', [None if not s or not s[0].get('nm_ref1_walks') else '%.2f' % (s[0].get('nm_refused_strict_1', 0) / s[0]['nm_ref1_walks']) for s in S]),
                 ('ns per refused walk', [None if not s or not s[0].get('nm_ref1_walks') or not s[0].get('nm_ref1_walk_ns') else '%.0f' % (s[0]['nm_ref1_walk_ns'] / s[0]['nm_ref1_walks']) for s in S])], names)
        rows = [(k, cnt(k)) for k in L0]
        rows.append(('units opened at level 0 (claim_tainted_1 + claim_fresh_1 + open_0)',
                     [None if not s else s[0].get('claim_tainted_1', 0) + s[0].get('claim_fresh_1', 0) + s[0].get('open_0', 0) if 'open_0' in s[0] else None for s in S]))
        for key in ('units', 'units_peak', 'blocks', 'blocks_peak', 'regions', 'tfree_units'):
            rows.append(('labelled ' + key, [None if not s or not s[1] else sum(z.get(key, 0) for z in s[1].values()) for s in S]))
        F = [l0fill(t) for t in T]
        for i, lab in enumerate(('full', 'under 1/4 free', 'under 1/2 free', '1/2 free or more', 'wholly free', 'free pages', 'candidate blocks')):
            rows.append(('labelled units, Normal: ' + lab, [f['Normal'][i] if 'Normal' in f else None for f in F]))
        rows.append(('allocated pages per labelled unit in use, Normal (kernel view, of 16)',
                     ['%.2f' % ((16.0 * sum(f['Normal'][:4]) - (f['Normal'][5] - 16 * f['Normal'][4])) / sum(f['Normal'][:4])) if 'Normal' in f and sum(f['Normal'][:4]) else None for f in F]))
        rows.append(('checks', [None if not s else ' '.join(sorted(set(c[1] + '=' + c[2] for c in s[3])) + sorted(set('l0_check=' + v[7] for v in f.values()))) for s, f in zip(S, F)]))
        H.table('level 0 (patch 25) and the error terms — ' + title, rows, names)
    R = [H.load_run(d) for d in dirs]
    rows = []
    for label, get in (('boot', lambda r: r.get('p0-boot.levels')), ('end of phase A', lambda r: r['samples'][-1]['levels'] if r['samples'] else None),
                       ('end of suite', lambda r: r.get('p5-after-compact.levels'))):
        C = [get(r) for r in R]
        for k in ('unit64k', 'block2m', 'region1g'):
            rows.append(('%s: clean %s' % (label, k), [None if not c else '%d / %d' % (c['levels'][k]['clean'], c['levels'][k]['total']) for c in C]))
        rows.append(('%s: tainted unit64k by page_owner' % label, [None if not c else c['levels']['unit64k']['po_tainted'] for c in C]))
        rows.append(('%s: non-movable pages' % label, [None if not c else c.get('nm_pages') for c in C]))
        rows.append(('%s: pages per tainted unit (page_owner)' % label, [None if not c else c.get('pages_per_tainted_unit') for c in C]))
    rows.append(('max over churn samples: tainted unit64k', [max((s['levels']['levels']['unit64k']['po_tainted'] for s in r['samples'] if s['levels']), default=None) for r in R]))
    rows.append(('min over churn samples: clean block2m', [min((s['levels']['levels']['block2m']['clean'] for s in r['samples'] if s['levels']), default=None) for r in R]))
    H.table('clean units per level by page_owner (census_levels.py)', rows, names)
    rows = []
    for k in H.COST:
        rows.append(('phase A: ' + k, [r['samples'][-1]['vm'].get(k) if r['samples'] else None for r in R]))
    for w in ('kswapd0', 'kcompactd0'):
        rows.append(('phase A: %s CPU s' % w, [round(H.kcpu(r['samples'][-1]['kcost']).get(w, 0), 1) if r['samples'] else None for r in R]))
    rows.append(('loopback iperf3 Gbit/s', [iperf(d) for d in dirs]))
    rows.append(('churn sampler: THP success mean / min', ['%.3f / %.3f' % (statistics.mean(j['thp_success'] for j in r['lat']), min(j['thp_success'] for j in r['lat'])) if r['lat'] else None for r in R]))
    H.table('cost (same batch only)', rows, names)


def iperf(d):
    try:
        return round(json.load(open(os.path.join(d, 'iperf.json')))['end']['sum_received']['bits_per_second'] / 1e9, 1)
    except Exception:
        return None


def dry(dirs):
    for d in dirs:
        d = rdir(d)
        rows = [json.loads(l) for l in open(os.path.join(d, 'dry.jsonl'))]
        pins = [json.loads(l)['pin'] for l in open(os.path.join(d, 'dry-pin.jsonl'))] if os.path.exists(os.path.join(d, 'dry-pin.jsonl')) else []
        print('\n### %s — %d measurements; dry state: %s\n' % (d, len(rows), '; '.join('%d of %d blocks pinned' % (p['blocks_pinned'], p['blocks']) for p in pins[:3]) + (' …' if len(pins) > 3 else '')))
        cfgs = []
        for r in rows:
            if r['cfg'] not in cfgs: cfgs.append(r['cfg'])
        med = lambda v: statistics.median(v) if v else None
        base = {}
        for bench, key, unit, scale in (('iperf', 'bits_per_s', 'Gbit/s', 1e-9), ('files', 'create_per_s', 'creates/s', 1), ('files', 'unlink_per_s', 'unlinks/s', 1), ('anon', 'pages_per_s', 'faults/s', 1)):
            print('| %s (%s) | n | median (min–max) | against nodry | refused walks | requests refused in the zone | attempts / walk | stamp skips | ns / refused walk | pgalloc Normal : DMA |' % (bench, unit))
            print('|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|')
            for c in cfgs:
                rs = [r for r in rows if r['cfg'] == c and r.get('bench') == bench]
                v = [r[key] * scale for r in rs]
                if not v: continue
                m = med(v)
                if c == 'nodry': base[(bench, key)] = m
                b = base.get((bench, key))
                s = lambda k: sum(r.get(k, 0) for r in rs)
                walks, req = s('nm_ref1_walks'), s('nm_ref1_req')
                print('| %s | %d | %.4g (%.4g–%.4g) | %s | %s | %s | %s | %s | %s | %s : %s |' % (
                    c, len(v), m, min(v), max(v), '%+.1f %%' % (100 * (m / b - 1)) if b else '', '%.3g' % (walks / len(rs)), '%.3g' % (req / len(rs)),
                    '%.2f' % (s('nm_refused_strict_1') / walks) if walks else '—', '%.3g' % (s('dry1_skip') / len(rs)),
                    '%.0f' % (s('nm_ref1_walk_ns') / walks) if walks and s('nm_ref1_walk_ns') else '—',
                    '%.3g' % (s('pgalloc_normal') / len(rs)), '%.3g' % (s('pgalloc_dma') / len(rs))))
            print()


def l0fp(dirs):
    """level-0 fast-path bench (guest/suite_l0fp36.sh): interleaved rounds, paired per-round ratios against the first config"""
    for d in dirs:
        d = rdir(d)
        rows = [json.loads(l) for l in open(os.path.join(d, 'l0fp.jsonl'))]
        cfgs = []
        for r in rows:
            if r['cfg'] not in cfgs: cfgs.append(r['cfg'])
        ref = cfgs[0]
        print('\n### %s — %d measurements, configs %s; ratios are per round against %s\n' % (d, len(rows), ', '.join(cfgs), ref))
        for bench, key, unit, scale in (('files', 'create_per_s', 'creates/s', 1), ('files', 'unlink_per_s', 'unlinks/s', 1), ('iperf', 'bits_per_s', 'Gbit/s', 1e-9), ('anon', 'pages_per_s', 'faults/s', 1)):
            print('| %s (%s) | n | median (min–max) | paired ratio: median (quartiles) | rounds above 1 | open_0 / run | l0_picks / run | l0_served / run | blocks scanned / run |' % (bench, unit))
            print('|---|---:|---:|---:|---:|---:|---:|---:|---:|')
            byr = {}
            for r in rows:
                if r.get('bench') == bench and key in r: byr.setdefault(r['round'], {})[r['cfg']] = r
            for c in cfgs:
                rs = [x[c] for x in byr.values() if c in x]
                if not rs: continue
                v = [r[key] * scale for r in rs]
                rat = sorted(x[c][key] / x[ref][key] for x in byr.values() if c in x and ref in x)
                q = statistics.quantiles(rat, n=4) if len(rat) > 3 else [min(rat), statistics.median(rat), max(rat)]
                s = lambda k: sum(r.get(k, 0) for r in rs) / len(rs)
                print('| %s | %d | %.4g (%.4g–%.4g) | %s | %s | %.3g | %.3g | %.3g | %.3g |' % (
                    c, len(v), statistics.median(v), min(v), max(v),
                    '—' if c == ref else '%.3f (%.3f–%.3f)' % (statistics.median(rat), q[0], q[2]),
                    '—' if c == ref else '%d / %d' % (sum(1 for x in rat if x > 1), len(rat)),
                    s('open_0'), s('l0_picks'), s('l0_served'), s('l0_scan_blocks')))
            print()


BIGTAGS = ('p0-boot', 'pA-aged', 'p5-after-compact')


def big(dirs):
    names, dirs = split(dirs)
    R = [H.load_run(d) for d in dirs]
    print('arms: ' + ', '.join('%s (%s%s)' % (n, d, '' if r['done'] else ', NOT DONE') for n, d, r in zip(names, dirs, R)))
    S = [r.get('p5-after-compact') for r in R]
    cnt = lambda k: [None if not s else s[0].get(k) for s in S]
    rows = [(k, cnt(k)) for k in ('claim_tainted_1', 'claim_fresh_1', 'claim_tainted', 'claim_fresh', 'claim_fresh_forced', 'walk_miss_1', 'walk_miss',
                                  'fresh_reserve_miss_1', 'fresh_reserve_miss', 'mov_breach', 'viol_1', 'viol_2', 'nm_partial_mixed', 'mov_frag_nm',
                                  'pcp_stale_nm', 'pcp_stale_mov', 'relabel_ungated', 'nm_refused_strict_1', 'nm_refused_strict', 'mov_refused_strict',
                                  'mov_refused_strict_1', 'steal_tainted', 'steal_fresh')]
    for key in ('units', 'units_peak', 'blocks', 'blocks_peak', 'regions', 'regions_boot', 'tfree_units'):
        rows.append(('labelled ' + key, [None if not s or not s[1] else sum(z.get(key, 0) for z in s[1].values()) for s in S]))
    rows.append(('checks', [None if not s else ' '.join(sorted(set(c[1] + '=' + c[2] for c in s[3]))) for s in S]))
    H.table('containment, end of the suite (kernel counters)', rows, names)
    rows = []
    for tag in BIGTAGS:
        C = [r.get(tag + '.levels') for r in R]
        for k in ('unit64k', 'block2m', 'region1g'):
            rows.append(('%s: clean %s' % (tag, k), [None if not c else '%d / %d' % (c['levels'][k]['clean'], c['levels'][k]['total']) for c in C]))
        rows.append(('%s: non-movable pages / per tainted unit' % tag, [None if not c else '%d / %s' % (c.get('nm_pages'), c.get('pages_per_tainted_unit')) for c in C]))
    H.table('clean units per level by page_owner (census_levels.py)', rows, names)
    rows = []
    for tag in ('p5-before', 'p5-after-compact'):
        P = [r['probe'].get((tag, 'hugetlb')) for r in R]
        rows.append((tag + ': hugetlb 1G got/asked', ['%s/%s' % (h.get('hugetlb_1g_got_of_4'), h.get('hugetlb_1g_asked')) if h else None for h in P]))
        rows.append((tag + ': hugetlb 2M got/asked', ['%s/%s' % (h.get('hugetlb_2m_got_of_512'), h.get('hugetlb_2m_asked')) if h else None for h in P]))
        rows.append((tag + ': THP success', [r['probe'].get((tag, 'thp'), {}).get('thp_success') for r in R]))
    for k in ('thp_fault_alloc', 'thp_fault_fallback'):
        rows.append(('whole run: ' + k, [r['vmstat-end.txt'].get(k, 0) - r['vmstat-start.txt'].get(k, 0) if r['vmstat-end.txt'] else None for r in R]))
    H.table('probes and THP', rows, names)
    rows = []
    for k in ('allocstall_movable', 'pgscan_direct', 'pgsteal_kswapd', 'compact_stall', 'compact_fail', 'pgmigrate_success'):
        rows.append(('phase A: ' + k, [cost(d, 'pA-aged', k) - cost(d, 'p0-after-probe', k) if cost(d, 'pA-aged', k) is not None and cost(d, 'p0-after-probe', k) is not None else None for d in dirs]))
    for w in ('kswapd0', 'kcompactd0'):
        rows.append(('phase A: %s CPU s' % w, [round(kc(d, 'pA-aged', w) - kc(d, 'p0-after-probe', w), 1) if kc(d, 'pA-aged', w) is not None and kc(d, 'p0-after-probe', w) is not None else None for d in dirs]))
    for k in ('allocstall_movable', 'compact_stall', 'pgmigrate_success'):
        rows.append(('whole run: ' + k, [r['vmstat-end.txt'].get(k, 0) - r['vmstat-start.txt'].get(k, 0) if r['vmstat-end.txt'] else None for r in R]))
    rows.append(('loopback iperf3 Gbit/s', [iperf(d) for d in dirs]))
    H.table('cost (same batch only)', rows, names)


def cost(d, tag, k):
    p = os.path.join(d, 'snap', tag + '.cost.txt')
    if not os.path.exists(p): return None
    return H.vm(open(p).read()).get(k)


def kc(d, tag, w):
    p = os.path.join(d, 'snap', tag + '.cost.txt')
    if not os.path.exists(p): return None
    return H.kcpu(open(p).read()).get(w)


if __name__ == '__main__':
    if len(sys.argv) < 3 or sys.argv[1] not in ('extra', 'dry', 'big', 'l0fp'):
        sys.exit(__doc__)
    {'extra': extra, 'dry': dry, 'big': big, 'l0fp': l0fp}[sys.argv[1]](sys.argv[2:])
