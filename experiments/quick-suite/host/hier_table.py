#!/usr/bin/env python3
"""hier_table.py — tables of the two-level prototype runs (findings/33).

  hier_table.py fastpath DIR...          DIR = results/hier-fastpath/<guest>   (guest/fastpath_bench.sh)
  hier_table.py runs [NAME=]ARM/runN ...  result dirs of guest/suite_hier.sh, same batch (NAME = column title)

`runs` prints, per arm, at the end of phase A (the last age sample) and at the end of the suite (snap p5-after-compact):
units opened per level (the kernel's claim counters), labelled units per level (current / peak / boot), clean units per
level by page_owner (guest/census_levels.py), both error terms per level, the gate and pcp counters, 2 MiB THP success
(churn-time sampler and the final probe) and the requester cost (vmstat deltas over the run, kswapd / kcompactd CPU).
Run with python3 -I.
"""
import json, os, re, statistics, sys


def steer_of(text):
    """debugfs steer block -> (counters dict, per-zone 'levels:' dicts, per-zone mid_fill dicts, checks)"""
    c, lv, mf, chk = {}, {}, {}, []
    for ln in text.splitlines():
        t = ln.split()
        if len(t) == 2 and re.fullmatch(r'-?\d+', t[1]):
            c[t[0]] = int(t[1])
        elif len(t) > 3 and t[0] == 'zone' and t[2] == 'levels:':
            d = {}; cur = None; i = 3
            while i < len(t):
                if t[i] in ('units', 'blocks', 'regions'):
                    cur = t[i]; d[cur] = int(t[i + 1]); i += 2
                elif t[i] in ('peak', 'boot'):
                    d[cur + '_' + t[i]] = int(t[i + 1]); i += 2
                elif t[i] == 'tfree_units':
                    d['tfree_units'] = int(t[i + 1]); i += 2
                else:
                    i += 1
            lv[t[1]] = d
        elif len(t) > 3 and t[0] == 'zone' and t[2] == 'mid_fill:':
            mf[t[1]] = ' '.join(t[3:])
        elif len(t) > 3 and t[0] == 'zone' and t[2] in ('mid_check', 'index_check'):
            chk.append((t[1], t[2], t[3]))
    return c, lv, mf, chk


def section(text, name):
    m = re.search(r'(?ms)^## ' + re.escape(name) + r'\n(.*?)(?=^## |\Z)', text)
    return m.group(1) if m else ''


def vm(text):
    return {a: int(b) for a, b in (ln.split()[:2] for ln in text.splitlines() if len(ln.split()) >= 2 and ln.split()[1].isdigit())}


def census(js):
    try:
        return json.loads(js)
    except Exception:
        return None


def load_run(d):
    r = {'dir': d}
    age = sorted(f for f in os.listdir(os.path.join(d, 'age')) if f.startswith('sample-')) if os.path.isdir(os.path.join(d, 'age')) else []
    r['samples'] = []
    for f in age:
        t = open(os.path.join(d, 'age', f)).read()
        s = {'steer': steer_of(section(t, 'steer')), 'vm': vm(section(t, 'vmstat')), 'levels': census(section(t, 'levels').strip()),
             'kcost': section(t, 'kcost')}
        m = re.search(r'with page_owner non-movable pages: (\d+) ; of (\d+)', t)
        s['po_regions'] = (int(m.group(1)), int(m.group(2))) if m else None
        r['samples'].append(s)
    for tag in ('p0-boot', 'pA-aged', 'p5-after-compact'):
        p = os.path.join(d, 'snap', tag + '.txt')
        if os.path.exists(p):
            t = open(p).read()
            r[tag] = steer_of(section(t, 'steer'))
        p = os.path.join(d, 'snap', tag + '.levels.json')
        r[tag + '.levels'] = census(open(p).read()) if os.path.exists(p) else None
        p = os.path.join(d, 'snap', tag + '.cost.txt')
        r[tag + '.cost'] = open(p).read() if os.path.exists(p) else ''
    for nm in ('vmstat-start.txt', 'vmstat-end.txt'):
        p = os.path.join(d, nm)
        r[nm] = vm(open(p).read()) if os.path.exists(p) else {}
    lat = []
    p = os.path.join(d, 'age', 'thp_lat.txt')
    if os.path.exists(p):
        for ln in open(p):
            m = re.search(r'thp_alloc_d=(\d+) thp_fallback_d=(\d+) (\{.*\})', ln)
            if m:
                j = json.loads(m.group(3)); j['alloc_d'] = int(m.group(1)); j['fb_d'] = int(m.group(2)); lat.append(j)
    r['lat'] = lat
    r['probe'] = {}
    for tag in ('p0-boot', 'p5-before', 'p5-after-compact'):
        for kind in ('thp', 'hugetlb'):
            p = os.path.join(d, 'probe', '%s.%s.json' % (tag, kind))
            if os.path.exists(p):
                try:
                    r['probe'][(tag, kind)] = json.loads(open(p).read())
                except Exception:
                    pass
    r['done'] = os.path.exists(os.path.join(d, 'DONE'))
    return r


