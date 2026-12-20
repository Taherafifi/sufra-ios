import XCTest
@testable import Sufra

/// م٧ — نصوص وشكل: البنود اللي بتتصلح في جملة أو سطر.
///
/// التستات هنا بتقرا النص من مكانه في الكود مش من الشاشة، لأن الـunit مابيشوفش الشاشة.
/// عشان كده كل جملة بتتصلح بتتحوّل ثابت في نوعها، والتست بيمسك الغلطة لو رجعت تاني.
/// الدليل البصري (لقطة قبل وبعد) بيتولد من ران الواجهة اللي بيمشي مع نفس الكوميت.
final class P7TextTests: XCTestCase {

    // MARK: - ١٩٧ — غلطة مطبعية ظاهرة في تقفيل اليوم

    /// «هينب بان» كانت مطبوعة تحت خانة العدّ. الصح «هيبان».
    func test197DayCloseCountHintIsSpelledRight() {
        let hint = DailyCloseView.countHint
        XCTAssertTrue(hint.contains("هيبان"), "جملة تقفيل اليوم لازم تقول «هيبان»")
        XCTAssertFalse(hint.contains("هينب"), "«هينب بان» غلطة مطبعية، مش كلمة")
    }

    /// الجملة نفسها لسه بتقول اللي كانت بتقوله: الفرق بيظهر هنا، وسيبها فاضية لو مش عايز تعدّ.
    func test197DayCloseCountHintStillSaysWhatItMeant() {
        let hint = DailyCloseView.countHint
        XCTAssertTrue(hint.contains("الفرق بين العدّ والدفتر"))
        XCTAssertTrue(hint.contains("قبل التقفيل"))
        XCTAssertTrue(hint.contains("سيبها فاضية"))
    }
}

// MARK: - ١٨٢ — «أغلق الشهر من الإعدادات» ومكانه في المزيد

extension P7TextTests {

    private func monitorDoc() throws -> BattalionData {
        let json = """
        {"per":1, "perStart":"2026-11-01", "cash0":0, "fee":100,
         "officers":[{"id":"o1","name":"محمود","ph":"01000000000","dep":100,"req":100}],
         "deps":[{"o":"o1","a":100,"cash":true,"folded":false,"d":"2026-11-02"}]}
        """
        return try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    /// تنبيه الفترة المفتوحة كان بيقول «من الإعدادات»، والقفل في المزيد. الاسم في التنبيه
    /// وفي مكانه بقى «قفل الشهر» اللي هو عنوان الشاشة نفسها في المزيد.
    func test182TheOpenPeriodFindingPointsAtTheMonthCloseScreen() throws {
        let doc = try monitorDoc()
        let finding = try XCTUnwrap(MonitorEngine.findings(doc, today: "2026-12-18")
            .first { $0.id == "open" }, "تنبيه الفترة المفتوحة لازم يظهر")
        XCTAssertTrue(finding.fix.contains("المزيد"), "التنبيه بيدل على المزيد مش الإعدادات")
        XCTAssertFalse(finding.fix.contains("الإعدادات"), "مفيش قفل شهر في الإعدادات")
        XCTAssertEqual(finding.place, "قفل الشهر")
    }

    /// ونفس الجملة اللي تحت الكارت في المراقبة بتقول نفس المكان.
    func test182TheCardUnderThePeriodSaysTheSamePlace() {
        let text = MonitorView.periodHint
        XCTAssertTrue(text.contains("المزيد"))
        XCTAssertFalse(text.contains("الإعدادات"))
    }
}

// MARK: - ٣٧ — إجازة ضابط متمسوحة بتعرض الـid الخام

extension P7TextTests {

    private func leaveDoc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    /// الضابط اللي لسه في القايمة بيتكتب اسمه.
    func test37ALeaveShowsTheOfficersName() throws {
        let doc = try leaveDoc("""
        {"officers":[{"id":"o1","name":"محمود"}],
         "leaves":[{"o":"o1","from":"2026-12-10","to":"2026-12-14","note":""}]}
        """)
        let leave = try XCTUnwrap(doc.leaves.first)
        XCTAssertEqual(RosterEngine.leaveName(leave, officers: doc.officers), "محمود")
    }

