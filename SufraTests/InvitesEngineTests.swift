import XCTest
@testable import Sufra

/// الدعوات: how a code is read, what it has to look like, what the officer list says, and who may
/// be removed. The web app's own rules, tested without a server.
final class InvitesEngineTests: XCTestCase {

    /// A pasted code works whatever it looks like: Arabic digits become Latin, dashes and spaces
    /// go, and it is read as capitals.
    func testACodeIsReadWhateverItLooksLike() {
        XCTAssertEqual(InvitesEngine.normalise("abcd-efgh-1234"), "ABCDEFGH1234")
        XCTAssertEqual(InvitesEngine.normalise(" ABCD EFGH 1234 "), "ABCDEFGH1234")
        XCTAssertEqual(InvitesEngine.normalise("١٢٣٤٥٦٧٨٩٠AB"), "1234567890AB")
        XCTAssertEqual(InvitesEngine.normalise("abcd–efgh–١٢٣٤"), "ABCDEFGH1234",
                       "a long dash from a phone keyboard is not a character")
    }

    /// Twelve letters and digits, and the refusal says how many were written.
    func testACodeHasToBeTwelveCharacters() {
        XCTAssertNil(InvitesEngine.codeProblem("ABCD-EFGH-1234"))
        XCTAssertEqual(InvitesEngine.codeProblem("ABCD"),
                       "الكود لازم يكون ١٢ حرف ورقم، والمكتوب 4. اتأكد منه (تقدر تلصقه بدل ما تكتبه)")
        XCTAssertNotNil(InvitesEngine.codeProblem("ABCDEFGH12345"))
    }

    /// It is shown to him in groups of four, the way the web app prints it.
    func testACodeIsShownInGroupsOfFour() {
        XCTAssertEqual(InvitesEngine.display("abcdefgh1234"), "ABCD-EFGH-1234")
        XCTAssertEqual(InvitesEngine.display("ABCD-EFGH-1234"), "ABCD-EFGH-1234")
    }

    /// What the manager's list says about one officer.
    func testTheOfficerListSaysRegisteredInvitedOrNeither() throws {
        XCTAssertEqual(InvitesEngine.officerState(registered: true, invite: nil), "✓ مسجّل بالتطبيق")
        let invite = try JSONDecoder().decode(Invite.self, from: Data("""
        {"code":"abcdefgh1234","kind":"officer","officer_ref":"o1","display_name":"محمود"}
        """.utf8))
        XCTAssertEqual(InvitesEngine.officerState(registered: false, invite: invite), "ABCD-EFGH-1234")
        XCTAssertEqual(InvitesEngine.officerState(registered: false, invite: nil), "لسه ما اتدعاش")
        XCTAssertEqual(invite.officerRef, "o1")
    }

    /// The owner is never removed, and a member tied to an officer goes through that officer's
    /// departure first so his money is settled.
    func testWhoCannotBeRemoved() {
        XCTAssertEqual(InvitesEngine.dischargeProblem(actor: "owner", role: "owner",
                                                      linkedOfficer: false, found: true),
                       Authority.ownerUntouchable)
        XCTAssertEqual(InvitesEngine.dischargeProblem(actor: "owner", role: "officer",
                                                      linkedOfficer: true, found: true),
                       "العضو ده مربوط بضابط في الميس. سجّل إنه مشي من شاشة الضباط الأول، عشان حسابه يتقفل صح، وبعدها افصله من هنا.")
        XCTAssertNil(InvitesEngine.dischargeProblem(actor: "owner", role: "deputy",
                                                    linkedOfficer: false, found: true),
                     "a deputy with no officer row can be removed by the owner")
        XCTAssertEqual(InvitesEngine.dischargeProblem(actor: "deputy", role: "owner",
                                                      linkedOfficer: false, found: true),
                       Authority.ownerUntouchable,
                       "and the deputy cannot touch the owner, money row or not")
        XCTAssertEqual(InvitesEngine.dischargeQuestion("سيد"), "فصل سيد من الكتيبة؟")
    }

