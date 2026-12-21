import XCTest

/// المزيد: فتح صف، والتأكد إن الشاشة اللي وراه فتحت فعلًا — **بهيلبر واحد** للكل.
///
/// الصفوف `NavigationLink`s، فـXCUITest بيشوف كل واحد زرار بيحمل الـidentifier اللي الصف بيحطه
/// (MoreView.swift:243-252). الطريق القديم كان بيسحب سحبات عميا وبعدين يدوس اللي
/// `descendants(matching: .any)` رجّعه للـidentifier ده — استعلام إطاره قديم بقدم السحب اللي
/// عمله. الدوسة كانت بتحصل، مفيش حاجة بتفتح، وكل تست بيعدي من هنا كان بيتخطى بـ«اتداس بس
/// الجذر مارضيش يرسم».
///
/// النسخة دي بتمشي على القايمة لحد ما الصف يبقى **جوّه الشاشة بجد**، بتقرا إطاره من جديد قبل
/// الدوسة، وبعدين بتستنى شريط التنقل بتاع الشاشة نفسها. الشريط هو الإشارة الأمينة: identifier
/// الجذر موجود على شاشة المزيد نفسها كمان، فالانتظار عليه ممكن يعدي من غير ما صف يفتح.
///
/// **التوحيد (بند ٢٦٢، ٢١ ديسمبر):** الكود ده كان مكتوب مرتين — هنا وفي
/// `SufraShotsCoverageTests` — والقاعدتين اختلفوا: واحدة بتقبل البديل والتانية لأ. الران ٢٦١
/// كسر ٤ تستات لأن الهيلبر هنا بيطلب الصف **كله** جوّه الشاشة وماعندهوش بديل، وآخر صفوف المزيد
/// بتقعد تحت الشريط العايم بطبيعتها. دلوقتي فيه نسخة واحدة بس: نفس القاعدة، نفس البديل، ونفس
/// اختيار نُقطة الدوس. الاتنين بينادوا عليها.
extension XCUIApplication {

    /// مساحة فوق الصف بتشيل شريط التنقل.
    static let moreRowTopMargin: CGFloat = 70
    /// مساحة تحت الصف بتشيل الشريط العايم — نفس هامش `Layout.tabBarClearance` في التطبيق.
    static let moreRowBottomMargin: CGFloat = 140

    // MARK: - نُقطة الدوس

    /// النُقطة اللي الدوسة بتروح عليها جوّه الصف.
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

    /// صف جاهز للدوس: إطاره، إطار الشاشة، إطار الشريط، النُقطة، وهل دخل بالبديل.
    struct MoreRowTarget {
        let row: XCUIElement
        let id: String
        let frame: CGRect
        let window: CGRect
        let tabBar: CGRect
        let spot: MoreTapSpot
        /// `true` يعني القاعدة (٧٠/١٤٠) ماقبلتش الصف، والدوسة بتحصل بالبديل.
        let usedFallback: Bool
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

    /// الـdy النهائي: نُقطة القاعدة، بعد ما نزحلقها جوّه الجزء الظاهر من الصف.
    ///
    /// ٪٢٠ من صف قاعد على ٨٤٧ وارتفاعه ٣٧ بيدي ٨٥٥ — تحت آخر الشاشة (٨٥٢)، فالدوسة بتروح في
    /// الفراغ. الردّ هنا إن النُقطة تفضل في نفس الصف، لكن تحت الشريط العايم وبجوّه الشاشة:
    /// الشريط بيسيب من ٨٠٨ لآخر الشاشة مساحة ظاهرة، والصف اللي تحته بيتداس من الجزء ده.
    func moreDy(frame: CGRect, window: CGRect, tabBar: CGRect, spot: MoreTapSpot) -> CGFloat {
        guard frame.height > 1 else { return spot.dy }
        let lowestVisible = window.maxY - 2
        var y = frame.minY + spot.dy * frame.height
        // تحت الشريط العايم؟ انزل تحته لو فيه مكان جوّه الصف
        if !tabBar.isNull, frame.maxY > tabBar.minY {
            let underBar = tabBar.maxY + 4
            if underBar > y, underBar <= min(frame.maxY - 2, lowestVisible) { y = underBar }
        }
        y = min(y, min(frame.maxY - 2, lowestVisible))
        y = max(y, frame.minY + 2)
        return (y - frame.minY) / frame.height
    }

    // MARK: - إيجاد الصف

