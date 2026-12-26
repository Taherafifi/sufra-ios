#!/usr/bin/env python3
"""Write shots/manifest.txt: the name a shot was given → the file it landed in.

`xcrun xcresulttool export attachments` writes the attachment payloads under their
UUID names and drops the human name the test set (`04-closing-with-shortfall`), so
nothing in the artifact says which PNG is which shot. The UI tests print
`SHOT-HASH: <name> <md5 of the PNG bytes>` next to every attachment; this script
recomputes that md5 for each exported file and writes the table.

Usage: shots-manifest.py <test.log> <shots dir>
"""
import hashlib
import os
import re
import sys

HASH_LINE = re.compile(r"SHOT-HASH: (\S+) ([0-9a-f]{32})")


def main() -> int:
    if len(sys.argv) != 3:
        print("usage: shots-manifest.py <test.log> <shots dir>")
        return 2
    log_path, shots_dir = sys.argv[1], sys.argv[2]
    named = {}
    if os.path.exists(log_path):
        with open(log_path, encoding="utf-8", errors="ignore") as f:
            for line in f:
                m = HASH_LINE.search(line)
                if m:
                    named[m.group(2)] = m.group(1)
    rows = []
    for name in sorted(os.listdir(shots_dir)):
        if not name.endswith(".png"):
            continue
        path = os.path.join(shots_dir, name)
        digest = hashlib.md5(open(path, "rb").read()).hexdigest()
        rows.append((named.get(digest, "?"), name, digest))
    out_path = os.path.join(shots_dir, "manifest.txt")
    with open(out_path, "w", encoding="utf-8") as out:
        out.write("name\tfile\tmd5\n")
        for row in rows:
            out.write("\t".join(row) + "\n")
    print("manifest rows:", len(rows), "named:", sum(1 for r in rows if r[0] != "?"))
    return 0


if __name__ == "__main__":
    sys.exit(main())
