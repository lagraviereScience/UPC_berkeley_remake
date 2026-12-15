#!/usr/bin/env python3
"""Audit helper: re-run every C/C++ compile command of a BUPC build log with
all -Wno-* flags removed (output to /dev/null) and report what those
upstream suppressions would otherwise print.
Usage: audit_wno.py BUILDLOG [JOBS]"""
import re, sys, shlex, subprocess, collections, concurrent.futures as cf
log = sys.argv[1]; jobs = int(sys.argv[2]) if len(sys.argv) > 2 else 16
cwd = None; cmds = []
raw = open(log, errors='replace').read().replace('\\\n', ' ').split('\n')
for line in raw:
    m = re.match(r"make\[\d+\]: Entering directory '(.*)'", line)
    if m: cwd = m.group(1); continue
    s = line.strip()
    if re.match(r'^(\S*/)?(gcc|g\+\+|cc|c\+\+)\s', s) and cwd and ('-c' in s.split()):
        cmds.append((cwd, s))
def run(item):
    d, s = item
    a = [x for x in shlex.split(s) if not x.startswith('-Wno-')]
    if '-o' in a:
        i = a.index('-o'); a[i+1] = '/dev/null'
    else:
        a += ['-o', '/dev/null']
    p = subprocess.run(a, cwd=d, capture_output=True, text=True)
    return p.stderr
warns = collections.Counter(); uniq = set()
with cf.ThreadPoolExecutor(jobs) as ex:
    for err in ex.map(run, cmds):
        for l in err.splitlines():
            m = re.search(r'^(\S+:\d+:\d+): warning: .*\[(-W[^\]]+)\]', l)
            if m and (m.group(1), m.group(2)) not in uniq:
                uniq.add((m.group(1), m.group(2))); warns[m.group(2)] += 1
print(f'{len(cmds)} compile commands re-run without -Wno-*')
print(f'{len(uniq)} unique warning sites')
for k, v in warns.most_common(): print(f'{v:6d} {k}')
