import XCTest
@testable import Sufra

/// المراقبة: the checks the web app runs by itself. Each fixture below triggers
/// one of them; the wording is the web app's own.
final class MonitorEngineTests: XCTestCase {

    private let today = "2026-12-15"

    private func doc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    private func ids(_ doc: BattalionData) -> [String] {
        MonitorEngine.findings(doc, today: today).map { $0.id }
    }

    func testCleanDocumentHasNoFindings() throws {
        let d = try doc("""
        {"per":3,"perStart":"2026-12-15",
         "officers":[{"id":"o1","name":"محمود","ph":"0100","req":100,"dep":100}],
         "deps":[{"o":"o1","a":100,"cash":true,"folded":false,"d":"2026-12-02"}],
         "meals":[{"id":"m1","date":"2026-12-15","t":"l","name":"غدا","total":300,"eaters":["o1"],
                   "ings":[{"n":"لحمة","s":"b","q":2,"p":150}]}]}
        """)
        XCTAssertEqual(ids(d), [])
        XCTAssertEqual(MonitorEngine.headline(MonitorEngine.findings(d, today: today)),
                       "مفيش حاجة محتاجة انتباهك.")
    }

    /// A man who ate and has nothing recorded against his name is named: his consumption and the
    /// fee that was never recorded, one finding for him. He is also inside the shortfall total, which
    /// is the whole shortfall on the roll: his own line says who he is, that line says what it all
    /// comes to. He decided that; before, he was deliberately left out of the total, and that is what
    /// made المراقبة disagree with الضباط.
    func testEatingWithNoRecordedFeeIsNamed() throws {
        let d = try doc("""
        {"per":3,"perStart":"2026-12-15",
         "officers":[{"id":"o1","name":"محمود","ph":"0100","req":100}],
         "meals":[{"id":"m1","date":"2026-12-15","t":"l","name":"غدا","total":100,"eaters":["o1"],
                   "ings":[{"n":"لحمة","s":"b","q":1,"p":100}]}]}
        """)
        let findings = MonitorEngine.findings(d, today: today)
        let hit = try XCTUnwrap(findings.first { $0.id == "depnone:o1" })
        XCTAssertEqual(hit.severity, "warn")
        XCTAssertTrue(hit.title.contains("محمود"), hit.title)
        XCTAssertTrue(hit.why.contains("100"), "his consumption and the fee are named: \(hit.why)")
        let short = try XCTUnwrap(findings.first { $0.id == "depshort" },
                                  "and the shortfall total counts him")
        XCTAssertTrue(short.title.contains("100"), short.title)
    }

    /// A man who has eaten nothing is still named while his أساسي is unpaid: الضباط has always called
    /// him «ناقص ١٠٠» from the day he is on the roll, and المراقبة saying nothing made the two screens
    /// disagree about the same man and the same 100. His line does not claim he ate.
    func testAManWithNothingRecordedIsNamedBeforeHeEats() throws {
        let d = try doc("""
        {"per":3,"perStart":"2026-12-15",
         "officers":[{"id":"o1","name":"محمود","ph":"0100","req":100}]}
        """)
        let findings = MonitorEngine.findings(d, today: today)
        let named = try XCTUnwrap(findings.first { $0.id == "depnone:o1" })
        XCTAssertFalse(named.title.contains("أكل"), "he has eaten nothing: " + named.title)
        XCTAssertTrue(named.why.contains("100"), named.why)
        XCTAssertNotNil(findings.first { $0.id == "depshort" }, "and he is in the shortfall total")
    }

    /// A man who owes no fee at all raises nothing: the finding is about money that is required.
    func testAManWithNoFeeOwedRaisesNoShortfall() throws {
        let d = try doc("""
        {"per":3,"perStart":"2026-12-15",
         "officers":[{"id":"o1","name":"محمود","ph":"0100","req":0}]}
        """)
        let findings = MonitorEngine.findings(d, today: today)
        XCTAssertNil(findings.first { $0.id.hasPrefix("depnone:") }, "nothing is required of him")
        XCTAssertNil(findings.first { $0.id == "depshort" }, "and nothing is short")
    }

