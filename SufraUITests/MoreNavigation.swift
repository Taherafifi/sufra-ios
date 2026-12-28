import XCTest

/// المزيد: فتح صف، والتأكد إن الشاشة اللي وراه فتحت فعلًا — **بهيلبر واحد** للكل.
///
/// الصفوف `NavigationLink`s، فـXCUITest بيشوف كل واحد زرار بيحمل الـidentifier اللي الصف بيحطه
/// (MoreView.swift:243-252). الطريق القديم كان بيسحب سحبات عميا وبعدين يدوس اللي
/// `descendants(matching: .any)` رجّعه للـidentifier ده — استعلام إطاره قديم بقدم السحب اللي
/// عمله. الدوسة كانت بتحصل، مفيش حاجة بتفتح، وكل تست بيعدي من هنا كان بيتخطى بـ«اتداس بس
/// الجذر مارضيش يرسم».
///
/// **القاعدة دلوقتي (بند ٢٦٢ + ران ٣٣٣، ٢١ ديسمبر):**
/// 1. الصف بيتمرر لحد **نص الشاشة** (± ٩٠pt من نصها) — مش لحد ما يبان في الشجرة.
/// 2. ولازم يبقى **برّه الشريطين** (٧٠ فوق، ١٤٠ تحت — نفس هامش `Layout.tabBarClearance`).
/// 3. ولازم النظام نفسه يقول `hittable == true`.
/// 4. والدوسة على **العنصر نفسه** `tap()`. مفيش نقطة محسوبة: ران ٣٣٣ داس على ٧٦٧ والشريط
///    العايم على ٧٥٢، فالدوسة راحت على الشريط والشاشة مافتحتش — والصف كان «مقبول» عند الكود.
/// 5. لو القايمة وقفت في الاتجاهين ومقدرش يوصل النص، بيُقبل «برّه الشريطين» بس — وبرضه
///    بشرط `hittable`. من غير التأكيد ده مفيش دوسة خالص.
///
/// **التوحيد (بند ٢٦٢، ٢١ ديسمبر):** الكود ده كان مكتوب مرتين — هنا وفي
/// `SufraShotsCoverageTests` — والقاعدتين اختلفوا. دلوقتي فيه نسخة واحدة بس، والاتنين بينادوا
/// عليها.
extension XCUIApplication {

    /// مساحة فوق الصف بتشيل شريط التنقل.
    static let moreRowTopMargin: CGFloat = 70
    /// مساحة تحت الصف بتشيل الشريط العايم — نفس هامش `Layout.tabBarClearance` في التطبيق.
    static let moreRowBottomMargin: CGFloat = 140
    /// قد إيه الصف مسموح يبعد عن نص الشاشة وهو لسه «في النص».
    static let moreRowMiddleSlack: CGFloat = 90

    // MARK: - نُقطة الدوس

    /// النُقطة اللي الدوسة بتروح عليها جوّه الصف — بتتطبع في اللوج بس، الدوسة نفسها على العنصر.
    enum MoreTapSpot: String {
        /// نص الصف — لما يكون بعيد عن الشريطين.
        case centre
        /// ناحية فوق الصف (٪٢٠ من ارتفاعه) — لما الصف قاعد تحت الشريط العايم.
        case top
        /// ناحية تحت الصف (٪٨٠ من ارتفاعه) — لما الصف قاعد تحت شريط التنقل.
        case bottom

        var dy: CGFloat {
            switch self {
            case .centre: return 0.5
            case .top: return 0.2
            case .bottom: return 0.8
            }
        }

        var label: String {
            switch self {
            case .centre: return "centre(0.5)"
            case .top: return "top(0.2)"
            case .bottom: return "bottom(0.8)"
            }
        }
    }

    /// فين الصف وقت ما اتقبل للدوس.
    enum MoreRowZone: String {
        /// نص الشاشة — القاعدة.
        case middle
        /// برّه الشريطين بس مش في النص — بتتقبل بس لو القايمة وقفت في الاتجاهين.
        case clear
    }

    /// صف جاهز للدوس: إطاره، إطار الشاشة، إطار الشريط، النُقطة، ومنطقة القبول.
    struct MoreRowTarget {
        let row: XCUIElement
        let id: String
        let frame: CGRect
        let window: CGRect
        let tabBar: CGRect
        let spot: MoreTapSpot
        let zone: MoreRowZone
        /// كم سحبة اتصرفت لحد ما الصف اتقرر.
        let swipes: Int
    }

