# الـ٥٩ صف «محتاج تعديل كود» — حالة كل صف بعد التنفيذ

المصدر: `gap-missing-2-2b3d98f4.csv` (٧٥ صفًا: ٥٩ محتاج تعديل كود · ١١ مش متحقق · ٥ مش قابل للأتمتة).
الجدول ده على الـ٥٩ بس. صفر تغيير في الإنتاج: كل السويتشات الجديدة جوه `#if DEBUG` وبترجع لسلوكها في الريليز.

## الحصيلة

- **سويتش كان موجود: 28** — الحالة كانت متاحة والسطر كان بيتطبع SKIP في كلاس المسح.
- **سويتش جديد: 20** — الحالة ماكانتش موجودة خالص في الديمو.
- **سويتش موجود واتوسّع: 3** — `SUFRA_DEMO_ARCHIVE` كان بيحط صف الشهر بس، من غير صفوف `arch`، فالأرشيف كان بيفتح على «مفيش وجبات محفوظة».
- **حالة موجودة أصلًا: 1** — الديمو عنده تنبيهات «ملاحظة عادية».
- **تفاعل فقط، مش محتاج كود: 5** — الحالة بتتفتح بالدوس جوه الشاشة.
- **مش محتاج كود: 1** — عنوان شريط، مش عنصر مستقل.
- **موقوف: 1** — #556 محتوى إنتاج، مستني كلمة طاهر.

## الصفوف

