# المقامات والأعداد

قرار الناظر في seq300 (٣٠ ديسمبر ٢٠٢٦)، ونقله لينا إن كلامه كلام طاهر. الملف ده هو قاعدة المقامات
وأعداد ران الفيكستشر، ومكانه هنا عشان أي حد يقرا ران يعرف على أي أساس اتحكم عليه.

## ١) العدد المتوقع بيتشتق من الكود

أداة واحدة: `tools/tests/counts.py`. مفيش مقام مكتوب باليد في الوركفلو.

| التارجت | الاشتقاق |
|---|---|
| `unit` | عدد `func test…()` في `SufraTests/*.swift` |
| `ui` | نفسه في `SufraUITests/*.swift` |
| `gate` | نفسه في ملفات `SufraTests/` اللي في `tools/gate/files.txt` |

الفلترة بتمشي بنفس القاعدة:

- `unit=MonthCloseGateTests` أو `only=SufraShotsTests` → **كل تستات الكلاس**، بتتحسب من ملفه.
- `only=SufraShotsTests/test02_ManagerScreens` → **تست واحد**.
- اسم كلاس أو دالة مش موجود في الكود → **فشل الران**. مش صفر ومش «اتخطّى». ده درس #335:
  `only=` اتكتب `Class.method` بدل `Class/method`، والفلتر ماطابقش، والران طلع `SUCCESS` على
  `Executed 0 tests`.

الأرقام اللي كانت بتتقال في التقارير (١١٥٦ للبوابة، ١٣٦٦ للوحدة) **مش مقامات**: كانت قراءة لوج
في لحظة معيّنة. المقام بيتحسب كل ران من الكود، فاللي بيزيد تستاته بيزيد مقامه في نفس الكوميت.

أرقام الهيد اللي فيه الملف ده (اشتقاق، مش ثابت): `unit` = ١٣٧٧ · `ui` = ٨٠ · `gate` = ١١٦٧.

## ٢) الشرط اللي بيتحكم بيه

1. `executed >= expected` — الاتنين مطبوعين في سطر `counts: target=… expected=… executed=…`.
2. صفر فشل.
3. عدد الـ`skipped` مسجّل في نفس السطر.
4. أي skip مش مسجّل في `tools/tests/skips.txt` **بيفشّل الران**، والمسجّل بيتطبع باسمه.
5. الـskip المسجّل اللي ماحصلش في الران بيتطبع للمعلومة (مش فشل).
6. اللوج لازم يكون بتاع التارجت الصح: لوج مفيهوش `SufraTests.xctest` مابيتقبلش كتقرير وحدة،
   ونفس الحاجة للواجهة — عشان لوج الوحدة مايعدّيش مكان لوج الواجهة بعدد أكبر.

`tools/tests/skips.txt` صيغته: التارجت، مسافة، `Class/method`، وبعدها تعليق فيه **السبب**.
السطر اللي بلا سبب مرفوض في المراجعة حتى لو الأداة بتقبله.

## ٣) لو الاشتقاق نفسه مش ممكن

لو التستات بقت مولّدة (أو جاية من ملف مش في القايمة)، الاشتقاق بيتوقف وساعتها:

- الحد الأدنى الموثّق في الجدول اللي تحت: العدد، وتاريخ كتابته، وسبب إن الاشتقاق مش ممكن.
- قاعدة التحديث: أي كوميت بيزوّد أو بيشيل تستات بيحدّث السطر **في نفس الكوميت**، والمراجع بيتأكد
  إن الفرق في العدد = الفرق اللي في `git show --stat`.
- الأداة لازم تطبع إنها ماشية على الحد الأدنى مش على الاشتقاق.

| التارجت | الحد الأدنى | التاريخ | السبب |
|---|---|---|---|
| — | — | — | مفيش: التلاتة بيتشتقوا من الكود دلوقتي |

## ٤) ران الفيكستشر: مفيش سقف بالحذف

- **ممنوع** مسح صف قديم عشان «نسقّف» القاعدة، وممنوع أي حذف أو تنظيف في ران الفيكستشر.
- كل ران بيطبع الأعداد **قبل وبعد** من الفيكستشر نفسه: `select 'before' …` في أوله و
  `select 'after' …` في آخره — نفس الأعمدة، فالمقارنة مباشرة.
