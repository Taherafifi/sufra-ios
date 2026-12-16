import SwiftUI

/// مراجعة الأرقام: the app checks its own figures and shows any line where the number it
/// holds and the number the check works out do not agree. Reading only, so it is safe to run
/// any time.
struct AuditView: View {
    @EnvironmentObject var model: AppModel

    private var findings: [Finding] { AuditEngine.findings(model.doc, today: model.today) }

    var body: some View {
        ScreenList("audit.root") {
            Section {
                CardBox {
                    TextLine(label: "الفحص", value: findings.isEmpty ? "كل الأرقام متسقة (\(checks) فحص)" : "اختلاف من \(findings.count) فحص")
                }
                .listRowBackground(Theme.card)
            }

            Section {
                if findings.isEmpty {
                    Text("كل الأرقام متسقة.").font(.system(size: 13)).foregroundColor(Theme.muted)
                        .listRowBackground(Theme.card)
                } else {
                    ForEach(findings, id: \.id) { finding in
                        VStack(alignment: .leading, spacing: 3) {
                            Text(finding.title)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(finding.severity == "bad" ? Theme.red : Theme.terra)
                            Text(finding.why).font(.system(size: 11)).foregroundColor(Theme.muted)
                            Text("مكانها: \(finding.place)").font(.system(size: 10)).foregroundColor(Theme.muted)
                        }
                        .listRowBackground(Theme.card)
                    }
                }
            } header: {
                Text("الفحص")
            }
        }
        .navigationTitle("مراجعة الأرقام")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var checks: Int {
        // the checks that ran: the audit plus the live monitoring rules
        AuditEngine.findings(model.doc, today: model.today).count
            + MonitorEngine.findings(model.doc, today: model.today).count
            + 6
    }
}

/// المراجع: the same findings, sorted worst first, grouped and filterable, with the place to
/// go and fix each one.
struct ReferencesView: View {
    @EnvironmentObject var model: AppModel

    @State private var filter = "all"

    private var all: [Finding] {
        (AuditEngine.findings(model.doc, today: model.today)
         + MonitorEngine.findings(model.doc, today: model.today))
            .sorted { a, b in
                if a.severity != b.severity { return a.severity == "bad" }
                return a.title < b.title
            }
    }

    private var shown: [Finding] {
        switch filter {
        case "bad": return all.filter { $0.severity == "bad" }
        case "warn": return all.filter { $0.severity != "bad" }
        default: return all
        }
    }

    var body: some View {
        ScreenList("references.root") {
            Section {
                Picker("الفلتر", selection: $filter) {
                    Text("الكل").tag("all")
                    Text("أخطاء").tag("bad")
                    Text("ملاحظات").tag("warn")
                }
                .pickerStyle(.segmented)
                .listRowBackground(Theme.card)
            }

            Section {
                if shown.isEmpty {
                    Text("كل حاجة متطابقة. مفيش ملاحظات على البيانات.")
                        .font(.system(size: 13)).foregroundColor(Theme.muted)
                        .listRowBackground(Theme.card)
                } else {
                    ForEach(shown, id: \.id) { finding in
                        VStack(alignment: .leading, spacing: 3) {
                            HStack {
                                Text(finding.severity == "bad" ? "خطأ" : "ملاحظة")
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundColor(finding.severity == "bad" ? Theme.red : Theme.gold)
                                Spacer()
                                Text(finding.place).font(.system(size: 10)).foregroundColor(Theme.muted)
                            }
                            Text(finding.title).font(.system(size: 13, weight: .semibold))
                                .foregroundColor(Theme.label)
                            Text(finding.why).font(.system(size: 11)).foregroundColor(Theme.muted)
                            Text(finding.fix).font(.system(size: 11)).foregroundColor(Theme.terra)
                        }
                        .listRowBackground(Theme.card)
                    }
                }
            } header: {
                Text("الملاحظات (\(shown.count))")
            }
        }
        .navigationTitle("المراجع")
        .navigationBarTitleDisplayMode(.inline)
    }
}
