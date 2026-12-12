"""pbsize.py — the kernel's pageblock order of a run, from the run's own record (2026-12-11, findings/36 §1).

Every snapshot text (snap/<tag>.txt) carries /proc/pagetypeinfo, whose header says `Page block order: N`. Readers that
take a count of "blocks" from a file written by a guest reader must know which unit that reader used:

  * snap/<tag>.po.json written since 2026-12-11 has `pageblock_order`, `blocks` = 2 MiB blocks by pfn, `pageblocks` =
    the kernel's own, `regions_1g` by pfn — right on every kernel;
  * an older po.json on a kernel whose pageblock is not 2 MiB (`hier`, `basepb4`, `steer10rdpb4`) has `blocks` = kernel
    pageblocks and a meaningless `regions_1g` (block number >> 9). po_fixed() replaces both from the per-level census
    (snap/<tag>.levels.json, guest/census_levels.py: pfn arithmetic) when the run has one, else sets them to None.
"""
import glob, json, os, re


def run_pb_order(run):
    """pageblock order of the kernel the run booted, or 9 when the run has no record of it"""
    for p in [os.path.join(run, 'snap', 'p0-boot.txt')] + sorted(glob.glob(os.path.join(run, 'snap', '*.txt')))[:3]:
        try:
            m = re.search(r'Page block order:\s*(\d+)', open(p, errors='replace').read(200000))
        except OSError:
            continue
        if m:
            return int(m.group(1))
    return 9


def po_fixed(po, run, tag):
    """po.json dict with `blocks` (2 MiB) and `regions_1g` right for the run's pageblock size; adds `pageblock_order`"""
    if not po or 'pageblock_order' in po:
        return po
    o = run_pb_order(run)
    po = dict(po); po['pageblock_order'] = o
    if o == 9:
        return po
    try:
        lv = json.load(open(os.path.join(run, 'snap', tag + '.levels.json')))['levels']
    except (OSError, ValueError, KeyError):
        lv = None
    for k in ('nonmovable_alloc', 'nonmovable_alloc_excl_migrated'):
        if k not in po:
            continue
        d = dict(po[k]); d['pageblocks'] = d.get('blocks')
        # the census excludes migrated records, i.e. it is the excl_migrated view; the including view has no pfn record
        d['blocks'] = lv['block2m']['po_tainted'] if lv and k.endswith('excl_migrated') else None
        d['regions_1g'] = lv['region1g']['po_tainted'] if lv and k.endswith('excl_migrated') else None
        po[k] = d
    return po
