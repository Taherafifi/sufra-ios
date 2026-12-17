#!/usr/bin/env python3
"""Check that a SwiftUI view hands each modifier a binding of the type it declares.

There is no Swift compiler on this machine, so a view can be written against an API shape
that does not exist and nothing notices until CI. This reads the @State/@Binding
declarations of each view and compares them with the parameters of the calls that take a
binding, flagging only what it can prove wrong:

  isPresented:  needs Bool          isOn:      needs Bool
  text:         needs String        selection: DatePicker needs Date
  PhotosPicker(selection:)          needs PhotosPickerItem? or [PhotosPickerItem]
  PhotosPicker(selection:, maxSelectionCount:)  needs an array

Usage: python3 Tools/binding_check.py [files...]   (default: Sufra/*.swift)
Exit status is 1 when a mismatch is found.
"""
import re
import sys
from pathlib import Path

DECL = re.compile(
    r"@(?:State|Binding|FocusState|SceneStorage)\s+(?:private\s+|fileprivate\s+)?var\s+"
    r"([A-Za-z_][A-Za-z0-9_]*)\s*(?::\s*([^=\n]+?))?\s*(?:=\s*(.+))?$")

BOOL = {"Bool"}
STRING = {"String"}
INT = {"Int"}
DATE = {"Date"}
PICKER_SINGLE = {"PhotosPickerItem?"}
PICKER_ARRAY = {"[PhotosPickerItem]"}


def declared_type(explicit, initial):
    """The type of a state variable, as far as it can be told without a compiler."""
    if explicit:
        return re.sub(r"\s+", " ", explicit).strip()
    if not initial:
        return None
    text = initial.strip().rstrip(";").strip()
    text = re.sub(r"\s*//.*$", "", text).strip()
    if text in ("true", "false"):
        return "Bool"
    if text == '""':
        return "String"
    if re.fullmatch(r"-?\d+", text):
        return "Int"
    if re.fullmatch(r"-?\d+\.\d+", text):
        return "Double"
    if re.fullmatch(r"Date\(\)", text):
        return "Date"
    return None


def check_file(path):
    src = path.read_text(encoding="utf-8")
    lines = src.split("\n")
    types = {}
    for line in lines:
        m = DECL.search(line)
        if not m:
            continue
        name, explicit, initial = m.group(1), m.group(2), m.group(3)
        t = declared_type(explicit, initial)
        if t:
            types[name] = t

    # a name an `if let` / `guard let` shadows is the unwrapped value, not the optional state
    unwrapped = set(re.findall(r"(?:if|guard|while|case)\s+let\s+([A-Za-z_][A-Za-z0-9_]*)", src))

    findings = []

    def bad(line_no, name, t, wanted, call):
        findings.append(f"{path}:{line_no}: {call} is given ${name}, which is {t}, "
                        f"but it takes {wanted}")

    for i, line in enumerate(lines, start=1):
        # a call that spans lines: look at this line and the two before it
        window = " ".join(lines[max(0, i - 3):i])
        for m in re.finditer(r"\$([A-Za-z_][A-Za-z0-9_]*)", line):
            name = m.group(1)
            # $line.q is a binding to a member, not the whole state value: its type is the member's
            if line[m.end():m.end() + 1] == ".":
                continue
            t = types.get(name)
            if not t:
                continue
            if re.search(r"isPresented:\s*$", line[:m.start()]) and t != "Bool":
                bad(i, name, t, "Bool", "isPresented")
            elif re.search(r"isOn:\s*$", line[:m.start()]) and t != "Bool":
                bad(i, name, t, "Bool", "Toggle(isOn:)")
            elif re.search(r"\btext:\s*$", line[:m.start()]) and t != "String":
                bad(i, name, t, "String", "text:")
            elif re.search(r"\bselection:\s*$", line[:m.start()]):
                if "PhotosPicker(" in window:
                    multi = "maxSelectionCount" in line or "maxSelectionCount" in window
                    if multi and t not in PICKER_ARRAY:
                        bad(i, name, t, "[PhotosPickerItem]", "PhotosPicker with maxSelectionCount")
                    elif not multi and t not in PICKER_SINGLE | PICKER_ARRAY:
                        bad(i, name, t, "PhotosPickerItem? or [PhotosPickerItem]",
                            "PhotosPicker(selection:)")
                elif "DatePicker(" in window and t != "Date":
                    bad(i, name, t, "Date", "DatePicker(selection:)")
        # ShareLink takes something it can hand over
        m = re.search(r"ShareLink\(item:\s*([A-Za-z_][A-Za-z0-9_]*)\s*[,)]", line)
        if m and m.group(1) not in unwrapped:
            t = types.get(m.group(1))
            if t and t not in ("String", "URL"):
                bad(i, m.group(1), t, "URL or String", "ShareLink(item:)")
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
