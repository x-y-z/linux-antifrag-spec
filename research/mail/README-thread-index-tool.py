#!/usr/bin/env python3
# usage: idx.py <dumpfile> [n [maxlines]]  -> index of messages, or body of message n
import sys, re
path = sys.argv[1]
msgs = []
cur = None
hdr = re.compile(r'^(\d+)\. (.+?) - (.*)$')
with open(path, errors='replace') as f:
    for line in f:
        line = line.rstrip('\n')
        m = hdr.match(line)
        if m and not cur or (m and cur is not None and cur.get('inbody') and line and not line.startswith(' ')):
            cur = {'n': int(m.group(1)), 'date': m.group(2), 'subj': m.group(3), 'from': '', 'mid': '', 'irt': '', 'body': [], 'inbody': False}
            msgs.append(cur); continue
        if cur is None: continue
        s = line.strip()
        if not cur['inbody']:
            if s.startswith('From:'): cur['from'] = s[5:].strip()
            elif s.startswith('Message-ID:'): cur['mid'] = s[11:].strip()
            elif s.startswith('In-Reply-To:'): cur['irt'] = s[12:].strip()
            elif s.startswith('--- Message Body ---'): cur['inbody'] = True
        else:
            cur['body'].append(line[3:] if line.startswith('   ') else line)
if len(sys.argv) == 2:
    for m in msgs:
        print(f"{m['n']:3d} | {m['date'][:22]:22s} | {m['from'][:38]:38s} | {len(m['body']):5d}L | {m['subj'][:90]} | {m['mid']}")
else:
    cm = False
    args = sys.argv[2:]
    if args and args[0] == 'cm':
        cm = True; args = args[1:]
    for a in args:
        n = int(a)
        m = [x for x in msgs if x['n'] == n][0]
        print(f"### {m['n']} {m['date']} {m['from']}\n### {m['subj']}\n### {m['mid']} irt {m['irt']}\n")
        body = m['body']
        if cm:
            out = []
            for l in body:
                if l.startswith('diff --git') or l.startswith('--- a/') or l.startswith('--- End Message'): break
                out.append(l)
            body = out
        print('\n'.join(body)); print()
