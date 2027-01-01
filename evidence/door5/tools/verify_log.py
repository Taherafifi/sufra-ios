#!/usr/bin/env python3
"""يتحقق إن كل صف في السجل (file, line, text) موجود حرفيًا في سطر الملف عند SHA معيّن.

التشغيل من جذر الريبو:  python3 evidence/door5/tools/verify_log.py [SHA]
افتراضي SHA = 394472532bc126dff9cf7b63c9d714f838dbf7b1 (الكود اللي السجل اتبنى عليه).
الشرط: نص البند يطابق نص سطر واحد بالكامل بعد ضغط المسافات (مساواة حرفية، مش «محتوى داخل»).
لو السطر مش مطابق، بيدوّر في نافذة ±2/+4 سطور وبيسجّلها كـwindow، وأي حاجة برّه الاتنين بتتسجّل BAD.
"""
import json, re, subprocess, sys, os, csv

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
SHA = sys.argv[1] if len(sys.argv) > 1 else '394472532bc126dff9cf7b63c9d714f838dbf7b1'
rows = list(csv.DictReader(open(os.path.join(ROOT, 'evidence/door5/log-1185.csv'), encoding='utf-8-sig')))

def norm(s):
    return re.sub(r'\s+', ' ', s).strip()

files = sorted({r['file'] for r in rows})
tree = subprocess.run(['git', 'ls-tree', '-r', '--name-only', SHA], capture_output=True, text=True).stdout.split('\n')
path_by_base = {p.split('/')[-1]: p for p in tree if p.endswith('.swift')}
src = {}
for f in files:
    p = path_by_base.get(f)
    src[f] = subprocess.run(['git', 'show', f'{SHA}:{p}'], capture_output=True, text=True).stdout.split('\n') if p else None

ok = win = 0
bad, nofile = [], []
for r in rows:
    lines = src.get(r['file'])
    if lines is None:
        nofile.append(r['file']); continue
    n = len(lines); L = int(r['line']); t = norm(r['text'])
    if 1 <= L <= n and t in norm(lines[L - 1]):
        ok += 1; continue
    lo, hi = max(1, L - 2), min(n, L + 4)
    if t in norm(' '.join(lines[lo - 1:hi])):
        win += 1; continue
    bad.append((r['file'], L, r['text'][:50], norm(lines[L - 1])[:80] if 1 <= L <= n else 'OUT'))

print(json.dumps({'sha': SHA, 'rows': len(rows), 'exact-line': ok, 'window': win,
                  'bad': len(bad), 'missing_files': len(set(nofile))}, ensure_ascii=False))
for b in bad[:20]:
    print('  BAD', b)
