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
    @State private var removing: BattalionMember?
    @State private var note = ""
    @State private var admin = false
    @State private var codes: [AdminCode] = []
    @State private var battalions: [AdminBattalion] = []
    @State private var newCodeNote = ""

    private var isOwner: Bool { model.member?.role == "owner" }
    private var isManager: Bool { (model.member?.role ?? "officer") != "officer" }

    private var officers: [Officer] { model.doc.officers }
    private var admins: [BattalionMember] { members.filter { $0.role != "officer" } }
    private var deputyInvites: [Invite] { invites.filter { $0.kind == "deputy" } }

    var body: some View {
        ScreenList("members.root") {
            Section {
                ForEach(officers) { officer in
                    let member = members.first { $0.officerRef == officer.id }
                    let invite = invites.first { $0.kind == "officer" && $0.officerRef == officer.id }
                    VStack(alignment: .leading, spacing: 5) {
                        HStack {
                            Text(officer.name).font(.system(size: 14, weight: .semibold))
                                .foregroundColor(Theme.label)
                            Spacer()
                            Text(InvitesEngine.officerState(registered: member != nil, invite: invite))
                                .font(.system(size: 11))
                                .foregroundColor(member != nil ? Theme.green : Theme.muted)
                                .environment(\.layoutDirection, .leftToRight)
                        }
                        HStack(spacing: 12) {
                            if member == nil && invite == nil {
                                Button("دعوة") { Task { await invite(officer) } }
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(Theme.terra)
                            }
                            if let invite {
                                Button("انسخ الكود") { UIPasteboard.general.string = InvitesEngine.normalise(invite.code) }
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(Theme.terra)
                                Button("إلغاء الكود") { Task { await revoke(invite.code) } }
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(Theme.red)
                            }
                            Spacer()
                        }
                        .disabled(busy)
                    }
                    .listRowBackground(Theme.card)
                }
            } header: {
                Text("الضباط والدعوات")
            } footer: {
                Text(InvitesEngine.expiryNote)
            }

            if !admins.isEmpty {
                Section {
                    ForEach(admins) { member in
                        HStack {
                            Text(member.displayName + " (" + InvitesEngine.roleLabel(member.role) + ")")
                                .font(.system(size: 13)).foregroundColor(Theme.label)
                            Spacer()
                            if member.role == "deputy" && isOwner {
                                Button("فصل") { removing = member }
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(Theme.red)
                            }
                        }
                        .listRowBackground(Theme.card)
                    }
                    ForEach(deputyInvites) { invite in
                        VStack(alignment: .leading, spacing: 4) {
                            Text("دعوة نائب: " + invite.displayName)
                                .font(.system(size: 13)).foregroundColor(Theme.label)
                            HStack(spacing: 12) {
                                Text(InvitesEngine.display(invite.code))
                                    .font(.system(size: 12)).foregroundColor(Theme.muted)
                                    .environment(\.layoutDirection, .leftToRight)
                                Button("انسخ") { UIPasteboard.general.string = InvitesEngine.normalise(invite.code) }
                                    .font(.system(size: 12, weight: .semibold)).foregroundColor(Theme.terra)
                                Button("إلغاء") { Task { await revoke(invite.code) } }
                                    .font(.system(size: 12, weight: .semibold)).foregroundColor(Theme.red)
                            }
                        }
                        .listRowBackground(Theme.card)
                    }
                    if isOwner {
                        FieldRow(label: "اسم النائب", text: $deputyName)
                            .listRowBackground(Theme.card)
                        Button("+ دعوة نائب مسؤول ميس") {
                            Task { await inviteDeputy() }
                        }
                        .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.terra)
                        .disabled(busy || deputyName.trimmingCharacters(in: .whitespaces).isEmpty)
                        .listRowBackground(Theme.card)
                    }
                } header: {
                    Text("المسؤولون")
                }
            }

            if !note.isEmpty {
                Section {
                    Text(note).font(.system(size: 12)).foregroundColor(Theme.terra)
                        .listRowBackground(Theme.card)
                }
            }

            if let err = model.error {
                Section {
                    Text(err).font(.system(size: 13)).foregroundColor(Theme.red)
                        .listRowBackground(Color.clear)
                }
            }

            if admin {
                adminSection
            }
        }
        .refreshable { await load() }
        .task { await load() }
        .navigationTitle("الدعوات والأعضاء")
        .navigationBarTitleDisplayMode(.inline)
        .alert(InvitesEngine.dischargeQuestion(removing?.displayName ?? ""), isPresented: Binding(
            get: { removing != nil },
            set: { if !$0 { removing = nil } }
        )) {
            Button("فصل", role: .destructive) { Task { await discharge() } }
            Button("إلغاء", role: .cancel) { removing = nil }
        }
    }

    @ViewBuilder
    private var adminSection: some View {
        Section {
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
                        Button("انسخ") { UIPasteboard.general.string = InvitesEngine.normalise(code.code) }
                            .font(.system(size: 12, weight: .semibold)).foregroundColor(Theme.terra)
                        Button("إلغاء") { Task { await revokeAdmin(code.code) } }
                            .font(.system(size: 12, weight: .semibold)).foregroundColor(Theme.red)
                    }
                }
                .listRowBackground(Theme.card)
            }
            FieldRow(label: "ملاحظة للكود (مثلاً اسم الكتيبة)", text: $newCodeNote)
                .listRowBackground(Theme.card)
            Button("كوّد كتيبة جديدة") { Task { await makeCode() } }
                .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.terra)
                .listRowBackground(Theme.card)
        } header: {
            Text("لوحة الأدمن — الأكواد")
        }

        Section {
            ForEach(battalions) { b in
                HStack {
                    Text(b.name).font(.system(size: 13)).foregroundColor(Theme.label)
                    Spacer()
                    Text("\(b.members) عضو").font(.system(size: 11)).foregroundColor(Theme.muted)
                }
                .listRowBackground(Theme.card)
            }
        } header: {
            Text("الكتائب (\(battalions.count))")
        } footer: {
            Text("بتشوف الأسماء والأعداد بس، مش بيانات الميس.")
        }
    }

    private func load() async {
        loading = true
        members = await model.battalionMembers()
        invites = await model.openInvites()
        if await model.isAdmin() {
            admin = true
            codes = await model.adminCodes()
            battalions = await model.adminBattalions()
        }
        loading = false
    }

    private func invite(_ officer: Officer) async {
        busy = true
        defer { busy = false }
        note = ""
        if let problem = await model.createInvite(kind: "officer", officerRef: officer.id,
                                                  name: officer.name) {
            note = problem
        }
        await load()
    }

    private func inviteDeputy() async {
        busy = true
        defer { busy = false }
        note = ""
        let name = deputyName.trimmingCharacters(in: .whitespaces)
        if let problem = await model.createInvite(kind: "deputy", officerRef: nil, name: name) {
            note = problem
        } else {
            deputyName = ""
        }
        await load()
    }

    private func revoke(_ code: String) async {
        busy = true
        defer { busy = false }
        _ = await model.revokeInvite(code)
        await load()
    }

    private func discharge() async {
        guard let member = removing else { return }
        busy = true
        defer { busy = false }
        _ = await model.dischargeMember(userID: member.userID, name: member.displayName)
        removing = nil
        await load()
    }

    private func makeCode() async {
        busy = true
        defer { busy = false }
        if await model.adminNewCode(note: newCodeNote) { newCodeNote = "" }
        codes = await model.adminCodes()
    }

    private func revokeAdmin(_ code: String) async {
        busy = true
        defer { busy = false }
        _ = await model.adminRevokeCode(code)
        codes = await model.adminCodes()
    }
}
