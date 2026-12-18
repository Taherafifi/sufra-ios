import XCTest
@testable import Sufra

/// حفظ الدفتر: a field the movement type needs cannot be left blank.
///
/// It used to be written as «بدون اسم» — the entry went through, balanced and looking right, and
/// it landed on an account named for a person who does not exist. The officers' own balances did
/// not move, so nothing on any screen showed that a name was missing.
final class BooksRequiredFieldsTests: XCTestCase {

    private func input(officer: String = "", who: String = "", item: String = "",
                       amount: Double = 0, eaters: [String] = [], guests: Double = 0,
                       counted: Double = 0) -> BooksEngine.Input {
        BooksEngine.Input(officer: officer, who: who, item: item, amount: amount,
                          eaters: eaters, guests: guests, countedCash: counted)
    }

    /// Both sides of a movement, so «no nameless account» is asserted on the refused entry too and
    /// not only on the one that posts.
    private func accounts(_ built: BooksEngine.Built) -> [String] {
        (built.dr + built.cr).map { $0.account }
    }

    private let nameless = "بدون اسم"

    func testBlankOfficerIsRefused() {
        let bas = BooksEngine.build("bas", input(amount: 100))
        XCTAssertFalse(bas.ok)
        XCTAssertEqual(bas.error, "اختار الضابط")
        XCTAssertEqual(bas.debitTotal, 0, accuracy: 0.001)
        XCTAssertEqual(bas.creditTotal, 0, accuracy: 0.001)
        XCTAssertTrue(accounts(bas).isEmpty)
    }

    func testBlankSupplierIsRefused() {
        let credit = BooksEngine.build("buycr", input(item: "فراخ", amount: 400))
        XCTAssertFalse(credit.ok)
        XCTAssertEqual(credit.error, "اكتب المورد")

        let paid = BooksEngine.build("spay", input(amount: 150))
        XCTAssertFalse(paid.ok)
        XCTAssertEqual(paid.error, "اكتب المورد")
    }

    func testBlankItemIsRefused() {
        let waste = BooksEngine.build("waste", input(amount: 40))
        XCTAssertFalse(waste.ok)
        XCTAssertEqual(waste.error, "اكتب الصنف")

        let cashBuy = BooksEngine.build("buyc", input(amount: 300))
        XCTAssertFalse(cashBuy.ok)
        XCTAssertEqual(cashBuy.error, "اكتب الصنف")
    }

    func testBlankMealNameIsRefused() {
        let meal = BooksEngine.build("meal", input(amount: 100, eaters: ["أحمد"]))
        XCTAssertFalse(meal.ok)
        XCTAssertEqual(meal.error, "اكتب اسم الوجبة")
        XCTAssertTrue(accounts(meal).isEmpty)
    }

    /// A field holding only spaces is a blank field: it would post to «ضابط:   », an account that
    /// reads as a name and is not one.
    func testSpacesOnlyCountAsBlank() {
        let bas = BooksEngine.build("bas", input(officer: "   ", amount: 100))
        XCTAssertFalse(bas.ok)
        XCTAssertEqual(bas.error, "اختار الضابط")

        let custody = BooksEngine.build("cuout", input(who: "  ", amount: 500))
        XCTAssertFalse(custody.ok)
        XCTAssertEqual(custody.error, "اكتب الشخص")
    }

    /// The refusal is not silence: the same movement with the field filled posts, on the account
    /// named for the officer, and balances.
    func testFilledFieldsStillPost() {
        let bas = BooksEngine.build("bas", input(officer: "أحمد", amount: 100))
        XCTAssertTrue(bas.ok, bas.error)
        XCTAssertEqual(accounts(bas), ["ضابط:أحمد", "أساسي الميس"])
        XCTAssertEqual(bas.debitTotal, 100, accuracy: 0.001)
        XCTAssertEqual(bas.creditTotal, 100, accuracy: 0.001)
        XCTAssertTrue(bas.balanced)

        let credit = BooksEngine.build("buycr", input(who: "مورد الفراخ", item: "فراخ", amount: 400))
        XCTAssertTrue(credit.ok, credit.error)
        XCTAssertEqual(accounts(credit), ["بضاعة", "مورد:مورد الفراخ"])
        XCTAssertTrue(credit.balanced)
    }

    /// Nothing the screen can send writes an account called «بدون اسم» — not one of the four
    /// movements that need a name, and not the ones that do not need one either.
    func testNoNamelessAccountIsEverWritten() {
        let attempts: [(String, BooksEngine.Input)] = [
            ("bas", input(amount: 100)),
            ("buycr", input(item: "فراخ", amount: 400)),
            ("spay", input(amount: 150)),
            ("waste", input(amount: 40)),
            ("meal", input(amount: 100, eaters: ["أحمد"])),
            ("buyc", input(item: "أرز", amount: 300)),
            ("cuout", input(who: "عبدالوهاب", amount: 500)),
            ("gasbuy", input(amount: 300)),
            ("count", input(amount: 120, counted: 100))
        ]
        for (key, value) in attempts {
            let built = BooksEngine.build(key, value)
            XCTAssertFalse(accounts(built).contains { $0.contains(nameless) },
                           "«\(key)» كتب حساب «بدون اسم»")
        }
    }
}
