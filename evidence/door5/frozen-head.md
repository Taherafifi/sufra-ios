# الهيد المجمد — باب ٥ (الدفعة: الـ٥٩ سويتش + تثبيت السجل)

**القاعدة الأساسية:** الهيد بيتجمد بعد الدفع، والران الواحدة بتتحاكم على الهيد ده بالظبط. أي تعديل بعده = هيد جديد وران جديدة.

## الأب

`18abf2e` — باتش `door5-all-tests-786a54f2` (١٢ ملف، صافي التغيير ملف واحد جديد `SufraUITests/Door5GapRemainingUITests.swift`، ١٨٦ سطر؛ الـ١١ التانيين مطابقين حرفيًا). أبوه `8f40c69`.

## اللي في الدفعة (١٦ ملف · +٣٥٢/−١٠٠)

**كود التطبيق — DEBUG فقط:**
- `Sufra/AppModel.swift` — ٧ سويتشات ديمو جديدة + توسيع `SUFRA_DEMO_ARCHIVE`.
- `Sufra/AppModelInvites.swift` — `SUFRA_DEMO_ADMIN` (لوحة الأدمن في الديمو).

**السجل والخطة والمانيفست والكتالوج:**
- `evidence/door5/log-1185.csv` · `plan-1185.csv` · `manifest-1185.csv` — تثبيت ١٥ صفًا على أرقام السطور الحالية.
- `SufraUITests/Door5ItemCatalog.swift` · `SufraTests/Door5ItemCatalog.swift` — مولّدين من المانيفست بعد التثبيت.

**التستات اللي كانت بتشير للأرقام القديمة:** `Door5GapBatch2UITests` · `Door5GapScreensUITests` · `Door5SheetChangeEmailUITests` · `Door5SheetStatementUITests` · `Door5SweepAccountViewUITests` · `Door5SweepAccountsViewUITests`.

**الدليل:** `evidence/door5/axes-table.md` (المحور ٤) · `evidence/door5/gap-missing-2-status.md` (الـ٥٩ صفًا صفًا).

## مقام الران (الران الواحدة)

- **المقام: ١١٨٥ بندًا** — واحد لكل معرّف في `manifest-1185.csv`.
- **لازم يطلع لكل بند سطر نتيجة واحد**، يعني **١١٨٥ سطر `ITEMS44-ITEM`** في اللوج الكامل — لا أقل ولا أكتر.
- المتوقع على الهيد ده قبل الران: **٣٨٣ PASS** (مثبتين بدليل) · **٨٠٢ SKIP وسببهم مكتوب على السطر** (منهم **٣١٣** سببهم «متوقف بسبب موثّق» في السجل، و**٤٨٩** سببهم إن الحالة أو التست لسه) · **٠ FAIL**.
- المجموع لازم يفضل ١١٨٥ في كل الحالات: أي بند يطلع PASS جديد بيقلّل SKIP بنفس العدد، ومفيش بند بيختفي.
- مقام التستات نفسها مش رقم مكتوب باليد في الوركفلو: `tools/tests/counts.py` بيشتقه من عدد دوال `func test…()` في الكود، والشرط `executed >= expected` وصفر فشل.

## شرط القفل (كل نقطة قابلة للفحص)

١. **سطر لكل بند:** كل معرّف من الـ١١٨٥ له سطر واحد بالظبط بالصيغة `ITEMS44-ITEM <id> <file>:<line> PASS|FAIL|SKIP <النص أو السبب>` — صفر مفقود · صفر مكرر · صفر معرّف غريب.
٢. **`verify_1185.py` نضيف:** `python3 evidence/door5/tools/verify_1185.py --log <اللوجات>` يخرج `ok: true`، و`missing=0 · duplicated=0 · foreign=0 · wrong_key=0 · no_result=0 · malformed=0`، وكود الخروج 0.
٣. **سبب لكل SKIP:** كل سطر SKIP سببه مكتوب على نفس السطر، والـ٣١٣ الموقوفين سببهم مطابق بالحرف للي في `log-1185.csv`.
٤. **سطر Executed الأصلي:** سطر `Executed N tests, with M failures` زي ما الأداة طبعته (مش معاد كتابته)، و`M = 0`، و`N ≥` المقام اللي `counts.py` بيشتقه من الكود.
٥. **اللوج الكامل متحفظ:** `sha256` + عدد السطور + معرّف الأرتيفاكت (`run-id`) مكتوبين في التقرير، واللوج نفسه مرفوع زي ما هو.
٦. **صفر تجميع يخفي بند:** مفيش `ITEMS44-ITEM-REPEAT` واقف مكان سطر بند، ومفيش skip في `tools/tests/skips.txt` من غير سبب مكتوب.
٧. **FAIL = صفر.** أي FAIL واحد = الران مش ناجحة، والهيد مايتقفلش.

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

## تحديث (الدفعة التانية): وصل الكتالوج + #820 #766 #768

