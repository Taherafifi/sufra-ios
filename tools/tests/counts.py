#!/usr/bin/env python3
"""مقامات التستات: العدد المتوقع بيتشتق من الكود، والـskip بيتسمّى.

قرار الناظر في seq300 (٣٠ ديسمبر ٢٠٢٦)، وكلاغه كلام طاهر:

* مفيش مقام ثابت مكتوب في الوركفلو (١١٥٦ / ١٣٦٦ وأمثالهم). العدد المتوقع بيتحسب من الكود:
  عدد دوال `func test…()` في ملفات التارجت، أو في الملفات اللي البوابة بتجمّعها لو التارجت `gate`.
* الشرط: `executed >= expected` وصفر فشل.
* عدد الـskipped بيتسجل في اللوج وفي سطر التقرير.
* أي skip مش مسجّل في `tools/tests/skips.txt` بيفشل الران — الـskip المسموح بيبقى مكتوب بسببه.
* لو الاشتقاق نفسه مش ممكن (تستات مولّدة مش مكتوبة في الكود)، الحد الأدنى الموثّق وقاعدة تحديثه
  في `docs/TEST-COUNTS.md`، والران بيطبع إنه بيستخدم الحد الأدنى ده.

الاستخدام:

    counts.py expected --target unit            # كل SufraTests
    counts.py expected --target ui --only "SufraShotsTests/test02_ManagerScreens"
    counts.py report --target unit --log unit.log --names "MonthCloseGateTests"
    counts.py report --target gate --log .gate-build/gate.log

`--names` هو `unit=` في الوركفلو، و`--only` هو `only=`: اسم كلاس لوحده يعني كل تستاته،
و`Class/method` يعني تست واحد — والاسم اللي مش موجود في الكود فشل، مش صفر.
"""

import argparse
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
DIRS = {"unit": "SufraTests", "ui": "SufraUITests"}

TEST_FUNC = re.compile(r'func (test[A-Za-z0-9_]*)\s*\(\s*\)')
CLASS_DECL = re.compile(r'\b(?:final\s+)?class\s+([A-Za-z0-9_]+)\s*:')
EXEC_LINE = re.compile(r'Executed (\d+) tests?, with (.*)$')
SKIP_CASE = re.compile(r"Test Case '-\[[A-Za-z0-9_.]+\.([A-Za-z0-9_]+) ([A-Za-z0-9_]+)\]' skipped")
PASSED_CASE = re.compile(r"Test Case '-\[[^\]]+\]' passed[^\n]*")
SKIP_SUM = re.compile(r'(\d+) tests? skipped')
FAIL_SUM = re.compile(r'(\d+) failures?')


def rel(path):
    return os.path.relpath(path, ROOT)


def target_files(target):
    """ملفات التارجت زي ما هي على الديسك، نسبةً لجذر الريبو."""
    if target == "gate":
        path = os.path.join(ROOT, "tools", "gate", "files.txt")
        out = []
        with open(path, encoding="utf-8") as fh:
            for line in fh:
                line = line.strip()
                if not line or line.startswith("#"):
                    continue
                if line.startswith("SufraTests/"):
                    out.append(line)
        return out
    folder = os.path.join(ROOT, DIRS[target])
    return sorted(os.path.join(DIRS[target], f) for f in os.listdir(folder) if f.endswith(".swift"))


def read(path):
    try:
        with open(os.path.join(ROOT, path), encoding="utf-8") as fh:
            return fh.read()
    except OSError:
        return None


def tests_in(path):
    text = read(path)
    return [] if text is None else TEST_FUNC.findall(text)


def tests_in_class(path, name):
    """تستات الكلاس ده بس — مش كل تستات الملف.

    الملف الواحد فيه أكتر من كلاس (زي `Door5GapScreensUITests.swift`: الوجبات والأعضاء وحسابي
    وبداية الحساب والمشتريات)، فعدّ الملف كله بيكبّر المقام ويكسّر خطوة الحكم حتى لو كله عدّى.
    """
    text = read(path)
    if text is None:
        return []
    decl = re.compile(r'\b(?:final\s+)?class\s+' + re.escape(name) + r'\s*:')
    lines = text.splitlines()
    start = None
    for i, line in enumerate(lines):
        if decl.search(line):
            start = i
            break
    if start is None:
        return []
    depth, seen, out = 0, False, []
    for line in lines[start:]:
        code = line.split("//")[0]
        if seen:
            for m in TEST_FUNC.finditer(code):
                out.append(m.group(1))
        for ch in code:
            if ch == "{":
                depth += 1
                seen = True
            elif ch == "}":
                depth -= 1
        if seen and depth <= 0:
            break
    return out


