import SwiftUI

/// المراقبة: the app checks itself and says what needs attention. A fix is only
/// carried out after the manager approves it, it is written to السجل, and it can
/// be taken back.
struct MonitorView: View {
    @EnvironmentObject var model: AppModel
    /// The tab bar is the app's own map of where he is, so a place that is a tab switches it instead
    /// of pushing the same screen inside الرئيسية.
    @EnvironmentObject private var router: TabRouter
    @AppStorage(AppMode.storeKey) private var simple = false

    @State private var plan: MonitorPlan?
    @State private var undoAsk = false
    @State private var running = false

    /// The place as a tab, when the screen he knows by that name is one. المخزون drops out of the
    /// simple layout, so there it is pushed like the rest.
    private func tab(for place: String) -> RootTab? {
        switch place {
        case "الوجبات": return .meals
        case "المشتريات": return .purchases
        case "المخزون": return simple ? nil : .stock
        default: return nil
        }
    }

    private var findings: [Finding] {
        MonitorEngine.findings(model.doc, today: model.today)
    }

    private var plans: [String: MonitorPlan] {
        model.monitorPlans
    }

    @State private var detail: Finding?
    /// Where the finding sends him. The sheet closes first and the push happens on dismiss, so the
    /// two do not fight over the same presentation.
    @State private var pendingPlace: String?
    /// the screen the finding pushes, held in a reference for the same reason: the destination
    /// closure used to read `goTo` as it was before the sheet closed (١٦٧).
    @StateObject private var place = RouteSlot<String>()

