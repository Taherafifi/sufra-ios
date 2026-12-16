import SwiftUI

/// المزيد: everything that is not one of the four daily screens. Keeping this a
/// real screen (instead of a sixth tab) means the tab bar never collapses into
/// iOS's automatic «More» list, and every pushed screen keeps the native
/// swipe-from-the-left-edge back gesture.
struct MoreView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            List {
                Section {
                    NavigationLink {
                        InventoryView()
                    } label: {
                        row(icon: "shippingbox",
                            title: "المخزون",
                            subtitle: "الرصيد وقيمة البضاعة")
                    }
                    .accessibilityIdentifier("more.inventory")

                    NavigationLink {
                        MonitorView()
                    } label: {
                        row(icon: "checkmark.shield",
                            title: "المراقبة",
                            subtitle: monitorSubtitle)
                    }
                    .accessibilityIdentifier("more.monitor")

                    NavigationLink {
                        LogView()
                    } label: {
                        row(icon: "clock.arrow.circlepath",
                            title: "السجل",
                            subtitle: "مين عمل إيه وامتى")
                    }
                    .accessibilityIdentifier("more.log")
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
                    HStack {
                        Text("الحساب")
                            .font(.system(size: 13))
                            .foregroundColor(Theme.muted)
                        Spacer()
                        Text((model.member?.displayName ?? "—") + " · " + (model.member?.roleArabic ?? ""))
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(Theme.label)
                    }
                }
                .listRowBackground(Theme.card)

                Section {
                    Button {
                        model.signOut()
                    } label: {
                        Text("خروج")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(Theme.red)
                    }
                    .accessibilityIdentifier("more.signout")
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

    private var monitorSubtitle: String {
        let findings = MonitorEngine.findings(model.doc, today: model.today)
        if findings.isEmpty { return "كل حاجة مظبوطة" }
        return "\(findings.count) حاجة محتاجة انتباهك"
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
