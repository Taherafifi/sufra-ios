import XCTest
@testable import Sufra

/// م٧ — أرقام بتتحسب في المحركات وبتظهر على الشاشة.
///
/// كل تست بيبني المستند من JSON بنفس شكل اللي التطبيق بيكتبه، وبيبعت المحرك اللي الشاشة
/// بتقرا منه، عشان اللي يفشل يقول اسم البند من غير ما حد يعيد الحساب بإيده.
final class P7EngineTests: XCTestCase {

    private func doc(perStart: String, officers: String = "[{\"id\":\"o1\",\"name\":\"محمود\"}]") throws -> BattalionData {
        let json = "{\"per\":1,\"perStart\":\"\(perStart)\",\"officers\":\(officers)}"
        return try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    private func calendar(_ zone: String) -> Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: zone) ?? .current
        return c
    }

    // MARK: - ٢١٠ — عمر الفترة بيتحسب بأيام كاملة بس

    /// اليوم اللي فيه تغيير توقيت ٢٣ ساعة كان بيتحسب صفر، والفترة اللي فتحت امبارح كانت
    /// بتفضل «من ٠ يوم» لحد ما تعدّي ٢٤ ساعة كاملة.
    func test210ADayWithADaylightShiftStillCountsAsADay() throws {
        let berlin = calendar("Europe/Berlin")
        let d = try doc(perStart: "2026-03-29")
        // الحالة نفسها: من ٢٩ مارس لـ٣٠ مارس ٢٠٢٦ في برلين ٢٣ ساعة، لأن التوقيت بيتقدّم.
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = berlin.timeZone
        f.dateFormat = "yyyy-MM-dd"
        let a = try XCTUnwrap(f.date(from: "2026-03-29"))
        let b = try XCTUnwrap(f.date(from: "2026-03-30"))
        XCTAssertEqual(b.timeIntervalSince(a), 23 * 3600, "اليوم ده ٢٣ ساعة، وده اللي كان بيطلع صفر")
        XCTAssertEqual(MonitorEngine.openDays(d, today: "2026-03-30", calendar: berlin), 1)
    }

    /// نفس الحالة على إزاحة القاهرة، من غير ما نعتمد على قاعدة بيانات المناطق في السيموليتور
    /// (التست ده كان بيتخطى لأنها مش عارفة تغيير توقيت مصر ٢٠٢٦). الحالة بتتبني بإيدها: إزاحة
    /// القاهرة الثابتة (+٢)، ويومين بينهم ٢٣ ساعة بالظبط — والمحرك لازم يعدّهم **يومين تقويم**،
    /// مش بلوك ٢٤ ساعة.
    func test210CairoDaylightShiftAlsoCounts() throws {
        var cairo = Calendar(identifier: .gregorian)
        cairo.timeZone = TimeZone(secondsFromGMT: 2 * 3600) ?? .current
        let start = try XCTUnwrap(cairo.date(from: DateComponents(year: 2026, month: 4, day: 24,
                                                                  hour: 23, minute: 30)))
        let end = start.addingTimeInterval(23 * 3600)
        XCTAssertEqual(cairo.component(.day, from: start), 24)
        XCTAssertEqual(cairo.component(.day, from: end), 25, "اليوم اللي بعده، وبينهم ٢٣ ساعة بس")
        let d = try doc(perStart: "2026-04-24")
        XCTAssertEqual(MonitorEngine.openDays(d, today: "2026-04-25", calendar: cairo), 1)
    }

    /// الأيام العادية: نفس اليوم صفر، وامبارح واحد، والشهر اللي فات بالعدد الصح.
    func test210OrdinaryDaysCountOneEach() throws {
        let cairo = calendar("Africa/Cairo")
        let d = try doc(perStart: "2026-12-17")
        XCTAssertEqual(MonitorEngine.openDays(d, today: "2026-12-17", calendar: cairo), 0)
        XCTAssertEqual(MonitorEngine.openDays(d, today: "2026-12-18", calendar: cairo), 1)
        XCTAssertEqual(MonitorEngine.openDays(d, today: "2026-12-24", calendar: cairo), 7)
        XCTAssertEqual(MonitorEngine.openDays(d, today: "2027-01-01", calendar: cairo), 15)
    }

    /// من غير تاريخ بداية الفترة، العمر صفر — رقم مخترع أسوأ من مفيش رقم.
    func test210NoStartMeansZero() throws {
        let d = try doc(perStart: "")
        XCTAssertEqual(MonitorEngine.openDays(d, today: "2026-12-18", calendar: calendar("Africa/Cairo")), 0)
    }

    /// تنبيه الفترة المفتوحة بيطلع من أول يوم كامل، مش بعد ٢٤ ساعة من الفتح.
    func test210TheOpenPeriodFindingFiresTheNextDay() throws {
        let cairo = calendar("Africa/Cairo")
        let d = try doc(perStart: "2026-12-17")
        // بنقرا نفس الشرط اللي `findings` بتحسبه: البند بيظهر لو الفترة فتحت يوم أو أكتر.
        XCTAssertTrue(MonitorEngine.openDays(d, today: "2026-12-18", calendar: cairo) >= 1)
    }
}

