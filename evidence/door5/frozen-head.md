# الهيد المجمد — باب ٥ (الدفعة: الـ٥٩ سويتش + تثبيت السجل)

**القاعدة الأساسية:** الهيد بيتجمد بعد الدفع، والران الواحدة بتتحاكم على الهيد ده بالظبط. أي تعديل بعده = هيد جديد وران جديدة.

## الأب

`18abf2e` — باتش `door5-all-tests-786a54f2` (١٢ ملف، صافي التغيير ملف واحد جديد `SufraUITests/Door5GapRemainingUITests.swift`، ١٨٦ سطر؛ الـ١١ التانيين مطابقين حرفيًا). أبوه `8f40c69`.

## اللي في الدفعة (١٥ ملف · +٣١٢/−١٠٠)

**كود التطبيق — DEBUG فقط:**
- `Sufra/AppModel.swift` — ٧ سويتشات ديمو جديدة + توسيع `SUFRA_DEMO_ARCHIVE`.
- `Sufra/AppModelInvites.swift` — `SUFRA_DEMO_ADMIN` (لوحة الأدمن في الديمو).

**السجل والخطة والمانيفست والكتالوج:**
- `evidence/door5/log-1185.csv` · `plan-1185.csv` · `manifest-1185.csv` — تثبيت ١٥ صفًا على أرقام السطور الحالية.
- `SufraUITests/Door5ItemCatalog.swift` · `SufraTests/Door5ItemCatalog.swift` — مولّدين من المانيفست بعد التثبيت.

**التستات اللي كانت بتشير للأرقام القديمة:** `Door5GapBatch2UITests` · `Door5GapScreensUITests` · `Door5SheetChangeEmailUITests` · `Door5SheetStatementUITests` · `Door5SweepAccountViewUITests` · `Door5SweepAccountsViewUITests`.

**الدليل:** `evidence/door5/axes-table.md` (المحور ٤) · `evidence/door5/gap-missing-2-status.md` (الـ٥٩ صفًا صفًا).

## اللي لازم يفضل صح على الهيد

```
python3 evidence/door5/tools/verify_log.py <SHA>   # ١١٨٥ صف · ١١٨٥ مطابق حرفي · ٠ bad · ٠ مفقود
python3 tools/gate/scope_check.py                  # الفحص سليم
python3 evidence/door5/tools/sync_plan.py          # ٣٨٣ / ٣١٣ / ٤٨٩ زي ما هي
```

## الأرقام اللي متوقعة على الهيد ده

- السجل: **٣٨٣ مثبت · ٣١٣ متوقف بسبب موثّق · ٤٨٩ غير مغطى** — زي ما هي. السويتش لوحده مش دليل.
- الـ٥٩: ٢٨ سويتش موجود · ٢٠ جديد · ٣ اتوسّع · ١ حالة موجودة · ٥ تفاعل فقط · ١ مش محتاج كود · ١ موقوف (#556).

## اللي مش في الدفعة (مقصود)

- **سطور الـSKIP في كلاسات المسح للـ٥٩ لسه SKIP.** الحالة بقت موجودة، بس الصف مايتحسبش مثبت غير لما ران يطبع له PASS على نفس `file:line`. تحويلها لسطور قياس محتاج كود تست لكل صف (شيتات وتنبيهات) — مش اتعمل في الدفعة دي.
- **#556** (محتوى إنتاج، «مكانها:» في الدليل) — موقوف على كلمة طاهر.
- **مفيش ران** اتعمل ولا هيتعمل من غير اعتماد.
