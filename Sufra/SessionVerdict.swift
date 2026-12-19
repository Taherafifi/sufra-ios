import Foundation

struct ApiError: LocalizedError {
    let message: String
    /// The server's own code and reason, when it gave one. save_data_v2 answers with PT409 /
    /// version_conflict and the rest, and a refusal that has to be named exactly cannot be read back
    /// out of a sentence.
    var code: String? = nil
    var reason: String? = nil
    /// The HTTP status, when the failure came back as an answer at all. Without it a 401 (the
    /// account is gone) and a 500 (the server fell over) were the same shape, and the app could only
    /// say «مفيش اتصال» to both. `SessionVerdict` reads it.
    var status: Int? = nil
    /// Whatever the server said, unprocessed: `message`, `msg` or `error_description`. The sentence
    /// shown to the officer is `message`; this is what the verdicts read, because the words that say
    /// the account is gone arrive in `msg`.
    var serverText: String? = nil
    var errorDescription: String? { message }
}

/// What a failed answer from the server says about the session itself.
///
/// The app kept one shape for every failure: a sentence. A 401 — the account is gone, or the token is
/// no longer accepted — arrived as the same `ApiError` as a 500 or a dropped connection, so the
/// screen said «مفيش اتصال» and the officer stayed signed in on a session the server had already
/// ended, with the battalion document still in memory. The status is what tells them apart, so the
/// status is carried on the error now, and read here, in one place.
enum SessionVerdict: Equatable {
    /// The answer says nothing about the session: the server failed, the network did, or a row was
    /// refused. The session stays, and the screen offers a retry.
    case unknown
    /// The session is over. Nothing it held may stay on the phone.
    case dead
    /// Not a session problem at all: this build's own key is refused, and no sign-in can fix that.
    /// Signing the officer out here would leave him signed out of a working account on every build
    /// with a wrong key.
    case misconfigured

    static func of(status: Int?, serverText: String?) -> SessionVerdict {
        let raw = serverText ?? ""
        if isAppKeyRefused(raw) { return .misconfigured }
        guard let status else { return .unknown }
        if status == 401 { return .dead }
        // GoTrue answers 403, not 401, when the account behind the token was deleted.
        if isUserNotFound(raw) { return .dead }
        return .unknown
    }
}

extension SessionVerdict {

    /// Whether a request is an auth attempt where a 401 means «this try was refused» and not «the
    /// session is over»: signing in with a wrong password, signing up, a recovery code, an OTP. There
    /// is no session to end on those, and the screen has to keep its own sentence — a man typing a
    /// wrong password must read «الإيميل أو كلمة السر غلط», not «الجلسة انتهت».
    ///
    /// The refresh grant is the exception and is **not** covered: a 401 there means the refresh token
    /// itself is dead, which is a session that has to end.
    static func isSignIn(_ path: String) -> Bool {
        guard path.hasPrefix("/auth/v1/") else { return false }
        return !path.contains("grant_type=refresh_token")
    }

    /// The whole rule in one place, so every request in the app ends a dead session the same way:
    /// the answer has to say the session is over, and the request must not be the sign-in.
    static func endsSession(status: Int?, serverText: String?, path: String) -> Bool {
        guard of(status: status, serverText: serverText) == .dead else { return false }
        return !isSignIn(path)
    }
}

/// Whether the account behind a session is still there — the one question worth asking after a
/// request whose reply never arrived.
///
/// A deletion that landed with its reply lost looks exactly like a deletion that failed. Assuming
/// failure keeps a dead session and tells him «جرّب تاني» for ever; assuming success when the
/// request never arrived tells him his account is gone when it is not. So the app asks, and this is
/// what the answer is allowed to mean.
enum AccountProbe: Equatable {
    case stillThere
    case gone
    /// The answer did not settle it — an expired token answers 401 without saying the account is
    /// gone, and a server that is down says nothing at all.
    case unsure

    static func of(status: Int?, serverText: String?) -> AccountProbe {
        if let status, (200..<300).contains(status) { return .stillThere }
        if isUserNotFound(serverText ?? "") { return .gone }
        return .unsure
    }
}

/// The words that say the account itself is not there, as opposed to a permission, a bad key or a
/// server having a bad day. Kept in one place because two verdicts read them.
private func isUserNotFound(_ raw: String) -> Bool {
    if raw.contains("user_not_found") { return true }
    if raw.contains("User not found") { return true }
    if raw.contains("User from sub claim in JWT does not exist") { return true }
    return false
}

private func isAppKeyRefused(_ raw: String) -> Bool {
    if raw.contains("Invalid API key") { return true }
    if raw.contains("No API key found") { return true }
    return false
}

/// One place that turns a refused HTTP answer into the error the app shows. It used to be the tail
/// of `sendRaw`, where nothing could reach it in a test, and where the status was computed and then
/// dropped on the floor.
enum ApiFailure {

    static func make(status: Int, body: Data) -> ApiError {
        let object = (try? JSONSerialization.jsonObject(with: body)) as? [String: Any]
        let text = (object?["message"] as? String)
            ?? (object?["msg"] as? String)
            ?? (object?["error_description"] as? String)
            ?? ""
        let refusal = (object?["code"] as? String) ?? (object?["error_code"] as? String) ?? ""
        return ApiError(message: sentence(text),
                        code: refusal.isEmpty ? nil : refusal,
                        reason: (object?["message"] as? String).flatMap { $0.isEmpty ? nil : $0 },
                        status: status,
                        serverText: text.isEmpty ? nil : text)
    }

    /// The sentence the officer reads. A refusal the app has no sentence for is still not left as
    /// the server's own words with nothing after them: he gets what happened, and the technical line
    /// to send on.
    static func sentence(_ raw: String) -> String {
        if raw.contains("Invalid login credentials") { return "الإيميل أو كلمة السر غلط" }
        if raw.contains("captcha") { return "التحقق من إنك مش روبوت لسه ما خلصش. استنى لحظة وجرّب تاني." }
        if raw.contains("Email not confirmed") { return "لازم تأكّد الإيميل الأول من الرسالة اللي وصلتلك." }
        if raw.contains("Invalid API key") { return "مشكلة في إعدادات الاتصال بالسيرفر." }
        if raw.contains("JWT") || raw.contains("token is expired") { return "الجلسة انتهت. سجّل الدخول تاني." }
        if raw.contains("User already registered") { return "الإيميل ده مسجّل قبل كده، سجّل دخول." }
        if raw.isEmpty { return "حصلت مشكلة مؤقتة. جرّب تاني بعد شوية." }
        if raw.range(of: "\\p{Arabic}", options: .regularExpression) == nil {
            return "السيرفر رفض الحفظ، والسبب مش معروف للبرنامج. الرسالة التقنية: " + raw
                + " — خد صورة من الشاشة دي وابعتها لمسؤول الميس."
        }
        return raw
    }
}

/// What the sign-in screen says when a session ends without the officer ending it.
enum SessionNote {
    /// The account is not there any more. Not «مفيش اتصال»: the phone is fine, the account is not.
    static let ended = "الجلسة انتهت والحساب مش موجود. سجّل الدخول تاني."
    /// A deletion whose reply was lost, and a probe that did not settle it. No claim either way.
    static let probeUnsure = "ما عرفناش نتأكد إن الحساب اتحذف. اقفل التطبيق وافتحه: لو دخلت يبقى الحساب موجود."
}
