#!/usr/bin/env python3
"""Per-candidate report of the 1 GiB hugetlb probe (run by probe_1g.sh; can be rerun on a saved trace; findings/13).

alloc_contig_frozen_pages() walks every zone of the zonelist (highest first) and, in each, every nr_pages-aligned range
the zone spans (1 GiB on the 8 GiB guest: ZONE_NORMAL regions 4..8, then ZONE_DMA regions 1..3).  A range is tried only
if pfn_range_valid_contig() — page_is_unmovable() on every page, under the zone lock — accepts it; then
alloc_contig_frozen_range() isolates it (start_isolate_page_range: page_is_unmovable again per pageblock), migrates
(__alloc_contig_migrate_range; -EBUSY there falls through) and tests (test_pages_isolated: every page must be a free
buddy).  hugetlb stops at the first failed attempt.  This script replays the kprobe trace into one row per candidate
and attempt: the stage reached, the return code, and the page that stopped it — for a page_is_unmovable() refusal the
pfn with the kernel's flags/refcount/mapping at that instant, for a test_pages_isolated failure the pfn it stopped at —
with that page's /proc/kpageflags now and its page_owner record (if still allocated).

Usage: probe_1g.py TRACE [--tag T] [--mode asis|drain|flush] [--asked N] [--got N] [--json OUT] [--no-owner] [--order 18]
"""
import sys, re, json, struct

ORDER = 18; args = sys.argv[1:]
opts = {'tag': '', 'mode': '', 'asked': None, 'got': None, 'json': None, 'memfree_kb': None, 'seconds': None}
trace = None; want_owner = True
i = 0
while i < len(args):
    a = args[i]
    if a == '--no-owner': want_owner = False
    elif a == '--order': ORDER = int(args[i + 1]); i += 1
    elif a.startswith('--'): opts[a[2:].replace('-', '_')] = args[i + 1]; i += 1
    else: trace = a
    i += 1
NR = 1 << ORDER; REG = 18

# ---- zones and their aligned candidates, in the order alloc_contig_frozen_pages visits them
zones = []; cur = None
for line in open('/proc/zoneinfo'):
    m = re.match(r'Node\s+(\d+), zone\s+(\w+)', line)
    if m: cur = {'node': int(m.group(1)), 'zone': m.group(2)}; zones.append(cur); continue
    m = re.match(r'\s+(spanned|present|managed)\s+(\d+)', line)
    if m and cur: cur[m.group(1)] = int(m.group(2)); continue
    m = re.match(r'\s+start_pfn:\s+(\d+)', line)
    if m and cur: cur['start_pfn'] = int(m.group(1))
cands = []
for z in reversed(zones):
    if not z.get('spanned'): continue
    s = z['start_pfn']; e = s + z['spanned']
    pfn = (s + NR - 1) // NR * NR
    while pfn + NR <= e:
        cands.append({'zone': z['zone'], 'start_pfn': pfn, 'end_pfn': pfn + NR, 'region': pfn >> REG, 'tries': [], 'allocated': False})
        pfn += NR
