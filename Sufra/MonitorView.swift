import SwiftUI

/// المراقبة: the app checks itself and says what needs attention, with a
/// suggested fix. Nothing is applied without the manager's word.
struct MonitorView: View {
    @EnvironmentObject var model: AppModel

    private var findings: [Finding] {
        MonitorEngine.findings(model.doc, today: model.today)
    }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            List {
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(findings.isEmpty ? "كل حاجة مظبوطة" : "\(findings.count) حاجة محتاجة انتباهك")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(Theme.label)
                        Text("بتراجع البرنامج لوحدها، وبتقولك اللي محتاج انتباهك ومعاه حل مقترح. مفيش حاجة بتتنفذ غير لما توافق.")
                            .font(.system(size: 11))
                            .foregroundColor(Theme.muted)
                    }
                    .padding(.vertical, 4)
                    .listRowBackground(Theme.card)
                    .accessibilityIdentifier("monitor.summary")
                }

                if findings.isEmpty {
                    Section {
                        Text("مفيش حاجة محتاجة انتباهك دلوقتي.")
                            .font(.system(size: 13))
                            .foregroundColor(Theme.muted)
                            .listRowBackground(Theme.card)
                    }
                } else {
                    ForEach(findings, id: \.id) { f in
                        card(f)
                            .listRowBackground(Theme.card)
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(Theme.bg)
            .refreshable { await model.loadInventory() }
            .accessibilityIdentifier("monitor.root")
        }
        .navigationTitle("المراقبة")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func card(_ f: Finding) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: f.severity == "bad" ? "exclamationmark.triangle.fill" : "info.circle.fill")
                    .font(.system(size: 13))
                    .foregroundColor(f.severity == "bad" ? Theme.red : Theme.gold)
                Text(f.title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(Theme.label)
                Spacer(minLength: 0)
            }
            Text(f.why)
                .font(.system(size: 12))
                .foregroundColor(Theme.muted)
            Text(f.fix)
                .font(.system(size: 12))
                .foregroundColor(Theme.terra.opacity(0.9))
            HStack(spacing: 4) {
                Text("المكان:")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.muted)
                Text(f.place)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(Theme.muted)
            }
        }
        .padding(.vertical, 6)
    }
}
