import SwiftUI
import UIKit

/// الدعوات والأعضاء: who is in the battalion, which officer still needs an invite, the deputy
/// invites, and — for the platform admin — the codes that open a new battalion.
struct MembersView: View {
    @EnvironmentObject var model: AppModel

    @State private var members: [BattalionMember] = []
    @State private var invites: [Invite] = []
    @State private var loading = false
    @State private var busy = false
    @State private var deputyName = ""
    /// الضابط اللي دعوة النائب هتتربط برقمه: الرقم بيتختار من القايمة وقت الإرسال، والداتابيز
    /// بترفض دعوة نائب بلا رقم
    @State private var deputyOfficerRef = ""
    /// حالة الفصل الواحدة (٢٦٠): السؤال، وبعده النتيجة في نفس التنبيه. الصف هو اللي كان على
    /// الشاشة، مش بحث جديد في `members`: قايمة اتعادت بين الرسم والدوسة كانت بتحوّل الدوسة
    /// لولا حاجة (١٨٦). والتنبيه مابيقفلش الحالة قبل ما الشغل يقراها، لأن القرار نفسه هو
    /// الحالة — مفيش تنبيه تاني بعده.
    private enum DecisionStep {
        case none
        case discharge(AdminMemberRow)
        case revokeInvite(String)
        case revokeCode(String)
    }
    @State private var decision: DecisionStep = .none
    /// نتيجة القرار في سطر على الشاشة، مش في تنبيه تاني بعده
    @State private var result: String?
    /// كود استرجاع بيتصدر للمسؤول: العضو المختار، والكود اللي بيتعرض مرة واحدة، والسطر اللي يتقال
    @State private var recoveryFor = ""
    @State private var recoveryCode: String?
    @State private var recoveryNote = ""
    @State private var note = ""
    /// `note` بتحمل رفض أو خطأ دايمًا؛ الحالة دي بتخلي لونه أحمر بدل لون المعلومة
    @State private var noteTone: NoteTone = .error
    @State private var admin = false
    @State private var codes: [AdminCode] = []
    @State private var battalions: [AdminBattalion] = []
    @State private var newCodeNote = ""
    /// «اتنسخ» اللي بيظهر بعد النسخ، وبيفضل `Clipboard.feedbackSeconds` وبعدها بيختفي
    @State private var copiedNote = ""

    private var isOwner: Bool { model.member?.role == "owner" }
    /// Invitations are a server feature: the demo shows the screen and the rows it would carry, and
    /// says plainly that nothing here is sent until he signs in with his own battalion.
    private var isDemo: Bool { model.session?.access == "demo" }
    private var isManager: Bool { Authority.isManager(model.member?.role) }

    private var officers: [Officer] { model.doc.officers }
    private var admins: [BattalionMember] { members.filter { $0.role != "officer" } }
    /// النواب لوحدهم. `admins` فيها المالك كمان، فبيفضل عندها صف على طول والفراغ اللي بيتكلم عنه
    /// البند (كتيبة لسه مفيهاش نائب) ماكانش بيظهر خالص (١٤٥)
    private var deputies: [BattalionMember] { members.filter { $0.role == "deputy" } }
    private var deputyInvites: [Invite] { invites.filter { $0.kind == "deputy" } }

    /// One row per officer on the roll, with the two lookups done once here so the row body stays
    /// small: two `first { }` lookups inside one expression is what stalled the type checker.
    private var officerRows: [OfficerInviteRow] {
        officers.map { officer in
            let member = members.first { $0.officerRef == officer.id }
            let invite = invites.first { $0.kind == "officer" && $0.officerRef == officer.id }
            return OfficerInviteRow(id: officer.id,
                                    name: officer.name,
                                    state: InvitesEngine.officerState(registered: member != nil,
                                                                      invite: invite),
                                    registered: member != nil,
                                    needsInvite: member == nil && invite == nil,
                                    code: invite?.code ?? "",
                                    why: member == nil ? nil : InvitesEngine.linkedAccountNote)
        }
    }

