#!/usr/bin/env python3
"""تقرير تغطية لملفات الكتابة بالاسم.

`project.yml` كان بيقفل جمع التغطية (`gatherCoverageData: false`)، فالرقم الوحيد اللي كان
موجود هو عدد الاختبارات — والعدد ده بيكبر في المحركات السهلة أسرع من مسارات الكتابة الصعبة
ومفيش رقم بيبان للانحراف. النسبة العامة ما بتنفعش لأنها بتتغش بالشاشات: مية شاشة بتغطي
الملفات اللي مش بتكتب حاجة.

السكربت ده بياخد تقرير xccov JSON:

    xcrun xccov view --report --json Unit.xcresult > coverage.json
    python3 Tools/write_coverage.py coverage.json

وبيطبع ملفات الكتابة لوحدها بالاسم: `AppModel*.swift` و`Models.swift` و`StockEngine.swift`،
من الأقل تغطية للأعلى. ولو ملف من دول مش موجود في التقرير خالص، بيقول كده ويفشل — لأن ملف
كتابة بيختفي من التقرير أخطر من رقمه.

    python3 Tools/write_coverage.py --self-test

بيتأكد إن الاختيار صح وإن الغياب بيتقال.
"""

import glob
import json
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# ملفات الكتابة: كل حاجة بتمسك المستند وتغيّره.
WRITE_PATTERNS = ["Sufra/AppModel*.swift", "Sufra/Models.swift", "Sufra/StockEngine.swift"]


def write_files(root=ROOT):
    """أسماء ملفات الكتابة اللي المفروض تكون في التقرير."""
    names = set()
    for pattern in WRITE_PATTERNS:
        for path in glob.glob(os.path.join(root, pattern)):
            names.add(os.path.basename(path))
    return sorted(names)


def rows(report):
    """(الملف، التغطية) لكل ملف في تقرير xccov، بأول ظهور للملف."""
    out = []
    seen = set()
    for target in report.get("targets", []):
        for entry in target.get("files", []):
            name = os.path.basename(entry.get("path") or entry.get("name") or "")
            if not name or name in seen:
                continue
            seen.add(name)
            coverage = entry.get("lineCoverage")
            if coverage is None:
                continue
            out.append((name, float(coverage)))
    return out


def table(report, expected):
    """سطور الجدول لملفات الكتابة، من الأقل للأعلى، ومعاها الملفات الغايبة."""
    found = {name: value for name, value in rows(report)}
    present = [(name, found[name]) for name in expected if name in found]
    missing = [name for name in expected if name not in found]
    present.sort(key=lambda item: item[1])
    return present, missing


def print_report(report, expected):
    present, missing = table(report, expected)
    print("write-path coverage, by name (lowest first)")
    print("%-32s %8s" % ("file", "lines"))
    for name, value in present:
        print("%-32s %7.1f%%" % (name, value * 100))
    if missing:
        print("")
        print("MISSING from the report: " + ", ".join(missing))
    if not present and not missing:
        print("(التقرير فاضي: مفيش ملفات)")
    return len(missing)


def self_test():
    """اختبار السكربت نفسه: بيختار ملفات الكتابة بس، وبيقول الغايب."""
    report = {
        "targets": [
            {
                "name": "Sufra.app",
                "files": [
                    {"path": "Sufra/AppModel.swift", "lineCoverage": 0.5},
                    {"path": "Sufra/AppModelDoc.swift", "lineCoverage": 0.25},
                    {"path": "Sufra/Models.swift", "lineCoverage": 0.75},
                    {"path": "Sufra/HomeView.swift", "lineCoverage": 0.9},
                    {"path": "Sufra/MealsView.swift", "lineCoverage": 0.1},
                ],
            }
        ]
    }
    expected = ["AppModel.swift", "AppModelDoc.swift", "Models.swift", "StockEngine.swift"]
    present, missing = table(report, expected)

    assert [name for name, _ in present] == ["AppModelDoc.swift", "AppModel.swift", "Models.swift"], \
        "الجدول لازم يكون ملفات الكتابة بس، من الأقل للأعلى: %r" % (present,)
    assert missing == ["StockEngine.swift"], "الملف الغايب لازم يتقال: %r" % (missing,)
    assert not any(name.endswith("View.swift") for name, _ in present), "الشاشات مش ملفات كتابة"

    empty = {"targets": []}
    empty_present, empty_missing = table(empty, expected)
    assert empty_present == [] and len(empty_missing) == len(expected), "تقرير فاضي = كل الملفات غايبة"

    print("self-test ok: %d write files found, %d missing; empty report says %d missing"
          % (len(present), len(missing), len(empty_missing)))
    return 0


def main(argv):
    if "--self-test" in argv:
        return self_test()
    if len(argv) < 2:
        print("usage: write_coverage.py <xccov-report.json> | --self-test")
        return 2
    path = argv[1]
    try:
        with open(path, encoding="utf-8") as handle:
            report = json.load(handle)
    except (OSError, ValueError) as problem:
        print("مفيش تقرير تغطية مقروء (%s): %s" % (path, problem))
        return 0
    missing = print_report(report, write_files())
    return 1 if missing else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
