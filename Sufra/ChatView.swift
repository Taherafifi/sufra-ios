import SwiftUI

/// الشات: the battalion's own room, opened from a header button with a badge — not a tab, so
/// it never takes one of the five. Complaints filed from a screen land here as complaint
/// lines, and the answer is the decision.
struct ChatView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss

    @State private var messages: [ChatMessage] = []
    @State private var draft = ""
    @State private var sending = false
    @State private var loading = true
    @State private var complaintsOnly = false

    private var shown: [ChatMessage] {
        let all = ChatEngine.visible(messages)
        return complaintsOnly ? all.filter { ChatEngine.isComplaint($0) } : all
    }

    private var me: String { model.session?.uid ?? "" }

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
                    HStack(spacing: 8) {
                        TextField("اكتب رسالة…", text: $draft, axis: .vertical)
                            .lineLimit(1...4)
                            .textFieldStyle(.roundedBorder)
                            .accessibilityIdentifier("chat.input")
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
            }
            .task { await load() }
        }
    }

    private func bubble(_ message: ChatMessage) -> some View {
        let mine = message.userID == me
        let complaint = ChatEngine.isComplaint(message)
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
                Text(message.senderName)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(Theme.muted)
            }
            Text(message.body)
                .font(.system(size: 14))
                .foregroundColor(Theme.label)
                .padding(.horizontal, 12).padding(.vertical, 8)
                .background(mine ? Theme.gold.opacity(0.22) : Theme.card)
                .clipShape(RoundedRectangle(cornerRadius: 12))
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
    }

    private func send() async {
        let text = draft
        draft = ""
        sending = true
        let ok = await model.chatSend(text)
        sending = false
        if ok {
            await load()
        } else {
            draft = text
        }
    }
}

/// سجل الشكاوى: every complaint ever filed, open or answered, with the decision if there is
/// one. Read-only; the answer itself is written in the chat.
struct ComplaintsView: View {
    @EnvironmentObject var model: AppModel

    @State private var messages: [ChatMessage] = []
    @State private var filter = "all"

    private var rows: [ChatMessage] {
        let all = ChatEngine.complaints(messages)
        switch filter {
        case "open": return all.filter { !ChatEngine.isAnswered($0, in: messages) }
        case "answered": return all.filter { ChatEngine.isAnswered($0, in: messages) }
        default: return all
        }
    }

    var body: some View {
        ScreenList("complaints.root") {
            Section {
                Picker("الحالة", selection: $filter) {
                    Text("الكل").tag("all")
                    Text("مفتوحة").tag("open")
                    Text("اترد عليها").tag("answered")
                }
                .pickerStyle(.segmented)
                .listRowBackground(Theme.card)
                CardBox {
                    TextLine(label: "شكاوى", value: "\(ChatEngine.complaints(messages).count)")
                    TextLine(label: "مفتوحة", value: "\(ChatEngine.openCount(messages))")
                }
                .listRowBackground(Theme.card)
            }

            Section {
                if rows.isEmpty {
                    Text("مفيش شكاوى مسجلة.").font(.system(size: 13)).foregroundColor(Theme.muted)
                        .listRowBackground(Theme.card)
                } else {
                    ForEach(rows) { complaint in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(complaint.senderName)
                                    .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.label)
                                Spacer()
                                Text(ChatEngine.isAnswered(complaint, in: messages) ? "اترد عليها" : "مفتوحة")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(ChatEngine.isAnswered(complaint, in: messages) ? Theme.green : Theme.red)
                            }
                            Text(complaint.body).font(.system(size: 12)).foregroundColor(Theme.label)
                            Text(complaint.createdAt)
                                .font(.system(size: 10)).foregroundColor(Theme.muted)
                                .environment(\.layoutDirection, .leftToRight)
                            if let answer = messages.first(where: { $0.replyTo == complaint.id && !$0.deleted }) {
                                Text("الرد: " + answer.body)
                                    .font(.system(size: 11)).foregroundColor(Theme.terra)
                            }
                        }
                        .listRowBackground(Theme.card)
                    }
                }
            } header: {
                Text("الشكاوى والاعتراضات")
            }
        }
        .navigationTitle("سجل الشكاوى")
        .navigationBarTitleDisplayMode(.inline)
        .task { messages = await model.chatMessages() }
    }
}