    /// الضابط المتمسوح: السطر بيقول «ضابط محذوف»، مش المعرّف الخام.
    func test37ALeaveForADeletedOfficerSaysSoInsteadOfTheID() throws {
        let doc = try leaveDoc("""
        {"officers":[{"id":"o1","name":"محمود"}],
         "leaves":[{"o":"o9x8y7","from":"2026-12-10","to":"2026-12-14","note":"سفر"}]}
        """)
        let leave = try XCTUnwrap(doc.leaves.first)
        let name = RosterEngine.leaveName(leave, officers: doc.officers)
        XCTAssertEqual(name, "ضابط محذوف")
        XCTAssertFalse(name.contains("o9x8y7"), "المعرّف الخام ما بيظهرش على الشاشة")
    }

    /// إجازة بلا معرّف، أو ضابط في القايمة من غير اسم: نفس الجواب.
    func test37AnEmptyOrNamelessLeaveFallsBackTheSameWay() throws {
        let doc = try leaveDoc("""
        {"officers":[{"id":"o1","name":""}],
         "leaves":[{"o":"","from":"2026-12-10","to":"2026-12-14","note":""},
                   {"o":"o1","from":"2026-12-10","to":"2026-12-14","note":""}]}
        """)
        XCTAssertEqual(doc.leaves.count, 2)
        for leave in doc.leaves {
            XCTAssertEqual(RosterEngine.leaveName(leave, officers: doc.officers), "ضابط محذوف")
        }
    }
}

// MARK: - ١٣٥ — رأس «الملاحظات (n)» بقايمة فاضية

extension P7TextTests {

    /// قايمة فاضية مالهاش عنوان. العنوان بيرجع بالعدد لما يكون فيه ملاحظات.
    func test135AnEmptyNotesListHasNoHeader() {
        XCTAssertNil(ReferencesView.notesHeader(count: 0))
        XCTAssertEqual(ReferencesView.notesHeader(count: 3), "الملاحظات (3)")
        XCTAssertEqual(ReferencesView.notesHeader(count: 1), "الملاحظات (1)")
    }
}

// MARK: - ١٣٤ — «الفحوص السبعة» وعدّاد تاني في نفس الشاشة

extension P7TextTests {

    /// العدد بقى في العنوان بس: «في ١ فحص فيهم اختلاف» / «كل الأرقام متسقة».
    /// العدّاد المنفصل اللي كان تحت الشرايط («N من ٧ فحوص») اتشال.
    func test134TheHeroStatesTheCountOnce() {
        XCTAssertEqual(AuditView.heroTitle(ok: 7, total: 7), "كل الأرقام متسقة")
        XCTAssertEqual(AuditView.heroTitle(ok: 6, total: 7), "في 1 فحص فيهم اختلاف")
        XCTAssertEqual(AuditView.heroTitle(ok: 0, total: 7), "في 7 فحص فيهم اختلاف")
    }
}

// MARK: - ١٧٣ — قوايم مقصوصة من غير إشارة

extension P7TextTests {

    /// آخر ١٢ وجبة: لما يكون فيه أكتر، السطر بيقول الكل كام.
    func test173ACutListSaysHowManyThereAre() {
        XCTAssertEqual(ListCut.line(shown: 12, total: 40, side: .last, unit: "وجبة"),
                       "بتبان آخر 12 وجبة من 40")
    }

    /// أول ١٠ أيام: نفس القاعدة من الناحية التانية.
    func test173TheOtherSideSaysFirst() {
        XCTAssertEqual(ListCut.line(shown: 10, total: 31, side: .first, unit: "يوم"),
                       "بتبان أول 10 يوم من 31")
    }

    /// قايمة كاملة مالهاش سطر: مفيش قص يبقى مفيش كلام.
    func test173AFullListHasNoLine() {
        XCTAssertNil(ListCut.line(shown: 12, total: 12, side: .last, unit: "وجبة"))
        XCTAssertNil(ListCut.line(shown: 10, total: 3, side: .first, unit: "يوم"))
    }

