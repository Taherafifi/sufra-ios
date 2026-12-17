#!/usr/bin/env python3
"""Check that a view only uses `model.` where a model is actually declared.

Four compile breaks tonight were the same shape: a name used in a scope that does not have it —
`model.error` inside a sheet that never declared an environment object. The compiler is the only
other thing that catches it, and it is not on this machine.

This walks every type declaration in Sufra/ and, for each `model.` or `$model` reference inside it,
asks whether that type declares a member or a parameter named `model`. It only flags what it can
prove: a reference inside a type with no such declaration anywhere in it.

Usage: python3 Tools/scope_check.py [files...]   (default: Sufra/*.swift)
Exit status is 1 when a finding is printed.
"""
import re
import sys
from pathlib import Path

TYPE = re.compile(r"^\s*(?:private |fileprivate |internal |public |final )*"
                  r"(?:struct|class|enum|extension)\s+([A-Za-z_][A-Za-z0-9_]*)")
DECLARES = re.compile(r"(?:\bvar\s+(?:private\s+|fileprivate\s+)?model\b|"
                      r"\blet\s+(?:private\s+)?model\b|\bmodel\s*:|\bmodel\s*=|"
                      r"\(\s*model\s*:|\bmodel\s+in\b)")


def blocks(lines):
    """(name, start, end) for every type body, by brace depth from its declaration line."""
    out = []
    for i, line in enumerate(lines):
        m = TYPE.match(line)
        if not m:
            continue
        # an extension sees the members the type declares elsewhere, so it is not this check's business
        if re.search(r"\bextension\s+" + re.escape(m.group(1)), line):
            continue
        # find the opening brace of the body
        j = i
        while j < len(lines) and "{" not in lines[j]:
            j += 1
        if j >= len(lines):
            continue
        depth = 0
        k = j
        while k < len(lines):
            depth += lines[k].count("{") - lines[k].count("}")
            if depth <= 0:
                break
            k += 1
        out.append((m.group(1), i, k))
    return out


def check_file(path):
    lines = path.read_text(encoding="utf-8").split("\n")
    findings = []
    for name, start, end in blocks(lines):
        body = "\n".join(lines[start:end + 1])
        # a nested type or closure that declares its own model is fine for its own lines: if the type
        # declares one anywhere, this check says nothing
        if DECLARES.search(body):
            continue
        for i in range(start, min(end + 1, len(lines))):
            if re.search(r"(?<![A-Za-z0-9_.])model\.", lines[i]) or "$model" in lines[i]:
                findings.append(f"{path}:{i + 1}: {name} uses model but declares none: "
                                f"{lines[i].strip()[:70]}")
    return findings


def main(argv):
    files = [Path(a) for a in argv[1:]] or sorted(Path("Sufra").glob("*.swift"))
    findings = []
    for f in files:
        findings.extend(check_file(f))
    for f in findings:
        print(f)
    print(f"--- {len(findings)} findings")
    return 1 if findings else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
