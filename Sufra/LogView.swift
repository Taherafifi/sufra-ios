import SwiftUI

/// السجل: who changed what, when. Read-only, newest first, grouped by day and
/// filterable by the person — the same screen the web app calls سجل التعديلات.
struct LogView: View {
    @EnvironmentObject var model: AppModel

    /// the kind of change the log is filtered by, nil for «الكل»
    @State private var kind: String?
    /// ١٣٩ — الشخص اللي بيتفلتر عليه، nil for «الكل». المحرك كان فيه الفلتر ده من الأول
    /// والليست مابتوصلوش، فالسطر كان بيتكلم عن «الشخص» والفلتر مش عليه.
    @State private var author: String?

    /// التجميع والفرز بيتحسبوا مرة واحدة لكل تغيير في السجل أو الفلتر، مش في كل رسمة.
    @State private var cache = LogEngine.DaysCache()

    private var days: [LogDay] {
        cache.days(model.doc, author: author, kind: kind, today: Date())
    }

    private var kindLabel: String {
        guard let kind else { return "الكل" }
        return LogEngine.kinds.first { $0.id == kind }?.label ?? "الكل"
    }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            List {
                KitSection {
                    HStack {
                        Text("التصنيف")
                            .font(.system(size: 13))
                            .foregroundColor(Theme.muted)
                        Spacer()
                        Menu {
                            Button("الكل") { kind = nil }
                            ForEach(LogEngine.kinds, id: \.id) { k in
                                Button(k.label) { kind = k.id }
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Text(kindLabel)
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(Theme.onAction)
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundColor(Theme.onAction)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(Theme.action))
                        }
                        .accessibilityIdentifier("log.kindFilter")
                    }
                    .listRowBackground(Theme.card)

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
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(Theme.onAction)
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundColor(Theme.onAction)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(Theme.action))
                        }
                        .accessibilityIdentifier("log.authorFilter")
                    }
                    .listRowBackground(Theme.card)
                }



                if days.isEmpty {
                    KitSection {
                        Text(LogEngine.emptyLine(hasAny: !model.doc.log.isEmpty,
                                                 author: author, kindLabel: kindLabel))
                            .accessibilityIdentifier("log.empty")
                            .font(.system(size: 13))
                            .foregroundColor(Theme.muted)
                            .listRowBackground(Theme.card)
                    }


                } else {
                    ForEach(Array(days.enumerated()), id: \.offset) { _, day in
                        KitSection(day.label) {
                            ForEach(Array(day.entries.enumerated()), id: \.offset) { _, entry in
                                row(entry)
                                    .listRowBackground(Theme.card)
                            }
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

    /// اللوحة: نقطة عنابي قبل النص، والوقت في كبسولة كريمي على الشمال، وخط رفيع بين الصفوف.
    private func row(_ entry: LogEntry) -> some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(Theme.hairline)
                .frame(height: 1)
            HStack(alignment: .top, spacing: 8) {
                Circle()
                    .fill(Theme.terra)
                    .frame(width: 5, height: 5)
                    .padding(.top, 6)
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.text)
                        .font(.system(size: 13))
                        .foregroundColor(Theme.label)
                    Text(LogEngine.displayAuthor(entry.author))
                        .font(.system(size: 11))
                        .foregroundColor(Theme.muted)
                }
                Spacer(minLength: 8)
                Text(LogEngine.timeLabel(entry.date))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(Theme.muted)
                    .environment(\.layoutDirection, .leftToRight)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(Theme.card2))
            }
            .padding(.vertical, 9)
        }
    }
}
