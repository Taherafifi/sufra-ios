import XCTest
@testable import Sufra

/// الربط برقم الضابط، مش بالاسم (قرار طاهر، ٢٠ ديسمبر).
///
/// The link lives on the membership as `officer_ref`; the name on the account is display only. The
/// engine used to fall back to the name, so a corrected name or a repeated one landed a man on
/// another man's account — and money moved against the wrong row.
final class OfficerLinkTests: XCTestCase {

    private func doc(names: [String: String]) throws -> BattalionData {
        let rows = names.map { "{\"id\":\"\($0.key)\",\"name\":\"\($0.value)\"}" }.joined(separator: ",")
        return try JSONDecoder().decode(BattalionData.self,
                                        from: Data("{\"officers\":[\(rows)]}".utf8))
    }

    private func member(ref: String?, name: String?) -> Member {
        Member(role: "officer", displayName: name, battalionID: "b1", battalionName: "الكتيبة ١",
               officerRef: ref, status: "active")
    }

    func testTheNumberOnTheMembershipIsTheLink() throws {
        let d = try doc(names: ["o1": "محمود", "o2": "أحمد"])
        XCTAssertEqual(OfficerEngine.officerID(d, member: member(ref: "o1", name: "أحمد")), "o1")
    }

    func testANameAloneIsNotALink() throws {
        let d = try doc(names: ["o1": "محمود"])
        XCTAssertNil(OfficerEngine.officerID(d, member: member(ref: nil, name: "محمود")),
                     "الاسم لوحده مابيربطش — التخمين بيدفع لراجل غلط")
        XCTAssertNil(OfficerEngine.officerID(d, member: member(ref: "", name: "محمود")))
    }

    func testRenamingTheOfficerDoesNotBreakTheLink() throws {
        let before = try doc(names: ["o1": "محمود"])
        let after = try doc(names: ["o1": "محمود عبد الله"])
        XCTAssertEqual(OfficerEngine.officerID(before, member: member(ref: "o1", name: "محمود")), "o1")
        XCTAssertEqual(OfficerEngine.officerID(after, member: member(ref: "o1", name: "محمود")), "o1")
    }

    /// اسمين زي بعض في الكتيبة: الرقم هو اللي بيفرّق، ومفيش رقم = مفيش ربط حتى لو الاسم مطابق.
    func testTwoOfficersWithOneNameAreToldApartByTheirNumbers() throws {
        let d = try doc(names: ["o1": "محمود", "o2": "محمود"])
        XCTAssertEqual(OfficerEngine.officerID(d, member: member(ref: "o2", name: "محمود")), "o2",
                       "الاسم متكرر — الرقم هو اللي بيحدد صاحب الحساب")
        XCTAssertNil(OfficerEngine.officerID(d, member: member(ref: nil, name: "محمود")),
                     "اسم متكرر من غير رقم مابيربطش على أول واحد في القايمة")
    }

    func testANumberThatPointsAtNobodyIsNotALink() throws {
        let d = try doc(names: ["o1": "محمود"])
        XCTAssertNil(OfficerEngine.officerID(d, member: member(ref: "o9", name: "محمود")),
                     "رقم مش موجود في الكتيبة مابيربطش بصاحبه بالاسم")
    }

    func testNoMemberIsNoLink() throws {
        let d = try doc(names: ["o1": "محمود"])
        XCTAssertNil(OfficerEngine.officerID(d, member: nil))
    }
}
