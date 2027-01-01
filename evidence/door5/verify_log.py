#!/usr/bin/env python3
"""يتحقق إن كل صف في log-1185.csv مطابق للمصدر على SHA معيّن — تشديد بعد مراجعة المحقق.

المفتاح: (ملف، سطر، النص الكامل بعد تطبيع المسافات).
الفحص لكل صف:
  1. الملف موجود في الشجرة بالمسار الكامل (اسم الملف المجرد ما بيتقبلش لو متكرر).
  2. السطر رقم N موجود.
  3. نص الصف بعد التطبيع **يساوي حرفيًا** سلسلة نصية واحدة في السطر ده (بعد استخراج السلاسل من السطر).
  4. لو مفيش مساواة حرفية: يتحسب «حدود كلمة» (النص محاط بحدود غير حرفية) ويُعدّ منفصل.
  5. غير كده: غير مطابق.

    python3 evidence/door5/verify_log.py 394472532bc126dff9cf7b63c9d714f838dbf7b1 evidence/door5/log-1185.csv
كود الخروج 1 لو فيه أي صف غير مطابق أو ملف مفقود.
"""
import csv, re, subprocess, sys, collections

SHA_DEFAULT = '394472532bc126dff9cf7b63c9d714f838dbf7b1'
LIT = re.compile(r'"((?:[^"\\]|\\.)*)"')


def norm(s):
    return re.sub(r'\s+', ' ', s).strip()


def literals(line):
    return [norm(m.group(1)) for m in LIT.finditer(line)]


def boundary_match(text, line_norm):
    # حدود كلمة: النص مش جزء من كلمة أطول (عربي أو لاتيني)
    for m in re.finditer(re.escape(text), line_norm):
        before = line_norm[m.start() - 1] if m.start() > 0 else ' '
        after = line_norm[m.end()] if m.end() < len(line_norm) else ' '
        if not (before.isalnum() or before == '_') and not (after.isalnum() or after == '_'):
            return True
    return False


