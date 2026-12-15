#!/usr/bin/env python3
"""Dev helper used while porting the Open64-based UPC translator to GCC 14.

Reads a build log, finds every -Wwrite-strings warning that comes from passing a
string literal as a function argument, and const-qualifies the matching
`char *` parameter (same position) in every declaration/definition of that
function found in the source tree.  Only parameters spelled exactly
`char *name` (optionally with a default value) are changed, so casts inside
call sites are never touched.

Also understands the "initializing argument N of 'f(...)'" notes that follow
"invalid conversion from 'const char*' to 'char*'" errors, so it can be re-run
to propagate const through call chains.

Usage: constify_params.py BUILDLOG OSPREY_DIR [--apply] [--only f1,f2]
"""
import os
import re
import sys
import collections

log, root = sys.argv[1], sys.argv[2]
apply = '--apply' in sys.argv
only = None
if '--only' in sys.argv:
    only = set(sys.argv[sys.argv.index('--only') + 1].split(','))
skip = set()
if '--skip' in sys.argv:
    skip = set(sys.argv[sys.argv.index('--skip') + 1].split(','))

cache = {}


def text_of(p):
    if p not in cache:
        cache[p] = open(p, errors='replace').read()
    return cache[p]


def resolve(f):
    rel = re.sub(r'^(\.\./)+', '', f)
    for cand in (os.path.join(root, rel), os.path.join(root, 'build_ia64', rel)):
        if os.path.exists(cand):
            return cand
    return None


def call_site(path, ln, col):
    """Return (function name, 0-based argument index) for a literal at ln:col."""
    lines = text_of(path).split('\n')
    text = '\n'.join(lines[max(0, ln - 15):ln - 1]) + '\n' + lines[ln - 1][:col - 1]
    depth = 0
    commas = 0
    for i in range(len(text) - 1, -1, -1):
        c = text[i]
        if c in ')]}':
            depth += 1
        elif c in '[{':
            if depth == 0:
                return None
            depth -= 1
        elif c == '(':
            if depth == 0:
                m = re.search(r'([A-Za-z_]\w*)\s*$', text[:i])
                return (m.group(1), commas) if m else None
            depth -= 1
        elif c == ',' and depth == 0:
            commas += 1
        elif c == ';' and depth == 0:
            return None
    return None


wanted = collections.defaultdict(set)
local_fix = set()
pw = re.compile(r'^(\S+?):(\d+):(\d+): (?:warning: .*\[-Wwrite-strings\]|error: invalid conversion from .const char\*. to .char\*.)')
pn = re.compile(r"note:\s+initializing argument (\d+) of '([^']*)'")
pn2 = re.compile(r"note:\s+initializing argument (\d+) of ‘([^’]*)’")
for line in open(log, errors='replace'):
    m = pw.match(line)
    if m:
        p = resolve(m.group(1))
        if not p:
            continue
        # local/static declaration initialised from a const string: const-qualify it
        L = text_of(p).split('\n')
        ln = int(m.group(2)) - 1
        dm = re.match(r'^(\s*)((?:static\s+)?)char(\s*\*\s*\w+\s*(?:\[[^\]]*\])?\s*=)', L[ln]) if ln < len(L) else None
        if dm:
            L[ln] = dm.group(1) + dm.group(2) + 'const char' + L[ln][dm.end(2) + 4:]
            cache[p] = '\n'.join(L)
            local_fix.add(p)
            continue
        cs = call_site(p, int(m.group(2)), int(m.group(3)))
        if cs:
            wanted[cs[0]].add(cs[1])
        continue
    m = pn.search(line) or pn2.search(line)
    if m:
        sig = m.group(2)
        name = re.search(r'([A-Za-z_]\w*)\s*\(', sig)
        if name:
            wanted[name.group(1)].add(int(m.group(1)) - 1)

if '--add' in sys.argv:
    for spec in sys.argv[sys.argv.index('--add') + 1].split(','):
        fn, idx = spec.split(':')
        wanted[fn].add(int(idx))
if only:
    wanted = {k: v for k, v in wanted.items() if k in only}
wanted = {k: v for k, v in wanted.items() if k not in skip}

srcs = []
for d, _, fs in os.walk(root):
    if '/build_ia64' in d or '/.git' in d:
        continue
    for f in fs:
        if f.endswith(('.h', '.cxx', '.c', '.cc', '.hxx', '.y', '.i')):
            srcs.append(os.path.join(d, f))

param_re = re.compile(r'^(\s*)char(\s*(?:\*\s*(?:[A-Za-z_]\w*)?|\s[A-Za-z_]\w*\s*\[\s*\])\s*(?:=[^,]*)?\s*)$', re.S)
changes = collections.Counter()
for path in srcs:
    s = text_of(path)
    orig = s
    for fn, idxs in wanted.items():
        if fn not in s:
            continue
        out = []
        pos = 0
        for m in re.finditer(r'\b' + re.escape(fn) + r'\s*\(', s):
            start = m.end()
            depth = 1
            i = start
            while i < len(s) and depth:
                if s[i] == '(':
                    depth += 1
                elif s[i] == ')':
                    depth -= 1
                i += 1
            inner = s[start:i - 1]
            # split params at depth 0
            parts, d, cur = [], 0, ''
            for c in inner:
                if c in '([{<':
                    d += 1
                elif c in ')]}>':
                    d -= 1
                if c == ',' and d == 0:
                    parts.append(cur)
                    cur = ''
                else:
                    cur += c
            parts.append(cur)
            # Only treat as a signature if every non-variadic part looks like a declaration
            def is_decl(p):
                p = re.sub(r'/\*.*?\*/', '', p, flags=re.S)
                p = re.sub(r'//[^\n]*', '', p).strip()
                return p in ('...', 'void', '') or re.match(r'^(const\s+|unsigned\s+|signed\s+|struct\s+|enum\s+|class\s+)*[A-Za-z_][\w:<>]*[\s\*&]+(const\s*)?[\s\*&]*([A-Za-z_]\w*)?(\s*\[[^\]]*\])*(\s*=.*)?$', p, re.S)
            if not all(is_decl(p) for p in parts):
                continue
            new_parts = list(parts)
            hit = False
            for k in idxs:
                if k < len(parts):
                    raw = parts[k]
                    stripped = re.sub(r'//[^\n]*', '', re.sub(r'/\*.*?\*/', '', raw, flags=re.S))
                    if param_re.match(stripped):
                        # replace the first 'char' that is outside comments
                        mm = re.match(r'^((?:\s|/\*.*?\*/|//[^\n]*\n)*)char\b', raw, re.S)
                        if mm:
                            new_parts[k] = mm.group(1) + 'const char' + raw[mm.end():]
                            hit = True
            if hit:
                out.append((start, i - 1, ','.join(new_parts)))
                changes[(fn, path)] += 1
        for a, b, rep in reversed(out):
            s = s[:a] + rep + s[b:]
    if s != orig and apply:
        open(path, 'w').write(s)
        cache[path] = s

for p in local_fix:
    if apply:
        open(p, 'w').write(cache[p])
    print('local decl fix:', os.path.relpath(p, root))
for (fn, path), n in sorted(changes.items()):
    print(f'{fn:40s} {os.path.relpath(path, root)} x{n}')
missing = sorted(set(wanted) - {fn for fn, _ in changes})
print('NOT FOUND/NOT CHANGED:', ' '.join(missing))
