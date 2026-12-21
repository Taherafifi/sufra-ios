import Foundation

/// Getting an account, the way the web gate does it. Three ways in, and the same calls the web
/// makes for each: the password grant for an account that exists, Supabase's own signup for a new
/// one with the code carried as `batt_code`, then the battalion's own RPC to tie the account to a
/// battalion. Nothing here invents an endpoint the web does not already use.
enum SignUpOutcome {
    /// a session came back; the caller still has to spend the code
    case signedIn
    /// the address already had an account, so this is that account and not a new one. The code is
    /// deliberately NOT spent: the man asked for a new account, and quietly tying an older account
    /// to a battalion is how a signup ends up somewhere he did not choose.
    case signedInExisting(String)
    /// Supabase wants the address confirmed before it hands out a session
    case confirmEmail(String)
    case failed(String)
}

/// What the server says a code is.
///
/// The three live kinds are the ones the code screen acts on. The rest are answers that must not
/// move the screen forward and must not all read the same: a code nobody ever made, one that has
/// already opened an account, one past its date, and nothing typed at all are four different things
/// to be told. `unrecognised` is the server answering with something this build has no words for —
/// a future server must not be able to walk a spent code through by inventing an answer — and
/// `unreachable` is the question never getting an answer at all.
enum CodeKind: Equatable {
    case battalion
    case deputy
    case officer
    case unknown
    case used
    case expired
    case empty
    case unrecognised(String)
    case unreachable
}

extension AppModel {