    /// الكارت العنابي بتاع الملخص: العنوان والعدد في دايرة كهرمانية على الطرف، والجملة تحته.
    private var attentionCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Text("حاجة محتاجة انتباهك")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(Theme.onPanel)
                Spacer(minLength: 0)
                ZStack {
                    Circle().fill(Theme.gold).frame(width: 30, height: 30)
                    Text("\(findings.count)")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(Theme.panel)
                }
            }
            Text("بتراجع البرنامج لوحدها، وبتقولك اللي محتاج انتباهك ومعاه حل مقترح. مفيش حاجة بتتنفذ غير لما توافق.")
                .font(.system(size: 11))
                .foregroundColor(Theme.onPanel.opacity(0.85))
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16).fill(Theme.panel))
    }

    /// How long the period has been open: from the day the books were opened, which the document
    /// keeps as its own period start, to today. Nil when the document carries no start — a made-up
    /// number would be worse than no card.
    private var daysOpen: Int? {
        guard !model.doc.perStart.isEmpty,
              let start = DayText.date(model.doc.perStart),
              let today = DayText.date(model.today) else { return nil }
        return Calendar.current.dateComponents([.day], from: start, to: today).day
    }

    /// السطر اللي تحت كارت الفترة. ثابت عشان تست يقراه: كان بيقول «من الإعدادات» والقفل في المزيد.
    static let periodHint = "اقفل الشهر من المزيد ← قفل الشهر لما تخلص."

    /// اللوحة: «الفترة مفتوحة من N يوم» وسطر `periodHint`.
    private func periodCard(_ days: Int) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 14))
                .foregroundColor(Theme.gold)
            VStack(alignment: .leading, spacing: 3) {
                Text(days == 1 ? "الفترة مفتوحة من يوم" : "الفترة مفتوحة من \(days) يوم")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Theme.label)
                Text(MonitorView.periodHint)
                    .font(.system(size: 11))
                    .foregroundColor(Theme.muted)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14).fill(Theme.gold.opacity(0.10)))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(Theme.gold.opacity(0.30), lineWidth: 1)
        )
    }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            List {
                // ١٧٤: رسالة الرفض فوق، عند عين اللي بيدوس
                // الشاشة: MonitorView
                if let err = model.error {
                KitSection {
                Text(err)
                .font(.system(size: 13))
                .foregroundColor(Theme.red)
                .listRowBackground(Theme.card)
                }
                
                }
                // اللوحة: اللي محتاج انتباه في كارت عنابي واحد، والعدد في دايرة كهرمانية، والجملة
                // تحته. الحالة الهادية («كل حاجة مظبوطة») فضلت كارت أبيض، لأن الكارت العنابي
                // معناه في اللوحة إن فيه حاجة محتاجة انتباه.
                if findings.isEmpty {
                    KitSection {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("كل حاجة مظبوطة")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundColor(Theme.label)
                            Text("بتراجع البرنامج لوحدها، وبتقولك اللي محتاج انتباهك ومعاه حل مقترح. مفيش حاجة بتتنفذ غير لما توافق.")
                                .font(.system(size: 11))
                                .foregroundColor(Theme.muted)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 4)
                        .listRowBackground(Theme.card)
                        .accessibilityIdentifier("monitor.summary")
                    }
                } else {
                    attentionCard
                        .kitRow()
                        .accessibilityIdentifier("monitor.summary")
                }

                if model.canUndo {
                    KitSection {
                        Button {
                            undoAsk = true
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "arrow.uturn.backward")
                                    .font(.system(size: 11))
                                Text("تراجع عن آخر عملية")
                                    .font(.system(size: 12, weight: .semibold))
                            }
                            .foregroundColor(Theme.terra)
                        }
                        .disabled(running)
                        .listRowBackground(Theme.card)
                        .accessibilityIdentifier("monitor.undo")
                        if !model.lastUndoLabel.isEmpty {
                            Text(model.lastUndoLabel)
                                .font(.system(size: 10))
                                .foregroundColor(Theme.muted)
                                .listRowBackground(Theme.card)
                        }
                    }
                }



                // اللوحة: كارت الفترة المفتوحة، ويقول منين بيتقفل الشهر
                if let days = daysOpen {
                    periodCard(days)
                        .listRowBackground(Color.clear)
                        .accessibilityIdentifier("monitor.period")
                }

                if findings.isEmpty {
                    KitSection {
                        Text("مفيش حاجة محتاجة انتباهك دلوقتي.")
                            .font(.system(size: 13))
                            .foregroundColor(Theme.muted)
                            .listRowBackground(Theme.card)
                    }

                } else {
                    ForEach(findings, id: \.id) { f in
                        Button {
                            detail = f
                        } label: {
                            card(f)
                        }
                        .buttonStyle(.plain)
                        .listRowBackground(Theme.card)
                        .accessibilityIdentifier("monitor.finding")
                    }
                }
            }
            .listStyle(.plain)
            .scrollIndicators(.hidden)
            .tabBarClearance()
            .scrollContentBackground(.hidden)
            .background(Theme.bg)
            .refreshable { await model.loadInventory() }
            .accessibilityIdentifier("monitor.root")
            .navigationDestination(isPresented: Binding(
                get: { place.isSet },
                set: { if !$0 { place.clear() } }
            )) {
                if let target = place.route { MonitorDestination(place: target) }
            }
        }
        .navigationTitle("المراقبة")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    Task { await model.loadInventory() }
                } label: {
                    Label("راجع تاني", systemImage: "arrow.clockwise")
                        .font(.system(size: 14, weight: .semibold))
                }
                .accessibilityIdentifier("monitor.refresh")
            }
        }
        .sheet(item: Binding(
            get: { plan.map { PlanBox(plan: $0) } },
            set: { if $0 == nil { plan = nil } }
        )) { box in
            confirmSheet(box.plan)
        }
        .sheet(item: Binding(
            get: { detail.map { DetailBox(finding: $0) } },
            set: { if $0 == nil { detail = nil } }
        ), onDismiss: {
            if let target = pendingPlace {
                pendingPlace = nil
                place.put(target)
            }
        }) { box in
            NavigationStack {
                List {
                    KitSection {
                        Text(box.finding.title)
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(Theme.label)
                        Text(box.finding.why)
                            .font(.system(size: 13))
                            .foregroundColor(Theme.muted)
                    }

                    Section("الحل المقترح") {
                        Text(box.finding.fix)
                            .font(.system(size: 13))
                            .foregroundColor(Theme.terra)
                    }
                    Section("مكانها") {
                        // a door, not a label: tapping it closes the sheet and opens the screen the
                        // finding names, where the fix can actually be made
                        Button {
                            if let target = tab(for: box.finding.place) {
                                router.tab = target
                            } else {
                                pendingPlace = box.finding.place
                            }
                            detail = nil
                        } label: {
                            HStack {
                                Text(box.finding.place)
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(Theme.terra)
                                Spacer()
                                Image(systemName: "chevron.left")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(Theme.muted)
                            }
                        }
                        .accessibilityIdentifier("monitor.goplace")
                    }
                    KitSection {
                        Text(box.finding.severity == "bad" ? "خطأ" : "ملاحظة عادية")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(box.finding.severity == "bad" ? Theme.red : Theme.gold)
                    }

                }
                .navigationTitle("تنبيه")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("تم") { detail = nil }
                    }
                }
            }
        }
        .confirmationDialog("ترجع عن: \(model.lastUndoLabel)", isPresented: $undoAsk, titleVisibility: .visible) {
            Button("تراجع", role: .destructive) {
                Task {
                    running = true
                    await model.undoLast()
                    running = false
                }
            }
            Button("إلغاء", role: .cancel) {}
        } message: {
            Text("هيرجع المستند لحالته قبل آخر عملية، والرجوع نفسه بيتسجل في السجل.")
        }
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
            HStack(spacing: 8) {
                Text("المكان: \(f.place)")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.muted)
                Spacer()
                if let p = plans[f.id] {
                    Button {
                        plan = p
                    } label: {
                        Text(p.action)
                            .font(.system(size: 12, weight: .semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Theme.terra.opacity(0.12))
                            .foregroundColor(Theme.terra)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(running)
                    .accessibilityIdentifier("monitor.fix." + f.id)
                }
            }
        }
        .padding(.vertical, 6)
    }

    private func confirmSheet(_ p: MonitorPlan) -> some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 14) {
                        Text(p.summary)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(Theme.label)
                        VStack(spacing: 0) {
                            ForEach(Array(p.changes.enumerated()), id: \.offset) { _, row in
                                HStack(alignment: .top) {
                                    Text(row.0)
                                        .font(.system(size: 13))
                                        .foregroundColor(Theme.muted)
                                    Spacer(minLength: 10)
                                    Text(row.1)
                                        .font(.system(size: 13, weight: .medium))
                                        .foregroundColor(Theme.label)
                                        .multilineTextAlignment(.trailing)
                                }
                                .padding(.vertical, 7)
                                Divider()
                            }
                        }
                        .padding(.horizontal, 14)
                        .background(Theme.card)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                        Text("مفيش حاجة هتتنفذ غير لما توافق. التنفيذ بيتسجل في السجل، وتقدر ترجع عنه.")
                            .font(.system(size: 11))
                            .foregroundColor(Theme.muted)

                        Button {
                            Task {
                                running = true
                                await model.applyPlan(p)
                                running = false
                                plan = nil
                            }
                        } label: {
                            HStack(spacing: 8) {
                                if running { ProgressView().tint(.white) }
                                Text("نفّذ")
                                    .font(.system(size: 16, weight: .semibold))
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(Theme.action)
                            .foregroundColor(Theme.onAction)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .disabled(running)
                        .accessibilityIdentifier("monitor.confirm")

                        Button {
                            plan = nil
                        } label: {
                            Text("إلغاء")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(Theme.muted)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 11)
                                .background(Theme.card)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .accessibilityIdentifier("monitor.cancel")
                    }
                    .padding(16)
                }
            }
            .navigationTitle(p.action)
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

/// Lets a finding drive `.sheet(item:)`.
private struct DetailBox: Identifiable {
    let finding: Finding
    var id: String { finding.id }
}

/// Lets a plan drive `.sheet(item:)`.
private struct PlanBox: Identifiable {
    let plan: MonitorPlan
    var id: String { plan.id }
}