| # | الموضع | النص | السويتش/التعديل | الحالة | الوصول |
|---|---|---|---|---|---|
| 233 | `MealsView.swift:659` | مفيش أصناف في المخزن. سجّل المشتريات الأول. | `SUFRA_DEMO_EMPTY_STOCK` | موجود | شيت إضافة الوجبة |
| 262 | `ArchivedMealsView.swift:22` | مفيش وجبات محفوظة للشهر ده. | `SUFRA_DEMO_EMPTY_MONTH` | موجود | الأرشيف ← شهر فاضي |
| 264 | `ArchivedMealsView.swift:30` | الشهر مقفول — بتتقرا بس | `SUFRA_DEMO_ARCHIVE` | موجود (اتوسّع) | الأرشيف ← شهر فيه وجبات |
| 265 | `ArchivedMealsView.swift:39` | جنيه | `SUFRA_DEMO_ARCHIVE` | موجود (اتوسّع) | الأرشيف ← شهر فيه وجبات |
| 266 | `ArchivedMealsView.swift:57` | وجبات | `—` | مش محتاج كود | عنوان شريط «وجبات <الشهر>» |
| 267 | `ArchivedMealsView.swift:68` | مدعومة | `SUFRA_DEMO_ARCHIVE` | موجود (اتوسّع) | الأرشيف ← شهر فيه وجبات |
| 277 | `InventoryView.swift:68` | جرّب تاني | `SUFRA_DEMO_ERROR` | موجود | شاشة المخزون |
| 285 | `InventoryView.swift:253` | اللي اتصرف منها بيتخصم من الوجبات المسجلة. ضيفها للمشتريات عشان ترجع للمخزن. | `SUFRA_DEMO_FINISHED_STOCK` | جديد | شاشة المخزون |
| 286 | `InventoryView.swift:260` | ضيفها للمشتريات | `SUFRA_DEMO_FINISHED_STOCK` | جديد | شاشة المخزون |
| 326 | `AccountsView.swift:39` | ضيف الضباط الأول من «الضباط». | `SUFRA_DEMO_NO_OFFICERS` | موجود | شاشة الحساب |
| 349 | `AccountsView.swift:283` | مفيش دفعات. | `SUFRA_DEMO_NO_PAYS` | موجود | الحساب ← كشف الضابط |
| 355 | `AccountsView.swift:409` | مفيش وجبات على حسابه. | `SUFRA_DEMO_NO_MEALS` | موجود | الحساب ← كشف الضابط |
| 357 | `AccountsView.swift:434` | مقدرتش أجهّز ملف الكشف. جرّب تفتحه تاني. | `SUFRA_DEMO_PDF_FAIL` | موجود | الحساب ← كشف الضابط |
| 373 | `MembersView.swift:287` | إلغاء الكود | `SUFRA_DEMO_ADMIN` | جديد | الأعضاء ← لوحة الأدمن ← تنبيه |
| 374 | `MembersView.swift:291` | رجوع | `SUFRA_DEMO_ADMIN` | جديد | الأعضاء ← لوحة الأدمن ← تنبيه |
| 377 | `MembersView.swift:329` | كوّد كتيبة جديدة | `SUFRA_DEMO_ADMIN` | جديد | الأعضاء ← لوحة الأدمن |
| 379 | `MembersView.swift:345` | بتشوف الأسماء والأعداد بس، مش بيانات الميس. | `SUFRA_DEMO_ADMIN` | جديد | الأعضاء ← لوحة الأدمن |
| 392 | `CollectionView.swift:103` | ضيف الضباط الأول. | `SUFRA_DEMO_NO_OFFICERS` | موجود | شاشة التحصيل |
| 407 | `CollectionView.swift:504` | بيملا كل اللي عليه متبقي برقمه، ويسيب اللي ملهوش متبقي ويقولك مين اتساب. أي رقم كتبته بنفسك بيتبدّل باللي بيتملى — عدّله قبل ما تسجّل. | `—` | تفاعل فقط | التحصيل ← شيت «قرار التفريغ» |
| 408 | `CollectionView.swift:508` | قرار التفريغ | `—` | تفاعل فقط | التحصيل ← شيت «قرار التفريغ» |
| 409 | `OfficersView.swift:62` | مفيش ضباط لسه. ضيف الأسماء من + فوق، وبعدها الشاشات التانية هتشتغل. | `SUFRA_DEMO_NO_OFFICERS` | موجود | شاشة الضباط |
| 417 | `OfficersView.swift:186` | إجازة | `SUFRA_DEMO_LEAVE_TODAY` | موجود | شاشة الضباط |
| 423 | `OfficersView.swift:269` | رصيد متبقّي: | `SUFRA_DEMO_SETTLE_OWED` | جديد | الضباط ← «اللي سابوا الميس» |
| 424 | `OfficersView.swift:279` | رجّعه | `SUFRA_DEMO_SETTLE_PAID` | موجود | الضباط ← «اللي سابوا الميس» |
| 442 | `OfficersView.swift:498` | • | `SUFRA_DEMO_CLEAN_OFFICER` | موجود | الضباط ← تنبيه الحذف |
| 473 | `MiscView.swift:57` | لسه مفيش نثريات مسجلة. | `SUFRA_DEMO_NO_INCIDENTALS` | موجود | المتنوع |
| 476 | `MiscView.swift:102` | لسه مفيش ضباط في الكتيبة. | `SUFRA_DEMO_NO_OFFICERS` | موجود | المتنوع |
| 483 | `IssuesView.swift:126` | مفيش أصناف في المخزن. سجّل المشتريات الأول. | `SUFRA_DEMO_EMPTY_STOCK` | موجود | شاشة الصرف |
| 484 | `IssuesView.swift:217` | إلغاء التعديل | `—` | تفاعل فقط | الصرف ← دوس صف في السجل |
| 508 | `MonthCloseView.swift:229` | نثريات ما اتكتبش متبقيها (هتتحسب اتستهلكت كلها): | `SUFRA_DEMO_NEGATIVE_STOCK` | موجود | قفل الشهر |
| 528 | `MonitorView.swift:154` | تراجع عن آخر عملية | `SUFRA_DEMO_UNDO` | موجود | المراقبة |
| 532 | `MonitorView.swift:289` | تنبيه | `SUFRA_DEMO_MONITOR_PLAN` | جديد | المراقبة ← شيت التنبيه |
| 533 | `MonitorView.swift:293` | تم | `SUFRA_DEMO_MONITOR_PLAN` | جديد | المراقبة ← شيت التنبيه |
| 538 | `MonitorView.swift:384` | مفيش حاجة هتتنفذ غير لما توافق. التنفيذ بيتسجل في السجل، وتقدر ترجع عنه. | `SUFRA_DEMO_MONITOR_PLAN` | جديد | المراقبة ← شيت التنفيذ |
| 539 | `MonitorView.swift:398` | نفّذ | `SUFRA_DEMO_MONITOR_PLAN` | جديد | المراقبة ← شيت التنفيذ |
| 540 | `MonitorView.swift:413` | إلغاء | `SUFRA_DEMO_MONITOR_PLAN` | جديد | المراقبة ← شيت التنفيذ |
| 556 | `GuideView.swift:170` | مكانها: | `—` | موقوف | محتوى إنتاج — كلمة طاهر |
| 606 | `AccountView.swift:225` | كلمة السر صح. اكتب الإيميل الجديد. | `SUFRA_DEMO_EMAIL_VERIFIED` | موجود | حسابي ← تغيير الإيميل |
| 621 | `OpenBooksView.swift:120` | فرق لسه | `SUFRA_DEMO_BOOK_GAP` | موجود | بداية الحساب |
| 624 | `OpenBooksView.swift:228` | ضيف الضباط الأول. | `SUFRA_DEMO_NO_OFFICERS` | موجود | بداية الحساب |
| 753 | `IssuesView.swift:206` | حفظ التعديل | `—` | تفاعل فقط | الصرف ← دوس صف في السجل |
| 755 | `IssuesView.swift:284` | من غير تاريخ | `SUFRA_DEMO_ISSUE_NO_DATE` | جديد | الصرف ← السجل |
| 764 | `MiscView.swift:46` | مفيش أنبوبة | `SUFRA_DEMO_NO_GAS` | جديد | المتنوع |
| 765 | `MonitorView.swift:89` | الفترة مفتوحة من يوم | `SUFRA_DEMO_PERIOD_ONE_DAY` | جديد | المراقبة |
| 766 | `MonitorView.swift:89` | الفترة مفتوحة من \(days) يوم | `SUFRA_DEMO_OPEN_DAY` | موجود | المراقبة |
| 767 | `MonitorView.swift:283` | خطأ | `SUFRA_DEMO_MONITOR_PLAN` | جديد | المراقبة ← شيت التنبيه |
| 768 | `MonitorView.swift:283` | ملاحظة عادية | `—` | حالة موجودة | المراقبة ← شيت التنبيه |
| 807 | `AccountView.swift:233` | الإيميل الجديد | `SUFRA_DEMO_EMAIL_VERIFIED` | موجود | حسابي ← تغيير الإيميل |
| 808 | `AccountView.swift:246` | غيّر الإيميل | `SUFRA_DEMO_EMAIL_VERIFIED` | موجود | حسابي ← تغيير الإيميل |
| 820 | `CashBookView.swift:143` | العدّ الفعلي | `SUFRA_DEMO_SHORT_COUNT` | موجود | دفتر الخزنة |
| 894 | `MealPlanView.swift:280` | الحساب | `—` | تفاعل فقط | خطة الوجبة ← كتابة أرقام |
| 913 | `MembersView.swift:302` | لوحة الأدمن — الأكواد | `SUFRA_DEMO_ADMIN` | جديد | الأعضاء |
| 914 | `MembersView.swift:327` | ملاحظة للكود (مثلاً اسم الكتيبة) | `SUFRA_DEMO_ADMIN` | جديد | الأعضاء |
| 927 | `MonthCloseView.swift:221` | محتاج مراجعة | `SUFRA_DEMO_NEGATIVE_STOCK` | موجود | قفل الشهر |
| 1044 | `AccountView.swift:234` | الإيميل الجديد | `SUFRA_DEMO_EMAIL_VERIFIED` | موجود | حسابي ← تغيير الإيميل |
| 1045 | `AccountView.swift:240` | الإيميل الجديد تاني | `SUFRA_DEMO_EMAIL_VERIFIED` | موجود | حسابي ← تغيير الإيميل |
| 1078 | `MealsView.swift:649` | صرف (من غير فلوس) | `SUFRA_DEMO_ISSUED` | موجود | شيت إضافة الوجبة |
| 1093 | `MonitorView.swift:254` | الحل المقترح | `SUFRA_DEMO_MONITOR_PLAN` | جديد | المراقبة ← شيت التنبيه |
| 1094 | `MonitorView.swift:259` | مكانها | `SUFRA_DEMO_MONITOR_PLAN` | جديد | المراقبة ← شيت التنبيه |