    /// بند ٢٤٠: قراءة قايمة الأعضاء لما تفشل مش معناها «مفيش عضو»، ومش معناها «مفيش سبب يمنع».
    /// السيناريو: السيرفر بيرجع فشل في قراءة الأعضاء، والمسؤول داس «فصل» على نائب. قبل الإصلاح
    /// الدور بيبقى فاضي والربط بيبقى false، فالفحص بيرجّع nil والنداء بيمشي. المطلوب: رفض برسالة،
    /// و«قايمة فاضية» مش نفس الحالة دي.
    func testAMemberTheRosterDidNotFindIsNeverRemoved() {
        XCTAssertEqual(InvitesEngine.dischargeProblem(actor: "owner", role: "",
                                                      linkedOfficer: false, found: false),
                       InvitesEngine.rosterMissing,
                       "a failed read must refuse, not fall through as an empty role")
        XCTAssertNotNil(InvitesEngine.dischargeProblem(actor: "owner", role: "deputy",
                                                       linkedOfficer: false, found: false),
                        "even a role that would otherwise be removable is refused when nobody read it")
        XCTAssertNil(InvitesEngine.dischargeProblem(actor: "owner", role: "deputy",
                                                    linkedOfficer: false, found: true),
                     "the same member read from the list is removable")
        XCTAssertTrue(InvitesEngine.memberNotFound.contains("مش في قايمة الكتيبة"))
    }

    /// الرفض من السيرفر لازم يوصل عربي. `forbidden` كانت بتوصل للمستخدم كلمة إنجليزي خام، وده
    /// عيب في حد ذاته بغض النظر عن سببه — ومحدش كان قادر يمسكه في اختبار لأن الدالة كانت private
    /// جوه `AppModelInvites`.
    func testARefusalNeverReachesTheScreenAsARawKey() {
        let forbidden = InvitesEngine.teamMessage("{\"message\":\"forbidden\"}")
        XCTAssertFalse(forbidden.lowercased().contains("forbidden"),
                       "the raw key reached the screen: \(forbidden)")
        XCTAssertTrue(forbidden.contains("مش مسموح"))
        for key in ["not_manager", "not_owner", "expired"] {
            XCTAssertFalse(InvitesEngine.teamMessage(key).contains(key),
                           "\(key) reached the screen as it is")
        }
    }

    /// بند ٧٧: إلغاء كود أو دعوة بيسأل الأول.
    /// السيناريو: المسؤول داس «إلغاء» على دعوة نائب بالغلط. قبل الإصلاح النداء كان بيروح على طول
    /// والكود بيتلغي، ومفيش رجوع. المطلوب: سؤال بيقول إيه اللي هيتلغي، وإن الإلغاء ما بيرجعش.
    func testRevokingAsksBeforeItCancels() {
        XCTAssertEqual(InvitesEngine.revokeQuestion("الدعوة"), "تلغي الدعوة؟ الإلغاء ما بيرجعش.")
        XCTAssertTrue(InvitesEngine.revokeQuestion("كود الكتيبة").contains("كود الكتيبة"))
    }

    /// بند ٢٢٢: اسم النائب ما يتكررش، والمقارنة بعد التطبيع.
    /// السيناريو: المسؤول عمل دعوة نائب باسم «سيد» وبعدها كتب « سيد  » تاني (مسافة زيادة). قبل
    /// الإصلاح كان بيتعمل نائبين بنفس الاسم، والاسم هو اللي المسؤول بيدوّر بيه بعدين.
    func testADeputyNameIsWrittenOnce() {
        let taken = ["سيد", "Mahmoud Ali"]
        XCTAssertEqual(InvitesEngine.deputyNameProblem("سيد", taken: taken),
                       "فيه نائب بالاسم ده بالفعل. لو ده شخص تاني، زوّد حاجة تفرّقه.")
        XCTAssertNotNil(InvitesEngine.deputyNameProblem("  سيد  ", taken: taken),
                        "spaces around it do not make it a new name")
        XCTAssertNotNil(InvitesEngine.deputyNameProblem("mahmoud   ali", taken: taken),
                        "case and doubled spaces do not make it a new name")
        XCTAssertNil(InvitesEngine.deputyNameProblem("سيد فتحي", taken: taken))
        XCTAssertEqual(InvitesEngine.deputyNameProblem(" س ", taken: taken), "اكتب اسم النائب.")
    }