    /// More than one cylinder in the period, in the web app's words and with the money in it.
    func testMoreThanOneCylinderInThePeriodIsWarned() throws {
        let d = try doc("""
        {"per":3,"perStart":"2026-12-15",
         "officers":[{"id":"o1","name":"محمود","ph":"0100","req":100,"dep":100}],
         "deps":[{"o":"o1","a":100,"cash":true,"folded":false,"d":"2026-12-02"}],
         "buys":[{"id":"g1","item":"غاز","unit":"أنبوبة","qty":1,"total":300,"paid":300,"k":"gas","p":3,"d":"2026-12-02"},
                 {"id":"g2","item":"غاز","unit":"أنبوبة","qty":1,"total":350,"paid":350,"k":"gas","p":3,"d":"2026-12-12"}]}
        """)
        let findings = MonitorEngine.findings(d, today: today)
        let hit = try XCTUnwrap(findings.first { $0.id == "cylinders" })
        XCTAssertEqual(hit.title, "أنبوبة غاز أكتر من مرة في الفترة: 2 أنبوبة (650 جنيه)")
        XCTAssertEqual(hit.fix, "راجع سجل الغاز قبل القفل.")
        XCTAssertEqual(hit.severity, "warn")

        let one = try doc("""
        {"per":3,"perStart":"2026-12-15",
         "officers":[{"id":"o1","name":"محمود","ph":"0100","req":100,"dep":100}],
         "deps":[{"o":"o1","a":100,"cash":true,"folded":false,"d":"2026-12-02"}],
         "buys":[{"id":"g1","item":"غاز","unit":"أنبوبة","qty":1,"total":300,"paid":300,"k":"gas","p":3,"d":"2026-12-02"}]}
        """)
        XCTAssertFalse(ids(one).contains("cylinders"))
    }

    func testMealTaggedToAClosedCylinder() throws {
        let d = try doc("""
        {"per":3,"perStart":"2026-12-15",
         "officers":[{"id":"o1","name":"محمود","ph":"0100","req":100,"dep":100}],
         "deps":[{"o":"o1","a":100,"cash":true,"folded":false,"d":"2026-12-02"}],
         "gasCylinders":[{"id":"c1","closed":true,"remainingCents":0}],
         "meals":[{"id":"m1","date":"2026-12-15","t":"l","name":"غدا","total":300,"eaters":["o1"],
                   "gasCylinder":"c1","ings":[{"n":"لحمة","s":"b","q":2,"p":150}]}]}
        """)
        let findings = MonitorEngine.findings(d, today: today)
        let tag = try XCTUnwrap(findings.first { $0.id == "tag:c1" })
        XCTAssertEqual(tag.severity, "bad")
        XCTAssertTrue(tag.title.contains("1 وجبة"))
        XCTAssertTrue(tag.why.contains("خلصت"))
        // by id, never by position: the order of the list is its own rule (testBadFindingsComeFirst)
        // and an assertion on index 0 here would be testing that instead of the tag
        XCTAssertEqual(findings.filter { $0.id == "tag:c1" }.count, 1,
                       "one finding for the cylinder, not one for every screen that shows it")
    }

    /// A cylinder marked closed while it still holds gas is flagged when the book loads: its
    /// value is in neither the gas balance nor المرحّل, and the two agree with each other while
    /// both are short.
    func testAClosedCylinderHoldingGasIsFlagged() throws {
        let d = try doc("""
        {"per":3,"perStart":"2026-12-15",
         "officers":[{"id":"o1","name":"محمود","ph":"0100","req":100,"dep":100}],
         "deps":[{"o":"o1","a":100,"cash":true,"folded":false,"d":"2026-12-02"}],
         "gasCylinders":[{"id":"c9","source":"b","costCents":35000,"remainingCents":12000,
                          "closed":true}]}
        """)
        let f = try XCTUnwrap(MonitorEngine.findings(d, today: today).first { $0.id == "closedgas:c9" })
        XCTAssertEqual(f.severity, "bad")
        XCTAssertTrue(f.title.contains("120"), f.title)
        XCTAssertTrue(f.why.contains("مش محسوب في المرحّل"), f.why)
        XCTAssertTrue(f.fix.contains("غاز الأنبوبة"), f.fix)
        XCTAssertEqual(f.place, "غاز الأنبوبة")
    }

    func testZeroMealsDuplicatesAndUnpricedIngredients() throws {
        let d = try doc("""
        {"per":3,"perStart":"2026-12-15",
         "officers":[{"id":"o1","name":"محمود","ph":"0100","req":100,"dep":100}],
         "deps":[{"o":"o1","a":100,"cash":true,"folded":false,"d":"2026-12-02"}],
         "meals":[
           {"id":"z1","date":"2026-12-15","t":"l","name":"وجبة","total":0,"eaters":["o1"]},
           {"id":"d1","date":"2026-12-14","t":"l","name":"غدا","total":300,"eaters":["o1"],
            "ings":[{"n":"لحمة","s":"b","q":2,"p":150}]},
           {"id":"d2","date":"2026-12-14","t":"l","name":"غدا","total":300,"eaters":["o1"],
            "ings":[{"n":"لحمة","s":"b","q":2,"p":150}]},
           {"id":"u1","date":"2026-12-13","t":"d","name":"عشا","total":0,"eaters":["o1"],
            "ings":[{"n":"جبنة","s":"b","q":1,"p":0}]}
         ]}
        """)
        let got = ids(d)
        XCTAssertTrue(got.contains("noprice0"))
        XCTAssertTrue(got.contains("dup"))
        XCTAssertTrue(got.contains("noprice"))
    }

