import SwiftUI

/// المزيد: the door to everything that is not one of the four daily tabs, grouped the way
/// the spec groups them so a screen has one home and people learn where it lives.
/// Keeping this a real screen (instead of a sixth tab) means the tab bar never collapses
/// into iOS's automatic «More» list, and every pushed screen keeps the native back gesture.
struct MoreView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            List {
                Section {
                    NavigationLink {
                        OfficersView()
                    } label: {
                        row(icon: "person.2", title: "الضباط", subtitle: rosterSubtitle)
                    }
                    .accessibilityIdentifier("more.officers")
                } header: {
                    header("فلوس الضباط والحسابات")
                }
                .listRowBackground(Theme.card)

                Section {
                    NavigationLink {
                        IssuesView()
                    } label: {
                        row(icon: "arrow.up.bin", title: "الصرف", subtitle: issueSubtitle)
                    }
                    .accessibilityIdentifier("more.issues")
                } header: {
                    header("الخزنة والحركات")
                }
                .listRowBackground(Theme.card)

                Section {
                    NavigationLink {
                        MonitorView()
                    } label: {
                        row(icon: "checkmark.shield", title: "المراقبة", subtitle: monitorSubtitle)
                    }
                    .accessibilityIdentifier("more.monitor")

                    NavigationLink {
                        LogView()
                    } label: {
                        row(icon: "clock.arrow.circlepath", title: "السجل", subtitle: "مين عمل إيه وامتى")
                    }
                    .accessibilityIdentifier("more.log")
                } header: {
                    header("المراقبة والصحة")
                }
                .listRowBackground(Theme.card)

                Section {
                    HStack {
                        Text("الكتيبة")
                            .font(.system(size: 13))
                            .foregroundColor(Theme.muted)
                        Spacer()
                        Text(model.member?.battalionName ?? "—")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(Theme.label)
                    }

                    NavigationLink {
                        AccountView()
                    } label: {
                        row(icon: "person.crop.circle",
                            title: "حسابي",
                            subtitle: (model.member?.displayName ?? "—")
                                + " · " + (model.member?.roleArabic ?? ""))
                    }
                    .accessibilityIdentifier("more.account")
                } header: {
                    header("الإعدادات والبداية")
                }
                .listRowBackground(Theme.card)
            }
            .listStyle(.plain)
            .scrollIndicators(.hidden)
            .tabBarClearance()
            .scrollContentBackground(.hidden)
            .background(Theme.bg)
            .accessibilityIdentifier("more.root")
        }
        .navigationTitle("المزيد")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var rosterSubtitle: String {
        let count = model.doc.officers.count
        if count == 0 { return "ضيف الضباط الأول" }
        let short = RosterEngine.totalShortfall(model.doc)
        return short > 0.005
            ? "\(count) ضابط · ناقص \(Theme.number(short)) أساسي الميس"
            : "\(count) ضابط · مفيش نواقص"
    }

    private var issueSubtitle: String {
        let rows = IssueEngine.rows(model.doc)
        if rows.isEmpty { return "لسه مفيش صرف" }
        return "\(rows.count) صنف في رصيد الصرف"
    }

    private var monitorSubtitle: String {
        let findings = MonitorEngine.findings(model.doc, today: model.today)
        if findings.isEmpty { return "كل حاجة مظبوطة" }
        return "\(findings.count) حاجة محتاجة انتباهك"
    }

    private func header(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 12, weight: .semibold))
            .foregroundColor(Theme.terra)
    }

    private func row(icon: String, title: String, subtitle: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 15))
                .foregroundColor(Theme.terra)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(Theme.label)
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundColor(Theme.muted)
            }
        }
        .padding(.vertical, 2)
    }
}