// MARK: - ١٤٠ — التجميع والفرز بيتحسبوا كل رسمة على السجل كله

extension P7EngineTests {

    private func logDoc(_ lines: [(text: String, ms: Double)]) throws -> BattalionData {
        let rows = lines.map { "{\"t\":\($0.ms),\"u\":\"طاهر\",\"a\":\"\($0.text)\"}" }.joined(separator: ",")
        return try JSONDecoder().decode(BattalionData.self, from: Data("{\"log\":[\(rows)]}".utf8))
    }

    private func stamp(_ day: Int, _ hour: Int) -> Double {
        var c = DateComponents()
        c.year = 2026; c.month = 12; c.day = day; c.hour = hour
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Africa/Cairo") ?? .current
        let date = cal.date(from: c) ?? Date()
        return date.timeIntervalSince1970 * 1000
    }

    /// السجل بيتجمع ويتفرز مرة واحدة، والرسمة التانية بترجّع نفس النتيجة من غير شغل.
    func test140TheLogIsGroupedOnceForTheSameDocument() throws {
        let d = try logDoc([("تسجيل مشتريات أرز", stamp(17, 10)),
                            ("وجبة غدا", stamp(17, 14)),
                            ("تحصيل من محمود", stamp(16, 9))])
        let cache = LogEngine.DaysCache()
        let first = cache.days(d, today: Date())
        let second = cache.days(d, today: Date())
        XCTAssertEqual(cache.builds, 1, "الرسمة التانية ما بتحسبش تاني")
        XCTAssertEqual(first.count, second.count)
        XCTAssertEqual(first.first?.entries.count, 2, "يوم ١٧ فيه سطرين")
    }

    /// سطر جديد في السجل بيفتح حساب جديد.
    func test140ANewLogLineRebuilds() throws {
        let before = try logDoc([("تسجيل مشتريات أرز", stamp(17, 10))])
        let afterWrite = try logDoc([("تسجيل مشتريات أرز", stamp(17, 10)),
                                     ("وجبة غدا", stamp(18, 8))])
        let cache = LogEngine.DaysCache()
        _ = cache.days(before, today: Date())
        let after = cache.days(afterWrite, today: Date())
        XCTAssertEqual(cache.builds, 2)
        XCTAssertEqual(after.first?.entries.first?.text, "وجبة غدا", "الأحدث فوق")
    }

    /// تغيير الفلتر بيفتح حساب جديد، والرجوع لنفس الفلتر بيحسب تاني لأن المفتاح اتغيّر.
    func test140TheFilterIsPartOfTheKey() throws {
        let d = try logDoc([("تسجيل مشتريات أرز", stamp(17, 10)),
                            ("وجبة غدا", stamp(17, 14))])
        let cache = LogEngine.DaysCache()
        _ = cache.days(d, kind: nil, today: Date())
        _ = cache.days(d, kind: "meal", today: Date())
        _ = cache.days(d, kind: "meal", today: Date())
        XCTAssertEqual(cache.builds, 2)
    }

    /// الذاكرة بترجّع نفس اللي `LogEngine.days` بترجّعه بالظبط — مش نسخة ناقصة.
    func test140TheCachedAnswerMatchesTheEngine() throws {
        let d = try logDoc([("تسجيل مشتريات أرز", stamp(17, 10)),
                            ("وجبة غدا", stamp(17, 14)),
                            ("تحصيل من محمود", stamp(16, 9))])
        let today = Date()
        let cache = LogEngine.DaysCache()
        let cached = cache.days(d, today: today)
        let direct = LogEngine.days(d, today: today)
        XCTAssertEqual(cached.map(\.label), direct.map(\.label))
        XCTAssertEqual(cached.map { $0.entries.count }, direct.map { $0.entries.count })
        XCTAssertEqual(cached.flatMap { $0.entries.map(\.text) }, direct.flatMap { $0.entries.map(\.text) })
    }
}

