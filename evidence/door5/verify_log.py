#!/usr/bin/env python3
"""يتحقق إن كل صف في log-1185.csv مطابق للمصدر على SHA معيّن.

المفتاح: (ملف، سطر، النص الكامل بعد تطبيع المسافات).
الفحص: نص الصف بعد التطبيع لازم يكون موجودًا حرفيًا في سطر المصدر اللي عليه رقم السطر ده.

    python3 evidence/door5/verify_log.py 394472532bc126dff9cf7b63c9d714f838dbf7b1

بيطبع: عدد الصفوف، المطابق، غير المطابق (بالاسم)، والملفات المفقودة. كود خروج 1 لو فيه أي عدم مطابقة.
"""
import csv, re, subprocess, sys, collections

def norm(s):
    return re.sub(r'\s+', ' ', s).strip()

def main():
    sha = sys.argv[1] if len(sys.argv) > 1 else '394472532bc126dff9cf7b63c9d714f838dbf7b1'
    path = sys.argv[2] if len(sys.argv) > 2 else 'evidence/door5/log-1185.csv'
    rows = list(csv.DictReader(open(path, encoding='utf-8')))
    tree = subprocess.run(['git', 'ls-tree', '-r', '--name-only', sha],
                          capture_output=True, text=True).stdout.split('\n')
    by_base = {}
    for p in tree:
        if p.endswith('.swift'):
            by_base.setdefault(p.split('/')[-1], p)
    src = {}
    for r in rows:
        f = r['file']
        if f not in src:
            p = by_base.get(f)
            src[f] = subprocess.run(['git', 'show', f'{sha}:{p}'],
                                    capture_output=True, text=True).stdout.split('\n') if p else None
    ok = 0
    bad = []
    for r in rows:
        lines = src.get(r['file'])
        if lines is None:
            bad.append((r['#'], r['file'], r['line'], 'FILE MISSING'))
            continue
        n = int(r['line'])
        t = norm(r['text'])
        if 1 <= n <= len(lines) and t in norm(lines[n - 1]):
            ok += 1
        else:
            bad.append((r['#'], r['file'], r['line'], norm(lines[n - 1])[:90] if 1 <= n <= len(lines) else 'LINE OUT OF RANGE'))
    types = collections.Counter(r['type'] for r in rows)
    status = collections.Counter((r['type'], r['status']) for r in rows)
    print(f'rows {len(rows)} · files {len({r["file"] for r in rows})} · sha {sha[:7]}')
    print('types', dict(types))
    print('status', {f'{k[0]}/{k[1]}': v for k, v in sorted(status.items())})
    print(f'key match {ok} · mismatch {len(bad)}')
    for b in bad[:20]:
        print('  BAD', b)
    return 0 if not bad else 1

if __name__ == '__main__':
    sys.exit(main())
