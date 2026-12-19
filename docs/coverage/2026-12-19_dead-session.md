# تغطية الملفات الملموسة — الجلسة الميتة (١٩ ديسمبر ٢٠٢٦)

كل ملف Swift اتلمس في `82d3764..fc41aec`، وهل البوابة المحلية بتجمّعه ولا لأ، وإيه اللي بيثبت إنه
بيتبني. السبب: الرانين `#181` و`#182` وقعوا على `AppModelInvites.swift:30` — `cannot find 'http' in
scope` — وهو ملف **مش** في البوابة، فالبوابة كانت هدّت ثقة كدابة عليه. `swiftc -parse` عدّى عليه
لأنه بيتأكد من الشكل مش من النطاق ولا الأنواع.

## القايمة

| الملف | في البوابة؟ | إيه اللي بيثبت إنه بيتبني |
|---|---|---|
| `Sufra/AccountDeletion.swift` | **أيوه** | البوابة (جملة `deleted`) + ران macOS |
| `Sufra/SessionVerdict.swift` | **أيوه** (ملف جديد، اتضاف للبوابة) | البوابة: ٢٠ تست |
| `SufraTests/SessionVerdictTests.swift` | **أيوه** (اتضاف) | البوابة |
| `Sufra/AppModel.swift` | **لأ** — `@MainActor` + الموديلز كلها | ران macOS بس (بناء + تستات) |
| `Sufra/AppModelChat.swift` | **لأ** — extension على `AppModel` | ران macOS بس |
| `Sufra/AppModelInvites.swift` | **لأ** — extension على `AppModel` | ران macOS بس |
| `Sufra/ReceiptUpload.swift` | **لأ** — extension على `AppModel` | ران macOS بس |
| `SufraTests/DeadSessionTests.swift` | **لأ** — بتبني `AppModel` | ران macOS بس (٩ تستات) |
| `SufraUITests/DeadSessionUITests.swift` | **لأ** — UI | ران macOS بس (٢ تستات) |

**٤ من ٦ ملفات مصدر مش مغطّاة محليًا.** كلها extensions على `AppModel` أو `AppModel` نفسه، والباقي
بيجرّ معاه `Models.swift` والـ`UIKit`/`SwiftUI`، فالـ`swiftc` على لينكس ما بيقدرش يجمّعها.

## ملفات البوابة (٢٨ مصدر + ١٥ تست + بديل واحد)

المصادر (٢٨) + البديل `GateStubs`: `AccountDeletion AppLock AppMode AppVersion Authority BooksEngine CameraAccess CodeAttempts
Config DeficitSplit EmailChange GasGuard GateStubs InvitesEngine MemberExport NumberText ReceiptStorage
RecoveryClosed RecoveryCode RecoveryLock Reminders RootGate SaveRefusal SessionVerdict SignInRules
SignUpIntent Tour UndoStack WriteGate` — دول ٢٨، و`GateStubs` هو البديل اللي بيكمّل الـ٢٩ اللي
بيتجمّعوا.

التستات: `AccountDeletion Authority CodeAttempts Config EmailChange InvitesEngine MemberExport
RecoveryClosed RecoveryCode RecoveryLock RootGate SessionVerdict SignInRules SignUpIntent WriteGate`.

## حدود حقيقية لازم تتقال

- **البوابة بقت في الريبو:** `Tools/gate/` — السكريبت والقايمة والبدائل. أمر واحد بيشغّلها:
  `Tools/gate/gate.sh`. اللي بيقرا الريبو يقدر يعيدها بنفسه دلوقتي.
- **`swiftc -parse` مش تغطية.** بيقول إن الملف شكله سليم، ومابيقولش إن الأسماء في نطاقها ولا الأنواع
  متطابقة. الملفات الـ٤ اللي فوق معاها `-parse` نضيف بس، وده مش دليل بناء.
- **اللي بيثبت فعلًا هو ران macOS.** أي ملف في القايمة دي بيتغيّر، لازم الران يشوفه قبل ما حد يقول
  إنه شغّال.

## بنود مفتوحة: ٥ تستات شاشة متخطّية

متخطّية قبل شغلي وبعده: نفس الـ٥ بالحرف في الران `#167` (`82d3764`) والران `#185` (`fc41aec`).
**التخطّي مش تغطية** — التست بيعدّي من غير ما يثبت حاجة.

| التست | البند | صاحبه | نقطة التخطّي |
|---|---|---|---|
| `testItem03TheDayCloseTakesTheShortageOutOnce` | ٠٣ | م٣ | `reveal(home.dayclose)` — «التقفيل ما بقاش قابل للضغط» |
| `testItem30ADoubleTapOnCollectRecordsOneWrite` | ٣٠ | م٢ | `open("more.cashbook", …)` |
| `testItem16OpeningTheBooksDoesNotCountCreditStockAsAnAsset` | ١٦ | لسه ما اتسمّاش | `open("more.openbooks", …)` |
| `testItem16bTypingMoreCashThanCameInLeavesTheGapUnclosed` | ١٦ب | لسه ما اتسمّاش | `open("more.openbooks", …)` |
| `testItem28TheBooksCanBeOpenedWithStockOnCredit` | ٢٨ | لسه ما اتسمّاش | `open("more.openbooks", …)` |

### اللي لقيته عن السبب

`SufraUITests/MoreNavigation.swift` اتلمس مرتين، الاتنين ١٨ ديسمبر، والاتنين لوكيل تاني:

- **`51c2bb8`** (موجود على كل الفروع) — إعادة كتابة فتح صفوف «المزيد»: المشي على القايمة لحد ما الصف
  يبقى قابل للضغط فعلًا، وإعادة قراءة العنصر لحظة الضغط، والانتظار على **شريط تنقّل الشاشة الهدف**
  مش على معرّف الجذر — لأن معرّف الجذر موجود على شاشة «المزيد» نفسها، فالانتظار عليه كان بيعدّي من غير
  ما صف واحد يفتح.
- **`22b5396`** (**على `ui-tests` بس**) — زوّد `openDayClose(in:)` لفتح «تقفيل اليوم»: البلاطة جوّه
  مساحة اللمس للشريط العائم، فالضغطة في مكانها بتتبلع، ونفس الضغطة بتشتغل بعد swipeUp. الدالة بتضغط،
  ولو الشاشة ما جاتش بتسحب مرة وتضغط تاني. مستشهد بالران #46.

`testItem03` بيوقع بالظبط على الـshortcut اللي `openDayClose` بتحله، و**`22b5396` مش على الفرع ده**.
التلاتة بتوع `more.openbooks` و`more.cashbook` بيمرّوا على `openMoreRow` اللي اتصلح في `51c2bb8` وبرضه
بيتخطّوا — يعني التخطّي هناك مش من الفتح نفسه، ومحتاج `.xcresult` يقول أي شرط اترمى بالظبط.