    /// The managers list. A deputy can be removed here; when he cannot, the row says why.
    private var adminRows: [AdminMemberRow] {
        let myRole = model.member?.role
        return admins.map { member in
            let why = InvitesEngine.dischargeProblem(actor: myRole, role: member.role,
                                                     linkedOfficer: !member.officerRef.isEmpty,
                                                     found: true)
            // الرقم اللي العضو مربوط بيه، بالاسم مش بالرقم. ده اللي بيخلي المسؤول شايف الربط
            // بدل ما يخمّن، وبيبان لو الرقم مش في القايمة
            let linkedName = officers.first { $0.id == member.officerRef }?.name
            return AdminMemberRow(id: member.userID,
                                  name: member.displayName,
                                  title: member.displayName + " ("
                                      + InvitesEngine.roleLabel(member.role) + ")",
                                  linkedTo: InvitesEngine.linkedOfficerLabel(linkedName,
                                                                             hasRef: !member.officerRef.isEmpty),
                                  removable: why == nil,
                                  why: why)
        }
    }

    var body: some View {
        ScreenList("members.root") {
            // ١٧٤: رسالة الرفض فوق، عند عين اللي بيدوس
            // الشاشة: MembersView
            if let err = model.error {
            KitSection {
            Text(err).font(.system(size: 13)).foregroundColor(Theme.red)
            .listRowBackground(Color.clear)
            }
            
            }
            if let result {
                KitSection("آخر قرار") {
                    Text(result)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(Theme.green)
                        .listRowBackground(Theme.card)
                        .accessibilityIdentifier("members.result")
                }
            }

            if isDemo {
                KitSection {
                    Text("دي شاشة الدعوات زي ما بتظهر مع كتيبة حقيقية — الدعوات بتبعت لما تسجل دخول بكتيبتك.")
                        .font(.system(size: 12)).foregroundColor(Theme.muted)
                        .listRowBackground(Theme.card)
                }

            }
            KitSection("الضباط والدعوات") {
                ForEach(officerRows) { row in
                    OfficerInviteRowView(row: row,
                                         busy: busy,
                                         onInvite: { Task { await invite(row) } },
                                         onCopy: { copyCode(row) },
                                         onRevoke: { revoke(row.code) })
                    // إصدار دعوة في الديمو مابيروحش لسيرفر، فالزرار بيسكت بدل ما يوعد بحاجة
                    .disabled(isDemo)
                    .listRowBackground(Theme.card)
                }
                Text(InvitesEngine.expiryNote)
                    .font(.system(size: 11))
                    .foregroundColor(Theme.muted)
                    .listRowBackground(Theme.card)
            }


            // ١٤٥ — القسم كان بيتشال بالكامل لما مفيش مسؤولين، فزرار «+ دعوة نائب مسؤول ميس»
            // كان بيختفي في كتيبة جديدة. القسم بقى دايمًا موجود، والفاضي بيقول إنه فاضي.
            KitSection("المسؤولون") {
                if deputies.isEmpty && deputyInvites.isEmpty {
                    Text(InvitesEngine.noAdminsNote)
                        .font(.system(size: 12))
                        .foregroundColor(Theme.muted)
                        .accessibilityIdentifier("members.noAdmins")
                        .listRowBackground(Theme.card)
                }
                Group {
                    ForEach(adminRows) { row in
                        AdminMemberRowView(row: row, onRemove: { askRemove(row) })
                            .listRowBackground(Theme.card)
                    }
                    ForEach(deputyInvites) { invite in
                        VStack(alignment: .leading, spacing: 4) {
                            Text("دعوة نائب: " + invite.displayName)
                                .font(.system(size: 13)).foregroundColor(Theme.label)
                            // النائب مربوط بضابط: الاسم بيتقال هنا، والرقم مابيتعرضش على الشاشة
                            Text(InvitesEngine.deputyLinkLabel(officers.first { $0.id == invite.officerRef }?.name))
                                .font(.system(size: 11)).foregroundColor(Theme.muted)
                                .accessibilityIdentifier("members.deputyLink")
                            HStack(spacing: 12) {
                                Text(InvitesEngine.display(invite.code))
                                    .font(.system(size: 12)).foregroundColor(Theme.muted)
                                    .environment(\.layoutDirection, .leftToRight)
                                // borderless: زرارين في صف جوه List — الافتراضي بيخلي الصف كله
                                // هو اللي بيتلمس، فدوسة «إلغاء» مابتنفذش والتنبيه مابيفتحش
                                // (P6RowEffects — ران #245/#246)
                                Button("انسخ") { copy(InvitesEngine.normalise(invite.code)) }
                                    .font(.system(size: 12, weight: .semibold)).foregroundColor(Theme.terra)
                                    .buttonStyle(.borderless)
                                Button("إلغاء") { revoke(invite.code) }
                                    .accessibilityIdentifier("members.revoke")
                                    .font(.system(size: 12, weight: .semibold)).foregroundColor(Theme.red)
                                    .buttonStyle(.borderless)
                            }
                        }
                        .listRowBackground(Theme.card)
                    }
                    if isOwner {
                        Picker("النائب مربوط بضابط", selection: $deputyOfficerRef) {
                            Text("اختار ضابط").tag("")
                            ForEach(officers, id: \.id) { o in
                                Text(o.name).tag(o.id)
                            }
                        }
                        .accessibilityIdentifier("members.deputyOfficer")
                        .listRowBackground(Theme.card)
                        FieldRow(label: "اسم النائب", text: $deputyName)
                            .listRowBackground(Theme.card)
                        Button("+ دعوة نائب مسؤول ميس") {
                            Task { await inviteDeputy() }
                        }
                        .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.terra)
                        .disabled(isDemo || busy
                                  || deputyName.trimmingCharacters(in: .whitespaces).isEmpty
                                  || deputyOfficerRef.isEmpty)
                        .listRowBackground(Theme.card)
                    }
                }

            }

            if isManager && !members.isEmpty {
                KitSection("كود استرجاع لعضو") {
                    Picker("العضو", selection: $recoveryFor) {
                        ForEach(members, id: \.userID) { m in
                            Text(m.displayName).tag(m.userID)
                        }
                    }
                    Button("اصدر كود استرجاع") { Task { await issueRecovery() } }
                        .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.terra)
                        .disabled(isDemo || busy || recoveryFor.isEmpty)
                    if !recoveryNote.isEmpty {
                        Text(recoveryNote).font(.system(size: 12)).foregroundColor(Theme.terra)
                    }
                    if let recoveryCode {
                        HStack(spacing: 12) {
                            Text(InvitesEngine.display(recoveryCode))
                                .font(.system(size: 14, weight: .semibold)).foregroundColor(Theme.label)
                                .environment(\.layoutDirection, .leftToRight)
                                .accessibilityIdentifier("members.recoveryCode")
                            Button("انسخ") {
                                UIPasteboard.general.string = InvitesEngine.normalise(recoveryCode)
                            }
                            .font(.system(size: 12, weight: .semibold)).foregroundColor(Theme.terra)
                        }
                    }
                }
                .listRowBackground(Theme.card)
            }