def main():
    sha = sys.argv[1] if len(sys.argv) > 1 else SHA_DEFAULT
    path = sys.argv[2] if len(sys.argv) > 2 else 'evidence/door5/log-1185.csv'
    rows = list(csv.DictReader(open(path, encoding='utf-8')))
    tree = subprocess.run(['git', 'ls-tree', '-r', '--name-only', sha],
                          capture_output=True, text=True).stdout.split('\n')
    by_base = collections.defaultdict(list)
    for p in tree:
        if p.endswith('.swift'):
            by_base[p.split('/')[-1]].append(p)

    src = {}
    ambiguous = []
    for r in rows:
        f = r['file']
        if f in src:
            continue
        cands = by_base.get(f, [])
        if len(cands) == 1:
            src[f] = subprocess.run(['git', 'show', f'{sha}:{cands[0]}'],
                                    capture_output=True, text=True).stdout.split('\n')
        elif len(cands) > 1:
            ambiguous.append((f, cands))
            src[f] = None
        else:
            src[f] = None

    exact = boundary = 0
    bad = []
    for r in rows:
        lines = src.get(r['file'])
        if lines is None:
            bad.append((r['#'], r['file'], r['line'], 'FILE MISSING/AMBIGUOUS'))
            continue
        n = int(r['line'])
        if not (1 <= n <= len(lines)):
            bad.append((r['#'], r['file'], r['line'], 'LINE OUT OF RANGE'))
            continue
        t = norm(r['text'])
        line = lines[n - 1]
        if t in literals(line):
            exact += 1
        elif boundary_match(t, norm(line)):
            boundary += 1
        else:
            bad.append((r['#'], r['file'], r['line'], norm(line)[:90]))

    # **عدد سطور DOOR5-ITEM PASS في لوج الران لازم يساوي عدد المثبتين في السجل** (قرار main بعد #614):
    # مش أكتر (سطر PASS لبند لسه غير مثبت = السجل متأخر عن الدليل) ومش أقل (بند مثبت بلا سطر PASS
    # في الران ده = دليل ناقص). بيتشغّل بـ --log <مسار test.log>.
    log_path = None
    if '--log' in sys.argv:
        log_path = sys.argv[sys.argv.index('--log') + 1]

    print(f'rows {len(rows)} · files {len({r["file"] for r in rows})} · sha {sha[:7]}')
    print('types', dict(collections.Counter(r['type'] for r in rows)))
    print('status', {f'{k[0]}/{k[1]}': v for k, v in sorted(collections.Counter((r['type'], r['status']) for r in rows).items())})
    print(f'literal match {exact} · boundary match {boundary} · mismatch {len(bad)}')
    for a in ambiguous[:5]:
        print('  AMBIGUOUS', a)
    for b in bad[:20]:
        print('  BAD', b)

    if log_path:
        import os
        passed = set()
        failed = set()
        for raw in open(log_path, encoding='utf-8', errors='replace'):
            m = re.search(r'DOOR5-ITEM (\S+\.swift):(\d+) (PASS|FAIL) ', raw)
            if not m:
                continue
            key = (m.group(1), int(m.group(2)))
            (passed if m.group(3) == 'PASS' else failed).add(key)
        # **نوعان للدليل** (قرار main): صف نوعه DOOR5 بيتأكد من سطر `DOOR5-ITEM`، وصف نوعه
        # «assertion في شيت» بيتأكد من سطر `Test Case … passed` للكلاس/التست المذكور في الـref.
        # أي نوع تالت أو صف مثبت بلا نوع معروف = فشل.
        def ref_class_method(r):
            ref = r.get('ref') or ''
            head = ref.split(' · ')[0]
            if ':' not in head:
                return None, None
            path, _, line = head.partition(':')
            cls = path.split('/')[-1].split('.')[0]
            note = r.get('evidence_note') or ''
            method = None
            for tok in note.split(' · '):
                tok = tok.strip()
                if tok.startswith('test') and ' ' not in tok:
                    method = tok
                    break
            return cls, method

        testcase_lines = open(log_path, encoding='utf-8', errors='replace').read()
        assertion_missing = []
        unknown_type = []
        for r in rows:
            if r['status'] != 'مثبت':
                continue
            et = r.get('evidence_type') or ''
            if et == 'DOOR5':
                continue
            if et in ('assertion في شيت', 'assertion في شاشة'):
                cls, method = ref_class_method(r)
                if not cls:
                    unknown_type.append((r['#'], r['file'], r['line'], 'ref بلا كلاس'))
                    continue
                needle = f"SufraUITests.{cls} {method}]' passed" if method else f"SufraUITests.{cls} "
                if needle not in testcase_lines:
                    assertion_missing.append((r['#'], r['file'], r['line'], needle.strip()))
                continue
            unknown_type.append((r['#'], r['file'], r['line'], et or 'بلا نوع'))

        proven = {(r['file'], int(r['line'])) for r in rows if r['status'] == 'مثبت' and (r.get('evidence_type') == 'DOOR5')}
        # **نطاق المقارنة = بنود المسح بالشاشة** (اللي خطتها كلاس Door5Sweep): الباقي (لقطات/وحدة/وحدة
        # على الرقم) مش بيتسجل بسطر DOOR5-ITEM، والـ٥٧ المثبتين قبل #614 اتحسبوا بسطر assertion
        # مش بسطر DOOR5. فالمقارنة بتتم على نطاق المسح، والباقي بيتحقق من سطوره هو (SHOT-/unit.log).
        plan_path = path.replace('log-1185.csv', 'plan-1185.csv')
        sweep = set()
        try:
            for pr in csv.DictReader(open(plan_path, encoding='utf-8')):
                if pr.get('coverage_kind') == 'تست واجهة مجمّع بالشاشة':
                    sweep.add((pr['file'], int(pr['line'])))
        except FileNotFoundError:
            pass
        proven = proven & sweep if sweep else proven
        print(f'DOOR5-ITEM: pass {len(passed)} · fail {len(failed)} · log {os.path.basename(log_path)}')
        missing = sorted(proven - passed)
        extra = sorted(passed - proven)
        both = sorted(passed & failed)
        if missing:
            print(f'  مثبت بلا سطر PASS في اللوج ({len(missing)}):', missing[:10])
        if extra:
            print(f'  سطر PASS لبند لسه غير مثبت ({len(extra)}):', extra[:10])
        if both:
            print(f'  بند طلع PASS وFAIL في نفس الران ({len(both)}):', both[:10])
        if failed:
            print(f'  بنود سجّلت FAIL ({len(failed)}):', sorted(failed)[:10])
        if assertion_missing:
            print(f'  مثبت بنوع «assertion في شيت» بلا سطر Test Case passed في اللوج ({len(assertion_missing)}):', assertion_missing[:10])
        if unknown_type:
            print(f'  صف مثبت بنوع دليل مش معروف ({len(unknown_type)}):', unknown_type[:10])
        if missing or extra or both or failed or assertion_missing or unknown_type:
            return 1
        print('DOOR5-ITEM مطابق للسجل: كل مثبت له سطر PASS، ومفيش FAIL ولا زيادة')

    return 0 if not bad and not ambiguous else 1


if __name__ == '__main__':
    sys.exit(main())
