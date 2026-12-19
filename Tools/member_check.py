#!/usr/bin/env python3
"""Checks that every `value.member` a test touches exists on the type the value was built from.

There is no Swift toolchain here, so a wrong member name in the test target only shows up as a
compile failure on CI. This walks Sufra/*.swift for the structs, enums and classes with their own
members (nested types are not credited to their parent), infers the type of each `let` in a test
function from the expression that builds it, and reports any member that type does not declare.

    python3 Tools/member_check.py [path-to-tests]

It is a heuristic: it resolves `try doc(...)`, `try decode(...)`, `XCTUnwrap(...)`, field access,
`.first` / `.last` / `.filter` / `[i]`, and it gives up on anything else, so it under-reports
rather than inventing failures. Run it before pushing a change to the test target.
"""

import re, glob, os, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, 'Sufra')
TESTS = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, 'SufraTests')

def strip_strings(text):
    out, i, n = [], 0, len(text)
    while i < n:
        if text.startswith('"""', i):
            j = text.find('"""', i + 3)
            i = n if j < 0 else j + 3
            out.append('""')
        elif text[i] == '"':
            j = i + 1
            while j < n:
                if text[j] == '\\':
                    j += 2
                    continue
                if text[j] == '"':
                    break
                j += 1
            i = j + 1
            out.append('""')
        else:
            out.append(text[i])
            i += 1
    return ''.join(out)

def clean(text):
    text = re.sub(r'/\*.*?\*/', '', text, flags=re.S)
    text = re.sub(r'//[^\n]*', '', text)
    return strip_strings(text)

def blocks(text):
    out = []
    for m in re.finditer(r'\b(struct|enum|class)\s+([A-Za-z_]\w*)', text):
        j = m.end()
        while j < len(text) and text[j] != '{':
            j += 1
        if j >= len(text):
            continue
        depth, k = 0, j
        while k < len(text):
            if text[k] == '{':
                depth += 1
            elif text[k] == '}':
                depth -= 1
                if depth == 0:
                    break
            k += 1
        out.append((m.group(2), j, k))
    return out

members, types = {}, {}
for path in sorted(glob.glob(os.path.join(SRC, '*.swift'))):
    text = clean(open(path, encoding='utf-8').read())
    bs = blocks(text)
    for name, s, e in bs:
        inner = [(a, b) for n2, a, b in bs if a > s and b < e]
        parts, last = [], s + 1
        for a, b in sorted(inner):
            parts.append(text[last:a])
            last = b + 1
        parts.append(text[last:e])
        body = ''.join(parts)
        mem = members.setdefault(name, set())
        typ = types.setdefault(name, {})
        for m in re.finditer(r'\b(?:let|var)\s+(\w+)\s*:\s*([^{\n=]+)', body):
            mem.add(m.group(1))
            typ[m.group(1)] = m.group(2).strip()
        for m in re.finditer(r'\b(?:let|var)\s+(\w+)\s*[=\n]', body):
            mem.add(m.group(1))
        for m in re.finditer(r'\bfunc\s+(\w+)', body):
            mem.add(m.group(1))
        for m in re.finditer(r'\bcase\s+(\w+)', body):
            mem.add(m.group(1))

def field_type(t, field):
    t = t.strip().rstrip('?')
    if re.match(r'^\[.*\]$', t):
        return None
    return types.get(t, {}).get(field)

def elem(t):
    t = t.strip().rstrip('?')
    m = re.match(r'^\[(.*)\]$', t)
    return m.group(1).strip() if m else None

def norm(e):
    e = e.strip()
    e = re.sub(r'^(try[!]?|await)\s+', '', e)
    while e and e[-1] in '!;':
        e = e[:-1].strip()
    return e

def split_call(e):
    depth = 0
    for i, ch in enumerate(e):
        if ch == '(':
            depth += 1
        elif ch == ')':
            depth -= 1
            if depth == 0:
                return e[:i + 1], e[i + 1:]
    return e, ''

def apply_suffix(t, suffix):
    suffix = suffix.strip()
    if not suffix:
        return t
    if suffix.startswith('['):
        return elem(t)
    if suffix.startswith('.first') or suffix.startswith('.last'):
        return elem(t) or t
    if suffix.startswith('.filter') or suffix.startswith('.sorted'):
        return t
    return None

def infer(e, vt, depth=0):
    if depth > 6:
        return None
    e = norm(e)
    if not e:
        return None
    if e.startswith('XCTUnwrap(') and e.endswith(')'):
        return infer(e[len('XCTUnwrap('):-1], vt, depth + 1)
    callee, suffix = split_call(e)
    if suffix.strip():
        m = re.match(r'^(doc|decode)\(', callee)
        if m:
            return apply_suffix('BattalionData', suffix)
        m = re.match(r'^raw\(', callee)
        if m:
            return None
        m = re.match(r'^([A-Z]\w*)\(', callee)
        if m and m.group(1) in members:
            return apply_suffix(m.group(1), suffix)
        return None
    m = re.match(r'^(doc|decode)\(', callee)
    if m:
        return 'BattalionData'
    m = re.match(r'^raw\(', callee)
    if m:
        return None
    m = re.match(r'^([A-Z]\w*)\(', callee)
    if m:
        return m.group(1) if m.group(1) in members else None
    m = re.match(r'^(\w+)\.(\w+)(.*)$', e)
    if m:
        base, field, rest = m.group(1), m.group(2), m.group(3)
        t = vt.get(base)
        if t is None:
            return None
        ft = field_type(t, field)
        if ft is None:
            return None
        return apply_suffix(ft, rest)
    return None

problems = []

def scopes(text):
    """The file's func bodies plus whatever sits outside them: a variable name means different
    things in different functions, so the inference must not carry across."""
    out, last = [], 0
    for m in re.finditer(r'\bfunc\s+\w+', text):
        j = m.end()
        while j < len(text) and text[j] not in '{':
            j += 1
        if j >= len(text):
            break
        depth, k = 0, j
        while k < len(text):
            if text[k] == '{':
                depth += 1
            elif text[k] == '}':
                depth -= 1
                if depth == 0:
                    break
            k += 1
        out.append(text[last:m.start()])
        out.append(text[m.start():k])
        last = k + 1
    out.append(text[last:])
    return out

for path in sorted(glob.glob(os.path.join(TESTS, '*.swift'))):
    text = clean(open(path, encoding='utf-8').read())
    for scope in scopes(text):
        vt = {}
        for line in scope.split('\n'):
            m = re.match(r'\s*let\s+(\w+)\s*=\s*(.+)$', line)
            if not m:
                continue
            name, expr = m.group(1), m.group(2)
            if name in vt:
                continue
            t = infer(expr, vt)
            if t:
                vt[name] = t
        for name, t in vt.items():
            if t not in members:
                continue
            # (?<![\w.]) so d.waste.first is not read as a use of the local waste
            for m in re.finditer(r'(?<![\w.])' + re.escape(name) + r'\.(\w+)', scope):
                field = m.group(1)
                if field not in members[t]:
                    line = text[:m.start()].count('\n') + 1
                    problems.append((os.path.basename(path), line, name, t, field))

seen = set()
for p in problems:
    if p in seen:
        continue
    seen.add(p)
    print('%s:%d  %s (%s).%s is not a member' % p)
print('--- %d findings' % len(seen))