            if !note.isEmpty {
                KitSection {
                    Text(note).font(.system(size: 12))
                        .foregroundColor(noteTone.color(info: Theme.terra))
                        .listRowBackground(Theme.card)
                }

            }

            if !copiedNote.isEmpty {
                KitSection {
                    Text(copiedNote)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(Theme.green)
                        .listRowBackground(Theme.card)
                        .accessibilityIdentifier("members.copied")
                }
            }

            if admin {
                adminSection
            }
        }
        // الديمو مابيبعتش دعوات ولا أكواد استرجاع، لكن الصفوف بتعمل شغلها: «فصل» بيفصل فعلاً من
        // قايمة الديمو، وإلغاء الدعوة بيشيلها. الشاشة كلها كانت مقفولة، فالصف اللي بيتداس وكان
        // المفروض يتغير ماكانش بيتغير خالص — والزرار الشغال والزرار الميت كانوا بيبانوا زي بعض (٢٦٠)
        .refreshable { await load() }
        .task { await load() }
        .navigationTitle("الدعوات والأعضاء")
        .navigationBarTitleDisplayMode(.inline)
        // تنبيه واحد لكل قرارات الشاشة: الفصل، وإلغاء الدعوة، وإلغاء الكود. الحالة اللي بيتفتح
        // عليها هي اللي بتحدد العنوان والأزرار، والنتيجة بتتعرض في سطر على الشاشة (`result`).
        // التنبيهات المتسلسلة كانت بتخلي القرار يروح على حالة فاضية (٢٦٠).
        .alert(decisionTitle, isPresented: Binding(
            get: { isDeciding },
            set: { if !$0 { decision = .none } }
        )) {
            switch decision {
            case .discharge(let target):
                Button("فصل", role: .destructive) {
                    decision = .none
                    Task { await discharge(target) }
                }
                Button("إلغاء", role: .cancel) { decision = .none }
            case .revokeInvite(let code):
                Button("إلغاء الدعوة", role: .destructive) {
                    decision = .none
                    Task { await revokeInviteNow(code) }
                }
                Button("رجوع", role: .cancel) { decision = .none }
            case .revokeCode(let code):
                Button("إلغاء الكود", role: .destructive) {
                    decision = .none
                    Task { await revokeAdminNow(code) }
                }
                Button("رجوع", role: .cancel) { decision = .none }
            case .none:
                EmptyView()
            }
        } message: {
            Text(decisionMessage)
        }
    }

    @ViewBuilder
    private var adminSection: some View {
        KitSection("لوحة الأدمن — الأكواد") {
            ForEach(codes) { code in
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(InvitesEngine.display(code.code))
                            .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.label)
                            .environment(\.layoutDirection, .leftToRight)
                        Spacer()
                        Text(InvitesEngine.adminState(usedAt: code.usedAt, expiresAt: code.expiresAt,
                                                      now: Date()))
                            .font(.system(size: 11)).foregroundColor(Theme.muted)
                    }
                    if !code.note.isEmpty || !code.battalionName.isEmpty {
                        Text(code.note + (code.battalionName.isEmpty ? "" : " · " + code.battalionName))
                            .font(.system(size: 11)).foregroundColor(Theme.muted)
                    }
                    HStack(spacing: 12) {
                        Button("انسخ") { copy(InvitesEngine.normalise(code.code)) }
                            .font(.system(size: 12, weight: .semibold)).foregroundColor(Theme.terra)
                        Button("إلغاء") { revokeAdmin(code.code) }
                            .font(.system(size: 12, weight: .semibold)).foregroundColor(Theme.red)
                    }
                }
                .listRowBackground(Theme.card)
            }
            FieldRow(label: "ملاحظة للكود (مثلاً اسم الكتيبة)", text: $newCodeNote)
                .listRowBackground(Theme.card)
            Button("كوّد كتيبة جديدة") { Task { await makeCode() } }
                .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.terra)
                .disabled(busy)
                .listRowBackground(Theme.card)
        }


        KitSection("الكتائب (\(battalions.count))") {
            ForEach(battalions) { b in
                HStack {
                    Text(b.name).font(.system(size: 13)).foregroundColor(Theme.label)
                    Spacer()
                    Text("\(b.members) عضو").font(.system(size: 11)).foregroundColor(Theme.muted)
                }
                .listRowBackground(Theme.card)
            }
            Text("بتشوف الأسماء والأعداد بس، مش بيانات الميس.")
                .font(.system(size: 11))
                .foregroundColor(Theme.muted)
                .listRowBackground(Theme.card)
        }

    }

    private func load() async {
        loading = true
        if let rows = await model.battalionMembers() {
            members = rows
        } else {
            members = []
            note = InvitesEngine.rosterMissing
        }
        invites = await model.openInvites()
        if await model.isAdmin() {
            admin = true
            codes = await model.adminCodes()
            battalions = await model.adminBattalions()
        }
        loading = false
    }

    private func invite(_ row: OfficerInviteRow) async {
        busy = true
        defer { busy = false }
        note = ""
        noteTone = .error
        if let problem = await model.createInvite(kind: "officer", officerRef: row.id,
                                                  name: row.name) {
            note = problem
        }
        await load()
    }

    private func copyCode(_ row: OfficerInviteRow) {
        copy(InvitesEngine.normalise(row.code))
    }

    /// بينسخ ويقول «اتنسخ» ثانية ونص، وبعدها بيمسح الرد. لو اتداس تاني في النص، الرد بيرجع يبدأ.
    private func copy(_ text: String) {
        guard Clipboard.copy(text) else { return }
        copiedNote = Clipboard.copied
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(Clipboard.feedbackSeconds * 1_000_000_000))
            copiedNote = ""
        }
    }

    /// The member row behind a list row: the discharge call needs the account, not just the name.
    private func askRemove(_ row: AdminMemberRow) {
        result = nil
        decision = .discharge(row)
    }

    private func inviteDeputy() async {
        busy = true
        defer { busy = false }
        note = ""
        noteTone = .error
        let name = deputyName.trimmingCharacters(in: .whitespaces)
        let taken = admins.map { $0.displayName } + deputyInvites.map { $0.displayName }
        if let problem = InvitesEngine.deputyNameProblem(name, taken: taken) {
            note = problem
            return
        }
        // الرقم اللي النائب هيتنسب له: لازم يكون في قايمة الضباط، ومفيش إرسال بلا رقم
        if let problem = InvitesEngine.deputyLinkProblem(deputyOfficerRef,
                                                         officerIDs: officers.map(\.id)) {
            note = problem
            return
        }
        if let problem = await model.createInvite(kind: "deputy", officerRef: deputyOfficerRef,
                                                  name: name) {
            note = problem
        } else {
            deputyName = ""
            deputyOfficerRef = ""
        }
        await load()
    }

    private func revoke(_ code: String) {
        result = nil
        decision = .revokeInvite(code)
    }

    private func revokeInviteNow(_ code: String) async {
        busy = true
        defer { busy = false }
        _ = await model.revokeInvite(code)
        await load()
    }

    /// التنبيه مفتوح على حالة فصل، ولا حاجة. والجملة اللي بتقول إن العضو مربوط بضابط
    /// بتتقال جوه نفس التنبيه، مش في رسالة تانية بعده.
    private var isDeciding: Bool {
        if case .none = decision { return false }
        return true
    }

    private var decisionTitle: String {
        switch decision {
        case .discharge(let target): return InvitesEngine.dischargeQuestion(target.name)
        case .revokeInvite: return InvitesEngine.revokeQuestion("الدعوة")
        case .revokeCode: return InvitesEngine.revokeQuestion("كود الكتيبة")
        case .none: return ""
        }
    }

    private var decisionMessage: String {
        switch decision {
        case .discharge(let target):
            guard target.linkedTo != nil else { return "" }
            return InvitesEngine.linkedAccountNote
        case .revokeInvite, .revokeCode, .none:
            return ""
        }
    }

    private func discharge(_ target: AdminMemberRow) async {
        busy = true
        defer { busy = false }
        note = ""
        let ok = await model.dischargeMember(userID: target.id, name: target.name)
        await load()
        if ok {
            // النتيجة في نفس التنبيه، مش تنبيه تاني بعده
            result = "تم فصل " + target.name + "."
        } else if model.error == nil {
            note = InvitesEngine.rosterMissing
        }
    }

    private func issueRecovery() async {
        busy = true
        defer { busy = false }
        recoveryNote = ""
        recoveryCode = nil
        let issued = await model.issueRecoveryCode(userID: recoveryFor)
        recoveryCode = issued.code
        if let problem = issued.problem {
            recoveryNote = problem
        } else if let name = members.first(where: { $0.userID == recoveryFor })?.displayName {
            recoveryNote = RecoveryCode.issueNote(name)
        }
    }

    private func makeCode() async {
        busy = true
        defer { busy = false }
        if await model.adminNewCode(note: newCodeNote) { newCodeNote = "" }
        codes = await model.adminCodes()
    }

    private func revokeAdmin(_ code: String) {
        result = nil
        decision = .revokeCode(code)
    }

    private func revokeAdminNow(_ code: String) async {
        busy = true
        defer { busy = false }
        _ = await model.adminRevokeCode(code)
        codes = await model.adminCodes()
    }
}

