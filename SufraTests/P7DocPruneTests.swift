import XCTest
@testable import Sufra

/// م٧ — الصفوف اللي بتبقى في المستند بعد ما نافذتها تخلص.
///
/// كل تست هنا بيبني مستند من نفس الشكل اللي التطبيق بيكتبه (نفس المفاتيح ونفس الوحدات)،
/// وبيسأل الدالة اللي `writeDoc` بتنادي، مش الشاشة: الشاشة كانت أصلاً بتحجب القديم،
/// والعيب كان إن المستند بيفضل شايله.
final class P7DocPruneTests: XCTestCase {

    private let now: Double = 1_800_000_000_000
    private let day: Double = 24 * 3600 * 1000

    private func trash(_ id: String, ageDays: Double) -> [String: Any] {
        ["id": id, "kind": "meal", "label": id, "at": now - ageDays * day,
         "row": ["id": id, "date": "2026-12-01", "t": "l"]]
    }

    // MARK: - ١٩٨ — صفوف السلة الأقدم من ٣٠ يوم بتفضل في المستند للأبد

    /// ٣١ يوم يتمسح، ٢٩ يوم يفضل، والصف اللي مالوش وقت حذف **يفضل**: الشاشة بتعرضه قابل
    /// للاسترجاع، فمسحه من المستند كان بيمسحه للأبد من غير كلمة (F-BRK-07). التست ده كان
    /// بيثبّت العيب نفسه قبل ما الناظر يسمّيه.
    func test198TrashRowsOutsideTheWindowAreDropped() {
        let doc: [String: Any] = ["trash": [trash("old", ageDays: 31),
                                            trash("live", ageDays: 29),
                                            ["id": "noat", "kind": "meal", "label": "noat"]]]
        let out = DocPrune.applied(doc, now: now)
        let ids = ((out["trash"] as? [[String: Any]]) ?? []).compactMap { $0["id"] as? String }
        XCTAssertEqual(ids, ["live", "noat"], "السلة بتحتفظ باللي في النافذة وباللي مالوش وقت حذف")
    }

    /// النافذة بتتحسب من وقت الحذف: صف عمره ٣٠ يوم بالظبط خلص، وصف عمره ٣٠ يوم إلا ساعة لسه.
    func test198WindowIsThirtyDaysFromTheDelete() {
        let doc: [String: Any] = ["trash": [trash("exact", ageDays: 30),
                                            trash("almost", ageDays: 30 - 1.0 / 24)]]
        let out = DocPrune.applied(doc, now: now)
        let ids = ((out["trash"] as? [[String: Any]]) ?? []).compactMap { $0["id"] as? String }
        XCTAssertEqual(ids, ["almost"])
    }

    /// السلة بتحتفظ بآخر ٢٠٠ صف، والباقي بيتشال، والترتيب بيتحفظ.
    func test198TheBinKeepsTheNewestTwoHundred() {
        let rows = (0..<250).map { trash("t\($0)", ageDays: Double(250 - $0) / 24) }
        let out = DocPrune.applied(["trash": rows], now: now)
        let kept = (out["trash"] as? [[String: Any]]) ?? []
        XCTAssertEqual(kept.count, DocPrune.trashKeep)
        XCTAssertEqual(kept.first?["id"] as? String, "t50")
        XCTAssertEqual(kept.last?["id"] as? String, "t249")
    }

    /// السلة اللي في النافذة كلها بتفضل زي ما هي: التنضيف مابيلمسش صف لسه بيرجع.
    func test198ARowInsideTheWindowSurvivesIntact() {
        let row = trash("live", ageDays: 3)
        let out = DocPrune.applied(["trash": [row]], now: now)
        let kept = ((out["trash"] as? [[String: Any]]) ?? []).first
        XCTAssertEqual(kept?["kind"] as? String, "meal")
        XCTAssertEqual(kept?["label"] as? String, "live")
        XCTAssertNotNil(kept?["row"] as? [String: Any])
    }

    /// مستند مالوش سلة بيتساب زي ما هو، وما بيتضافش له مفتاح فاضي.
    func test198ADocumentWithoutATrashIsUntouched() {
        let doc: [String: Any] = ["per": 1.0, "officers": [[String: Any]]()]
        let out = DocPrune.applied(doc, now: now)
        XCTAssertNil(out["trash"])
        XCTAssertEqual((out["per"] as? Double) ?? 0, 1.0)
    }
}

// MARK: - ١٩٩ — المشتريات الممسوحة بتفضل في المستند للأبد

