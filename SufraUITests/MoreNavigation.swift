import XCTest

/// المزيد: opening a row, and knowing the screen behind it actually came up.
///
/// The rows are `NavigationLink`s, so XCUITest sees each one as a button carrying the identifier the
/// row sets (MoreView.swift:243-252). The old path scrolled with blind swipes and then tapped
/// whatever `descendants(matching: .any)` happened to return for that identifier — a query whose
/// frame is as stale as the scroll that produced it. The tap landed, nothing opened, and every test
/// that went through it skipped with «tapped but the root did not render».
///
/// This walks the list until the row is really hittable, re-resolves the element immediately before
/// the tap, and then waits for the destination's own navigation bar. The bar is the honest signal:
/// the root identifier also exists on المزيد's own screen, so waiting for it can pass without a
/// single row having opened.
extension XCUIApplication {

    /// الصف اللي بنقدر ندوسه فعلًا، مسحوب لجوّه الشاشة، أو nil لو المزيد مش عارضه.
    ///
    /// ران ٢٦٠: الصف `more.opening` كان على `{{28.0, 847.7}, {337.0, 37.3}}` والشاشة آخرها
    /// ٨٥٢ — يعني كله تحت آخر الشاشة — و`isHittable` كانت **true**. الدوسة راحت على نُقطة تحت
    /// الشاشة، مفيش push، والشاشة فضلت «المزيد». القاعدة بقت على الإطار: الصف مقبول لما
    /// `minY > window.minY + 70` و`maxY < window.maxY - 140`، والـ١٤٠ هي نفس هامش الشريط
    /// العايم في الكود (`Layout.tabBarClearance`).
    func moreRow(_ id: String, tries: Int = 14, deadline: Date? = nil) -> XCUIElement? {
        let budget = deadline ?? Date().addingTimeInterval(30)
        for query in [buttons[id].firstMatch,
                      descendants(matching: .any).matching(identifier: id).firstMatch] {
            if reachableRow(query, tries: tries, deadline: budget) { return query }
        }
        return nil
    }

    /// بيسحب لحد ما إطار الصف يبقى جوّه الشاشة. مفيش نوم أعمى: بعد كل سحب بنقرا الإطار كل
    /// ٠.٢ ثانية لحد ما يفضل زي ما هو مرتين ورا بعض (يعني القايمة وقفت)، وبعدها بنشيك.
    private func reachableRow(_ row: XCUIElement, tries: Int, deadline: Date) -> Bool {
        guard row.exists else { return false }
        let window = windows.firstMatch.frame
        _ = settledFrame(row, deadline: deadline)
        if insideWindow(row) { return true }
        for _ in 0..<tries {
            guard Date() < deadline else { return false }
            swipeUp()
            _ = settledFrame(row, deadline: deadline)
            if insideWindow(row) { return true }
        }
        for _ in 0..<tries {
            guard Date() < deadline else { return false }
            swipeDown()
            _ = settledFrame(row, deadline: deadline)
            if insideWindow(row) { return true }
        }
        return false
    }

    /// إطار الصف بعد ما القايمة تهدى: بنقراه كل ٠.٢ ثانية لحد ما يتكرر مرتين ورا بعض.
    @discardableResult
    private func settledFrame(_ row: XCUIElement, deadline: Date) -> CGRect {
        var last = CGRect.null
        var stable = 0
        // إطار الانتظار ده بيتحدد بالمتبقي من ميزانية `openMoreRow`، مش ب٣ ثواني جديدة كل مرة
        let own = min(Date().addingTimeInterval(3), deadline)
        while Date() < own {
            let now = row.exists ? row.frame : CGRect.null
            if !now.isNull && now == last { stable += 1 } else { stable = 0 }
            last = now
            if stable >= 1 { break }
            usleep(200_000)
        }
        return last
    }

    /// الصف جوّه الشاشة بجد، مش `isHittable`.
    func insideWindow(_ row: XCUIElement) -> Bool {
        let state = rowState(row)
        return state.inside
    }

    private func rowState(_ row: XCUIElement) -> (inside: Bool, frame: CGRect, window: CGRect) {
        let window = windows.firstMatch.frame
        guard row.exists else { return (false, .null, window) }
        let frame = row.frame
        let inside = frame.minY > window.minY + 70 && frame.maxY < window.maxY - 140
        return (inside, frame, window)
    }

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
            guard let row = moreRow(id, deadline: deadline) else {
                XCTFail("المزيد has no \(id) row, so «\(title)» cannot be opened", file: file, line: line)
                throw MoreRowMiss.missingRow(id, title)
            }
            let state = rowState(row)
            print("UITEST-ROW id=\(id) attempt=\(attempt) inside=\(state.inside) "
                  + "left=\(Int(deadline.timeIntervalSinceNow))s "
                  + "frame=\(state.frame) window=\(state.window) hittable=\(row.isHittable)")
            guard state.inside else {
                XCTFail("the \(id) row never came inside the screen — frame=\(state.frame) "
                        + "window=\(state.window) hittable=\(row.isHittable)", file: file, line: line)
                throw MoreRowMiss.notHittable(id)
            }
            row.tap()
            let afterTap = max(0.1, deadline.timeIntervalSinceNow)
            if navigationBars[title].waitForExistence(timeout: afterTap) {
                print("UITEST-ROW-RESULT id=\(id) opened=attempt\(attempt)")
                return
            }
            print("UITEST-ROW-RESULT id=\(id) opened=none attempt=\(attempt) "
                  + "left=\(Int(deadline.timeIntervalSinceNow))s "
                  + "frame=\(state.frame) window=\(state.window) hittable=\(row.isHittable)")
        }
        guard deadline.timeIntervalSinceNow > 0.05 else {
            XCTFail("the \(timeout)s budget for «\(title)» ran out before a second tap", file: file, line: line)
            throw MoreRowMiss.budgetSpent(id, title)
        }
        XCTFail("\(id) was tapped but «\(title)» did not open", file: file, line: line)
        throw MoreRowMiss.didNotOpen(id, title)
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
