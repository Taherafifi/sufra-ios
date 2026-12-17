#!/usr/bin/env python3
"""Locals that shadow a helper of the same name and then hide it.

Swift resolves `let raw = try raw(x)` the way a reader would not expect: the binding is in scope for
the rest of the function, so a later `try raw(y)` in the same function is a call on a dictionary and
the file stops compiling. The other checkers look at types, labels and closures; none of them can see
this, and it has broken the test target twice.

The rule: inside one function, a name bound with `let` that is called as a function later in the same
function is a shadow. A binding whose right-hand side is a closure (`let f = { ... }`) is the one
legitimate case, and it is skipped.

Run from the repo root:  python3 Tools/shadow_check.py [dir ...]
"""
import glob
import io
import os
import re
import sys

BIND = re.compile(r'\blet\s+([A-Za-z_]\w*)\s*(?::[^=]+)?=\s*(.*)$')
TUPLE = re.compile(r'\blet\s*\(([^)]*)\)\s*=')
FUNC = re.compile(r'^\s*(?:@\w+\s+)*(?:private\s+|fileprivate\s+|internal\s+|static\s+|class\s+|final\s+|override\s+|mutating\s+)*func\s+(\w+)')


def functions(lines):
    """Yield (name, first_line, [(line_number, text)]) for each function body."""
    i = 0
    while i < len(lines):
        m = FUNC.match(lines[i])
        if not m:
            i += 1
            continue
        indent = len(lines[i]) - len(lines[i].lstrip())
        body = []
        j = i + 1
        while j < len(lines):
            line = lines[j]
            if line.strip() == '}' and (len(line) - len(line.lstrip())) == indent:
                break
            body.append((j + 1, line))
            j += 1
        yield m.group(1), i + 1, body
        i = j + 1


def bindings(body):
    """Every name bound in the body, with its line, skipping closures."""
    out = {}
    for number, line in body:
        m = BIND.search(line)
        if m:
            name, rest = m.group(1), m.group(2)
            if not rest.lstrip().startswith('{'):
                out.setdefault(name, number)
        for m in TUPLE.finditer(line):
            for part in m.group(1).split(','):
                name = part.strip().split(':')[0].strip()
                if name and name != '_':
                    out.setdefault(name, number)
    return out


def check(path):
    findings = 0
    lines = io.open(path, encoding='utf-8').read().split('\n')
    for name, start, body in functions(lines):
        for bound, line in bindings(body).items():
            call = re.compile(r'(?<![\w.])' + re.escape(bound) + r'\s*\(')
            for later, text in body:
                if later <= line or FUNC.match(text):
                    continue
                if call.search(text):
                    print('%s:%d: %s() is shadowed by the local at line %d, called again at %d: %s'
                          % (path, line, bound, line, later, text.strip()[:80]))
                    findings += 1
                    break
    return findings


def main():
    roots = sys.argv[1:] or ['Sufra', 'SufraTests']
    total = 0
    for root in roots:
        paths = sorted(glob.glob(os.path.join(root, '**', '*.swift'), recursive=True))
        for path in paths:
            total += check(path)
    print('shadow_check: %d finding(s)' % total)
    return 1 if total else 0


if __name__ == '__main__':
    sys.exit(main())
