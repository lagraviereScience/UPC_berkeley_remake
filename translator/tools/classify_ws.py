#!/usr/bin/env python3
"""Group -Wwrite-strings warnings by the function call (or initializer) that
receives the string literal.  Usage: classify_ws.py BUILDLOG OSPREY_DIR"""
import re, sys, os, collections
log, root = sys.argv[1], sys.argv[2]
bdir = os.path.join(root, 'build_ia64', 'x')  # objects are built 1 level below build_ia64
pat = re.compile(r'^(\S+?):(\d+):(\d+): warning: .*\[-Wwrite-strings\]')
seen = set(); groups = collections.Counter(); examples = {}
cache = {}
def lines(p):
    if p not in cache:
        try: cache[p] = open(p, errors='replace').read().split('\n')
        except OSError: cache[p] = []
    return cache[p]
for l in open(log, errors='replace'):
    m = pat.match(l)
    if not m: continue
    f, ln, col = m.group(1), int(m.group(2)), int(m.group(3))
    key = (os.path.normpath(f.replace('../','',f.count('../')-0) if False else f), ln, col)
    # resolve path: strip leading ../ and match below root
    rel = re.sub(r'^(\.\./)+', '', f)
    p = os.path.join(root, rel)
    if not os.path.exists(p): p = os.path.join(root, 'build_ia64', rel)
    if (p, ln, col) in seen: continue
    seen.add((p, ln, col))
    L = lines(p)
    # text before the literal, including up to 8 previous lines
    text = '\n'.join(L[max(0, ln-9):ln-1]) + '\n' + (L[ln-1][:col-1] if ln-1 < len(L) else '')
    depth = 0; name = None
    for i in range(len(text)-1, -1, -1):
        c = text[i]
        if c == ')': depth += 1
        elif c == '(':
            if depth == 0:
                mm = re.search(r'([A-Za-z_][A-Za-z_0-9:]*)\s*$', text[:i])
                name = 'call:' + (mm.group(1) if mm else '?'); break
            depth -= 1
        elif c in '{;' and depth == 0:
            if c == '{':
                mm = re.search(r'(\w[\w\s\*\[\]]*?)=\s*$', text[:i].split(';')[-1])
                name = 'init:' + (mm.group(1).strip().split()[-1] if mm else rel); break
            name = 'stmt:' + rel; break
        elif c == '=' and depth == 0 and text[i-1:i] not in '=!<>':
            mm = re.search(r'([\w\.\->\[\]]+)\s*$', text[:i])
            name = 'assign:' + (mm.group(1) if mm else '?'); break
    name = name or 'other:' + rel
    groups[name] += 1
    examples.setdefault(name, f'{rel}:{ln}')
for k, v in groups.most_common():
    print(f'{v:5d} {k:50s} {examples[k]}')