def class_files(target, name):
    """الملفات اللي بتعلن الكلاس ده. الكلاس اللي اتقسم على ملفين بيتجمعوا."""
    hits = []
    for path in target_files(target):
        text = read(path)
        if text and re.search(r'\bclass\s+' + re.escape(name) + r'\s*:', text):
            hits.append(path)
    return hits


def expected(target, names=None):
    """العدد المتوقع، ومصدره: (العدد، شرح، خطأ أو None)."""
    files = target_files(target)
    if not names:
        total = sum(len(tests_in(p)) for p in files)
        return total, "كل تستات التارجت: %d ملف" % len(files), None

    total = 0
    parts = []
    for raw in names:
        name = raw.strip()
        if not name:
            continue
        if "/" in name:
            cls, method = name.split("/", 1)
            found = class_files(target, cls)
            if not found:
                return 0, "", "الكلاس «%s» مش موجود في كود التارجت" % cls
            if not any(method in tests_in_class(p, cls) for p in found):
                return 0, "", "الدالة «%s» مش موجودة في الكلاس «%s»" % (method, cls)
            total += 1
            parts.append(name)
        else:
            found = class_files(target, name)
            if not found:
                return 0, "", "الكلاس «%s» مش موجود في كود التارجت" % name
            n = sum(len(tests_in_class(p, name)) for p in found)
            if n == 0:
                return 0, "", "الكلاس «%s» موجود ومفيهوش ولا تست" % name
            total += n
            parts.append("%s=%d" % (name, n))
    return total, "الأسماء المطلوبة: " + "، ".join(parts), None


def declared_skips(target):
    """الـskips المسجّلة في tools/tests/skips.txt للتارجت ده: {«Class/method»: السبب}.

    السطر بلا سبب **مش مسجّل**: القاعدة مكتوبة في الملف، ولازم الأداة تفرضها مش تشرحها. سطر
    من غير `# سبب` بيترجع في `without_reason` عشان التقرير يقول اسمه، ومابيعدّيش.
    """
    path = os.path.join(ROOT, "tools", "tests", "skips.txt")
    out, without_reason = {}, []
    if not os.path.exists(path):
        return out, without_reason
    with open(path, encoding="utf-8") as fh:
        for line in fh:
            body, _, reason = line.partition("#")
            body = body.strip()
            if not body:
                continue
            bits = body.split(None, 1)
            if len(bits) < 2:
                continue
            where, who = bits[0], bits[1].strip()
            if where != target:
                continue
            if reason.strip():
                out[who] = reason.strip()
            else:
                without_reason.append(who)
    return out, without_reason


def wrong_log(target, text):
    """لوج تارجت تاني: أسهل غلطة إن حد يبعت لوج الوحدة للواجهة، فالعدد الكبير يعدّي."""
    bundle = {"unit": "SufraTests", "ui": "SufraUITests"}.get(target)
    if not bundle:
        return None
    if bundle + ".xctest" in text:
        return None
    return "اللوج مفيهوش %s.xctest — ده لوج تارجت تاني" % bundle


def parse_log(text):
    """آخر سطر «Executed N tests» هو الإجمالي: عدد، skips، فشل.

    `skipped` بيرجع `None` لما الملخص مايذكرش العدد خالص — «غير مذكور» مش صفر. Xcode بيسكت عن
    جملة الـskip لما بيبقى صفر، فالسكوت مش دليل؛ والدليل الوحيد اللي بيعدّي هو إن السطر بيقول
    العدد، أو إن مفيش سطر skip في اللوج كله.
    """
    executed, skipped, failures = 0, None, 0
    for line in text.splitlines():
        m = EXEC_LINE.search(line)
        if not m:
            continue
        n = int(m.group(1))
        if n < executed:
            continue
        tail = m.group(2)
        executed = n
        s = SKIP_SUM.search(tail)
        skipped = int(s.group(1)) if s else None
        f = FAIL_SUM.search(tail)
        failures = int(f.group(1)) if f else 0
    named = ["%s/%s" % (m.group(1), m.group(2)) for m in SKIP_CASE.finditer(text)]
    return executed, skipped, failures, named


