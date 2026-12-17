import Foundation

/// الدعوات والأعضاء: the manager's side of who is in the battalion. Every rule is the server's —
/// the app sends the same RPCs with the same arguments and shows what comes back.
extension AppModel {

    private func sendTeam(path: String, method: String, body: [String: Any]?,
                          token: String) async throws -> Data {
        guard let url = URL(string: Config.supabaseURL.absoluteString + path) else {
            throw ApiError(message: "عنوان السيرفر غلط.")
        }
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.setValue(Config.anonKey, forHTTPHeaderField: "apikey")
        req.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let body { req.httpBody = try JSONSerialization.data(withJSONObject: body) }
        req.timeoutInterval = 30
        let (data, response) = try await URLSession.shared.data(for: req)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            let text = String(data: data, encoding: .utf8) ?? ""
            throw ApiError(message: Self.teamMessage(text))
        }
        return data
    }

    private static func teamMessage(_ text: String) -> String {
        if text.contains("not_owner") { return "الدعوة دي للمالك بس." }
        if text.contains("not_manager") { return "ده للمسؤول بس." }
        if text.contains("already") { return "الكود ده اتستخدم قبل كده." }
        if text.contains("expired") { return "الكود ده انتهت صلاحيته. اطلب كود جديد." }
        if text.contains("owner") { return InvitesEngine.dischargeProblem(role: "owner", linkedOfficer: false) ?? text }
        return text.isEmpty ? "مش عارف أوصل للسيرفر دلوقتي." : text
    }

    // MARK: members and invites

    func battalionMembers() async -> [BattalionMember] {
        guard let s = session, s.access != "demo" else { return [] }
        guard let data = try? await sendTeam(
            path: "/rest/v1/members?select=user_id,role,display_name,officer_ref",
            method: "GET", body: nil, token: s.access) else { return [] }
        return (try? JSONDecoder().decode([BattalionMember].self, from: data)) ?? []
    }

    /// The invites that are still open: unused and not expired, which is what the web app shows.
    func openInvites() async -> [Invite] {
        guard let s = session, s.access != "demo" else { return [] }
        let now = ISO8601DateFormatter().string(from: Date())
        let path = "/rest/v1/invites?select=code,kind,officer_ref,display_name"
            + "&used_at=is.null&expires_at=gt." + now
        guard let data = try? await sendTeam(path: path, method: "GET", body: nil, token: s.access)
        else { return [] }
        return (try? JSONDecoder().decode([Invite].self, from: data)) ?? []
    }

    /// An invite for one officer on the roll, or — the owner's own right — for a deputy.
    func createInvite(kind: String, officerRef: String?, name: String) async -> String? {
        guard let s = session else { return nil }
        error = nil
        if s.access == "demo" { return nil }
        var body: [String: Any] = ["p_kind": kind, "p_name": name]
        body["p_officer_ref"] = officerRef ?? NSNull()
        do {
            _ = try await sendTeam(path: "/rest/v1/rpc/create_invite", method: "POST",
                                   body: body, token: s.access)
            return nil
        } catch {
            self.error = (error as? ApiError)?.message ?? "الدعوة ما اتعملتش. جرّب تاني."
            return self.error
        }
    }

    func revokeInvite(_ code: String) async -> Bool {
        guard let s = session else { return false }
        error = nil
        if s.access == "demo" { return true }
        do {
            _ = try await sendTeam(path: "/rest/v1/rpc/revoke_invite", method: "POST",
                                   body: ["p_code": code], token: s.access)
            return true
        } catch {
            self.error = (error as? ApiError)?.message ?? "الكود ما اتلغاش. جرّب تاني."
            return false
        }
    }

    /// Joins a battalion with a code, for an account that is signed in but not tied to one yet.
    func joinWithCode(_ raw: String) async -> Bool {
        guard let s = session else { return false }
        error = nil
        if let problem = InvitesEngine.codeProblem(raw) {
            error = problem
            return false
        }
        if s.access == "demo" { return true }
        do {
            _ = try await sendTeam(path: "/rest/v1/rpc/join_with_code", method: "POST",
                                   body: ["p_code": InvitesEngine.normalise(raw)], token: s.access)
        } catch {
            self.error = (error as? ApiError)?.message ?? "الكود ما اتقبلش. جرّب تاني."
            // A refused join still has to settle the gate: the account may already be a member,
            // and the app must not sit on the spinner because the code was refused.
            await reloadMember()
            return false
        }
        await reloadMember()
        return true
    }

    /// Cuts an account loose from the battalion. The officer's own settlement is a different
    /// action — this is for an account with no officer tied to it.
    func dischargeMember(userID: String, name: String) async -> Bool {
        guard let s = session else { return false }
        error = nil
        let member = (try? await battalionMembers())?.first { $0.userID == userID }
        let linked = !(member?.officerRef.isEmpty ?? true)
        if let problem = InvitesEngine.dischargeProblem(role: member?.role ?? "", linkedOfficer: linked) {
            error = problem
            return false
        }
        if s.access == "demo" { return true }
        do {
            _ = try await sendTeam(
                path: "/rest/v1/rpc/discharge_member", method: "POST",
                body: ["p_user": userID, "p_name": name,
                       "p_fee_full": 0, "p_prorated": 0, "p_paid": 0, "p_bal": 0,
                       "p_cash": 0, "p_served": 0, "p_period": 0],
                token: s.access)
            return true
        } catch {
            self.error = (error as? ApiError)?.message ?? "العضو ما اتفصلش. جرّب تاني."
            return false
        }
    }

    /// Reads the member row again — after joining a battalion, or after making a new account — so
    /// the app knows what this account is now, and pulls the document it has just been given access
    /// to.
    ///
    /// The member row is written by the database when the account is made, and that write can land a
    /// moment after the signup answers. This used to read once and return with the state still
    /// `.loading`, so a brand-new officer sat on «بنتأكد من حسابك في الكتيبة...» for ever: the gate
    /// waits on this state (`RootGate.screen`), and nothing ever asked again. The read is now tried
    /// a few times over about four seconds, and whatever the last attempt says is what the gate is
    /// told: the row (`.loaded`), no row at all (`.absent`, which offers the code screen), or a read
    /// that kept failing (`.failed`, which offers a retry and a way out).
    func reloadMember() async {
        guard let s = session, s.access != "demo" else { return }
        let path = "/rest/v1/members?select=role,display_name,officer_ref,battalion_id,battalions(name)"
            + "&user_id=eq.\(s.uid)"
        var lastError: String?
        for attempt in 0..<4 {
            if attempt > 0 {
                try? await Task.sleep(nanoseconds: UInt64(attempt) * 600_000_000)
            }
            do {
                let data = try await sendTeam(path: path, method: "GET", body: nil, token: s.access)
                let rows = (try? JSONDecoder().decode([Member].self, from: data)) ?? []
                if let fresh = rows.first {
                    member = fresh
                    memberState = .loaded
                    battalionID = fresh.battalionID ?? battalionID
                    await loadInventory()
                    return
                }
                // the server answered, and the answer is that there is no member row yet
                lastError = nil
            } catch {
                lastError = (error as? ApiError)?.message ?? error.localizedDescription
            }
        }
        member = nil
        if let lastError {
            error = lastError
            memberState = .failed
        } else {
            memberState = .absent
        }
    }

    // MARK: the platform admin's codes

    func isAdmin() async -> Bool {
        guard let s = session, s.access != "demo" else { return false }
        guard let data = try? await sendTeam(path: "/rest/v1/rpc/is_admin", method: "POST",
                                             body: [:], token: s.access)
        else { return false }
        return (String(data: data, encoding: .utf8) ?? "").contains("true")
    }

    func adminCodes() async -> [AdminCode] {
        guard let s = session, s.access != "demo" else { return [] }
        guard let data = try? await sendTeam(path: "/rest/v1/rpc/admin_codes", method: "POST",
                                             body: [:], token: s.access)
        else { return [] }
        return (try? JSONDecoder().decode([AdminCode].self, from: data)) ?? []
    }

    func adminBattalions() async -> [AdminBattalion] {
        guard let s = session, s.access != "demo" else { return [] }
        guard let data = try? await sendTeam(path: "/rest/v1/rpc/admin_battalions", method: "POST",
                                             body: [:], token: s.access)
        else { return [] }
        return (try? JSONDecoder().decode([AdminBattalion].self, from: data)) ?? []
    }

    func adminNewCode(note: String) async -> Bool {
        guard let s = session, s.access != "demo" else { return false }
        error = nil
        do {
            _ = try await sendTeam(path: "/rest/v1/rpc/admin_new_code", method: "POST",
                                   body: ["p_note": note], token: s.access)
            return true
        } catch {
            self.error = (error as? ApiError)?.message ?? "الكود ما اتعملش. جرّب تاني."
            return false
        }
    }

    func adminRevokeCode(_ code: String) async -> Bool {
        guard let s = session, s.access != "demo" else { return false }
        error = nil
        do {
            _ = try await sendTeam(path: "/rest/v1/rpc/admin_revoke_code", method: "POST",
                                   body: ["p_code": code], token: s.access)
            return true
        } catch {
            self.error = (error as? ApiError)?.message ?? "الكود ما اتلغاش. جرّب تاني."
            return false
        }
    }
}
