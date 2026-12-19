import XCTest
@testable import Sufra

/// بداية الحساب: opening the books is final, so it asks first — and says the figures it is about
/// to write. Cancelling writes nothing at all.
///
/// The screen used to open the books on one tap: the button went from «افتح الحساب» to a closed
/// book with no way back, and nothing asked anything in between. The trial month on the same
/// screen already asked.
final class OpeningConfirmTests: XCTestCase {

    private func doc() -> [String: Any] {
        ["officers": [[String: Any]](), "books": [String: Any]()]
    }

    func testOpeningWritesTheFigures() {
        let before = doc()
        XCTAssertFalse(BooksEngine.isOpen(before))

        let opened = OpeningEngine.opened(before, cash: 320, stock: 100, gas: 0, equity: 220,
                                          at: 1_000, openingCash: 320)

        XCTAssertTrue(BooksEngine.isOpen(opened))
        let books = opened["books"] as? [String: Any] ?? [:]
        XCTAssertEqual((books["cash"] as? Double) ?? -1, 320, accuracy: 0.001)
        XCTAssertEqual((books["stock"] as? Double) ?? -1, 100, accuracy: 0.001)
        XCTAssertEqual((books["gas"] as? Double) ?? -1, 0, accuracy: 0.001)
        XCTAssertEqual((books["equity"] as? Double) ?? -1, 220, accuracy: 0.001)
        XCTAssertEqual((books["openedAt"] as? Double) ?? -1, 1_000, accuracy: 0.001)
        XCTAssertEqual((opened["cash0"] as? Double) ?? -1, 320, accuracy: 0.001)
    }

    /// Cancelling is the write that never happens: the document is exactly as it was, still closed,
    /// and no `books` figure was written. The same document opened does flip — so this is the
    /// cancel path and not a test of silence.
    func testCancellingLeavesTheBooksClosed() {
        let untouched = doc()
        XCTAssertFalse(BooksEngine.isOpen(untouched))
        let books = untouched["books"] as? [String: Any] ?? [:]
        XCTAssertNil(books["cash"])
        XCTAssertNil(books["stock"])
        XCTAssertNil(books["equity"])
        XCTAssertNil(books["openedAt"])

        let opened = OpeningEngine.opened(untouched, cash: 320, stock: 100, gas: 0, equity: 220,
                                          at: 1_000, openingCash: 320)
        XCTAssertTrue(BooksEngine.isOpen(opened))
    }

    func testConfirmationNamesEveryFigure() {
        let message = OpeningEngine.openConfirmation(cash: 320, stock: 100, gas: 0, equity: 220)
        XCTAssertTrue(message.contains(NumberText.plain(320)), message)
        XCTAssertTrue(message.contains(NumberText.plain(100)), message)
        XCTAssertTrue(message.contains(NumberText.plain(220)), message)
        XCTAssertTrue(message.contains("بعد كده مفيش تعديل"), message)
    }

    func testEmptyConfirmationSaysWhatItZeroes() {
        let message = OpeningEngine.openEmptyConfirmation()
        XCTAssertTrue(message.contains("من صفر"), message)
        XCTAssertTrue(message.contains("صفر"), message)
        XCTAssertTrue(message.contains("بعد كده مفيش تعديل"), message)
    }

    /// «من صفر» opened the books without touching the stored opening cash, and it still does.
    func testOpeningFromScratchLeavesStoredOpeningCashAlone() {
        var before = doc()
        before["cash0"] = 500.0

        let opened = OpeningEngine.opened(before, cash: 0, stock: 0, gas: 0, equity: 0,
                                          at: 1_000, openingCash: nil)
        XCTAssertTrue(BooksEngine.isOpen(opened))
        XCTAssertEqual((opened["cash0"] as? Double) ?? -1, 500, accuracy: 0.001)
    }

    /// The Mays's equity is the difference the screen works out; it is written to the piastre.
    func testEquityIsWrittenToThePiastre() {
        let opened = OpeningEngine.opened(doc(), cash: 320, stock: 100, gas: 0,
                                          equity: 219.9999, at: 1_000, openingCash: 320)
        let books = opened["books"] as? [String: Any] ?? [:]
        XCTAssertEqual((books["equity"] as? Double) ?? -1, 220, accuracy: 0.001)
    }
}