/// One officer on the roll as the members screen shows him: his name, what the list says about his
/// account, whether he still needs an invite, and the code when he has one.
struct OfficerInviteRow: Identifiable {
    let id: String
    let name: String
    let state: String
    let registered: Bool
    let needsInvite: Bool
    let code: String
    /// why his account cannot be cut loose from this screen, when it cannot
    let why: String?
}

struct OfficerInviteRowView: View {
    let row: OfficerInviteRow
    let busy: Bool
    let onInvite: () -> Void
    let onCopy: () -> Void
    let onRevoke: () -> Void

    private var stateColor: Color { row.registered ? Theme.green : Theme.muted }
    private var hasCode: Bool { !row.code.isEmpty }

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(row.name).font(.system(size: 14, weight: .semibold))
                    .foregroundColor(Theme.label)
                Spacer()
                Text(row.state)
                    .font(.system(size: 11))
                    .foregroundColor(stateColor)
                    .environment(\.layoutDirection, .leftToRight)
            }
            if let why = row.why {
                Text(why)
                    .font(.system(size: 10))
                    .foregroundColor(Theme.muted)
            }
            HStack(spacing: 12) {
                if row.needsInvite {
                    Button("دعوة", action: onInvite)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(Theme.terra)
                }
                if hasCode {
                    Button("انسخ الكود", action: onCopy)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(Theme.terra)
                    Button("إلغاء الكود", action: onRevoke)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(Theme.red)
                }
                Spacer()
            }
            .disabled(busy)
        }
    }
}