def kcpu(text):
    out = {}
    for ln in text.splitlines():
        t = ln.split()
        if len(t) >= 5 and t[1] == 'schedstat':
            out[t[0]] = int(t[2]) / 1e9
    return out


LV1 = ['claim_tainted_1', 'claim_fresh_1', 'walk_miss_1', 'fresh_reserve_miss_1', 'nm_refused_strict_1', 'mov_refused_strict_1',
       'mov_claimback_refused_1', 'mov_deferred_1', 'viol_1']
LV2 = ['claim_tainted', 'claim_fresh', 'claim_fresh_forced', 'walk_miss', 'fresh_reserve_miss', 'mov_breach', 'nm_refused_strict',
       'mov_refused_strict', 'viol_2']
GATE = ['relabel_ok_1', 'relabel_refused_1', 'relabel_ok_2', 'relabel_refused_2', 'relabel_ungated', 'merge_taint_refused',
        'merge_cleared', 'pcp_stale_nm', 'pcp_stale_mov', 'nm_partial_mixed', 'mov_frag_nm', 'open_ungated_1', 'scan1_cap',
        'wm1_runs', 'wm1_units', 'wm1_noprogress']
COST = ['allocstall_movable', 'allocstall_normal', 'pgscan_direct', 'pgsteal_direct', 'pgscan_kswapd', 'pgsteal_kswapd',
        'compact_stall', 'compact_fail', 'compact_success', 'pgmigrate_success', 'thp_fault_alloc', 'thp_fault_fallback', 'oom_kill']


def table(title, rows, names):
    print('\n### ' + title + '\n')
    print('| | ' + ' | '.join(names) + ' |')
    print('|---|' + '---:|' * len(names))
    for label, vals in rows:
        print('| ' + label + ' | ' + ' | '.join('' if v is None else str(v) for v in vals) + ' |')


