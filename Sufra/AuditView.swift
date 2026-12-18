import SwiftUI

/// مراجعة الأرقام: the app checks its own figures and shows any line where the number it
/// holds and the number the check works out do not agree. Reading only, so it is safe to run
/// any time.
struct AuditView: View {
    @EnvironmentObject var model: AppModel

    private var findings: [Finding] { AuditEngine.findings(model.doc, today: model.today) }
    /// the screen «مكانها» is opening, held in a reference so the destination reads the place that
    /// was tapped (١٦٧، ١٣٣)
    @StateObject private var door = RouteSlot<FindingDoor>()
    private var states: [AuditEngine.CheckState] { AuditEngine.checkStates(model.doc, today: model.today) }
    private var okCount: Int { states.filter { $0.ok }.count }

    var body: some View {
        ScreenList("audit.root") {
            // اللوحة: علامة صح خضرا، والعنوان، وشريط سبع شرائط، و«N من 7 فحوص»
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    ZStack {
                        Circle()
                            .fill(allOK ? Theme.green : Theme.gold)
                            .frame(width: 34, height: 34)
                        Image(systemName: allOK ? "checkmark" : "exclamationmark")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(Theme.panel)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(allOK ? "كل الأرقام متسقة" : "في \(states.count - okCount) فحص فيهم اختلاف")
                            .font(.system(size: 17, weight: .bold))
                            .foregroundColor(Theme.onPanel)
                        Text("الفحص ما لقاش ملاحظات محتاجة انتباهك")
                            .font(.system(size: 10.5))
                            .foregroundColor(Theme.onPanel.opacity(0.85))
                    }
                    Spacer(minLength: 0)
                }
                HStack(spacing: 4) {
                    ForEach(states) { state in
                        Capsule()
                            .fill(state.ok ? Theme.green : Theme.gold)
                            .frame(height: 6)
                    }
                }
                Text("\(okCount) من \(states.count) فحوص")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(Theme.onPanel.opacity(0.9))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(RoundedRectangle(cornerRadius: 16).fill(Theme.panel))
            .listRowBackground(Color.clear)
            .accessibilityIdentifier("audit.hero")

            // آخر فحص وزرار إعادة الفحص
            KitSection {
                HStack {
                    Text("آخر فحص")
                        .font(.system(size: 12.5))
                        .foregroundColor(Theme.muted)
                    Spacer()
                    Button {
                        Task { await model.loadInventory() }
                    } label: {
                        Text("إعادة الفحص")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(Theme.terra)
                            .padding(.horizontal, 12).padding(.vertical, 7)
                            .background(Capsule().stroke(Theme.hairline, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("audit.run")
                }
                .listRowBackground(Theme.card)
            }

            // الفحوص السبعة، كل واحد كارت بحالته
            SectionHead(title: "الفحوص السبعة")
                .padding(.horizontal, 4)
                .listRowBackground(Color.clear)
            ForEach(states) { state in
                checkCard(state)
                    .listRowBackground(Color.clear)
            }

            if !findings.isEmpty {
                SectionHead(title: "الاختلافات (\(findings.count))")
                    .padding(.horizontal, 4)
                    .listRowBackground(Color.clear)
                ForEach(findings, id: \.id) { finding in
                    findingCard(finding)
                        .listRowBackground(Color.clear)
                }
            }

        }
        .navigationTitle("مراجعة الأرقام")
        .navigationDestination(isPresented: Binding(
            get: { door.isSet },
            set: { if !$0 { door.clear() } }
        )) {
            if let target = door.route { destination(target) }
        }
        .navigationBarTitleDisplayMode(.inline)
    }

    private var allOK: Bool { states.allSatisfy { $0.ok } }

    /// اللوحة: كارت لكل فحص — علامة صح أو عدد اللي لقاه، والاسم، والسطر اللي يقول معناها.
    private func checkCard(_ state: AuditEngine.CheckState) -> some View {
        HStack(alignment: .top, spacing: 10) {
            ZStack {
                Circle()
                    .fill((state.ok ? Theme.green : Theme.gold).opacity(0.15))
                    .frame(width: 26, height: 26)
                Image(systemName: state.ok ? "checkmark" : "exclamationmark")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(state.ok ? Theme.green : Theme.gold)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(state.check.title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Theme.label)
                Text(state.check.why)
                    .font(.system(size: 11))
                    .foregroundColor(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 6)
            if !state.ok {
                Chip("\(state.findings.count)", tint: Theme.gold)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12).fill(Theme.card))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(state.ok ? Theme.hairline : Theme.gold.opacity(0.6), lineWidth: 1)
        )
        .accessibilityIdentifier("audit.check." + state.check.id)
    }

    /// The screen behind a place. One switch, so a place cannot point at a screen the app does not
    /// have.
    @ViewBuilder
    private func destination(_ target: FindingDoor) -> some View {
        switch target {
        case .settings: SettingsView()
        case .collection: CollectionView()
        case .officers: OfficersView()
        case .stock: InventoryView()
        case .purchases: PurchasesView()
        case .suppliers: SuppliersView()
        case .meals: MealsView()
        case .dayClose: DailyCloseView()
        case .cashbook: CashBookView()
        case .gas: GasView()
        }
    }

    /// اللوحة: كل اختلاف كارت لوحده بحافة كهرمانية، و«مكانها» شارة صغيرة بتقول تروح فين.
    private func findingCard(_ finding: Finding) -> some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 5) {
                Text(finding.title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(finding.severity == "bad" ? Theme.red : Theme.label)
                Text(finding.why)
                    .font(.system(size: 11))
                    .foregroundColor(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                // a place with a screen behind it is a door; a place with none stays a plain chip (١٣٣)
                if let target = FindingDoor.door(for: finding.place) {
                    Button {
                        door.put(target)
                    } label: {
                        HStack(spacing: 4) {
                            Chip("مكانها: " + finding.place, tint: Theme.terra)
                            Image(systemName: "chevron.left")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundColor(Theme.terra)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("audit.place." + target.rawValue)
                } else {
                    Chip("مكانها: " + finding.place, tint: Theme.gold)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12).fill(Theme.card))
        .overlay(alignment: .trailing) {
            RoundedRectangle(cornerRadius: 2)
                .fill(Theme.gold)
                .frame(width: 3)
                .padding(.vertical, 10)
        }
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
            KitSection {
                filterTrack
                    .listRowBackground(Theme.card)

                Toggle("جمّعها بالقسم", isOn: $grouped)
                    .font(.system(size: 13))
                    .listRowBackground(Theme.card)

                // the summary line the web app puts above the list
                Chip("\(badCount) خطأ · \(warnCount) ملاحظة", tint: hasBad ? Theme.red : Theme.green)
                    .listRowBackground(Theme.card)
            }


            if grouped {
                ForEach(Array(byPlace.enumerated()), id: \.offset) { _, group in
                    SectionHead(title: group.place + " (\(group.findings.count))")
                        .padding(.horizontal, 4)
                        .listRowBackground(Color.clear)
                    ForEach(group.findings, id: \.id) { finding in
                        findingCard(finding)
                            .listRowBackground(Color.clear)
                    }
                }
            }

            SectionHead(title: "الملاحظات (\(shown.count))")
                .padding(.horizontal, 4)
                .listRowBackground(Color.clear)

            if shown.isEmpty {
                KitSection {
                    Text("كل حاجة متطابقة. مفيش ملاحظات على البيانات.")
                        .font(.system(size: 13)).foregroundColor(Theme.muted)
                        .listRowBackground(Theme.card)
                }
            } else if !grouped {
                ForEach(shown, id: \.id) { finding in
                    findingCard(finding)
                        .listRowBackground(Color.clear)
                }
            }

        }
        .navigationTitle("المراجع")
        .navigationBarTitleDisplayMode(.inline)
    }

    /// اللوحة: تراك كريمي والمختار كبسولة عنابي مليانة، بدل السجمنت الرمادي بكبسولة بيضا.
    private var filterTrack: some View {
        HStack(spacing: 4) {
            ForEach(Self.filterKeys, id: \.self) { key in
                Button {
                    filter = key
                } label: {
                    Text(filterLabel(key))
                        .font(.system(size: 13, weight: filter == key ? .semibold : .regular))
                        .foregroundColor(filter == key ? Theme.onAction : Theme.muted)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(filter == key ? Theme.action : Color.clear))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("references.filter." + key)
            }
        }
        .padding(3)
        .background(Capsule().fill(Theme.card2))
    }

    private static let filterKeys = ["all", "bad", "warn"]

    private func filterLabel(_ key: String) -> String {
        switch key {
        case "bad": return "أخطاء"
        case "warn": return "ملاحظات"
        default: return "الكل"
        }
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

    /// اللوحة: كل ملاحظة كارت لوحدها، بحرف كهرماني على الجنب، وفوقيها شارة النوع وشارة المكان.
    /// النص كله زي ما هو — بس الصف اللي كان فيه الكل اتفرّق على كروت.
    private func findingCard(_ finding: Finding) -> some View {
        WhiteCard {
            HStack(spacing: 6) {
                Chip(finding.severity == "bad" ? "خطأ" : "ملاحظة",
                     tint: finding.severity == "bad" ? Theme.red : Theme.gold)
                if !finding.place.isEmpty {
                    Text(finding.place)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(Theme.muted)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Capsule().stroke(Theme.hairline, lineWidth: 1))
                }
                Spacer(minLength: 0)
            }
            Text(finding.title).font(.system(size: 13, weight: .semibold))
                .foregroundColor(Theme.label)
            Text(finding.why).font(.system(size: 11)).foregroundColor(Theme.muted)
            Text(finding.fix).font(.system(size: 11)).foregroundColor(Theme.terra)
        }
        .overlay(alignment: .leading) {
            RoundedRectangle(cornerRadius: 2)
                .fill(finding.severity == "bad" ? Theme.red : Theme.gold)
                .frame(width: 3)
                .padding(.vertical, 10)
        }
    }
}