    /// A supported meal or one built only from issued goods may legitimately cost
    /// zero, so it is not a finding.
    func testSupportedAndIssuedMealsAreNotFlagged() throws {
        let d = try doc("""
        {"per":3,"perStart":"2026-12-15",
         "officers":[{"id":"o1","name":"محمود","ph":"0100","req":100,"dep":100}],
         "deps":[{"o":"o1","a":100,"cash":true,"folded":false,"d":"2026-12-02"}],
         "meals":[
           {"id":"s1","date":"2026-12-15","t":"l","name":"مدعومة","total":0,"sub":true,"eaters":["o1"],
            "ings":[{"n":"لحمة","s":"b","q":2,"p":0}]},
           {"id":"i1","date":"2026-12-14","t":"l","name":"من الصرف","total":0,"eaters":["o1"],
            "ings":[{"n":"أرز","s":"i","q":3,"p":0}]}
         ]}
        """)
        XCTAssertFalse(ids(d).contains("noprice"))
    }

    func testOpenPeriodPhonesAndDeposits() throws {
        let d = try doc("""
        {"per":3,"perStart":"2026-12-05",
         "officers":[{"id":"o1","name":"محمود","ph":"","req":100,"dep":40},
                     {"id":"o2","name":"سيد","req":100,"dep":100}],
         "deps":[{"o":"o1","a":40,"cash":true,"folded":false,"d":"2026-12-02"},
                  {"o":"o2","a":100,"cash":true,"folded":false,"d":"2026-12-02"}]}
        """)
        let findings = MonitorEngine.findings(d, today: today)
        let got = findings.map { $0.id }
        XCTAssertTrue(got.contains("open"))
        let open = try XCTUnwrap(findings.first { $0.id == "open" })
        XCTAssertEqual(open.title, "الفترة مفتوحة من 10 يوم")
        XCTAssertTrue(got.contains("phone"))
        let phone = try XCTUnwrap(findings.first { $0.id == "phone" })
        // both officers in this fixture have no phone number
        XCTAssertEqual(phone.title, "ضابطين من غير رقم تليفون")
        XCTAssertTrue(got.contains("depshort"))
        let dep = try XCTUnwrap(findings.first { $0.id == "depshort" })
        XCTAssertTrue(dep.title.contains("60"))     // 100 required − 40 paid
        XCTAssertTrue(dep.title.contains("ضابط واحد"))
    }

    func testDepositShortIsRequiredMinusPaid() throws {
        let d = try doc("""
        {"per":3,"officers":[{"id":"o1","name":"محمود","req":100,"dep":40},
                             {"id":"o2","name":"سيد","req":100,"dep":120}],
         "deps":[{"o":"o1","a":40,"cash":true,"folded":false,"d":"2026-12-02"},
                  {"o":"o2","a":120,"cash":true,"folded":false,"d":"2026-12-02"}]}
        """)
        let o1 = try XCTUnwrap(d.officers.first { $0.id == "o1" })
        let o2 = try XCTUnwrap(d.officers.first { $0.id == "o2" })
        XCTAssertEqual(MonitorEngine.depositShort(d, o1), 60, accuracy: 0.01)
        XCTAssertEqual(MonitorEngine.depositShort(d, o2), 0, accuracy: 0.01)
    }

    func testBadFindingsComeFirst() throws {
        let d = try doc("""
        {"per":3,"perStart":"2026-12-14",
         "officers":[{"id":"o1","name":"محمود","ph":"","req":100,"dep":100}],
         "deps":[{"o":"o1","a":100,"cash":true,"folded":false,"d":"2026-12-02"}],
         "meals":[{"id":"z1","date":"2026-12-15","t":"l","name":"وجبة","total":0,"eaters":["o1"]}]}
        """)
        let findings = MonitorEngine.findings(d, today: today)
        XCTAssertEqual(findings.first?.severity, "bad")
        XCTAssertEqual(findings.last?.severity, "warn")
    }

    // MARK: a duplicated cylinder id (item 70)

