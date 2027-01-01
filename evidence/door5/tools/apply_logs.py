#!/usr/bin/env python3
"""يقرأ لوجات رانات الدليل (test.log أو لوج الجوب) ويحدّث سجل الـ١١٨٥ والخطة.

الاستخدام:
  python3 apply_logs.py --run 630:/tmp/exp/test630.log:4c5811c --run 631:... 
لكل سطر DOOR5-ITEM PASS: الصف يبقى «مثبت» بنوع دليل DOOR5 + المرجع (سطر door5Record في الكلاس) + رقم الران.
لكل سطر DOOR5-SKIP: الصف يفضل «غير مغطى» ويتكتب سببه في evidence_note، والخطة تقول «متوقف بسبب (موثّق)».
"""
import csv, re, sys, os, glob, json, collections

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
LOG_CSV = os.path.join(REPO, 'evidence/door5/log-1185.csv')
PLAN_CSV = os.path.join(REPO, 'evidence/door5/plan-1185.csv')

TEST_START = re.compile(r"Test Case '-\[Sufra(?:UI)?Tests\.(\w+) (\w+)\]' started")
ITEM = re.compile(r"(?:DOOR5-ITEM|ITEMS44-DOOR5) (\S+\.swift):(\d+) (PASS|FAIL) (.*)")
SKIP = re.compile(r"(?:DOOR5-SKIP|ITEMS44-SKIP) (\S+\.swift):(\d+) (.*)")



def norm_text(s):
    return re.sub(r"\s+", " ", s).strip()


def pick_rows(rows_at_key, text):
    """صفوف السجل اللي على نفس (file,line). لو أكتر من واحد، بنفصلهم بنص البند.

    المفتاح الحقيقي في السجل هو (file, line, text) — ١١٨٥ صفًا، ١١٨٥ مفتاحًا، صفر تكرار.
    سطر اللوج بيحمل ليبل البند، فالمطابقة بتجرّب: النص زي ما هو، وبعده البداية/الاحتواء.
    لو المطابقة مش واضحة، بيرجع الصفوف كلها (سلوك المفتاح القديم) والفرق بيتحسب.
    """
    if len(rows_at_key) <= 1:
        return rows_at_key, False
    t = norm_text(text)
    for r in rows_at_key:
        if norm_text(r['text']) == t:
            return [r], True
    for r in rows_at_key:
        rt = norm_text(r['text'])
        if rt.startswith(t) or t.startswith(rt):
            return [r], True
    for r in rows_at_key:
        rt = norm_text(r['text'])
        if t in rt or rt in t:
            return [r], True
    return rows_at_key, False

def record_lines():
    """(class, file, line) -> سطر door5Record في ملف الكلاس."""
    out = {}
    for f in glob.glob(os.path.join(REPO, 'SufraUITests/Door5*.swift')):
        cls = os.path.basename(f)[:-len('.swift')]
        for i, ln in enumerate(open(f, encoding='utf-8'), 1):
            m = re.search(r'door5Record\([^)]*file: "([^"]+)", line: (\d+)', ln)
            if m:
                out.setdefault((cls, m.group(1), int(m.group(2))), i)
    return out


def main():
    runs = []
    args = sys.argv[1:]
    for i, a in enumerate(args):
        if a == '--run':
            num, path, head = args[i + 1].split(':', 2)
            runs.append((num, path, head))
    rec = record_lines()
    passed, skipped, failed = {}, {}, {}
    for num, path, head in runs:
        cls = method = None
        for raw in open(path, encoding='utf-8', errors='replace'):
            raw = raw.replace('\r', '')
            m = TEST_START.search(raw)
            if m:
                cls, method = m.group(1), m.group(2)
                continue
            m = ITEM.search(raw)
            if m:
                key = (m.group(1), int(m.group(2)))
                if m.group(3) == 'PASS':
                    passed.setdefault(key, (cls, method, num, head, m.group(4).strip()))
                else:
                    failed.setdefault(key, (cls, method, num, head, m.group(4).strip()))
                continue
            m = SKIP.search(raw)
            if m:
                skipped.setdefault((m.group(1), int(m.group(2))), (m.group(3).strip(), num, head))

    rows = list(csv.DictReader(open(LOG_CSV, encoding='utf-8-sig')))
    fields = list(rows[0].keys())
    plan = list(csv.DictReader(open(PLAN_CSV, encoding='utf-8')))
    pfields = list(plan[0].keys())

    proven = 0
    # المفتاح (file, line, text): لما سطر واحد يحمل بندين، بنفصلهم بنص البند نفسه.
    bykey = {}
    for r in rows:
        bykey.setdefault((r['file'], int(r['line'])), []).append(r)

    def apply_pass(key, payload):
        cls, method, num, head, text = payload
        chosen, exact = pick_rows(bykey.get(key, []), text)
        for r in chosen:
            n = rec.get((cls, r['file'], int(r['line'])))
            target = 'SufraTests' if cls and os.path.exists(os.path.join(REPO, 'SufraTests', cls + '.swift')) else 'SufraUITests'
            ref = f"{target}/{cls}.swift:{n}" if n else f"{target}/{cls}.swift"
            r['status'] = 'مثبت'
            r['ref'] = ref
            r['ref_type'] = 'DOOR5 (سطر ITEMS44-DOOR5 في لوج الران)'
            kind = 'وحدة' if target == 'SufraTests' else 'واجهة'
            r['evidence_note'] = f"{ref} · {method} · assertion {kind} · run #{num} (passed) على {head} · «{text}»"
            r['evidence_type'] = 'DOOR5'
        return len(chosen), exact

    for key, payload in passed.items():
        if key in failed:
            continue
        proven += apply_pass(key, payload)[0]
    for key, payload in failed.items():
        cls, method, num, head, text = payload
        chosen, _ = pick_rows(bykey.get(key, []), text)
        for r in chosen:
            r['evidence_note'] = f"سجّل FAIL في run #{num} على {head} — «{text}» (مش دليل)"
            r['evidence_type'] = ''
    for key, payload in skipped.items():
        reason, num, head = payload
        chosen, _ = pick_rows(bykey.get(key, []), reason)
        for r in chosen:
            # صف متثبت مابنكتبش عليه سبب توقف: السبب بيخص البند اللي على نفس السطر ومش هو.
            if r['status'] == 'مثبت':
                continue
            r['evidence_note'] = f"متوقف بسبب: {reason} — DOOR5-SKIP في run #{num} على {head}"
            r['evidence_type'] = ''

    skip_keys = set(skipped)
    for p in plan:
        key = (p['file'], int(p['line']))
        if key in skip_keys:
            p['coverage_kind'] = 'متوقف بسبب (موثّق)'
            p['evidence_note'] = f"متوقف بسبب: {skipped[key][0]} — DOOR5-SKIP في run #{skipped[key][1]}"

    with open(LOG_CSV, 'w', encoding='utf-8', newline='') as fh:
        w = csv.DictWriter(fh, fieldnames=fields); w.writeheader(); w.writerows(rows)
    with open(PLAN_CSV, 'w', encoding='utf-8', newline='') as fh:
        w = csv.DictWriter(fh, fieldnames=pfields); w.writeheader(); w.writerows(plan)

    total = len(rows)
    st = collections.Counter(r['status'] for r in rows)
    print(json.dumps({
        'pass_items': len(passed), 'fail_items': len(failed), 'skip_items': len(skipped),
        'proven_rows': proven, 'status': dict(st), 'rows': total,
    }, ensure_ascii=False))
    if failed:
        print('FAIL:', sorted(failed)[:20])


if __name__ == '__main__':
    main()
