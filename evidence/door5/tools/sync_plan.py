import csv, collections, json
import os
ROOT=os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
LOG=os.path.join(ROOT,'evidence/door5/log-1185.csv')
PLAN=os.path.join(ROOT,'evidence/door5/plan-1185.csv')
log={ (r['file'], r['line'], r['text']): r for r in csv.DictReader(open(LOG,encoding='utf-8-sig')) }
plan=list(csv.DictReader(open(PLAN,encoding='utf-8')))
fields=list(plan[0].keys())
missing=0
for p in plan:
    r=log.get((p['file'], p['line'], p['text']))
    if r is None:
        missing+=1
        p['coverage_kind']='غير مغطى'; p['status']='غير مغطى'; continue
    # الأعمدة اللي معناها واحد في الملفين بتتنسخ من السجل: الحالة والدليل والمرجع
    p['status']=r['status']
    p['ref']=r['ref']
    p['ref_type']=r['ref_type']
    p['evidence_note']=r['evidence_note']
    p['evidence_type']=r['evidence_type']
    p['covered_by']=(r['ref'].split(':')[0] + ' · ' + r['file'] + ':' + r['line']) if r['status']=='مثبت' and r['ref'] else ''
    if r['status']=='مثبت':
        p['coverage_kind']='مثبت بدليله'
    elif r['evidence_note'].startswith('متوقف بسبب'):
        p['coverage_kind']='متوقف بسبب (موثّق)'
    else:
        p['coverage_kind']='غير مغطى'
with open(PLAN,'w',encoding='utf-8',newline='') as fh:
    w=csv.DictWriter(fh,fieldnames=fields); w.writeheader(); w.writerows(plan)
c=collections.Counter(p['coverage_kind'] for p in plan)
s=collections.Counter(p['status'] for p in plan)
print(json.dumps({'total':len(plan),'plan_rows_without_log_row':missing,'coverage_kind':dict(c),'status':dict(s)}, ensure_ascii=False))
