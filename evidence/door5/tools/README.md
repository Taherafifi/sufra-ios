# مولّدات السجل والخطة والخريطة

كل الأرقام في `log-1185.md` بتطلع من الملفات دي، وكلها بتشتغل من جذر الريبو:

- `apply_logs.py` — بيقرأ لوجات الرانات ويحدّث `log-1185.csv` (مثبت / سبب توقف). الاستخدام:
  `python3 evidence/door5/tools/apply_logs.py --run 696:/path/unit.log:a2c1bd4`
- `sync_plan.py` — بينسخ status/ref/evidence من السجل للخطة، ويحسب `coverage_kind` و`covered_by`.
  `covered_by` عمود مشتق هنا فقط (سطر ١٩)، مش عمود في ترويسة السجل.
- `build_keymap.py` (في المجلد الأب) — بيبني `key-map.csv` و`rejected-keys.csv` من السجل + `run-lines/`.
- `verify_log.py` — بيتحقق إن كل صف (file, line, text) مطابق حرفيًا لسطر الملف عند SHA.
  `python3 evidence/door5/tools/verify_log.py 3944725`

الترتيب: apply_logs → sync_plan → build_keymap → verify_log.
