import Foundation

extension AppModel {

    /// One way to change the battalion document: mutate the raw JSON, leave a line in the
    /// log, push it with the version we hold. Every screen that writes goes through here so
    /// no write can quietly skip the log or the version check.
    /// §7 التسليم: the Mays changes hands — and when the owner hands it over, the responsibility
    /// moves with it.
    ///
    /// The screen offers names from the battalion's roll, and a name is not an account. The
    /// responsibility moves only when the recipient is an account that can hold it and the caller is
    /// the owner; anything else is the cash handover it always was, and the app says so instead of
    /// pretending. When it does move, it moves in **one call** (`hand_over`): the document and the
    /// role together on the server, or neither.
    func handOverDoc(to name: String, _ log: String,
                     _ mutate: (inout [String: Any]) -> Void) async -> Bool {
        guard session != nil, !battalionID.isEmpty else { return false }
        error = nil
        var docJSON = rawDoc
        mutate(&docJSON)
        if !log.isEmpty { appendLog(&docJSON, log) }

        let ref = doc.officers.first(where: { $0.name == name })?.id ?? ""
        let members = await battalionMembers() ?? []
        let recipient = members.first(where: { !ref.isEmpty && $0.officerRef == ref })
            ?? members.first(where: { $0.displayName == name })

        switch HandoverTransfer.route(callerRole: member?.role, recipientUserID: recipient?.userID) {
        case .documentOnly(let why):
            await push(docJSON, expectedVersion: version)
            if error == nil { notice = why }
            return error == nil
        case .transfer(let userID):
            // **نداءين بالترتيب** على جسم `hand_over` الجديد:
            // (١) `push` بيكتب المستند بالختم والحرّاس وتحقق النسخة — الـRPC مابيكتبش المستند
            // خلاص (`p_data` معامل مهمَل)، فلو ما اتكتبش من هنا ما بيتكتبش خالص.
            // (٢) `hand_over` بينقل الدور بس، و`p_base` بيرجّع تعارض النسخة **قبل** ما الدور يتحرك.
            // يعني رفض الـRPC بيسيب المستند **مكتوب** والدور **في مكانه**، والجملة تقول كده
            // (`HandoverTransfer.roleNotMovedMessage`) — مش «مفيش حاجة اتغيّرت».
            guard let written = await push(docJSON, expectedVersion: version) else { return false }
            if session?.access == "demo" { return await handOver(written, to: userID) }
            guard Config.mayWrite(battalionID: battalionID) else {
                error = Config.readOnlyNote
                return false
            }
            return await handOver(written, to: userID)
        }
    }

    /// The one call. On success the member row is read again, so the new role reaches the gate
    /// without a relaunch: the owner who handed over lands on the officer's screens, and the man who
    /// took it on the manager's.
    func handOver(_ docJSON: [String: Any], to userID: String) async -> Bool {
        guard let s = session else { return false }
        if s.access == "demo" {
            // demo: there is no server to answer with the new row, so the row changes here through
            // the same path the answer would take.
            applyDemo(docJSON)
            // قرار طاهر (٢٠ ديسمبر): اللي سلّم بيبقى ضابط عادي بشاشاته، مش نائب. رقمه بيفضل معاه
            // (`withRole` بتحافظ على `officerRef`)، والنواب الموجودين ما بيتلمسوش.
            if let me = member { member = me.withRole(Authority.officer) }
            memberState = .loaded
            notice = HandoverTransfer.doneNotice
            return error == nil
        }
        do {
            let data = try await sendRaw(path: "/rest/v1/rpc/hand_over", method: "POST",
                                         body: HandoverTransfer.payload(to: userID, base: version, data: docJSON),
                                         token: s.access, extraHeaders: [:])
            guard let newVersion = Self.versionFromRPC(data) else {
                error = "السيرفر رد على التسليم بشكل مش متوقع، فمش متأكد إنه اتسجل. "
                    + "اسحب لتحديث الشاشة وشوف، ولو الدور مش اتنقل كلّم مسؤول الميس."
                return false
            }
            // المستند اللي اتبعت هو اللي على السيرفر، والنسخة الجديدة جاية من نفس النداء:
            // الاتنين مع بعض، زي مسار الحفظ بالحرف (BRK-CON-12)
            SaveAdoption.adopt(docJSON, version: newVersion, into: &rawDoc, version: &version)
            markFresh()
            await loadInventory()
            notice = HandoverTransfer.doneNotice
            await reloadMember()
            return error == nil
        } catch {
            let api = error as? ApiError
            let text = [api?.reason, api?.serverText, api?.message]
                .compactMap { $0 }.joined(separator: " ")
            // نفس `version_conflict` اللي في الحفظ: الجملة بتقول «دوس حمّل الجديد»، فالزرار
            // لازم يبان معاها (كان الرفض هنا بيسيب العلم مقفول، فالزرار ما كانش بيظهر)
            markStale(code: api?.code, reason: text)
            self.error = HandoverTransfer.refusalMessage(text)
                ?? (api?.message ?? error.localizedDescription)
            return false
        }
    }