    /// Two cylinders with one id used to trap the screen: `Dictionary(uniqueKeysWithValues:)`
    /// refuses a repeated key, so المراقبة crashed on a document it was meant to describe.
    func testADuplicatedCylinderIdIsAFindingNotACrash() throws {
        let d = try doc("""
        {"per":3,"perStart":"2026-12-15",
         "officers":[{"id":"o1","name":"محمود","ph":"0100","req":100,"dep":100}],
         "deps":[{"o":"o1","a":100,"cash":true,"folded":false,"d":"2026-12-02"}],
         "gasCylinders":[{"id":"cyl-1234","closed":false,"remainingCents":12000},
                         {"id":"cyl-1234","closed":true,"remainingCents":5000}]}
        """)
        let findings = MonitorEngine.findings(d, today: today)
        let hit = try XCTUnwrap(findings.first { $0.id == "cylid:cyl-1234" })
        XCTAssertEqual(findings.filter { $0.id == "cylid:cyl-1234" }.count, 1,
                       "one finding for the id, not one for every cylinder carrying it")
        XCTAssertEqual(hit.severity, "bad", "the gas balance counts both, so the money on screen is wrong")
        XCTAssertTrue(hit.title.contains("2"), hit.title)
        XCTAssertTrue(hit.title.contains("1234"), "the id is named by its last four, like the tag finding")
        XCTAssertTrue(hit.why.contains("رصيد الغاز"), hit.why)
        XCTAssertEqual(hit.place, "غاز الأنبوبة")
        XCTAssertNil(MonitorEngine.plans(d)["cylid:cyl-1234"], "advice only: no automatic delete or merge")
    }

    /// One finding per duplicated id: three of one id and two of another is two findings, not five.
    func testOneFindingPerDuplicatedId() throws {
        let d = try doc("""
        {"per":3,"perStart":"2026-12-15",
         "officers":[{"id":"o1","name":"محمود","ph":"0100","req":100,"dep":100}],
         "deps":[{"o":"o1","a":100,"cash":true,"folded":false,"d":"2026-12-02"}],
         "gasCylinders":[{"id":"a","closed":false,"remainingCents":100},
                         {"id":"a","closed":false,"remainingCents":100},
                         {"id":"a","closed":false,"remainingCents":100},
                         {"id":"b","closed":false,"remainingCents":100},
                         {"id":"b","closed":false,"remainingCents":100}]}
        """)
        let hits = MonitorEngine.findings(d, today: today).filter { $0.id.hasPrefix("cylid:") }
        XCTAssertEqual(hits.map { $0.id }, ["cylid:a", "cylid:b"])
    }

    /// A meal tagged to the duplicated id still says its own sentence, once: the new finding adds a
    /// row, it does not take the tag's place or repeat it.
    func testTheTagFindingSurvivesADuplicatedId() throws {
        let d = try doc("""
        {"per":3,"perStart":"2026-12-15",
         "officers":[{"id":"o1","name":"محمود","ph":"0100","req":100,"dep":100}],
         "deps":[{"o":"o1","a":100,"cash":true,"folded":false,"d":"2026-12-02"}],
         "gasCylinders":[{"id":"c1","closed":true,"remainingCents":0},
                         {"id":"c1","closed":false,"remainingCents":9000}],
         "meals":[{"id":"m1","date":"2026-12-15","t":"l","name":"غدا","total":300,"eaters":["o1"],
                   "gasCylinder":"c1","ings":[{"n":"لحمة","s":"b","q":2,"p":150}]}]}
        """)
        let findings = MonitorEngine.findings(d, today: today)
        XCTAssertEqual(findings.filter { $0.id == "tag:c1" }.count, 1)
        XCTAssertEqual(findings.filter { $0.id == "cylid:c1" }.count, 1)
    }

    /// A clean document says nothing new, and the same document read twice says the same thing in
    /// the same order: the cylinder that stands for an id is fixed, not a dictionary's order.
    func testACleanDocumentSaysNothingAndTheSameDocumentSaysItTwice() throws {
        let clean = try doc("""
        {"per":3,"perStart":"2026-12-15",
         "officers":[{"id":"o1","name":"محمود","ph":"0100","req":100,"dep":100}],
         "deps":[{"o":"o1","a":100,"cash":true,"folded":false,"d":"2026-12-02"}],
         "gasCylinders":[{"id":"x","closed":false,"remainingCents":100},
                         {"id":"y","closed":false,"remainingCents":100}]}
        """)
        XCTAssertTrue(MonitorEngine.findings(clean, today: today).filter { $0.id.hasPrefix("cylid:") }.isEmpty)

        let twice = try doc("""
        {"per":3,"perStart":"2026-12-15",
         "officers":[{"id":"o1","name":"محمود","ph":"0100","req":100,"dep":100}],
         "deps":[{"o":"o1","a":100,"cash":true,"folded":false,"d":"2026-12-02"}],
         "gasCylinders":[{"id":"d","closed":false,"remainingCents":100},
                         {"id":"d","closed":false,"remainingCents":100},
                         {"id":"e","closed":false,"remainingCents":100}]}
        """)
        XCTAssertEqual(MonitorEngine.findings(twice, today: today).map { $0.id },
                       MonitorEngine.findings(twice, today: today).map { $0.id })
    }
}
