#!/usr/bin/env python3
"""model_check.py — the app's own members, checked against the models that declare them.

There is no Swift toolchain here, so a member that does not exist (`meal.per` when `Meal` never
decoded `p`, or a bare `once` inside `Reminders.summary`) only shows up as a compile failure on CI.
This walks Sufra/*.swift, builds every type with the members it declares, and then checks the two
shapes that have actually cost build cycles:

  * `value.member` where `value` is a parameter or a stored property of a known type, and that type
    does not declare `member` — `Meal` has no `per`, `OfficerInviteRow` has no `code`, and so on.
  * `Type.member` where `Type` is a known type and the member is not declared on it — a constant
    that was never added, a helper with the wrong name.
  * a bare identifier inside a function that takes a known model type, when that identifier is a
    field of that type but is not a local and not a member of the enclosing type: `once ? …` in
    `Reminders.summary(_ reminder:)` is `reminder.once`.

It is a heuristic and it under-reports: it only speaks about types it can see, and it stays quiet
on members every Swift value has (`count`, `map`, `isEmpty`, …). Exit 1 on any finding.

    python3 Tools/model_check.py [--quiet]
"""

import re
import glob
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, 'Sufra')

# members every value has, or that come from the standard protocols: never a model mistake
UNIVERSAL = {
    'self', 'id', 'count', 'isEmpty', 'first', 'last', 'map', 'filter', 'reduce', 'contains',
    'sorted', 'append', 'insert', 'remove', 'removeValue', 'description', 'hashValue',
    'debugDescription', 'rawValue', 'allCases', 'forEach', 'compactMap', 'flatMap', 'joined',
    'keys', 'values', 'enumerated', 'split', 'prefix', 'suffix', 'index', 'indices', 'min', 'max',
    'lazy', 'dropFirst', 'dropLast', 'reversed', 'trimmingCharacters', 'replacingOccurrences',
    'lowercased', 'uppercased', 'hasPrefix', 'hasSuffix', 'components', 'appendingPathComponent',
    'timeIntervalSince1970', 'rounded', 'isFinite', 'magnitude', 'distance', 'advanced', 'offset',
}

KEYWORDS = {
    'if', 'else', 'for', 'while', 'switch', 'case', 'default', 'return', 'let', 'var', 'func',
    'true', 'false', 'nil', 'self', 'Self', 'in', 'do', 'try', 'throw', 'throws', 'guard', 'defer',
    'import', 'struct', 'enum', 'class', 'extension', 'protocol', 'init', 'deinit', 'static',
    'private', 'public', 'internal', 'fileprivate', 'final', 'override', 'mutating', 'some', 'any',
    'as', 'is', 'where', 'inout', 'typealias', 'subscript', 'get', 'set', 'willSet', 'didSet',
    'repeat', 'break', 'continue', 'fallthrough', 'operator', 'associatedtype',
}


def clean(text):
    """Comments and string literals out, interpolation code kept."""
    out, i, n = [], 0, len(text)
    while i < n:
        c = text[i]
        if text.startswith('"""', i):
            j = text.find('"""', i + 3)
            i = n if j < 0 else j + 3
            out.append(' ')
            continue
        if c == '"':
            i += 1
            while i < n:
                if text[i] == '\\' and i + 1 < n and text[i + 1] == '(':
                    depth = 1
                    i += 2
                    inner = []
                    while i < n and depth:
                        if text[i] == '(':
                            depth += 1
                        elif text[i] == ')':
                            depth -= 1
                        if depth:
                            inner.append(text[i])
                        i += 1
                    # the code inside an interpolation is code, but the strings inside it are not
                    out.append(' ' + clean(''.join(inner)) + ' ')
                    continue
                if text[i] == '\\':
                    i += 2
                    continue
                if text[i] == '"':
                    i += 1
                    break
                i += 1
            out.append(' ')
            continue
        if c == '/' and i + 1 < n and text[i + 1] == '/':
            while i < n and text[i] != '\n':
                i += 1
            continue
        if c == '/' and i + 1 < n and text[i + 1] == '*':
            j = text.find('*/', i + 2)
            i = n if j < 0 else j + 2
            out.append(' ')
            continue
        out.append(c)
        i += 1
    return ''.join(out)