/// One manager on the list: a deputy he can discharge, or the reason the button is not there.
struct AdminMemberRow: Identifiable {
    let id: String
    let name: String
    let title: String
    /// الضابط اللي العضو مربوط بيه، بالاسم. `nil` معناه مفيش رقم أصلًا
    let linkedTo: String?
    let removable: Bool
    let why: String?
}

struct AdminMemberRowView: View {
    let row: AdminMemberRow
    let onRemove: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            if let linked = row.linkedTo {
                Text(linked)
                    .font(.system(size: 11))
                    .foregroundColor(Theme.muted)
                    .accessibilityIdentifier("members.linkedOfficer")
            }
            HStack {
                Text(row.title).font(.system(size: 13)).foregroundColor(Theme.label)
                Spacer()
                // صف عنده سبب (صاحب الكتيبة، أو حساب مربوط) مابيعرضش زرار خالص: زر شكله شغال
                // ومابيعملش حاجة أسوأ من مفيش زر
                if row.removable && row.why == nil {
                    // borderless: جوّه صف ليستة، الزرار الافتراضي بيتلمس مع الصف ومابيشغّلش
                    // العمل بتاعه — نفس اللي حصل في صفوف المزيد (bd69892). ران #227:
                    // «فصل» ظاهر وبيتلمس والتنبيه مابيطلعش (٢٦٠)
                    Button("فصل", action: onRemove)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(Theme.red)
                        .buttonStyle(.borderless)
                        .accessibilityIdentifier("member.remove.\(row.id)")
                }
            }
            if let why = row.why {
                Text(why).font(.system(size: 10)).foregroundColor(Theme.muted)
            }
        }
    }
}
