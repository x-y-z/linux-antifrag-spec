#!/usr/bin/env python3
"""Zone geometry in 1 GiB regions (pfn >> 18) from /proc/zoneinfo, one line per populated zone, for the readers of findings/19:
geom zone <name> node <n> start_pfn <s> spanned <n> present <n> managed <n> first_region <r0> last_region <r1>"""
import re
zones = []; cur = None
for line in open('/proc/zoneinfo'):
    m = re.match(r'Node\s+(\d+), zone\s+(\w+)', line)
    if m: cur = {'node': int(m.group(1)), 'zone': m.group(2)}; zones.append(cur); continue
    m = re.match(r'\s+(spanned|present|managed)\s+(\d+)', line)
    if m and cur: cur[m.group(1)] = int(m.group(2)); continue
    m = re.match(r'\s+start_pfn:\s+(\d+)', line)
    if m and cur: cur['start_pfn'] = int(m.group(1))
for z in zones:
    if not z.get('spanned'): continue
    s = z['start_pfn']; e = s + z['spanned']
    print('geom zone %s node %d start_pfn %d spanned %d present %d managed %d first_region %d last_region %d' % (
        z['zone'], z['node'], s, z['spanned'], z['present'], z['managed'], s >> 18, (e - 1) >> 18))
