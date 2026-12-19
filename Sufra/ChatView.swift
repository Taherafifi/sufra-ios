import SwiftUI
import UIKit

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
    /// the line he is answering, shown above the composer until he sends or cancels
    @State private var replyTarget: ChatMessage?
    /// the line a quoted block jumped to, lit for a moment so he can find it
    @State private var flashID: Double?
    /// the meal a chip opens
    @State private var mealRef: String?
    @State private var filingComplaint = false
    /// بيلحق آخر سطر؟ بينزل لما يطلع يقرا فوق، ويرجع لما يدوس «رسايل جديدة».
    @State private var following = true
    /// السطور اللي نزلت وهو بيقرا فوق، عشان متضيعش عليه مكانه
    @State private var pendingNew = 0
    /// نقرة على «رسايل جديدة» بتنزّل الشاشة على آخر سطر
    @State private var scrollTick = 0

    /// What the demo says instead of sending: one line, and it names the way in.
    private var demoNote: some View {
        Text("دي رسايل مثال — الشات بيفتح لما تسجل دخول بكتيبتك.")
            .font(.system(size: 12)).foregroundColor(Theme.muted)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
    }

    /// Every sample line is marked, so no one reads an example as a real message.
    private var exampleTag: some View {
        Text("مثال")
            .font(.system(size: 9, weight: .semibold))
            .foregroundColor(Theme.gold)
            .padding(.horizontal, 6).padding(.vertical, 2)
            .background(Theme.gold.opacity(0.14))
            .clipShape(Capsule())
    }

    private var shown: [ChatMessage] {
        let all = isDemo ? DemoChat.messages : ChatEngine.visible(messages)
        return complaintsOnly ? all.filter { ChatEngine.isComplaint($0) } : all
    }

    private var me: String { model.session?.uid ?? "" }
    /// The demo has no chat behind it: the lines below are examples and the composer says so,
    /// rather than accepting a message that goes nowhere.
    private var isDemo: Bool { model.session?.access == "demo" }
    /// A manager is an owner or a deputy. It used to be «anyone who is not an officer», which made
    /// an account with no member row at all a manager: it saw the mute controls and the receipts.
    /// The same set the gate uses, so the two cannot drift.
    private var isManager: Bool { RootGate.managerRoles.contains(model.member?.role ?? "") }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                VStack(spacing: 0) {
                    if isDemo { demoNote }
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
                                    if isDemo { exampleTag }
                                    bubble(message, proxy: proxy)
                                        .padding(3)
                                        .background(flashID == message.id
                                                    ? Theme.gold.opacity(0.35) : Color.clear)
                                        .clipShape(RoundedRectangle(cornerRadius: 10))
                                        .id(message.id)
                                }
                            }
                            .padding(12)
                        }
                        .scrollIndicators(.hidden)
                        .onChange(of: shown.count) { _ in
                            guard following else { return }
                            if let last = shown.last { proxy.scrollTo(last.id, anchor: .bottom) }
                        }
                        .onChange(of: scrollTick) { _ in
                            if let last = shown.last {
                                withAnimation { proxy.scrollTo(last.id, anchor: .bottom) }
                            }
                        }
                        // أي سحب منه معناها إنه بيقرا فوق، فبنبطّل نزقّه لآخر سطر
                        .simultaneousGesture(DragGesture(minimumDistance: 10)
                            .onChanged { _ in following = false })
                    }
                    if pendingNew > 0 {
                        Button {
                            pendingNew = 0
                            following = true
                            scrollTick += 1
                        } label: {
                            Text(pendingNew == 1 ? "رسالة جديدة" : "\(pendingNew) رسايل جديدة")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(Theme.bg)
                                .padding(.horizontal, 12).padding(.vertical, 6)
                                .background(Theme.terra)
                                .clipShape(Capsule())
                        }
                        .padding(.top, 6)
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
                    if let replyTarget {
                        HStack(spacing: 8) {
                            VStack(alignment: .leading, spacing: 1) {
                                Text("رد على " + replyTarget.senderName)
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(Theme.terra)
                                Text(ChatEngine.replyPreview(replyTarget.body))
                                    .font(.system(size: 11))
                                    .foregroundColor(Theme.muted)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 0)
                            Button {
                                self.replyTarget = nil
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(Theme.muted)
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("chat.cancelReply")
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Theme.card2)
                    }
                    HStack(spacing: 8) {
                        Menu {
                            if members.isEmpty {
                                Text("مفيش أعضاء")
                            } else {
                                // المنشن حركة كمان: المفصول مابيتنشنش، واسمه ورسايله لسه في الشات
                                ForEach(members.filter { !$0.discharged }) { member in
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
                            .disabled(isDemo)
                            .onChange(of: draft) { _ in noteTyping() }
                        Button {
                            Task { await send() }
                        } label: {
                            Image(systemName: "paperplane.fill")
                                .foregroundColor(Theme.onAction)
                                .padding(9)
                                .background(draft.trimmingCharacters(in: .whitespaces).isEmpty ? Theme.action.opacity(0.4) : Theme.action)
                                .clipShape(Circle())
                        }
                        .disabled(draft.trimmingCharacters(in: .whitespaces).isEmpty || sending || isDemo)
                        .accessibilityIdentifier("chat.send")
                    }
                    .padding(10)
                    .background(Theme.card)
                }
                .sheet(item: Binding(get: { mealRef.map { MealRefTarget(id: $0) } },
                                     set: { if $0 == nil { mealRef = nil } })) { target in
                    MealRefSheet(mealID: target.id)
                        .environmentObject(model)
                }
                .sheet(isPresented: $filingComplaint) {
                    ComplaintFormView()
                        .environmentObject(model)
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
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        filingComplaint = true
                    } label: {
                        Label("في حاجة غلط؟", systemImage: "exclamationmark.triangle")
                    }
                    .accessibilityIdentifier("chat.complain")
                }
                if isManager && !members.isEmpty {
                    ToolbarItem(placement: .topBarTrailing) {
                        Menu {
                            // المفصول مابيتكتمش: قايمة الحركة بس هي اللي بتستبعده، والقراءة
                            // (اسمه ورسايله) بتفضل زي ما هي
                            ForEach(members.filter { !$0.discharged }) { member in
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
                    await pollRoom()
                }
            }
        }
    }

    private func bubble(_ message: ChatMessage, proxy: ScrollViewProxy) -> some View {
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
                if members.contains(where: { $0.discharged && $0.displayName == message.senderName }) {
                    Text("مفصول")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundColor(Theme.muted)
                        .padding(.horizontal, 5).padding(.vertical, 1)
                        .background(Theme.muted.opacity(0.14))
                        .clipShape(Capsule())
                        .accessibilityIdentifier("chat.discharged")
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
                VStack(alignment: .leading, spacing: 4) {
                    if let parent = message.replyTo {
                        Button {
                            jump(to: parent, proxy: proxy)
                        } label: {
                            quotedBlock(parent)
                        }
                        .buttonStyle(.plain)
                    }
                    bodyContent(message)
                }
                .padding(.horizontal, 12).padding(.vertical, 8)
                .background(mine ? Theme.gold.opacity(0.22) : Theme.card)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(named ? Theme.gold : Color.clear, lineWidth: 1)
                )
                .contextMenu {
                    Button {
                        replyTarget = message
                    } label: {
                        Label("رد", systemImage: "arrowshape.turn.up.left")
                    }
                    Button {
                        Clipboard.copy(message.body)
                    } label: {
                        Label("نسخ النص", systemImage: "doc.on.doc")
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: mine ? .trailing : .leading)
    }

    private func load() async {
        if isDemo {
            messages = DemoChat.messages
            loading = false
            return
        }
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

    /// بيسأل عن السطور اللي بعد آخر رقم عنده، وبيلمّها على اللي على الشاشة.
    ///
    /// لو هو طالع يقرا فوق، مابنزقّوش لتحت: بنعدّ اللي وصل ونعرضله زرار يرجع بيه لآخر سطر.
    private func pollRoom() async {
        guard !isDemo else { return }
        let base = ChatLive.newest(messages)
        guard base > 0 else { return }
        let incoming = await model.chatMessages(after: base)
        let fresh = ChatLive.fresh(messages, incoming)
        guard !fresh.isEmpty else { return }
        messages = ChatLive.merge(messages, incoming)
        UserDefaults.standard.set(ChatLive.newest(messages), forKey: ChatEngine.seenKey)
        await model.chatMarkRead()
        if !following { pendingNew += fresh.count }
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
        let target = replyTarget?.id
        draft = ""
        mentionTargets = []
        sending = true
        let ok = await model.chatSend(text, mentions: mentions, replyTo: target)
        sending = false
        if ok {
            replyTarget = nil
            following = true
            pendingNew = 0
            await load()
        } else {
            draft = text
            mentionTargets = mentions
        }
    }

    /// The quoted block above a reply: who said it, and what it said.
    @ViewBuilder
    private func quotedBlock(_ parentID: Double) -> some View {
        let parent = messages.first { $0.id == parentID }
        VStack(alignment: .leading, spacing: 1) {
            Text(parent?.senderName ?? "رسالة")
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(Theme.terra)
            Text(ChatEngine.quotedText(parent))
                .font(.system(size: 11))
                .foregroundColor(Theme.muted)
                .lineLimit(1)
        }
        .padding(.leading, 7)
        .padding(.vertical, 2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.terra.opacity(0.06))
        .overlay(alignment: .leading) {
            Rectangle().fill(Theme.terra).frame(width: 2)
        }
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }

    /// The line itself: the words as written, with the id of a meal named in it as a chip.
    private func bodyContent(_ message: ChatMessage) -> some View {
        let segments = ChatEngine.segments(message.body)
        return VStack(alignment: .leading, spacing: 4) {
            ForEach(Array(segments.enumerated()), id: \.offset) { _, segment in
                switch segment {
                case .text(let text):
                    if !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Text(text)
                            .font(.system(size: 14))
                            .foregroundColor(Theme.label)
                            .multilineTextAlignment(.leading)
                    }
                case .meal(let id):
                    Button {
                        mealRef = id
                    } label: {
                        Text(id)
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(Theme.label)
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(Theme.gold)
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    /// Takes him to the line a reply quotes, fetching it when it is older than what the chat holds,
    /// and lights it for a moment.
    private func jump(to id: Double, proxy: ScrollViewProxy) {
        if messages.contains(where: { $0.id == id }) {
            light(id, proxy: proxy)
            return
        }
        Task {
            guard let older = await model.chatMessage(id: id) else { return }
            if !messages.contains(where: { $0.id == older.id }) {
                messages.append(older)
                messages.sort { $0.id < $1.id }
            }
            light(id, proxy: proxy)
        }
    }

    private func light(_ id: Double, proxy: ScrollViewProxy) {
        flashID = id
        withAnimation(.easeInOut(duration: 0.25)) {
            proxy.scrollTo(id, anchor: .center)
        }
        Task {
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            if flashID == id { flashID = nil }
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
    /// the meal a complaint names, opened from its row
    @State private var mealRef: String?

    private var decisions: [String: ComplaintDecision] { model.complaintDecisions }

    /// أزرار القرار للمسؤول بس، مش لكل عضو
    private var canDecide: Bool { ChatEngine.canDecide(role: model.member?.role ?? "officer") }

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
            // ١٧٤: رسالة الرفض فوق، عند عين اللي بيدوس
            // الشاشة: ComplaintsView
            if let err = model.error {
            KitSection {
            Text(err).font(.system(size: 13)).foregroundColor(Theme.red)
            .listRowBackground(Color.clear)
            }
            
            }
            // اللوحة: صف «الحالة» كارت واضح، و«الكل» زرار عنابي باين إنه بيتداس، وقبله قمع.
            HStack(spacing: 10) {
                Text("الحالة")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Theme.label)
                Spacer(minLength: 0)
                Menu {
                    ForEach(Self.filters, id: \.0) { f in
                        Button(f.1) { filter = f.0 }
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "line.3.horizontal.decrease")
                            .font(.system(size: 10, weight: .bold))
                        Text(filterLabel)
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundColor(Theme.onPanel)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(Theme.terra))
                }
                .accessibilityIdentifier("complaints.filter")
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(RoundedRectangle(cornerRadius: 14).fill(Theme.card))
            .listRowBackground(Color.clear)

            // اللوحة: الرقمين كارت عنابي واحد، عمودين، خط كبير، وخط فاصل بينهم.
            HStack(spacing: 0) {
                countCell("شكاوى", totalCount)
                Rectangle()
                    .fill(Theme.gold.opacity(0.35))
                    .frame(width: 1, height: 38)
                countCell("مفتوحة", openCount)
            }
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity)
            .background(RoundedRectangle(cornerRadius: 16).fill(Theme.panel))
            .listRowBackground(Color.clear)
            .accessibilityIdentifier("complaints.counts")

            // اللوحة: عنوان القسم بشرطة عنابي قبله.
            SectionHead(title: "الشكاوى والاعتراضات", tint: Theme.terra)
                .padding(.horizontal, 4)
                .listRowBackground(Color.clear)

            if rows.isEmpty {
                // اللوحة: كارت بحدود متقطّعة، علامة صح هادية في دايرة، ونص في النص.
                VStack(spacing: 10) {
                    ZStack {
                        Circle()
                            .fill(Theme.green.opacity(0.14))
                            .frame(width: 46, height: 46)
                        Image(systemName: "checkmark")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundColor(Theme.green)
                    }
                    Text("مفيش شكاوى في الحالة دي.")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(Theme.label)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 22)
                .background(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(Theme.hairline, style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                )
                .listRowBackground(Color.clear)
                .accessibilityIdentifier("complaints.empty")
            } else {
                KitSection {
                    ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                        complaintRow(row)
                    }
                }
            }


        }
        .navigationTitle("سجل الشكاوى")
        .navigationBarTitleDisplayMode(.inline)
        .task { messages = await model.chatMessages() }
        .sheet(item: Binding(get: { mealRef.map { MealRefTarget(id: $0) } },
                             set: { if $0 == nil { mealRef = nil } })) { target in
            MealRefSheet(mealID: target.id)
                .environmentObject(model)
        }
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
            HStack(spacing: 8) {
                Text(row.kind + (row.mealRef.isEmpty ? "" : " · وجبة " + row.mealRef))
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                if !row.mealRef.isEmpty {
                    Button {
                        mealRef = row.mealRef
                    } label: {
                        Text("افتح الوجبة").font(.system(size: 11, weight: .semibold))
                            .foregroundColor(Theme.terra)
                    }
                    .buttonStyle(.plain)
                }
            }
            if !row.note.isEmpty {
                Text(row.note).font(.system(size: 12)).foregroundColor(Theme.label)
            }
            // المرجع «WC-…» مقصود إنه يبان: هو اللي بيربط الشكوى بالرد اللي بيتبعت في الشات
            // («مرجع الشكوى: …»). اللي مش مقصود هو الوقت الخام بصيغة ISO.
            Text(row.ref + " · " + ChatEngine.sentLabel(row.sent))
                .font(.system(size: 10)).foregroundColor(Theme.muted)
            if let answer {
                Text("الرد: " + answer.body)
                    .font(.system(size: 11)).foregroundColor(Theme.terra)
            }
            if !state.isOpen, let d = decisions[row.ref], !d.note.isEmpty {
                Text("قرار: " + d.note).font(.system(size: 11)).foregroundColor(Theme.muted)
            }

            if canDecide {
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
            } else {
                Text("القرار في الشكوى بيتكتب من مسؤول الكتيبة.")
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
            }
        }
        .padding(.vertical, 3)
        .listRowBackground(Theme.card)
    }

    private static let filters: [(String, String)] = [
        ("all", "الكل"), ("open", "مفتوحة"), ("done", "اتحلت"),
        ("rejected", "اترفضت"), ("closed", "مقفولة")
    ]
    private var filterLabel: String {
        Self.filters.first { $0.0 == filter }?.1 ?? "الكل"
    }
    private var totalCount: Int { ChatEngine.complaints(messages).count }

    private func countCell(_ label: String, _ value: Int) -> some View {
        VStack(spacing: 6) {
            Text(label)
                .font(.system(size: 12))
                .foregroundColor(Theme.onPanel.opacity(0.82))
            Text("\(value)")
                .font(.system(size: 30, weight: .bold))
                .foregroundColor(Theme.onPanel)
        }
        .frame(maxWidth: .infinity)
    }

    private func decide(_ row: Complaint, _ state: ComplaintState) async {
        busy = true
        let note = (noteDraft[row.ref] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let ok = await model.setComplaintState(ref: row.ref, state: state,
                                               note: note, replyTo: row.messageID)
        busy = false
        if ok { noteDraft[row.ref] = "" }
        // بنقرا الشات تاني مهما كانت نتيجة الحفظ: لو اترفض مفيش جديد فمفيش ضرر، ولو اتم والرد
        // مش مفهوم، الحالة بتتغير على الضغطة بدل ما تستنى سحب يدوي.
        messages = await model.chatMessages()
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
                KitSection("الرسالة دي") {
                    if breakdown.seen.isEmpty && breakdown.delivered.isEmpty && breakdown.notDelivered.isEmpty {
                        Text("مفيش حد تاني في الشات لسه.").font(.system(size: 12)).foregroundColor(Theme.muted)
                            .listRowBackground(Theme.card)
                    }
                    group("شافها", breakdown.seen, Theme.green)
                    group("وصلت وما اتشافتش", breakdown.delivered, Theme.gold)
                    group("لسه ما وصلتش", breakdown.notDelivered, Theme.red)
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

/// A meal id that can drive a sheet.
struct MealRefTarget: Identifiable {
    let id: String
}

/// The meal a chat line names, opened from its chip or from «افتح الوجبة» in the complaints log.
/// The app holds one battalion's document, so a meal that is not in it is said to be missing
/// rather than shown as something it is not.
struct MealRefSheet: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    let mealID: String

    private var meal: Meal? { model.doc.meals.first { $0.id == mealID } }

    var body: some View {
        if let meal {
            MealDetailsSheet(opened: meal)
        } else {
            NavigationStack {
                ScreenList("mealref.missing") {
                    KitSection("مرجع وجبة") {
                        Text("الوجبة \(mealID) مش في البيانات المحمّلة هنا.")
                            .font(.system(size: 13)).foregroundColor(Theme.muted)
                            .listRowBackground(Theme.card)
                        Button {
                            Task { await model.loadInventory() }
                        } label: {
                            Text("حدّث البيانات").font(.system(size: 14, weight: .semibold))
                                .foregroundColor(Theme.terra)
                        }
                        .listRowBackground(Theme.card)
                    Text("لو الوجبة في كتيبة تانية، مش هتظهر هنا: الشاشة دي بتقرا بيانات كتيبتك.")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.muted)
                        .listRowBackground(Theme.card)
                }

                }
                .navigationTitle("مرجع وجبة")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("إغلاق") { dismiss() }
                            .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.terra)
                    }
                }
            }
        }
    }
}

/// في حاجة غلط؟: he picks the line he thinks is wrong, says why, and it goes into the chat as the
/// same complaint line the web app files, so the manager's log reads it the same from both.
struct ComplaintFormView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss

    @State private var picked = ""
    @State private var why = ""
    @State private var sending = false
    @State private var note = ""

    private struct Choice: Identifiable { let id: String; let label: String }

    /// آخر كام وجبة بتظهر في القايمة. الباقي بيتقال في سطر تحت الاختيار.
    static let recentCount = 12

    private var choices: [Choice] {
        let recent = model.doc.meals.sorted { $0.date > $1.date }.prefix(ComplaintFormView.recentCount)
        var out = recent.map { meal in
            Choice(id: meal.id, label: "وجبة " + meal.name + " · " + HomeEngine.dayLabel(meal.date))
        }
        out.append(Choice(id: "", label: "الحساب كله أو حاجة تانية"))
        return out
    }

    private var pickedMeal: Meal? { model.doc.meals.first { $0.id == picked } }

    var body: some View {
        NavigationStack {
            ScreenList("complaint.form") {
                KitSection("في حاجة غلط في إيه؟") {
                    Picker("السطر الغلط", selection: $picked) {
                        ForEach(choices) { choice in
                            Text(choice.label).tag(choice.id)
                        }
                    }
                    .pickerStyle(.menu)
                    .listRowBackground(Theme.card)
                    if let cut = ListCut.line(shown: ComplaintFormView.recentCount,
                                              total: model.doc.meals.count,
                                              side: .last, unit: "وجبة") {
                        Text(cut)
                            .font(.system(size: 11))
                            .foregroundColor(Theme.muted)
                            .listRowBackground(Theme.card)
                    }
                    Text("اختار السطر الغلط، واكتب السبب، وبعدها ابعته للمسؤول.")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.muted)
                        .listRowBackground(Theme.card)
                }


                KitSection("السبب") {
                    TextField("اكتب اللي شايفه غلط...", text: $why, axis: .vertical)
                        .lineLimit(3...6)
                        .font(.system(size: 13))
                        .listRowBackground(Theme.card)
                }


                KitSection {
                    PrimaryButton(title: sending ? "بيتبعت..." : "ابعت للمسؤول",
                                  enabled: !sending && !why.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) {
                        Task { await file() }
                    }
                    .listRowBackground(Theme.card)
                    .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
                }


                if !note.isEmpty {
                    KitSection {
                        Text(note).font(.system(size: 12)).foregroundColor(Theme.red)
                            .listRowBackground(Theme.card)
                    }

                }

                KitSection {
                    Text("الشكوى بتوصل في شات الكتيبة، والمسؤول بيرد عليها من سجل الشكاوى.")
                        .font(.system(size: 11)).foregroundColor(Theme.muted)
                        .listRowBackground(Color.clear)
                }

            }
            .navigationTitle("في حاجة غلط؟")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("إلغاء") { dismiss() }
                }
            }
            .onAppear {
                if picked.isEmpty { picked = choices.first?.id ?? "" }
            }
        }
    }

    private func file() async {
        let reason = why.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !reason.isEmpty else {
            note = "اكتب السبب الأول."
            return
        }
        sending = true
        defer { sending = false }
        note = ""
        let meal = pickedMeal
        let what = meal.map { "وجبة " + $0.name } ?? "الحساب"
        let ref = ChatEngine.newComplaintRef(String(Int(Date().timeIntervalSince1970 * 1000)))
        let body = ChatEngine.complaintBody(name: model.member?.displayName ?? "ضابط",
                                            what: what,
                                            date: meal?.date ?? model.today,
                                            mealID: meal?.id ?? "",
                                            ref: ref,
                                            note: reason)
        if await model.chatSend(body, complaint: true) {
            dismiss()
        } else {
            note = model.error ?? "الشكوى ما اتبعتتش. جرّب تاني."
        }
    }
}
