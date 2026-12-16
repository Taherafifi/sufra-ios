import SwiftUI

/// الشات: the battalion's own room, opened from a header button with a badge — not a tab, so
/// it never takes one of the five. Complaints filed from a screen land here as complaint
/// lines, and the answer is the decision.
///
/// What the room carries, the same four the web app carries: an @ that names someone and
/// counts on their badge, ticks showing how far a line of his own has got, a line saying who is
/// writing, and the manager's mute on an officer.
struct ChatView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss

    @State private var messages: [ChatMessage] = []
    @State private var receipts: [ChatReceipt] = []
    @State private var members: [ChatMember] = []
    @State private var typingNames: [String] = []
    @State private var draft = ""
    @State private var sending = false
    @State private var loading = true
    @State private var complaintsOnly = false
    @State private var mentionTargets: [String] = []
    @State private var lastTypingSent = Date.distantPast
    @State private var receiptsFor: Double?

    private var shown: [ChatMessage] {
        let all = ChatEngine.visible(messages)
        return complaintsOnly ? all.filter { ChatEngine.isComplaint($0) } : all
    }

    private var me: String { model.session?.uid ?? "" }
    private var isManager: Bool { (model.member?.role ?? "") != "officer" }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                VStack(spacing: 0) {
                    Toggle("الشكاوى بس", isOn: $complaintsOnly)
                        .font(.system(size: 12))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                    Divider()
                    ScrollViewReader { proxy in
                        ScrollView {
                            LazyVStack(alignment: .leading, spacing: 8) {
                                if loading && messages.isEmpty {
                                    ProgressView().tint(Theme.terra).padding()
                                }
                                if shown.isEmpty && !loading {
                                    Text(complaintsOnly ? "مفيش شكاوى." : "مفيش رسايل لسه.")
                                        .font(.system(size: 13))
                                        .foregroundColor(Theme.muted)
                                        .padding()
                                }
                                ForEach(shown) { message in
                                    bubble(message)
                                        .id(message.id)
                                }
                            }
                            .padding(12)
                        }
                        .scrollIndicators(.hidden)
                        .onChange(of: shown.count) { _ in
                            if let last = shown.last { proxy.scrollTo(last.id, anchor: .bottom) }
                        }
                    }
                    Divider()
                    if !ChatEngine.typingLine(typingNames).isEmpty {
                        Text(ChatEngine.typingLine(typingNames))
                            .font(.system(size: 11))
                            .foregroundColor(Theme.muted)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 16)
                            .padding(.top, 6)
                    }
                    HStack(spacing: 8) {
                        Menu {
                            if members.isEmpty {
                                Text("مفيش أعضاء")
                            } else {
                                ForEach(members) { member in
                                    Button("@" + member.displayName) {
                                        draft += (draft.isEmpty || draft.hasSuffix(" ") ? "" : " ") + "@" + member.displayName + " "
                                        if !mentionTargets.contains(member.userID) {
                                            mentionTargets.append(member.userID)
                                        }
                                    }
                                }
                            }
                        } label: {
                            Text("@")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundColor(Theme.terra)
                                .padding(8)
                                .background(Theme.gold.opacity(0.16))
                                .clipShape(Circle())
                        }
                        TextField("اكتب رسالة… اكتب @ لمنشن", text: $draft, axis: .vertical)
                            .lineLimit(1...4)
                            .textFieldStyle(.roundedBorder)
                            .accessibilityIdentifier("chat.input")
                            .onChange(of: draft) { _ in noteTyping() }
                        Button {
                            Task { await send() }
                        } label: {
                            Image(systemName: "paperplane.fill")
                                .foregroundColor(.white)
                                .padding(9)
                                .background(draft.trimmingCharacters(in: .whitespaces).isEmpty ? Theme.terra.opacity(0.4) : Theme.terra)
                                .clipShape(Circle())
                        }
                        .disabled(draft.trimmingCharacters(in: .whitespaces).isEmpty || sending)
                        .accessibilityIdentifier("chat.send")
                    }
                    .padding(10)
                    .background(Theme.card)
                }
            }
            .navigationTitle("الشات")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("تم") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink { ComplaintsView() } label: {
                        Label("سجل الشكاوى", systemImage: "exclamationmark.bubble")
                    }
                }
                if isManager && !members.isEmpty {
                    ToolbarItem(placement: .topBarTrailing) {
                        Menu {
                            ForEach(members) { member in
                                Button((member.muted ? "إلغاء كتم " : "اكتم ") + member.displayName) {
                                    Task {
                                        if await model.chatSetMuted(member.userID, !member.muted) {
                                            members = await model.chatMembers()
                                        }
                                    }
                                }
                            }
                        } label: {
                            Image(systemName: "person.2")
                        }
                    }
                }
            }
            .sheet(item: Binding(get: { receiptsFor.map { ReceiptTarget(id: $0) } },
                                 set: { receiptsFor = $0?.id })) { target in
                ReceiptsSheet(messageID: target.id, receipts: receipts, me: me)
                    .presentationDetents([.medium])
            }
            .task {
                await load()
                members = await model.chatMembers()
                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: 4_000_000_000)
                    await refreshLive()
                }
            }
        }
    }

    private func bubble(_ message: ChatMessage) -> some View {
        let mine = message.userID == me
        let complaint = ChatEngine.isComplaint(message)
        let named = ChatEngine.mentionsMe(message, me: me)
        let answersMe = ChatEngine.repliesToMe(message, in: messages, me: me)
        let tick = mine ? ChatEngine.tick(message.id, receipts: receipts, me: me) : .none
        return VStack(alignment: mine ? .trailing : .leading, spacing: 3) {
            HStack(spacing: 6) {
                if complaint {
                    Text("شكوى")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundColor(Theme.red)
                        .padding(.horizontal, 5).padding(.vertical, 1)
                        .background(Theme.red.opacity(0.12))
                        .clipShape(Capsule())
                }
                if named {
                    Text("ذكرك")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundColor(Theme.label)
                        .padding(.horizontal, 5).padding(.vertical, 1)
                        .background(Theme.gold.opacity(0.4))
                        .clipShape(Capsule())
                }
                if answersMe {
                    Text("رد عليك")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundColor(Theme.label)
                        .padding(.horizontal, 5).padding(.vertical, 1)
                        .background(Theme.gold)
                        .clipShape(Capsule())
                }
                Text(message.senderName)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(Theme.muted)
            }
            HStack(alignment: .bottom, spacing: 4) {
                if mine && !ChatEngine.tickText(tick).isEmpty {
                    Button {
                        receiptsFor = message.id
                    } label: {
                        Text(ChatEngine.tickText(tick))
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(tick == .read ? Theme.green : Theme.muted)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("chat.tick")
                }
                Text(message.body)
                    .font(.system(size: 14))
                    .foregroundColor(Theme.label)
                    .padding(.horizontal, 12).padding(.vertical, 8)
                    .background(mine ? Theme.gold.opacity(0.22) : Theme.card)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(named ? Theme.gold : Color.clear, lineWidth: 1)
                    )
            }
        }
        .frame(maxWidth: .infinity, alignment: mine ? .trailing : .leading)
    }

    private func load() async {
        loading = true
        messages = await model.chatMessages()
        loading = false
        let newest = messages.map { $0.id }.max() ?? 0
        UserDefaults.standard.set(newest, forKey: ChatEngine.seenKey)
        await model.chatMarkRead()
        receipts = await model.chatReceipts()
    }

    /// The quiet refresh: who is writing, and how far his lines have got.
    private func refreshLive() async {
        typingNames = await model.chatTypingNow()
        receipts = await model.chatReceipts()
    }

    /// Tells the room he is writing, no more often than the server needs it.
    private func noteTyping() {
        guard !draft.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        guard Date().timeIntervalSince(lastTypingSent) > 3 else { return }
        lastTypingSent = Date()
        Task { await model.chatSetTyping() }
    }

    private func send() async {
        let text = draft
        let mentions = mentionTargets
        draft = ""
        mentionTargets = []
        sending = true
        let ok = await model.chatSend(text, mentions: mentions)
        sending = false
        if ok {
            await load()
        } else {
            draft = text
            mentionTargets = mentions
        }
    }
}