bycand = {c['start_pfn']: c for c in cands}
def cand_of(pfn):
    return bycand.get(pfn // NR * NR) if pfn is not None else None

# ---- the trace
ev = []
rx = re.compile(r'^\s*(\S+)\s+\[(\d+)\]\s+\S+\s+([\d.]+): (\w+): (.*)$')
for line in open(trace, errors='replace'):
    if line.startswith('#'): continue
    m = rx.match(line)
    if not m: continue
    kv = {}
    for k, v in re.findall(r'(\w+)=(\S+)', m.group(5)):
        try: kv[k] = int(v, 0)
        except ValueError: kv[k] = v
    ev.append((m.group(4), float(m.group(3)), int(m.group(2)), kv))
vmemmap = None     # set_migratetype_isolate(pfn_to_page(pfn), mode, pfn, ...) gives (page, pfn) pairs
for name, t, cpu, kv in ev:
    if name == 'smi_e' and 'page' in kv and 'pfn' in kv:
        vmemmap = kv['page'] - kv['pfn'] * 64; break
def page2pfn(p):
    return (p - vmemmap) // 64 if (vmemmap is not None and p) else None
if vmemmap is None and opts.get('vmemmap'): vmemmap = int(opts['vmemmap'], 0)   # from an earlier pass of this boot (probe_1g.sh): the base is fixed without KASLR

# ---- replay.  One hugetlb attempt = acfp_e ... acfp_r.  Inside it the candidates are scanned in order; a piu_r hit
# (ret != 0) in a candidate without an open try is the pfn_range_valid_contig refusal of a new try; acfr_e opens a try
# that then collects sipr/imr/mp/test_pages_isolated events until acfr_r.
attempts = []; att = None; cur = None; stray = []
def new_try(c, stage):
    tr = {'attempt': len(attempts), 'stage': stage, 'ret': None}
    c['tries'].append(tr); return tr
for name, t, cpu, kv in ev:
    if name == 'acfp_e':
        att = {'nr': kv.get('nr'), 'gfp': kv.get('gfp'), 't0': t, 'cands_tried': []}; attempts.append(att); cur = None
    elif name == 'acfp_r':
        if att: att['result_page'] = kv.get('page'); att['result_pfn'] = page2pfn(kv.get('page')); att['t1'] = t
        cur = None
    elif name == 'acfr_e':
        c = cand_of(kv.get('start'))
        if c is None: continue
        cur = (c, new_try(c, 'alloc_contig_range'))
        if att is not None: att['cands_tried'].append(c['start_pfn'])
    elif name == 'acfr_r':
        if cur:
            c, tr = cur; tr['ret'] = kv.get('ret')
            if tr['ret'] == 0: tr['stage'] = 'allocated'; c['allocated'] = True
            cur = None
    elif name == 'sipr_e':
        if cur: cur[1]['stage'] = 'isolate'
    elif name == 'sipr_r':
        if cur:
            cur[1]['isolate_ret'] = kv.get('ret')
            if kv.get('ret') == 0: cur[1]['stage'] = 'migrate'
    elif name == 'imr_r':
        if cur: cur[1].setdefault('isolate_migratepages_rets', []).append(kv.get('ret'))
    elif name == 'mp_r':
        if cur: cur[1].setdefault('migrate_pages_rets', []).append(kv.get('ret'))
    elif name == 'test_pages_isolated':
        c = cand_of(kv.get('start_pfn'))
        if c is None or not c['tries']: continue
        tr = c['tries'][-1]; tr['stage'] = 'test_pages_isolated'; tr['test_pages_isolated'] = kv
        if kv.get('ret') != 'success' and kv.get('fin_pfn') is not None:
            tr['stopped_by'] = {'pfn': kv['fin_pfn'], 'how': 'test_pages_isolated: not a free buddy after isolation + migration'}
    elif name == 'piu_r':
        pfn = page2pfn(kv.get('page', 0))
        rec = {'t': t, 'pfn': pfn, 'page': kv.get('page'), 'flags': kv.get('flags'), 'refcount': kv.get('refc'), 'mapping': kv.get('mapping'),
               'how': 'page_is_unmovable'}
        c = cand_of(pfn)
        if c is None: stray.append(rec); continue
        if cur and cur[0] is c:
            cur[1].setdefault('stopped_by', rec); cur[1]['how'] = 'isolate: page_is_unmovable in has_unmovable_pages'
        else:
            open_try = c['tries'][-1] if c['tries'] and c['tries'][-1]['attempt'] == len(attempts) and c['tries'][-1]['stage'] == 'pfn_range_valid_contig' else None
            if open_try is None:
                tr = new_try(c, 'pfn_range_valid_contig'); tr['stopped_by'] = rec
            else:
                open_try.setdefault('more_hits', 0); open_try['more_hits'] += 1

# ---- describe the stopping pages: kernel flags, kpageflags now, page_owner
PF = {0: 'locked', 1: 'writeback', 2: 'referenced', 3: 'uptodate', 4: 'dirty', 5: 'lru', 6: 'head', 7: 'waiters', 8: 'active', 9: 'workingset',
      10: 'owner_priv_1', 11: 'owner_2', 12: 'arch_1', 13: 'reserved', 14: 'private', 15: 'private_2', 16: 'reclaim', 17: 'swapbacked',
      18: 'unevictable', 19: 'dropbehind', 20: 'mlocked', 21: 'hwpoison', 22: 'young', 23: 'idle', 24: 'arch_2', 25: 'arch_3'}   # v7.3 enum pageflags
KPF = {0: 'LOCKED', 1: 'ERROR', 2: 'REFERENCED', 3: 'UPTODATE', 4: 'DIRTY', 5: 'LRU', 6: 'ACTIVE', 7: 'SLAB', 8: 'WRITEBACK', 9: 'RECLAIM', 10: 'BUDDY',
       11: 'MMAP', 12: 'ANON', 13: 'SWAPCACHE', 14: 'SWAPBACKED', 15: 'COMPOUND_HEAD', 16: 'COMPOUND_TAIL', 17: 'HUGE', 18: 'UNEVICTABLE', 19: 'HWPOISON',
       20: 'NOPAGE', 21: 'KSM', 22: 'THP', 23: 'OFFLINE', 24: 'ZERO_PAGE', 25: 'IDLE', 26: 'PGTABLE', 32: 'RESERVED', 33: 'MLOCKED', 34: 'MAPPEDTODISK',
       35: 'PRIVATE', 36: 'PRIVATE_2', 37: 'OWNER_PRIVATE', 38: 'ARCH', 39: 'UNCACHED', 40: 'SOFTDIRTY', 41: 'ARCH_2', 42: 'ARCH_3'}
def pf_names(fl):
    return [PF.get(b, 'bit%d' % b) for b in range(0, 26) if fl >> b & 1]   # low bits of page->flags: enum pageflags; section/node/zone above
def kpf_now(pfn):
    try:
        with open('/proc/kpageflags', 'rb') as f, open('/proc/kpagecount', 'rb') as g:
            f.seek(pfn * 8); fl = struct.unpack('<Q', f.read(8))[0]; g.seek(pfn * 8); mc = struct.unpack('<q', g.read(8))[0]
        return {'kpageflags': [KPF.get(b, 'bit%d' % b) for b in range(64) if fl >> b & 1], 'mapcount': mc}
    except OSError as e:
        return {'kpageflags': ['n/a'], 'mapcount': None, 'err': str(e)}
need = set()
for c in cands:
    for tr in c['tries']:
        if tr.get('stopped_by') and tr['stopped_by'].get('pfn') is not None: need.add(tr['stopped_by']['pfn'])
owner = {}
if want_owner and need:
    rec = []
    def flush(rec):
        if len(rec) < 2: return
        m = re.match(r'Page allocated via order (\d+), mask (\S+)', rec[0]); m2 = re.match(r'PFN 0x([0-9a-f]+) type (\w+) Block (\d+) type (\w+)', rec[1])
        if not (m and m2): return
        head = int(m2.group(1), 16); n = 1 << int(m.group(1))
        for p in need:
            if head <= p < head + n:
                frames = [l.strip() for l in rec[2:] if l.startswith(' ') and '+0x' in l][:5]
                owner[p] = {'order': int(m.group(1)), 'mask': m.group(2), 'gfp_type': m2.group(2), 'block_type': m2.group(4), 'frames': frames,
                            'migrated': any(l.startswith('Page has been migrated') for l in rec[2:])}
    try:
        for line in open('/sys/kernel/debug/page_owner', errors='replace'):
            if line.strip() == '': flush(rec); rec = []
            else: rec.append(line.rstrip('\n'))
        flush(rec)
    except OSError as e:
        owner = {}
for c in cands:
    for tr in c['tries']:
        r = tr.get('stopped_by')
        if not r or r.get('pfn') is None: continue
        r['now'] = kpf_now(r['pfn']); r['page_owner'] = owner.get(r['pfn'])
        if r['how'] == 'page_is_unmovable':
            fl = r.get('flags') or 0; r['flag_names'] = pf_names(fl); anon = (r.get('mapping') or 0) & 1
            if fl >> 13 & 1: why = 'PageReserved'
            elif fl >> 6 & 1 and not fl >> 5 & 1: why = 'compound page not on LRU (not hugetlb)'
            elif (r.get('refcount') or 0) > 0 and not fl >> 5 & 1:
                why = '%s page, refcount %d, not on LRU, no movable_ops' % ('anon' if anon else 'file/kernel', r['refcount'])
            else: why = 'see flags'
            r['why'] = why
        else:
            r['why'] = r['how']

# ---- output
def last_stage(c):
    if c['allocated']: return 'allocated'
    return c['tries'][-1]['stage'] if c['tries'] else 'not reached'
summary = {'candidates': len(cands), 'allocated': sum(1 for c in cands if c['allocated']),
           'refused_valid_contig': sum(1 for c in cands if last_stage(c) == 'pfn_range_valid_contig'),
           'failed_isolate': sum(1 for c in cands if last_stage(c) == 'isolate'),
           'failed_migrate': sum(1 for c in cands if last_stage(c) == 'migrate'),
           'failed_test_isolated': sum(1 for c in cands if last_stage(c) == 'test_pages_isolated'),
           'not_reached': sum(1 for c in cands if last_stage(c) == 'not reached'),
           'stop_classes': {}}
for c in cands:
    for tr in c['tries']:
        r = tr.get('stopped_by')
        if r: summary['stop_classes'][r.get('why', '?')] = summary['stop_classes'].get(r.get('why', '?'), 0) + 1
res = {'tag': opts['tag'], 'mode': opts['mode'], 'asked': int(opts['asked']) if opts['asked'] else None,
       'got': int(opts['got']) if opts['got'] not in (None, 'na', '') else opts['got'], 'order': ORDER, 'vmemmap': vmemmap,
       'memfree_kb': int(opts['memfree_kb']) if opts['memfree_kb'] else None, 'seconds': float(opts['seconds']) if opts['seconds'] else None,
       'attempts': attempts, 'candidates': cands, 'summary': summary}
if opts['json']: json.dump(res, open(opts['json'], 'w'), indent=1)
s = summary
print('candidates %d: allocated %d, last refused by pfn_range_valid_contig %d, isolation failed %d, migration failed %d, test_pages_isolated failed %d, not reached %d; hugetlb attempts %d; got %s of %s (%s)%s' % (
    s['candidates'], s['allocated'], s['refused_valid_contig'], s['failed_isolate'], s['failed_migrate'], s['failed_test_isolated'], s['not_reached'],
    len(attempts), res['got'], res['asked'], opts['mode'] or 'asis', '' if vmemmap is not None else ' (no vmemmap calibration: no isolation happened, refusing pfns unknown)'))
print('zone   reg start_pfn att stage                  ret  stopping page')
for c in cands:
    if not c['tries']:
        print('%-6s %-3d 0x%07x -   %-22s -' % (c['zone'], c['region'], c['start_pfn'], 'not reached')); continue
    for tr in c['tries']:
        r = tr.get('stopped_by'); desc = ''
        if r and r.get('pfn') is not None:
            po = r.get('page_owner'); pos = ''
            if po: pos = '; owner: order %d %s %s: %s' % (po['order'], po['gfp_type'], po['mask'], ' < '.join(f.split('+')[0] for f in po['frames'][:4]))
            elif want_owner: pos = '; owner: none (freed since, or never recorded)'
            kern = ''
            if r['how'] == 'page_is_unmovable':
                kern = ' kernel: flags [%s] refcount %s mapping 0x%x;' % (' '.join(r.get('flag_names', [])), r.get('refcount'), r.get('mapping') or 0)
            now = r.get('now', {})
            desc = 'pfn 0x%x (block %d): %s;%s now: [%s] mapcount %s%s' % (r['pfn'], r['pfn'] >> 9, r.get('why'), kern, ' '.join(now.get('kpageflags', [])), now.get('mapcount'), pos)
        elif r:
            desc = 'page 0x%x (pfn unknown): flags 0x%x refcount %s' % (r.get('page') or 0, r.get('flags') or 0, r.get('refcount'))
        extra = []
        if tr.get('isolate_ret') is not None: extra.append('isolate=%d' % tr['isolate_ret'])
        if tr.get('migrate_pages_rets'): extra.append('migrate_pages=%s' % tr['migrate_pages_rets'][:8])
        if tr.get('test_pages_isolated'): extra.append('tpi=%s' % tr['test_pages_isolated'].get('ret'))
        if tr.get('more_hits'): extra.append('+%d more refusals' % tr['more_hits'])
        print('%-6s %-3d 0x%07x %-3d %-22s %-4s %s%s' % (c['zone'], c['region'], c['start_pfn'], tr['attempt'], tr['stage'], tr['ret'] if tr['ret'] is not None else '-',
                                                      desc, (' [' + ' '.join(extra) + ']') if extra else ''))
if stray: print('page_is_unmovable refusals outside any candidate: %d (first pfn %s)' % (len(stray), stray[0].get('pfn')))