- النمو المتوقع لكل ران: **+٦** صفوف في `public.battalions` و**+٦** في `public.battalion_data`.
  أي فرق تاني معناه إن حد كتب برّه الفيكستشر أو إن صف اتشال — والاتنين وقفة.
- مفيش ران فيكستشر زيادة من غير سبب مكتوب في التقرير.

## ٥) تغطية `files.txt`: ٣١ ملف من ١٩٥ برّه البوابة

العدد على `e7c276e` (وبعده):

| السؤال | الرقم | التفصيل |
|---|---|---|
| ملفات في هَدف `SufraTests` | **١٩٥** | `SufraTests/*.swift`، كلهم في الهدف (`project.yml` بياخد المجلد كله) |
| منهم في `tools/gate/files.txt` | **١٦٤** | |
| **منهم برّه البوابة** | **٣١** | دول **بيتجمّعوا وبيتنفّذوا في ران ماك** ومش داخلين البوابة — ده الرقم اللي بيتنشر |
| ملفات `SufraUITests` | ٣٣ | هدف منفصل (XCUITest)، ومش داخل البوابة أصلًا، ومش محسوب في الـ٣١ |

**ليه ٢٢١ مش ١٩٥:** `**/*Tests.swift` في الريبو كله = ٢٢١ = ١٩٥ (SufraTests) + ٢٦ (SufraUITests
بأسماء بتنتهي بـ`Tests.swift`). الـ٢٦ دول في هدف تاني، فمش ناقصين من البوابة.

### الملفات الـ٣١: متوقّع مبدئيًا (تحليل ساكن، **لسه ما اتجمّعش**)

التجميع الحقيقي محتاج Swift، والبوابة بتشتغل في ران ماك. الجدول ده قراءة للاستيرادات ومن ملفات
التعريف في البوابة، وبيتأكد أو يتنقض في أول تجربة تجميع.

**مرشّح للإضافة (٧ ملفات، ٢٧ تست):** كل اللي بيستخدموه موجود في البوابة.
`DemoDataTests` (٢) · `DemoScreensTests` (٤) · `NegativeMessageTests` (٣) · `OfficerExitTests` (٧) ·
`SettingsStrictNumberTests` (٣) · `SettleBlockTests` (٥) · `SpendDatesDayTests` (٣).

**مش هيتجمّعوا برّه Xcode (٢٤ ملف) — بالاسم والسبب:**

| الملف | السبب |
|---|---|
| `AccountsDatesTests` · `ChatTests` · `ClockSkewTests` · `DeadSessionTests` · `DocumentLoadTests` · `IssueDeleteTrashTests` · `MealDeleteUndoTests` · `MealEditGateTests` · `MealTotalGuardTests` · `WriteOnceTests` · `ZeroSettleTests` | بيعتمدوا على `AppModel`، و`AppModel.swift` برّه البوابة (SwiftUI/مراقبة حالة) |
| `AccountsTests` · `DemoMealPricesTests` | بيعتمدوا على `StatementDocument` |
| `Items44Batch1Tests` | `StatementPaper` و`StatementDocument` |
| `Items44Batch2Tests` · `TrashReaderTests` | `TrashView` (SwiftUI) |
| `P6SimpleLayoutTests` | `MoreView` و`MoreSimpleRows` |
| `P6StaleDestinationTests` | `RouteSlot` |
| `P7ServicesTests` | `NotificationCentre` و`NotificationScheduler` |
| `P7TextTests` | `AuditView` و`Components` و`CollectionView` و`Theme` وغيرهم (SwiftUI) |
| `SecurityKeyTests` | `SecurityKeyCrypto` |
| `StatementPaperTests` | `import UIKit` + `StatementPaper` و`Components` |
| `TabBarClearanceTests` | `Layout` |
| `ThemeChoiceTests` | `import SwiftUI` + `ThemeChoice` |

النتيجة المتوقعة بعد إضافة المرشّحين السبعة: ملفات البوابة ١٦٤ ← **١٧١**، وتستات البوابة
١١٦٧ ← **١١٩٤** (الرقم ده اشتقاق من الكود، مش مقام مكتوب). والرقم ده **مايتنشرش كتغطية** قبل ما
التجميع يعدّي في ران.
