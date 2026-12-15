#!/usr/bin/env python3
"""Dev helper: const-qualify the plain `char *field;` members of the named
struct/typedef types (used for read-only string tables).
Usage: constify_fields.py OSPREY_DIR TYPE [TYPE...]"""
import os, re, sys
root, types = sys.argv[1], sys.argv[2:]
srcs = [os.path.join(d, f) for d, _, fs in os.walk(root) if '/build_ia64' not in d and '/.git' not in d
        for f in fs if f.endswith(('.h', '.cxx', '.c', '.hxx'))]
field = re.compile(r'(?m)^(\s*)char(\s*\*\s*[A-Za-z_]\w*\s*;)')
for t in types:
    found = False
    for p in srcs:
        s = open(p, errors='replace').read()
        spans = []
        # typedef struct [tag] { ... } T;
        for m in re.finditer(r'typedef\s+struct\s*\w*\s*\{', s):
            depth, i = 1, m.end()
            while depth and i < len(s):
                depth += {'{': 1, '}': -1}.get(s[i], 0); i += 1
            tail = re.match(r'\s*(\w+)\s*[;,]', s[i:])
            if tail and tail.group(1) == t:
                spans.append((m.end(), i))
        for m in re.finditer(r'\b(?:struct|class)\s+' + re.escape(t) + r'\s*(?::[^{]*)?\{', s):
            depth, i = 1, m.end()
            while depth and i < len(s):
                depth += {'{': 1, '}': -1}.get(s[i], 0); i += 1
            spans.append((m.end(), i))
        if not spans:
            continue
        for a, b in reversed(spans):
            body = field.sub(lambda m: m.group(1) + 'const char' + m.group(2), s[a:b])
            if body != s[a:b]:
                s = s[:a] + body + s[b:]; found = True
                print(f'{t}: {os.path.relpath(p, root)}')
        open(p, 'w').write(s)
    if not found:
        print(f'{t}: NOT FOUND/NO char* fields')
