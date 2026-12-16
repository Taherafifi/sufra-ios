import SwiftUI

/// السجل: who changed what, when. Read-only, newest first, grouped by day and
/// filterable by the person — the same screen the web app calls سجل التعديلات.
struct LogView: View {
    @EnvironmentObject var model: AppModel

    @State private var author: String?

    private var days: [LogDay] {
        LogEngine.days(model.doc, author: author, today: Date())
    }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            List {
                Section {
                    HStack {
                        Text("الشخص")
                            .font(.system(size: 13))
                            .foregroundColor(Theme.muted)
                        Spacer()
                        Menu {
                            Button("الكل") { author = nil }
                            ForEach(LogEngine.authors(model.doc), id: \.self) { name in
                                Button(name) { author = name }
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Text(author ?? "الكل")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(Theme.terra)
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 10))
                                    .foregroundColor(Theme.terra)
                            }
                        }
                        .accessibilityIdentifier("log.authorFilter")
                    }
                    .listRowBackground(Theme.card)
                }

                if days.isEmpty {
                    Section {
                        Text(model.doc.log.isEmpty ? "لسه مفيش تعديلات اتسجلت." : "مفيش تعديلات للشخص ده.")
                            .font(.system(size: 13))
                            .foregroundColor(Theme.muted)
                            .listRowBackground(Theme.card)
                    }
                } else {
                    ForEach(Array(days.enumerated()), id: \.offset) { _, day in
                        Section {
                            ForEach(Array(day.entries.enumerated()), id: \.offset) { _, entry in
                                row(entry)
                                    .listRowBackground(Theme.card)
                            }
                        } header: {
                            Text(day.label)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(Theme.muted)
                        }
                    }
                }
            }
            .listStyle(.plain)
            .scrollIndicators(.hidden)
            .tabBarClearance()
            .scrollContentBackground(.hidden)
            .background(Theme.bg)
            .refreshable { await model.loadInventory() }
            .accessibilityIdentifier("log.root")
        }
        .navigationTitle("السجل")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func row(_ entry: LogEntry) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(LogEngine.timeLabel(entry.date))
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(Theme.muted)
                .environment(\.layoutDirection, .leftToRight)
                .frame(width: 44, alignment: .leading)
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.text)
                    .font(.system(size: 13))
                    .foregroundColor(Theme.label)
                Text(LogEngine.displayAuthor(entry.author))
                    .font(.system(size: 11))
                    .foregroundColor(Theme.muted)
            }
        }
        .padding(.vertical, 3)
    }
}