    /// الصف `id` على شاشة المزيد، جاهز للدوس — أو `nil` لو المزيد مش عارضه أصلًا.
    ///
    /// ران ٢٦٠: الصف `more.opening` كان على `{{28.0, 847.7}, {337.0, 37.3}}` والشاشة آخرها
    /// ٨٥٢ — يعني كله تحت آخر الشاشة — و`isHittable` كانت **true**. الدوسة راحت على نُقطة تحت
    /// الشاشة، مفيش push، والشاشة فضلت «المزيد». فالحكم بقى على الإطار مش على `isHittable`،
    /// وآخر حل هو الدوس بنُقطة مختارة (شوف `moreSpot`).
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
    /// بيسحب لحد ما إطار الصف يبقى جوّه الشاشة. مفيش نوم أعمى: بعد كل سحب بنقرا الإطار كل
    /// ٠.٢ ثانية لحد ما يفضل زي ما هو مرتين ورا بعض (يعني القايمة وقفت)، وبعدها بنشيك. ولو
    /// مادخلش بعد السحب لفوق ولفوق، أو القايمة مش بتسحب أكتر — بنقبل الصف بإطاره الحقيقي
    /// ونطبع إن ده كان البديل.
    func moreRowTarget(_ row: XCUIElement, id: String, tries: Int = 20,
                       deadline: Date? = nil) -> MoreRowTarget? {
        let budget = deadline ?? Date().addingTimeInterval(30)
        // **مفيش خروج بدري لو الصف مش في الشجرة**: صف تحت آخر الشاشة في `List` كسول مش موجود
        // أصلًا، والكود اللي كان بيقف هنا كان بيمنع السحب كله — وده اللي خلّى ٥ تستات تقول
        // «المزيد has no X row» في #263 والصف على القايمة.
        var swipes = 0
        _ = settledFrame(row, deadline: budget, cap: 0.8)
        if let made = makeTarget(row, id: id, swipes: swipes, usedFallback: false) { return made }
        // **الاتجاه من مكان الصف، مش من رقم ثابت.** ران ٣٢٨: `more.suppliers` كان تحت الشريط
        // العايم، وأول سحبة سريعة عدّته لفوق، والكود فضل يسحب لفوق ٢٠ مرة لحد ما ميزانية ال٣٠
        // ثانية خلصت وهو بيقول «المزيد مافيهوش الصف» — والصف كان على الشاشة طول الوقت. كل سحبة
        // بنقرا إطار الصف من جديد ونسحب ناحية مكانه: تحت؟ لفوق. فوق؟ لتحت.
        let window = windows.firstMatch.frame
        var direction: CGFloat = 1
        var lastFrame = CGRect.null
        var stalls = 0
        for _ in 0..<(tries * 2) {
            guard Date() < budget else { break }
            if row.exists {
                let f = row.frame
                if f.maxY > window.maxY - XCUIApplication.moreRowBottomMargin {
                    direction = 1
                } else if f.minY < window.minY + XCUIApplication.moreRowTopMargin {
                    direction = -1
                }
            }
            if direction > 0 { swipeUp(velocity: .fast) } else { swipeDown(velocity: .fast) }
            swipes += 1
            let settled = settledFrame(row, deadline: budget, cap: 0.8)
            if let made = makeTarget(row, id: id, swipes: swipes, usedFallback: false) { return made }
            // القايمة مابتحركتش في الاتجاه ده: نجرّب التاني مرة، ولو الاتنين وقفوا مفيش فايدة من
            // سحب أكتر — بنقف ونقول الحقيقة بدل ما نحرق الميزانية كلها في سحب على الفاضي
            if !settled.isNull && settled == lastFrame {
                stalls += 1
                if stalls >= 1 { direction = -direction }
                if stalls >= 2 { break }
            } else {
                stalls = 0
            }
            lastFrame = settled
        }
        // البديل: الصف على القايمة وبإطار حقيقي — الدوسة بتحصل بنُقطة مختارة، ومش بنسأل
        // النظام «قابل للضغط؟» لأنه بيكدب تحت الشريطين. لو الدوسة ماعملتش حاجة، الفشل بيقول
        // «اتداس ومافتحش»، وده هو الحقيقة.
        guard row.exists else { return nil }
        let frame = row.frame
        guard frame.width > 1, frame.height > 1 else { return nil }
        // صف طالع فوق الشاشة أو نازل تحت آخرها مالوش نُقطة تتداس: لازم يكون فيه جزء ظاهر
        // (ران #263: `more.monitor` دخل بالبديل وهو على y = −٦٨، والدوسة راحت في الفراغ).
        let visible = frame.maxY > windows.firstMatch.frame.minY + XCUIApplication.moreRowTopMargin
            && frame.minY < windows.firstMatch.frame.maxY - 2
        guard visible else { return nil }
        return makeTarget(row, id: id, swipes: swipes, usedFallback: true)
    }

    /// بيبني الهدف لو الصف مقبول، وبينيلو سطر في اللوج لو دخل بالبديل.
    private func makeTarget(_ row: XCUIElement, id: String, swipes: Int,
                        usedFallback: Bool) -> MoreRowTarget? {
        let window = windows.firstMatch.frame
        guard row.exists else { return nil }
        let frame = row.frame
        guard !frame.isNull else { return nil }
        let bar = moreTabBarFrame
        if !usedFallback {
            let inside = frame.minY > window.minY + XCUIApplication.moreRowTopMargin
                && frame.maxY < window.maxY - XCUIApplication.moreRowBottomMargin
            guard inside else { return nil }
        }
        let spot = moreSpot(frame: frame, window: window)
        let made = MoreRowTarget(row: row, id: id, frame: frame, window: window,
                                 tabBar: bar, spot: spot, usedFallback: usedFallback,
                                 swipes: swipes)
        if usedFallback {
            print("UITEST-ROW-FALLBACK id=\(id) rule=false frame=\(frame) window=\(window) "
                  + "tabbar=\(bar) spot=\(spot.label) swipes=\(swipes) "
                  + "inside=\(insideWindow(row)) hittable=\(row.isHittable)")
        }
        return made
    }