def runs(dirs):
    names = [d.rsplit('=', 1)[0] if '=' in d else os.path.basename(os.path.dirname(os.path.normpath(d))) for d in dirs]
    dirs = [d.rsplit('=', 1)[-1] for d in dirs]
    R = [load_run(d) for d in dirs]
    print('arms: ' + ', '.join('%s (%s%s)' % (n, r['dir'], '' if r['done'] else ', NOT DONE') for n, r in zip(names, R)))
    for where, get in (('end of phase A (last churn sample)', lambda r: r['samples'][-1]['steer'] if r['samples'] else None),
                       ('end of the suite (p5-after-compact)', lambda r: r.get('p5-after-compact'))):
        S = [get(r) for r in R]
        if not any(S):
            continue
        cnt = lambda k: [None if not s else s[0].get(k) for s in S]
        table('level 1 (64 KiB units in 2 MiB blocks) — ' + where, [(k, cnt(k)) for k in LV1], names)
        table('level 2 (2 MiB blocks in 1 GiB regions) — ' + where, [(k, cnt(k)) for k in LV2], names)
        table('gate, merge rule, pcp — ' + where, [(k, cnt(k)) for k in GATE], names)
        rows = []
        for key in ('units', 'units_peak', 'units_boot', 'blocks', 'blocks_peak', 'blocks_boot', 'regions', 'regions_peak', 'regions_boot',
                    'tfree_units'):
            rows.append(('labelled ' + key, [None if not s or not s[1] else sum(z.get(key, 0) for z in s[1].values()) for s in S]))
        table('labelled units per level, all zones — ' + where, rows, names)
        rows = [('checks', [None if not s else ' '.join(sorted(set(c[1] + '=' + c[2] for c in s[3]))) for s in S])]
        for z in sorted(set(k for s in S if s for k in s[2])):
            rows.append(('mid_fill ' + z, [None if not s else s[2].get(z) for s in S]))
        table('consistency and fill — ' + where, rows, names)
    # census by page_owner
    rows = []
    for label, get in (('boot', lambda r: r.get('p0-boot.levels')), ('end of phase A', lambda r: r['samples'][-1]['levels'] if r['samples'] else None),
                       ('pA-aged', lambda r: r.get('pA-aged.levels')), ('end of suite', lambda r: r.get('p5-after-compact.levels'))):
        C = [get(r) for r in R]
        for k in ('unit64k', 'block2m', 'region1g'):
            rows.append(('%s: clean %s' % (label, k), [None if not c else '%d / %d' % (c['levels'][k]['clean'], c['levels'][k]['total']) for c in C]))
        rows.append(('%s: non-movable pages' % label, [None if not c else c.get('nm_pages') for c in C]))
        rows.append(('%s: pages per tainted unit' % label, [None if not c else c.get('pages_per_tainted_unit') for c in C]))
        rows.append(('%s: units per tainted block' % label, [None if not c else c.get('units_per_tainted_block') for c in C]))
    table('clean units per level by page_owner (census_levels.py)', rows, names)
    rows = [('min over churn samples: clean block2m', [min((s['levels']['levels']['block2m']['clean'] for s in r['samples'] if s['levels']), default=None) for r in R]),
            ('min over churn samples: clean region1g', [min((s['levels']['levels']['region1g']['clean'] for s in r['samples'] if s['levels']), default=None) for r in R]),
            ('max over churn samples: non-movable pages', [max((s['levels'].get('nm_pages', 0) for s in r['samples'] if s['levels']), default=None) for r in R])]
    table('worst churn sample', rows, names)
    # THP
    rows = []
    rows.append(('churn sampler: samples', [len(r['lat']) or None for r in R]))
    rows.append(('churn sampler: THP success mean', [round(statistics.mean(j['thp_success'] for j in r['lat']), 4) if r['lat'] else None for r in R]))
    rows.append(('churn sampler: THP success min', [min(j['thp_success'] for j in r['lat']) if r['lat'] else None for r in R]))
    rows.append(('churn sampler: fault p50 median (us)', [round(statistics.median(j['fault_ns_p50'] for j in r['lat']) / 1e3, 1) if r['lat'] else None for r in R]))
    rows.append(('churn sampler: fault p99 median (us)', [round(statistics.median(j['fault_ns_p99'] for j in r['lat']) / 1e3, 1) if r['lat'] else None for r in R]))
    rows.append(('churn sampler: fault p99 max (us)', [round(max(j['fault_ns_p99'] for j in r['lat']) / 1e3, 1) if r['lat'] else None for r in R]))
    for tag in ('p5-before', 'p5-after-compact'):
        rows.append((tag + ': THP success', [r['probe'].get((tag, 'thp'), {}).get('thp_success') for r in R]))
        rows.append((tag + ': hugetlb 2M got/asked', ['%s/%s' % (h.get('hugetlb_2m_got_of_512'), h.get('hugetlb_2m_asked')) if h else None
                                                      for h in (r['probe'].get((tag, 'hugetlb')) for r in R)]))
        rows.append((tag + ': hugetlb 1G got/asked', ['%s/%s' % (h.get('hugetlb_1g_got_of_4'), h.get('hugetlb_1g_asked')) if h else None
                                                      for h in (r['probe'].get((tag, 'hugetlb')) for r in R)]))
    rows.append(('whole run: thp_fault_alloc', [r['vmstat-end.txt'].get('thp_fault_alloc', 0) - r['vmstat-start.txt'].get('thp_fault_alloc', 0) if r['vmstat-end.txt'] else None for r in R]))
    rows.append(('whole run: thp_fault_fallback', [r['vmstat-end.txt'].get('thp_fault_fallback', 0) - r['vmstat-start.txt'].get('thp_fault_fallback', 0) if r['vmstat-end.txt'] else None for r in R]))
    table('2 MiB THP and the 1 GiB probe', rows, names)
    # cost over phase A (last sample's cumulative vmstat) and whole run
    rows = []
    for k in COST:
        rows.append(('phase A: ' + k, [r['samples'][-1]['vm'].get(k) if r['samples'] else None for r in R]))
    for w in ('kswapd0', 'kcompactd0'):
        rows.append(('phase A: %s CPU s' % w, [round(kcpu(r['samples'][-1]['kcost']).get(w, 0), 1) if r['samples'] else None for r in R]))
    for k in ('allocstall_movable', 'pgscan_direct', 'pgsteal_direct', 'compact_stall', 'pgmigrate_success'):
        rows.append(('whole run: ' + k, [r['vmstat-end.txt'].get(k, 0) - r['vmstat-start.txt'].get(k, 0) if r['vmstat-end.txt'] else None for r in R]))
    table('requester and background cost (same batch only)', rows, names)


