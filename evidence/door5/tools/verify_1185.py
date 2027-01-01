#!/usr/bin/env python3
"""يتحقق إن اللوج الأصلي فيه سطر صريح لكل بند من الـ١١٨٥، بمقارنة **معرّفات البنود** لا عدّ سطور.

صيغة سطر الدليل (لازم تكون بالظبط كده):
    ITEMS44-ITEM <id> <file>:<line> PASS|FAIL|SKIP <النص أو سبب التوقف>

الاستخدام:
    python3 evidence/door5/tools/verify_1185.py --log run123.test.log --log run123.unit.log
    python3 evidence/door5/tools/verify_1185.py --selftest      # فحص ذاتي للمنطق على لوج صناعي

الخروج: 0 لو صفر مفقود وصفر مكرر وصفر غريب وصفر بلا نتيجة، وغير كده 1.
"""
import argparse, collections, csv, json, os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
MANIFEST = os.path.join(ROOT, 'evidence/door5/manifest-1185.csv')
LINE = re.compile(r'^ITEMS44-ITEM (\S+) (\S+\.swift):(\d+) (PASS|FAIL|SKIP)(?: (.*))?$')


def load_manifest(path=MANIFEST):
    rows = list(csv.DictReader(open(path, encoding='utf-8-sig')))
    return {r['id']: r for r in rows}, rows


def scan(logs):
    """يرجع {id: [ (result, source_log, log_line_no, note) ]} لكل سطر دليل صالح، وعدد الأسطر المشوّهة."""
    hits = collections.defaultdict(list)
    malformed = []
    for path in logs:
        for n, raw in enumerate(open(path, encoding='utf-8', errors='replace'), 1):
            s = raw.rstrip('\n').rstrip('\r')
            if 'ITEMS44-ITEM' not in s:
                continue
            m = LINE.match(s.strip())
            if not m:
                malformed.append((path, n, s[:120]))
                continue
            hits[m.group(1)].append((m.group(4), path, n, m.group(2), int(m.group(3)), (m.group(5) or '').strip()))
    return hits, malformed


def check(hits, malformed, manifest):
    ids = set(manifest)
    missing = sorted(ids - set(hits), key=lambda x: int(x))
    foreign = sorted(set(hits) - ids, key=lambda x: int(x))
    duplicated = sorted([i for i, v in hits.items() if len(v) > 1 and i in ids], key=lambda x: int(x))
    wrong_key = []
    for i in ids & set(hits):
        m = manifest[i]
        for h in hits[i]:
            if (h[3], h[4]) != (m['file'], int(m['line'])):
                wrong_key.append((i, f'{h[3]}:{h[4]}', f"{m['file']}:{m['line']}"))
    results = collections.Counter(hits[i][0][0] for i in ids & set(hits))
    skips = collections.Counter(h[5] for i in ids & set(hits) for h in hits[i] if h[0] == 'SKIP')
    no_result = sorted([i for i in ids & set(hits) if not hits[i][0][0] in ('PASS', 'FAIL', 'SKIP')], key=lambda x: int(x))
    ok = not (missing or foreign or duplicated or wrong_key or malformed or no_result)
    return {
        'expected': len(ids), 'found': len(ids & set(hits)),
        'pass': results['PASS'], 'fail': results['FAIL'], 'skip': results['SKIP'],
        'missing': len(missing), 'missing_ids': missing[:20],
        'duplicated': len(duplicated), 'duplicated_ids': duplicated[:20],
        'foreign': len(foreign), 'foreign_ids': foreign[:20],
        'wrong_key': len(wrong_key), 'wrong_key_sample': wrong_key[:10],
        'no_result': len(no_result), 'malformed': len(malformed), 'malformed_sample': malformed[:5],
        'skip_reasons': len(skips), 'top_skip_reasons': skips.most_common(5),
        'ok': ok,
    }


def selftest():
    """لوج صناعي: كامل → ok، وناقص واحد + مكرر واحد + معرّف غريب → يترصدوا."""
    manifest, rows = load_manifest()
    tmp_ok = '/tmp/selftest_complete.log'
    tmp_bad = '/tmp/selftest_broken.log'
    with open(tmp_ok, 'w', encoding='utf-8') as fh:
        for r in rows:
            fh.write(f"ITEMS44-ITEM {r['id']} {r['file']}:{r['line']} PASS {r['text'][:40]}\n")
    with open(tmp_bad, 'w', encoding='utf-8') as fh:
        for i, r in enumerate(rows):
            if i == 0:
                continue                     # ناقص
            fh.write(f"ITEMS44-ITEM {r['id']} {r['file']}:{r['line']} PASS {r['text'][:40]}\n")
            if i == 1:
                fh.write(f"ITEMS44-ITEM {r['id']} {r['file']}:{r['line']} PASS مكرر\n")
        fh.write("ITEMS44-ITEM 99999 Nope.swift:1 PASS غريب\n")
    a = check(*scan([tmp_ok]), manifest)
    b = check(*scan([tmp_bad]), manifest)
    print(json.dumps({'complete_log': {'ok': a['ok'], 'found': a['found'], 'pass': a['pass']},
                      'broken_log': {'ok': b['ok'], 'missing': b['missing'], 'duplicated': b['duplicated'],
                                     'foreign': b['foreign']}}, ensure_ascii=False))
    return 0 if (a['ok'] and b['missing'] == 1 and b['duplicated'] == 1 and b['foreign'] == 1) else 1


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--log', action='append', default=[])
    ap.add_argument('--selftest', action='store_true')
    a = ap.parse_args()
    if a.selftest:
        sys.exit(selftest())
    if not a.log:
        print('لازم --log واحد أو أكتر، أو --selftest')
        sys.exit(2)
    manifest, _ = load_manifest()
    res = check(*scan(a.log), manifest)
    print(json.dumps(res, ensure_ascii=False, indent=1))
    sys.exit(0 if res['ok'] else 1)


if __name__ == '__main__':
    main()
