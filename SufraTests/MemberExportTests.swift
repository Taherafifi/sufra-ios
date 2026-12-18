import XCTest
@testable import Sufra

/// تصدير بيانات العضو المفصول. أهم سؤال هنا مش التنسيق: **السطر ده بتاعه ولا بتاع حد تاني؟**
/// المستند مفتوح بالاسم مش بالهوية، فالنسبة الغلط بتخرّج بيانات راجل تاني ومش بترجع.
final class MemberExportTests: XCTestCase {

    private func line(_ officer: String, _ kind: String = "دفعة", amount: Double? = 100) -> MemberExport.RawLine {
        MemberExport.RawLine(date: "2026-12-01", kind: kind, amount: amount, note: "", officer: officer)
    }

    private func package(_ statement: [MemberExport.Line],
                         _ unconfirmed: [MemberExport.Line]) -> MemberExport.Package {
        MemberExport.Package(
            account: .init(name: "سيد", role: "ضابط", battalionName: "الكتيبة الأولى",
                           joinedAt: "2026-01-01", dischargedAt: "2026-12-19"),
            statement: statement,
            unconfirmed: unconfirmed,
            meals: .init(count: 12, share: 340.5),
            excluded: MemberExport.excludedNote)
    }

    /// الاسم الفريد: السطر بيتنسب له.
    func testAUniqueNameKeepsTheLine() {
        XCTAssertEqual(MemberExport.attribution(name: "سيد", amongOfficers: ["سيد", "محمد", "علي"]), .his)
    }

    /// الاسم المكرر: السطر بيروح «مش مؤكد» ومعاه سببه. مش بيتنسب ومش بيتشال.
    func testADuplicateNameGoesToTheUnconfirmedSectionWithItsReason() {
        let result = MemberExport.split([line("محمد")], amongOfficers: ["محمد", "محمد", "سيد"])
        XCTAssertTrue(result.statement.isEmpty, "a duplicated name must never be attributed")
        XCTAssertEqual(result.unconfirmed.count, 1)
        XCTAssertEqual(result.unconfirmed.first?.reason, MemberExport.duplicateNameReason)
    }

    /// اسم مش في المستند أصلًا: برضه مش مؤكد، وسبب تاني.
    func testAnUnknownNameIsNeverAttributed() {
        let result = MemberExport.split([line("حد تاني")], amongOfficers: ["سيد", "محمد"])
        XCTAssertTrue(result.statement.isEmpty)
        XCTAssertEqual(result.unconfirmed.first?.reason, MemberExport.unknownNameReason)
    }

    /// سطر من غير اسم: ما بيتنسبش لحد.
    func testALineWithNoNameIsNeverAttributed() {
        XCTAssertEqual(MemberExport.attribution(name: "", amongOfficers: [""]), 
                       .unconfirmed(MemberExport.emptyNameReason))
    }

    /// مسافات زيادة في الاسم ما تخلّيش السطر يتوه.
    func testSpacesAroundTheNameStillMatch() {
        XCTAssertEqual(MemberExport.attribution(name: "  سيد  ", amongOfficers: ["سيد"]), .his)
        XCTAssertEqual(MemberExport.attribution(name: "سيد  علي", amongOfficers: ["سيد علي"]), .his)
    }

    /// مفيش سطر بيضيع في الطريق: كل اللي دخل يا إما مؤكد يا إما في القسم التاني.
    func testNoLineIsEverDropped() {
        let lines = [line("سيد"), line("محمد"), line("مش معروف"), line("سيد")]
        let result = MemberExport.split(lines, amongOfficers: ["سيد", "محمد", "محمد"])
        XCTAssertEqual(result.statement.count + result.unconfirmed.count, lines.count)
        XCTAssertEqual(result.statement.count, 2)
        XCTAssertEqual(result.unconfirmed.count, 2)
    }

    /// كل سطر في قسم «مش مؤكد» معاه سببه — مش سبب واحد فوق القسم، لأن الملف ممكن يتقص أو يتنسخ
    /// جزء منه.
    func testEveryUnconfirmedLineCarriesItsOwnReason() {
        let result = MemberExport.split([line("محمد"), line("مش معروف")],
                                        amongOfficers: ["محمد", "محمد"])
        XCTAssertEqual(result.unconfirmed.count, 2)
        for row in result.unconfirmed {
            XCTAssertNotNil(row.reason)
            XCTAssertFalse(row.reason!.isEmpty)
        }
        XCTAssertEqual(result.unconfirmed[0].reason, MemberExport.duplicateNameReason)
        XCTAssertEqual(result.unconfirmed[1].reason, MemberExport.unknownNameReason)
    }

    /// المؤكد مالوش سبب، عشان ما يبقاش فيه سطر مؤكد ومكتوب جنبه «مش مؤكد».
    func testConfirmedLinesCarryNoReason() {
        let result = MemberExport.split([line("سيد")], amongOfficers: ["سيد"])
        XCTAssertNil(result.statement.first?.reason)
    }

