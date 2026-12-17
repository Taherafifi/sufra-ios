#!/usr/bin/env python3
"""Checks the arguments of calls against the declared parameter types, where both can be read.

There is no Swift compiler here, and tonight's last two breaks were not names or labels: a Cell was
handed to a parameter that takes [Run], and a Bool flag was handed to a parameter that takes a
UIColor. A call checker that models names walks past both. This one reads the declarations in the
files it is given — the parameters and their types, the return types, the struct fields — and then
looks at each argument that has a readable type: a literal, an identifier declared in the enclosing
function, a call to a function declared here, or a constructor of a type declared here. Where both
sides are known and do not agree, it says so.

It is not a type checker. It knows nothing about generics, closures, optionals-in-expressions or
anything imported, and it stays quiet whenever either side is unreadable, so it under-reports
rather than inventing failures.

    python3 Tools/type_check.py Sufra/StatementPaper.swift Sufra/StatementDocument.swift
"""
import io
import re
import sys

NUMERIC = {'CGFloat', 'Double', 'Int', 'Float'}

# Types the app only extends: their real initialisers and methods live in the framework, so the one
# `init(hex:)` this repo adds is not the whole story and checking a framework call against it reads
# a correct line as a fault.
FRAMEWORK = {'UIColor', 'Color', 'UIFont', 'UIBezierPath', 'CGRect', 'CGSize', 'CGPoint',
             'DateFormatter', 'NSMutableParagraphStyle', 'NSAttributedString', 'NSString',
             'Date', 'URL', 'UIView', 'UIImage'}


def strip_comments(text):
    text = re.sub(r'//[^\n]*', '', text)
    return re.sub(r'/\*.*?\*/', '', text, flags=re.S)


def matching(text, start):
    pairs = {'(': ')', '[': ']', '{': '}', '<': '>'}
    opener = text[start]
    closer = pairs[opener]
    depth = 0
    for i in range(start, len(text)):
        if text[i] == opener:
            depth += 1
        elif text[i] == closer:
            depth -= 1
            if depth == 0:
                return i
    return -1


def split_top(inner):
    out, depth, last = [], 0, 0
    for i, ch in enumerate(inner):
        if ch in '([{':
            depth += 1
        elif ch in ')]}':
            depth -= 1
        elif ch == ',' and depth == 0:
            out.append(inner[last:i])
            last = i + 1
    out.append(inner[last:])
    return [x.strip() for x in out if x.strip()]


def params_of(text):
    """[(label, type)] for a declaration's parameter list."""
    out = []
    for part in split_top(text):
        part = part.split('=')[0].strip()
        if ':' not in part:
            continue
        head, tail = part.split(':', 1)
        label = [w for w in head.split() if re.match(r'^\w+$', w)]
        name = label[0] if label else '_'
        kind = tail.strip()
        kind = re.sub(r'^inout\s+', '', kind)
        kind = kind.split('=')[0].strip()
        out.append((name, kind))
    return out


def type_ranges(text):
    """[(body start, body end, name)] for every type declared here, nested ones included."""
    out = []
    for m in re.finditer(r'\b(?:struct|enum|class|extension)\s+([A-Za-z_]\w*)', text):
        brace = text.find('{', m.end())
        if brace < 0:
            continue
        close = matching(text, brace)
        if close < 0:
            continue
        out.append((brace, close, m.group(1)))
    return out


def owner_of(ranges, position):
    best = None
    for start, end, name in ranges:
        if start < position < end and (best is None or start > best[0]):
            best = (start, name)
    return best[1] if best else None


def declarations(text):
    """{(owner, name): [(params, return type)]} for functions and initialisers declared here.

    Keyed by the type as well as the name: `Theme.number` returns a String and
    `MonthCloseEngine.number` returns a Double, and a checker that files both under «number» reads
    a correct call as a fault.
    """
    out = {}
    ranges = type_ranges(text)
    for m in re.finditer(r'\bfunc\s+(\w+)\s*(?:<[^>]*>)?\s*\(', text):
        open_paren = text.index('(', m.end() - 1)
        close = matching(text, open_paren)
        if close < 0:
            continue
        rest = text[close + 1:close + 120]
        ret = None
        arrow = re.match(r'\s*->\s*([A-Za-z_][\w\.\[\]\?]*)', rest)
        if arrow:
            ret = arrow.group(1)
        owner = owner_of(ranges, m.start())
        out.setdefault((owner, m.group(1)), []).append(
            (params_of(text[open_paren + 1:close]), ret))
    for m in re.finditer(r'\binit\s*\(', text):
        open_paren = text.index('(', m.end() - 1)
        close = matching(text, open_paren)
        if close < 0:
            continue
        owner = owner_of(ranges, m.start())
        if owner:
            out.setdefault((owner, owner), []).append(
                (params_of(text[open_paren + 1:close]), owner))
    return out


def fields(text):
    """{Type: {field: type}} for the structs declared here."""
    out = {}
    for m in re.finditer(r'\bstruct\s+(\w+)\s*\{', text):
        brace = text.index('{', m.end() - 1)
        close = matching(text, brace)
        body = text[brace:close]
        table = {}
        for f in re.finditer(r'\b(?:let|var)\s+(\w+)\s*:\s*([A-Za-z_][\w\.\[\]\?]*)', body):
            table[f.group(1)] = f.group(2)
        out[m.group(1)] = table
    return out