    // MARK: - الدوس

    /// بيدوس الصف بنُقطة محسوبة من إطاره **لحظة الدوس** (مش من إطار قديم)، وبيرجع النُقطة اللي
    /// استخدمها عشان تتطبع في اللوج.
    @discardableResult
    func tapMoreRow(_ target: MoreRowTarget) -> MoreTapSpot {
        let window = windows.firstMatch.frame
        let frame = target.row.exists ? target.row.frame : target.frame
        let bar = moreTabBarFrame
        let spot = moreSpot(frame: frame, window: window)
        let dy = moreDy(frame: frame, window: window, tabBar: bar, spot: spot)
        let y = frame.minY + dy * frame.height
        // نُصّ الصف لو بعيد عن الشريطين: الدوسة على العنصر نفسه `tap()`، مش على نقطة محسوبة.
        // الدوسة المحسوبة بتفضل للصف اللي قاعد تحت شريط (لأن `tap()` بيروح على النص، والنص
        // تحت الشريط العايم = الدوسة على الشريط).
        let centre = frame.midY
        let centreClear = centre > window.minY + XCUIApplication.moreRowTopMargin
            && centre < window.maxY - XCUIApplication.moreRowBottomMargin
            && (bar.isNull || centre < bar.minY)
        print("UITEST-ROW-TAP id=\(target.id) spot=\(spot.label) dy=\(dy) y=\(y) "
              + "elementTap=\(centreClear) fallback=\(target.usedFallback) frame=\(frame) "
              + "window=\(window) tabbar=\(bar)")
        if centreClear && target.row.isHittable {
            target.row.tap()
        } else {
            target.row.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: dy)).tap()
        }
        return spot
    }

    // MARK: - فتح الصف

    /// بيدوس الصف وبيستنى شريط التنقل بتاع الشاشة.
    ///
    /// محاولة تانية **مرة واحدة بس**: لو الدوسة الأولى مافتحتش، بنرجع نسحب وبنفحص الإطار من
    /// جديد وبنحاول تاني مرة واحدة. مفيش محاولة تالتة. وإطارات المحاولة الأولى بتتطبع في اللوج
    /// حتى لو التانية نجحت — الفشل ما يتخباش.
    func openMoreRow(_ id: String, title: String, timeout: TimeInterval = 30,
                     file: StaticString = #filePath, line: UInt = #line) throws {
        // **ميزانية واحدة** للاتنين: الـ٣٠ ثانية هي مجموع المحاولتين، مش ٣٠ لكل واحدة.
        // كل سحب، وكل استقرار إطار، وكل انتظار بعد الدوسة بياخد المتبقي منها.
        let deadline = Date().addingTimeInterval(timeout)
        for attempt in 1...2 {
            let left = deadline.timeIntervalSinceNow
            guard left > 0.05 else {
                XCTFail("the \(timeout)s budget for «\(title)» ran out in attempt \(attempt)", file: file, line: line)
                throw MoreRowMiss.budgetSpent(id, title)
            }
            guard let target = moreRowTarget(id: id, deadline: deadline) else {
                XCTFail("المزيد has no \(id) row, so «\(title)» cannot be opened", file: file, line: line)
                throw MoreRowMiss.missingRow(id, title)
            }
            print("UITEST-ROW id=\(id) attempt=\(attempt) fallback=\(target.usedFallback) "
                  + "spot=\(target.spot.label) swipes=\(target.swipes) "
                  + "left=\(Int(deadline.timeIntervalSinceNow))s "
                  + "frame=\(target.frame) window=\(target.window) tabbar=\(target.tabBar) "
                  + "hittable=\(target.row.isHittable)")
            tapMoreRow(target)
            let afterTap = max(0.1, deadline.timeIntervalSinceNow)
            if navigationBars[title].waitForExistence(timeout: afterTap) {
                print("UITEST-ROW-RESULT id=\(id) opened=attempt\(attempt) "
                      + "fallback=\(target.usedFallback) spot=\(target.spot.label)")
                return
            }
            print("UITEST-ROW-RESULT id=\(id) opened=none attempt=\(attempt) "
                  + "left=\(Int(deadline.timeIntervalSinceNow))s "
                  + "fallback=\(target.usedFallback) spot=\(target.spot.label) "
                  + "frame=\(target.frame) window=\(target.window) hittable=\(target.row.isHittable)")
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
