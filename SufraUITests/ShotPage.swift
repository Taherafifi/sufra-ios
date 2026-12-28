import XCTest

/// سجل بصمات اللقطات: صورتين بنفس البايتات في نفس التست = لقطة واحدة باسمين.
///
/// الران بيتحكم على اللقطات كدليل، فصورة اسمها بيقول حالة وهي صورة اللي قبلها مش دليل — دي
/// صورة اتاخدت قبل ما الشاشة توصل للحالة اللي اسمها عليها. في #441 و#442 طلع ٤ مجموعات تكرار
/// على ٣٩٠ ومجموعتان على ٣٩٣، وكلها صور اتاخدت بعد سحب ماحرّكش الصفحة.
final class ShotLedger {
    static let shared = ShotLedger()
    private var seen: [UInt64: String] = [:]

    /// كل تست بيبدأ من صفحة بيضاء: التكرار اللي بيتقاس هو اللي جوّه التست الواحد.
    func reset() { seen.removeAll() }

    /// بصمة الصورة (FNV-1a ٦٤ بت على البايتات). بترجع اسم أول لقطة بنفس البايتات، أو nil لو دي جديدة.
    @discardableResult
    func record(_ png: Data, _ name: String) -> String? {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in png {
            hash = (hash ^ UInt64(byte)) &* 0x0000_0100_0000_01b3
        }
        if let first = seen[hash] { return first }
        seen[hash] = name
        return nil
    }
}

extension XCUIApplication {
    /// الصفحة اللي بتتسحب فعلًا. `swipeUp` على التطبيق نفسه والكيبورد مفتوح بتقع على لوحة
    /// الأرقام، فالصفحة مابيتحركش سطر — وده اللي خلّى ٠٥ تطلع نسخة من ٠٤ في ران #442.
    var shotPage: XCUIElement {
        let list = collectionViews.firstMatch
        return list.exists ? list : scrollViews.firstMatch
    }

    /// بيسحب الصفحة لحد ما العنصر يبان، وبعد كل سحبة بيستنى العنصر نفسه مش وقت ثابت.
    ///
    /// `needHittable: false` للعنوان اللي بيتصوّر بس: العنوان آخر قسم ممكن يبقى في الشجرة وهو
    /// عند حافة الشريط (مش قابل للدوس)، والسحب مابيوصّلوش أعلى من كده. ده اللي خلّى
    /// `03-day-closed` تنقص على ٣٩٠ وتبان على ٣٩٣ في رانين #448/#449.
    @discardableResult
    func scrollShotPage(to element: XCUIElement, tries: Int = 10, needHittable: Bool = true) -> Bool {
        // **السحب من `ScrollBand`.** `SufraUITests` بينادي الدالة دي على شاشة تقفيل اليوم
        // (`day.balanceLast` و`day.count` و`day.closedRow` و`day.mealCard`)، والشاشة دي فيها
        // تايل ثابت (`safeAreaInset`): `page.swipeUp()` بيبدأ عند ٧٥٪ من إطار القايمة — أي على
        // التايل — والقايمة مابيتحركش (نفس عيب #510).
        //
        // والحالة اللي `needHittable: false` ليها استثناء مقصود: عنوان على حافة الشريط بيكفي
        // للصورة حتى لو مش قابل للدوس، و`bandScroll` بيرفضه لأنه بيطلب `isHittable` — فبنستخدم
        // نفس السحب المشترك (`bandDrag`) بنفس النافذة، والقرار (`there()`) بيفضل هنا.
        if needHittable {
            return bandScroll(to: element, list: shotPage, footer: dayFooter, tries: tries)
        }
        func there() -> Bool { element.exists }
        for _ in 0..<tries {
            if there() { return true }
            bandDrag(shotPage, dayFooter, towardTop: true, window: windows.firstMatch.frame)
            if element.waitForExistence(timeout: 2), there() { return true }
        }
        return there()
    }
}

extension XCUIApplication {
    /// لقطة الحالة اللي اسمها عليها. لو طلعت **نسخة بايت-ببايت** من صورة قبلها في نفس التست،
    /// الحالة كانت ظاهرة أصلًا وما اتسحبش لها: بيسحب الصفحة سحبة ويستنى ٠.٤ ثانية ويصوّر تاني
    /// (مرتين بالكتير). لو فضلت تكرار بيرجع nil — واللي بينده بيقرر: تست اللقطات بيفشل،
    /// والباقي بيسجّل SHOT-SKIP ويمشي.
    ///
    /// ده اللي كان بيوقع «٠٥-balance = ٠٣-today»: قسم الميزان بيبان من غير سحب في أول شاشة
    /// التقفيل، فاللقطة التانية بتبقى نفس الأولى بالظبط.
    func distinctShot(_ name: String, nudges: Int = 2) -> XCUIScreenshot? {
        var attempt = 0
        while true {
            let shot = screenshot()
            if ShotLedger.shared.record(shot.pngRepresentation, name) == nil { return shot }
            if attempt >= nudges { return nil }
            attempt += 1
            // نفس السحب المشترك: النافذة من آخر nav bar لأول التايل، مش ٧٥٪ من إطار القايمة.
            bandDrag(shotPage, dayFooter, towardTop: true, window: windows.firstMatch.frame)
            Thread.sleep(forTimeInterval: 0.4)
        }
    }
}
