#!/usr/bin/env python3
"""row_check.py — the type-check-time rule for view bodies.

Swift's type checker gives up on one expression that carries several closure
lookups (`first { }`, `filter { }`, `contains { }`, ...) or a pile of ternaries:
"the compiler is unable to type-check this expression in reasonable time". We
cannot compile locally, so this checker enforces the rule instead:

    no view expression carries more than ONE closure lookup
    and no view expression carries more than TWO ternaries.

"View expression" means one child of a view-builder closure (a row, a card, a
branch body), measured on its own, not the sum of everything in the file. A
nested view child (VStack/HStack/Section/ForEach/if-body...) is measured
separately, the way the compiler meets it.

When something is over the limit, hoist it into its own small View and do the
lookups once into `let`s before the body.

Usage: python3 Tools/row_check.py [--quiet]
Exit 1 when something is over the limit.
"""
import re, sys, glob, os

MAX_LOOKUPS = 1
MAX_TERNARIES = 2

COLLECTION = ('first', 'last', 'filter', 'contains', 'firstIndex', 'map',
              'compactMap', 'flatMap', 'reduce', 'sorted', 'allSatisfy',
              'forEach', 'min', 'max', 'drop', 'prefix', 'removeAll', 'count')
LOOKUP = re.compile(r'\.(?:%s)\s*(?=\(|\{)' % '|'.join(COLLECTION))
LOOKUP_ARG = re.compile(r'\.(?:first|last|min|max|drop|prefix|removeAll)\(\s*where\s*:')
# tokens whose following brace opens a nested view child rather than a lookup closure
BUILDER = re.compile(r'(?:\b(?:VStack|HStack|ZStack|LazyVStack|LazyHStack|LazyVGrid|LazyHGrid|'
                     r'Section|List|Group|ScrollView|GeometryReader|Form|NavigationStack|'
                     r'NavigationView|ScreenList|ScreenScroll|Button|overlay|background|'
                     r'ForEach|if|else|switch|do|while|guard)\b|\))\s*$')


def code_text(src):
    """Source with string literals blanked, but \\( ... ) interpolations kept."""
    out = []
    i, n = 0, len(src)
    while i < n:
        c = src[i]
        if c == '"':
            i += 1
            while i < n:
                if src[i] == '\\' and i + 1 < n and src[i + 1] == '(':
                    out.append(' ')
                    i += 2
                    d = 1
                    while i < n and d:
                        if src[i] == '(':
                            d += 1
                        elif src[i] == ')':
                            d -= 1
                        if d:
                            out.append(src[i])
                        i += 1
                    out.append(' ')
                    continue
                if src[i] == '\\':
                    i += 2
                    continue
                if src[i] == '"':
                    i += 1
                    break
                i += 1
            out.append(' ')
            continue
        if c == '/' and i + 1 < n and src[i + 1] == '/':
            while i < n and src[i] != '\n':
                i += 1
            continue
        out.append(c)
        i += 1
    return ''.join(out)


def match(text, i, opener, closer):
    depth = 0
    while i < len(text):
        if text[i] == opener:
            depth += 1
        elif text[i] == closer:
            depth -= 1
            if depth == 0:
                return i
        i += 1
    return -1


def children(text, start, end):
    """Split a view-builder body into (child_start, child_end) brace regions."""
    out = []
    i = start
    while i < end:
        c = text[i]
        if c == '{':
            j = match(text, i, '{', '}')
            if j < 0:
                break
            head = text[max(0, i - 400):i]
            # a lookup closure belongs to the expression; a builder opens a child
            tail = head.rstrip()
            is_lookup = bool(re.search(r'\.(?:%s)\s*$' % '|'.join(COLLECTION), tail))
            is_builder = bool(BUILDER.search(tail))
            if is_lookup and not is_builder:
                i = j + 1
                continue
            out.append((i, j))
            i = j + 1
            continue
        i += 1
    return out


def cost(text, start, end):
    """Lookups and ternaries of this body with its view children blanked out."""
    pieces = []
    last = start
    for (a, b) in children(text, start, end):
        pieces.append(text[last:a])
        pieces.append(' ' * (b - a + 1))
        last = b + 1
    pieces.append(text[last:end + 1])
    own = ''.join(pieces)
    lookups = len(LOOKUP.findall(own)) + len(LOOKUP_ARG.findall(own))
    terns = 0
    for m in re.finditer(r'\?', own):
        i = m.start()
        prev = own[i - 1] if i else ''
        nxt = own[i + 1] if i + 1 < len(own) else ''
        if nxt in '.?' or prev == '?':
            continue
        before = own[:i].rstrip()
        if before.endswith('try') or before.endswith('as'):
            continue
        if nxt.isspace() or nxt == '(':
            terns += 1
    return lookups, terns


def line_of(text, idx):
    return text.count('\n', 0, idx) + 1


def regions(text):
    """Every view-builder body: ForEach rows, view struct bodies, some View vars."""
    seen = []
    for m in re.finditer(r'\bForEach\s*\(', text):
        i = m.end() - 1
        j = match(text, i, '(', ')')
        if j < 0:
            continue
        k = j + 1
        while k < len(text) and text[k] in ' \n\t':
            k += 1
        if k < len(text) and text[k] == '{':
            e = match(text, k, '{', '}')
            if e > 0:
                seen.append((k, e, 'ForEach row'))
    for m in re.finditer(r'var\s+(\w+)\s*:\s*some\s+View', text):
        k = text.find('{', m.end())
        if k < 0:
            continue
        e = match(text, k, '{', '}')
        if e > 0:
            seen.append((k, e, 'body of %s' % m.group(1)))
    seen.sort()
    return seen


def walk(text, start, end, label, problems, path):
    lookups, terns = cost(text, start, end)
    if lookups > MAX_LOOKUPS or terns > MAX_TERNARIES:
        problems.append((line_of(text, start), label, lookups, terns))
    for (a, b) in children(text, start, end):
        walk(text, a + 1, b - 1, 'view row', problems, path)


def check(path):
    text = code_text(open(path).read())
    problems = []
    for (s, e, label) in regions(text):
        walk(text, s, e, label, problems, path)
    seen, out = set(), []
    for item in problems:
        if item[0] in seen:
            continue
        seen.add(item[0])
        out.append(item)
    return out


def main():
    quiet = '--quiet' in sys.argv
    root = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'Sufra')
    total = 0
    for path in sorted(glob.glob(os.path.join(root, '*.swift'))):
        for line, label, lookups, terns in check(path):
            total += 1
            rel = os.path.relpath(path, os.path.dirname(root))
            print('%s:%d: %s carries %d closure lookup(s) and %d ternar(y|ies) '
                  '(limit %d / %d) — hoist it into a named sub-view'
                  % (rel, line, label, lookups, terns, MAX_LOOKUPS, MAX_TERNARIES))
    if not quiet:
        print('row_check: %d finding(s)' % total)
    return 1 if total else 0


if __name__ == '__main__':
    sys.exit(main())
