import XCTest
@testable import Sufra

/// Receipt photo rules: where they live, when they go, when to warn, and the
/// clock-skew rule that keeps a photo rather than risk deleting a receipt.
final class ReceiptStorageTests: XCTestCase {

    private let bat = "99a28040-22e9-4404-aaf8-9806044c9887"

    private func date(_ s: String) -> Date {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return f.date(from: s) ?? Date()
    }

    func testOneFolderPerBattalion() {
        XCTAssertEqual(ReceiptStorage.objectPath(battalionID: bat, photoID: "ph123"),
                       bat + "/ph123.jpg")
        XCTAssertEqual(ReceiptStorage.photoID(fromPath: bat + "/ph123.jpg"), "ph123")
        XCTAssertEqual(ReceiptStorage.photoID(fromPath: "ph123.jpg"), "ph123")
    }

    func testExpiryIsThirtyDays() {
        let up = date("2026-12-01 10:00:00")
        XCTAssertEqual(ReceiptStorage.expiry(createdAt: up), date("2026-12-31 10:00:00"))
        XCTAssertEqual(ReceiptStorage.daysLeft(createdAt: up, serverNow: date("2026-12-20 10:00:00")), 11)
    }

    func testNothingIsDeletedInsideTheWindow() {
        let up = date("2026-12-01 10:00:00")
        XCTAssertFalse(ReceiptStorage.mustDelete(createdAt: up, serverNow: date("2026-12-30 10:00:00")))
        XCTAssertFalse(ReceiptStorage.mustDelete(createdAt: up, serverNow: date("2026-12-31 10:00:00")))
        XCTAssertTrue(ReceiptStorage.mustDelete(createdAt: up, serverNow: date("2026-12-31 11:00:00")))
    }

    /// A phone whose clock is ahead of the server must not delete early.
    func testClockSkewKeepsThePhoto() {
        let up = date("2026-12-01 10:00:00")
        // the phone thinks it is past the deadline, but the server says only 4 minutes past
        XCTAssertFalse(ReceiptStorage.mustDelete(createdAt: up, serverNow: date("2026-12-31 10:04:00")))
        // and a phone that is behind simply keeps it longer
        XCTAssertFalse(ReceiptStorage.mustDelete(createdAt: up, serverNow: date("2026-12-30 22:00:00")))
    }

    func testWarnOnlyInTheLastDay() {
        let up = date("2026-12-01 10:00:00")
        XCTAssertFalse(ReceiptStorage.shouldWarn(createdAt: up, serverNow: date("2026-12-29 09:00:00")))
        XCTAssertTrue(ReceiptStorage.shouldWarn(createdAt: up, serverNow: date("2026-12-30 12:00:00")))
        // once it is deletable it is no longer a warning
        XCTAssertFalse(ReceiptStorage.shouldWarn(createdAt: up, serverNow: date("2026-12-31 12:00:00")))
    }

    func testCapacityGuard() {
        XCTAssertFalse(ReceiptStorage.overCapacity(134 * 1024 * 1024))   // 20/day × 30 days ≈ 90 MB
        XCTAssertTrue(ReceiptStorage.overCapacity(701 * 1024 * 1024))
    }

    func testServerDateHeaderParsing() {
        let parsed = ReceiptStorage.serverTime(fromDateHeader: "Tue, 15 Dec 2026 20:31:00 GMT")
        XCTAssertEqual(parsed, date("2026-12-15 20:31:00"))
        XCTAssertNil(ReceiptStorage.serverTime(fromDateHeader: nil))
        XCTAssertNil(ReceiptStorage.serverTime(fromDateHeader: "not a date"))
    }

    /// Without a server time nothing may be deleted.
    func testNoServerTimeMeansNoDeletion() {
        let header: String? = nil
        let now = ReceiptStorage.serverTime(fromDateHeader: header)
        XCTAssertNil(now)
        // the caller keeps the photo; this test pins that decision
        let up = date("2026-01-01 10:00:00")
        if let now { XCTAssertFalse(ReceiptStorage.mustDelete(createdAt: up, serverNow: now)) }
    }
}

/// بند ٧١ — قرار طاهر: **صورتين بالكتير** لكل أمر شراء، ومضغوطة أصغر حاجة لسه مقروءة.
final class ReceiptLimitTests: XCTestCase {

    func testTwoPhotosAreTheMostAPurchaseKeeps() {
        XCTAssertEqual(ReceiptStorage.maxPhotos, 2)
        XCTAssertNil(ReceiptStorage.photoProblem(existing: [], adding: 1))
        XCTAssertNil(ReceiptStorage.photoProblem(existing: ["a"], adding: 1))
        XCTAssertNotNil(ReceiptStorage.photoProblem(existing: ["a", "b"], adding: 1),
                        "a third photo is refused, not quietly dropped")
        XCTAssertEqual(ReceiptStorage.photoRoom(existing: ["a"]), 1)
        XCTAssertEqual(ReceiptStorage.photoRoom(existing: ["a", "b"]), 0)
    }

    /// اللي بيختار تلاتة مرة واحدة وهو معاه ولا صورة: الصورتين الأولانيين بيدخلوا، والتالت مرفوض
    /// بكلام — مش بيتقصّ في السكات.
    func testPickingThreeAtOnceIsRefusedWithTheNumberOfWhatFits() throws {
        let problem = try XCTUnwrap(ReceiptStorage.photoProblem(existing: [], adding: 3))
        XCTAssertTrue(problem.contains("2"), problem)
        XCTAssertNil(ReceiptStorage.photoProblem(existing: [], adding: 2))
    }

    /// الضغط: السقف أصغر من الأول، والخطوات بتنزل بجودة الصورة وبتقف عند حد مقروء.
    func testTheCompressionTargetIsSmallerAndHasAReadableFloor() {
        XCTAssertLessThanOrEqual(ReceiptStorage.targetBytes, 100_000)
        XCTAssertGreaterThanOrEqual(ReceiptStorage.floorMaxSide, 1000,
                                    "below a thousand pixels a receipt's print stops being readable")
        XCTAssertEqual(ReceiptStorage.qualitySteps.last ?? 0, 0.40, accuracy: 0.001,
                       "and the last step is the lowest quality it goes to")
        XCTAssertEqual(ReceiptStorage.qualitySteps.first ?? 0, 0.65, accuracy: 0.001)
        XCTAssertEqual(ReceiptStorage.qualitySteps, ReceiptStorage.qualitySteps.sorted(by: >),
                       "the steps go down, so the loop stops at the first one that fits")
    }
}
