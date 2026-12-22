import XCTest
@testable import Sufra

/// الباب الأول، النقطة الرابعة: سلة المشتريات.
///
/// تلات حاجات بس: (١) صف السلة اللي مالوش وقت حذف مايتقتلش بأي حفظ عادي (F-BRK-07)،
/// (٢) حذف المشتريات بيدخل السلة ويرجع منها بالحرف بصوره، أو يترفض بالاسم قبل أي مسح (TRASH-08)،
/// (٣) صور الفواتير بتستنى لحد ما مهلة الـ٣٠ يوم تخلص (بند ٤ في #b128xq).
final class PurchaseTrashTests: XCTestCase {

    private let now: Double = 1_800_000_000_000
    private let day: Double = 24 * 3600 * 1000

    private func buy(id: String, photos: [String] = ["ph1"]) -> [String: Any] {
        ["id": id, "item": "أرز", "unit": "كيلو", "qty": 3.5, "total": 800, "paid": 800,
         "p": 4.0, "d": "2026-12-02", "cu": "محمود", "ph": photos]
    }

    private func deleted(_ id: String, ageDays: Double?, photos: [String] = ["ph1"]) -> [String: Any] {
        var row = PurchaseTrash.entry(buy(id: "b-" + id, photos: photos),
                                      at: now - (ageDays ?? 0) * day, id: id)
        if ageDays == nil { row.removeValue(forKey: "at") }
        return row
    }

    private func ids(_ doc: [String: Any]) -> [String] {
        ((doc["trash"] as? [[String: Any]]) ?? []).compactMap { $0["id"] as? String }
    }

    // MARK: - F-BRK-07 — صف السلة اللي مالوش وقت حذف

    /// الصف اللي مالوش وقت حذف بيفضل بعد الحفظ. الشاشة (`TrashView.kept`) بتعرضه قابل
    /// للاسترجاع، فمسحه من المستند كان بيمسحه للأبد من غير كلمة.
    func testARowWithNoDeleteTimeIsNotKilledByASave() {
        let doc: [String: Any] = ["trash": [deleted("noat", ageDays: nil)]]
        XCTAssertEqual(ids(DocPrune.applied(doc, now: now)), ["noat"],
                       "صف بلا وقت حذف مايتشالش من المستند")
    }

    /// المستند والشاشة على نفس القاعدة: اللي عدّى ٣٠ يوم بيتشال، واللي جوه النافذة بيفضل،
    /// واللي مالوش وقت بيفضل.
    func testTheWindowOnlyEndsForARowThatSaysWhenItWent() {
        let doc: [String: Any] = ["trash": [deleted("old", ageDays: 31),
                                            deleted("live", ageDays: 29),
                                            deleted("noat", ageDays: nil)]]
        XCTAssertEqual(ids(DocPrune.applied(doc, now: now)), ["live", "noat"])
    }

    /// الصف اللي مالوش وقت حذف لسه بيتحسب في آخر ٢٠٠، ومابيتشالش حتى لو السلة مليانة.
    func testARowWithNoDeleteTimeCountsInTheTwoHundred() {
        var rows = (0..<205).map { deleted("t\($0)", ageDays: Double(205 - $0) / 24) }
        rows.append(deleted("noat", ageDays: nil))
        let out = DocPrune.applied(["trash": rows], now: now)
        let kept = ids(out)
        XCTAssertEqual(kept.count, DocPrune.trashKeep)
        XCTAssertEqual(kept.last ?? "", "noat", "الصف بلا وقت حذف بيفضل آخر واحد زي ما هو في المستند")
    }

    // MARK: - الحذف بيدخل السلة

    /// صف السلة اللي الحذف بيكتبه: النوع والاسم ووقت الحذف، والصف كامل جواه.
    func testADeletedPurchaseEntersTheTrashWithItsWholeRow() {
        let entry = PurchaseTrash.entry(buy(id: "b1"), at: now, id: "t1")
        XCTAssertEqual(entry["kind"] as? String, "buy")
        XCTAssertEqual(entry["label"] as? String, "أرز")
        XCTAssertEqual(entry["at"] as? Double, now)
        let payload = (entry["row"] as? [String: Any]) ?? [:]
        XCTAssertEqual(payload["id"] as? String, "b1")
        XCTAssertEqual(payload["item"] as? String, "أرز", "الصنف بيفضل في السلة")
        XCTAssertEqual(payload["cu"] as? String, "محمود", "والمورد")
        XCTAssertEqual(payload["ph"] as? [String], ["ph1"], "والصور")
    }

    /// مشتريات بلا صنف لسه ليها اسم في السلة.
    func testAPurchaseWithNoItemNameStillHasALabel() {
        var row = buy(id: "b1")
        row["item"] = "  "
        XCTAssertEqual(PurchaseTrash.label(row), "مشتريات")
    }

    // MARK: - الرجوع من السلة