    func writeDoc(_ log: String, _ mutate: (inout [String: Any]) -> Void) async -> Bool {
        guard session != nil, !battalionID.isEmpty else { return false }
        // النهاردة بتتحسب من جديد على مدخل الكتابة المشترك، قبل ما الـmutate يبني الصف: تطبيق
        // نشط عبر نص الليل كان بيبني الصف بـtoday بتاع امبارح ويكتبه.
        refreshToday()
        error = nil
        var docJSON = rawDoc
        mutate(&docJSON)
        if !log.isEmpty { appendLog(&docJSON, log) }
        // كل كتابة بتنضّف المستند من الصفوف اللي نافذتها خلصت: الشاشات بتحجبها عن العرض،
        // لكن المستند كان بيفضل شايلها للأبد.
        let now = Date().timeIntervalSince1970 * 1000
        // صور مشتريات خلصت مهلة السلة بتتمسح من الجهاز، بس بعد ما الحفظ ينجح: لو الكتابة
        // فشلت، الصف لسه في المستند ومحتاج صوره.
        let expiredPhotos = PurchaseTrash.expiredPhotos(docJSON, now: now)
        docJSON = DocPrune.applied(docJSON, now: now)
        await push(docJSON, expectedVersion: version)
        if error == nil {
            for id in expiredPhotos { PhotoStore.delete(id) }
        }
        return error == nil
    }

    /// تصحيح رصيد افتتاحي بعد ما الحساب فتح.
    ///
    /// السيرفر بيمنع أي كتابة مباشرة على مفاتيح الافتتاحي (`cash0` · `ost` · `ogas` · `open` ·
    /// `odebt` · `odue` · `perStart`) بعد أول حركة أو أول تصحيح — الحارس في `battalion_data`، مش
    /// في التطبيق. المسار المسجّل هو الدالة دي: سبب مكتوب + تأكيد + سطر في `openingLog` بيتحقق منه
    /// الـtrigger نفسه. بترجّع جملة المشكلة، أو nil لما تنجح.
    func correctOpeningBalance(_ changes: [String: Any], reason: String) async -> String? {
        guard let s = session else { return "مش مسجل الدخول." }
        error = nil
        do {
            _ = try await sendRaw(path: "/rest/v1/rpc/correct_opening_balance", method: "POST",
                                  body: ["p_base": version,
                                         "p_changes": changes,
                                         "p_reason": reason,
                                         "p_confirm": true],
                                  token: s.access, extraHeaders: [:])
            return nil
        } catch {
            let api = error as? ApiError
            let text = api?.message ?? ""
            return SaveRefusal.message(code: api?.code, reason: api?.reason ?? text,
                                       fallback: text.isEmpty
                                         ? "التصحيح ما اتسجّلش. جرّب تاني." : text)
        }
    }

    /// Opens the last closed month again: the document goes back to what it was before the close,
    /// period, meals, payments, counts and carried figures included. The closed state is
    /// snapshotted first, so the reopen can itself be taken back with «تراجع عن آخر عملية».
    /// Returns nil on success, or the reason it refused.
    func reopenClosedMonth(confirmed: Bool = false) async -> String? {
        guard session != nil, !battalionID.isEmpty else { return "مش متصل بالكتيبة." }
        if let problem = MonthCloseEngine.reopenProblem(rawDoc) { return problem }
        // الفتح بعد نشاط ما بيمرّش غير بموافقة على تحذير بيسمّي النشاط بالأعداد والمبالغ.
        // من غير موافقة: الرفض هو نفس التحذير، والمستند ما بيتغيّرش (بريف #ixen27).
        if !confirmed, let warning = MonthCloseGate.reopenWarning(doc) { return warning }
        guard let restored = MonthCloseEngine.reopened(rawDoc) else {
            return "النسخة المحفوظة مش مقروءة، فمش هقدر أرجّع الشهر."
        }
        let label = MonthCloseEngine.closedMonth(rawDoc)?.label ?? "شهر مقفول"
        guard let snapshotted = UndoStack.push(rawDoc, label: "فتح " + label,
                                               at: Date().timeIntervalSince1970 * 1000) else {
            return "قايمة التراجع فيها سطر مش مقروء، فمش هفتح الشهر."
        }
        var docJSON = restored
        docJSON["undo"] = snapshotted["undo"]
        appendLog(&docJSON, "فتح الشهر المقفول وترجيع الأرصدة")
        await push(docJSON, expectedVersion: version)
        return error
    }

