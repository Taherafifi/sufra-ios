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

    /// عدد المطابقات هو اللي بيقرر: واحد = بتاعه، أكتر = مش مؤكد، صفر = مش معروف.
    func testTheServerMatchCountDecidesTheAttribution() {
        XCTAssertEqual(MemberExport.attribution(matchCount: 1), .his)
        XCTAssertEqual(MemberExport.attribution(matchCount: 2),
                       .unconfirmed(MemberExport.duplicateNameReason))
        XCTAssertEqual(MemberExport.attribution(matchCount: 0),
                       .unconfirmed(MemberExport.unknownNameReason))
    }

    private func response(matchCount: Int) -> MemberExport.Response {
        MemberExport.Response(
            account: .init(name: "سيد", role: "officer", battalion: "الكتيبة الأولى",
                           joined_at: "2026-01-01", discharged_at: "2026-12-19"),
            name_match_count: matchCount,
            document_lines: [.init(date: "2026-12-01", kind: "دفعة", amount: 500, note: "",
                                   officer: "سيد")],
            log_lines: [.init(at: "2026-12-02", label: "سجّلت مشترى")],
            payments: [.init(date: "2026-12-03", kind: "طلب سداد", amount: 300, note: "",
                             officer: "سيد")],
            settlements: [.init(date: "2026-12-19", kind: "تسوية", amount: 120, note: "",
                                officer: "سيد")],
            meals: .init(count: 12, share: 340.5))
    }

    /// الاسم فريد: كل حاجة بتتنسب له، واللي بالهوية على طول.
    func testAUniqueNameGetsEverything() {
        let package = MemberExport.assemble(response(matchCount: 1))
        XCTAssertEqual(package.account.name, "سيد")
        XCTAssertEqual(package.statement.count, 4, "دفعة + سطر سجل + طلب سداد + تسوية")
        XCTAssertTrue(package.unconfirmed.isEmpty)
        XCTAssertEqual(package.meals.count, 12)
    }

    /// الاسم مكرر: سطور المستند والسجل بتروح «مش مؤكد»، واللي بالهوية بيفضل له.
    func testADuplicateNameKeepsOnlyTheIdentityRows() {
        let package = MemberExport.assemble(response(matchCount: 2))
        XCTAssertEqual(package.statement.count, 2, "طلب السداد والتسوية بس")
        XCTAssertEqual(package.unconfirmed.count, 2, "سطر المستند وسطر السجل")
        for row in package.unconfirmed {
            XCTAssertEqual(row.reason, MemberExport.duplicateNameReason)
        }
    }

    /// مفيش مطابقة خالص: نفس الحكاية بسبب تاني.
    func testNoMatchingNameKeepsOnlyTheIdentityRows() {
        let package = MemberExport.assemble(response(matchCount: 0))
        XCTAssertEqual(package.statement.count, 2)
        XCTAssertEqual(package.unconfirmed.count, 2)
        for row in package.unconfirmed {
            XCTAssertEqual(row.reason, MemberExport.unknownNameReason)
        }
    }

    /// كتيبة واحدة: تتصدّر على طول. أكتر: يختار. ولا واحدة: مفيش حاجة.
    func testTheBattalionListDecidesWhetherToAsk() {
        let a = MemberExport.Battalion(battalion_id: "b1", name: "الأولى")
        let b = MemberExport.Battalion(battalion_id: "b2", name: "التانية")
        XCTAssertEqual(MemberExport.choice([]), .nothing)
        XCTAssertEqual(MemberExport.choice([a]), .one(a))
        XCTAssertEqual(MemberExport.choice([a, b]), .pick([a, b]))
    }

    /// كتيبة من غير اسم لسه بتتعرض باسم مفهوم، مش سطر فاضي.
    func testABattalionWithNoNameStillHasATitle() {
        XCTAssertEqual(MemberExport.Battalion(battalion_id: "b1", name: nil).title, "كتيبة")
        XCTAssertEqual(MemberExport.Battalion(battalion_id: "b1", name: "  ").title, "كتيبة")
        XCTAssertEqual(MemberExport.Battalion(battalion_id: "b1", name: "الأولى").title, "الأولى")
    }

    /// كتيبتين مختلفتين: كل واحدة بتطلع ملفها لوحدها، ومفيش سطر من التانية بيدخل فيها.
    func testTwoBattalionsNeverMixInOneFile() throws {
        let dir = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("export-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        var first = response(matchCount: 1)
        first = MemberExport.Response(account: first.account, name_match_count: 1,
                                      document_lines: first.document_lines,
                                      log_lines: first.log_lines,
                                      payments: first.payments, settlements: first.settlements,
                                      meals: first.meals)
        let second = MemberExport.Response(
            account: .init(name: "سيد", role: "officer", battalion: "التانية",
                           joined_at: nil, discharged_at: nil),
            name_match_count: 1, document_lines: [], log_lines: [],
            payments: [], settlements: [], meals: .init(count: 0, share: 0))

        let one = MemberExport.assemble(first)
        let two = MemberExport.assemble(second)
        XCTAssertEqual(one.account.battalionName, "الكتيبة الأولى")
        XCTAssertEqual(two.account.battalionName, "التانية")
        XCTAssertEqual(two.statement.count, 0, "التانية مالهاش سطور، وما خدتش سطور الأولى")

        let urlsOne = MemberExport.writeFiles(one, in: dir)
        let urlsTwo = MemberExport.writeFiles(two, in: dir)
        XCTAssertEqual(urlsOne.count, 2)
        XCTAssertEqual(urlsTwo.count, 2)
        let textTwo = try String(contentsOf: urlsTwo.first { $0.pathExtension == "txt" }!,
                                 encoding: .utf8)
        XCTAssertTrue(textTwo.contains("التانية"))
        XCTAssertFalse(textTwo.contains("الأولى"))
    }

    /// الملفين بيتكتبوا فعلًا، واللي بيرجع هو اللي على القرص.    /// الملفين بيتكتبوا فعلًا، واللي بيرجع هو اللي على القرص.
    func testTheTwoFilesAreActuallyWritten() throws {
        let dir = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("export-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        let urls = MemberExport.writeFiles(package([], []), in: dir)
        XCTAssertEqual(urls.count, 2)
        for url in urls {
            XCTAssertTrue(FileManager.default.fileExists(atPath: url.path), "missing \(url.lastPathComponent)")
            let text = try String(contentsOf: url, encoding: .utf8)
            XCTAssertFalse(text.isEmpty)
        }
        XCTAssertTrue(urls.contains { $0.lastPathComponent == "سيد-account.json" })
        XCTAssertTrue(urls.contains { $0.lastPathComponent == "سيد-account.txt" })
    }

    /// الاسم اللي فيه حروف مش مسموحة في مسار ملف ما بيكسرش المسار.
    func testTheFileNameSurvivesOddCharacters() {
        XCTAssertEqual(MemberExport.fileBaseName("سيد/علي"), "سيد-علي")
        XCTAssertEqual(MemberExport.fileBaseName("  سيد  "), "سيد")
        XCTAssertEqual(MemberExport.fileBaseName(""), "member")
        XCTAssertEqual(MemberExport.fileBaseName("///"), "member")
    }

    /// **الرد الحقيقي** بيتفكّ من JSON، مش مبني في الكود. الاختبارات التانية بتبني `Response` مباشرة،
    /// فمفتاح مكتوب غلط في `Decodable` ما كانش هيتكشف غير على الجهاز. الشكل ده هو اللي رجع من
    /// التجريبي.
    func testTheRealResponseShapeDecodes() throws {
        let json = """
        {
          "account": {"name": "محمد سيد", "role": "officer", "battalion": "الكتيبة الأولى",
                      "joined_at": null, "discharged_at": null},
          "name_match_count": 1,
          "document_lines": [
            {"date": "2026-12-01", "kind": "دفعة", "amount": 500, "note": "دفعة", "officer": "محمد سيد"}
          ],
          "log_lines": [{"at": "2026-12-01", "label": "سجّلت مشترى"}],
          "payments": [{"date": "2026-12-03", "kind": "طلب سداد", "amount": 300, "note": ""}],
          "settlements": [{"date": "", "kind": "تسوية", "amount": 120, "note": "الاسم: محمد سيد"}],
          "meals": {"count": 1, "share": 100}
        }
        """
        let response = try JSONDecoder().decode(MemberExport.Response.self,
                                                from: Data(json.utf8))
        XCTAssertEqual(response.name_match_count, 1)
        XCTAssertEqual(response.account?.name, "محمد سيد")
        XCTAssertEqual(response.document_lines?.count, 1)
        XCTAssertEqual(response.log_lines?.first?.label, "سجّلت مشترى")
        XCTAssertEqual(response.meals?.count, 1)

        let package = MemberExport.assemble(response)
        XCTAssertEqual(package.statement.count, 4, "دفعة + سجل + سداد + تسوية")
        XCTAssertTrue(package.unconfirmed.isEmpty)
    }

    /// رد فاضي (أو السيرفر رجّع شكل ناقص) لسه بيطلع ملف سليم، مش crash.    /// رد فاضي (أو السيرفر رجّع شكل ناقص) لسه بيطلع ملف سليم، مش crash.
    func testAnEmptyResponseStillProducesAPackage() {
        let package = MemberExport.assemble(MemberExport.Response(
            account: nil, name_match_count: nil, document_lines: nil, log_lines: nil,
            payments: nil, settlements: nil, meals: nil))
        XCTAssertTrue(package.statement.isEmpty)
        XCTAssertTrue(package.unconfirmed.isEmpty)
        XCTAssertEqual(package.meals.count, 0)
        XCTAssertFalse(MemberExport.summary(package).isEmpty)
    }

    /// السجل بييجي بوسم جاهز من الدالة، ومفيش نص خام في الشكل أصلًا.
    func testTheLogLineArrivesWithALabelAndNoRawText() {
        let package = MemberExport.assemble(MemberExport.Response(
            account: .init(name: "سيد", role: "officer", battalion: "الكتيبة الأولى",
                           joined_at: nil, discharged_at: nil),
            name_match_count: 1, document_lines: [],
            log_lines: [.init(at: "2026-12-01", label: "سجّلت مشترى")],
            payments: [], settlements: [], meals: .init(count: 0, share: 0)))
        XCTAssertEqual(package.statement.count, 1)
        XCTAssertEqual(package.statement[0].kind, "سجّلت مشترى")
        XCTAssertNil(package.statement[0].amount)
    }

    /// وسم فاضي: العملية مش معروفة، فالسطر بيروح «مش مؤكد» بسببه بدل ما يتشال أو يتطبع.
    func testALogLineWithNoLabelGoesToTheUnconfirmedSection() {
        let package = MemberExport.assemble(MemberExport.Response(
            account: .init(name: "سيد", role: "officer", battalion: "الكتيبة الأولى",
                           joined_at: nil, discharged_at: nil),
            name_match_count: 1, document_lines: [],
            log_lines: [.init(at: "2026-12-01", label: nil)],
            payments: [], settlements: [], meals: .init(count: 0, share: 0)))
        XCTAssertTrue(package.statement.isEmpty)
        XCTAssertEqual(package.unconfirmed.count, 1)
        XCTAssertEqual(package.unconfirmed[0].reason, MemberExport.battalionOnlyReason)
        XCTAssertEqual(package.unconfirmed[0].date, "2026-12-01")
    }

    /// سطر سجل باسم مكرر: مش منسوب، وسببه سبب التكرار مش سبب الكتيبة.
    func testALogLineWithADuplicateNameIsNotAttributed() {
        let package = MemberExport.assemble(MemberExport.Response(
            account: .init(name: "محمد", role: "officer", battalion: "الكتيبة الأولى",
                           joined_at: nil, discharged_at: nil),
            name_match_count: 2, document_lines: [],
            log_lines: [.init(at: "2026-12-01", label: "سجّلت مشترى")],
            payments: [], settlements: [], meals: .init(count: 0, share: 0)))
        XCTAssertTrue(package.statement.isEmpty)
        XCTAssertEqual(package.unconfirmed[0].reason, MemberExport.duplicateNameReason)
    }

    /// نفس البيانات تطلع نفس الملف بالحرف    /// نفس البيانات تطلع نفس الملف بالحرف — عشان لو حد قارن نسختين يعرف إنهم نفس الحاجة.
    func testTheSameAccountProducesTheSameFile() {
        let p = package([.init(date: "2026-12-01", kind: "دفعة", amount: 500, note: "", reason: nil)], [])
        XCTAssertEqual(MemberExport.json(p), MemberExport.json(p))
    }
}
