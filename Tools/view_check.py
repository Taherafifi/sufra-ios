#!/usr/bin/env python3
"""Checks that every `value.member` a view touches exists on the type the view declares it as.

member_check.py does this for the test target. This is the same idea for Sufra/*.swift, where a
wrong member name only shows up as a compile failure on CI. It reads the type of each name a view
declares (`@State private var x: T`, `private var x: T { }`, `let x: T`, `func f(x: T)`,
`ForEach(arr) { x in`, `for x in arr`), then reports a member that type does not declare.

It only checks names whose declared type this repository declares itself, it works one function at
a time so a name means the same thing throughout the check, and it drops any name that is also
bound loosely (`let x = ...`, a closure parameter, `if let x`, `for x in ...`) in the same scope.
It therefore under-reports rather than inventing failures.

    python3 Tools/view_check.py [files...]      (default: Sufra/*.swift)
"""
import contextlib
import glob
import io
import os
import re
import sys
from pathlib import Path

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
# member_check builds the member index at import and prints its own summary for the test target;
# that line is not this tool's answer, so it is swallowed here
with contextlib.redirect_stdout(io.StringIO()):
    import member_check as mc

# the types this repository declares itself; an extension of a system type (Double, String) is not
# one of them, so those names are never checked against the app's own types
OWN_TYPES = set(mc.members)
TYPE_MEMBERS = mc.members


def add_extensions():
    """member_check only reads a type's own body. Most of AppModel lives in extensions, so their
    members are added here before anything is checked."""
    for path in sorted(glob.glob("Sufra/*.swift")):
        text = mc.clean(Path(path).read_text(encoding="utf-8"))
        for m in re.finditer(r"\bextension\s+([A-Za-z_]\w*)\s*(?::[^{]*)?\{", text):
            name = m.group(1)
            if name not in OWN_TYPES:
                continue
            depth, k = 0, m.end() - 1
            while k < len(text):
                if text[k] == "{":
                    depth += 1
                elif text[k] == "}":
                    depth -= 1
                    if depth == 0:
                        break
                k += 1
            body = text[m.end():k]
            mem = TYPE_MEMBERS.setdefault(name, set())
            typ = mc.types.setdefault(name, {})
            for mm in re.finditer(r"\b(?:let|var)\s+(\w+)\s*:\s*([^{\n=]+)", body):
                mem.add(mm.group(1))
                typ[mm.group(1)] = mm.group(2).strip()
            for mm in re.finditer(r"\b(?:let|var)\s+(\w+)\s*[=\n]", body):
                mem.add(mm.group(1))
            for mm in re.finditer(r"\bfunc\s+(\w+)", body):
                mem.add(mm.group(1))
            for mm in re.finditer(r"\bcase\s+(\w+)", body):
                mem.add(mm.group(1))


def declared(text):
    """name -> the types it is declared as in this scope, and the names an array bound."""
    found = {}

    def add(name, t):
        t = re.sub(r"\s+", " ", t).strip()
        if t:
            found.setdefault(name, set()).add(t)

    for m in re.finditer(r"@\w+\s+(?:private\s+|fileprivate\s+)?var\s+(\w+)\s*:\s*([^=\n{]+)", text):
        add(m.group(1), m.group(2))
    for m in re.finditer(r"(?:private\s+|fileprivate\s+)?var\s+(\w+)\s*:\s*([^=\n{]+)\s*\{", text):
        add(m.group(1), m.group(2))
    for m in re.finditer(r"(?:private\s+|fileprivate\s+)?let\s+(\w+)\s*:\s*([^=\n{]+)", text):
        add(m.group(1), m.group(2))
    for m in re.finditer(r"func\s+\w+\s*\(([^)]*)\)", text):
        for part in m.group(1).split(","):
            pm = re.match(r"\s*\w+\s+(\w+)\s*:\s*(.+)$", part)
            if pm:
                add(pm.group(1), pm.group(2))

    # the element type of a declared array, and the names its closure or loop binds
    from_array = set()
    for name, ts in list(found.items()):
        if len(ts) != 1:
            continue
        t = next(iter(ts))
        em = re.match(r"^\[(.*)\]$", t)
        if not em:
            continue
        element = em.group(1).strip()
        for m in re.finditer(r"ForEach\(\s*" + re.escape(name) + r"\b[^)]*\)\s*\{\s*(\w+)\s+in", text):
            add(m.group(1), element)
            from_array.add(m.group(1))
        for m in re.finditer(r"for\s+(\w+)\s+in\s+" + re.escape(name) + r"\b", text):
            add(m.group(1), element)
            from_array.add(m.group(1))
    return found, from_array


def loose_names(text):
    """Names bound without a declared type: the inference cannot tell what they are."""
    loose = set()
    for pattern in (r"\b(?:let|var)\s+(\w+)\s*=",
                    r"\{\s*\(?\s*(\w+)\s*\)?\s*(?:,\s*\w+\s*)?in\b",
                    r"\bfor\s+(\w+)\s+in\b",
                    r"\bif\s+let\s+(\w+)",
                    r"\bguard\s+let\s+(\w+)",
                    r"\bcase\s+let\s+(\w+)"):
        loose.update(re.findall(pattern, text))
    return loose


def check(path):
    text = mc.clean(Path(path).read_text(encoding="utf-8"))
    findings = []
    offset = 0
    for scope in mc.scopes(text):
        # a name an array's closure binds is declared, not loose: it has the element's type
        decls, from_array = declared(scope)
        loose = loose_names(scope) - from_array
        # name -> the types it may be at the use site, and whether one of them is optional
        names, optional = {}, set()
        for name, ts in decls.items():
            if name in loose:
                continue
            for t in ts:
                bare = t.rstrip("?").strip()
                if t.endswith("?"):
                    optional.add(name)
                if bare in TYPE_MEMBERS:
                    names.setdefault(name, set()).add(bare)
        for name, candidates in names.items():
            allowed = set()
            for t in candidates:
                allowed |= TYPE_MEMBERS[t]
            if name in optional:
                # an optional carries the standard library's own members
                allowed |= {"map", "flatMap", "compactMap", "description", "hashValue", "isEmpty"}
            for m in re.finditer(r"\b" + re.escape(name) + r"\.(\w+)", scope):
                field = m.group(1)
                if field.isdigit() or field in allowed:
                    continue
                line = text[:offset + m.start()].count("\n") + 1
                kinds = " / ".join(sorted(candidates))
                findings.append(f"{path}:{line}: {name} ({kinds}).{field} is not a member")
        offset += len(scope)
    return findings


def main(argv):
    add_extensions()
    files = argv[1:] or sorted(glob.glob("Sufra/*.swift"))
    findings = []
    for f in files:
        findings.extend(check(f))
    for f in sorted(set(findings)):
        print(f)
    print(f"--- {len(set(findings))} findings")
    return 1 if findings else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