def main(argv):
    ap = argparse.ArgumentParser(description="مقامات التستات من الكود، وفحص اللوج عليها")
    ap.add_argument("command", choices=["expected", "report"])
    ap.add_argument("--target", required=True, choices=["unit", "ui", "gate"])
    ap.add_argument("--log")
    ap.add_argument("--names", help="unit= : أسماء كلاسات (أو Class/method) مفصولة بفواصل")
    ap.add_argument("--only", help="only= : أسماء كلاسات (أو Class/method) مفصولة بفواصل")
    args = ap.parse_args(argv)

    names = None
    if args.names:
        names = args.names.split(",")
    if args.only:
        names = args.only.split(",")

    want, why, err = expected(args.target, names)
    if err:
        print("counts: " + err, file=sys.stderr)
        return 2

    if args.command == "expected":
        print(want)
        return 0

    if not args.log:
        print("counts: report محتاج --log", file=sys.stderr)
        return 2
    try:
        with open(args.log, encoding="utf-8", errors="replace") as fh:
            text = fh.read()
    except OSError as exc:
        print("counts: مفيش لوج: %s" % exc, file=sys.stderr)
        return 2

    wrong = wrong_log(args.target, text)
    if wrong:
        print("counts: " + wrong, file=sys.stderr)
        return 2

    executed, skipped, failures, named = parse_log(text)
    shown = "غير مذكور" if skipped is None else str(skipped)
    print("counts: target=%s expected=%d executed=%d skipped=%s failures=%d (%s)"
          % (args.target, want, executed, shown, failures, why))

    bad = 0
    if executed == 0:
        print("counts: صفر تست اتنفّذ — الأخضر على صفر تست فشل مش نجاح")
        bad = 1
    if executed < want:
        print("counts: اتنفّذ %d والمتوقع من الكود %d — فلتر غلط أو تستات اتشالت"
              % (executed, want))
        bad = 1
    if failures > 0:
        print("counts: %d فشل — الران مش أخضر" % failures)
        bad = 1

    allowed, without_reason = declared_skips(args.target)
    for who in without_reason:
        print("counts: سطر skip من غير سبب في skips.txt: %s — السبب إلزامي، والسطر مش محسوب"
              % who)
        bad = 1
    if skipped is None:
        # مش بنخمّن صفر: السكوت مش دليل. لو فيه سطر skip في اللوج، الملخص اللي ماذكرش العدد
        # بيسيب skip مخفي — وده فشل. ولو مفيش أي سطر skip، بنقول «غير مذكور» ونكمّل، لأن
        # Xcode بيسكت عن الجملة لما بيبقى صفر (شوف docs/TEST-COUNTS.md).
        if named:
            print("counts: عدد الـskip غير مذكور في الملخص وفيه %d سطر skip — مش هعدّيهم صفر"
                  % len(named))
            bad = 1
        else:
            print("counts: عدد الـskip غير مذكور في الملخص، ومفيش أي سطر skip — مفيش دليل على "
                  "skip، ومش بقول صفر")
    for who in named:
        if who in allowed:
            print("counts: skip مسجّل: %s" % who)
        else:
            print("counts: skip مش مسجّل: %s — سجّله في tools/tests/skips.txt بسببه أو شيله" % who)
            bad = 1
    if skipped is not None and skipped > 0 and not named:
        print("counts: اللوج بيقول %d skip ومش قادر يسمّيهم — skip بلا اسم مرفوض" % skipped)
        bad = 1
    if skipped is not None and skipped != len(named) and named:
        print("counts: عدد الـskip في الملخص %d والمسّمّى %d — اتنين مش متطابقين"
              % (skipped, len(named)))
        bad = 1
    for who in sorted(allowed):
        if who not in named:
            print("counts: skip مسجّل وماحصلش في الران ده: %s" % who)

    # سطور «Test Case … passed» اللي في اللوج نفسه، منقولة حرفيًا زي ما هي. عرض بس:
    # مابتغيّرش العدّ ولا الـskip ولا الفشل ولا كود الخروج، ومابتخترعش اسم ومابتطبعش تست
    # مش موجود في اللوج. الهدف إن اسم البند يبان على صفحة الران من غير ما الوركفلو يتلمس.
    for line in PASSED_CASE.findall(text):
        print(line)

    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
