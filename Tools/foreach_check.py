#!/usr/bin/env python3
"""Checks that every `ForEach` in the app has an identity for what it iterates.

`ForEach(collection)` only compiles when the element conforms to Identifiable; otherwise it has to
be given `id:`. There is no compiler here, so this reads each `ForEach(` call, works out the element
type of what it is given, and reports the ones that would not compile:

  - a collection of a type this repository declares, when that type does not conform to
    Identifiable (checked in its declaration or in an extension of it)
  - a closed range, which has no ForEach overload of its own (`1...7` needs `id: \\\\.self`)
  - a collection of a plain value type (String, Int, Double, ...)

It gives up on anything whose element type it cannot name, so it under-reports.

    python3 Tools/foreach_check.py [files...]      (default: Sufra/*.swift)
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


def identifiable_types():
    """Every type this repository declares that conforms to Identifiable."""
    out = set()
    for path in sorted(glob.glob("Sufra/*.swift")):
        text = mc.clean(Path(path).read_text(encoding="utf-8"))
        for m in re.finditer(r"\b(?:struct|enum|class)\s+([A-Za-z_]\w*)\s*(?::([^{]*))?\{", text):
            if m.group(2) and re.search(r"\bIdentifiable\b", m.group(2)):
                out.add(m.group(1))
        for m in re.finditer(r"\bextension\s+([A-Za-z_]\w*)\s*(?::([^{]*))?\{", text):
            if m.group(2) and re.search(r"\bIdentifiable\b", m.group(2)):
                out.add(m.group(1))
    return out


def matching(text, start):
    depth = 0
    for i in range(start, len(text)):
        if text[i] == "(":
            depth += 1
        elif text[i] == ")":
            depth -= 1
            if depth == 0:
                return i
    return -1


def split_args(inner):
    if not inner.strip():
        return []
    args, depth, last = [], 0, 0
    for i, ch in enumerate(inner):
        if ch in "([{":
            depth += 1
        elif ch in ")]}":
            depth -= 1
        elif ch == "," and depth == 0:
            args.append(inner[last:i])
            last = i + 1
    args.append(inner[last:])
    return [a.strip() for a in args]


def declared(text):
    """name -> the one type it is declared as in this scope."""
    found = {}
    for m in re.finditer(r"@\w+\s+(?:private\s+|fileprivate\s+)?var\s+(\w+)\s*:\s*([^=\n{]+)", text):
        found.setdefault(m.group(1), set()).add(m.group(2).strip())
    for m in re.finditer(r"(?:private\s+|fileprivate\s+)?var\s+(\w+)\s*:\s*([^=\n{]+)\s*\{", text):
        found.setdefault(m.group(1), set()).add(m.group(2).strip())
    for m in re.finditer(r"(?:private\s+|fileprivate\s+)?let\s+(\w+)\s*:\s*([^=\n{]+)", text):
        found.setdefault(m.group(1), set()).add(m.group(2).strip())
    for m in re.finditer(r"func\s+\w+\s*\(([^)]*)\)", text):
        for part in m.group(1).split(","):
            pm = re.match(r"\s*\w+\s+(\w+)\s*:\s*(.+)$", part)
            if pm:
                found.setdefault(pm.group(1), set()).add(pm.group(2).strip())
    return {n: next(iter(ts)) for n, ts in found.items() if len(ts) == 1}


def element_of(expr, types):
    """The element type of the collection an expression names, when it can be told."""
    expr = expr.strip()
    if expr.startswith("$"):
        expr = expr[1:]
    if re.fullmatch(r"\d+\s*\.\.\.\s*[\w.()]+", expr):
        return "ClosedRange"
    if re.fullmatch(r"\d+\s*\.\.<\s*[\w.()]+", expr):
        return "Range"
    m = re.match(r"^(\w+)\s*(\.(?:prefix|suffix|filter|sorted|reversed|enumerated)\b.*)?$", expr)
    if not m:
        return None
    name, suffix = m.group(1), m.group(2) or ""
    t = types.get(name)
    if not t:
        return None
    t = t.strip()
    if suffix.startswith(".enumerated"):
        return None  # needs id: \.offset or \.element, never Identifiable
    if re.match(r"^\[.*\]$", t):
        return re.match(r"^\[(.*)\]$", t).group(1).strip()
    return None


def check(path, ids):
    text = mc.clean(Path(path).read_text(encoding="utf-8"))
    types = declared(text)
    findings = []
    for m in re.finditer(r"\bForEach\s*\(", text):
        open_paren = text.index("(", m.end() - 1)
        close = matching(text, open_paren)
        if close < 0:
            continue
        args = split_args(text[open_paren + 1:close])
        if not args:
            continue
        if any(re.match(r"^id\s*:", a) for a in args[1:]):
            continue
        element = element_of(args[0], types)
        if element is None:
            continue
        line = text[:m.start()].count("\n") + 1
        if element == "ClosedRange":
            findings.append(f"{path}:{line}: ForEach over a closed range needs id: \\.self")
        elif element == "Range":
            continue
        elif element in ("String", "Int", "Double", "Bool", "CGFloat"):
            findings.append(f"{path}:{line}: ForEach over [{element}] needs id: \\.self")
        elif re.match(r"^[A-Z]", element) and element.split(".")[-1] not in ids:
            findings.append(f"{path}:{line}: ForEach over [{element}] needs id:, "
                            f"{element} is not Identifiable")
    return findings


def main(argv):
    ids = identifiable_types()
    files = argv[1:] or sorted(glob.glob("Sufra/*.swift"))
    findings = []
    for f in files:
        findings.extend(check(f, ids))
    for f in sorted(set(findings)):
        print(f)
    print(f"--- {len(set(findings))} findings")
    return 1 if findings else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