    /// الشاشتين بيقروا نفس الرقم من مكان واحد.
    func test173BothScreensUseTheirOwnLimit() {
        XCTAssertEqual(ComplaintFormView.recentCount, 12)
        XCTAssertEqual(DailyCloseView.closedDaysShown, 10)
    }
}

// MARK: - ١٨٥ — «انسخ» بيكتب على الحافظة من غير أي رد فعل

extension P7TextTests {

    /// النسخ بيحصل فعلاً، والرد ليه نص ومدة.
    func test185CopyWritesTheClipboardAndHasAFeedbackLine() {
        UIPasteboard.general.string = ""
        XCTAssertTrue(Clipboard.copy("SUFRA-1234"))
        XCTAssertEqual(UIPasteboard.general.string, "SUFRA-1234")
        XCTAssertEqual(Clipboard.copied, "اتنسخ")
        XCTAssertGreaterThan(Clipboard.feedbackSeconds, 0)
        XCTAssertLessThanOrEqual(Clipboard.feedbackSeconds, 3)
    }

    /// مفيش حاجة تنسخ: مفيش كتابة على الحافظة ومفيش رد كداب.
    func test185CopyingNothingWritesNothing() {
        UIPasteboard.general.string = "قديم"
        XCTAssertFalse(Clipboard.copy(""))
        XCTAssertEqual(UIPasteboard.general.string, "قديم", "الحافظة ما اتلمستش")
    }
}

// MARK: - ١٥٤ — «املا الكل بالمتبقي» مابيقولش مين اتساب

extension P7TextTests {

    /// اللي اتساب بيتقال بالاسم والعدد.
    func test154TheFillAllNoteNamesWhoWasLeftOut() {
        XCTAssertEqual(CollectionView.fillAllNote(skipped: ["محمود"]),
                       "اتساب 1 مالهمش متبقي: محمود")
        XCTAssertEqual(CollectionView.fillAllNote(skipped: ["محمود", "علي"]),
                       "اتساب 2 مالهمش متبقي: محمود، علي")
    }

    /// الكل عليه متبقي: مفيش سطر.
    func test154NoOneSkippedMeansNoNote() {
        XCTAssertNil(CollectionView.fillAllNote(skipped: []))
    }
}

// MARK: - ٢٢٠ — armv7 في متطلبات الجهاز

extension P7TextTests {

    /// التطبيق بيتبني لـiphoneos بمعمارية arm64، و`armv7` في متطلبات الجهاز بتقول للجهاز
    /// العكس: جهاز ٣٢-بت قديم هو المطلوب. الـplist نفسه هو الدليل، والتست بيقراه من الباندل.
    func test220TheAppAsksForArm64() throws {
        let caps = Bundle.main.object(forInfoDictionaryKey: "UIRequiredDeviceCapabilities") as? [String]
        let all = try XCTUnwrap(caps, "التست لازم يشتغل جوه التطبيق عشان يقرا الـplist بتاعه")
        XCTAssertEqual(all, ["arm64"], "المطلوب arm64، مش armv7")
        XCTAssertFalse(all.contains("armv7"), "armv7 بتقول للجهاز إن المطلوب معمارية ٣٢-بت")
    }
}

// MARK: - ٢٢١ — شيتين على نفس الليستة

extension P7TextTests {

    private func line(_ name: String) -> StockLine {
        StockLine(name: name, unit: "كيلو", qty: 3, ratio: 1, unitCost: 10)
    }

    /// شيت واحد ومسار واحد: فورم الشراء وتفاصيل الصنف هويتهم مختلفة، فمستحيل يغطوا على بعض.
    func test221TheTwoSheetsHaveDifferentIdentities() {
        XCTAssertEqual(InventorySheet.buy.id, "buy")
        XCTAssertEqual(InventorySheet.line(line("أرز")).id, "line:أرز")
        XCTAssertNotEqual(InventorySheet.buy.id, InventorySheet.line(line("أرز")).id)
    }

