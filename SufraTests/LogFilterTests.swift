import XCTest
@testable import Sufra

/// ١٣٩ — «مفيش تعديلات للشخص ده» والفلتر مش على الشخص.
///
/// السيناريو (اتكتب قبل الكود): السجل كان بيتفلتر على التصنيف بس، وسطر الفراغ بيقول «الشخص ده»،
/// والمحرك فيه فلتر بالشخص جاهز ومش مستخدم. المطلوب: فلتر بالشخص على الشاشة، وسطر الفراغ يسمّي
/// الفلتر الشغال فعلًا.
final class LogFilterTests: XCTestCase {

    private func doc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    private var sample: String {
        """
        {"per":3,
         "officers":[{"id":"o1","name":"محمود","ph":"0100"}],
         "log":[{"t":1797300000000,"u":"طاهر","a":"تسجيل وجبة غدا"},
                {"t":1797303600000,"u":"محمود","a":"تحصيل ١٠٠ من محمود"}]}
        """
    }

    func testThePersonFilterNarrowsTheLog() throws {
        let d = try doc(sample)
        let all = LogEngine.days(d, today: Date(timeIntervalSince1970: 1_797_400_000))
        XCTAssertEqual(all.flatMap(\.entries).count, 2)

        let mine = LogEngine.days(d, author: "محمود", today: Date(timeIntervalSince1970: 1_797_400_000))
        let entries = mine.flatMap(\.entries)
        XCTAssertEqual(entries.count, 1)
        XCTAssertEqual(entries.first?.author, "محمود")
    }

    func testTheEmptyLineNamesTheFilterThatIsActuallyOn() {
        XCTAssertEqual(LogEngine.emptyLine(hasAny: false, author: nil, kindLabel: "الكل"),
                       "لسه مفيش تعديلات اتسجلت.")
        XCTAssertEqual(LogEngine.emptyLine(hasAny: true, author: nil, kindLabel: "وجبات"),
                       "مفيش تعديلات في تصنيف «وجبات».")
        XCTAssertEqual(LogEngine.emptyLine(hasAny: true, author: "طاهر", kindLabel: "الكل"),
                       "مفيش تعديلات لـ «طاهر».")
        XCTAssertEqual(LogEngine.emptyLine(hasAny: true, author: "طاهر", kindLabel: "وجبات"),
                       "مفيش تعديلات لـ «طاهر» في تصنيف «وجبات».")
        XCTAssertEqual(LogEngine.emptyLine(hasAny: true, author: nil, kindLabel: nil),
                       "مفيش تعديلات في الفلتر ده.")
        // the sentence the screen used to print about a person who was never filtered on
        for line in [LogEngine.emptyLine(hasAny: true, author: nil, kindLabel: "وجبات"),
                     LogEngine.emptyLine(hasAny: true, author: nil, kindLabel: nil)] {
            XCTAssertFalse(line.contains("للشخص ده"), line)
        }
    }
}
