import Foundation

/// الدعوات والأعضاء: the manager's side of who is in the battalion. Every rule is the server's —
/// the app sends the same RPCs with the same arguments and shows what comes back.
extension AppModel {

    /// داخلي مش خاص: `AppModelExport` بينده عليها من ملف تاني، وده النداء الوحيد اللي بيرجّع
    /// جسم الرد بدل ما يفكّه.
    func sendTeam(path: String, method: String, body: [String: Any]?,
                          token: String,
                          context: InvitesEngine.TeamContext = .other) async throws -> Data {
        if !WriteGate.allows(path: path, method: method,
                             mayWrite: Config.mayWrite(battalionID: battalionID)) {
            throw ApiError(message: Config.readOnlyNote)
        }
        guard let url = URL(string: SupabaseTarget.current.url.absoluteString + path) else {
            throw ApiError(message: "عنوان السيرفر غلط.")
        }
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.setValue(SupabaseTarget.current.anonKey, forHTTPHeaderField: "apikey")
        req.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let body { req.httpBody = try JSONSerialization.data(withJSONObject: body) }
        req.timeoutInterval = 30
        let (data, response) = try await URLSession.shared.data(for: req)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            let text = String(data: data, encoding: .utf8) ?? ""
            // The status rides along with the sentence: a 401 here means the session the officer is
            // holding belongs to an account that is gone, and the gate has to hear that as such.
            // (`http` is not in scope in this branch: the guard binds it for what comes after.)
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            let failure = ApiFailure.make(status: code, body: data)
            throw ApiError(message: InvitesEngine.teamMessage(text, context: context),
                           code: failure.code,
                           reason: failure.reason, status: code,
                           serverText: failure.serverText)
        }
        return data
    }

    // رسايل الرفض بقت في `InvitesEngine.teamMessage` عشان تتغطى باختبار. مكانها هنا كان بيخلي
    // الرسالة الإنجليزية الخام توصل للمستخدم من غير ما حد يقدر يمسكها في اختبار.

    // MARK: members and invites

    /// nil when the read failed. An empty list means "the battalion has no members", which is a
    /// different answer, and the difference decides whether a removal may go ahead at all.
    func battalionMembers() async -> [BattalionMember]? {
        guard let s = session else { return [] }
        if s.access == "demo" {
            // كتيبة من واحد: زرار «حذف حسابي» بيختفي عند المسؤول اللي في كتيبة فيها أعضاء
            // بالتصميم، وتست الدوسة محتاج الزرار نفسه مش رسالة الرفض. المتغير ده ديمو بس.
            #if DEBUG
            if ProcessInfo.processInfo.environment["SUFRA_DEMO_SOLO"] == "1" {
                return DemoData.members.filter { $0.role == "owner" }
            }
            #endif
            return DemoData.members.filter { !demoDischarged.contains($0.userID) }
        }
        guard let data = try? await sendTeam(
            path: "/rest/v1/members?select=user_id,role,display_name,officer_ref,status",
            method: "GET", body: nil, token: s.access) else { return nil }
        return try? JSONDecoder().decode([BattalionMember].self, from: data)
    }

    /// The invites that are still open: unused and not expired, which is what the web app shows.
    func openInvites() async -> [Invite] {
        guard let s = session else { return [] }
        // The demo's own invite: an empty section is not a section he can look at.
        if s.access == "demo" {
            // المقارنة بالتطبيع: الإلغاء بيخزّن الكود مطبَّع (حروف وأرقام، من غير شرطات)،
            // والقايمة جايه من الديمو بالشرطات. من غير التطبيع الإلغاء ماكانش بيشيل حاجة
            // (P6RowEffects — ران #245).
            return DemoData.inviteRows.filter {
                !demoRevokedInvites.contains(InvitesEngine.normalise($0.code))
            }
        }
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
                                   body: body, token: s.access,
                                   context: .issue(kind: kind))
            return nil
        } catch {
            self.error = (error as? ApiError)?.message ?? "الدعوة ما اتعملتش. جرّب تاني."
            return self.error
        }
    }

    func revokeInvite(_ code: String) async -> Bool {
        guard let s = session else { return false }
        error = nil
        if s.access == "demo" {
            // الدعوة لازم تمشي من القايمة اللي الشاشة بتقراها، وإلا الزرار بيسيب الصف زي ما هو (٢٦٠)
            demoRevokedInvites.insert(InvitesEngine.normalise(code))
            return true
        }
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
                                   body: ["p_code": InvitesEngine.normalise(raw)], token: s.access,
                                   context: .join)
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
        guard let rows = await battalionMembers() else {
            error = InvitesEngine.rosterMissing
            return false
        }
        guard let member = rows.first(where: { $0.userID == userID }) else {
            error = InvitesEngine.memberNotFound
            return false
        }
        if let problem = InvitesEngine.dischargeProblem(actor: self.member?.role, role: member.role,
                                                        linkedOfficer: !member.officerRef.isEmpty,
                                                        found: true) {
            error = problem
            return false
        }
        if s.access == "demo" {
            // the demo's own list is what has to change, otherwise «فصل» leaves the row sitting
            // there and the button looks dead (٢٦٠)
            demoDischarged.insert(userID)
            return true
        }
        do {
            _ = try await sendTeam(
                path: "/rest/v1/rpc/discharge_member", method: "POST",
                body: ["p_user": userID, "p_name": name,
                       "p_fee_full": 0, "p_prorated": 0, "p_paid": 0, "p_bal": 0,
                       "p_cash": 0, "p_served": 0, "p_period": 0],
                token: s.access)
            return true
        } catch {
            let text = (error as? ApiError)?.message ?? ""
            if text.contains("owner_untouchable") {
                self.error = Authority.ownerUntouchable
            } else if text.contains("forbidden") {
                // السيرفر بيرمي `forbidden` لما حد يحاول يفصل نائب وهو مش صاحب الكتيبة. الحارس
                // في `Authority` بيمنع الوصول هنا أصلًا، وده احتياط لو القايمة على الشاشة قديمة:
                // المفتاح الخام ما يتعرضش على الشاشة زي ما كان بيحصل.
                self.error = Authority.deputyUntouchable
            } else if text.contains("not_manager") {
                self.error = Authority.notManager
            } else {
                self.error = text.isEmpty ? "العضو ما اتفصلش. جرّب تاني." : text
            }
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
        let path = "/rest/v1/members?select=role,display_name,officer_ref,battalion_id,status,battalions(name)"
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
                let api = error as? ApiError
                // The account is not there any more: no retry loop, no «حاول تاني», and nothing of
                // the old battalion left on the phone.
                if SessionVerdict.of(status: api?.status, serverText: api?.serverText) == .dead {
                    endDeadSession()
                    return
                }
                lastError = api?.message ?? error.localizedDescription
            }
        }
        if let lastError {
            member = nil
            error = lastError
            memberState = .failed
        } else {
            memberGone()
        }
    }

    // MARK: the platform admin's codes

    #if DEBUG
    /// سويتش ديمو: لوحة الأدمن في الديمو.
    ///
    /// اللوحة (`MembersView.adminSection` — بنود #913 «لوحة الأدمن — الأكواد» و#914 «ملاحظة
    /// للكود» و#377 «كوّد كتيبة جديدة» و#379 «بتشوف الأسماء والأعداد بس» و#373/#374 «إلغاء
    /// الكود» و«رجوع») مالهاش طريق في الديمو: `isAdmin` بترجع `false` على أي جلسة ديمو،
    /// فالقسم مايتفتحش والقرار مايتاخدش. المتغير ده بيفتحه في بناء الاختبار وبس، ومابيغيّرش
    /// أي حاجة في الريليز (كل النداءات دي `#if DEBUG`).
    private var demoAdmin: Bool {
        session?.access == "demo"
            && ProcessInfo.processInfo.environment["SUFRA_DEMO_ADMIN"] == "1"
    }
    #endif

    func isAdmin() async -> Bool {
        #if DEBUG
        if demoAdmin { return true }
        #endif
        guard let s = session, s.access != "demo" else { return false }
        guard let data = try? await sendTeam(path: "/rest/v1/rpc/is_admin", method: "POST",
                                             body: [:], token: s.access)
        else { return false }
        return (String(data: data, encoding: .utf8) ?? "").contains("true")
    }

    func adminCodes() async -> [AdminCode] {
        #if DEBUG
        if demoAdmin {
            let demo = """
            [{"code":"DEMO-ADMIN-1","note":"كتيبة تجريبية","used_at":null,
              "expires_at":null,"battalion_name":"الكتيبة ١"}]
            """
            return (try? JSONDecoder().decode([AdminCode].self, from: Data(demo.utf8))) ?? []
        }
        #endif
        guard let s = session, s.access != "demo" else { return [] }
        guard let data = try? await sendTeam(path: "/rest/v1/rpc/admin_codes", method: "POST",
                                             body: [:], token: s.access)
        else { return [] }
        return (try? JSONDecoder().decode([AdminCode].self, from: data)) ?? []
    }

    func adminBattalions() async -> [AdminBattalion] {
        #if DEBUG
        if demoAdmin {
            let demo = """
            [{"name":"الكتيبة ١","members":3,"created_at":"2026-12-01T00:00:00Z"}]
            """
            return (try? JSONDecoder().decode([AdminBattalion].self, from: Data(demo.utf8))) ?? []
        }
        #endif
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
