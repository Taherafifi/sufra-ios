import XCTest

/// **نافذة القايمة الظاهرة، والسحب جوّاها — نسخة واحدة لكل التستات.**
///
/// القياس اللي بنى الحكاية: إطار `List` في XCUITest هو **نافذة الشاشة كلها**
/// (`list.maxY = 844.0` على ٣٩٠×٨٤٤ — ران #523)، فالسحب بنسبة من إطار القايمة بيبدأ عند ٧٥٪ منه،
/// أي فوق التايل الثابت (`safeAreaInset` في `DailyCloseView`) — والسحبة بتقع على التايل
/// والقايمة مابيتحركش. ده بالظبط سبب فشل `SufraShotsTests:354` (الميزان مابانش بعد ١٠ سحبات)
/// و`P6RowEffectsUITests:150` (٨ سحبات متبادلة وكارت الفرق ماظهرش) في ران #510.
///
/// النافذة الحقيقية: من آخر الـnavigation bar لحد أول التايل، أو حد الكيبورد لو الكيبورد مفتوح.
/// والسحب بمسافة دنيا ٦٠ نقطة: والكيبورد مفتوح النافذة بتبقى ~٦٥ نقطة، فسحب بنسبة من الارتفاع
/// كان بيطلع ١٥ نقطة ومابيحركش حاجة.
///
/// **ليه هنا ومش جوه تست:** كانت نسختين (DayCloseHitTests وSufraShotsTests) ونسخة تالتة في
/// P6RowEffects، كل واحدة بأرقامها — وده اللي خلّى الرقم الغلط يعيش في تستين ويتصلح في واحدة.
extension XCUIApplication {
    /// القايمة/السكرول في الشاشة الحالية. `collectionViews` الأول لأن `List` بيتبني كده.
    ///
    /// **وما بترجعش عنصر مش موجود:** لو مفيش قايمة ولا سكرول، بترجع النافذة نفسها — عنصر موجود
    /// وإطاره معروف. الرجوع لـ`scrollViews.firstMatch` وهو مش موجود بيدي إطار `{0,0,0,0}`،
    /// و`bandWindow` كان بياخد منه `minY = 0` فالسحب يبدأ جوّه الـnav bar والقايمة ماتتحركش.
    func listPage() -> XCUIElement {
        let collection = collectionViews.firstMatch
        if collection.exists { return collection }
        let scroll = scrollViews.firstMatch
        if scroll.exists { return scroll }
        return windows.firstMatch
    }

    /// النافذة الظاهرة: (آخر الـnav bar → أول التايل أو الكيبورد).
    ///
    /// **حراسة الإطار الفاضي، وحالتين مختلفتين:**
    /// - نافذة الشاشة نفسها `isNull`/فاضية، أو النافذة مقلوبة (`bottom ≤ top`) → بنرجع **نافذة
    ///   الشاشة كلها**، لأن مفيش نافذة تانية نصدّقها.
    /// - النافذة سليمة بس أضيق من ٢٠ نقطة → بنرجع **الحد الخام اللي اتقاس** (`top`/`bottom`) مش
    ///   الشاشة كلها: الرقم الخام أصدق، والسحب بيتحسب منه، و`bandDrag` بيطبع تشخيص للحالة دي.
    ///
    /// (التعليق القديم كان بيقول إن الحالتين بيرجعوا الشاشة كلها — والكود ماكانش بيعمل كده في
    /// الحالة التانية؛ اتصلح هنا ليطابق الكود.)
    func bandWindow(_ list: XCUIElement, _ footer: XCUIElement) -> (top: CGFloat, bottom: CGFloat) {
        let window = windows.firstMatch.frame
        let whole = (top: window.minY, bottom: window.maxY)
        guard !window.isNull, !window.isEmpty, window.height > 0 else { return (0, 0) }

        let nav = navigationBars.firstMatch
        let navTop = (nav.exists && !nav.frame.isNull && !nav.frame.isEmpty) ? nav.frame.maxY : nil
        let listTop = (list.exists && !list.frame.isNull && !list.frame.isEmpty) ? list.frame.minY : nil
        let top = navTop ?? listTop ?? window.minY

        var bottom = (footer.exists && !footer.frame.isNull && !footer.frame.isEmpty)
            ? footer.frame.minY : window.maxY
        if keyboards.count > 0 { bottom = min(bottom, keyboards.firstMatch.frame.minY) }

        // **الحد ٢٠ نقطة، والرجوع للنافذة الخام مش للشاشة كلها.** نافذة مقلوبة (`bottom ≤ top`)
        // مالهاش معنى فنرجع الشاشة كلها؛ أضيق من ٢٠ نقطة بنرجّعها زي ما اتقاست — الرقم الخام
        // أصدق من الشاشة كلها لأن السحب بيتحسب منه، والتشخيص اللي تحت بيطبع الحالة.
        guard bottom > top else { return whole }
        guard bottom - top >= 20 else { return (top, bottom) }
        return (top, bottom)
    }

