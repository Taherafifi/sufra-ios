#!/usr/bin/env python3
"""يبني key-map.csv وrejected-keys.csv من السجل + سطور الرانات المنشورة في run-lines/.

المفتاح (file, line) هو مفتاح سطر اللوج. الصف في السجل مفتاحه (file, line, text).
- key-map.csv: كل مفتاح PASS في run-lines وله صف/صفوف في السجل — بعدد الصفوف وأرقامها والرانات،
  وعمود proven_rows بأرقام الصفوف اللي حالتها «مثبت» دلوقتي (مش كل صف على المفتاح مثلبت: ممكن السطر
  يخص بند تاني على نفس السطر، زي #352 على AccountsView.swift:338).
- rejected-keys.csv: كل مفتاح PASS في run-lines ومفيش له صف في السجل — مرفوض، والسبب مكتوب.
التشغيل: python3 evidence/door5/build_keymap.py   (من جذر الريبو)
"""
import csv, re, glob, os, collections

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
PASS = re.compile(r"(?:ITEMS44-DOOR5|DOOR5-ITEM) (\S+\.swift):(\d+) PASS")
rows = list(csv.DictReader(open(os.path.join(REPO, 'evidence/door5/log-1185.csv'), encoding='utf-8-sig')))
by = collections.defaultdict(list)
for r in rows:
    by[(r['file'], int(r['line']))].append(r)

runs = collections.defaultdict(set)
for f in sorted(glob.glob(os.path.join(REPO, 'evidence/door5/run-lines/run*.txt'))):
    rn = re.search(r'run(\d+)\.txt', f).group(1)
    for ln in open(f, encoding='utf-8', errors='replace'):
        m = PASS.search(ln)
        if m:
            runs[(m.group(1), int(m.group(2)))].add(rn)

def srt(xs):
    return sorted(xs, key=lambda x: int(x))

matched, rejected = [], []
for k in sorted(runs):
    rl = srt(runs[k])
    rs = by.get(k, [])
    if rs:
        pv = [r['#'] for r in rs if r['status'] == 'مثبت']
        matched.append([k[0], str(k[1]), str(len(rs)), '|'.join(r['#'] for r in rs), '|'.join(rl), '|'.join(pv)])
    else:
        rejected.append([k[0], str(k[1]), '|'.join(rl),
                         'مفيش صف في السجل على (file,line) ده — سطر اللوج بيشير لرقم بند أو لسطر غلط، فالسطر مش دليل على أي صف'])

with open(os.path.join(REPO, 'evidence/door5/key-map.csv'), 'w', encoding='utf-8', newline='') as fh:
    w = csv.writer(fh); w.writerow(['file', 'line', 'rows_at_key', 'row_numbers', 'runs', 'proven_rows']); w.writerows(matched)
with open(os.path.join(REPO, 'evidence/door5/rejected-keys.csv'), 'w', encoding='utf-8', newline='') as fh:
    w = csv.writer(fh); w.writerow(['file', 'line', 'runs', 'reason']); w.writerows(rejected)

refs = sum(int(r[2]) for r in matched)
proven_refs = sum(len([x for x in r[5].split('|') if x]) for r in matched)
print({'pass_keys': len(runs), 'matched_keys': len(matched), 'row_refs': refs, 'proven_row_refs': proven_refs, 'rejected_keys': len(rejected),
       'by_rows_at_key': dict(collections.Counter(r[2] for r in matched))})
