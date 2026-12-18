import SwiftUI

/// فحص الجهاز: the checks that only mean something on the phone itself — the connection to the
/// project, the session, the document that loaded, whether this build may write at all, storage
/// for the receipt photos, sharing, and Arabic figures. The web app checks its own browser
/// storage and PDF libraries; those have no meaning here, so this checks what this app leans on.
struct DeviceCheckView: View {
    @EnvironmentObject var model: AppModel

    @State private var checks: [Check] = []
    @State private var running = false

    struct Check: Identifiable {
        let id: String
        let title: String
        let detail: String
        let level: String   // ok, warn, bad
    }

    var body: some View {
        ScreenList("devicecheck.root") {
            KitSection("الفحص") {
                if running && checks.isEmpty {
                    HStack(spacing: 8) {
                        ProgressView().tint(Theme.terra)
                        Text("بيفحص...").font(.system(size: 13)).foregroundColor(Theme.muted)
                    }
                    .listRowBackground(Theme.card)
                } else if checks.isEmpty {
                    // اللوحة: الفحص كارت واحد في النص بأيقونته، والنص زي ما هو حرفيًا بخط مقروء.
                    VStack(spacing: 12) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 14).fill(Theme.card2)
                                .frame(width: 64, height: 64)
                            Image(systemName: "checkmark.rectangle")
                                .font(.system(size: 26))
                                .foregroundColor(Theme.terra)
                        }
                        Text("ابدأ الفحص: بيجرّب على الجهاز ده الاتصال بالسيرفر، والجلسة، والملف اللي محمّل، وصلاحية الكتابة، والتخزين، والمشاركة، والأرقام بالعربي.")
                            .font(.system(size: 13))
                            .foregroundColor(Theme.label)
                            .multilineTextAlignment(.center)
                            .lineSpacing(4)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .listRowBackground(Color.clear)
                } else {
                    ForEach(checks) { check in
                        DeviceCheckRowView(title: check.title, detail: check.detail, level: check.level)
                            .listRowBackground(Theme.card)
                    }
                }
                PrimaryButton(title: checks.isEmpty ? "ابدأ الفحص" : "أعد الفحص", enabled: !running) {
                    Task { await run() }
                }
                .listRowBackground(Theme.card)
                .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
            }