    /// صنفين مختلفين = شيتين مختلفين، ونفس الصنف = نفس الهوية.
    func test221EachItemKeepsItsOwnSheetIdentity() {
        XCTAssertNotEqual(InventorySheet.line(line("أرز")).id, InventorySheet.line(line("سكر")).id)
        XCTAssertEqual(InventorySheet.line(line("أرز")).id, InventorySheet.line(line("أرز")).id)
    }
}

// MARK: - ١٩١ — منتقي التاريخ بيفضل مفتوح تحت الصف

extension P7TextTests {

    private func noon(_ y: Int, _ m: Int, _ d: Int) -> Date {
        var c = DateComponents()
        c.year = y; c.month = m; c.day = d; c.hour = 12
        return Calendar.current.date(from: c) ?? Date()
    }

    /// الاختيار بيكتب اليوم بالشكل اللي المستند بيحتفظ بيه، والمنتقي بيتقفل.
    func test191ChoosingADateWritesItAndClosesThePicker() {
        var day = "2026-12-18"
        var open = true
        DayPick.apply(noon(2026, 12, 20), day: &day, open: &open)
        XCTAssertEqual(day, "2026-12-20")
        XCTAssertFalse(open, "المنتقي بيتقفل أول ما التاريخ يتغيّر")
    }

    /// حتى لو اختار نفس اليوم اللي مكتوب: التقويم بيتقفل برضه، ومابيفضلش مفتوح تحت الصف.
    func test191PickingTheSameDayStillCloses() {
        var day = "2026-12-18"
        var open = true
        DayPick.apply(noon(2026, 12, 18), day: &day, open: &open)
        XCTAssertEqual(day, "2026-12-18")
        XCTAssertFalse(open)
    }
}

// MARK: - ١٨٣ — كل مداخل الدليل نص بس، والبحث مش بيتطبع

extension P7TextTests {

    /// كل مدخل بيوصل لحاجة: يا شاشة في المزيد بيفتحها، يا مكانه مكتوب بكلام المستخدم.
    /// مفيش مدخل بيسيب اللي بيقرا يدوّر على الشاشة لوحده.
    func test183EveryGuideEntryLeadsSomewhere() {
        for entry in GuideView.entries {
            XCTAssertFalse(entry.title.isEmpty, "مدخل بلا عنوان: \(entry.id)")
            XCTAssertFalse(entry.body.isEmpty, "مدخل بلا نص: \(entry.id)")
            XCTAssertTrue(entry.route != nil || entry.place != nil,
                          "المدخل «\(entry.title)» مالوش شاشة ولا مكان")
        }
    }

    /// الشاشات اللي ليها مدخل في المزيد مفتوحة من الدليل نفسه.
    func test183TheGuideOpensTheScreensItTalksAbout() {
        let routes = Set(GuideView.entries.compactMap { $0.route })
        for expected in [MoreRoute.monthClose, .audit, .suppliers, .settings, .misc, .custody] {
            XCTAssertTrue(routes.contains(expected), "الدليل لازم يفتح \(expected)")
        }
    }

    /// البحث بيرجّع اللي فيه الكلمة، والفاضي بيرجّع الكل، واللي مفيش له نتيجة بيرجّع ولا حاجة.
    func test183SearchFindsAndCounts() {
        XCTAssertEqual(GuideView.matches("").count, GuideView.entries.count)
        XCTAssertTrue(GuideView.matches("عهدة").contains { $0.id == "custody" })
        XCTAssertTrue(GuideView.matches("قفل الشهر").contains { $0.id == "month" })
        XCTAssertTrue(GuideView.matches("ززززز").isEmpty)
        XCTAssertEqual(GuideView.matches("  ").count, GuideView.entries.count, "مسافات وبس = مفيش بحث")
    }
}

// MARK: - ١٧٦ — خطأ بلون محايد زي المعلومة

extension P7TextTests {

    /// الخطأ أحمر دايمًا، والمعلومة بلون الشاشة اللي بتقولها. الحالة التالتة هي اللي
    /// كانت ناقصة: قبلها كان فيه «مرفوض/مش مرفوض» بس، فأخطاء المزامنة والدعوات كانت بتتطبع
    /// زي أي معلومة.
    func test176AnErrorIsRedAndInfoKeepsTheScreensColour() {
        XCTAssertEqual(NoteTone.error.color(info: Theme.terra), Theme.red)
        XCTAssertEqual(NoteTone.error.color(info: Theme.muted), Theme.red)
        XCTAssertEqual(NoteTone.info.color(info: Theme.terra), Theme.terra)
        XCTAssertEqual(NoteTone.info.color(info: Theme.muted), Theme.muted)
    }

