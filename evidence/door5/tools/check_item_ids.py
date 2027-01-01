#!/usr/bin/env python3
"""فحص ثابت: كل سطر دليل في التستات لازم يكون له معرّف في المانيفست.

بيقرأ `evidence/door5/manifest-1185.csv` ويدوّر في `SufraUITests/Door5*.swift` و
`SufraTests/Door5Unit*.swift` على كل سطر بيتطبع كدليل، ويتأكد إن (file, line) بتاعه
موجود في المانيفست — لأن الكتالوج بيرجّع `UNMAPPED` لو مش موجود، و`verify_1185.py`
بيرصدها كمعرّف غريب بعد الران. الفحص هنا بيمنع الاكتشاف بعد الران.

التشغيل من جذر الريبو: python3 evidence/door5/tools/check_item_ids.py
"""
import csv, glob, os, re, sys, collections

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
MANIFEST = os.path.join(ROOT, 'evidence/door5/manifest-1185.csv')

UI_CALL = re.compile(r'door5Record(?:Tab)?\([^)]*?file: "([^"]+)", line: (\d+)')
SKIP_CALL = re.compile(r'door5Skip\(file: "([^"]+)", line: (\d+)')
UNIT_CALL = re.compile(r'\brecord\("([^"]+)", (\d+),')


def main():
    man = list(csv.DictReader(open(MANIFEST, encoding='utf-8-sig')))
    keys = collections.defaultdict(list)
    for r in man:
        keys[(r['file'], int(r['line']))].append(r['id'])
    calls = []
    for p in sorted(glob.glob(os.path.join(ROOT, 'SufraUITests/Door5*.swift'))):
        src = open(p, encoding='utf-8').read().split('\n')
        for i, ln in enumerate(src, 1):
            for rx in (UI_CALL, SKIP_CALL):
                for m in rx.finditer(ln):
                    calls.append((os.path.relpath(p, ROOT), i, m.group(1), int(m.group(2))))
    for p in sorted(glob.glob(os.path.join(ROOT, 'SufraTests/Door5Unit*.swift'))):
        src = open(p, encoding='utf-8').read().split('\n')
        for i, ln in enumerate(src, 1):
            for m in UNIT_CALL.finditer(ln):
                calls.append((os.path.relpath(p, ROOT), i, m.group(1), int(m.group(2))))

    unmapped = [c for c in calls if (c[2], c[3]) not in keys]
    covered = {(c[2], c[3]) for c in calls if (c[2], c[3]) in keys}
    multi = {(c[2], c[3]) for c in calls if len(keys.get((c[2], c[3]), [])) > 1}
    print(f'call_sites={len(calls)} distinct_keys={len({(c[2], c[3]) for c in calls})} '
          f'mapped={len(covered)} keys_with_2_items={len(multi)} unmapped={len(unmapped)}')
    for c in unmapped[:40]:
        print('  UNMAPPED', c)
    return 1 if unmapped else 0


if __name__ == '__main__':
    sys.exit(main())