## السويتشات الجديدة (كود)

| السويتش | اللي بيعمله | الصفوف |
|---|---|---|
| `SUFRA_DEMO_FINISHED_STOCK` | بيستهلك كل «خضار» اللي اتشرت (١٢ كيلو)، فسطر المخزن يبقى صفر والصنف يفضل في القايمة | #285 #286 |
| `SUFRA_DEMO_NO_GAS` | بيشيل أنابيب الغاز، فالمتنوع يقول «مفيش أنبوبة» | #764 |
| `SUFRA_DEMO_ISSUE_NO_DATE` | بيضيف صرف من غير تاريخ | #755 |
| `SUFRA_DEMO_SETTLE_OWED` | بيضيف تصفية مدفوعة بصافي ٢٥، فسطر «رصيد متبقّي:» يظهر | #423 |
| `SUFRA_DEMO_MONITOR_PLAN` | بيعلّم وجبة بأنبوبة مش موجودة: تنبيه «خطأ» + خطة «شيل العلامة» | #532 #533 #538 #539 #540 #767 #1093 #1094 |
| `SUFRA_DEMO_PERIOD_ONE_DAY` | بيحط بداية الفترة بيوم أمس، فالنص القصير «الفترة مفتوحة من يوم» يظهر | #765 |
| `SUFRA_DEMO_ADMIN` | بيفتح لوحة الأدمن في الديمو (كود واحد + كتيبة واحدة) | #373 #374 #377 #379 #913 #914 |
| `SUFRA_DEMO_ARCHIVE` (اتوسّع) | بيضيف صفوف `arch` مختومة بـ`per`، فالأرشيف بيعرض الوجبات بدل «مفيش وجبات» | #264 #265 #267 |