    /// الشراء بيرجع بصوره وبكل حقوله، وعلامة المسح بتتشال — حتى لو الصف في المستند بقى أثر ناقص.
    func testTheRestoredPurchaseComesBackWithItsPhotos() {
        var live = buy(id: "b1")
        live["del"] = now - 3 * day
        let tombstone = DocPrune.tombstone(live)
        XCTAssertNil(tombstone["ph"], "الأثر الناقص في المستند مالوش صور")

        let back = PurchaseTrash.returned(buy(id: "b1"), into: [tombstone])
        XCTAssertEqual(back?.count, 1)
        XCTAssertEqual(back?.first?["ph"] as? [String], ["ph1"], "الشراء بيرجع بصوره داخل المهلة")
        XCTAssertEqual(back?.first?["item"] as? String, "أرز")
        XCTAssertNil(back?.first?["del"], "بيرجع حي: علامة المسح بتتشال")
    }

    /// صف مش موجود في جدول المشتريات خلاص بيرجع مكانه، مش بيضيع.
    func testARestoredPurchaseIsPutBackWhenTheRegisterNoLongerHasIt() {
        let back = PurchaseTrash.returned(buy(id: "b9"), into: [])
        XCTAssertEqual(back?.count, 1)
        XCTAssertEqual(back?.first?["id"] as? String, "b9")
    }

    /// صف مالوش نسخة أو مالوش معرّف بيترفض بالاسم، والمستند مايتغيّرش — قبل أي مسح من السلة.
    func testARestoreThatCannotCarryTheRowIsRefusedBeforeAnyWipe() {
        XCTAssertNil(PurchaseTrash.returned([:], into: []))
        XCTAssertNotNil(PurchaseTrash.refusal([:]), "الرفض بيتقال، مش سكوت")

        var noID = buy(id: "b1")
        noID.removeValue(forKey: "id")
        XCTAssertNil(PurchaseTrash.returned(noID, into: []))
        XCTAssertNotNil(PurchaseTrash.refusal(noID))

        XCTAssertNil(PurchaseTrash.refusal(buy(id: "b1")), "الصف المقروء مابيترفضش")
    }

    // MARK: - صور الفواتير بتستنى

    /// صورة مشتريات لسه في السلة جوه المهلة مابتتمسحش.
    func testAPhotoInsideTheTrashWindowIsHeldBack() {
        let doc: [String: Any] = ["trash": [deleted("t1", ageDays: 3, photos: ["ph1"])]]
        XCTAssertEqual(PurchaseTrash.heldPhotos(doc, now: now), Set(["ph1"]))
    }

    /// وبعد ما المهلة تخلص مابتتحجزش: السيرفر يمسحها عادي.
    func testAPhotoAfterTheTrashWindowIsNotHeld() {
        let doc: [String: Any] = ["trash": [deleted("t1", ageDays: 31, photos: ["ph1"])]]
        XCTAssertTrue(PurchaseTrash.heldPhotos(doc, now: now).isEmpty)
    }

    /// صف بلا وقت حذف بيمسك صوره: مانعرفش نقول إن المهلة عدّت.
    func testARowWithNoDeleteTimeKeepsItsPhotosHeld() {
        let doc: [String: Any] = ["trash": [deleted("t1", ageDays: nil, photos: ["ph1"])]]
        XCTAssertEqual(PurchaseTrash.heldPhotos(doc, now: now), Set(["ph1"]))
    }

    /// صورة مهلة السلة خلصت عليها بقت مسموحة للمسح — بس بعد ما الحفظ ينجح.
    func testAPhotoIsReleasedOnlyAfterTheTrashWindow() {
        let inside: [String: Any] = ["trash": [deleted("t1", ageDays: 3, photos: ["ph1"])]]
        let outside: [String: Any] = ["trash": [deleted("t2", ageDays: 31, photos: ["ph2"])]]
        XCTAssertTrue(PurchaseTrash.expiredPhotos(inside, now: now).isEmpty)
        XCTAssertEqual(PurchaseTrash.expiredPhotos(outside, now: now), Set(["ph2"]))
    }

    /// صف بلا وقت حذف مابيسمحش بمسح صوره أبدًا: مانعرفش إن المهلة عدّت.
    func testARowWithNoDeleteTimeNeverReleasesItsPhotos() {
        let doc: [String: Any] = ["trash": [deleted("t1", ageDays: nil, photos: ["ph1"])]]
        XCTAssertTrue(PurchaseTrash.expiredPhotos(doc, now: now).isEmpty)
    }

    /// الحجز بيخص المشتريات بس: صف وجبة في السلة مابيمسكش صور فاتورة.
    func testOnlyPurchaseRowsHoldPhotos() {
        var row = deleted("t1", ageDays: 3, photos: ["ph1"])
        row["kind"] = "meal"
        XCTAssertTrue(PurchaseTrash.heldPhotos(["trash": [row]], now: now).isEmpty)
    }

    /// الحجز بيقرا الصور من الصف اللي في السلة، واللي مالهاش معرّف مابتتحسبش.
    func testAnEmptyPhotoIDIsNotHeld() {
        let doc: [String: Any] = ["trash": [deleted("t1", ageDays: 3, photos: ["ph1", ""])]]
        XCTAssertEqual(PurchaseTrash.heldPhotos(doc, now: now), Set(["ph1"]))
    }
}