/// سجل الشكاوى: every complaint filed from «في حاجة غلط؟», with the four states the web app
/// keeps — مفتوحة، اتحلت، اترفضت، مقفولة — and the decision written back into the chat as a
/// reply to the complaint so the officer reads it where he filed it.
struct ComplaintsView: View {
    @EnvironmentObject var model: AppModel

    @State private var messages: [ChatMessage] = []
    @State private var filter = "all"
    @State private var noteDraft: [String: String] = [:]
    @State private var busy = false

    private var decisions: [String: ComplaintDecision] { model.complaintDecisions }

    private var rows: [Complaint] {
        let all = ChatEngine.complaints(messages).map { ChatEngine.parsed($0) }
        switch filter {
        case "open": return all.filter { ChatEngine.state(decisions, ref: $0.ref).isOpen }
        case "done": return all.filter { ChatEngine.state(decisions, ref: $0.ref) == .done }
        case "rejected": return all.filter { ChatEngine.state(decisions, ref: $0.ref) == .rejected }
        case "closed": return all.filter { ChatEngine.state(decisions, ref: $0.ref) == .closed }
        default: return all
        }
    }

    private var openCount: Int {
        ChatEngine.complaints(messages).map { ChatEngine.parsed($0) }
            .filter { ChatEngine.state(decisions, ref: $0.ref).isOpen }.count
    }