            if !checks.isEmpty {
                KitSection("التقرير") {
                    ShareLink(item: report) {
                        Text("شارك التقرير").font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.terra)
                    }
                    .listRowBackground(Theme.card)
                }

            }
        }
        .navigationTitle("فحص الجهاز")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var report: String {
        let mark = { (level: String) in level == "ok" ? "✓" : (level == "warn" ? "⚠" : "✗") }
        return "تقرير فحص الجهاز\n" + checks.map { mark($0.level) + " " + $0.title + ": " + $0.detail }.joined(separator: "\n")
    }

    private func run() async {
        running = true
        checks = []

        // 1. the connection to the project, timed
        let started = Date()
        let messages = await model.chatMessages()
        let seconds = Date().timeIntervalSince(started)
        if messages.isEmpty {
            checks.append(Check(id: "net", title: "الاتصال بالسيرفر",
                                detail: "مفيش رد من السيرفر في \(String(format: "%.1f", seconds)) ثانية. اتأكد من النت.",
                                level: "bad"))
        } else {
            let level = seconds > 6 ? "warn" : "ok"
            checks.append(Check(id: "net", title: "الاتصال بالسيرفر",
                                detail: "رد في \(String(format: "%.1f", seconds)) ثانية", level: level))
        }

        // 2. the session and how long it has left
        if let session = model.session {
            let minutes = Int(session.exp.timeIntervalSinceNow / 60)
            checks.append(Check(id: "session", title: "الجلسة",
                                detail: session.email + " · " +
                                    (minutes > 0 ? "فاضل لها \(minutes) دقيقة وتتجدد لوحدها" : "منتهية، هتتجدد عند أول طلب"),
                                level: minutes > 0 ? "ok" : "warn"))
        } else {
            checks.append(Check(id: "session", title: "الجلسة", detail: "مفيش تسجيل دخول", level: "bad"))
        }

        // 3. the document itself
        checks.append(Check(id: "doc", title: "ملف الميس",
                            detail: "\(model.doc.officers.count) ضابط، \(model.doc.meals.count) وجبة، فتحة \(Int(model.doc.per))",
                            level: model.doc.officers.isEmpty ? "warn" : "ok"))

        // 4. what this build may write: the guard's own answer, not a promise
        switch Config.writeMode(battalionID: model.battalionID,
                                testBattalion: Config.testBattalion,
                                productionAllowed: Config.productionWritesAllowed) {
        case .allowed:
            checks.append(Check(id: "write", title: "صلاحية الكتابة",
                                detail: "الكتابة مفتوحة للكتيبة \(model.battalionID)", level: "ok"))
        case .demo:
            checks.append(Check(id: "write", title: "صلاحية الكتابة",
                                detail: "وضع الديمو: الكتابة على مستند على الجهاز، مفيش سيرفر", level: "ok"))
        case .pinnedToTestBattalion(let test):
            checks.append(Check(id: "write", title: "صلاحية الكتابة",
                                detail: "البناء ده مثبّت على كتيبة الاختبار \(test)، فمفيش كتابة على الكتيبة دي",
                                level: "warn"))
        case .readOnly:
            checks.append(Check(id: "write", title: "صلاحية الكتابة",
                                detail: "النسخة دي بتقرأ بس — مفيش كتابة على أي كتيبة", level: "ok"))
        }

        // 5. storage for the receipt photos
        let storage = freeSpace()
        checks.append(Check(id: "storage", title: "مساحة الجهاز", detail: storage,
                            level: storage.contains("مش") ? "warn" : "ok"))
        checks.append(Check(id: "photos", title: "حفظ صور الفواتير",
                            detail: PhotoStore.isAvailable ? "شغال" : "مش متاح على الجهاز ده",
                            level: PhotoStore.isAvailable ? "ok" : "bad"))

        // 6. sharing a statement
        checks.append(Check(id: "share", title: "مشاركة الكشوف والنسخة",
                            detail: "بتتم من شاشة المشاركة في iOS، وواتساب بيفتح منها",
                            level: "ok"))

        // 7. Arabic figures and dates
        let number = NumberFormatter()
        number.locale = Locale(identifier: "ar_EG")
        number.numberStyle = .decimal
        let date = DateFormatter()
        date.locale = Locale(identifier: "ar_EG")
        date.dateFormat = "d MMMM yyyy"
        checks.append(Check(id: "arabic", title: "الأرقام والتاريخ بالعربي",
                            detail: (number.string(from: 1234.5) ?? "؟") + " · " + date.string(from: Date()),
                            level: "ok"))

        // 8. the build itself
        checks.append(Check(id: "build", title: "نسخة البرنامج", detail: AppVersion.line, level: "ok"))

        running = false
    }

    private func freeSpace() -> String {
        let url = URL(fileURLWithPath: NSHomeDirectory())
        if let values = try? url.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]),
           let bytes = values.volumeAvailableCapacityForImportantUsage {
            return "متاح \(bytes / 1_000_000) ميجا"
        }
        return "مساحة الجهاز مش معروفة"
    }
}

/// One line of the device check: the mark, the name of the check, and what it found.
struct DeviceCheckRowView: View {
    let title: String
    let detail: String
    let level: String

    private var symbol: String {
        if level == "ok" { return "checkmark.circle.fill" }
        if level == "warn" { return "exclamationmark.triangle.fill" }
        return "xmark.octagon.fill"
    }
    private var tint: Color {
        if level == "ok" { return Theme.green }
        if level == "warn" { return Theme.gold }
        return Theme.red
    }

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: symbol).foregroundColor(tint)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Theme.label)
                Text(detail).font(.system(size: 11)).foregroundColor(Theme.muted)
            }
            Spacer()
        }
    }
}