    /// المعلومة ما بتبقاش حمرا بأي لون بيتطلب منها.
    func test176InfoIsNeverRed() {
        for info in [Theme.terra, Theme.muted, Theme.gold] {
            XCTAssertNotEqual(NoteTone.info.color(info: info), Theme.red)
        }
    }
}

// MARK: - ٢٢٧ — `latin:` معامل ميت، وحقول الأرقام ما بتفلترش

extension P7TextTests {

    /// الخانة ما بتشيلش حروف: «12 جنيه» و«abc» بيفضلوا زي ما هم عشان القارئ يرفضهم بالاسم.
    func test227NumberFieldsKeepWhatWasPasted() {
        XCTAssertEqual(NumberInput.trimmed("123"), "123")
        XCTAssertEqual(NumberInput.trimmed("١٢٣"), "١٢٣", "الأرقام العربية أرقام")
        XCTAssertEqual(NumberInput.trimmed("123 جنيه"), "123 جنيه", "اللصق ما بيتنضّفش بسكوت")
        XCTAssertEqual(NumberInput.trimmed("abc"), "abc", "«abc» بتوصل للقارئ وتترفض بالاسم")
        XCTAssertEqual(NumberInput.trimmed("12a3"), "12a3")
        XCTAssertEqual(NumberInput.trimmed("  12  "), "12", "المسافات على الطرفين تتقص")
        XCTAssertEqual(NumberInput.trimmed(""), "")
    }

    /// الشاشة بتعيد الكتابة لما المسافات على الطرفين بس تكون محتاجة قص.
    func test227TheScreenOnlyRewritesForEdgeSpaces() {
        XCTAssertTrue(NumberInput.needsTrim(" 12"))
        XCTAssertFalse(NumberInput.needsTrim("12 جنيه"), "النص اللي في النص ما بيتغيّرش")
        XCTAssertFalse(NumberInput.needsTrim("١٢٫٥"))
    }
}

// MARK: - ١٩٦ج — بحث الدليل مطابقة حرفية

extension P7TextTests {

    /// الأشكال المختلفة للحرف الواحد بتتوحّد، والتشكيل والتطويل بيتشالوا.
    func test196cArabicIsNormalisedForSearch() {
        XCTAssertEqual(ArabicText.normalised("آجل"), "اجل")
        XCTAssertEqual(ArabicText.normalised("أساسي"), "اساسي")
        XCTAssertEqual(ArabicText.normalised("إجازة"), "اجازه")
        XCTAssertEqual(ArabicText.normalised("قفلى"), "قفلي")
        XCTAssertEqual(ArabicText.normalised("مُحَمَّد"), "محمد")
        XCTAssertEqual(ArabicText.normalised("سُفــرة"), "سفره")
    }

    /// «اجل» بتلاقي «آجل»، و«قفله» بتلاقي «قفلة».
    func test196cSearchIgnoresTheShapeOfTheLetter() {
        XCTAssertTrue(ArabicText.contains("آجل", "اجل"))
        XCTAssertTrue(ArabicText.contains("قفلة", "قفله"))
        XCTAssertTrue(ArabicText.contains("إجازة", "اجازه"))
        XCTAssertFalse(ArabicText.contains("عهدة", "اجل"))
        XCTAssertTrue(ArabicText.contains("أي حاجة", ""), "بحث فاضي بيطابق الكل")
    }

    /// البحث في الدليل نفسه بقى بيستخدم التطبيع: أشكال الحرف ما بتفرقش.
    func test196cTheGuideSearchFindsAcrossShapes() {
        XCTAssertTrue(GuideView.matches("اجل").contains { $0.id == "debt" }, "«اجل» لازم تلاقي مدخل «آجل»")
        XCTAssertTrue(GuideView.matches("عهده").contains { $0.id == "custody" }, "«عهده» لازم تلاقي «عهدة»")
        XCTAssertTrue(GuideView.matches("السله").contains { $0.id == "trash" }, "«السله» لازم تلاقي «السلة»")
        XCTAssertTrue(GuideView.matches("زززز").isEmpty)
    }
}

// MARK: - ١٩٦ب — المنسّق الثابت بيجمّد المنطقة الزمنية

extension P7TextTests {