    var body: some View {
        ScreenList("complaints.root") {
            Section {
                Picker("الحالة", selection: $filter) {
                    Text("الكل").tag("all")
                    Text("مفتوحة").tag("open")
                    Text("اتحلت").tag("done")
                    Text("اترفضت").tag("rejected")
                    Text("مقفولة").tag("closed")
                }
                .pickerStyle(.menu)
                .listRowBackground(Theme.card)
                CardBox {
                    TextLine(label: "شكاوى", value: "\(ChatEngine.complaints(messages).count)")
                    TextLine(label: "مفتوحة", value: "\(openCount)")
                }
                .listRowBackground(Theme.card)
            }

            Section {
                if rows.isEmpty {
                    Text("مفيش شكاوى في الحالة دي.").font(.system(size: 13)).foregroundColor(Theme.muted)
                        .listRowBackground(Theme.card)
                } else {
                    ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                        complaintRow(row)
                    }
                }
            } header: {
                Text("الشكاوى والاعتراضات")
            }

            if let err = model.error {
                Section {
                    Text(err).font(.system(size: 13)).foregroundColor(Theme.red)
                        .listRowBackground(Color.clear)
                }
            }
        }
        .navigationTitle("سجل الشكاوى")
        .navigationBarTitleDisplayMode(.inline)
        .task { messages = await model.chatMessages() }
    }

    @ViewBuilder
    private func complaintRow(_ row: Complaint) -> some View {
        let state = ChatEngine.state(decisions, ref: row.ref)
        let answer = messages.first { $0.replyTo == row.messageID && !$0.deleted }
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(row.officer.isEmpty ? row.kind : row.officer)
                    .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.label)
                Spacer()
                Text(state.label)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(state.isOpen ? Theme.red : (state == .done ? Theme.green : Theme.muted))
            }
            Text(row.kind + (row.mealRef.isEmpty ? "" : " · وجبة " + row.mealRef))
                .font(.system(size: 11)).foregroundColor(Theme.muted)
            if !row.note.isEmpty {
                Text(row.note).font(.system(size: 12)).foregroundColor(Theme.label)
            }
            Text(row.ref + " · " + row.sent)
                .font(.system(size: 10)).foregroundColor(Theme.muted)
                .environment(\.layoutDirection, .leftToRight)
            if let answer {
                Text("الرد: " + answer.body)
                    .font(.system(size: 11)).foregroundColor(Theme.terra)
            }
            if !state.isOpen, let d = decisions[row.ref], !d.note.isEmpty {
                Text("قرار: " + d.note).font(.system(size: 11)).foregroundColor(Theme.muted)
            }

            TextField("ملاحظة القرار (اختياري)",
                      text: Binding(get: { noteDraft[row.ref] ?? "" },
                                    set: { noteDraft[row.ref] = $0 }))
                .font(.system(size: 12))
                .textFieldStyle(.roundedBorder)

            HStack(spacing: 8) {
                ForEach([ComplaintState.done, .rejected, .closed, .open], id: \.rawValue) { target in
                    Button(target.label) {
                        Task { await decide(row, target) }
                    }
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(state == target ? .white : Theme.terra)
                    .padding(.horizontal, 8).padding(.vertical, 5)
                    .background(state == target ? Theme.terra : Theme.gold.opacity(0.16))
                    .clipShape(Capsule())
                    .buttonStyle(.plain)
                    .disabled(busy)
                }
            }
        }
        .padding(.vertical, 3)
        .listRowBackground(Theme.card)
    }

    private func decide(_ row: Complaint, _ state: ComplaintState) async {
        busy = true
        let note = (noteDraft[row.ref] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let ok = await model.setComplaintState(ref: row.ref, state: state,
                                               note: note, replyTo: row.messageID)
        busy = false
        if ok {
            noteDraft[row.ref] = ""
            messages = await model.chatMessages()
        }
    }
}

/// A message id that can drive a sheet.
struct ReceiptTarget: Identifiable {
    let id: Double
}

/// شوف مين شاف: who read the line, who only had it delivered, and who has not had it at all.
struct ReceiptsSheet: View {
    let messageID: Double
    let receipts: [ChatReceipt]
    let me: String

    private var breakdown: (seen: [String], delivered: [String], notDelivered: [String]) {
        ChatEngine.receiptBreakdown(messageID, receipts: receipts, me: me)
    }

    var body: some View {
        NavigationStack {
            ScreenList("chat.receipts") {
                Section {
                    if breakdown.seen.isEmpty && breakdown.delivered.isEmpty && breakdown.notDelivered.isEmpty {
                        Text("مفيش حد تاني في الشات لسه.").font(.system(size: 12)).foregroundColor(Theme.muted)
                            .listRowBackground(Theme.card)
                    }
                    group("شافها", breakdown.seen, Theme.green)
                    group("وصلت وما اتشافتش", breakdown.delivered, Theme.gold)
                    group("لسه ما وصلتش", breakdown.notDelivered, Theme.red)
                } header: {
                    Text("الرسالة دي")
                }
            }
            .navigationTitle("شوف مين شاف")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    @ViewBuilder
    private func group(_ title: String, _ names: [String], _ tint: Color) -> some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 12, weight: .semibold)).foregroundColor(tint)
                Text(names.isEmpty ? "—" : names.joined(separator: "، "))
                    .font(.system(size: 12)).foregroundColor(Theme.label)
            }
            Spacer()
            Text("\(names.count)").font(.system(size: 12, weight: .semibold)).foregroundColor(Theme.muted)
                .environment(\.layoutDirection, .leftToRight)
        }
        .listRowBackground(Theme.card)
    }
}
