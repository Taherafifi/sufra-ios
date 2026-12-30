#!/usr/bin/env python3
"""Checks that a call writes its labels in the order the initialiser takes them.

Swift's generated memberwise initialiser takes a struct's stored properties in declaration order,
and Foundation's own initialisers have their own order (DateComponents puts hour before weekday,
for example). Writing the labels in another order does not compile, and there is no compiler on
this machine. This reads every `Type(...)` call whose labels are all known and reports one whose
order does not fit.

It knows two things: every struct this repository declares with no initialiser of its own (its
memberwise order is its declaration order), and a short table of the Foundation and SwiftUI types
this app builds by hand. It gives up on anything else, so it under-reports.

    python3 Tools/init_check.py [files...]      (default: Sufra/*.swift)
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

# the order these take their labels in, as documented, for the ones this app builds by hand
SYSTEM_ORDER = {
    "DateComponents": ["calendar", "timeZone", "era", "year", "month", "day", "hour", "minute",
                       "second", "nanosecond", "weekday", "weekdayOrdinal", "quarter",
                       "weekOfMonth", "weekOfYear", "yearForWeekOfYear"],
    "EdgeInsets": ["top", "leading", "bottom", "trailing"],
    "CGRect": ["x", "y", "width", "height"],
    "CGSize": ["width", "height"],
    "CGPoint": ["x", "y"],
    "NSRange": ["location", "length"],
    "RoundedRectangle": ["cornerRadius", "style"],
    "URLRequest": ["url"],
}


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


def struct_orders():
    """name -> the labels its memberwise initialiser takes, for structs with no initialiser."""
    orders = {}
    for path in sorted(glob.glob("Sufra/*.swift")):
        text = mc.clean(Path(path).read_text(encoding="utf-8"))
        for m in re.finditer(r"\bstruct\s+([A-Za-z_]\w*)\s*(?::[^{]*)?\{", text):
            name = m.group(1)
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
            # a struct with any initialiser of its own has no generated memberwise one
            if re.search(r"\binit\s*\(", body):
                continue
            labels = []
            for pm in re.finditer(r"\b(?:let|var)\s+(\w+)\s*:\s*([^=\n{]+)", body):
                before = body[:pm.start()]
                # skip static and computed properties
                line_start = before.rfind("\n") + 1
                if "static" in body[line_start:pm.start()]:
                    continue
                if re.match(r"\s*\{", body[pm.end():pm.end() + 3]):
                    continue
                labels.append(pm.group(1))
            if labels:
                orders[name] = labels
    return orders


def func_orders():
    """name -> every label order its declarations take, for funcs in the app and the tests.

    The same rule as a memberwise initialiser: a call has to write its labels in the order the
    function takes them, or it does not compile. An overloaded name keeps every order it was
    declared with, and a call passes if it fits any one of them.
    """
    orders = {}
    for pattern in ("Sufra/*.swift", "SufraTests/*.swift"):
        for path in sorted(glob.glob(pattern)):
            text = mc.clean(Path(path).read_text(encoding="utf-8"))
            for m in re.finditer(r"\bfunc\s+([a-z_][A-Za-z0-9_]*)\s*(?:<[^>]*>)?\s*\(", text):
                name = m.group(1)
                open_paren = text.index("(", m.end() - 1)
                close = matching(text, open_paren)
                if close < 0:
                    continue
                labels = []
                ok = True
                for arg in split_args(text[open_paren + 1:close]):
                    lm = re.match(r"^([A-Za-z_]\w*)\s*:", arg)
                    if not lm or lm.group(1) == "_":
                        ok = False
                        break
                    labels.append(lm.group(1))
                if not ok or not labels:
                    continue
                orders.setdefault(name, [])
                if labels not in orders[name]:
                    orders[name].append(labels)
    return orders


def ascending(labels, order):
    """True when every label sits after the one before it, or None when the order cannot say."""
    positions = []
    for label in labels:
        if label not in order:
            return None
        positions.append(order.index(label))
    return positions == sorted(positions)


def check(path, orders, funcs):
    text = mc.clean(Path(path).read_text(encoding="utf-8"))
    findings = []
    for m in re.finditer(r"\b([A-Za-z_][A-Za-z0-9_]*)\s*\(", text):
        name = m.group(1)
        candidates = []
        if orders.get(name):
            candidates.append(orders[name])
        if SYSTEM_ORDER.get(name):
            candidates.append(SYSTEM_ORDER[name])
        if not candidates and name[:1].islower():
            # a lowercase name is a function, never a type: only the declared parameters count
            candidates = funcs.get(name) or []
        if not candidates:
            continue
        open_paren = text.index("(", m.end() - 1)
        close = matching(text, open_paren)
        if close < 0:
            continue
        labels = []
        for a in split_args(text[open_paren + 1:close]):
            lm = re.match(r"^([A-Za-z_]\w*)\s*:(?!:)", a)
            labels.append(lm.group(1) if lm else None)
        if not labels or any(l is None for l in labels):
            continue
        verdicts = [ascending(labels, c) for c in candidates]
        if any(v is True for v in verdicts):
            continue
        # a finding only when one order holds **every** label of the call: otherwise the call is
        # for another overload this reader could not see, and guessing would report a compile
        # error that is not there
        shown = next((c for c in candidates if all(l in c for l in labels)), None)
        if shown is None:
            continue
        line = text[:m.start()].count("\n") + 1
        findings.append(f"{path}:{line}: {name}({', '.join(labels)}) is out of order; "
                        f"it takes {', '.join(shown[:len(labels) + 2])}")
    return findings


def main(argv):
    orders = struct_orders()
    funcs = func_orders()
    files = argv[1:] or sorted(glob.glob("Sufra/*.swift") + glob.glob("SufraTests/*.swift"))
    findings = []
    for f in files:
        findings.extend(check(f, orders, funcs))
    for f in sorted(set(findings)):
        print(f)
    print(f"--- {len(set(findings))} findings")
    return 1 if findings else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