    /// سطر «تصحيح شهر مقفول» — فلوس بس في الشهر الجديد، بوسمه واسم الشهر والسبب ومين عليه
    /// (بريف #qyxkow). بيرجّع nil لما ينجح، أو جملة الرفض اللي الشاشة تعرضها.
    func writeCorrection(_ draft: MonthCorrection.Draft) async -> String? {
        guard session != nil, !battalionID.isEmpty else { return "مش متصل بالكتيبة." }
        switch MonthCorrection.written(rawDoc, draft: draft,
                                       isManager: Authority.isManager(member?.role)) {
        case .refused(let why):
            return why
        case .written(let doc, let log):
            let ok = await writeDoc(log) { current in current = doc }
            return ok ? nil : (error ?? "الكتابة ما نجحتش.")
        }
    }

    /// استرجاع نسخة من النص — الحارس كله قبل أي كتابة (بريف #kd8vo6).
    ///
    /// بترجّع nil لما الاسترجاع ينجح، أو الجملة اللي الشاشة تعرضها. كل رفض بيرجع **قبل**
    /// `push`، فالمستند والنسخة على السيرفر ما بيتلمسوش، و`rawDoc`/`version` زي ما هما.
    func restoreBackup(_ text: String) async -> String? {
        guard session != nil, !battalionID.isEmpty else { return "مش متصل بالكتيبة." }
        switch RestoreGuard.check(pasted: text, current: rawDoc, battalionID: battalionID) {
        case let .refused(why):
            return why
        case let .accepted(pastedDoc, _):
            // لقطة تراجع قبل الاستبدال، زي فتح الشهر: «تراجع» بعدها يرجّع الدفتر زي ما كان
            guard let snapshotted = UndoStack.push(rawDoc, label: "استرجاع نسخة احتياطية",
                                                   at: Date().timeIntervalSince1970 * 1000) else {
                return "قايمة التراجع فيها سطر مش مقروء، فمش هرجّع النسخة. الدفتر زي ما هو."
            }
            var docJSON = pastedDoc
            // قايمة التراجع اللي جوه النسخة الملزوقة بتتشال، وقايمتنا هي اللي تفضل
            docJSON["undo"] = snapshotted["undo"]
            error = nil
            // بلا ختم: النسخة الملزوقة ما بتاخدش ختم الكتيبة دي
            await push(docJSON, expectedVersion: version, stamp: false)
            return error
        }
    }

    /// Reads and writes a named array inside the document, which is how most of the small
    /// screens keep their rows.
    ///
    /// The array is read row by row before it is written back. One entry that was not a row used
    /// to fail the whole cast, so this write put its one row in place of every row already there
    /// (item 77ب).
    func appendRow(_ key: String, row: [String: Any], log: String) async -> Bool {
        guard var rows = DocRows.writable(rawDoc, key) else { return refuseRowsWrite() }
        rows.append(row)
        return await writeDoc(log) { doc in doc[key] = rows }
    }

    func removeRow(_ key: String, where match: (([String: Any]) -> Bool), log: String) async -> Bool {
        guard var rows = DocRows.writable(rawDoc, key) else { return refuseRowsWrite() }
        rows.removeAll(where: match)
        return await writeDoc(log) { doc in doc[key] = rows }
    }

    /// The rows a screen may rewrite. nil when the array holds an entry that is not a row.
    func writableRows(_ key: String) -> [[String: Any]]? { DocRows.writable(rawDoc, key) }

    /// Says why a write did not happen, in a sentence, and answers false for the caller to return.
    @discardableResult
    func refuseRowsWrite() -> Bool {
        error = "القايمة فيها سطر مش مقروء، فمش هكتب فوقها. شوف السطر الغريب الأول."
        return false
    }

    /// The rows of a named array, newest last.
    func rows(_ key: String) -> [[String: Any]] {
        DocRows.read(rawDoc, key).rows
    }
}