def fastpath(dirs):
    data = {}
    for d in dirs:
        g = os.path.basename(os.path.normpath(d)).split('-pass')[0]
        for ln in open(os.path.join(d, 'fastpath.jsonl')):
            j = json.loads(ln)
            key = (g, j['cfg'])
            if j['bench'] == 'anon':
                data.setdefault(key, {}).setdefault('anon%d' % j['threads'], []).append(j['pages_per_s'])
            else:
                data.setdefault(key, {}).setdefault('create', []).append(j['create_per_s'])
                data[key].setdefault('unlink', []).append(j['unlink_per_s'])
    cols = ['anon1', 'anon8', 'create', 'unlink']
    print('| guest / config | n | ' + ' | '.join(c + ' median (min–max)' for c in cols) + ' |')
    print('|---|---:|' + '---:|' * len(cols))
    med = {}
    for key in sorted(data):
        row = []
        for c in cols:
            v = data[key].get(c, [])
            med[(key, c)] = statistics.median(v) if v else None
            row.append('%d (%d–%d)' % (statistics.median(v), min(v), max(v)) if v else '')
        print('| %s %s | %d | %s |' % (key[0], key[1], len(data[key].get('anon1', [])), ' | '.join(row)))
    base = [k for k in data if k[1] == 'v2']
    if base:
        b = base[0]
        print('\n| against %s %s | ' % b + ' | '.join(cols) + ' |')
        print('|---|' + '---:|' * len(cols))
        for key in sorted(data):
            if key == b:
                continue
            print('| %s %s | ' % key + ' | '.join('%+.1f %%' % (100.0 * (med[(key, c)] / med[(b, c)] - 1)) if med[(key, c)] and med[(b, c)] else '' for c in cols) + ' |')


if __name__ == '__main__':
    if len(sys.argv) < 3 or sys.argv[1] not in ('fastpath', 'runs'):
        sys.exit(__doc__)
    (fastpath if sys.argv[1] == 'fastpath' else runs)(sys.argv[2:])
