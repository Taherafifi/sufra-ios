#!/usr/bin/env python3
"""Checks that a call into the app's own engines matches a declaration that exists.

There is no Swift compiler here, so a call written against the wrong shape (a label the function
does not take, an argument too many, a parameter that is not there) only shows up on CI. This
indexes every `func` this repository declares, then compares each `Type.func(...)` call with the
declarations of that name on that type: the number of arguments has to fit the parameters that
have no default, and every label the call uses has to be one the function takes.

It only looks at calls whose receiver is a type declared in Sufra/, it accepts a call that matches
any overload, and it gives up on anything it cannot read (a nested generic, an argument that is
itself a call with a trailing closure it cannot split), so it under-reports rather than inventing
failures.

    python3 Tools/call_check.py [files...]      (default: Sufra/*.swift)
"""
import contextlib
import glob
import io
import os
import re
import sys
from pathlib import Path

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
with contextlib.redirect_stdout(io.StringIO()):
    import member_check as mc

OWN_TYPES = set(mc.members)


def matching(text, start):
    """The index of the bracket that closes the one at `start`."""
    pairs = {"(": ")", "[": "]", "{": "}"}
    open_ch = text[start]
    close_ch = pairs[open_ch]
    depth = 0
    for i in range(start, len(text)):
        if text[i] == open_ch:
            depth += 1
        elif text[i] == close_ch:
            depth -= 1
            if depth == 0:
                return i
    return -1


def split_args(inner):
    """The top-level arguments of a call's parentheses."""
    if not inner.strip():
        return []
    args, depth, angle, last = [], 0, 0, 0
    for i, ch in enumerate(inner):
        if ch in "([{":
            depth += 1
        elif ch in ")]}":
            depth -= 1
        elif ch == "<" and depth == 0:
            angle += 1
        elif ch == ">" and depth == 0 and angle > 0:
            angle -= 1
        elif ch == "," and depth == 0 and angle == 0:
            args.append(inner[last:i])
            last = i + 1
    args.append(inner[last:])
    return [a.strip() for a in args]


def parse_params(params):
    """[(label, has_default)] for a declaration's parameter list."""
    out = []
    if not params.strip():
        return out
    for part in split_args(params):
        part = part.strip()
        if not part:
            continue
        has_default = "=" in part
        head = part.split("=", 1)[0].strip()
        # drop a trailing type and attributes: `_ name: Type` / `name: Type` / `name: inout Type`
        if ":" in head:
            before = head.split(":", 1)[0].strip()
        else:
            before = head
        words = [w for w in before.split() if re.match(r"^[A-Za-z_]\w*$", w)]
        label = words[0] if words else "_"
        if label.startswith("@"):
            label = words[-1] if words else "_"
        closure = "->" in part or "@escaping" in part
        out.append((label, has_default, closure))
    return out


def type_ranges(text):
    """[(body start, body end, name)] for every type the file declares, nested ones included."""
    out = []
    for m in re.finditer(r"\b(?:struct|enum|class|extension)\s+([A-Za-z_]\w*)", text):
        brace = text.find("{", m.end())
        if brace < 0:
            continue
        close = matching(text, brace)
        if close < 0:
            continue
        out.append((brace, close, m.group(1)))
    return out


def owner_of(ranges, position):
    """The innermost type whose body holds this position.

    The nearest declaration above is not the owner: a type that declares a nested struct or enum
    puts that nested name between its own opening and the functions below it, so every function
    after `struct Cell` was filed under `Cell`. That is how a changed signature on StatementEngine
    went unseen, and how a legal call was reported as a fault on a type that has no such member.
    """
    best = None
    for start, end, name in ranges:
        if start < position < end and (best is None or start > best[0]):
            best = (start, name)
    return best[1] if best else None


def build_index():
    decls = {}
    for path in sorted(glob.glob("Sufra/*.swift")):
        text = mc.clean(Path(path).read_text(encoding="utf-8"))
        ranges = type_ranges(text)
        for m in re.finditer(r"\bfunc\s+([A-Za-z_]\w*)\s*(?:<[^>]*>)?\s*\(", text):
            owner = owner_of(ranges, m.start())
            if not owner:
                continue
            open_paren = text.index("(", m.end() - 1)
            close = matching(text, open_paren)
            if close < 0:
                continue
            decls.setdefault((owner, m.group(1)), []).append(parse_params(text[open_paren + 1:close]))
    return decls


def enclosing_marks(text):
    """Where each type's body starts, so a bare call can be attributed to the type it sits in."""
    return [(m.start(), m.group(1)) for m in
            re.finditer(r"\b(?:struct|enum|class|extension)\s+([A-Za-z_]\w*)", text)]


def owner_at(marks, position):
    owner = None
    for pos, name in marks:
        if pos < position:
            owner = name
        else:
            break
    return owner