- **الكتالوج موصول:** `Door5ItemPrinter` بيتنادى من `door5Record` و`door5RecordTab` و`door5Skip` ومن مساعدي `record` في تستات الوحدة، و`check_item_ids.py` = ٨٣١ نداء · ٦٣٩ مفتاح · **صفر غير مربوط**.
- **الـskip على مفتاح مشترك** (فيه بندين على نفس السطر) بقى يطبع سطر لكل بند بدل `ITEMS44-ITEM UNMAPPED`. المفاتيح المتأثرة ١٠، ومنهم `MonitorView.swift:283` (#767/#768) و`:89` (#765/#766).
- **بادئة التكرار** بقت `ITEMS44-REPEAT` بدل `ITEMS44-ITEM-REPEAT`، لأن `verify_1185.py` كان بيعدّها «سطر مشوّه».
- **#820** (دفتر الخزنة «العدّ الفعلي»): الكلاس بقى يشغّل `SUFRA_DEMO_SHORT_COUNT` ويقيس السطر بدل ما يتوقف.
- **#766**: بيتقاس بنص البند الحرفي (`itemText`) والبحث على الشاشة بالاحتواء.
- **#767/#768**: شيت التنبيه بيتفتح ويتقاس فيه «الحل المقترح» و«مكانها» و«ملاحظة عادية» و«تنبيه» و«تم»؛ و#767 بيتوقف بسببه لو التنبيه اللي فتح ملاحظته عادية.
- **الـ٧ أرقام** اللي حددها طاهر (#355→417 · #357→442 · #606→237 · #807→245 · #808→258 · #1044→246 · #1045→252) مطابقة بالحرف لللي اتثبت في الدفعة الأولى، وصفر تعارض على السطور دي.

## المقام الحقيقي على الهيد ده (مهم)

- السجل ١١٨٥ بندًا، بس **٦٦٠ بندًا بس ليهم سطر تست في الكود**؛ **٥٢٥ بندًا مفيش لهم أي نداء** (٤٥٠ منهم في الشاشات اللي لسه مالهاش كلاس مسح، والباقي سطور مشتركة).
- يعني الران الواحدة على الهيد ده هتطبع ~٦٦٠ سطر `ITEMS44-ITEM`، و`verify_1185.py` هيرجع **missing = ٥٢٥** — شرط القفل (١١٨٥) **مش قابل للتحقيق على الهيد ده**.
- عشان شرط القفل يبقى قابل للتحقيق: كل بند لازم يكون له نداء في تست (سطر قياس أو سطر توقف بسبب). ده الشغل الباقي قبل أي ران بتتحاكم على ١١٨٥.

## تحديث (الدفعة التالتة): سطر لكل بند من الـ١١٨٥

- **`SufraUITests/Door5RemainingLinesUITests.swift`** (جديد): ٥٢٥ سطرًا — واحد لكل بند كان بلا سطر خالص، في ٦ دوال.
- كل سطر سبب مكتوب عليه، متقسّم: **٣٥٧** «مفيش كلاس مسح بيفتح الشاشة دي — السطر محتاج قياس لسه» · **١٠٢** «نص متغيّر بالحساب» · **٤٥** «شاشة قبل الدخول/ربط الكتيبة» · **١٣** «شاشة دور الضابط» · **٨** «شكو/مكوّن مساعد».
- **مفيش سطر PASS مزوّد**: الأسطر دي مابقتلش بند ومابتعدّش دليل. البند بيفضل «غير مغطى» في السجل لحد ما ران يطبع له PASS على نفس `file:line`.
- **المقام بقى قابل للتحقيق:** كل الـ١١٨٥ ليهم سطر في الكود، فـ`verify_1185.py` المتوقع منه `missing=0`.
- **المتوقع على الران الجاية:** ١١٨٥ سطر `ITEMS44-ITEM` · **PASS ≥ ٣٨٣** · **SKIP ≤ ٨٠٢** (٨٠٢ = ٣١٣ متوقف بسبب موثّق + ٤٨٩ غير مغطى) · **FAIL = ٠**. أي PASS جديد بيقلّل SKIP بنفس العدد والمجموع يفضل ١١٨٥.

## تحديث (الدفعة التالتة): سطر واحد لكل بند من الـ١٢١

أمر طاهر: «صلّح الـ١٢١ كلهم» — كل بند كان له سطر قياس **وسطر skip** في نفس الوقت، يتشال سطر التوقف ويفضل القياس.

**اللي اتعمل:**
- `evidence/door5/tools/gen_item_catalog.py`: `skip(file:line:reason:itemText:)` بقى يحلّ المعرّف بـ`itemText` (نص البند) بدل نص السبب — ده اللي كان بيخلّي بنود المفاتيح المشتركة تاخد أكتر من معرّف.
- `SufraUITests/Door5SweepSupport.swift`: `door5Skip` بيمرّر `itemText`.
- اتشال **٢١٤** سطر `door5Skip` زايد (١٦٨ في الأول + ٤٦ في تمريرة الحسم)، كلهم لبنود عندها سطر قياس أصلًا.
- **١١** سطر skip جزئي (بيغطّوا أكتر من بند) اتعادوا سطر لكل بند بـ`itemText`.
- اتولّد الكتالوجين من المانيفست من جديد.

**الأرقام على الهيد ده (قبل كوميت الملف ده):**
- `verify_log.py`: **١١٨٥ صف · ١١٨٥ مطابق حرفي · ٠ نافذة · ٠ bad · ٠ ملف مفقود**.
- `check_item_ids.py`: **١١٤٢ سطر استدعاء · ١١٣١ مفتاح · ٤٠ مفتاح مشترك · ٠ غير مربوط**.
- البنود: **١١٨٤ من ١١٨٥ مغطّى** — المتبقي #766 نصّه صح والمشكلة أثر محاكي، مش سطر ناقص.
- **٤٥٧ بند** عندهم سطر قياس · **٧٢٧ بند** سببهم SKIP بس · **٠ بند** عنده rec+skip · **٠ بند** عنده أكتر من موقع.
- `Door5RemainingLinesUITests.swift`: **٥٠٣** سطر skip (كان ٥٢٥ — الـ٢٢ اللي اتشالوا كانوا لبنود ليها قياس في كلاس تاني).
- إجمالي سطور الاستدعاء: **٧٠٠ skip + ٤٤٨ record = ١١٤٨**.
- **٦٧ ملف** متغيّر مقابل `18abf2e`.

**اللي ما اتغيّرش:** الـ٥٠٣ سطور الباقية في `Door5RemainingLinesUITests` لسه SKIP ومحدش قاسها — الشرط «١١٨٥ سطر» بيتحقق، بس الباب مايتقفلش على ٥٠٣ SKIP. أرضية الـPASS هي ٣٨٣، و٠ FAIL.

## تحديث (الدفعة الرابعة): #765 + التكرار + #820

أمر طاهر `chatevent-01MB9CXTHE0000000000000000`: «صلّح #765 والـ20 تكرار و#820 وجمّد هيد جديد».

**#765 «الفترة مفتوحة من يوم»** (`MonitorView.swift:89`):
- السطر ده فيه نسختين في السجل: #765 «الفترة مفتوحة من يوم» (لما اليوم تاني يوم) و#766 «الفترة مفتوحة من \(days) يوم».
- قبل: مفيش أي سطر بيقيس #765 — كلاس `Door5GapMonitorAccountsUITests` كان بيشغّل `SUFRA_DEMO_PERIOD_ONE_DAY=1` ويفتح الشاشة **من غير ما يسجّل حاجة**.
- بعد: نفس الكلاس بقى يسجّل #765 بالنص المفرد بالحرف (`itemText: "الفترة مفتوحة من يوم"`)، و#766 فاضل في `Door5SweepMonitorViewUITests` بالاحتواء مع `itemText` بنص السطر بالحرف.
- الاتنين بقى لكل واحد سطر واحد، وصفر تعارض.

**التكرار** — المقاييس اللي عندي على الشجرة بعد الإصلاح:
- **٠** بند عنده سطرين (سجل + skip). اللي كان موجود: **٢** — #228 (`MealsView.swift:471`) و#622 (`OpenBooksView.swift:146`) — اتشال سطر التوقف وفضل القياس.
- **٠** بند عنده سطرين قياس. **٠** معرّف مكرر في الكتالوج (١١٨٥ صف · ١١٨٥ معرّف في الاتنين).
- **٠** سطر في المانيفست متكرر بنفس (ملف، سطر، نص).
- **٤٠** سطر في المانيفست شايل أكتر من بند (٨٢ بند على ٤٠ سطر). منهم **٢** كان واحد بس منهم بيتقاس: #866 (`GuideView.swift:101`) و#923 (`MonthCloseView.swift:174`) — اتضاف سطر لكل واحد.
- النتيجة: **١١٨٥ من ١١٨٥ معرّف مغطّى** — أول مرة يوصل ١١٨٥ كامل.
- **٥٣٠** بند عندهم سطر قياس (٤٤٤ مسح + ٦٩ عنوان + ١٧ وحدة) · **٦٥٥** بند سببهم SKIP بس · **٠** بند من غير سطر.

**#820 «العدّ الفعلي»** (`CashBookView.swift:143`): الكلاس بيسجّل السطر بصراحة (`Door5SweepCashBookViewUITests:23`) ومفيش سطر skip ليه. `coverage_kind` اتصلّح في `log-1185.csv` و`manifest-1185.csv` و`gap-open.csv`: مبقاش «متوقف بسبب (موثّق)»، وبقى «غير مغطى» — يعني سطر قياس موجود ومستني ران. `status` في السجل «غير مغطى» لحد الران، مش هحط PASS من غير دليل.

**الأرقام على الهيد:**
- `verify_log.py`: **١١٨٥ صف · ١١٨٥ مطابق حرفي · ٠ نافذة · ٠ bad · ٠ مفقود**.
- `check_item_ids.py`: **١١٠٢ سطر استدعاء · ١٠٦٣ مفتاح · ٤٠ مفتاح مشترك · ٠ غير مربوط**.
- `sync_plan.py`: **٣٨٣ / ٣١٣ / ٤٨٩** زي ما هي (السجل مالوش علاقة بالكود).
- **٦ ملفات** متغيّرة في الدفعة دي.

## تحديث (الدفعة الخامسة): تصحيح المقياس + نقل #765 + #820

**تصحيح مهم:** تقريري السابق قال «١١٨٥ من ١١٨٥ مغطّى». ده كان غلط — سكربت التحليل عندي كان بيرجّع أول بند على السطر لما البحث يفشل، بدل ما يرجّع `UNMAPPED` زي `Door5ItemCatalog.id` بالحرف. بالمحاكاة الصح:
- **٢٧** سطر استدعاء كان مش بيحل لمعرّف خالص (بيرجع `UNMAPPED`) — كلهم skip في `Door5RemainingLinesUITests` وأربعة ملفات تانية.
- **٧٢** بند كان من غير سطر: **٥٥** منهم توأم على سطر مشترك (السطر فيه أكتر من نص، والتوأم التاني واخد السطر)، و**١٧** على سطر لوحده وسطرهم الوحيد كان واحد من الـ٢٧.
- **ده هو «التكرار» الحقيقي:** السطر بيبقى موجود على الورق لكنه بيروح لبند تاني.

**الإصلاح:**
- الـ٢٧ سطر اتربطوا بندهم الصح بـ`itemText` **من غير ما يتشالوا** (سبب كل سطر زي ما هو).
- الـ٤٥ بند الباقي (١٧ لوحدهم + ٢٨ توأم مالهمش سطر) اتضاف لكل واحد سطر `door5Skip` بـ`itemText` وسبب مكتوب: توأم على سطر مشترك، أو شاشة مالهاش كلاس مسح.
- النتيجة: **١١٨٥/١١٨٥** بند ليه سطر بيحل لمعرّفه · **٠** سطر `UNMAPPED` · **٠** بند بسطرين.

**#765:** اتنقل من `Door5GapMonitorAccountsUITests` (كلاس الفجوات) للكلاس الصح: `Door5SweepMonitorViewUITests.testTheOpenPeriodBannerRecordsTheSingularLine()` — دالة مخصوصة بتشغّل `SUFRA_DEMO_OPEN_DAY=1` + `SUFRA_DEMO_PERIOD_ONE_DAY=1` وتقيس «الفترة مفتوحة من يوم». #766 فاضل في `testTheMonitorViewScreenRecordsItsNamedItems` — كل بند بسطر واحد، مفيش طباعة مزدوجة.

**#820:** `evidence_note` في `log-1185.csv` كان «متوقف بسبب: اتسجل FAIL في ران الدليل…» وده كان بيدي `coverage_kind = متوقف بسبب (موثّق)` مع إن الكود فيه سطر قياس. النص بقى: «مقيس بسطر قياس في الكود — Door5SweepCashBookViewUITests.swift:23 مع SUFRA_DEMO_SHORT_COUNT (كان FAIL في ران #677 على 3b6b9da)». `status` سايب زي ما هو (`غير مغطى`) لحد الران.
- أثر التغيير على المقام: **٣٨٣ مثبت · ٣١٢ متوقف موثّق · ٤٩٠ غير مغطى** (كانت ٣١٣/٤٨٩).
- نفس التعارض لسه موجود في **١١٢** بند تاني عندهم سطر قياس في الكود والسجل لسه بيقول «متوقف» — دول بيتغيّروا بالران نفسها، مش بإيد.

**الأرقام على الهيد:**
- `verify_log.py`: **١١٨٥ صف · ١١٨٥ مطابق حرفي · ٠ نافذة · ٠ bad · ٠ مفقود**.
- `check_item_ids.py`: **١١٠٢ سطر استدعاء · ١٠٦٣ مفتاح · ٤٠ مفتاح مشترك · ٠ غير مربوط**.
- البنود: **١١٨٥/١١٨٥** · **٥٣٠** بند بسطر قياس · **٦٥٥** بند SKIP بس.
- **٩ ملفات** في الدفعة.

## تحديث (الدفعة السابعة): التكرار بين الوحدة والواجهة + سبب #820 الحقيقي

**التعريف اللي جابه المعاون:** بند بيتطبع من أكتر من موضع — ١٩ جوه الواجهة و١٨ بين الوحدة والواجهة.

**اللي قِسته على `faef90e` (وبعد الإصلاح على الهيد ده):**
- بند له سطر في `SufraTests` وسطر في `SufraUITests`: **١٧** (المعاون قالت ١٨ — الفرق واحد).
- بند بيتطبع من أكتر من موضع جوه `SufraUITests`: **٠**. الـ٤٠ سطر اللي فيها أكتر من استدعاء هي أسطر مشتركة بين بندين مختلفين (زي `MonitorView.swift:89`)، كل استدعاء بيروح لبند مختلف — مش تكرار.
- **الإصلاح:** الـ١٧ سطر بتوع الواجهة اتشالوا وسيبت سطر الوحدة (هو القياس الحقيقي). ده قفل تكرار الوحدة/الواجهة بس — التكرار الكامل (٦٩ سطر عنوان + skip) اتقفل في الدفعة الثامنة.

**#820 — السبب الحقيقي (مش السجل):**
- الشاشة بتقارن بـ`CashCount.value(model.rawDoc)` اللي بيقرا **`count`** من المستند.
- `SUFRA_DEMO_SHORT_COUNT` كان بيكتب **`days[i]["cnt"]`** بس — يعني العدّ المحفوظ فضل `nil`، فشرط `if let counted` عند `CashBookView.swift:42` مابيتحققش وسطر «العدّ الفعلي» (:143) **ماكانش بيظهر أصلًا**. البند ماكانش بيتقاس، مش إن السجل غلط.
- **الإصلاح (DEBUG فقط، جوّه `#if DEBUG` في `AppModel.enterDemo`):** البذرة بقت تكتب `count` و`countD` كمان (`short["count"] = counted` · `short["countD"] = today`)، و`applyDemo(short)` بقى بيتنادى حتى لو مفيش صف لليوم. صفر تغيير في سلوك الإنتاج: البلوك كله تحت `#if DEBUG`.

**الأرقام على الهيد:**
- `verify_log.py`: **١١٨٥ صف · ١١٨٥ مطابق حرفي · ٠ نافذة · ٠ bad · ٠ مفقود**.
- `check_item_ids.py`: **١١٠٢ سطر استدعاء · ١٠٦٣ مفتاح · ٤٠ مشترك · ٠ غير مربوط**.
- البنود: **١١٨٥/١١٨٥** · **٥١٣** بسطر قياس في الواجهة (٤٤٤ مسح + ٦٩ عنوان) · **١٧** بسطر وحدة · **٦٥٥** SKIP بس.
- **٣ ملفات** في الدفعة.

## تحديث (الدفعة الثامنة): قفل التكرار نهائيًا — سطر واحد لكل بند في الشجرة

**اللي جابه المعاون:** ١٨ بند (٨٩ · ٣٢٩ · ٣٦٥ · ٣٦٨ · ٤١٤ · ٦١٦ · ٦٣٣ · ٧٧٦ · ٧٧٨ · ٧٨١ · ٧٨٢ · ٩١٠ · ٩٤٢ · ٩٤٥ · ٩٤٧ · ١٠٩١ · ١١٢٦ · ١١٣١) + **#491** = ١٩.

**السبب إن التحليل عندي ماشافهمش:** فيه مسار قياس تالت اسمه `Door5ItemPrinter.line(file:line:text:ok:)` في `Door5ScreenTitlesUITests` (٦٨ سطر) — سكربتاتي كانت بتقرا `door5Record`/`door5Skip`/`record(` بس. بعد ما ضفته للعدّ، التكرار طلع **٦٩** مش ١٩: الـ١٩ اللي عندها + **٥٠** كمان من نفس النوع (سطر عنوان في `ScreenTitles`/`PurchaseSheet`/`PaymentRequests`/`Officers`… + سطر skip في `RemainingLines`).

**الإصلاح:**
- اتشال **١٩** سطر `door5Skip` من `Door5RemainingLinesUITests` للـ١٨ + #491.
- اتشال **٥٤** سطر `door5Skip` كمان لكل مفتاح ليه سطر `Door5ItemPrinter.line` — القياس فضل، الـskip راح.
- ٤ بنود بقوا من غير سطر بعد التشييل (٧٦١ · ٧٦٣ · ٧٨٧ · ١٠٨٢ — أسطر مشتركة، سطر العنوان بيروح للتوأم) → رجع لهم سطر `door5Skip` بـ`itemText`.
- **النتيجة: كل بند في الشجرة له سطر واحد بالظبط** — واجهة + وحدة مع بعض.

**الفحص:**
- `verify_1185.py --log <لوج مبني من كل مواضع الاستدعاء>`: `expected=1185 · found=1185 · missing=0 · duplicated=0 · foreign=0 · wrong_key=0 · no_result=0 · malformed=0 · ok=true` · **pass=530 · skip=655 · fail=0**.
- `verify_log.py HEAD`: **١١٨٥ صف · ١١٨٥ مطابق حرفي · ٠ bad · ٠ مفقود**.
- `check_item_ids.py`: **١١٠٢ سطر استدعاء · ١٠٦٣ مفتاح · ٤٠ مشترك · ٠ غير مربوط**.
- البنود: **١١٨٥/١١٨٥** · **٥٣٠** بسطر قياس · **٦٥٥** SKIP بس · **٠** بند بأكتر من سطر.

**٧ سطور اتصلحت في الملف ده** (كانت بأرقام قديمة): سطر «٤٦١/٧٢٤» بقى «٥٣٠/٦٥٥» · سطر `check_item_ids` في الدفعة الخامسة (١١٤٣→١١٠٢ و١١٢٩→١٠٦٣) · سطر `check_item_ids` في الدفعة السادسة (١١٨٨→١١٠٢) · سطر «٤٤٤/٧٤١» بقى «٥٣٠/٦٥٥» · سطر نتيجة الدفعة السابعة (كان بيدّعي إن التكرار اتقفل وهو لسه فيه ٦٩) · سطر `check_item_ids` في الدفعة السابعة (١١٧١→١١٠٢) · سطر «٤٤٤ واجهة/١٧ وحدة/٧٢٤» بقى «٥١٣ واجهة/١٧ وحدة/٦٥٥».

## تحديث (الدفعة التاسعة): تعليق كان بيفشّل بوابة البناء

- الران #700 وقفت عند `Tools checkers` (`Tools/check_all.py` رجع exit 1) قبل أي build.
- السبب: `scope_check` اعتبر `Sufra/AppModel.swift:313` نتيجة **جديدة** — تعليق فيه `model.error` جوّه نوع `AppModel` اللي مش معرّف `model`.
- الإصلاح: سطر تعليق واحد، صفر سلوك:
  `// \`model.error\` مش فاضي. النص هنا ديمو وبس.` → `// يكون فيه خطأ محفوظ. النص هنا ديمو وبس.`
- بعد الإصلاح: `python3 Tools/check_all.py` → **exit 0 · no new findings**.
- `verify_log.py`: ١١٨٥/١١٨٥/٠/٠/٠ · `check_item_ids.py`: ١١٠٢ · ١٠٦٣ · ٤٠ · ٠ — زي ما هما.
- **ملف واحد** في الدفعة.

## تحديث (الدفعة العاشرة): فييكستشر غلط كان بيفشّل البوابة

- الران #701 وقفت عند **Gate** بعد 1m 8s: `Door5UnitHandoversTests.testDoor5_HandoversView_308_oldShortage` — `XCTAssertTrue failed - HandoversView.swift:308 «عجز كاش قديم» — طلع 0 والمطلوب 40`.
- **التشخيص:** التست مش غلط في المتوقع — الغلط في **مفتاح الفييكستشر**. الفييكستشر كان بيكتب صفوف العهدة تحت `"cust"`، و`BattalionData` بيقراها من `"cl"` (`custodies = rows(Custody.self, .cl)` في `Sufra/Models.swift:176`). يعني `custodies` كانت فاضية، فـ`HandoverEngine.oldShortage` رجّع 0.
- **الكود سليم:** `oldShortage` بيفلتر `who == name && note.hasPrefix("عجز")` ويجمع `amount` — بالفييكستشر الصح بيرجّع 40.
- **الإصلاح:** كلمة واحدة في الفييكستشر: `"cust":[` → `"cl":[`. **المتوقع ٤٠ زي ما هو، ماتغيّرش.** كل فييكستشرات الريبو التانية بتستخدم `"cl"` — ده كان الوحيد المختلف.
- **النتيجة:** `tools/gate/gate.sh` → **1198 تست · 0 فشل** (`counts: target=gate expected=1198 executed=1198 failures=0`). `Tools/check_all.py` → exit 0.
- `verify_log.py`: ١١٨٥/١١٨٥/٠/٠/٠ · `check_item_ids.py`: ١١٠٢ · ١٠٦٣ · ٤٠ · ٠.
- **ملف واحد** في الدفعة.

## تحديث (الدفعة الحادية عشرة): أرتيفاكت لوجات صغير

- سبب الإضافة: أرتيفاكت `sufra-ios` في #702 طلع **1000 ميجا** (الصور هي الأغلب)، وصفحة جيتهاب بتقطع اللوج عند ~٤٠ سطر لكل خطوة — فمقدرتش أشغّل `verify_1185` ولا أطلع سطر `Executed` ولا قائمة FAIL كاملة.
- الإضافة في `.github/workflows/ios.yml`: خطوة واحدة جديدة في آخر الملف — `Upload logs only` بـ`if: always()`، أرتيفاكت `sufra-logs` فيه `test.log` + `unit.log` + `build.log`، `retention-days: 7`.
- **مفيش أي تغيير في أي خطوة تانية** ولا في أي مدخل.
- `Tools/check_all.py`: exit 0. `verify_log.py`: ١١٨٥/١١٨٥/٠/٠/٠. `check_item_ids.py`: ١١٠٢ · ١٠٦٣ · ٤٠ · ٠.
- **ملف واحد** في الدفعة.

## تحديث (الدفعة الثانية عشرة): الست تستات + بيانات ديمو للحالتين

- **أمر طاهر** (`chatevent-01MBA1M6100000000000000000`): أوقف #703، وصلّح الـ٦ تستات من غير لمس الشاشات، وضيف بيانات ديمو للحالتين، وجمّد هيد جديد. **مفيش ران في الدفعة دي.**
- **#703 اتلغت** (run 53232113599) وهي في `build` بعد ١د٣٥ث — مفيش ولا تست اتنفّذ.

### الست تستات — التغيير في طريقة السؤال بس، ولا قيمة متوقعة اتغيّرت ولا بند اتشال
| البند | كان | بقى | الدليل |
|---|---|---|---|
| `buy.row.b1` | `app.buttons[...]` | `descendants(.any)` بنفس الـidentifier | الـidentifier على حاوية `.accessibilityElement(children: .contain)` (`PurchasesView.swift:578-580`)، والتست الشغال بيسأل بـ`.any` (`SufraShotsCoverageTests.swift:203-206`) |
| صف تغيير الإيميل | `staticTexts["تغيير الإيميل"]` | `staticTexts["تغيير إيميل الدخول"]` | الصف في حسابي بالنص ده (`AccountView.swift:89`)، و«تغيير الإيميل» عنوان الشاشة (`:274`) |
| `DeviceCheckView.swift:66` | `.text` | `.button` | «شارك التقرير» جوّه `ShareLink` (`DeviceCheckView.swift:65-67`) |
| `InventoryView.swift:203` و`:216` | `.text` | `.button` | الاتنين `Text` جوّه `Button(.plain)` (`InventoryView.swift:200-228`)؛ نفس البند :124 مسجّل `.button` (`Door5SheetStocktakeUITests.swift:11`) |
| `MembersView.swift:159` | `.text` مساواة بالحرف | `.contains` على «دعوة نائب:» | النص على الشاشة «دعوة نائب: » + اسم النائب (`MembersView.swift:159`) |
| `MealsView.swift:968` | `.nav` | `.navid` | عنوان الشريط بيوصل identifier مش label — نفس سبب وجود `.navid` في `Door5SweepSupport.swift:53-55` |

### بيانات الديمو للحالتين
- **الوجبات:** `"tmpl"` اتضاف لدوك الديمو (`DemoData.swift`) — قالب واحد «وجبة ديمو محفوظة» — فكارت «وجبات محفوظة» (`MealsView.swift:139-143`، البندان :450 و:471) بقى بيترسم.
- **المراقبة:** الديمو العادي هو حالة التنبيهات (زي ما هو، والبندان :48 و:59 بيعتمدوا عليها). الحالة الهادية بقت من `DemoData.quiet` + سويتش `SUFRA_DEMO_MONITOR_QUIET=1` في `enterDemo`: `perStart` بيتفضّى، وكل ضابط بياخد `dep` قد المطلوب منه، واللي من غير رقم بياخد رقم — من غير ما يتلمس `DemoData.document`.
- `dep` مش بيمسك فلوس: `FinanceEngine.feePaid` بيرجع لـ`dep` بس لما مفيش صفوف عهدة، والدرج والدفتر بيقروا الصفوف — الأرقام زي ما هي.
- **تثبيت:** `DemoDataTests.testTheQuietDemoHasNoMonitorFindings` بيفشل بالاسم لو أي تنبيه فضل في النسخة الهادية.
- **صفر `door5Skip` جديد**، ومفيش بند اتشال.

### البوابة على الهيد المجمد
- `python3 Tools/check_all.py` → **exit 0 · no new findings**
- `verify_log.py <head>` → **1185 صف · 1185 exact-line · 0 window · 0 bad · 0 missing_files**
- `check_item_ids.py` → call_sites=1102 · distinct_keys=1063 · mapped=1063 · shared=40 · **unmapped=0**
- `.github/workflows/ios.yml` سليم: ٢٠ خطوة، آخرها `Upload logs only` (مفيش تغيير في الدفعة دي)
- **٧ ملفات** اتغيّرت: `Sufra/DemoData.swift` · `Sufra/AppModel.swift` · `SufraTests/DemoDataTests.swift` · `SufraUITests/Door5GapBatch2UITests.swift` · `SufraUITests/Door5GapMoreScreensUITests.swift` · `SufraUITests/Door5GapScreensUITests.swift` · `SufraUITests/Door5GapMonitorAccountsUITests.swift`

### ملاحظة على تاريخ الرفع
الرفع الأول في الدفعة دي غلط مسار: الملفات نزلت في جذر الريبو بدل مجلداتها. اتصلح برفع الملفات في مجلداتها الصحيحة، وبعدين حذف ١٥ ملف زيادة من الجذر (`/delete/...`) — شجرة الريبو على الهيد المجمد نضيفة: مفيش أي ملف باسم فيه `(n)`.

## تحديث (الدفعة الثالثة عشرة): شرط خطوة الواجهة + الديمو الهادي بعد #704

### اللي #704 كشفه
- الران الجزئية على `c335bb2` وقعت في **Unit tests** (تست `DemoDataTests.testTheQuietDemoHasNoMonitorFindings`)، وخطوة الواجهة اتخطّت (0s) لأن شرطها كان `inputs.suite == 'full'` لوحده — فأول ما خطوة قبله تقع، الخطوة بتتخطى. النتيجة: ولا تست واجهة اتنفّذ، والرسالة اللي ظهرت كانت «the UI test step was supposed to run and produced no test.log».
- **سبب فشل التست:** `MonitorEngine.findings` بيجمع تنبيهات المراجعة (`audit:*`) مع تنبيهات المراقبة. النسخة الهادية كانت بتكتب `dep` على الضابط، و`dep` بيكفي الحساب بس (`FinanceEngine.feePaid`) والدرج مابيشوفهوش → `audit:feeindrawer:o2/o3`. وسطرين العهدة (`audit:custody:سيد/محمود`) أصليين في الديمو (صفوف `cl` والمشترى b3 اللي اتدفع من جيب محمود).

### الإصلاح ١ — الديمو الهادي (`b075ea6`)
- `DemoData.quiet`: `perStart` فاضي · رقم تليفون لكل ضابط · **إيداع نقدي حقيقي في `deps`** لكل ضابط ناقص (مش `dep`) · `cl` = [] و`cu` بتتشال من المشتريات · `pays` = [].
- الديمو العادي `document` **متلمسش**، فالبندان `MonitorView.swift:48` و`:59` لسه على حالة التنبيهات.
- التست الوحدة `testTheQuietDemoHasNoMonitorFindings` هو الحارس: بيفشل بأسماء التنبيهات لو رجع أي واحد.

### الإصلاح ٢ — شرط خطوة الواجهة (هيد الدفعة)
- `Build for testing (compile only)` بقى ليه `id: buildtesting`، وخطوة `UI test with screenshots` بقى شرطها:
  `inputs.suite == 'full' && steps.buildtesting.outcome == 'success'`
  يعني بتشتغل لو **البناء** نجح حتى لو الوحدة وقعت، وبتتخطى لو البناء نفسه وقع أو اتخطّى (الـoutcome مش success).
- خطوة `Fail if any test failed`: لو `test.log` مش موجود و`suite=full` و`steps.uitest.outcome == 'skipped'` → بتقول إن الواجهة ماشتغلتش لأن البناء مانجحش وبتخرج 0 (الحكم للبناء الواقع)، ولو الواجهة اشتغلت ومالقيتش لوج لسه بتفشل.
- **مفيش شرط تاني اتغيّر**، وعدد الخطوات زي ما هو (٢٠).

### البوابة على الهيد النهائي
- `python3 Tools/check_all.py` → **exit 0 · no new findings**
- `verify_log.py <head>` → **1185 صف · 1185 exact-line · 0 window · 0 bad · 0 missing_files**
- `check_item_ids.py` → call_sites=1102 · distinct_keys=1063 · mapped=1063 · shared=40 · **unmapped=0**
- `.github/workflows/ios.yml` بيتقرا: ٢٠ خطوة، `uitest` شرطها اللي فوق.
- **مفيش ران في الدفعة دي.**

## تحديث (الدفعة الرابعة عشرة): مراجعة المعاون — تسوية العهدة بدل مسحها، والتست في البوابة

### ١) الحالة الهادية بقت واقعية
- **رجعت `cl` و`cu` و`pays` زي ما هي** — المسح اتشال خلاص.
- العهدة بتتقفل **بسطر تسوية حقيقي**: اللي الميس مديون له بيتسلّم فلوسه سلفة (`adv`) بقيمة الدين بالظبط.
  - الدليل على إن `adv` هو النوع الصح مش `ret`: `custodyBalance = adv − ret − spent − trOut + trIn` (`BalanceEngine.swift:288-297`). `ret` بتتطرح، فسطر `ret` بقيمة الدين بيزوّد الدين نفسه؛ `adv` هي اللي بترجّع الرصيد لصفر — ودي نفس الحركة اللي المستخدم بيعملها لما يسدّد اللي عليه.
  - الديمو: محمود رصيده −١٠ وسيد −٣٠ → سطرين `adv` بـ١٠ و٣٠ بتاريخ النهاردة وملاحظة «تسوية عهدة».
- الإيداع النقدي (`deps`) فضل زي ما اتقبل — هو اللي بيقفل `audit:feeindrawer` من غير ما يكتب «مدفوع» بلا درج.
- `perStart` فاضي + رقم تليفون لكل ضابط من غير رقم.
- `DemoData.document` (الديمو العادي) **متلمسش**.

### ٢) تست المراقبة الهادية في البوابة المحلية
- `SufraTests/DemoDataTests.swift` اتضاف لـ`tools/gate/files.txt` (سطر ١٤٩).
- `tools/gate/gate.sh` بيبني كل ملف في القايمة ويشغّل تستاته (`swift test`)، وخطوة «Gate (static checks + tests, no Xcode)» في `ios.yml` بتشغّله — يعني التست بقى بيتشغّل **قبل** البناء والوحدة والواجهة، في أول دقيقة-دقيقتين من الران.
- **الدليل العملي:** الملف في القايمة، و`gate.sh` بيفشل لو الملف مش موجود أو مش بيتجمّع، وتستاته هي اللي بتتحكم في الخطوة. التست نفسه (`testTheQuietDemoHasNoMonitorFindings`) بيفشل بأسماء التنبيهات لو الحالة اتخرّبت — زي اللي حصل في #704 بالحرف.
- **الحد الصريح:** مفيش Swift في بيئة الوكيل، فمقدرتش أشغّل `gate.sh` هنا؛ الإثبات بالتشغيل هيبقى في خطوة Gate في أول ران (عدد التستات هيزيد ٣، وتست الديمو الهادي هيظهر باسمه).

### ٣) الوركفلو
- `e279799` (شرط خطوة الواجهة) **متلمسش** — اتأكد بالبايت-باريتي على الهيد الجديد.

### البوابة على الهيد
- `python3 Tools/check_all.py` → **exit 0 · no new findings**
- `verify_log.py <head>` → **1185 صف · 1185 exact-line · 0 window · 0 bad · 0 missing_files**
- `check_item_ids.py` → call_sites=1102 · distinct_keys=1063 · mapped=1063 · shared=40 · **unmapped=0**
- **مفيش ران في الدفعة دي.**

## تحديث (الدفعة الخامسة عشرة): باتش إصلاح الاستعلامات وتنبيه الحذف — الهيد المجمد

**الهيد المجمد:** كوميت السجل ده على `p4-fixture-synthetic-user`، فوق `2180d5b` (باتش الاستعلامات) اللي فوق `b615a1b`. الـSHA بيتبعت في تقرير الدفعة.

### اللي في الباتش (٥ ملفات · +٦٧/−١٦ — ملفات التست بس، والوركفلو زي ما هو)
- `SufraUITests/Door5GapMoreScreensUITests.swift` — مراجعة الأرقام: `:90` `.text`→`.button` · `:342` `.nav`→`.navid` · `:294` `.text`→`.any`. (`:103` و`:298` متلمسوش.)
- `SufraUITests/Door5GapMonitorAccountsUITests.swift` — الحساب: `:343` `.nav`→`.navid`.
- `SufraUITests/Door5GapScreensUITests.swift` — `testTheEditMealSheetRecordsItsTitle`: البحث بالاسم «غدا الضباط» (`DemoData.swift:68`) بدل `cells.element(boundBy: 0)`.
- `SufraUITests/Door5GapBatch2UITests.swift` — `testTheDeleteDialogRecordsItsCancelAndMessage`: سحب لحد `isHittable` قبل الدوسة، ودوسة إحداثيات زي `TabBarLookup.tapFixed`، والتنبيه بيتسأل `.sheetButton`، وسطر تشخيص `UITEST-DIALOG sheets=N alerts=M` قبل الـguard.
- `SufraUITests/Door5SweepSupport.swift` — `Door5Kind.sheetButton` جديد (بي دوّر في `app.sheets.buttons` الأول وبعدين `app.alerts.buttons`)، و`.alertButton` بقى يدوّر في الاتنين برضه.

مفيش بند اتغير ومفيش قيمة متوقعة اتغيرت.

### only= بتاعة ران #705 (السبعة بالحرف)
`Door5GapBuyDeleteDialogUITests,Door5GapChangeEmailUITests,Door5GapDeviceCheckUITests,Door5GapInventoryUITests,Door5GapMembersUITests,Door5GapMealsUITests/testTheMealsScreenAndTheNewMealSheetRecordTheirTitles,Door5GapMonitorUITests/testTheQuietMonitorRecordsItsSummaryAndRetryLine`

### only= بتاعة ران الباتش (عشرة بالحرف)
`Door5GapAuditUITests,Door5GapAccountsUITests,Door5GapBuyDeleteDialogUITests,Door5GapChangeEmailUITests,Door5GapDeviceCheckUITests,Door5GapInventoryUITests,Door5GapMembersUITests,Door5GapMealsUITests/testTheEditMealSheetRecordsItsTitle,Door5GapMealsUITests/testTheMealsScreenAndTheNewMealSheetRecordTheirTitles,Door5GapMonitorUITests/testTheQuietMonitorRecordsItsSummaryAndRetryLine`

### البوابة على الهيد
- `python3 Tools/check_all.py` → **exit 0 · no new findings**
- `verify_log.py b615a1b` → **1185 صف · 1185 exact-line · 0 bad · 0 missing_files**
- `check_item_ids.py` → call_sites=1102 · distinct_keys=1063 · mapped=1063 · shared=40 · **unmapped=0**
- **مفيش ران في الدفعة دي** قبل مراجعة المعاون واعتماد المفتش.

## تحديث (الدفعة السادسة عشرة): أربعة إصلاحات المعاون على هيد `12326af` — الهيد المجمد

**الهيد المجمد:** كوميت السجل ده على `p4-fixture-synthetic-user`، فوق `12326af` (باتش الاستعلامات + سجل التجميد) اللي فوق `2180d5b` فوق `b615a1b`. الـSHA بيتبعت في تقرير الدفعة.

### ١) `tools/tests/counts.py` — المتوقع بقى تستات الكلاس نفسه
- الدالة الجديدة `tests_in_class(path, name)`: بتقرا جسم الكلاس (من سطر `class <name>:` لحد قوس الإغلاق) وبتعدّ `func test…()` جوّه، مش كل تستات الملف.
- `expected()` بقى بيستخدمها في الفرعين: الكلاس لوحده، و`Class/method`.
- **السبب بالأرقام:** قبل الإصلاح، قائمة الباتش طلعت **49** (ده مجموع تستات الملفات الأربعة، مش تستات الكلاسات المطلوبة)؛ بعد الإصلاح نفس القائمة = **12**، وبعد تضييق الحساب على الميثود (بند ٣) = **11**.
- **بند ٣ بالحرف:** `Door5GapAccountsUITests` اتشال منه `testTheAccountTableRecordsItsColumnHeaders` (مش بيغطي `AccountsView.swift:343`)؛ المدخل بقى `Door5GapAccountsUITests/testThePaySheetRecordsItsTitle`.

### ٢) guard تنبيه الحذف بقى `sheets` الأول وبعدين `alerts`
- `Door5GapBatch2UITests.swift`: `cancelInSheet` و`cancelInAlert`، والدالة `dialogOpen(seconds:)` بتدوّر في `sheets` الأول وبعدين `alerts` — نفس ترتيب `.sheetButton` — والـguard والمحاولة التانية والدوسة كلهم على نفس الترتيب.

### ٣) `only=` بتاعة ران الباتش (١١ تستًا بالحرف، عشرة مدخلات)
`Door5GapAuditUITests,Door5GapAccountsUITests/testThePaySheetRecordsItsTitle,Door5GapBuyDeleteDialogUITests,Door5GapChangeEmailUITests,Door5GapDeviceCheckUITests,Door5GapInventoryUITests,Door5GapMembersUITests,Door5GapMealsUITests/testTheEditMealSheetRecordsItsTitle,Door5GapMealsUITests/testTheMealsScreenAndTheNewMealSheetRecordTheirTitles,Door5GapMonitorUITests/testTheQuietMonitorRecordsItsSummaryAndRetryLine`

### ٤) باقي المدخلات
- `suite=full` · `unit=` **فاضية** (كل الـ١٤٢٢ تست وحدة، `counts.py expected --target unit` = 1422) · `device=iPhone 16e` · `runner=macos-26` · `writes=false` · `shots=false`.

### البوابة على الهيد
- `python3 Tools/check_all.py` → **exit 0 · no new findings**
- `counts.py expected --target ui --only "<القائمة فوق>"` → **11**
- `counts.py expected --target ui --only "<نفس القائمة بـAccounts ككلاس>"` → **12** (الفرق هو التست اللي بند ٣ شاله)
- `counts.py expected --target unit` → **1422**
- **مفيش ران في الدفعة دي** قبل مراجعة المعاون للفرق واعتماد المفتش.

## تحديث (الدفعة السابعة عشرة): إصلاح تنبيه الحذف بتشخيص المعاون — الهيد المجمد

**الهيد المجمد:** كوميت السجل ده على `p4-fixture-synthetic-user`، فوق باتش `Door5GapBuyDeleteDialogUITests`. الـSHA بيتبعت في تقرير الدفعة.

### التشخيص اللي بنى عليه الإصلاح (من #706)
- `UITEST-DIALOG sheets=1 alerts=0 hittable=false` ← الـ١ sheet دي **شيت التفاصيل نفسه** (`BuyDetailView`)، **والتنبيه ما فتحش**. (التفسير الأول هنا كان غلط واتصحح بأمر المعاون.)
- `UITEST-DIALOG retry sheets=0 alerts=0 hittable=true` ← المحاولة التانية (دوسة إحداثيات على عنصر مش hittable) **قفلت شيت التفاصيل**.
- يعني: الزرار مش قابل للدوس، والسحب على التطبيق ما وصّلوش، والدوسة الإحداثيات هي اللي ضيّعت الشاشة، والتنبيه ما فتحش أصلًا.

### اللي اتغيّر في `Door5GapBuyDeleteDialogUITests` (الستة بالحرف)
1. السحب بقى على `app.sheets.firstMatch` لو الشيت لسه مفتوح — مش على التطبيق كله.
2. **مفيش دوسة إحداثيات على عنصر مش hittable خالص** (اتشالت `tapDelete()` بالكامل).
3. `guard del.isHittable` قبل الدوسة، وبيفشل برسالته لو الزرار مش قابل للدوس.
4. سؤال «إلغاء» في `app.buttons` (والسجل بقى `.button`).
5. المحاولة التانية محمية بـ`!cancel.exists, sheet.exists, del.isHittable`.
6. أربع سطور تشخيص: `sheets/alerts/hittable` · `sheet-buttons=[…]` · `app-buttons=[…]` · `cancel-exists/sheet-exists`.

### `only=` بتاعة ران الحذف لوحدها (بالحرف)
`Door5GapBuyDeleteDialogUITests` — تست واحد، و`counts.py expected` = **1**.

### باقي المدخلات
- `suite=full` · `unit=` **فاضية** · `device=iPhone 16e` · `runner=macos-26` · `writes=false` · `shots=false` · `ref=p4-fixture-synthetic-user`.

### البوابة
- `python3 Tools/check_all.py` → **exit 0 · no new findings**
- **مفيش ران** قبل مراجعة المعاون واعتماد المفتش.

## تحديث (الدفعة الثامنة عشرة): تصحيح حلقة السحب والسجل — الهيد المجمد

**الهيد المجمد:** كوميت السجل ده على `p4-fixture-synthetic-user`، فوق باتش التصحيح. الـSHA بيتبعت في تقرير الدفعة.

### اللي اتغيّر (٣ بنود من مراجعة المعاون)
1. **حلقة سحب قبل الحكم وقبل الدوسة:** `while !del.isHittable && scrolls < 8 { app.sheets.firstMatch.swipeUp() }` (ولو مفيش sheet: `app.swipeUp()`)، وبعدها `guard del.isHittable`. الحلقة القديمة كانت اتشالت، فالزرار اللي كان `hittable=false` بعد ٦ سحبات كان هيفشل فورًا من غير سحب.
2. **السجل رجع `.sheetButton`** والـguard فضل على `app.buttons` — عشان الدليل ما يبقاش دائري: الحكم على وجود الزرار في `app.buttons`، والسجل على نوع التنبيه.
3. **تصحيح تفسير `sheets=1` في السجل:** دي شيت التفاصيل نفسه، والتنبيه ما فتحش.

### `only=` بتاعة ران الحذف لوحدها (بالحرف)
`Door5GapBuyDeleteDialogUITests` — `counts.py expected` = **1**.

### باقي المدخلات
- `suite=full` · `unit=` **فاضية** · `device=iPhone 16e` · `runner=macos-26` · `writes=false` · `shots=false` · `ref=p4-fixture-synthetic-user`.

### البوابة
- `python3 Tools/check_all.py` → **exit 0 · no new findings**
- **مفيش ران** قبل مراجعة المعاون واعتماد المفتش.

## تحديث (الدفعة التاسعة عشرة): تنبيه الحذف بكود المعاون + لقطة بند ١٢٥ — الهيد المجمد

**الهيد المجمد:** كوميت السجل ده على `p4-fixture-synthetic-user`، فوق باتش تنبيه الحذف. الـSHA بيتبعت في تقرير الدفعة.

### اللي في التست (كود المعاون بالحرف + اللقطة)
- **الـguard:** على زرار «احذف» (`destructive`) — مش «إلغاء».
- **٥ سطور تشخيص بأنواع العناصر:** `sheets/alerts/hittable` · `sheet-buttons` · `app-buttons` · `cancel-in-sheet/cancel-any/destructive` · `cancel-elements=[type=… id=…]`.
- **`:61` («إلغاء»):** `.any` لو ظهر، وإلا `door5Skip` بسببه الموثّق («مش عنصر في شجرة الوصول: لا app.buttons ولا sheet.buttons ولا .any؛ الشيت فيه «احذف» بس»).
- **`:63` (بند ١٢٥):** `door5Record(app, .text, "الصف بيتشال من الحساب ويفضل في السلة ٣٠ يوم.", line: 63)` + **لقطة `DOOR5-SHOT-BuyDetail-125`** والتنبيه مفتوح — الرقم في اسم اللقطة، والربط بالـPNG في `shots/manifest.txt`.

### `only=` بتاعة ران الحذف (بالحرف)
`Door5GapBuyDeleteDialogUITests` — `counts.py expected` = **1**.

### المدخلات (بالحرف — و`shots=true` معتمد للران دي بس)
- `suite=full` · `unit=` **فاضية** · `device=iPhone 16e` · `runner=macos-26` · `writes=false` · **`shots=true`** · `ref=p4-fixture-synthetic-user`.

### البوابة
- `python3 Tools/check_all.py` → **exit 0 · no new findings**
- **مفيش ران** قبل مراجعة المعاون واعتماد المفتش.
## تحديث (الدفعة العشرون): جرد موجّه وغاز الأنبوبة + «إلغاء» في الـalerts والـconfirmationDialog — الهيد المجمد

**الهيد المجمد:** كوميت السجل ده على `p4-fixture-synthetic-user`، فوق باتش الدفعة. الـSHA في تقرير الدفعة.

### اللي اتغيّر (٤ ملفات تست)
1. **«إلغاء» في `confirmationDialog` → `.any`** (٤ بنود — الزرار مش في `app.buttons`):
   `HomeView.swift:130` · `AccountView.swift:190` · `OpenBooksView.swift:240` · `OpenBooksView.swift:249`.
2. **«إلغاء» في `alert` → `.button`** (٣ بنود — الـalert بيعرض زرايره في `app.buttons`):
   `NewSupplierPrompt.swift:27` (alert «مورد جديد») · `StocktakeView.swift:91` (alert «تأكيد الجرد») · `GasView.swift:278` (alert «تقفل الأنبوبة وتوزّع الباقي؟»).
3. **`Door5SheetStocktakeUITests` — التسلسل اتصحّح:** كان بيستنى زرار «سجّل» (ده جوّه الـalert، مش على الشاشة). بقى: يفتح «جرد موجّه» → يستنى عنوان الـnav أو خانة العدّ `stocktake.count` → يسجّل `:95` (`.text`) و`:44` و`:116` (`.textfield` — الاتنين placeholder خانات: `TextField(placeholder, text:)` في `FieldRow` وخانة العدّ) → يدوس «جرد» `:124` كـ`.button` → يستنى alert «تأكيد الجرد» → يسجّل `:84` و`:89` و`:91` → لقطة. الـ٣ `return` المبكرة بقت `XCTFail`.
4. **`Door5SheetGasUITests` كمّل:** سجل `GasView.swift:139` («الأنبوبة خلصت — وزّع الباقي كله»)، نص `:276` «تقفل الأنبوبة وتوزّع الباقي؟»، `:278` `.button`، والـguards `XCTFail`.
5. **`Door5RemainingLinesUITests`:** سكب `GasView.swift:139` اتشال (بقى مسجّل في تست الغاز).

### `only=` بتاعة ران الدفعة (٧ كلاسات — من غير `RemainingLines`)
`Door5SheetStocktakeUITests,Door5SheetGasUITests,Door5OfficerRoleUITests,Door5SheetHomeUndoUITests,Door5SheetNewSupplierUITests,Door5SheetAccountSignOutUITests,Door5SheetOpenBooksUITests`

اشتقاقها: الـ٣ بنود اللي في الـalerts عايشة في كلاساتها هي (`NewSupplierPrompt:27`→`SheetNewSupplier` · `StocktakeView:91`→`SheetStocktake` · `GasView:278`→`SheetGas`)، والـ٤ بنود الـ`confirmationDialog` في `SheetHomeUndo` (Home 130) و`SheetAccountSignOut` (Account 190) و`SheetOpenBooks` (OpenBooks 240+249). زائد `OfficerRole`. `RemainingLines` اتشال بأمر المعاون (كان هيستهلك سطور النتائج).
`counts.py expected --target ui --only "<الليستة>"` = **11 تست**.

### المدخلات
- `suite=full` · `unit=` **فاضية** · `device=iPhone 16e` · `runner=macos-26` · `writes=false` · **`shots=true`** (الدفعة دي بتاخد لقطات: `door5Shot` في تأكيد الجرد وإقفال الأنبوبة) · `ref=p4-fixture-synthetic-user`.

### البوابة
- `python3 Tools/check_all.py` → **exit 0 · no new findings**
- `evidence/door5/verify_log.py` → **1185 literal · 0 mismatch** · `check_item_ids.py` → **unmapped 0**
- **مفيش ران** قبل مراجعة المعاون واعتماد المفتش.
