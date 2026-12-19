الكل على فرع `p4-security`. عمود الكوميت = آخر كوميت للبند.

| البند | مكتوب؟ | الفرع والكوميت | الدليل (تست/سطر/لقطة) | الناقص إيه |
|---|---|---|---|---|
| 41 | جزئي | p4-security b6d54ff | `.github/workflows/ios.yml:23` مدخل `writes`، `:113` خطوة «التطبيق ما بيكتبش غير لما يتطلب» | مفيش تست بيقرا الوركفلو ويتأكد من قيمة `writes` |
| 72 | نعم | p4-security fdf2187 | `SignUpIntentTests.testAPendingSignUpSurvivesTheAppBeingClosed` | — |
| 73 | نعم | p4-security 447657f | `EmailChangeTests.testADeadSessionIsClearedNotKept` | — |
| 76 | جزئي | p4-security 800986c | `InvitesEngineTests.testAMemberTheRosterDidNotFindIsNeverRemoved` + `06e0239` | migration نطاق الكتيبة في `recover_key` لسه مستند، مش منفّذة |
| 77 | نعم | p4-security 9b9e25a | `InvitesEngineTests.testRevokingAsksBeforeItCancels` | — |
| 126 | جزئي | p4-security 877148c | `PaymentsEngineTests:26` | migration تحقق الصلاحية في الـRPCs (`82913a4`) مستند، مش منفّذ |
| 128 | نعم | p4-security 3d8e137 | `ConfigTests.testTheWriteModeSaysWhyNotJustWhether` | — |
| 149 | نعم | p4-security c51448a | `AccountDeletionTests.testTheGateCountsMembersNotOfficers` | — |
| 150 | نعم | p4-security 6957839 | `SignInView.swift:181` — `password = ""` عند تغيير التبويب | مفيش تست (شاشة) |
| 187 | نعم | p4-security 245c49a | `SignInRulesTests.testTheResetButtonIsClosedWhileTheEmailFieldIsEmpty` | — |
| 190 | جزئي | p4-security b65d37f | `SecurityKeyTests` + `SecurityQuestionView.swift:72` تحقق الطول | **مسح سؤال الأمان** مش معمول — مستني قرار |
| 192 | جزئي | p4-security 96e88d5 | `PrivacyView.swift:78` زرار الخروج | **مسح بيانات الموبايل** مش معمول — محتاج قرار إيه اللي بيتمسح |
| 222 | نعم | p4-security d2d00b0 | `InvitesEngineTests.testADeputyNameIsWrittenOnce` | — |
| 223 | نعم | p4-security b65d37f | `SecurityQuestionView.swift:30-45` زرار إظهار الجواب | مفيش تست (شاشة) |
| 228 | نعم | p4-security 0a52eb0 | `PrivacyView.swift:24-46` النص بيغطي كل اللي بيتخزن | مفيش تست (نص) |
| 230 | نعم | p4-security fa4fe75 | `RecoveryLockTests:21` | — |
| 231 | نعم | p4-security fa4fe75 | `RecoveryLockTests:62` | — |
| 232 | جزئي | p4-security 80a8c00 | `CodeAttemptsTests` | migration الحد على السيرفر (`2026-12-18_code_attempts.sql`) مستند، مش منفّذ |
| 233 | نعم | p4-security af97b88 | `EmailChangeTests.testTheEndingDecidesSuccessNotTheWording` | — |
| 234 | نعم | p4-security 63f31e3 | `AccountView.swift:200-206` كلمة السر خطوة قبل أي تغيير | مفيش تست (شاشة) |
| 237 | جزئي | p4-security e03babf | `RecoveryCodeTests` + `RecoveryClosedTests` | migration نطاق الكتيبة في `recover_key` (`06e0239`) مستند |
| 239 | جزئي | p4-security 9ebefc7 | `WriteGateTests` (٧ تستات) | السيرفر نفسه لسه مش عارف إن النداء جاي من بناء قراءة — محتاج قرار |
| 240 | نعم | p4-security f2c835d | `InvitesEngineTests.testAMemberTheRosterDidNotFindIsNeverRemoved` | — |
| 241 | نعم | p4-security dc51dec | `ChatTests:18` | — |
| 242 | نعم | p4-security 0a7e504 | `ConfigTests.testCaptchaIsOffByDecision` | — |
| 243 | نعم | p4-security e4033de | الران `#185`: خطوة `Fail if any test failed` وقعت لما كان فيه تست فاشل | مفيش تست وحدة (بند CI) |
| 250 | نعم | p4-security e87229f | `SessionTests` + `SecurityKeyTests` + `aaef8f8` | — |
| 257 | نعم | p4-security 40396e0 | الران `#185`: `Build twice and compare` عدّت، و`Tools checkers` بقت في البناء | باتش البوابة في الوركفلو (`p4-workflow-gate.patch`) لسه مش مطبّق |

**الحاصل:** ٢٠ نعم، ٨ جزئي، ٠ لأ.
