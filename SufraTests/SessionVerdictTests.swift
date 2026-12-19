import XCTest
@testable import Sufra

/// الجلسة الميتة: a failure that says the session is over, and the failures that only look like it.
///
/// The officer's complaint: the request landed, the server deleted the account, the reply was lost,
/// and the app said «مفيش اتصال» and left him inside a dead session on the manager's screens with the
/// battalion's figures. The app could not tell the cases apart because the HTTP status was dropped on
/// the way out of `sendRaw`. Every case here is one of those cases.
final class SessionVerdictTests: XCTestCase {

    private func verdict(_ status: Int?, _ text: String?) -> SessionVerdict {
        SessionVerdict.of(status: status, serverText: text)
    }

    /// ٤٠١: the token is not accepted any more. There is nothing left to show.
    func testA401IsADeadSession() {
        XCTAssertEqual(verdict(401, nil), .dead)
        XCTAssertEqual(verdict(401, "JWT expired"), .dead)
        XCTAssertEqual(verdict(401, #"{"message":"invalid claim: missing sub claim"}"#), .dead)
    }

    /// GoTrue answers 403, not 401, when the account behind the token was deleted. This is the case
    /// that started it all: `delete_my_account` landed and the reply never came back.
    func testADeletedAccountIsADeadSessionEvenThoughItAnswers403() {
        XCTAssertEqual(verdict(403, "User from sub claim in JWT does not exist"), .dead)
        XCTAssertEqual(verdict(403, #"{"code":403,"error_code":"user_not_found"}"#), .dead)
        XCTAssertEqual(verdict(401, "user_not_found"), .dead)
    }

    /// A refused row is not a dead session. Signing a man out because a policy said no would hide a
    /// working account behind a sign-in form.
    func testARefusedRowIsNotADeadSession() {
        XCTAssertEqual(verdict(403, "new row violates row-level security policy"), .unknown)
        XCTAssertEqual(verdict(400, "permission denied for table members"), .unknown)
    }

    /// The build's own key is refused. No sign-in fixes that, and signing him out would leave him
    /// signed out of a working account on every build with a wrong key.
    func testAWrongAppKeyIsNotADeadSession() {
        XCTAssertEqual(verdict(401, "Invalid API key"), .misconfigured)
        XCTAssertEqual(verdict(401, "No API key found in request"), .misconfigured)
    }

    /// The server fell over, or is rate-limiting. The session is untouched.
    func testAServerFailureSaysNothingAboutTheSession() {
        XCTAssertEqual(verdict(500, "internal error"), .unknown)
        XCTAssertEqual(verdict(502, nil), .unknown)
        XCTAssertEqual(verdict(429, "too many requests"), .unknown)
        XCTAssertEqual(verdict(0, nil), .unknown)
    }

    /// No answer at all: the network, not the account.
    func testADroppedConnectionSaysNothingAboutTheSession() {
        XCTAssertEqual(verdict(nil, nil), .unknown)
        XCTAssertEqual(verdict(nil, "The Internet connection appears to be offline."), .unknown)
    }
}

/// السؤال بعد رد ضايع: whether the account is still there. The app asks the server once instead of
/// guessing, and this is what each answer is allowed to mean.
final class AccountProbeTests: XCTestCase {

    private func probe(_ status: Int?, _ text: String?) -> AccountProbe {
        AccountProbe.of(status: status, serverText: text)
    }

    func testAnAnsweredProbeMeansTheAccountIsStillThere() {
        XCTAssertEqual(probe(200, #"{"id":"8f14e45f","email":"a@b.c"}"#), .stillThere)
        XCTAssertEqual(probe(204, nil), .stillThere)
    }

    func testAnAccountThatIsNotThereIsGone() {
        XCTAssertEqual(probe(403, "User from sub claim in JWT does not exist"), .gone)
        XCTAssertEqual(probe(401, "user_not_found"), .gone)
    }

    /// An expired token answers 401 without saying the account is gone. Concluding «الحساب اتحذف»
    /// from that would tell a man his account is deleted while it is sitting there.
    func testAnExpiredTokenIsNotProofTheAccountIsGone() {
        XCTAssertEqual(probe(401, "JWT expired"), .unsure)
        XCTAssertEqual(probe(401, "invalid claim: missing sub claim"), .unsure)
        XCTAssertEqual(probe(401, "Invalid API key"), .unsure)
    }

    func testAServerFailureIsNotProofEither() {
        XCTAssertEqual(probe(500, "internal error"), .unsure)
        XCTAssertEqual(probe(503, nil), .unsure)
        XCTAssertEqual(probe(nil, nil), .unsure)
    }
}

/// The step that turns a refused answer into the error the app shows. It used to live in the tail of
/// `sendRaw` where nothing could reach it, and it dropped the status on the floor.
final class ApiFailureTests: XCTestCase {

    private func failure(_ status: Int, _ json: String) -> ApiError {
        ApiFailure.make(status: status, body: Data(json.utf8))
    }

    func testTheStatusRidesOnTheError() {
        let e = failure(401, #"{"message":"JWT expired"}"#)
        XCTAssertEqual(e.status, 401)
        XCTAssertEqual(e.message, "الجلسة انتهت. سجّل الدخول تاني.")
    }

    /// save_data_v2 answers with its own code, and a refusal that has to be named exactly cannot be
    /// read back out of a sentence.
    func testTheServersOwnWordsAreKept() {
        let e = failure(400, #"{"code":"PT409","message":"owner_has_members","details":null}"#)
        XCTAssertEqual(e.status, 400)
        XCTAssertEqual(e.code, "PT409")
        XCTAssertEqual(e.reason, "owner_has_members")
        XCTAssertEqual(e.serverText, "owner_has_members")
    }

    /// GoTrue puts the reason in `msg`, and the words that say the account is gone are in there.
    func testAGoTrueMsgIsReadEvenWhenThereIsNoMessageField() {
        let e = failure(403, #"{"code":403,"error_code":"user_not_found","msg":"User from sub claim in JWT does not exist"}"#)
        XCTAssertEqual(e.status, 403)
        XCTAssertEqual(e.code, "user_not_found")
        XCTAssertEqual(e.serverText, "User from sub claim in JWT does not exist")
        XCTAssertEqual(SessionVerdict.of(status: e.status, serverText: e.serverText), .dead)
    }

    func testAnEmptyBodyStillGetsASentence() {
        let e = failure(500, "")
        XCTAssertEqual(e.status, 500)
        XCTAssertFalse(e.message.isEmpty)
        XCTAssertNil(e.serverText)
        XCTAssertEqual(SessionVerdict.of(status: e.status, serverText: e.serverText), .unknown)
    }

    func testAnArabicServerMessageIsShownAsItIs() {
        let e = failure(400, #"{"message":"الكود انتهت صلاحيته"}"#)
        XCTAssertEqual(e.message, "الكود انتهت صلاحيته")
    }

    /// A connection that never answered has no status, and must not be read as one that did.
    func testAConnectionFailureHasNoStatus() {
        let e = ApiError(message: "مفيش اتصال بالإنترنت. جرّب تاني.")
        XCTAssertNil(e.status)
        XCTAssertNil(e.serverText)
        XCTAssertEqual(SessionVerdict.of(status: e.status, serverText: e.serverText), .unknown)
        XCTAssertEqual(AccountProbe.of(status: e.status, serverText: e.serverText), .unsure)
    }
}

/// المكان الواحد اللي بيقرر إن الفشل بيقفل الجلسة: كل نداء في التطبيق بيمرّ من `sendRaw`، فالقرار
/// واحد ومكانه واحد. والحالتين اللي القرار لازم يفرّقهم: كلمة سر غلط (مش جلسة ميتة) وتجديد توكن
/// ميت (جلسة ميتة).
final class SessionEndsTests: XCTestCase {

    private func ends(_ status: Int?, _ text: String?, _ path: String) -> Bool {
        SessionVerdict.endsSession(status: status, serverText: text, path: path)
    }

    /// Wrong password answers 401 on the sign-in. There is no session to end, and the form has to
    /// keep saying «الإيميل أو كلمة السر غلط».
    func testASignInIsNeverASessionEnding() {
        XCTAssertFalse(ends(401, "Invalid login credentials", "/auth/v1/token?grant_type=password"))
        XCTAssertFalse(ends(401, nil, "/auth/v1/token"))
        XCTAssertTrue(SessionVerdict.isSignIn("/auth/v1/token?grant_type=password"))
    }

    /// كل محاولات الدخول التانية زيها: التسجيل، كود الاسترجاع، الـOTP. ٤٠١ فيها معناه «المحاولة دي
    /// اترفضت»، مش «جلستك خلصت»، ومفيش جلسة أصلًا عشان تتقفل.
    func testTheOtherAuthAttemptsAreNotSessionEndingsEither() {
        XCTAssertFalse(ends(401, "signup disabled", "/auth/v1/signup"))
        XCTAssertFalse(ends(401, "otp expired", "/auth/v1/verify"))
        XCTAssertFalse(ends(401, "invalid otp", "/auth/v1/otp"))
        XCTAssertFalse(ends(401, nil, "/auth/v1/recover"))
        XCTAssertFalse(ends(401, nil, "/auth/v1/user"))
    }

    /// A dead refresh token is a session that cannot be brought back. It ends.
    func testADeadRefreshEndsTheSession() {
        XCTAssertTrue(ends(401, "Invalid Refresh Token: Refresh Token Not Found",
                           "/auth/v1/token?grant_type=refresh_token"))
        XCTAssertFalse(SessionVerdict.isSignIn("/auth/v1/token?grant_type=refresh_token"))
    }

    func testEveryOtherRequestEndsTheSessionOnADeadAnswer() {
        XCTAssertTrue(ends(401, nil, "/rest/v1/members?select=role&user_id=eq.u"))
        XCTAssertTrue(ends(403, "user_not_found", "/rest/v1/battalion_data?select=data,version"))
        XCTAssertTrue(ends(401, nil, "/rest/v1/rpc/send_message"))
        XCTAssertTrue(ends(401, nil, "/storage/v1/object/receipts/demo-battalion/ph1.jpg"))
    }

    /// The answers that say nothing about the session end nothing, wherever they come from.
    func testTheAnswersThatSayNothingAboutTheSessionEndNothing() {
        XCTAssertFalse(ends(500, "internal error", "/rest/v1/members"))
        XCTAssertFalse(ends(403, "row-level security", "/rest/v1/members"))
        XCTAssertFalse(ends(401, "Invalid API key", "/rest/v1/members"))
        XCTAssertFalse(ends(nil, nil, "/rest/v1/members"))
    }
}