def enclosing_signature(text, position):
    """The params and locals visible at this position, as {name: type}."""
    scope = {}
    # the nearest function/enum-case block above
    starts = [m for m in re.finditer(r'\bfunc\s+\w+\s*(?:<[^>]*>)?\s*\(', text)]
    current = None
    for m in starts:
        if m.start() < position:
            current = m
        else:
            break
    if current:
        open_paren = text.index('(', current.end() - 1)
        close = matching(text, open_paren)
        for name, kind in params_of(text[open_paren + 1:close]):
            scope[name] = kind
    for m in re.finditer(r'\blet\s+(\w+)\s*:\s*([A-Za-z_][\w\.\[\]\?]*)\s*=', text[:position]):
        scope[m.group(1)] = m.group(2)
    for m in re.finditer(r'\bvar\s+(\w+)\s*:\s*([A-Za-z_][\w\.\[\]\?]*)\s*[=,]', text[:position]):
        scope[m.group(1)] = m.group(2)
    return scope


def argument_type(arg, scope, decls, structs):
    arg = arg.strip()
    if re.match(r'^"[^"]*"$', arg):
        return 'String'
    if re.match(r'^-?\d+(\.\d+)?$', arg):
        return 'CGFloat'
    if arg.startswith('.') or arg.startswith('['):
        return None
    call = re.match(r'^(?:([A-Z]\w*)\.)?([A-Za-z_]\w*)\s*\(', arg)
    if call:
        owner, name = call.group(1), call.group(2)
        if owner and (owner, name) in decls:
            rets = [r for _, r in decls[(owner, name)] if r]
            return rets[0] if rets else None
        if name in structs:
            return name
        rets = [r for key, overloads in decls.items() if key[1] == name
                for _, r in overloads if r]
        return rets[0] if rets else None
    member = re.match(r'^([A-Z]\w*)\.([A-Za-z_]\w*)$', arg)
    if member and member.group(1) in structs:
        return structs[member.group(1)].get(member.group(2))
    if re.match(r'^[A-Za-z_]\w*$', arg):
        return scope.get(arg)
    return None


def short(name):
    """`StatementPaper.Cell` and `Cell` are the same type written two ways."""
    return name.split('.')[-1]


def compatible(expected, actual):
    if expected is None or actual is None:
        return True
    e = short(expected.rstrip('?'))
    a = short(actual.rstrip('?'))
    if e == a:
        return True
    if e in ('Any', 'AnyObject') or a in ('Any', 'AnyObject'):
        return True
    if e in NUMERIC and a in NUMERIC:
        return True
    if e.startswith('[') and a.startswith('['):
        return True
    return False


def check(path, decls, structs):
    raw = io.open(path, encoding='utf-8').read()
    text = strip_comments(raw)
    findings = []
    for m in re.finditer(r'(?<![.\w])(?:[A-Z]\w*\.)?([A-Za-z_]\w*)\s*\(', text):
        name = m.group(1)
        if name in ('if', 'for', 'while', 'switch', 'guard', 'return', 'func', 'init'):
            continue
        if name in FRAMEWORK:
            continue
        qualified = re.search(r'([A-Z]\w*)\.$', text[max(0, m.start() - 40):m.start()])
        overloads = decls.get((qualified.group(1), name)) if qualified else None
        if not overloads:
            overloads = [o for key, value in decls.items() if key[1] == name for o in value]
        if not overloads:
            continue
        open_paren = text.index('(', m.end() - 1)
        close = matching(text, open_paren)
        if close < 0:
            continue
        args = split_top(text[open_paren + 1:close])
        if not args:
            continue
        scope = enclosing_signature(text, m.start())
        typed = []
        for arg in args:
            label = None
            value = arg
            lm = re.match(r'^([A-Za-z_]\w*)\s*:(?!:)', arg)
            if lm:
                label = lm.group(1)
                value = arg[lm.end():].strip()
            typed.append((label, value))
        label_match = 0
        reported = []
        for params, _ret in overloads:
            if len(params) < len(typed):
                continue
            cursor = 0
            problems = []
            labels_fit = True
            for label, value in typed:
                found = None
                while cursor < len(params):
                    pname, ptype = params[cursor]
                    if label is None or pname == label:
                        found = (pname, ptype)
                        cursor += 1
                        break
                    cursor += 1
                if not found:
                    labels_fit = False
                    break
                actual = argument_type(value, scope, decls, structs)
                if not compatible(found[1], actual):
                    problems.append((found[0], found[1], actual, value[:40]))
            if not labels_fit:
                continue
            label_match += 1
            if not problems:
                reported = []
                break
            reported = problems
        else:
            # no overload takes these labels: the call belongs to a framework type that this file
            # only extends (UIColor(red:green:blue:alpha:) next to UIColor(hex:)), so there is
            # nothing here to check it against and the tool stays quiet
            if label_match == 0:
                continue
            accepted = sorted({t for params, _ in overloads for _, t in params})
            for pname, ptype, actual, value in reported:
                line = text[:m.start()].count('\n') + 1
                findings.append(f"{path}:{line}: {name}(…) argument «{pname}» takes "
                                f"{'/'.join(accepted)}, given {actual} ({value})")
    return findings


def main(argv):
    files = argv[1:]
    if not files:
        print(__doc__)
        return 1
    # declarations are read from every file given: a type declared in one file is called from
    # another, and a checker that only sees its own file walks past exactly that call
    decls, structs = {}, {}
    for path in files:
        text = strip_comments(io.open(path, encoding='utf-8').read())
        for key, overloads in declarations(text).items():
            decls.setdefault(key, []).extend(overloads)
        structs.update(fields(text))
    total = []
    for path in files:
        total += check(path, decls, structs)
    for line in total:
        print(line)
    print("--- %d finding(s)" % len(total))
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv))