    /// نفس اللحظة بتتكتب بتاريخين حسب المنطقة: «النهاردة» بتتقرا بالمنطقة اللي في إيد الجهاز
    /// دلوقتي، مش بالمنطقة اللي كانت أول مرة اتقرا فيها.
    func test196bTheSameInstantIsTwoDaysInTwoZones() throws {
        let utc = try XCTUnwrap(TimeZone(identifier: "UTC"))
        let tokyo = try XCTUnwrap(TimeZone(identifier: "Asia/Tokyo"))
        var parts = DateComponents()
        parts.year = 2026; parts.month = 12; parts.day = 18; parts.hour = 23; parts.minute = 30
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = utc
        let instant = try XCTUnwrap(cal.date(from: parts))

        XCTAssertEqual(DayText.day(instant, zone: utc), "2026-12-18")
        XCTAssertEqual(DayText.day(instant, zone: tokyo), "2026-12-19")
    }

    /// اليوم اللي بيتكتب بيتقرا تاني في نفس المنطقة.
    func test196bAStoredDayReadsBackInTheSameZone() throws {
        let cairo = try XCTUnwrap(TimeZone(identifier: "Africa/Cairo"))
        let text = DayText.day(Date(), zone: cairo)
        let back = try XCTUnwrap(DayText.date(text, zone: cairo))
        XCTAssertEqual(DayText.day(back, zone: cairo), text)
    }
}

// MARK: - ١٩٦د — هوية خلية الشبكة بتتعمل كل رسمة

extension P7TextTests {

    /// نفس المحتوى = نفس الهوية، فالشبكة ما بتعيدش بناء الخلية كل رسمة.
    func test196dACellKeepsItsIdentityWhileItsContentStays() {
        let a = HeroGrid.Cell(caption: "الأكل", value: "1,200")
        let b = HeroGrid.Cell(caption: "الأكل", value: "1,200")
        XCTAssertEqual(a.id, b.id)
    }

    /// محتوى مختلف = هوية مختلفة، والعناوين المتشابهة ما بتلخبطش بعض.
    func test196dDifferentContentIsADifferentCell() {
        let food = HeroGrid.Cell(caption: "الأكل", value: "1,200")
        let gas = HeroGrid.Cell(caption: "غاز", value: "300")
        let foodOther = HeroGrid.Cell(caption: "الأكل", value: "1,300")
        XCTAssertNotEqual(food.id, gas.id)
        XCTAssertNotEqual(food.id, foodOther.id)
        XCTAssertEqual(Set([food.id, gas.id, foodOther.id]).count, 3)
    }
}

// MARK: - ١٩٦أ — زرار الدخول شغال أثناء الشغل

extension P7TextTests {

    /// الضغطة الأولى بتاخد البوّابة، والتانية بترجع من غير شغل، وبعد الخلاص بترجع تفتح.
    func test196aASecondPressWhileWorkingDoesNothing() {
        var gate = TapGate()
        XCTAssertFalse(gate.busy)
        XCTAssertTrue(gate.take(), "أول ضغطة بتشتغل")
        XCTAssertTrue(gate.busy)
        XCTAssertFalse(gate.take(), "التانية أثناء الشغل مابتعملش حاجة")
        XCTAssertFalse(gate.take())
        gate.release()
        XCTAssertFalse(gate.busy)
        XCTAssertTrue(gate.take(), "بعد ما خلص، الضغطة بترجع تشتغل")
    }

    /// الإفراج مرتين ما بيكسرش حاجة.
    func test196aReleasingTwiceIsHarmless() {
        var gate = TapGate()
        _ = gate.take()
        gate.release()
        gate.release()
        XCTAssertFalse(gate.busy)
        XCTAssertTrue(gate.take())
    }
}
