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


def build_index():
    decls = {}
    for path in sorted(glob.glob("Sufra/*.swift")):
        text = mc.clean(Path(path).read_text(encoding="utf-8"))
        # the type each func belongs to: the nearest `struct|enum|class|extension Name` above it
        marks = [(m.start(), m.group(1)) for m in
                 re.finditer(r"\b(?:struct|enum|class|extension)\s+([A-Za-z_]\w*)", text)]
        for m in re.finditer(r"\bfunc\s+([A-Za-z_]\w*)\s*(?:<[^>]*>)?\s*\(", text):
            owner = None
            for pos, name in marks:
                if pos < m.start():
                    owner = name
                else:
                    break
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


def check_bare(path, text, decls, findings):
    marks = enclosing_marks(text)
    for m in re.finditer(r"(?<![.\w])([a-z_]\w*)\s*\(", text):
        name = m.group(1)
        if name in ("if", "for", "while", "switch", "guard", "return", "catch", "func", "init"):
            continue
        # a declaration is not a call: `static func photoID(fromPath path: String)`
        if re.search(r"\bfunc\s+$", text[max(0, m.start() - 40):m.start()]):
            continue
        owner = owner_at(marks, m.start())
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
            fits = True
            for i, label in enumerate(labels):
                if i >= len(params):
                    continue
                declared = params[i][0]
                if declared == "_":
                    if label is not None:
                        fits = False
                        break
                elif declared != label:
                    fits = False
                    break
            if fits:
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
            fits = True
            for i, label in enumerate(labels):
                if i >= len(params):
                    continue
                declared = params[i][0]
                # `_` means the parameter is written without a label; anything else is required
                if declared == "_":
                    if label is not None:
                        fits = False
                        break
                elif declared != label:
                    fits = False
                    break
            if fits:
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
    files = argv[1:] or sorted(glob.glob("Sufra/*.swift"))
    findings = []
    for f in files:
        findings.extend(check(f, decls))
    for f in sorted(set(findings)):
        print(f)
    print(f"--- {len(set(findings))} findings")
    return 1 if findings else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