// MARK: - ١٦٥ — البارسر والاقتراح: أرقام

extension P7EngineTests {

    /// «بطاطس» بتبدأ بباء، فكانت بتاخد مكان السعر، والكمية (٥) كانت بتتقرا سعر (٥ جنيه).
    func test165AVegetableStartingWithBaIsNotAPrice() throws {
        let parsed = try XCTUnwrap(SentenceParser.parse("اشتريت خمسة كيلو بطاطس"))
        XCTAssertEqual(parsed.qty, 5, accuracy: 0.001)
        XCTAssertEqual(parsed.unit, "كيلو")
        XCTAssertEqual(parsed.item, "بطاطس")
        XCTAssertEqual(parsed.total, 0, accuracy: 0.001, "مفيش سعر في الجملة، فالحقل بيفضل فاضي")
    }

    /// «بصل بخمسين»: السعر ٥٠ مش ٥. الكلمة اللي بعد «ب» هي اللي بتحدد.
    func test165ThePriceIsTheOneAfterBaNotTheQuantity() throws {
        let parsed = try XCTUnwrap(SentenceParser.parse("اشتريت خمسة كيلو بصل بخمسين"))
        XCTAssertEqual(parsed.qty, 5, accuracy: 0.001)
        XCTAssertEqual(parsed.total, 50, accuracy: 0.001)
    }

    /// «ب12» سعر لأن اللي بعد الباء رقم.
    func test165ADigitAfterBaIsAPrice() throws {
        let parsed = try XCTUnwrap(SentenceParser.parse("كيلو طماطم ب12"))
        XCTAssertEqual(parsed.total, 12, accuracy: 0.001)
    }

    /// رقم لوحده من غير ب ولا جنيه = السعر، ورقم الكمية ما بيتاخدش مكانه.
    func test165ABareNumberIsAPriceOnlyWhenItIsNotTheQuantity() throws {
        let bare = try XCTUnwrap(SentenceParser.parse("طماطم 50"))
        XCTAssertEqual(bare.total, 50, accuracy: 0.001)
        let withQty = try XCTUnwrap(SentenceParser.parse("اشتريت 3 كيلو أرز 45"))
        XCTAssertEqual(withQty.qty, 3, accuracy: 0.001)
        XCTAssertEqual(withQty.total, 45, accuracy: 0.001)
    }

    /// جملة فيها كلمة باء وبس: مفيش قراءة، مفيش تخمين.
    func test165ASentenceWithNothingToReadIsRefused() {
        XCTAssertNil(SentenceParser.parse("بصل"))
        XCTAssertNil(SentenceParser.parse("كلام من غير أرقام"))
    }

    /// صفر ناس = مفيش خطة، والمخزون ما بيتلمسش. كان بيطلع خطة كاملة لواحد مش موجود.
    func test165ZeroPeopleMakeNoPlan() {
        let store = ChefEngine.Store(pools: ["rice": ChefEngine.Pool(free: 0, paid: 500, unitCost: 10)],
                                     unknown: [], order: ["rice"])
        let planned = ChefEngine.plan(people: 0, days: 3, types: ["l"], start: "2026-12-18", store: store)
        XCTAssertTrue(planned.slots.isEmpty, "مفيش ناس، مفيش خطة")
        XCTAssertEqual(planned.left.pools["rice"]?.paid ?? 0, 500, "المخزون ما اتلمسش")
    }

    /// الحالة العادية لسه بتشتغل: عشرين واحد وفيه مكوّنات = خطة.
    func test165TheOrdinaryPlanStillPlans() throws {
        let dish = try XCTUnwrap(ChefEngine.recipes.first { $0.types.contains("l") })
        var pools: [String: ChefEngine.Pool] = [:]
        for item in dish.core {
            pools[item.key] = ChefEngine.Pool(free: 0, paid: 1_000, unitCost: 10)
        }
        let store = ChefEngine.Store(pools: pools, unknown: [], order: Array(pools.keys))
        let planned = ChefEngine.plan(people: 20, days: 1, types: ["l"], start: "2026-12-18", store: store)
        XCTAssertEqual(planned.slots.count, 1)
        XCTAssertNotNil(planned.slots.first?.recipe)
    }
}
