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

    print(f'rows {len(rows)} · files {len({r["file"] for r in rows})} · sha {sha[:7]}')
    print('types', dict(collections.Counter(r['type'] for r in rows)))
    print('status', {f'{k[0]}/{k[1]}': v for k, v in sorted(collections.Counter((r['type'], r['status']) for r in rows).items())})
    print(f'literal match {exact} · boundary match {boundary} · mismatch {len(bad)}')
    for a in ambiguous[:5]:
        print('  AMBIGUOUS', a)
    for b in bad[:20]:
        print('  BAD', b)
    return 0 if not bad and not ambiguous else 1


if __name__ == '__main__':
    sys.exit(main())