    func bandPoint(_ y: CGFloat, window: CGRect) -> XCUICoordinate {
        coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: window.midX, dy: y))
    }

    /// سحب جوّه النافذة. `towardTop: true` = المحتوى يطلع (نشوف اللي تحت)، و`false` = ينزل.
    ///
    /// **المسافة مابتبقاش سالبة أبدًا وأقلها ٢٠ نقطة:** `room = max(20, h - 8)`، فحتى لو النافذة
    /// ٢٥ نقطة السحب بيفضل ٢٠، والنقط بتتقصّ جوّه الحدود.
    func bandDrag(_ list: XCUIElement, _ footer: XCUIElement, towardTop: Bool, window: CGRect) {
        let b = bandWindow(list, footer)
        // **التشخيص بدل اللف الصامت.** نافذة صفرية أو أضيق من ٢٠ نقطة معناها إن السحب بيلف على
        // الفاضي ومحدش هيعرف ليه: بنطبع الأرقام الخام مرة لكل سحبة بايظة.
        if b.bottom - b.top < 20 {
            print("SCROLL-BAND degenerate band=(\(b.top),\(b.bottom)) towardTop=\(towardTop) "
                  + "window=\(window) list=\(list.exists ? "\(list.frame)" : "none") "
                  + "footer=\(footer.exists ? "\(footer.frame)" : "none") keyboards=\(keyboards.count)")
        }
        let h = max(1, b.bottom - b.top)
        let room = max(20, h - 8)                    // أقل مساحة سحب ٢٠ نقطة
        let span = min(room, max(60, h * 0.55))      // ومهما صغرت النافذة السحب مش أقل من ٢٠
        let mid = b.top + h * 0.5
        let from = mid + (towardTop ? span / 2 : -span / 2)
        let to = mid + (towardTop ? -span / 2 : span / 2)
        let low = b.top + 4
        let high = max(low, b.bottom - 4)
        bandPoint(min(high, max(low, from)), window: window)
            .press(forDuration: 0.06,
                   thenDragTo: bandPoint(min(high, max(low, to)), window: window))
    }

    /// تسحب لحد ما العنصر يبقى موجود وقابل للدوس.
    ///
    /// **الاتجاه:** أول سحبة تطلع (`true`)، وبعد كده تحت النافذة = انزل وفوقها = اطلع.
    /// **ولو مش في الشجرة خالص** فالاتجاه بيفضل زي ما هو لحد ما السحبة تبقى بلا تقدّم، وساعتها
    /// بس بيقلب. مش بالعدّاد: العدّاد بيقلب أعمى (والقلب كل محاولة بيلغي نفسه = صافي صفر —
    /// ران #531). البصمة اللي التقدّم بيتقاس بيها موصوفة في `bandMark` تحت.
    @discardableResult
    /// يكمّل السحب لحد ما العنصر يبقى **ظاهر بالكامل** جوّه النافذة، مش `isHittable` وبس.
    ///
    /// **العيب اللي بيقفله:** عنصر مستخبي تحت البانل الثابت (`footer`) بيقول عن نفسه `isHittable`،
    /// و`bandScroll` بيقف عند أول `isHittable` — فالسكرول بيخلص والحكم بيتقال على صف مش ظاهر
    /// (seq249: `day.balanceLast` وقف عند ٦٨٠ والحافة ٣٩٥). الشرط هنا: `isHittable` **و**
    /// `minY >= band.top` و`maxY <= band.bottom` مع بعض، والسحب بيفضل لحد ما يتحققوا.
    func bandScrollFully(to element: XCUIElement, list: XCUIElement, footer: XCUIElement,
                         tries: Int = 10) -> Bool {
        let window = windows.firstMatch.frame
        func fullyVisible() -> Bool {
            guard element.exists, element.isHittable,
                  !element.frame.isNull, !element.frame.isEmpty else { return false }
            let b = bandWindow(list, footer)
            return element.frame.minY >= b.top && element.frame.maxY <= b.bottom + 0.5
        }
        if fullyVisible() { return true }
        for _ in 0 ..< tries {
            let b = bandWindow(list, footer)
            // تحت النافذة = نطلع المحتوى؛ فوقها = ننزّله
            let towardTop = element.exists && !element.frame.isNull ? element.frame.maxY > b.bottom : true
            bandDrag(list, footer, towardTop: towardTop, window: window)
            Thread.sleep(forTimeInterval: 0.35)
            if fullyVisible() { return true }
        }
        return false
    }

    func bandScroll(to element: XCUIElement, list: XCUIElement, footer: XCUIElement,
                    tries: Int = 12) -> Bool {
        let window = windows.firstMatch.frame
        // **أول سحبة تطلع (`towardTop: true`)** — آخر كلمة لطاهر، وهي عكس اللي كان قبلها.
        // `towardTop: true` = المحتوى يطلع مع الصباع، يعني بنكشف اللي تحت القايمة.
        //
        // **واتجاه واحد لكل المحاولات، والقلب بس لما السحبة نفسها ماعملتش فرق.** القلب كل محاولة
        // بيدي سحبتين متعاكستين بنفس المسافة = صافي صفر، والقايمة تتأرجح في مكانها (ران #531:
        // `scrollShotPage` مالقاش `day.mealCard` بعد ١٢ محاولة). والقلب عند نص المحاولات كان
        // أحسن بس لسه أعمى: بيقلب حتى لو الاتجاه الأول كان بيمشي صح.
        //
        // **والبصمة بتتقاس قبل السحب وبعده — مش في أول الدورة.** القراءة في أول الدورة بتتساوى
        // دايمًا مع اللي اتقرت في آخر الدورة اللي قبلها (مفيش سحبة بينهم)، فالقلب كان بيحصل كل
        // محاولة من غير ما الاتجاه ده يتجرّب أصلًا: ران #532، الإطار بيتأرجح بين -٤٩٩ و-٩١٫٣
        // وأول خلية عمرها ما وصلت والكارت ماوصلش الشجرة. البصمة نفسها موصوفة في `bandMark` تحت.
        var towardTop = true
        var mark = bandMark(element, list: list)
        for _ in 0..<tries {
            if element.exists && element.isHittable { return true }
            if element.exists && !element.frame.isNull && !element.frame.isEmpty {
                let b = bandWindow(list, footer)
                towardTop = element.frame.maxY > b.bottom
            }
            bandDrag(list, footer, towardTop: towardTop, window: window)
            Thread.sleep(forTimeInterval: 0.35)
            let now = bandMark(element, list: list)
            // **القلب على سحبة اتعملت:** البصمة بعد السحب زي قبلها بالظبط = الاتجاه ده مابيوصلش.
            // (`none` مش «مفيش تقدّم» — الشرح في `bandMark` تحت.)
            if !element.exists, mark != "none", now != "none", now == mark {
                towardTop.toggle()
            }
            mark = now
        }
        return element.exists && element.isHittable
    }

    /// **بصمة التقدّم: أول خلية في الليست.** تغيّر إطارها معناه إن السحبة حرّكت المحتوى فعلًا.
    /// من غيرها القلب بيبقى على عدّاد المحاولات، والعدّاد مش دليل على إن حد اتحرك.
    ///
    /// بترجّع واحدة من تلاتة:
    /// - `cell:<إطار>` — أول خلية في الليست (`list.cells.firstMatch`). الخلية بتتحرك مع السحب،
    ///   فتغيّر إطارها هو الدليل إن المحتوى اتحرك. (نص في الصفحة ممكن يكون برّه الليست — عنوان
    ///   أو فوتر — ويفضل ثابت والسحب بيحصل تحته، عشان كده البصمة من جوّه الليست مش من الصفحة.)
    /// - `element:<إطار>` — احتياطي: الخلية مش في الشجرة (ليست فاضية أو لسه بتتحمّل) والعنصر
    ///   نفسه موجود بإطار مقاس.
    /// - `none` — مفيش حاجة اتقاست. **دي مش «مفيش تقدّم»:** مفيش دليل في أي اتجاه، فـ`bandScroll`
    ///   مابيقلبش الاتجاه عليها ويكمّل بنفسه.
    func bandMark(_ element: XCUIElement, list: XCUIElement) -> String {
        let cell = list.cells.firstMatch
        if cell.exists, !cell.frame.isNull, !cell.frame.isEmpty { return "cell:\(cell.frame)" }
        if element.exists, !element.frame.isNull, !element.frame.isEmpty {
            return "element:\(element.frame)"
        }
        return "none"
    }

    /// التايل الثابت في شاشة تقفيل اليوم. موجود هنا عشان كل التستات تسأل بنفس المعرّف.
    var dayFooter: XCUIElement { descendants(matching: .any)["day.footer"].firstMatch }
}