    /// The admin panel's three answers about a code.
    func testAnAdminCodeIsUsedOpenOrExpired() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        XCTAssertEqual(InvitesEngine.adminState(usedAt: "2026-12-01T00:00:00Z",
                                                expiresAt: "2026-12-20T00:00:00Z", now: now),
                       "مستخدم")
        XCTAssertEqual(InvitesEngine.adminState(usedAt: nil, expiresAt: "2027-06-01T00:00:00Z",
                                                now: now), "متاح")
        XCTAssertEqual(InvitesEngine.adminState(usedAt: nil, expiresAt: "2026-01-01T00:00:00Z",
                                                now: now), "منتهي")
        // ١٣٧ — كود من غير تاريخ انتهاء لسه شغال: السيرفر بيقبله، فالشاشة ماينفعش تقول «منتهي»
        XCTAssertEqual(InvitesEngine.adminState(usedAt: nil, expiresAt: nil, now: now), "متاح")
        XCTAssertEqual(InvitesEngine.adminState(usedAt: nil, expiresAt: "مش تاريخ", now: now), "متاح")
    }

    /// رفضات الربط برقم الضابط: المفتاح مابيوصلش للشاشة، والجملة بتقول يعمل إيه.
    func testTheOfficerLinkRefusalsAreSaidInArabic() {
        let taken = InvitesEngine.teamMessage("{\"message\":\"officer_taken:محمود\"}")
        XCTAssertFalse(taken.contains("officer_taken"), "مفتاح السيرفر مابيتطبعش على الشاشة")
        XCTAssertTrue(taken.contains("محمود"), "الاسم اللي السيرفر بعته بيتقال في الجملة")
        XCTAssertTrue(taken.contains("يتفصل"), "الجملة بتقول يعمل إيه: يفصل الحساب القديم الأول")

        // كل كود، والكلمة اللي لازم تكون في الجملة اللي بتظهر مكانه
        let cases: [(String, String)] = [
            ("officer_link_missing:officer", "مربوطة"),
            ("officer_not_in_battalion:o9", "قايمة ضباط"),
            ("invite_needs_officer_ref:deputy", "دعوة النائب"),
            ("battalion_invite_has_officer_ref", "دعوة الكتيبة"),
            ("deputy_has_officer_ref", "دعوة النائب"),
            ("officer_ref_duplicates:2", "أكتر من حساب"),
        ]
        for (key, mustSay) in cases {
            let line = InvitesEngine.teamMessage("{\"message\":\"" + key + "\"}")
            let raw = key.split(separator: ":").first.map(String.init) ?? key
            XCTAssertFalse(line.contains(raw), "المفتاح فضل في الجملة: " + line)
            XCTAssertTrue(line.contains(mustSay),
                          "الجملة مابتقولش «" + mustSay + "»: " + line)
        }
    }

    /// `officer_taken` بنفس المفتاح في سياقين: اللي بيصدر دعوة مش شغلته ينضم، واللي بينضم مش
    /// شغلته يفصل. والجملة بتفرّق بين دعوة نائب ودعوة ضابط، والحالة اللي من غير اسم مابتطبعش
    /// المفتاح خام.
    func testTheTakenNumberIsSaidDifferentlyToWhoIssuesAndWhoJoins() {
        let body = "{\"message\":\"officer_taken:محمود\"}"

        let joined = InvitesEngine.teamMessage(body, context: .join)
        XCTAssertTrue(joined.contains("انضم بالكود"), "سياق الانضمام: " + joined)
        XCTAssertTrue(joined.contains("محمود"), "الاسم بيتقال: " + joined)

        let deputy = InvitesEngine.teamMessage(body, context: .issue(kind: "deputy"))
        XCTAssertTrue(deputy.contains("دعوة نائب"), "سياق إصدار دعوة نائب: " + deputy)
        XCTAssertFalse(deputy.contains("انضم بالكود"),
                       "اللي بيصدر دعوة مايتقالهوش ينضم: " + deputy)
        XCTAssertTrue(deputy.contains("يتفصل"), "بتقول يعمل إيه: " + deputy)

        let officer = InvitesEngine.teamMessage(body, context: .issue(kind: "officer"))
        XCTAssertTrue(officer.contains("دعوة ضابط"), "سياق إصدار دعوة ضابط: " + officer)
        XCTAssertFalse(officer.contains("دعوة نائب"), "السياقين مابيتلخبطوش: " + officer)

        // من غير اسم ومن غير نقطتين: الجملة مفهومة والمفتاح مابيتطبعش
        for raw in ["{\"message\":\"officer_taken\"}", "{\"message\":\"officer_taken:\"}"] {
            for context: InvitesEngine.TeamContext in [.join, .issue(kind: "deputy"), .other] {
                let line = InvitesEngine.teamMessage(raw, context: context)
                XCTAssertFalse(line.contains("officer_taken"),
                               "المفتاح اتنشر على الشاشة: " + line)
                XCTAssertTrue(line.contains("يتفصل"), "الجملة مابتقولش يعمل إيه: " + line)
            }
        }
    }

    /// دعوة النائب مربوطة برقم ضابط من القايمة: مفيش إرسال بلا رقم، والرقم لازم يكون موجود.
    /// الداتابيز بترفض دعوة نائب بلا رقم، فالرفض هنا بيقول السبب قبل ما الطلب يروح.
    func testADeputyInviteNeedsAnOfficerFromTheRoll() {
        let ids = ["o1", "o2"]
        XCTAssertNil(InvitesEngine.deputyLinkProblem("o2", officerIDs: ids))
        XCTAssertEqual(InvitesEngine.deputyLinkProblem("", officerIDs: ids),
                       "اختار الضابط اللي النائب هيتربط بيه.")
        XCTAssertEqual(InvitesEngine.deputyLinkProblem("   ", officerIDs: ids),
                       "اختار الضابط اللي النائب هيتربط بيه.")
        XCTAssertEqual(InvitesEngine.deputyLinkProblem("o9", officerIDs: ids),
                       "الرقم ده مش في قايمة الضباط.")
        XCTAssertEqual(InvitesEngine.deputyLinkProblem("o1", officerIDs: []),
                       "الرقم ده مش في قايمة الضباط.",
                       "كتيبة مفيهاش ضباط: مفيش رقم يتربط بيه النائب")
    }

    /// سطر العضو: مربوط بأنهي ضابط، والرقم المكسور بيبان، واللي بلا رقم مالوش سطر.
    func testTheMemberRowNamesItsOfficerOrSaysTheLinkIsBroken() {
        XCTAssertEqual(InvitesEngine.linkedOfficerLabel("محمود", hasRef: true), "مربوط بضابط: محمود")
        XCTAssertEqual(InvitesEngine.linkedOfficerLabel(nil, hasRef: true),
                       "مربوط برقم مش في قايمة الضباط")
        XCTAssertNil(InvitesEngine.linkedOfficerLabel(nil, hasRef: false),
                     "عضو بلا رقم مالوش سطر — مش سطر فاضي")
    }

    /// سطر الدعوة بيقول الضابط، والدعوة القديمة اللي بلا رقم بتقول إنها بلا رقم.
    func testTheDeputyRowNamesItsOfficer() {
        XCTAssertEqual(InvitesEngine.deputyLinkLabel("محمود"), "مربوطة بضابط: محمود")
        XCTAssertEqual(InvitesEngine.deputyLinkLabel(nil),
                       "مش مربوطة بضابط — تتلغي وتتعمل من جديد")
        XCTAssertEqual(InvitesEngine.deputyLinkLabel(""),
                       "مش مربوطة بضابط — تتلغي وتتعمل من جديد")
    }

    func testTheRolesAreNamedTheWebAppsWay() {
        XCTAssertEqual(InvitesEngine.roleLabel("owner"), "مالك")
        XCTAssertEqual(InvitesEngine.roleLabel("deputy"), "نائب")
        XCTAssertEqual(InvitesEngine.roleLabel("officer"), "ضابط")
    }
}
