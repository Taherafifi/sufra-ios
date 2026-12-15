import Foundation
import Combine

struct Session: Codable {
    var access: String
    var refresh: String
    var uid: String
    var email: String
    var exp: Date

    var needsRefresh: Bool { exp.timeIntervalSinceNow < 60 }
}

struct ApiError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

@MainActor
final class AppModel: ObservableObject {
    @Published var session: Session?
    @Published var booted = false
    @Published var loading = false
    @Published var error: String?

    @Published var member: Member?
    @Published var stock = StockResult(lines: [], totalValue: 0)
    @Published var doc = BattalionData()
    @Published var today = ""

    @Published var version = 0
    @Published var lastLoaded: Date?

    private let base = Config.supabaseURL.absoluteString

    // MARK: boot

    func restore() async {
        if let data = Keychain.load(),
           let saved = try? JSONDecoder().decode(Session.self, from: data) {
            session = saved
            await loadInventory()
        }
        #if DEBUG
        // CI affordance: lets the screenshot run start from a real session when the
        // sign-in form itself is what is being screenshotted separately.
        if session == nil,
           let rt = ProcessInfo.processInfo.environment["SUFRA_REFRESH_TOKEN"], !rt.isEmpty {
            if let s = try? await refreshSession(refreshToken: rt) {
                session = s
                persist(s)
                await loadInventory()
            }
        }
        #endif
        booted = true
    }

    // MARK: auth

    func signIn(email: String, password: String, captcha: String?) async {
        loading = true
        error = nil
        defer { loading = false }

        var body: [String: Any] = ["email": email, "password": password]
        if let captcha, !captcha.isEmpty {
            body["gotrue_meta_security"] = ["captcha_token": captcha]
        }

        do {
            let data = try await send(
                path: "/auth/v1/token?grant_type=password",
                method: "POST",
                body: body,
                token: nil
            )
            let s = try parseSession(data, fallbackEmail: email)
            session = s
            persist(s)
            await loadInventory()
        } catch {
            self.error = (error as? ApiError)?.message ?? error.localizedDescription
        }
    }

    func signOut() {
        Keychain.clear()
        session = nil
        member = nil
        stock = StockResult(lines: [], totalValue: 0)
        error = nil
    }

    private func refreshSession(refreshToken: String) async throws -> Session {
        let data = try await send(
            path: "/auth/v1/token?grant_type=refresh_token",
            method: "POST",
            body: ["refresh_token": refreshToken],
            token: nil
        )
        return try parseSession(data, fallbackEmail: session?.email ?? "")
    }

    private func persist(_ s: Session) {
        if let data = try? JSONEncoder().encode(s) {
            Keychain.save(data)
        }
    }

    // MARK: data

    func loadInventory() async {
        guard var s = session else { return }
        loading = true
        error = nil
        defer { loading = false }
        do {
            if s.needsRefresh {
                s = try await refreshSession(refreshToken: s.refresh)
                session = s
                persist(s)
            }
            let memberData = try await send(
                path: "/rest/v1/members?select=role,display_name,officer_ref,battalion_id,battalions(name)&user_id=eq.\(s.uid)",
                method: "GET",
                body: nil,
                token: s.access
            )
            let rows = (try? JSONDecoder().decode([Member].self, from: memberData)) ?? []
            guard let m = rows.first else {
                throw ApiError(message: "الحساب ده مش مربوط بكتيبة.")
            }
            member = m

            let payloadData = try await send(
                path: "/rest/v1/battalion_data?select=data,version",
                method: "GET",
                body: nil,
                token: s.access
            )
            let payloads = (try? JSONDecoder().decode([BattalionPayload].self, from: payloadData)) ?? []
            let payload = payloads.first
            version = payload?.version ?? 0
            doc = payload?.data ?? BattalionData()
            stock = StockEngine.compute(doc)
            today = Self.dayString(Date())
            lastLoaded = Date()
        } catch {
            self.error = (error as? ApiError)?.message ?? error.localizedDescription
        }
    }

    // MARK: cash side

    var drawerCash: Double { FinanceEngine.cash(doc) }

    var todayLines: DayLines {
        FinanceEngine.dayLines(doc, today: today, day: today)
    }

    private static func dayString(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }

    // MARK: plumbing

    private func parseSession(_ data: Data, fallbackEmail: String) throws -> Session {
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let access = obj["access_token"] as? String,
              let refresh = obj["refresh_token"] as? String
        else {
            throw ApiError(message: "رد السيرفر مش مفهوم. جرّب تاني.")
        }
        let user = obj["user"] as? [String: Any]
        let uid = (user?["id"] as? String) ?? ""
        let email = (user?["email"] as? String) ?? fallbackEmail
        let expiresIn = (obj["expires_in"] as? Double) ?? 3600
        return Session(
            access: access,
            refresh: refresh,
            uid: uid,
            email: email,
            exp: Date().addingTimeInterval(expiresIn)
        )
    }

    private func send(
        path: String,
        method: String,
        body: [String: Any]?,
        token: String?
    ) async throws -> Data {
        guard let url = URL(string: base + path) else {
            throw ApiError(message: "عنوان السيرفر غلط.")
        }
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.setValue(Config.anonKey, forHTTPHeaderField: "apikey")
        req.setValue("Bearer \(token ?? Config.anonKey)", forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.timeoutInterval = 25
        if let body {
            req.httpBody = try? JSONSerialization.data(withJSONObject: body)
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: req)
        } catch {
            throw ApiError(message: "مفيش اتصال بالإنترنت. جرّب تاني.")
        }

        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        if code >= 400 {
            throw ApiError(message: Self.arabic(data))
        }
        return data
    }

    private static func arabic(_ data: Data) -> String {
        let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        let raw = (obj?["msg"] as? String)
            ?? (obj?["message"] as? String)
            ?? (obj?["error_description"] as? String)
            ?? "حصلت مشكلة مؤقتة. جرّب تاني بعد شوية."

        if raw.contains("Invalid login credentials") { return "الإيميل أو كلمة السر غلط" }
        if raw.contains("captcha") { return "التحقق من إنك مش روبوت لسه ما خلصش. استنى لحظة وجرّب تاني." }
        if raw.contains("Email not confirmed") { return "لازم تأكّد الإيميل الأول من الرسالة اللي وصلتلك." }
        if raw.contains("Invalid API key") { return "مشكلة في إعدادات الاتصال بالسيرفر." }
        if raw.contains("JWT") || raw.contains("token is expired") { return "الجلسة انتهت. سجّل الدخول تاني." }
        if raw.contains("User already registered") { return "الإيميل ده مسجّل قبل كده، سجّل دخول." }
        return raw
    }
}
