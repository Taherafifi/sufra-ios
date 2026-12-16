#!/usr/bin/env python3
"""Copy the screenshots out of an xcresult attachment export into one flat
folder with the names the test gave them, so every PNG is recognisable.

Usage: export-shots.py <raw-export-dir> <output-dir>
"""
import glob
import json
import os
import shutil
import sys


def main() -> int:
    if len(sys.argv) != 3:
        print("usage: export-shots.py <raw-export-dir> <output-dir>")
        return 2
    raw, out = sys.argv[1], sys.argv[2]
    os.makedirs(out, exist_ok=True)

    copied = 0
    manifest = os.path.join(raw, "manifest.json")
    if os.path.exists(manifest):
        with open(manifest, encoding="utf-8") as f:
            data = json.load(f)
        for test in data:
            for att in test.get("attachments", []):
                src = os.path.join(raw, att.get("exportedFileName", ""))
                name = (att.get("suggestedHumanReadableName")
                        or att.get("exportedFileName") or "shot")
                name = name.replace("/", "-").strip()
                if not name.lower().endswith(".png"):
                    name += ".png"
                if os.path.exists(src):
                    shutil.copy(src, os.path.join(out, name))
                    copied += 1
    if copied == 0:
        for path in sorted(glob.glob(os.path.join(raw, "*.png"))):
            shutil.copy(path, os.path.join(out, os.path.basename(path)))
            copied += 1

    names = sorted(os.listdir(out))
    print("screenshots: %d" % len(names))
    for name in names:
        print("  " + name)
    return 0 if names else 1


if __name__ == "__main__":
    sys.exit(main())
