import XCTest
@testable import Sufra

/// بند ٢٣٩: بناء القراءة-بس ما يكتبش على الكتيبة الحقيقية من أي باب.
/// السيناريو: بناء تحقق مسجّل دخول على كتيبة حقيقية. `save_data_v2` كانت متقفلة، لكن `submit_payment`
/// و`send_message` و`create_invite` و`discharge_member` كانت بتعدّي، فالحفظ مقفول والكتابة مفتوحة
/// من أبواب تانية. المطلوب: أي نداء بيغيّر الكتيبة أو عضويتها أو فلوسها يترفض في التطبيق، والقراءة
/// واللي بيخص صاحب الحساب يفضلوا شغالين.
final class WriteGateTests: XCTestCase {

    func testReadsAlwaysPass() {
        XCTAssertTrue(WriteGate.allows(path: "/rest/v1/members?select=user_id", method: "GET", mayWrite: false))
        for name in ["recover_key", "code_kind", "is_admin", "admin_codes"] {
            XCTAssertTrue(WriteGate.allows(path: "/rest/v1/rpc/" + name, method: "POST", mayWrite: false),
                          name + " is a POST that only reads")
        }
    }

    /// الدخول وتغيير الإيميل مش كتابة على الكتيبة، ولازم يشتغلوا على أي بناء.
    func testTheAuthPathsAlwaysPass() {
        XCTAssertTrue(WriteGate.allows(path: "/auth/v1/token?grant_type=password", method: "POST", mayWrite: false))
        XCTAssertTrue(WriteGate.allows(path: "/auth/v1/user", method: "PUT", mayWrite: false))
    }

    /// اللي بيخص صاحب الحساب: ينضم، يسجّل كتيبة، يظبّط سؤال الأمان، يحذف حسابه.
    func testAccountLevelCallsPass() {
        for name in ["join_with_code", "register_battalion", "set_security_key", "delete_my_account",
                     "redeem_recovery_code"] {
            XCTAssertTrue(WriteGate.allows(path: "/rest/v1/rpc/" + name, method: "POST", mayWrite: false),
                          name + " belongs to the account, not to the battalion")
        }
    }

    /// استرجاع حسابك مش كتابة على مستند الكتيبة: لازم يشتغل حتى في بناء القراءة-بس.
    func testRecoveringYourOwnAccountIsNotABattalionWrite() {
        XCTAssertTrue(WriteGate.allows(path: "/rest/v1/rpc/redeem_recovery_code",
                                       method: "POST", mayWrite: false))
    }

    /// واللي بيغيّر الكتيبة أو فلوسها أو عضويتها: مرفوض.
    /// التصدير قراءة وإن كان POST: بيطلّع بيانات صاحب الحساب ومابيكتبش. في بناء للقراءة بس لازم
    /// يشتغل، وإلا عضو مفصول ما يقدرش ينزّل حاجة.
    func testTheExportCallsAreReadsNotWrites() {
        XCTAssertTrue(WriteGate.allows(path: "/rest/v1/rpc/my_export", method: "POST",
                                       mayWrite: false))
        XCTAssertTrue(WriteGate.allows(path: "/rest/v1/rpc/my_export_battalions", method: "POST",
                                       mayWrite: false))
    }

    func testBattalionWritesAreRefused() {
        for name in ["save_data_v2", "submit_payment", "decide_payment", "cancel_payment",
                     "send_message", "mark_read", "create_invite", "revoke_invite",
                     "discharge_member", "admin_new_code", "admin_revoke_code"] {
            XCTAssertFalse(WriteGate.allows(path: "/rest/v1/rpc/" + name, method: "POST", mayWrite: false),
                           name + " changes the battalion and must be refused")
        }
        XCTAssertFalse(WriteGate.allows(path: "/rest/v1/rpc/set_muted", method: "POST", mayWrite: false))
        XCTAssertFalse(WriteGate.allows(path: "/storage/v1/object/receipts/x/1.jpg",
                                        method: "POST", mayWrite: false),
                       "a photo written into the battalion's bucket is a battalion write")
    }

    /// وبناء مسموح له بالكتابة: كل حاجة بتعدّي.
    func testEverythingPassesWhenTheBuildMayWrite() {
        XCTAssertTrue(WriteGate.allows(path: "/rest/v1/rpc/save_data_v2", method: "POST", mayWrite: true))
        XCTAssertTrue(WriteGate.allows(path: "/rest/v1/rpc/submit_payment", method: "POST", mayWrite: true))
    }
}