    /// Asks the server what a code is, without spending it.
    func codeKind(_ raw: String) async -> CodeKind {
        let code = InvitesEngine.normalise(raw)
        // المحاولة السهلة بتتقفل هنا؛ الحد الحقيقي على السيرفر
        if CodeAttempts.lockedNow() { return .unrecognised(CodeAttempts.lockedNote) }
        guard let url = URL(string: SupabaseTarget.current.url.absoluteString + "/rest/v1/rpc/code_kind") else {
            return .unreachable
        }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue(SupabaseTarget.current.anonKey, forHTTPHeaderField: "apikey")
        req.setValue("Bearer " + SupabaseTarget.current.anonKey, forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.timeoutInterval = 20
        req.httpBody = try? JSONSerialization.data(withJSONObject: ["p_code": code])
        guard let (data, response) = try? await URLSession.shared.data(for: req),
              (response as? HTTPURLResponse)?.statusCode ?? 0 < 400
        else { return .unreachable }
        let text = (String(data: data, encoding: .utf8) ?? "")
            .trimmingCharacters(in: CharacterSet(charactersIn: "\" \n\r"))
        let kind = Self.codeKind(from: text)
        switch kind {
        case .unknown, .unrecognised: CodeAttempts.recordWrong()
        default: CodeAttempts.clear()
        }
        return kind
    }

    private static func codeKind(from text: String) -> CodeKind {
        switch text {
        case "battalion": return .battalion
        case "deputy": return .deputy
        case "officer": return .officer
        case "used": return .used
        case "expired": return .expired
        case "empty": return .empty
        // a server that has not learned the new words answers null for a code it does not know
        case "unknown", "", "null": return .unknown
        default: return .unrecognised(text)
        }
    }

    /// A new account with a code. Supabase's signup endpoint, the one the web posts to, with the
    /// code in the user's own metadata as `batt_code` — that is what the database reads when the
    /// account row is created.
    func signUp(email: String, password: String, code: String) async -> SignUpOutcome {
        let body: [String: Any] = [
            "email": email,
            "password": password,
            "data": ["batt_code": code]
        ]
        do {
            let (status, data) = try await post("/auth/v1/signup", body: body, token: nil)
            if status < 400 {
                if let s = try? parseSession(data, fallbackEmail: email) {
                    session = s
                    persist(s)
                    // The gate reads `memberState`, and a session with no answer from the member
                    // row is `.loading` — the spinner. Signing up used to return here with the
                    // state untouched, so a new account landed on «بنتأكد من حسابك في الكتيبة...»
                    // and stayed there. This asks, and settles the answer.
                    await loadInventory()
                    return .signedIn
                }
                return .confirmEmail(email)
            }
            let text = String(data: data, encoding: .utf8) ?? ""
            // the address is already registered: the web signs in with the same password instead
            if text.contains("already registered") {
                return await signInForSignUp(email: email, password: password)
            }
            if text.lowercased().contains("database error")
                || text.contains("battalion_code")
                || text.contains("unexpected_failure") {
                return .failed("الكود غلط")
            }
            return .failed(Self.signUpMessage(text))
        } catch {
            return .failed((error as? ApiError)?.message ?? "مفيش اتصال بالإنترنت. جرّب تاني.")
        }
    }

    /// The account exists already, so the password grant is the way in — the same fallback the web
    /// takes when signup answers «User already registered».
    private func signInForSignUp(email: String, password: String) async -> SignUpOutcome {
        do {
            let (status, data) = try await post("/auth/v1/token?grant_type=password",
                                                body: ["email": email, "password": password],
                                                token: nil)
            guard status < 400, let s = try? parseSession(data, fallbackEmail: email) else {
                return .failed(Self.signUpMessage(String(data: data, encoding: .utf8) ?? ""))
            }
            session = s
            persist(s)
            await loadInventory()
            return .signedInExisting(email)
        } catch {
            return .failed((error as? ApiError)?.message ?? "مفيش اتصال بالإنترنت. جرّب تاني.")
        }
    }

    /// Spends a battalion code: the account that just signed up becomes the battalion's owner.
    func registerBattalion(code: String, name: String, myName: String) async -> Bool {
        guard let s = session else { return false }
        error = nil
        do {
            let (status, data) = try await post("/rest/v1/rpc/register_battalion",
                                                body: ["p_code": code,
                                                       "p_name": name,
                                                       "p_my_name": myName],
                                                token: s.access)
            guard status < 400 else {
                error = Self.signUpMessage(String(data: data, encoding: .utf8) ?? "")
                return false
            }
        } catch {
            self.error = (error as? ApiError)?.message ?? "الكتيبة ما اتعملتش. جرّب تاني."
            return false
        }
        await reloadMember()
        return true
    }

    // MARK: plumbing

    private func post(_ path: String, body: [String: Any], token: String?) async throws -> (Int, Data) {
        guard let url = URL(string: SupabaseTarget.current.url.absoluteString + path) else {
            throw ApiError(message: "عنوان السيرفر غلط.")
        }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue(SupabaseTarget.current.anonKey, forHTTPHeaderField: "apikey")
        req.setValue("Bearer " + (token ?? SupabaseTarget.current.anonKey), forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.timeoutInterval = 30
        req.httpBody = try? JSONSerialization.data(withJSONObject: body)
        do {
            let (data, response) = try await URLSession.shared.data(for: req)
            return ((response as? HTTPURLResponse)?.statusCode ?? 0, data)
        } catch {
            throw ApiError(message: "مفيش اتصال بالإنترنت. جرّب تاني.")
        }
    }

    /// «نسيت كلمة السر»: the same call the web gate's fpw() makes, with the same words back. The
    /// emailed link points at the web app's own page, which already carries the reset screen; this
    /// app registers no URL scheme, so a link that came back into the app would open nothing.
    func sendPasswordReset(email address: String) async -> String? {
        let email = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !email.isEmpty else { return "اكتب الإيميل الأول وبعدها اضغط «نسيت كلمة السر»." }
        let back = "https://sufra-mis.pages.dev/"
        let encoded = back.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? back
        do {
            let (status, data) = try await post("/auth/v1/recover?redirect_to=" + encoded,
                                                body: ["email": email], token: nil)
            if status < 400 { return nil }
            return Self.signUpMessage(String(data: data, encoding: .utf8) ?? "")
        } catch {
            return (error as? ApiError)?.message ?? "مفيش اتصال بالإنترنت. جرّب تاني."
        }
    }

    /// The server's own words, turned into a sentence he can act on. Anything unrecognised is
    /// passed through rather than swallowed: a refusal he cannot read is worse than an English one.
    static func signUpMessage(_ raw: String) -> String {
        let text = raw.lowercased()
        if text.contains("invalid login credentials") || text.contains("invalid_grant") {
            return "الإيميل أو كلمة السر غلط."
        }
        if text.contains("email not confirmed") {
            return "لازم تأكد الإيميل الأول من الرسالة اللي وصلك."
        }
        if text.contains("already registered") {
            return "الإيميل ده مسجل قبل كده. جرّب تدخل بيه من «دخول»."
        }
        if text.contains("password should be at least") || text.contains("weak_password") {
            return "كلمة السر قصيرة. خليها 6 حروف على الأقل."
        }
        if text.contains("unable to validate email") || text.contains("invalid email")
            || text.contains("email_address_invalid") {
            return "الإيميل مش مظبوط."
        }
        if text.contains("rate limit") || text.contains("too many") {
            return "محاولات كتير في وقت قصير. استنى شوية وجرّب تاني."
        }
        if text.contains("signups not allowed") || text.contains("signup_disabled") {
            return "التسجيل مقفول دلوقتي. كلّم مسؤول الميس."
        }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "مش عارف أوصل للسيرفر دلوقتي." : trimmed
    }
}
