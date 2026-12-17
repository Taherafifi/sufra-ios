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
    @State private var grouped = false

    /// Each finding once. المراقبة folds مراجعة الأرقام into its own list, so adding the two lists
    /// as they come put every audit finding on this screen twice.
    private var all: [Finding] {
        var seen = Set<String>()
        return (AuditEngine.findings(model.doc, today: model.today)
                + MonitorEngine.findings(model.doc, today: model.today))
            .filter { seen.insert($0.id).inserted }
            .sorted { a, b in
                if a.severity != b.severity { return a.severity == "bad" }
                return a.title < b.title
            }
    }

    /// The three counts the summary line needs, worked out once instead of three times inside one
    /// Text.
    private var badCount: Int { all.filter { $0.severity == "bad" }.count }
    private var warnCount: Int { all.filter { $0.severity != "bad" }.count }
    private var hasBad: Bool { all.contains { $0.severity == "bad" } }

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

                Toggle("جمّعها بالقسم", isOn: $grouped)
                    .font(.system(size: 13))
                    .listRowBackground(Theme.card)

                // the summary line the web app puts above the list
                Text("\(badCount) خطأ · \(warnCount) ملاحظة")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(hasBad ? Theme.red : Theme.green)
                    .listRowBackground(Theme.card)
            }

            if grouped {
                ForEach(Array(byPlace.enumerated()), id: \.offset) { _, group in
                    Section {
                        ForEach(group.findings, id: \.id) { finding in
                            findingRow(finding)
                                .listRowBackground(Theme.card)
                        }
                    } header: {
                        Text(group.place + " (\(group.findings.count))")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(Theme.muted)
                    }
                }
            }

            Section {
                if shown.isEmpty {
                    Text("كل حاجة متطابقة. مفيش ملاحظات على البيانات.")
                        .font(.system(size: 13)).foregroundColor(Theme.muted)
                        .listRowBackground(Theme.card)
                } else if !grouped {
                    ForEach(shown, id: \.id) { finding in
                        findingRow(finding)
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

    /// The findings grouped by the place that fixes them, worst group first — the web app's
    /// «بالقسم». Its other two groupings, by day and by person, need a date and a name on every
    /// finding, which the app's findings do not carry yet, so they are not offered rather than
    /// shown empty.
    private var byPlace: [(place: String, findings: [Finding])] {
        var order: [String] = []
        var groups: [String: [Finding]] = [:]
        for finding in shown {
            let place = finding.place.isEmpty ? "عام" : finding.place
            if groups[place] == nil { order.append(place) }
            groups[place, default: []].append(finding)
        }
        return order.map { ($0, groups[$0] ?? []) }
            .sorted { a, b in
                let ab = a.findings.filter { $0.severity == "bad" }.count
                let bb = b.findings.filter { $0.severity == "bad" }.count
                if ab != bb { return ab > bb }
                return a.findings.count > b.findings.count
            }
    }

    private func findingRow(_ finding: Finding) -> some View {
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
    }
}