extension P7DocPruneTests {

    /// الصف الكامل اللي `AppModelPurchases.delete` بيكتبه: اسم صنف ومورد وصور وكمية.
    private func deletedBuy(id: String, period: Double, del: Double = 1_799_000_000_000) -> [String: Any] {
        ["id": id, "item": "أرز", "unit": "كيلو", "qty": 3.5, "total": 350, "paid": 350,
         "p": period, "d": "2026-12-02", "cu": "محمود", "who": "محمود", "by": "طاهر",
         "ph": ["photo-1"], "del": del]
    }

    private func liveBuy(id: String) -> [String: Any] {
        ["id": id, "item": "سكر", "unit": "كيلو", "qty": 2.0, "total": 120, "paid": 120,
         "p": 4.0, "d": "2026-12-03", "cu": "", "who": "", "by": "", "ph": [String]()]
    }

    /// الممسوح بيفضل أثر: معرّف وتاريخ ومبلغ وفترة ووقت المسح، ومفيش اسم ولا مورد ولا صورة.
    func test199ADeletedPurchaseKeepsOnlyATombstone() {
        let doc: [String: Any] = ["per": 4.0, "buys": [deletedBuy(id: "b1", period: 4.0)]]
        let out = DocPrune.applied(doc, now: now)
        let row = ((out["buys"] as? [[String: Any]]) ?? []).first ?? [:]
        XCTAssertEqual(Set(row.keys), Set(DocPrune.tombstoneKeys), "الأثر مالوش غير الحقول المسموحة")
        XCTAssertEqual(row["id"] as? String, "b1")
        XCTAssertEqual(row["total"] as? Int, 350)
        XCTAssertNil(row["item"], "اسم الصنف بيتشال")
        XCTAssertNil(row["ph"], "الصور بتتشال")
        XCTAssertNil(row["cu"], "المورد بيتشال")
    }

    /// الصف الحي مابيتلمسش: كل حقوله بتفضل زي ما هي.
    func test199ALivePurchaseIsUntouched() {
        let live = liveBuy(id: "b2")
        let out = DocPrune.applied(["per": 4.0, "buys": [live]], now: now)
        let row = ((out["buys"] as? [[String: Any]]) ?? []).first ?? [:]
        XCTAssertEqual(row["item"] as? String, "سكر")
        XCTAssertEqual(row["ph"] as? [String], [String]())
        XCTAssertNil(row["del"])
    }

    /// أثر فترة قديمة (أكتر من شهرين ورا الفترة المفتوحة) بيتشال خالص، وأثر الفترة الحالية يفضل.
    func test199AnOldTombstoneIsDropped() {
        let doc: [String: Any] = ["per": 6.0, "buys": [deletedBuy(id: "old", period: 3.0),
                                                       deletedBuy(id: "recent", period: 5.0)]]
        let out = DocPrune.applied(doc, now: now)
        let ids = ((out["buys"] as? [[String: Any]]) ?? []).compactMap { $0["id"] as? String }
        XCTAssertEqual(ids, ["recent"])
    }

    /// الأثر الناقص لسه بيتقرا كمشتريات ممسوحة: ما بيدخلش في أي مجموع، وبيفضل في `allBuys`.
    func test199TheTombstoneStillReadsAsADeletedPurchase() throws {
        let doc: [String: Any] = ["per": 4.0, "buys": [deletedBuy(id: "b1", period: 4.0)]]
        let pruned = DocPrune.applied(doc, now: now)
        let data = try JSONSerialization.data(withJSONObject: pruned)
        let decoded = try JSONDecoder().decode(BattalionData.self, from: data)
        XCTAssertEqual(decoded.allBuys.count, 1)
        XCTAssertTrue(decoded.buys.isEmpty, "الممسوح ما بيدخلش في أي مجموع")
        XCTAssertEqual(decoded.allBuys.first?.total ?? 0, 350)
        XCTAssertEqual(decoded.allBuys.first?.d ?? "", "2026-12-02")
    }

    /// مستند فيه مشتريات حية بس مابيتغيّرش خالص.
    func test199ADocumentWithNoDeletedPurchasesIsUnchanged() {
        let buys = [liveBuy(id: "b1"), liveBuy(id: "b2")]
        let out = DocPrune.applied(["per": 4.0, "buys": buys], now: now)
        XCTAssertEqual(((out["buys"] as? [[String: Any]]) ?? []).count, 2)
    }
}