    /// إطار الشريط العايم: اتحاد أزرار التابات (التطبيق بيرسم الشريط بنفسه، `DesignedTabBar`،
    /// فـ`tabBars` مابيلاقيش حاجة). لو مفيش ولا تاب ظاهر، بيرجع `CGRect.null`.
    var moreTabBarFrame: CGRect {
        var frame = CGRect.null
        for id in ["tab.الرئيسية", "tab.المخزون", "tab.المشتريات", "tab.المزيد"] {
            let tab = buttons[id]
            guard tab.exists else { continue }
            let f = tab.frame
            frame = frame.isNull ? f : frame.union(f)
        }
        if !frame.isNull { return frame }
        let system = tabBars.firstMatch
        return system.exists ? system.frame : CGRect.null
    }

    /// النُقطة اللي بتخلي الدوسة تعدّي الشريطين: الصف اللي تحت شريط التنقل بيتداس من تحت (٪٨٠)،
    /// واللي قاعد تحت الشريط العايم بيتداس من فوق (٪٢٠)، وغير كده من المركز (٪٥٠).
    func moreSpot(frame: CGRect, window: CGRect) -> MoreTapSpot {
        if frame.minY < window.minY + XCUIApplication.moreRowTopMargin { return .bottom }
        if frame.maxY > window.maxY - XCUIApplication.moreRowBottomMargin { return .top }
        return .centre
    }

    /// الـdy النهائي لو احتجناه في اللوج: نُقطة القاعدة، بعد ما نزحلقها جوّه الجزء الظاهر.
    func moreDy(frame: CGRect, window: CGRect, tabBar: CGRect, spot: MoreTapSpot) -> CGFloat {
        guard frame.height > 1 else { return spot.dy }
        let lowestVisible = window.maxY - 2
        var y = frame.minY + spot.dy * frame.height
        if !tabBar.isNull, frame.maxY > tabBar.minY {
            let underBar = tabBar.maxY + 4
            if underBar > y, underBar <= min(frame.maxY - 2, lowestVisible) { y = underBar }
        }
        y = min(y, min(frame.maxY - 2, lowestVisible))
        y = max(y, frame.minY + 2)
        return (y - frame.minY) / frame.height
    }