    /// الملخص فيه: اسمه، كشفه، اللي مش مؤكد بسببه، واللي مش في الملف أصلًا.
    func testTheSummarySaysWhatIsInAndWhatIsNot() {
        let text = MemberExport.summary(package(
            [.init(date: "2026-12-01", kind: "دفعة", amount: 500, note: "", reason: nil)],
            [.init(date: "2026-12-02", kind: "عهدة", amount: 200, note: "",
                   reason: MemberExport.duplicateNameReason)]))
        XCTAssertTrue(text.contains("سيد"))
        XCTAssertTrue(text.contains("دفعة"))
        XCTAssertTrue(text.contains("مش مؤكد إنها ليك"))
        XCTAssertTrue(text.contains(MemberExport.duplicateNameReason))
        XCTAssertTrue(text.contains("بيانات الكتيبة"))
        XCTAssertTrue(text.contains("12 وجبة"))
    }

    /// ملف بحساب فاضي لسه ملف سليم: بيقول مفيش حركات، وبيقول اللي مش موجود.
    func testAnEmptyAccountStillProducesAReadableFile() {
        let text = MemberExport.summary(package([], []))
        XCTAssertTrue(text.contains("مفيش حركات مسجلة عليك"))
        XCTAssertTrue(text.contains("بيانات الكتيبة"))
    }

    /// الـJSON بيتقرا، ومفاتيحه زي ما هي، والسطور اللي مش مؤكدة معاها سببها.
    func testTheJSONIsReadableAndCarriesTheReasons() {
        let json = MemberExport.json(package(
            [.init(date: "2026-12-01", kind: "دفعة", amount: 500, note: "ملاحظة", reason: nil)],
            [.init(date: "2026-12-02", kind: "عهدة", amount: 200, note: "",
                   reason: MemberExport.duplicateNameReason)]))
        let data = json.data(using: .utf8)!
        let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        let object = root ?? [:]
        XCTAssertNotNil(object["account"])
        XCTAssertEqual((object["account_statement"] as? [[String: Any]])?.count, 1)
        let unsure = object["unconfirmed"] as? [[String: Any]]
        XCTAssertEqual(unsure?.count, 1)
        XCTAssertEqual(unsure?.first?["reason"] as? String, MemberExport.duplicateNameReason)
        XCTAssertEqual((object["meals"] as? [String: Any])?["count"] as? Int, 12)
        XCTAssertNotNil(object["excluded"])
    }

    /// سطر السجل بيتحوّل لوسم من عندنا، مش لنص السيرفر. الوسم فيه نوع العملية والتاريخ، ومفيهوش
    /// رقم ولا اسم حد تاني ولا حالة الكتيبة.
    func testALogLineBecomesOurOwnLabelNotTheServersText() {
        let entry = MemberExport.LogEntry(at: "2026-12-01", action: "عدّل وجبة بقيمة 1200 ج لسيد",
                                          officer: "سيد")
        let result = MemberExport.logLines([entry], amongOfficers: ["سيد", "محمد"])
        XCTAssertEqual(result.statement.count, 1)
        let line = result.statement[0]
        XCTAssertEqual(line.kind, "سجّلت أو عدّلت وجبة")
        XCTAssertNil(line.amount)
        XCTAssertFalse(line.kind.contains("1200"))
        XCTAssertFalse(line.kind.contains("سيد"))
    }

    /// عملية مش معروفة: ما بتتطبعش. التنقيح بالنص مش مضمون، فالسطر بيروح «مش مؤكد» بسببه.
    func testAnUnknownLogActionIsNeverPrinted() {
        let entry = MemberExport.LogEntry(at: "2026-12-01", action: "عمل حاجة غريبة 900",
                                          officer: "سيد")
        let result = MemberExport.logLines([entry], amongOfficers: ["سيد"])
        XCTAssertTrue(result.statement.isEmpty)
        XCTAssertEqual(result.unconfirmed.count, 1)
        XCTAssertEqual(result.unconfirmed[0].reason, MemberExport.battalionOnlyReason)
        XCTAssertFalse(result.unconfirmed[0].kind.contains("900"))
    }

    /// سطر سجل باسم مكرر: مش منسوب، وسببه هو سبب التكرار مش سبب الكتيبة.
    func testALogLineWithADuplicateNameIsNotAttributed() {
        let entry = MemberExport.LogEntry(at: "2026-12-01", action: "سجل مشترى", officer: "محمد")
        let result = MemberExport.logLines([entry], amongOfficers: ["محمد", "محمد"])
        XCTAssertTrue(result.statement.isEmpty)
        XCTAssertEqual(result.unconfirmed[0].reason, MemberExport.duplicateNameReason)
    }

    /// نفس البيانات تطلع نفس الملف بالحرف    /// نفس البيانات تطلع نفس الملف بالحرف — عشان لو حد قارن نسختين يعرف إنهم نفس الحاجة.
    func testTheSameAccountProducesTheSameFile() {
        let p = package([.init(date: "2026-12-01", kind: "دفعة", amount: 500, note: "", reason: nil)], [])
        XCTAssertEqual(MemberExport.json(p), MemberExport.json(p))
    }
}
