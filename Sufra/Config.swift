import Foundation

/// Values come from the web app (app-sync.js) so both clients talk to the same
/// Supabase project. The anon key is the public client key, same one the web app ships.
enum Config {
    static let supabaseURL = URL(string: "https://rooooavlrrlveuznoxul.supabase.co")!
    static let anonKey = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InJvb29vYXZscnJsdmV1em5veHVsIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTM0Mzg3NjIsImV4cCI6MjEwOTAxNDc2Mn0.-5Bs8gOGcnAZXYHCzl7THEjUs28GKreBWkMuXTjORWI"
    static let turnstileSiteKey = "0x4AAAAAAGto3E2owLjbp49J"
    /// Page origin the Turnstile widget must be rendered from: the web app's own
    /// origin is on the sitekey's allowlist. See CaptchaView.
    static let captchaOrigin = URL(string: "https://sufra-mis.pages.dev/")!
    /// CAPTCHA protection is off on the project (Supabase has one project-wide
    /// toggle, it cannot be scoped to sign-up only). Sign-in is fully native.
    static let captchaRequired = false
    /// Wrong-password lockout, done in the app because Supabase has no per-account
    /// lockout setting.
    static let maxFailedAttempts = 5
    static let lockoutMinutes = 15

    // MARK: - where this build may write

    /// The app talks to the same Supabase project as the live web app, so a signed-in owner
    /// lands on the real battalion document with real officers and real money in it. While
    /// the native app is still being checked, a build may only write to one named test
    /// battalion; everything else is read-only and the screens say so.
    ///
    /// SUFRA_TEST_BATTALION       the battalion id this build may write to
    /// SUFRA_ALLOW_PRODUCTION_WRITES=1  turns the guard off, for when he wants the real one
    /// The environment is read first and the app's own Info.plist is the fallback. The plist is
    /// what travels to the phone — an environment variable set on the build machine does not —
    /// but the plist in the repo carries an explicit false, and reading it first made the
    /// documented switch dead: setting the variable changed nothing. So the order is env, then
    /// plist, and a Codemagic build writes the value into the packaged app with PlistBuddy.
    static let testBattalion: String = {
        let plist = (Bundle.main.object(forInfoDictionaryKey: "SufraTestBattalion") as? String) ?? ""
        let env = ProcessInfo.processInfo.environment["SUFRA_TEST_BATTALION"] ?? ""
        let value = plist.isEmpty ? env : plist
        return value.trimmingCharacters(in: .whitespaces)
    }()

    static let productionWritesAllowed: Bool = {
        let env = ProcessInfo.processInfo.environment["SUFRA_ALLOW_PRODUCTION_WRITES"] ?? ""
        if !env.isEmpty {
            let text = env.lowercased()
            return text == "1" || text == "yes" || text == "true"
        }
        if let plist = Bundle.main.object(forInfoDictionaryKey: "SufraAllowProductionWrites") as? Bool {
            return plist
        }
        if let text = Bundle.main.object(forInfoDictionaryKey: "SufraAllowProductionWrites") as? String {
            return text == "1" || text.lowercased() == "yes" || text.lowercased() == "true"
        }
        return false
    }()

    /// ليه الكتابة مفتوحة أو مقفولة، مش مجرد نعم/لأ. الشاشة كانت بتقول «الكتابة مفتوحة للكتيبة
    /// الحقيقية» بمجرد ما العلم يبقى true، وده مش صح لما البناء مثبّت على كتيبة اختبار: العلم
    /// مفتوح، والكتيبة المثبّتة هي اللي بتحكم، فالكتيبة الحقيقية بتترفض والرسالة بتقول العكس.
    enum WriteMode: Equatable {
        /// كتيبة الديمو: مفيش سيرفر أصلاً
        case demo
        /// الكتابة مسموحة على الكتيبة دي
        case allowed
        /// البناء مثبّت على كتيبة اختبار، والكتيبة دي مش هي
        case pinnedToTestBattalion(String)
        /// مفيش علم، ومفيش كتيبة اختبار: قراءة بس
        case readOnly
    }

    static func writeMode(battalionID: String, testBattalion: String, productionAllowed: Bool) -> WriteMode {
        if battalionID.isEmpty { return .readOnly }
        if battalionID == "demo" || battalionID.hasPrefix("demo") { return .demo }
        if !testBattalion.isEmpty {
            return battalionID == testBattalion ? .allowed : .pinnedToTestBattalion(testBattalion)
        }
        return productionAllowed ? .allowed : .readOnly
    }

    static var currentWriteMode: WriteMode {
        writeMode(battalionID: currentBattalionID, testBattalion: testBattalion,
                  productionAllowed: productionWritesAllowed)
    }

    /// The in-app sample battalion never touches the server at all.
    static func mayWrite(battalionID: String) -> Bool {
        switch writeMode(battalionID: battalionID, testBattalion: testBattalion,
                         productionAllowed: productionWritesAllowed) {
        case .demo, .allowed: return true
        case .pinnedToTestBattalion, .readOnly: return false
        }
    }

    /// The battalion the screens are showing, kept here so the write mode can be read without a
    /// model: `AppModel` writes it on load and on entering the demo.
    static var currentBattalionID = ""

    /// What the banner says when a write is refused.
    static var readOnlyNote: String {
        if testBattalion.isEmpty {
            return "النسخة دي للقراءة بس: مفيش كتيبة اختبار محددة، والكتابة على بياناته الحقيقية متقفلة."
        }
        return "النسخة دي بتكتب على كتيبة الاختبار بس. أي كتيبة تانية للقراءة."
    }
}