    /// سحبة **بمسافة محسوبة**: `dy` بالبوينت، موجب = القايمة تطلع (نشوف اللي تحت).
    ///
    /// ران ٣٣٦: السحبة الثابتة (٪٧٢ ↔ ٪٣٠ = ٣٥٨pt) أوسع من نافذة النص (±٩٠pt)، فكل سحبة
    /// بتعدّي النص وتطلع فوقه، والكود يقلب الاتجاه ويرجع — ست سحبات بالتبادل والصف واقف على
    /// ٧٥٧. دلوقتي بنسحب قد المسافة الناقصة بالظبط، فالاقتراب بيقرب كل لفة.
    func dragList(by dy: CGFloat) {
        let h = frame.height
        guard h > 200 else { return }
        let clamped = max(-h * 0.45, min(h * 0.45, dy))
        let startY = h * 0.5
        let endY = startY - clamped
        let from = coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: startY / h))
        let to = coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: endY / h))
        from.press(forDuration: 0.05, thenDragTo: to)
    }

    // MARK: - إيجاد الصف

    /// الصف `id` على شاشة المزيد، جاهز للدوس — أو `nil` لو المزيد مش عارضه أصلًا.
    func moreRowTarget(id: String, tries: Int = 20, deadline: Date? = nil) -> MoreRowTarget? {
        let budget = deadline ?? Date().addingTimeInterval(30)
        // **الميزانية بتتقسم**: الاستعلام الأول كان بياخد ال٣٠ ثانية كلها لو الصف مش زرار،
        // فالاستعلام التاني (اللي بيلاقيه) ماكانش بيشتغل أصلًا.
        let share = Date().addingTimeInterval(max(1, budget.timeIntervalSinceNow * 0.6))
        if let target = moreRowTarget(buttons[id].firstMatch, id: id, tries: tries,
                                      deadline: min(share, budget)) {
            return target
        }
        return moreRowTarget(descendants(matching: .any).matching(identifier: id).firstMatch,
                             id: id, tries: tries, deadline: budget)
    }

    /// نفس المشي، لصف إحنا ماسكينه أصلًا.
    ///
    /// بيسحب لحد ما إطار الصف يبقى **في نص الشاشة**. مفيش نوم أعمى: بعد كل سحبة بنقرا الإطار كل
    /// ٠.٢ ثانية لحد ما يهدى، وبعدها بنشيك. ولو الصف مادخلش النص بعد ما القايمة وقفت في
    /// الاتجاهين — بنقبل «برّه الشريطين» بس، وبرضه بشرط `hittable`.
    func moreRowTarget(_ row: XCUIElement, id: String, tries: Int = 20,
                       deadline: Date? = nil) -> MoreRowTarget? {
        let budget = deadline ?? Date().addingTimeInterval(30)
        // **مفيش خروج بدري لو الصف مش في الشجرة**: صف تحت آخر الشاشة في `List` كسول مش موجود
        // أصلًا، والكود اللي كان بيقف هنا كان بيمنع السحب كله — وده اللي خلّى ٥ تستات تقول
        // «المزيد has no X row» في #263 والصف على القايمة.
        var swipes = 0
        _ = settledFrame(row, deadline: budget, cap: 0.8)
        if let made = makeTarget(row, id: id, swipes: swipes, zone: .middle) { return made }
        // **الاتجاه من مكان الصف، مش من رقم ثابت.** ران ٣٣٣: الصف كان تحت الشريط العايم وأول
        // سحبة سريعة عدّته لفوق، والكود فضل يسحب في نفس الاتجاه لحد ما الميزانية خلصت. كل سحبة
        // بنقرا إطار الصف من جديد ونسحب ناحية نص الشاشة: تحت؟ لفوق. فوق؟ لتحت.
        let window = windows.firstMatch.frame
        var direction: CGFloat = 1
        var lastFrame = CGRect.null
        var sameWay = 0
        for _ in 0..<(tries * 2) {
            guard Date() < budget else { break }
            // قد إيه الصف بعيد عن نص الشاشة — بنسحب قد ده بالظبط
            var needed = window.height * 0.4
            if row.exists {
                let f = row.frame
                needed = f.midY - window.midY
                direction = needed > 0 ? 1 : -1
            }
            dragList(by: needed)
            swipes += 1
            // **السحب محتاج يبدأ يتحرك قبل ما نقرا الإطار.** من غير النومة دي `settledFrame`
            // بيرجع إطار ما قبل الحركة، فالكود يقراها «القايمة مابتحركتش» ويقلب الاتجاه — وده
            // اللي خلّى ران ٣٣٣ يسحب لفوق وورا بالتبادل ويسيب الصف على ٧٦٠.
            Thread.sleep(forTimeInterval: 0.35)
            let settled = settledFrame(row, deadline: budget, cap: 0.6)
            if let made = makeTarget(row, id: id, swipes: swipes, zone: .middle) { return made }
            // سحبتين في نفس الاتجاه ماعملوش حاجة: القايمة وصلت لآخرها ناحية كده — نجرّب التاني
            if !settled.isNull && settled == lastFrame {
                sameWay += 1
                if sameWay >= 2 {
                    direction = -direction
                    sameWay = 0
                }
            } else {
                sameWay = 0
            }
            lastFrame = settled
        }
        // القايمة وقفت أو الميزانية خلصت قبل النص: «برّه الشريطين» بتقبل، والتأكيد على
        // `hittable` زي ما هو — من غيره مفيش دوسة أصلًا.
        return makeTarget(row, id: id, swipes: swipes, zone: .clear)
    }

    /// بيبني الهدف لو الصف مقبول في المنطقة المطلوبة، وبينيلو سطر في اللوج.
    ///
    /// **جوّه الشاشة مش كفاية**: ران ٣٣٣ الصف كان على ٧٦٠ والشريط على ٧٥٢ و`hittable=false`،
    /// والكود قبله قبل الإطار ده وداس عليه فالدوسة راحت على الشريط. دلوقتي الشرط إطار برّه
    /// الشريطين + `hittable` + (نص الشاشة أو القايمة وقفت).
    private func makeTarget(_ row: XCUIElement, id: String, swipes: Int,
                            zone: MoreRowZone) -> MoreRowTarget? {
        let window = windows.firstMatch.frame
        guard row.exists else { return nil }
        let frame = row.frame
        guard !frame.isNull, frame.width > 1, frame.height > 1 else { return nil }
        let clear = frame.minY > window.minY + XCUIApplication.moreRowTopMargin
            && frame.maxY < window.maxY - XCUIApplication.moreRowBottomMargin
        guard clear else { return nil }
        if zone == .middle {
            guard abs(frame.midY - window.midY) <= XCUIApplication.moreRowMiddleSlack else { return nil }
        }
        // التأكيد الأخير قبل أي دوسة: النظام نفسه بيقول إن الصف ده بيتلمس
        guard row.isHittable else { return nil }
        let bar = moreTabBarFrame
        let spot = moreSpot(frame: frame, window: window)
        print("UITEST-ROW-ZONE id=\(id) zone=\(zone.rawValue) frame=\(frame) window=\(window) "
              + "tabbar=\(bar) spot=\(spot.label) swipes=\(swipes) hittable=\(row.isHittable)")
        return MoreRowTarget(row: row, id: id, frame: frame, window: window, tabBar: bar,
                             spot: spot, zone: zone, swipes: swipes)
    }

    // MARK: - الدوس

    /// بيدوس **الصف نفسه**. مفيش نُقطة محسوبة: الهدف مااتقبلش غير لما إطاره يبقى برّه الشريطين
    /// والنظام يقول `hittable`، فمفيش سبب يستاهل نُقطة بديلة.
    @discardableResult
    func tapMoreRow(_ target: MoreRowTarget) -> MoreTapSpot {
        let frame = target.row.exists ? target.row.frame : target.frame
        print("UITEST-ROW-TAP id=\(target.id) zone=\(target.zone.rawValue) "
              + "spot=\(target.spot.label) frame=\(frame) window=\(target.window) "
              + "tabbar=\(target.tabBar) hittable=\(target.row.isHittable)")
        if target.row.isHittable {
            target.row.tap()
        } else {
            // مفيش دوسة على نقطة محسوبة بدالها: دوسة على صف مش بيتلمس هي دوسة على اللي فوقه
            print("UITEST-ROW-NOTAP id=\(target.id) hittable=false frame=\(frame) "
                  + "tabbar=\(target.tabBar)")
        }
        return target.spot
    }

    // MARK: - فتح الصف

    /// بيدوس الصف وبيستنى شريط التنقل بتاع الشاشة.
    ///
    /// محاولة تانية **مرة واحدة بس**: لو الدوسة الأولى مافتحتش، بنرجع نسحب وبنفحص الإطار من
    /// جديد وبنحاول تاني مرة واحدة. مفيش محاولة تالتة. وإطارات المحاولة الأولى بتتطبع في اللوج
    /// حتى لو التانية نجحت — الفشل ما يتخباش.
    /// **بند مفتوح، مش عيب مؤكَّد — متصلحش على التخمين.** على Codemagic build 2 (iPhone 17، عرض
    /// ٤٠٢، iOS 27.x — اللوج مابيقولش ٢٧٫٠ ولا ٢٧٫٢) تستين وقعوا على `more.openbooks`:
    /// `OpeningOneOpenNow` (الصف مش في شجرة الوصول، وبعدها عدّى بإعادة محاولة فورية) و
    /// `OpeningTheBooks` (٧٢٫٦٩٧ ثانية والصف مش قابل للدوس). سطر `UITEST-ROW` بتاعنا كان متفلتر
    /// من اللوج، فمش معروف: صف تحت الشاشة، ولا في الشجرة تحت الشريط العايم، ولا دوسة اتلغت بجستشر.
    /// على ٣٩٠/٢٦٫٢ نفس التستين بيعدّوا (ران #510: ٧٨ تست بفشلين مش فيهم)، وليست المزيد هي
    /// `ScreenList` اللي بتحجز ١٥٠ نقطة أسفل المحتوى أصلًا. التفاصيل في
    /// `notes/open-item-testItem16-402-ios27.md`. **ممنوع تغيير `MoreView` قبل إعادة إنتاج على ٤٠٢.**
    func openMoreRow(_ id: String, title: String, timeout: TimeInterval = 30,
                     file: StaticString = #filePath, line: UInt = #line) throws {
        // **ميزانية واحدة** للاتنين: الـ٣٠ ثانية هي مجموع المحاولتين، مش ٣٠ لكل واحدة.
        let deadline = Date().addingTimeInterval(timeout)
        for attempt in 1...2 {
            let left = deadline.timeIntervalSinceNow
            guard left > 0.05 else {
                XCTFail("the \(timeout)s budget for «\(title)» ran out in attempt \(attempt)",
                        file: file, line: line)
                throw MoreRowMiss.budgetSpent(id, title)
            }
            guard let target = moreRowTarget(id: id, deadline: deadline) else {
                // الرسالة بتقول آخر إطار وآخر مكان للشريط: «مالقاش الصف» لوحدها مش بتقول ليه
                let element = buttons[id].firstMatch.exists
                    ? buttons[id].firstMatch
                    : descendants(matching: .any).matching(identifier: id).firstMatch
                let last = element.exists
                    ? "frame=\(element.frame) hittable=\(element.isHittable)"
                    : "الصف مش في شجرة الوصول أصلًا"
                XCTFail("المزيد has no \(id) row that can be tapped, so «\(title)» cannot be opened — "
                        + "\(last) · tabbar=\(moreTabBarFrame) · window=\(windows.firstMatch.frame)",
                        file: file, line: line)
                throw MoreRowMiss.missingRow(id, title)
            }
            print("UITEST-ROW id=\(id) attempt=\(attempt) zone=\(target.zone.rawValue) "
                  + "spot=\(target.spot.label) swipes=\(target.swipes) "
                  + "left=\(Int(deadline.timeIntervalSinceNow))s "
                  + "frame=\(target.frame) window=\(target.window) tabbar=\(target.tabBar) "
                  + "hittable=\(target.row.isHittable)")
            // القايمة بتفضل تعمل coasting بعد السحب، ودوسة في النص بتتقرا «وقّف السحب»
            Thread.sleep(forTimeInterval: 0.5)
            tapMoreRow(target)
            let afterTap = max(0.1, deadline.timeIntervalSinceNow)
            if navigationBars[title].waitForExistence(timeout: afterTap) {
                print("UITEST-ROW-RESULT id=\(id) opened=attempt\(attempt) zone=\(target.zone.rawValue) "
                      + "frame=\(target.frame) tabbar=\(target.tabBar)")
                return
            }
            print("UITEST-ROW-RESULT id=\(id) opened=none attempt=\(attempt) "
                  + "left=\(Int(deadline.timeIntervalSinceNow))s zone=\(target.zone.rawValue) "
                  + "frame=\(target.frame) window=\(target.window) tabbar=\(target.tabBar) "
                  + "hittable=\(target.row.isHittable)")
        }
        guard deadline.timeIntervalSinceNow > 0.05 else {
            XCTFail("the \(timeout)s budget for «\(title)» ran out before a second tap", file: file, line: line)
            throw MoreRowMiss.budgetSpent(id, title)
        }
        XCTFail("\(id) was tapped but «\(title)» did not open", file: file, line: line)
        throw MoreRowMiss.didNotOpen(id, title)
    }

    // MARK: - القراءة

    /// إطار الصف بعد ما القايمة تهدى: بنقراه كل ٠.٢ ثانية لحد ما يتكرر مرتين ورا بعض.
    @discardableResult
    func settledFrame(_ row: XCUIElement, deadline: Date, cap: TimeInterval = 3) -> CGRect {
        var last = CGRect.null
        var stable = 0
        // إطار الانتظار ده بيتحدد بالمتبقي من ميزانية `openMoreRow`، مش ب٣ ثواني جديدة كل مرة
        let own = min(Date().addingTimeInterval(cap), deadline)
        while Date() < own {
            let now = row.exists ? row.frame : CGRect.null
            if !now.isNull && now == last { stable += 1 } else { stable = 0 }
            last = now
            if stable >= 1 { break }
            usleep(200_000)
        }
        return last
    }

    /// الصف جوّه الشاشة بالقاعدة (٧٠ فوق، ١٤٠ تحت)، مش `isHittable`.
    func insideWindow(_ row: XCUIElement) -> Bool {
        let window = windows.firstMatch.frame
        guard row.exists else { return false }
        let frame = row.frame
        return frame.minY > window.minY + XCUIApplication.moreRowTopMargin
            && frame.maxY < window.maxY - XCUIApplication.moreRowBottomMargin
    }
}

/// Why a row of المزيد did not open. Thrown after `XCTFail` so the test stops where the old
/// `XCTSkip` stopped it, with a failure on the record instead of a skip.
enum MoreRowMiss: Error, CustomStringConvertible {
    case missingRow(String, String)
    case notHittable(String)
    case didNotOpen(String, String)
    case budgetSpent(String, String)

    var description: String {
        switch self {
        case let .missingRow(id, title):
            return "المزيد has no \(id) row, so «\(title)» cannot be opened"
        case let .notHittable(id):
            return "the \(id) row never came inside the screen"
        case let .didNotOpen(id, title):
            return "\(id) was tapped but «\(title)» did not open"
        case let .budgetSpent(id, title):
            return "the time budget for \(id) («\(title)») ran out before it opened"
        }
    }
}