def match_brace(text, i):
    depth = 0
    while i < len(text):
        if text[i] == '{':
            depth += 1
        elif text[i] == '}':
            depth -= 1
            if depth == 0:
                return i
        i += 1
    return -1


def type_blocks(text):
    """(name, start, open, close, declared) — declared is False for an extension of a framework type."""
    out = []
    for m in re.finditer(r'\b(struct|enum|class|protocol|extension)\s+([A-Za-z_]\w*)', text):
        j = text.find('{', m.end())
        if j < 0:
            continue
        k = match_brace(text, j)
        if k < 0:
            continue
        out.append((m.group(2), m.start(), j, k, m.group(1) != 'extension'))
    return out


def strip_nested(text, start, end, blocks):
    """The type's own text, with the bodies of the types nested inside it blanked out."""
    inner = [(a, b, c) for (_, a, b, c, _) in blocks if a > start and c < end and a != start]
    parts, last = [], start
    for (a, _, c) in sorted(inner):
        parts.append(text[last:a])
        parts.append(' ' * (c - a + 1))
        last = c + 1
    parts.append(text[last:end + 1])
    return ''.join(parts)


def declared_members(own):
    names = set()
    for m in re.finditer(r'\b(?:let|var)\s+([A-Za-z_]\w*)', own):
        names.add(m.group(1))
    for m in re.finditer(r'\bfunc\s+([A-Za-z_]\w*)', own):
        names.add(m.group(1))
    for m in re.finditer(r'^\s*case\s+([A-Za-z_]\w*)', own, flags=re.M):
        names.add(m.group(1))
    for m in re.finditer(r'\btypealias\s+([A-Za-z_]\w*)', own):
        names.add(m.group(1))
    # a type declared inside this one is one of its members: TourStep.Place
    for m in re.finditer(r'\b(?:struct|enum|class|protocol)\s+([A-Za-z_]\w*)', own):
        names.add(m.group(1))
    # enum cases written on one line: case a, b, c
    for m in re.finditer(r'^\s*case\s+([A-Za-z_,\s]+)$', own, flags=re.M):
        for name in m.group(1).split(','):
            name = name.strip()
            if name and re.fullmatch(r'[A-Za-z_]\w*', name):
                names.add(name)
    return names


def parse_type(raw):
    """`Double` -> ('Double', False); `[Officer]` -> ('Officer', True); anything else -> None.

    A collection is flagged because its members are the array's, not the element type's: `rows.sort`
    on `[LedgerRow]` is not a LedgerRow member at all.
    """
    t = raw.strip()
    t = t.replace('inout ', '').replace('@escaping ', '').replace('@ViewBuilder ', '')
    t = t.rstrip('?!').strip()
    is_array = t.startswith('[')
    t = t.strip('[]').strip()
    t = t.split('->')[0].strip()
    if re.fullmatch(r'[A-Za-z_]\w*', t):
        return (t, is_array)
    return None


def params_of(text, open_paren):
    """[(name, Type)] for a parameter list starting at the `(`."""
    depth, i = 0, open_paren
    while i < len(text):
        if text[i] == '(':
            depth += 1
        elif text[i] == ')':
            depth -= 1
            if depth == 0:
                break
        i += 1
    inner = text[open_paren + 1:i]
    parts, depth, cur = [], 0, ''
    for ch in inner:
        if ch in '([<{':
            depth += 1
        elif ch in ')]>}':
            depth -= 1
        if ch == ',' and depth == 0:
            parts.append(cur)
            cur = ''
        else:
            cur += ch
    if cur.strip():
        parts.append(cur)
    out = []
    for part in parts:
        piece = part.split('=')[0].strip()
        if ':' not in piece:
            continue
        left, right = piece.split(':', 1)
        words = left.split()
        if not words:
            continue
        name = words[-1]
        t = parse_type(right)
        if t and re.fullmatch(r'[A-Za-z_]\w*', name):
            out.append((name, t))
    return out