def labels_fit(labels, params):
    """Whether a call's argument labels fit a declaration's parameters.

    Swift matches by label, so a parameter that has a default may be skipped: `f(x, size: 9,
    grey: true)` is a legal call to `f(_ value:, size:, bold: = false, align: = 0, grey:)`.
    Comparing positionally reported those as faults, which is a false alarm on correct code.
    """
    cursor = 0
    for label in labels:
        found = None
        while cursor < len(params):
            declared, has_default = params[cursor][0], params[cursor][1]
            if declared == "_":
                if label is None:
                    found = cursor
                    cursor += 1
                    break
                return False
            if label is not None and declared == label:
                found = cursor
                cursor += 1
                break
            if label is None:
                # a bare positional argument cannot skip past a labelled parameter
                return False
            if not has_default:
                # a required parameter would be skipped over
                return False
            cursor += 1
        if found is None:
            return False
    # nothing required may be left unmatched at the end
    for j in range(cursor, len(params)):
        if not params[j][1]:
            return False
    return True


def check_bare(path, text, decls, findings):
    marks = enclosing_marks(text)
    ranges = type_ranges(text)
    for m in re.finditer(r"(?<![.\w])([a-z_]\w*)\s*\(", text):
        name = m.group(1)
        if name in ("if", "for", "while", "switch", "guard", "return", "catch", "func", "init"):
            continue
        # a declaration is not a call: `static func photoID(fromPath path: String)`
        if re.search(r"\bfunc\s+$", text[max(0, m.start() - 40):m.start()]):
            continue
        owner = owner_of(ranges, m.start())
        if not owner:
            continue
        overloads = decls.get((owner, name))
        if not overloads:
            continue
        open_paren = text.index("(", m.end() - 1)
        close = matching(text, open_paren)
        if close < 0:
            continue
        args = split_args(text[open_paren + 1:close])
        count = len(args)
        labels = []
        for a in args:
            lm = re.match(r"^([A-Za-z_]\w*)\s*:(?!:)", a)
            labels.append(lm.group(1) if lm else None)
        ok = False
        for params in overloads:
            low = len([p for p in params if not p[1]])
            high = len(params)
            trailing = count == high - 1 and bool(params) and params[-1][2]
            if trailing:
                # the trailing closure is the last argument, written outside the parentheses
                params = params[:-1]
                low = max(0, low - 1)
                high -= 1
            if count < low or count > high:
                continue
            if labels_fit(labels, params):
                ok = True
                break
        if not ok:
            line = text[:m.start()].count("\n") + 1
            findings.append(f"{path}:{line}: {owner}.{name} called with {count} arguments, "
                            f"declared {[len([p for p in o if not p[1]]) for o in overloads]}"
                            f"..{[len(o) for o in overloads]}")


def check(path, decls):
    text = mc.clean(Path(path).read_text(encoding="utf-8"))
    findings = []
    check_bare(path, text, decls, findings)
    for m in re.finditer(r"\b([A-Z][A-Za-z0-9_]*)\.([a-z_]\w*)\s*\(", text):
        owner, name = m.group(1), m.group(2)
        if owner not in OWN_TYPES:
            continue
        overloads = decls.get((owner, name))
        if not overloads:
            # a repo type has no such member at all: the function was renamed or removed and this
            # call still points at the old name. That is a compile break too, and the one the
            # signature check walked past because there was no declaration left to compare with.
            if owner in OWN_TYPES and name not in mc.members.get(owner, set()):
                line = text[:m.start()].count("\n") + 1
                findings.append(f"{path}:{line}: {owner}.{name} is not a member of {owner}")
            continue
        open_paren = text.index("(", m.end() - 1)
        close = matching(text, open_paren)
        if close < 0:
            continue
        args = split_args(text[open_paren + 1:close])
        count = len(args)
        labels = []
        for a in args:
            lm = re.match(r"^([A-Za-z_]\w*)\s*:(?!:)", a)
            labels.append(lm.group(1) if lm else None)
        ok = False
        for params in overloads:
            low = len([p for p in params if not p[1]])
            high = len(params)
            # a trailing closure is written outside the parentheses, so a call one argument short
            # of a function whose last parameter is a closure is the same call
            trailing = count == high - 1 and bool(params) and params[-1][2]
            if trailing:
                params = params[:-1]
                low = max(0, low - 1)
                high -= 1
            if count < low or count > high:
                continue
            if labels_fit(labels, params):
                ok = True
                break
        if not ok:
            line = text[:m.start()].count("\n") + 1
            findings.append(f"{path}:{line}: {owner}.{name} called with {count} arguments, "
                            f"declared {[len([p for p in o if not p[1]]) for o in overloads]}"
                            f"..{[len(o) for o in overloads]}")
    return findings


def main(argv):
    decls = build_index()
    # the tests are callers too: a signature that changed and a test that still calls the old
    # shape is a compile break, and it is the one this checker used to walk past
    files = argv[1:] or sorted(glob.glob("Sufra/*.swift") + glob.glob("SufraTests/*.swift"))
    findings = []
    for f in files:
        findings.extend(check(f, decls))
    for f in sorted(set(findings)):
        print(f)
    print(f"--- {len(set(findings))} findings")
    return 1 if findings else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