def main():
    quiet = '--quiet' in sys.argv
    types = {}
    declared_in_app = set()
    blocks_by_file = {}
    for path in sorted(glob.glob(os.path.join(SRC, '*.swift'))):
        text = clean(open(path, encoding='utf-8').read())
        bs = type_blocks(text)
        blocks_by_file[path] = (text, bs)
        for (name, start, ob, cb, declared) in bs:
            own = strip_nested(text, ob, cb, bs)
            types.setdefault(name, set()).update(declared_members(own))
            for (nested, nstart, _, nclose, _) in bs:
                if nstart > ob and nclose < cb:
                    types[name].add(nested)
            if declared:
                declared_in_app.add(name)

    findings = []

    def check_access(base, member, path, text, pos):
        if member in UNIVERSAL:
            return
        if base not in declared_in_app:
            return
        known = types.get(base)
        if known is None:
            return
        if member in known:
            return
        line = text.count('\n', 0, pos) + 1
        findings.append('%s:%d: %s has no member %r' % (os.path.relpath(path, ROOT), line, base, member))

    for path, (text, bs) in blocks_by_file.items():
        # 1. parameters of every func, and stored properties of every type, as typed values
        scopes = []
        for m in re.finditer(r'\bfunc\s+([A-Za-z_]\w*)\s*(?:<[^>]*>)?\s*\(', text):
            open_paren = m.end() - 1
            body = text.find('{', open_paren)
            if body < 0:
                continue
            end = match_brace(text, body)
            if end < 0:
                continue
            ps = params_of(text, open_paren)
            owner = set()
            for (tname, bstart, ob2, cb2, _) in bs:
                if bstart < body and cb2 > body:
                    own_text = strip_nested(text, ob2, cb2, bs)
                    owner |= set(re.findall(r'\b(?:let|var)\s+([A-Za-z_]\w*)', own_text))
                    # every member of the enclosing type, functions and extensions included:
                    # bare total(rows) inside FractionDecision and bare gas inside an extension
                    # of BooksEngine are the type's own members, not a field without a receiver
                    owner |= types.get(tname, set())
            scopes.append((body, end, dict(ps), len(ps) == 1, owner))
        for (name, start, ob, cb, declared) in bs:
            own = strip_nested(text, ob, cb, bs)
            props = {}
            for m in re.finditer(r'\b(?:let|var)\s+([A-Za-z_]\w*)\s*:\s*([^=\n{]+)', own):
                t = parse_type(m.group(2))
                if t:
                    props[m.group(1)] = t
            if props:
                scopes.append((ob, cb, props, False, set()))

        for (start, end, vars_, single, owner) in scopes:
            chunk = text[start:end + 1]
            # bare field used without its receiver: only inside a function that takes one value of
            # an app type, which is the shape that cost a build cycle (`once` in summary(_:))
            if single:
                locals_ = set(vars_) | owner
                for m in re.finditer(r'\b(?:let|var|for|case)\s+([A-Za-z_]\w*)', chunk):
                    locals_.add(m.group(1))
                for m in re.finditer(r'\{\s*\(?\s*([A-Za-z_]\w*(?:\s*,\s*[A-Za-z_]\w*)*)\s*\)?\s*in\b', chunk):
                    for name in m.group(1).split(','):
                        locals_.add(name.strip())
                fields = set()
                for t, _ in vars_.values():
                    if t in declared_in_app:
                        fields |= types.get(t, set())
                for m in re.finditer(r'(?<![.\w])([a-z_]\w*)\b(?!\s*:)', chunk):
                    name = m.group(1)
                    if name in vars_ or name in locals_ or name in KEYWORDS or name in UNIVERSAL:
                        continue
                    if name not in fields:
                        continue
                    line = text.count('\n', 0, start + m.start()) + 1
                    findings.append('%s:%d: %r is a field of %s but is used bare, not through a value'
                                    % (os.path.relpath(path, ROOT), line, name,
                                       '/'.join(sorted(t for t in vars_.values()
                                                       if name in types.get(t, set())))))
            # value.member and Type.member
            for m in re.finditer(r'\b([A-Za-z_]\w*)\.([A-Za-z_]\w*)', chunk):
                base, member = m.group(1), m.group(2)
                if base in vars_:
                    t, is_array = vars_[base]
                    if not is_array:
                        check_access(t, member, path, text, start + m.start())
                elif base in types and base[0].isupper():
                    check_access(base, member, path, text, start + m.start())

    if findings:
        for f in sorted(set(findings)):
            print(f)
    if not quiet:
        print('model_check: %d finding(s)' % len(set(findings)))
    return 1 if findings else 0


if __name__ == '__main__':
    sys.exit(main())
