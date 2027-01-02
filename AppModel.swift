import Foundation
import Combine


@MainActor
final class AppModel: ObservableObject {
    @Published var session: Session?
    /// the app is locked until Face ID (or the phone's passcode) opens it
    @Published var locked = false
    @Published var booted = false
    @Published var loading = false
    @Published var error: String?
    /// One line about what just happened that he should read once and dismiss. It is not an error:
    /// nothing failed. The signup that turned out to be an account that already existed is the case
    /// this exists for.
    @Published var notice: String?
    @Published var lockoutUntil: Date?
    /// what he has typed into الجدول but not saved yet. On the model so leaving the screen does
    /// not throw it away (١٤٣).
    @Published var planDraft = PlanDraft()
    /// what he has typed into بداية الحساب but not written yet (١٠٣)
    @Published var openingDraft = OpeningDraft()

    /// What the demo battalion has already done. It has no server, so these are what makes the
    /// screens' own lists change after a discharge or a decision — a demo where the row stays put
    /// cannot tell a working button from a dead one (٢٦٠، ٢٦١).
    @Published var demoDischarged: Set<String> = []
    /// الدعوات اللي اتلغت في الديمو: القايمة اللي الشاشة بتقراها هي اللي لازم تتغير
    @Published var demoRevokedInvites: Set<String> = []
    @Published var demoDecided: [Int: String] = [:]

    @Published var member: Member?
    /// where the member row stands. The gate reads this, not `member`, so a session that has not
    /// been told who it belongs to never lands on the manager's screens: see RootGate.
    @Published var memberState: MemberState = .loading
    @Published var stock = StockResult(lines: [], totalValue: 0)
    @Published var doc = BattalionData()
    @Published var today = ""
    /// جملة الساعة اللي ورا أحدث حركة في الدفتر، أو نص فاضي لما الساعة زي ما هي. الكتابة اللي
    /// بتختم يوم بتتعلّم بيها بدل ما تعدّي ساكتة.
    @Published var clockWarning = ""
    /// تاريخ السيرفر من رأس `Date` في آخر رد. مرجع ساعة الجهاز: الدفتر ما بيعرفش تاريخ النهارده،
    /// فساعة متقدمة يوم كانت بتعدّي بلا تحذير (باب ٢، البند ٤).
    @Published var serverDate: Date?
    /// بوّابة الكتابة الواحدة (باب ٢، البند ٣): خمس دوسات على زرار الحفظ = كتابة واحدة.
    /// `internal` مش `private` عشان التست يقدر يحجزها ويقيس التوصيل نفسه (ملاحظة المراجعة ٣).
    var writing = WriteOnce()
    @Published var battalionID = "" {
        didSet { Config.currentBattalionID = battalionID }
    }
    @Published var closing = false
    @Published var expiringReceipts: [StoredReceipt] = []
    /// the document exactly as it came from the server, so a write keeps every
    /// field even the ones this app does not read yet
    var rawDoc: [String: Any] = [:]

    @Published var version = 0
    @Published var lastLoaded: Date?

    private let base = SupabaseTarget.current.url.absoluteString
    /// whether the cold-launch lock has been decided in this process
    private var lockDecided = false

    // MARK: boot

    func restore() async {
        #if DEBUG
        // screenshots and anyone opening the app in demo mode: sample battalion,
        // no session, no network. See DemoData.
        let demoEnv = ProcessInfo.processInfo.environment
        if demoEnv["SUFRA_DEMO"] == "1" {
            enterDemo(role: demoEnv["SUFRA_DEMO_ROLE"] ?? "owner",
                      discharged: demoEnv["SUFRA_DEMO_DISCHARGED"] == "1")
            // A battalion that was loaded, and then the account turned out to be in none: the state
            // a deleted account lands in. It goes through the same `memberGone()` the real path
            // calls, so a UI test can prove the join screen carries none of the old figures.
            if demoEnv["SUFRA_DEMO_ABSENT"] == "1" { memberGone() }
            // The owner has just handed the Mays over: the row comes back as deputy, the way the
            // server's own answer leaves it. It goes through the same `handOver` the screen calls,
            // so a UI test can prove the gate moves him off the manager's screens with no relaunch.
            if demoEnv["SUFRA_DEMO_HANDOVER"] == "1" {
                _ = await handOver(rawDoc, to: session?.uid ?? "demo-user")
            }
            booted = true
            return
        }
        #endif
        loadLockout()
        #if DEBUG
        let env = ProcessInfo.processInfo.environment
        if env["SUFRA_RESET_SESSION"] == "1" { Keychain.clear() }
        if env["SUFRA_RESET_LOCKOUT"] == "1" { clearFailures() }
        #endif
        if let data = Keychain.load(),
           let saved = try? JSONDecoder().decode(Session.self, from: data) {
            session = saved
            await loadInventory()
        }
        #if DEBUG
        // CI affordance: lets the screenshot run start from a real session when the
        // sign-in form itself is what is being screenshotted separately.
        if session == nil,
           let rt = ProcessInfo.processInfo.environment["SUFRA_REFRESH_TOKEN"], !rt.isEmpty {
            if let s = try? await refreshSession(refreshToken: rt) {
                session = s
                persist(s)
                await loadInventory()
            }
        }
        #endif
        booted = true
        // the reminders are the phone's own, and they were only ever handed over from the reminders
        // screen: a reminder he turned on was never scheduled until he went back there, and one the
        // phone dropped stayed dropped (٣٩)
        await syncReminders()
    }

    /// Hands the stored reminders to the phone again. Nothing is asked and nothing is said here: a
    /// phone that has not granted notifications keeps its answer, and the reminders screen is where
    /// he is told about it.
    func syncReminders() async {
        let list = Reminders.load(UserDefaults.standard.data(forKey: Reminders.storeKey))
        guard list.contains(where: { $0.enabled }) else { return }
        let status = await NotificationScheduler.status()
        guard status == .authorized || status == .provisional else { return }
        _ = await NotificationScheduler.sync(list)
    }

    #if DEBUG
    /// Puts the app in a self-contained state so every screen can be opened and
    /// photographed without an account, a network or a real battalion.
    func enterDemo(role: String, discharged: Bool = false) {
        Keychain.clear()
        session = Session(access: "demo", refresh: "demo", uid: "demo-user",
                          email: "demo@sufra.app",
                          exp: Date().addingTimeInterval(86_400))
        member = DemoData.member(role: role, discharged: discharged)
        // حساب ضابط مش مربوط بصف في الكتيبة: الحالة اللي ليها فرع تاني في صفحته (١١٧)
        if ProcessInfo.processInfo.environment["SUFRA_DEMO_UNLINKED"] == "1", let m = member {
            member = Member(role: m.role, displayName: m.displayName, battalionID: m.battalionID,
                            battalionName: m.battalionName, officerRef: nil, status: m.status)
        }
        memberState = .loaded
        battalionID = DemoData.battalionID
        doc = DemoData.doc()
        rawDoc = DemoData.raw()
        stock = StockEngine.compute(doc)
        today = DemoData.today
        demoDischarged = []
        demoRevokedInvites = []
        demoDecided = [:]
        version = 1
        error = nil
        lastLoaded = Date()
        // ران مستهدف على مسار «اقفل اليوم» محتاج يبدأ من يوم **مفتوح**، والديمو بيزرع يوم
        // ٢٠٢٦-١٢-١٥ مقفول (cnt 7114 · exp 7114 · dg 0). المتغير ده بيشيل صف اليوم من النسخة
        // اللي فتحت وبس — `DemoData` نفسه ما بيتغيّرش، فصور الشاشات واللي بيفتح التطبيق من غير
        // المتغير بيشوفوا نفس الصف زي الأول.
        if ProcessInfo.processInfo.environment["SUFRA_DEMO_OPEN_DAY"] == "1" {
            var opened = rawDoc
            if let days = opened["days"] as? [[String: Any]] {
                opened["days"] = days.filter { ($0["d"] as? String) != today }
            }
            applyDemo(opened)
        }
        // **بذرة مسمّاة:** يوم مقفول بعدّ **أقل** من المتوقع، فالعجز بيبقى في المستند قبل أي كتابة
        // على الشاشة. المتغير ديمو بس زي اللي فوقه، والصف بيتغيّر على النسخة اللي فتحت وبس —
        // `DemoData` نفسه ما بيتغيّرش. `exp`/`cash` مابتتغيّرش: الدرج بيتحسب من الحركة
        // (`FinanceEngine.cash`) مش من صف اليوم، فالمتوقع يفضل ٧١١٤ والعجز ٢١٤.
        if let raw = ProcessInfo.processInfo.environment["SUFRA_DEMO_SHORT_COUNT"],
           let counted = Double(raw) {
            var short = rawDoc
            // **العدّ المحفوظ:** الشاشة بتقارن بـ`CashCount.value` اللي بيقرا `count` من
            // المستند — مش `days[].cnt`. من غير السطرين دول سطر «العدّ الفعلي» (بند #820)
            // ماكانش بيظهر أصلًا، فالبند ماكانش بيتقاس.
            short["count"] = counted
            short["countD"] = today
            if var days = short["days"] as? [[String: Any]],
               let i = days.firstIndex(where: { ($0["d"] as? String) == today }) {
                let expected = (days[i]["exp"] as? NSNumber)?.doubleValue ?? counted
                days[i]["cnt"] = counted
                days[i]["dg"] = counted - expected
                short["days"] = days
            }
            applyDemo(short)
        }
        // سلة فيها صف واحد: «تفريغ السلة» مش بتظهر على سلة فاضية (الزرار جوّه فرع «فيها
        // حاجة»)، وتست الدوسة محتاج صف. الصف بيتحط على النسخة اللي فتحت وبس.
        if ProcessInfo.processInfo.environment["SUFRA_DEMO_TRASH"] == "1" {
            var withBin = rawDoc
            var rows = (withBin["trash"] as? [[String: Any]]) ?? []
            rows.append([
                "id": "trashdemo1",
                "kind": "spend",
                "label": "مصروف تجريبي",
                "at": (Date().timeIntervalSince1970 * 1000).rounded(),
                "row": ["id": "spdemo1", "who": "مورد الأرز", "a": 200,
                        "d": DemoData.today, "p": 3],
            ])
            withBin["trash"] = rows
            applyDemo(withBin)
        }
        // **مخزن فاضي:** «مفيش أصناف في المخزن. سجّل المشتريات الأول.» في شيت الوجبة
        // (`MealsView.swift:659`، بند #233) وشاشة الصرف (`IssuesView.swift:126`، بند #483)
        // بيظهر بس لما مفيش صنف مأكول ولا مصروف. المتغير ده بيفرّغ المخزن على النسخة اللي
        // فتحت وبس — `DemoData` ما بيتغيّرش، والحالة مش موجودة برّه `#if DEBUG`.
        if ProcessInfo.processInfo.environment["SUFRA_DEMO_EMPTY_STOCK"] == "1" {
            var empty = rawDoc
            empty["ost"] = []
            empty["buys"] = []
            empty["adj"] = [:]
            empty["adjI"] = [:]
            empty["mst"] = [:]
            empty["iss"] = []
            applyDemo(empty)
        }
        // **كتيبة بلا ضباط:** «ضيف الضباط الأول من الضباط» (`AccountsView.swift:39`، بند #326)،
        // «مفيش ضباط لسه» (`OfficersView.swift:62`، #409)، «لسه مفيش ضباط في الكتيبة»
        // (`MiscView.swift:102`، #476)، و«ضيف الضباط الأول» في بداية الحساب
        // (`OpenBooksView.swift:228`، #624). الصفوف اللي بتشير لضابط بتتشال معاهم عشان
        // المحرّكات ماتشتغلش على مرجع مقطوع.
        if ProcessInfo.processInfo.environment["SUFRA_DEMO_NO_OFFICERS"] == "1" {
            var none = rawDoc
            none["officers"] = []
            none["deps"] = []
            none["pays"] = []
            none["leaves"] = []
            none["offGone"] = []
            none["odue"] = []
            none["settle"] = []
            applyDemo(none)
        }
        // **بلا دفعات:** «مفيش دفعات.» (`AccountsView.swift:283`، #349).
        if ProcessInfo.processInfo.environment["SUFRA_DEMO_NO_PAYS"] == "1" {
            var none = rawDoc
            none["pays"] = []
            applyDemo(none)
        }
        // **بلا وجبات:** «مفيش وجبات على حسابه.» (`AccountsView.swift:409`، #355).
        if ProcessInfo.processInfo.environment["SUFRA_DEMO_NO_MEALS"] == "1" {
            var none = rawDoc
            none["meals"] = []
            applyDemo(none)
        }
        // **بلا نثريات:** «لسه مفيش نثريات مسجلة.» (`MiscView.swift:57`، #473) — بند النثريات
        // بيتغذّى من مخزون النثريات والمشتريات اللي نوعها «نثريات».
        if ProcessInfo.processInfo.environment["SUFRA_DEMO_NO_INCIDENTALS"] == "1" {
            var none = rawDoc
            none["mst"] = [:]
            if let buys = none["buys"] as? [[String: Any]] {
                none["buys"] = buys.filter { ($0["k"] as? String) != "m" }
            }
            applyDemo(none)
        }
        // **صرف مسجّل:** قسم «صرف (من غير فلوس)» في شيت الوجبة (`MealsView.swift:649`، #1078)
        // بيظهر بس لما فيه صرف مسجّل. الصف بيتحط على النسخة اللي فتحت وبس.
        if ProcessInfo.processInfo.environment["SUFRA_DEMO_ISSUED"] == "1" {
            var withIssue = rawDoc
            var issues = (withIssue["iss"] as? [[String: Any]]) ?? []
            issues.append(["id": "issdemo1", "k": "f", "item": "أرز", "unit": "كيلو",
                           "qty": 2, "d": DemoData.today, "p": 3])
            withIssue["iss"] = issues
            applyDemo(withIssue)
        }
        // **إجازة النهارده:** شارة «إجازة» على صف الضابط (`OfficersView.swift:186`، #417)
        // بتظهر لما الإجازة بتغطي اليوم. الصف بيتحط على النسخة اللي فتحت وبس.
        if ProcessInfo.processInfo.environment["SUFRA_DEMO_LEAVE_TODAY"] == "1" {
            var withLeave = rawDoc
            if let officers = withLeave["officers"] as? [[String: Any]],
               let first = officers.first, let oid = first["id"] as? String {
                var leaves = (withLeave["leaves"] as? [[String: Any]]) ?? []
                leaves.append(["o": oid, "from": today, "to": today, "note": "إجازة تجريبية"])
                withLeave["leaves"] = leaves
                applyDemo(withLeave)
            }
        }
        // **تصفية مدفوعة:** زرار «رجّعه» (`OfficersView.swift:279`، #424) بيظهر على التصفية
        // اللي فلوسها اتحركت بس.
        if ProcessInfo.processInfo.environment["SUFRA_DEMO_SETTLE_PAID"] == "1" {
            var withSettle = rawDoc
            if let officers = withSettle["officers"] as? [[String: Any]],
               let first = officers.first, let oid = first["id"] as? String {
                var settles = (withSettle["settle"] as? [[String: Any]]) ?? []
                settles.append(["id": "settledemo1", "o": oid,
                                "n": (first["name"] as? String) ?? "",
                                "net": 0, "feePaid": 0, "paid": true, "d": today,
                                "why": "تصفية تجريبية"])
                withSettle["settle"] = settles
                applyDemo(withSettle)
            }
        }
        // **خطوة قابلة للتراجع:** «تراجع عن آخر عملية» (`MonitorView.swift:154`، #528) بيظهر
        // لما مكدّس التراجع فيه خطوة. السطر بيحط خطوة واحدة على النسخة اللي فتحت وبس.
        if ProcessInfo.processInfo.environment["SUFRA_DEMO_UNDO"] == "1" {
            var withUndo = rawDoc
            withUndo["undo"] = []
            if let data = try? JSONSerialization.data(withJSONObject: withUndo),
               let snapshot = String(data: data, encoding: .utf8) {
                withUndo["undo"] = [["a": "عملية تجريبية",
                                     "t": (Date().timeIntervalSince1970 * 1000).rounded(),
                                     "st": snapshot]]
                applyDemo(withUndo)
            }
        }
        // **مخزون بالسالب:** «محتاج مراجعة» (`MonthCloseView.swift:221`، #927) وسطر
        // «رصيد … — بالسالب» (`:229`، #508) بيظهروا لما الجرد يسيب صنف تحت الصفر.
        if ProcessInfo.processInfo.environment["SUFRA_DEMO_NEGATIVE_STOCK"] == "1" {
            var withNeg = rawDoc
            withNeg["adj"] = ["أرز": -5]
            applyDemo(withNeg)
        }
        // **رسالة رفض:** شريط الخطأ فوق الشاشة (`InventoryView.swift:68`، #277) بيظهر لما
        // يكون فيه خطأ محفوظ. النص هنا ديمو وبس.
        if ProcessInfo.processInfo.environment["SUFRA_DEMO_ERROR"] == "1" {
            error = "مش قادر أوصل للسيرفر دلوقتي. جرّب تاني."
        }
        // **شهر مقفول بأرشيف:** شاشة الوجبات المؤرشفة بتاخد الشهر من صف «months»، فصف واحد
        // بيفتحها. `SUFRA_DEMO_ARCHIVE=1` بيضيف شهر فيه وجبات (بنود #265 «جنيه» و#267 «مدعومة»)،
        // و`SUFRA_DEMO_EMPTY_MONTH=1` بيضيف شهر مفيهوش وجبات (بند #264 «الشهر مقفول — بتتقرا بس»).
        if ProcessInfo.processInfo.environment["SUFRA_DEMO_ARCHIVE"] == "1"
            || ProcessInfo.processInfo.environment["SUFRA_DEMO_EMPTY_MONTH"] == "1" {
            let empty = ProcessInfo.processInfo.environment["SUFRA_DEMO_EMPTY_MONTH"] == "1"
            var withMonth = rawDoc
            var months = (withMonth["months"] as? [[String: Any]]) ?? []
            months.append(["id": "monthdemo1",
                           "label": empty ? "شهر فاضي" : "شهر فيه وجبات",
                           "per": empty ? 1 : doc.per,
                           "meals": 0, "total": 0, "average": 0, "miscPerMeal": 0,
                           "approved": true, "approvedBy": "ديمو", "audit": []])
            withMonth["months"] = months
            // الأرشيف بيقرا وجبات الشهر من `arch` مش من صف `months`: من غير الصفوف دي الشاشة
            // بتفتح على «مفيش وجبات محفوظة» مهما كان صف الشهر موجود (بنود #264 «الشهر مقفول —
            // بتتقرا بس» و#265 «جنيه» و#267 «مدعومة»). الصفوف هنا نسخة من وجبات الفترة الحالية
            // ومختومة بنفس `per`، زي ما `MonthCloseEngine.close` بيختمها بالحرف.
            if !empty, let meals = withMonth["meals"] as? [[String: Any]] {
                withMonth["arch"] = meals.map { meal -> [String: Any] in
                    var row = meal
                    row["per"] = doc.per
                    return row
                }
            }
            applyDemo(withMonth)
        }
        // **ضابط نضيف:** أسباب منع الحذف (`OfficersView.swift:498`، #442) بتظهر لما الضابط
        // مسجّل في وجبات أو عليه فلوس. المتغير ده بيشيله من الوجبات ويمسح صفوفه المالية،
        // فقائمة المنع تبقى فاضية وزرار «حذف الضابط» يظهر.
        if ProcessInfo.processInfo.environment["SUFRA_DEMO_CLEAN_OFFICER"] == "1" {
            var clean = rawDoc
            if var meals = clean["meals"] as? [[String: Any]] {
                for i in meals.indices {
                    if let eaters = meals[i]["eaters"] as? [String] {
                        meals[i]["eaters"] = eaters.filter { $0 == "o3" }
                    }
                    if let ings = meals[i]["ings"] as? [[String: Any]] {
                        meals[i]["ings"] = ings
                    }
                }
                clean["meals"] = meals
            }
            clean["deps"] = []
            clean["pays"] = []
            clean["odue"] = []
            clean["settle"] = []
            applyDemo(clean)
        }
        // **صنف خلص من المخزن:** كارت «حاجات خلصت» (`InventoryView.swift:253` و`:260`، بند #285
        // و#286) بيظهر لما يكون فيه صنف رصيده صفر. الصف هنا بيستهلك كل «خضار» اللي اتشرت (١٢
        // كيلو)، فالرصيد يبقى صفر والصنف يفضل في القايمة بدل ما يختفي. ديمو بس.
        if ProcessInfo.processInfo.environment["SUFRA_DEMO_FINISHED_STOCK"] == "1" {
            var done = rawDoc
            var used = (done["used"] as? [String: Any]) ?? [:]
            used["خضار"] = 12
            done["used"] = used
            applyDemo(done)
        }
        // **بلا أنبوبة غاز:** «مفيش أنبوبة» في المتنوع (`MiscView.swift:46`، بند #764) — النص ده
        // بيظهر بس لما مفيش أنبوبة شغالة في المستند.
        if ProcessInfo.processInfo.environment["SUFRA_DEMO_NO_GAS"] == "1" {
            var noGas = rawDoc
            noGas["gasCylinders"] = []
            applyDemo(noGas)
        }
        // **صرف من غير تاريخ:** سطر «من غير تاريخ» في سجل الصرف (`IssuesView.swift:284`، بند #755).
        // الشاشة بتقرا `d` فاضي على إنه «مش مسجّل»، والصف ده بيفتح الحالة من غير ما يخترع تاريخ.
        if ProcessInfo.processInfo.environment["SUFRA_DEMO_ISSUE_NO_DATE"] == "1" {
            var withIssue = rawDoc
            var issues = (withIssue["iss"] as? [[String: Any]]) ?? []
            issues.append(["id": "issdemo2", "k": "f", "item": "سكر", "unit": "كيلو",
                           "qty": 1, "d": "", "p": 3])
            withIssue["iss"] = issues
            applyDemo(withIssue)
        }
        // **تصفية عليها باقي:** «رصيد متبقّي:» في صف اللي ساب الميس (`OfficersView.swift:269`،
        // بند #423) بيظهر لما صافي التصفية ما يكونش صفر. الصف بيتحط على النسخة اللي فتحت وبس.
        if ProcessInfo.processInfo.environment["SUFRA_DEMO_SETTLE_OWED"] == "1" {
            var withOwed = rawDoc
            var settles = (withOwed["settle"] as? [[String: Any]]) ?? []
            settles.append(["id": "settledemo2", "o": "o3", "n": "كريم", "net": 25,
                            "feePaid": 0, "paid": true, "d": today, "why": "تصفية تجريبية"])
            withOwed["settle"] = settles
            applyDemo(withOwed)
        }
        // **تنبيه معاه حل:** وجبة معلّمة بأنبوبة مش موجودة، فالمراقبة بتطلع تنبيه «خطأ» ومعه حل
        // مقترح. بيفتح شيت التفاصيل (`MonitorView.swift:254` «الحل المقترح» و`:259` «مكانها»
        // و`:283` «خطأ» و`:289` «تنبيه» و`:293` «تم» — بنود #1093 #1094 #767 #532 #533) وشيت
        // التأكيد اللي قبل التنفيذ (`:384` و`:398` «نفّذ» و`:413` «إلغاء» — بنود #538 #539 #540).
        // الحالة دي مش موجودة في الديمو العادي: كل تنبيهاته «ملاحظة عادية» ومفيش ولا واحد فيهم
        // خطة، فالشيتين دول ماكانوش بيتفتحوا خالص. ديمو بس.
        if ProcessInfo.processInfo.environment["SUFRA_DEMO_MONITOR_PLAN"] == "1" {
            var withTag = rawDoc
            if var meals = withTag["meals"] as? [[String: Any]], !meals.isEmpty {
                meals[0]["gasCylinder"] = "gone1"
                meals[0].removeValue(forKey: "gasCents")
                withTag["meals"] = meals
            }
            applyDemo(withTag)
        }
        // **المراقبة الهادية:** فرع «كل حاجة مظبوطة» (`MonitorView.swift:125-140`) و«مفيش حاجة
        // محتاجة انتباهك دلوقتي.» (`:180-187`) بيتشرطوا بـ`findings.isEmpty`، والديمو العادي فيه
        // تنبيهات مقصودة (الفترة مفتوحة، أساسي مش مسجل، رقم تليفون ناقص) — فالحالة الهادية مالهاش
        // طريق في الديمو. المتغير ده بياخد `DemoData.quiet` اللي بيقفلهم من غير ما يلمس
        // `DemoData.document`، فالتستات اللي بتقيس حالة التنبيهات (`:48` و`:59`) بتفضل على
        // الديمو العادي. ديمو بس.
        if ProcessInfo.processInfo.environment["SUFRA_DEMO_MONITOR_QUIET"] == "1" {
            applyDemo(DemoData.quiet(rawDoc))
        }
        // **الفترة مفتوحة من يوم:** النص القصير في كارت الفترة (`MonitorView.swift:89`، بند #765)
        // بيظهر لما اليوم يكون تاني يوم من الفترة. باقي الأيام بتاخد صيغة «من N يوم» (بند #766).
        if ProcessInfo.processInfo.environment["SUFRA_DEMO_PERIOD_ONE_DAY"] == "1" {
            var oneDay = rawDoc
            if let day = DayText.date(today),
               let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: day) {
                oneDay["perStart"] = DayText.day(yesterday)
            }
            applyDemo(oneDay)
        }
        DemoData.seedReceipt(id: "phdemo1")
        expiringReceipts = [StoredReceipt(id: "phdemo1",
                                          createdAt: Date().addingTimeInterval(-29.4 * 86_400),
                                          bytes: 148_000)]
        openDemoBooks()
    }

    /// The demo's books open on their own, with the figures the document already holds.
    ///
    /// «بداية الحساب» is a form: its asset side is what the manager types, so an untouched demo
    /// shows nothing there and the fee already in the drawer reads as a difference — and the open
    /// button refuses any difference at all (`OpeningRules.canFix`), so every screen that needs the
    /// books stayed shut in demo mode (item 263). This writes the same record the screen writes,
    /// from the document's own figures, with the difference kept as the mess's equity — which is
    /// what the equity line is for. Demo only: a real battalion still goes through the screen, and
    /// nothing here runs when the session is not the demo.
    private func openDemoBooks() {
        guard session?.access == "demo" else { return }
        // حالة «حساب لسه مفتحش»: الشاشة بتقفل خاناتها بعد الفتح بالتصميم، فالتستات اللي بتكتب
        // أرصدة افتتاحية محتاجة ديمو مفتوحش. المتغير ده ديمو بس.
        if ProcessInfo.processInfo.environment["SUFRA_DEMO_BOOK_CLOSED"] == "1" { return }
        var raw = rawDoc
        var books = raw["books"] as? [String: Any] ?? [:]
        for (key, value) in DemoBooks.opening(doc) { books[key] = value }
        // **فرق مقصود:** «فرق لسه … جنيه» (`OpenBooksView.swift:120`، #621) بيظهر لما طرفي
        // المعادلة ما يتساووش. المتغير ده بيزوّد ٥ جنيه على النقد بعد الفتح، فالفرق ٥. ديمو بس.
        if ProcessInfo.processInfo.environment["SUFRA_DEMO_BOOK_GAP"] == "1",
           let cash = (books["cash"] as? NSNumber)?.doubleValue {
            books["cash"] = cash + 5
        }
        raw["books"] = books
        rawDoc = raw
        print("DEMO-BOOKS open=\(books["open"] ?? "-") cash=\(books["cash"] ?? "-") stock=\(books["stock"] ?? "-") gas=\(books["gas"] ?? "-") equity=\(books["equity"] ?? "-")")
    }
    #endif

    // MARK: auth

    // MARK: wrong-password lockout

    private static let attemptsKey = "sufra.failedAttempts"
    private static let lockoutKey = "sufra.lockoutUntil"

    private var failedAttempts: Int {
        get { UserDefaults.standard.integer(forKey: Self.attemptsKey) }
        set { UserDefaults.standard.set(newValue, forKey: Self.attemptsKey) }
    }

    private func loadLockout() {
        let until = UserDefaults.standard.double(forKey: Self.lockoutKey)
        lockoutUntil = until > 0 ? Date(timeIntervalSince1970: until) : nil
        if let until = lockoutUntil, until <= Date() {
            lockoutUntil = nil
            UserDefaults.standard.removeObject(forKey: Self.lockoutKey)
            failedAttempts = 0
        }
    }

    var isLockedOut: Bool {
        if let until = lockoutUntil { return until > Date() }
        return false
    }

    var lockoutMessage: String {
        guard let until = lockoutUntil else { return "" }
        let mins = max(1, Int(ceil(until.timeIntervalSinceNow / 60)))
        return "وقفت المحاولة بعد \(Config.maxFailedAttempts) مرات كلمة سر غلط. جرّب تاني بعد \(mins) دقيقة."
    }

    private func registerFailure() {
        failedAttempts += 1
        if failedAttempts >= Config.maxFailedAttempts {
            let until = Date().addingTimeInterval(Double(Config.lockoutMinutes) * 60)
            lockoutUntil = until
            UserDefaults.standard.set(until.timeIntervalSince1970, forKey: Self.lockoutKey)
        }
    }

    private func clearFailures() {
        failedAttempts = 0
        lockoutUntil = nil
        UserDefaults.standard.removeObject(forKey: Self.lockoutKey)
    }

    // MARK: the lock

    /// Face ID locks the app when it is opened cold with a saved session. The decision is made
    /// once, when the process starts, so coming back from the background never locks it again —
    /// and an app killed in the background locks when it is opened, because that is a cold launch.
    func lockOnColdLaunch() {
        guard !lockDecided else { return }
        lockDecided = true
        locked = AppLock.shouldLock(.coldLaunch, hasSession: session != nil,
                                    isDemo: session?.access == "demo")
    }

    func unlock() {
        locked = false
    }

    func signIn(email: String, password: String, captcha: String?) async {
        if isLockedOut {
            error = lockoutMessage
            return
        }
        loading = true
        error = nil
        defer { loading = false }

        var body: [String: Any] = ["email": email, "password": password]
        if let captcha, !captcha.isEmpty {
            body["gotrue_meta_security"] = ["captcha_token": captcha]
        }

        do {
            let data = try await send(
                path: "/auth/v1/token?grant_type=password",
                method: "POST",
                body: body,
                token: nil
            )
            let s = try parseSession(data, fallbackEmail: email)
            session = s
            persist(s)
            clearFailures()
            await loadInventory()
        } catch {
            let message = (error as? ApiError)?.message ?? error.localizedDescription
            if message.contains("الإيميل أو كلمة السر غلط") {
                registerFailure()
                self.error = isLockedOut ? lockoutMessage : message
            } else {
                self.error = message
            }
        }
    }

    /// صف راجع من recover_key: السؤال والملح والnonce والنص المشفّر، ومن غير أي إيميل ولا user_id.
    struct RecoveryRow: Identifiable {
        let id = UUID()
        let displayName: String
        let question: String
        let salt: String
        let nonce: String
        let cipher: String
        let iters: Int
    }

    /// بيدوّر على الاسم بالظبط بعد التطبيع، والسيرفر بيرجّع صف لكل حساب ليه سؤال أمان.
    func recoveryLookup(name: String) async -> (rows: [RecoveryRow], problem: String?) {
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !n.isEmpty else { return ([], "اكتب اسمك زي ما هو في الكتيبة.") }
        do {
            let data = try await send(path: "/rest/v1/rpc/recover_key", method: "POST",
                                      body: ["p_name": n], token: nil)
            let arr = (try? JSONSerialization.jsonObject(with: data)) as? [[String: Any]] ?? []
            let rows = arr.map { o in
                RecoveryRow(displayName: (o["display_name"] as? String) ?? "",
                            question: (o["question"] as? String) ?? "",
                            salt: (o["salt"] as? String) ?? "",
                            nonce: (o["nonce"] as? String) ?? "",
                            cipher: (o["ciphertext"] as? String) ?? "",
                            iters: (o["iters"] as? Int) ?? 0)
            }
            return (rows, nil)
        } catch {
            let m = (error as? ApiError)?.message ?? ""
            if let closed = RecoveryClosed.message(for: m) { return ([], closed) }
            if m.contains("too_many_tries") { return ([], "جرّبت كتير على الاسم ده. استنى ساعة وجرّب تاني.") }
            if m.contains("name_required") { return ([], "اكتب اسمك زي ما هو في الكتيبة.") }
            return ([], m.isEmpty ? "مش عارفين نوصل للسيرفر دلوقتي. جرّب تاني." : m)
        }
    }

    /// بيفتح النص المشفّر بالجواب، وبيدخل بالإيميل وكلمة السر اللي جوه. بيرجّع نهاية معروفة: الدخول
    /// تم، أو الجواب غلط، أو مشكلة مش من عند المستخدم. الشاشة بتعدّ المحاولات على التانية بس.
    func recoverSignIn(row: RecoveryRow, answer: String) async -> RecoveryOutcome {
        // رقم التشفير مش مقروء = عيب عندنا، مش جواب غلط. بنقف هنا بدل ما نتهم جوابه.
        guard row.iters >= 100_000 else {
            return .problem("مش عارفين نشغّل الاسترجاع دلوقتي. جرّب تاني، ولو فضل كده كلّم القائد.")
        }
        guard let salt = Data(base64Encoded: row.salt),
              let key = SecurityKeyCrypto.deriveKey(answer: answer, salt: salt,
                                                    iterations: Int32(row.iters)) else {
            return .problem("مش عارفين نشغّل الاسترجاع دلوقتي. جرّب تاني، ولو فضل كده كلّم القائد.")
        }
        guard let plain = SecurityKeyCrypto.open(nonce: row.nonce, cipher: row.cipher, key: key) else {
            return .wrongAnswer
        }
        guard let pair = SecurityKeyCrypto.split(plain) else {
            // اتفك بس اللي جوه مش إيميل وسطر وكلمة سر: عيب عندنا
            return .problem("الاسترجاع ده مش مقروء. ظبّط سؤال الأمان تاني من «حسابي» بعد ما تدخل بكلمة السر.")
        }
        // الجواب صح والنص اتفك. لو الدخول اترفض، فكلمة السر اللي جوه بقت قديمة — مش جوابه الغلط.
        await signIn(email: pair.email, password: pair.password, captcha: nil)
        if session == nil {
            let m = error ?? ""
            if m.contains("الإيميل أو كلمة السر غلط") {
                return .problem("الجواب صح، بس كلمة السر اتغيرت بعد ما ظبّطت السؤال. "
                    + "سجّل دخول بكلمة السر الجديدة، وبعدها ظبّط سؤال الأمان تاني من «حسابي».")
            }
            return .problem(m.isEmpty ? "الدخول ما تمّش. جرّب تاني." : m)
        }
        return .signedIn
    }

    /// بيحفظ سؤال الأمان. كلمة السر الحالية بتتأكد الأول، وبعدها (الإيميل + سطر جديد + كلمة السر)
    /// بيتشفّر على الجهاز بمفتاح مشتق من الجواب، والسيرفر بياخد السؤال والملح والnonce والنص
    /// المشفّر بس. بيرجّع nil لو نجح، أو الجملة اللي تتقال.
    func saveSecurityKey(question: String, answer: String, password: String) async -> String? {
        guard let s = session else { return "مش مسجل الدخول." }
        let q = question.trimmingCharacters(in: .whitespacesAndNewlines)
        guard q.count >= 3 else { return "اكتب سؤال الأمان بكلامك." }
        if let problem = SecurityKeyCrypto.answerProblem(answer) { return problem }
        if let problem = await checkPassword(password) { return problem }
        let salt = SecurityKeyCrypto.makeSalt()
        guard let key = SecurityKeyCrypto.deriveKey(answer: answer, salt: salt),
              let sealed = SecurityKeyCrypto.seal(
                SecurityKeyCrypto.payload(email: s.email, password: password), key: key) else {
            return "مش عارفين نجهّز التشفير على الجهاز. جرّب تاني."
        }
        do {
            _ = try await send(path: "/rest/v1/rpc/set_security_key", method: "POST", body: [
                "p_question": q,
                "p_answer_len": SecurityKeyCrypto.normalise(answer).count,
                "p_salt": salt.base64EncodedString(),
                "p_nonce": sealed.nonce,
                "p_ciphertext": sealed.cipher,
                "p_iters": Int(SecurityKeyCrypto.iterations)
            ], token: s.access)
        } catch {
            let m = (error as? ApiError)?.message ?? ""
            return m.isEmpty ? "السيرفر ما حفظش السؤال. جرّب تاني." : m
        }
        UserDefaults.standard.set(true, forKey: "securityKeySet")
        return nil
    }

    /// بيتأكد من كلمة السر الحالية بنفس نداء الدخول، وبيرجع nil لو صحت أو الجملة اللي تتقال.
    /// الشاشة بتستخدمه عشان ما تطلبش الإيميل الجديد غير بعد ما كلمة السر تبقى صح.
    func checkPassword(_ password: String) async -> String? {
        guard let s = session else { return "مش مسجل الدخول." }
        guard !password.isEmpty else { return "اكتب كلمة السر الحالية الأول." }
        do {
            _ = try await send(path: "/auth/v1/token?grant_type=password", method: "POST",
                               body: ["email": s.email, "password": password], token: nil)
            return nil
        } catch {
            let m = (error as? ApiError)?.message ?? ""
            if m.contains("الإيميل أو كلمة السر غلط") { return "كلمة السر مش صح." }
            return m.isEmpty ? "مش عارفين نتأكد من كلمة السر دلوقتي. جرّب تاني." : m
        }
    }

    /// تغيير إيميل الدخول. الترتيب اللي طلبه بالحرف: كلمة السر الحالية الأول، ولو صحت بس بيتطلب
    /// الإيميل الجديد مرتين. كلمة السر بتتأكد بنفس نداء الدخول اللي شاشة الدخول بتستخدمه، مش بمقارنة
    /// محلية. بترجع `EmailChange.Outcome`: نهاية معروفة ومعاها الجملة، والشاشة ما بتقراش النص.
    func changeEmail(currentPassword: String, newEmail: String, confirm: String) async -> EmailChange.Outcome {
        guard let s = session else { return .refused("مش مسجل الدخول.") }
        let a = newEmail.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let b = confirm.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !a.isEmpty else { return .refused("اكتب الإيميل الجديد.") }
        guard a.contains("@"), a.contains("."), !a.hasPrefix("@"), !a.hasSuffix("@") else {
            return .refused("الإيميل ده مش مكتوب صح.")
        }
        guard a == b else { return .refused("الإيميلين مش زي بعض.") }
        guard a != s.email.lowercased() else { return .refused("ده نفس الإيميل اللي بتدخل بيه.") }
        guard !currentPassword.isEmpty else { return .refused("اكتب كلمة السر الحالية الأول.") }

        // ١) كلمة السر الحالية، بنفس نداء الدخول
        do {
            _ = try await send(path: "/auth/v1/token?grant_type=password", method: "POST",
                               body: ["email": s.email, "password": currentPassword], token: nil)
        } catch {
            let m = (error as? ApiError)?.message ?? ""
            if m.contains("الإيميل أو كلمة السر غلط") { return .refused("كلمة السر مش صح.") }
            return .refused(m.isEmpty ? "مش عارفين نتأكد من كلمة السر دلوقتي. جرّب تاني." : m)
        }

        // ٢) التغيير نفسه
        var changed = false, pending = false
        do {
            let data = try await send(path: "/auth/v1/user", method: "PUT",
                                      body: ["email": a], token: s.access)
            let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
            let now = ((obj["email"] as? String) ?? "").lowercased()
            let asked = ((obj["new_email"] as? String) ?? "").lowercased()
            changed = now == a
            pending = !changed && asked == a
        } catch {
            let m = (error as? ApiError)?.message ?? ""
            return .refused(m.isEmpty ? EmailChange.notChanged : m)
        }

        // ٣) هل الجلسة عاشت بعد التغيير؟ ده اللي بيقرر لو هيتطرد من نفسه بعد ما نجح.
        var alive = true
        do {
            _ = try await send(path: "/auth/v1/user", method: "GET", body: nil, token: s.access)
        } catch {
            alive = false
            session = nil
        }

        let outcome = EmailChange.outcome(changed: changed, pending: pending, alive: alive, wanted: a)
        switch outcome {
        case .changed:
            var keep = s
            keep.email = a
            session = keep
            persist(keep)
        case .changedSessionEnded:
            // الجلسة ماتت مع التغيير، فاللي كان بيتخزن هنا جلسة ميتة بتفضل في الكيتشين
            session = nil
            Keychain.clear()
        case .pending, .refused:
            break
        }
        return outcome
    }

    /// استرجاع بكود من مسؤول الكتيبة: بيغيّر كلمة السر. بيرجّع nil لو نجح، أو الجملة اللي تتقال.
    /// النداء بيروح من غير توكن: الضابط اللي نسي كلمة السر مش داخل أصلاً.
    func redeemRecoveryCode(code: String, password: String) async -> String? {
        let c = RecoveryCode.normalise(code)
        if let problem = RecoveryCode.problem(code: c, password: password, confirm: password) {
            return problem
        }
        do {
            let data = try await send(path: "/rest/v1/rpc/redeem_recovery_code", method: "POST",
                                      body: ["p_code": c, "p_new_password": password], token: nil)
            // ٢٨٨: الرفض بقى **رد** مش استثناء، عشان المحاولة تفضل مسجّلة بعد المعاملة.
            // `ok` غايبة = نسخة سيرفر قديمة بترمي استثناء — بنعتبرها نجاح زي الأول.
            // القراءة نفسها في `RecoveryCode.refusal(fromReply:)` عشان تتثبت بتست من غير سيرفر.
            if let refused = RecoveryCode.refusal(fromReply: data) { return refused }
            return nil
        } catch {
            let m = (error as? ApiError)?.message ?? ""
            if let known = RecoveryCode.serverMessage(m) { return known }
            return m.isEmpty ? "مش عارفين نغيّر كلمة السر دلوقتي. جرّب تاني." : m
        }
    }

    /// إصدار كود استرجاع لضابط في كتيبة المسؤول. بيرجّع الكود (بيتعرض مرة واحدة) أو السبب.
    func issueRecoveryCode(userID: String) async -> (code: String?, problem: String?) {
        guard let s = session else { return (nil, "مش مسجل الدخول.") }
        do {
            let data = try await sendTeam(path: "/rest/v1/rpc/issue_recovery_code", method: "POST",
                                          body: ["p_officer_user": userID], token: s.access)
            let text = (String(data: data, encoding: .utf8) ?? "")
                .trimmingCharacters(in: CharacterSet(charactersIn: "\" \n\r"))
            return text.isEmpty ? (nil, "السيرفر ما رجّعش كود.") : (text, nil)
        } catch {
            let m = (error as? ApiError)?.message ?? ""
            if let known = RecoveryCode.issueMessage(m) { return (nil, known) }
            return (nil, m.isEmpty ? "الكود ما اتعملش. جرّب تاني." : m)
        }
    }

    /// Deleting the account ends it on the server and here, through the web app's own
    /// delete_my_account. The server refuses while he owns a battalion that still has members:
    /// walking away would strand them, so the responsibility has to move first.
    func deleteAccount() async -> Bool {
        guard let s = session else { return false }
        error = nil
        if s.access == "demo" {
            // `balance_not_zero`: الديمو بيرد بنفس رفض السيرفر عشان الشاشة اللي بتعرض الجملة
            // تتثبت بتست واجهة — من غير سيرفر ومن غير أي بيانات حقيقية.
            #if DEBUG
            if let raw = ProcessInfo.processInfo.environment["SUFRA_DEMO_BALANCE_NOT_ZERO"],
               let money = AccountDeletion.balanceRefusal(in: "balance_not_zero:" + raw) {
                self.error = money
                return false
            }
            #endif
            signOut()
            return true
        }
        do {
            _ = try await sendRaw(path: "/rest/v1/rpc/delete_my_account", method: "POST",
                                  body: [:], token: s.access, extraHeaders: [:])
            signOut()
            return true
        } catch {
            let text = (error as? ApiError)?.message ?? ""
            if text.contains("owner_has_members") {
                self.error = AccountDeletion.ownerRefusal
                return false
            }
            if let money = AccountDeletion.balanceRefusal(in: text) {
                // the account still carries a balance: a refusal the server did send,
                // so there is nothing to probe - he settles it or takes it back first
                self.error = money
                return false
            }
            // A refusal that never arrived is not a refusal. The request may have landed and only
            // the reply been lost, and the app would then keep a dead session and tell him «جرّب
            // تاني» for ever, with the battalion document still on the phone. One question to the
            // server settles it, and nothing is deleted twice: the probe is a read.
            switch await probeAccount() {
            case .gone:
                endDeadSession(AccountDeletion.deleted)
                return true
            case .stillThere:
                self.error = text.isEmpty ? "الحساب ما اتحذفش. جرّب تاني." : text
                return false
            case .unsure:
                // Not settled. No claim either way, and the session stays as it was.
                self.error = SessionNote.probeUnsure
                return false
            }
        }
    }

    /// Whether the account behind this session is still there, asked of the server rather than
    /// guessed from a reply that never came. A read of the auth user: it writes nothing, deletes
    /// nothing, and is allowed in a read-only build.
    func probeAccount() async -> AccountProbe {
        guard let s = session, s.access != "demo" else { return .unsure }
        do {
            // The probe answers its own question from the same status, so it does not also run the
            // central verdict: one failure, one decision.
            _ = try await sendRaw(path: "/auth/v1/user", method: "GET", body: nil,
                                  token: s.access, extraHeaders: [:], judgeSession: false)
            return .stillThere
        } catch {
            let api = error as? ApiError
            return AccountProbe.of(status: api?.status, serverText: api?.serverText)
        }
    }

    /// The session the server has ended. Signed out, the battalion document gone, and the sign-in
    /// screen says why: the account is not there, the phone is fine.
    func endDeadSession(_ note: String = SessionNote.ended) {
        signOut()
        error = note
    }

    /// The one place that decides a failure ends the session. The rule itself is `SessionVerdict`,
    /// where it is pure and tested; this only carries it out, and says whether it did.
    ///
    /// A wrong password answers 401 on the sign-in, and that is not a session ending. A 401 on the
    /// refresh grant is: the refresh token is dead and the session cannot be brought back.
    @discardableResult
    func applySessionVerdict(_ status: Int?, _ serverText: String?, path: String) -> Bool {
        guard SessionVerdict.endsSession(status: status, serverText: serverText, path: path) else {
            return false
        }
        endDeadSession()
        return true
    }

    func signOut() {
        Keychain.clear()
        clearFailures()
        session = nil
        member = nil
        memberState = .loading
        notice = nil
        locked = false
        stock = StockResult(lines: [], totalValue: 0)
        clearDocument()
        error = nil
    }

    /// Everything the app read out of the battalion document, dropped in one place.
    ///
    /// The document lives in memory only, so this is the whole of what stands between one account's
    /// battalion and the next account signed in on this phone. `battalionID` carries a `didSet`
    /// that writes `Config.currentBattalionID`, so clearing it clears the stored battalion too.
    func clearDocument() {
        doc = BattalionData()
        rawDoc = [:]
        version = 0
        battalionID = ""
        stock = StockResult(lines: [], totalValue: 0)
        today = ""
        lastLoaded = nil
        expiringReceipts = []
        stale = StaleVersion()
        documentTooNew = nil
    }

    /// The server answered, and the answer is that this account is in no battalion. Whatever was
    /// read before belongs to a battalion this session no longer has, so it goes with it: the join
    /// screen must not sit on top of the old battalion's figures.
    func memberGone() {
        member = nil
        memberState = .absent
        clearDocument()
    }


    private func refreshSession(refreshToken: String) async throws -> Session {
        let data = try await send(
            path: "/auth/v1/token?grant_type=refresh_token",
            method: "POST",
            body: ["refresh_token": refreshToken],
            token: nil
        )
        return try parseSession(data, fallbackEmail: session?.email ?? "")
    }

    func persist(_ s: Session) {
        if let data = try? JSONEncoder().encode(s) {
            Keychain.save(data)
        }
    }

    // MARK: data

    /// Somebody else wrote the document after this app read it. The save refused rather than overwrote
    /// his work, and the screen offers the one thing that fixes it: load the new document.
    ///
    /// القيمة واحدة في `StaleVersion`: بتتفتح من **أي** كاتب (حفظ أو تسليم) وبتتقفل مع **أي** تحميل
    /// ناجح للمستند — مش من زرار «حمّل الجديد» بس.
    @Published private(set) var stale = StaleVersion()

    /// اللي الشاشة بتقراه (RootView): نفس القيمة، للقراءة بس.
    var staleVersion: Bool { stale.isStale }

    /// الكتابة على العلم من ملف تاني (`AppModelDoc`): الـsetter نفسه مقفول، واللي بيملك القيمة
    /// هو `AppModel`، فالملفات التانية بتنده الطريقتين دول.
    func markStale(code: String?, reason: String) { stale.refused(code: code, reason: reason) }
    func markFresh() { stale.loaded() }

    /// The schema number of a document this build is too old to read (item 40). Non-nil means the
    /// load was refused before any screen was drawn: the shape is newer than this build knows, so
    /// every figure on screen would be missing whatever the newer build added, and the refusal
    /// would only arrive at the first write — after he had read the numbers.
    @Published var documentTooNew: Int?

    /// The button behind a stale save: bring the document down and clear the offer.
    func reloadNow() async {
        // التحميل الناجح هو اللي بيقفل البانر (تحت في `loadInventory`)، مش الضغط نفسه:
        // ضغطة فاشلة ما تقفلش بانر بيقول الحقيقة
        await loadInventory()
    }

    func loadInventory() async {
        guard var s = session else { return }
        if s.access == "demo" { return }
        // a screen refreshing does not blank what is already known; only the first answer decides
        // which screens this session may see
        if member == nil { memberState = .loading }
        loading = true
        error = nil
        defer { loading = false }
        do {
            if s.needsRefresh {
                s = try await refreshSession(refreshToken: s.refresh)
                session = s
                persist(s)
            }
            let memberData = try await send(
                path: "/rest/v1/members?select=role,display_name,officer_ref,battalion_id,status,battalions(name)&user_id=eq.\(s.uid)",
                method: "GET",
                body: nil,
                token: s.access
            )
            let rows = (try? JSONDecoder().decode([Member].self, from: memberData)) ?? []
            guard let m = rows.first else {
                // the server answered, and the answer is that this account is in no battalion
                memberGone()
                return
            }
            member = m
            memberState = .loaded

            let payloadData = try await send(
                path: "/rest/v1/battalion_data?select=data,version",
                method: "GET",
                body: nil,
                token: s.access
            )
            // the readable document and the raw one are published together or not at all: a payload
            // that does not decode used to leave the raw full and the readable empty, so the screens
            // read zero while the next write carried the full document over a version nobody had
            // read (item 38)
            let result = Self.loadResult(payloadData)
            guard case .ok(let loaded) = result else {
                // an answer with no readable document in it is not a document: the one from the
                // account that was here before does not stand in for it (item 47)
                clearDocument()
                if case .tooNew(let number) = result {
                    // the refusal comes before any screen, not at the first write (item 40)
                    documentTooNew = number
                    self.error = DocSchema.tooNewNote
                } else {
                    self.error = "المستند مش مقروء، فمفيش شاشات لحد ما ييجي صح."
                }
                return
            }
            // a different battalion is a different document: nothing of the old one is kept
            if !DocumentLoad.sameAccount(previous: battalionID, next: m.battalionID ?? "") {
                clearDocument()
            }
            battalionID = m.battalionID ?? ""
            rawDoc = loaded.raw
            doc = loaded.doc
            version = loaded.version
            stock = StockEngine.compute(doc)
            today = Self.dayString(Date())
            lastLoaded = Date()
            // المستند نزل: أي بانر «فيه تعديل جديد» بقى بيطلب حاجة في الإيد
            stale.loaded()
        } catch {
            let api = error as? ApiError
            // A session the server has ended is not a network problem, and it must not leave the
            // officer on the manager's screens: `member` is still set from the last good read, so
            // the gate would keep showing the battalion of an account that is gone.
            if SessionVerdict.of(status: api?.status, serverText: api?.serverText) == .dead {
                endDeadSession()
                return
            }
            // an answer we could not get is not an answer: no screens until it comes
            if member == nil { memberState = .failed }
            clearDocument()
            self.error = api?.message ?? error.localizedDescription
        }
    }

    /// What the screens read and what a write carries back, taken from the same bytes.
    struct LoadedDocument {
        let raw: [String: Any]
        let doc: BattalionData
        let version: Int
    }

    /// What a load's answer amounts to: the document, or the reason it is not this build's to read.
    enum LoadResult {
        case ok(LoadedDocument)
        /// the answer carried no document this build could read
        case unreadable
        /// a document whose schema number is newer than this build knows (item 40)
        case tooNew(Int)
    }

    /// The document in a load's answer, or nil when any part of it does not decode. Pure, so the
    /// two halves can be held against each other in a test (item 38).
    static func loadedDocument(_ payloadData: Data) -> LoadedDocument? {
        if case .ok(let loaded) = loadResult(payloadData) { return loaded }
        return nil
    }

    /// The same answer with the reason kept, so a newer document is refused by name rather than
    /// read as a shape that is missing fields (item 40).
    ///
    /// The number is read from the raw bytes first, before the typed half is trusted: a document
    /// written by a newer build may not decode here at all, and then the answer would say
    /// «مش مقروء» instead of «أحدث من التطبيق».
    static func loadResult(_ payloadData: Data) -> LoadResult {
        guard let rows = (try? JSONSerialization.jsonObject(with: payloadData)) as? [[String: Any]],
              let raw = rows.first?["data"] as? [String: Any] else { return .unreadable }
        if DocSchema.tooNew(raw) { return .tooNew(DocSchema.of(raw)) }
        guard let payloads = try? JSONDecoder().decode([BattalionPayload].self, from: payloadData),
              let payload = payloads.first,
              // the payload's two halves are optional, and a load with either missing is not a load
              let doc = payload.data,
              let version = payload.version else { return .unreadable }
        return .ok(LoadedDocument(raw: raw, doc: doc, version: version))
    }

    // MARK: cash side

    var drawerCash: Double { FinanceEngine.cash(doc) }

    var todayLines: DayLines {
        FinanceEngine.dayLines(doc, today: today, day: today)
    }

    /// يوم الدفتر: بيتحسب بتوقيت الكتيبة (`BooksTime`)، مش بتوقيت الجهاز.
    private static func dayString(_ date: Date) -> String {
        BooksTime.day(date)
    }

    /// اليوم بيتحسب من جديد عند الرجوع للمقدمة وقبل أي كتابة بتختم يوم (قرار 4): تطبيق مفتوح
    /// عبر نص الليل كان بيفضل شايل يوم أمس ويكتبه.
    func refreshToday() {
        today = BooksTime.today()
        clockWarning = Self.clockSentence(raw: rawDoc, serverDate: serverDate)
    }

    /// الجملة كلها في مكان واحد: ساعة ورا الدفتر، أو ساعة قدام السيرفر. الاتنين بيتقالوا قبل أي
    /// كتابة وبيتسجلوا في سطر السجل.
    static func clockSentence(raw: [String: Any], serverDate: Date?, now: Date = Date()) -> String {
        let behind = clockBehindSentence(raw: raw, now: now)
        if !behind.isEmpty { return behind }
        return clockAheadSentence(serverDate: serverDate, now: now)
    }

    /// ساعة الجهاز قدام ساعة السيرفر بيوم أو أكتر: الحركة اللي هتتكتب هتاخد تاريخ بعد النهارده.
    /// المرجع رأس `Date` من آخر رد؛ في الديمو مفيش شبكة فمفيش مرجع، والجملة ما بتتنطقش هناك.
    static func clockAheadSentence(serverDate: Date?, now: Date = Date()) -> String {
        guard let serverDate else { return "" }
        let ahead = now.timeIntervalSince(serverDate)
        guard ahead >= 24 * 60 * 60 else { return "" }
        let days = Int(ahead / (24 * 60 * 60))
        return "ساعة الجهاز قدام ساعة السيرفر بـ" + NumberText.plain(Double(days)) + " يوم. "
            + "الحركة اللي هتتكتب هتاخد تاريخ بعد النهارده — راجع تاريخ الجهاز قبل ما تحفظ."
    }

    /// رأس `Date` بصيغة HTTP. اللي مش مقروء بيرجع nil، وما بيتخمّنش.
    static func httpDate(_ raw: String) -> Date? {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "GMT")
        f.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
        return f.date(from: raw)
    }

    /// جملة الساعة اللي ورا أحدث حركة في المستند، أو نص فاضي. الساعة الراجعة يوم كانت بتكتب
    /// حركة بتاريخ قبل اللي قبلها من غير ما تقول حاجة.
    static func clockBehindSentence(raw: [String: Any], now: Date = Date()) -> String {
        guard let newest = newestInstant(in: raw), newest > 0 else { return "" }
        // a device a moment behind the newest row is the ordinary case (a deputy wrote a second
        // ago, this phone is a second off): only a clock a whole day behind is worth a sentence
        let nowMillis = now.timeIntervalSince1970 * 1000
        guard nowMillis < newest - 24 * 60 * 60 * 1000 else { return "" }
        let day = BooksTime.day(Date(timeIntervalSince1970: newest / 1000))
        return "ساعة الجهاز ورا آخر حركة في الدفتر (" + day + "). راجع تاريخ الجهاز قبل ما تحفظ."
    }

    /// أحدث `at` (بالملي ثانية) في المستند كله، من أي مصفوفة كانت.
    private static func newestInstant(in raw: [String: Any]) -> Double? {
        var newest: Double?
        func walk(_ value: Any) {
            if let dict = value as? [String: Any] {
                if let at = dict["at"] as? Double, at > 0 { newest = max(newest ?? 0, at) }
                if let at = dict["at"] as? Int, at > 0 { newest = max(newest ?? 0, Double(at)) }
                for (_, inner) in dict { walk(inner) }
            } else if let list = value as? [Any] {
                for inner in list { walk(inner) }
            }
        }
        walk(raw)
        return newest
    }

    // MARK: closing the day

    var allocationNames: [String] {
        ["الميس"] + doc.officers.map { $0.name }
    }

    /// Port of the web app's closeDay(). A count that does not match the ledger
    /// has to be allocated before the day can be recorded.
    func closeDay(count: Double?, allocation: [String: Double]) async {
        guard session != nil, !battalionID.isEmpty else { return }
        // اليوم بيتحسب من جديد قبل أي حاجة في الختم، وقبل ما سطور اليوم تتجمّع: تطبيق مفتوح
        // عبر نص الليل كان بيجمّع سطور أمس ويكتبها تحت تاريخ أمس.
        refreshToday()
        closing = true
        error = nil
        defer { closing = false }

        func rd(_ x: Double) -> Double { (x * 100).rounded() / 100 }

        let lines = todayLines
        let stockValue = stock.totalValue
        let before = BalanceEngine.recon(doc, stockValue: stockValue)
        let cashAtClose = FinanceEngine.cash(doc)
        let exp = rd(before.expectedCash)
        let dg = count.map { rd($0 - exp) }

        var rows: [(who: String, a: Double)] = []
        if let dg, abs(dg) >= BalanceEngine.countSlack {
            let allocated = allocation.values.reduce(0.0, +)
            guard abs(abs(dg) - allocated) <= 0.005 else {
                error = "التوزيع مش مظبوط — الباقي \(Theme.number(abs(abs(dg) - allocated))) جنيه لازم يتوزّع"
                return
            }
            for (name, amount) in allocation where amount > 0.005 {
                let who = name == "الميس" ? (member?.displayName ?? "مسؤول الميس") : name
                rows.append((who: who, a: rd(amount)))
            }
            guard !rows.isEmpty else {
                error = "وزّع العجز على حد الأول"
                return
            }
        }

        let who = member?.displayName ?? "مسؤول الميس"
        var docJSON = rawDoc
        // the day is written over both arrays, so both have to be readable whole first (item 77ب)
        guard let dayRows = DocRows.writable(docJSON, "days"),
              let custodyRows = DocRows.writable(docJSON, "cl") else {
            error = "السجل فيه سطر مش مقروء، فمش هقفل اليوم فوقه."
            return
        }
        var days = dayRows
        var custodies = custodyRows

        // A gap is written only for what the drawer is still off by: this screen and التقفيل both
        // compare the count against the drawer as it stands, so the same gap recorded twice — in
        // either order, from either screen — leaves one row and one amount, and no close deletes
        // a shortage it did not write.
        var after = doc
        if let dg, !rows.isEmpty {
            let short = dg < 0
            for r in rows {
                let row: [String: Any] = [
                    "id": UUID().uuidString,
                    "k": short ? "adv" : "ret",
                    "who": r.who,
                    "a": r.a,
                    "d": today,
                    "at": Date().timeIntervalSince1970 * 1000,
                    "by": who,
                    "note": (short ? "عجز" : "زيادة") + " عدّ الخزنة",
                    "p": doc.per,
                    "sg": today
                ]
                custodies.append(row)
                after.custodies.append(Custody(id: row["id"] as? String ?? UUID().uuidString,
                                               kind: short ? "adv" : "ret",
                                               who: r.who,
                                               to: "",
                                               amount: r.a,
                                               d: today,
                                               per: doc.per,
                                               at: row["at"] as? Double,
                                               by: who,
                                               note: (short ? "عجز" : "زيادة") + " عدّ الخزنة",
                                               sg: today))
            }
        }

        // the web app works the gap out after the allocation is in place
        let sides = BalanceEngine.sides(after, stockValue: stockValue, counted: count)
        let sysDiff = BalanceEngine.recon(after, stockValue: stockValue).systemDiff

        let rec: [String: Any] = [
            "d": today,
            "at": Date().timeIntervalSince1970 * 1000,
            "inn": lines.inn,
            "out": lines.out,
            "net": lines.net,
            "cash": rd(cashAtClose),
            "gap": rd(sides.gap),
            "n": lines.rows.count,
            "cnt": (count.map { rd($0) as Any }) ?? NSNull(),
            "exp": exp,
            "dg": (dg.map { rd($0) as Any }) ?? NSNull(),
            "by": who,
            "sgs": rows.isEmpty ? (NSNull() as Any) : (rows.map { ["who": $0.who, "a": $0.a] as [String: Any] } as Any),
            "sys": sysDiff
        ]
        if let idx = days.firstIndex(where: { ($0["d"] as? String) == today }) {
            days[idx] = rec
        } else {
            days.insert(rec, at: 0)
        }
        if days.count > 120 { days = Array(days.prefix(120)) }

        docJSON["days"] = days
        docJSON["cl"] = custodies
        if let c = count {
            // the count is a fact about the drawer, with the day and the period it belongs to, so a
            // count taken from تقفيل اليوم reads the same way as one taken from دفتر الخزنة
            docJSON = CashCount.recorded(docJSON, value: rd(c), day: today,
                                         at: Date().timeIntervalSince1970 * 1000, period: doc.per)
            // and the drawer the books expected when it was taken, so a difference compares
            // against that figure and not with the drawer as it stands today
            docJSON["countExp"] = rd(FinanceEngine.ledgerRows(doc, today: today).last?.bal ?? 0)
        }
        if let dg, !rows.isEmpty {
            let what = dg < 0 ? "عجز" : "زيادة"
            let spread = rows.map { $0.who + " " + Theme.number($0.a) }.joined(separator: " · ")
            appendLog(&docJSON, what + " عدّ الخزنة " + Theme.number(abs(dg)) + " جنيه — اتوزّع: " + spread)
        }

        await push(docJSON, expectedVersion: version)
    }

    /// `stamp` false means this write must not put the battalion stamp on the document: the
    /// restore path passes it, so a pasted old copy is never certified as this battalion's own
    /// (brief #kd8vo6 §٢ب). Every other caller keeps the default.
    /// اللي بيتكتب فعلًا بعد الحرّاس: اليوم بيتحسب من جديد، وتحذير الساعة بيتسجل، وبوابة الشهر
    /// بتفحص، والختم بيتحط، والأسطوانة الزيادة بتتوقف — **من غير أي دفع**.
    /// `nil` معناها الكتابة اترفضت، والجملة في `error`.
    ///
    /// التسليم بيستخدمها عشان المستند يتكتب **مرة واحدة** جوّه `hand_over`، بدل ما `push` يكتبه
    /// بالختم والـRPC يكتبه تاني بالخام: الكتابة التانية كانت بتمسح `schema`/`bid` وترجّع الأسطوانة
    /// الموقوفة، ورفض الـRPC كان بيسيب المستند متغيّر (المخالفة `#pcy2mh`).
    func preparedForWrite(_ docJSON: [String: Any], stamp: Bool = true) async -> [String: Any]? {
        // the day is recomputed on the way into every write, so an app left open past midnight
        // cannot file today's rows under yesterday (decision 4)
        refreshToday()
        // وساعة جهاز ورا آخر حركة في الدفتر مابتكتبش ساكتة في أي كتابة مؤرخة، مش في تقفيل اليوم
        // بس: الجملة بتظهر في notice وبتتسجل في سجل المستند (سيناريو 18)
        var docJSON = docJSON
        if !clockWarning.isEmpty {
            appendLog(&docJSON, clockWarning)
            notice = clockWarning
        }
        guard session != nil else { return nil }
        // a document written by a build that knows a shape this one does not is not ours to write
        // over, and the refusal says so in a sentence (item 40)
        guard !DocSchema.tooNew(docJSON) else {
            error = DocSchema.tooNewNote
            return nil
        }
        // الشهر المقفول قراءة فقط: الحارس هنا في `push` — الباب اللي كل كتابة بتعدّي عليه، مش في
        // `writeDoc` بس (كانت ٤٠ نداء `push` مباشر بتفلت منه). `stamp: false` هو مسار استرجاع
        // النسخة، وله حارسه هو، فما بيتحكمش من هنا.
        if stamp, let problem = MonthCloseGate.closedMonthWriteProblem(before: rawDoc, after: docJSON) {
            error = problem
            return nil
        }
        let stamped = DocSchema.stamped(docJSON, battalionID: stamp ? battalionID : "")
        // The one-cylinder rule, satisfied here instead of left to the server. The screens let him
        // buy a second cylinder while one is still open, and the database refuses that document as
        // `gas_multiple_open` with nothing on the screen that caused it to fix. Parking the extras
        // as waiting moves no money — a waiting cylinder keeps its whole value in the gas balance —
        // and the notice names them, so his document never changes without him being told.
        //
        // A cylinder the meals are still marked on is not parked: parking it leaves a mark pointing
        // at a waiting cylinder, which the database refuses as `gas_unsettled_not_open`. That
        // sentence says how to clear it first.
        var payload = stamped
        if let park = GasGuard.parked(payload), !park.ids.isEmpty {
            let marked = GasGuard.pending(payload)
            if park.ids.allSatisfy({ (marked[$0] ?? 0) == 0 }) {
                payload = park.doc
                notice = GasGuard.parkedNote(park.ids)
            } else {
                error = GasGuard.unsettled(payload)
                return nil
            }
        }
        return payload
    }

    /// `stamp` false means this write must not put the battalion stamp on the document: the
    /// restore path passes it, so a pasted old copy is never certified as this battalion's own
    /// (brief #kd8vo6 §٢ب). Every other caller keeps the default.
    ///
    /// بيرجّع المستند اللي اتبعت فعلًا (بالختم والحرّاس)، أو `nil` لو الكتابة اترفضت. التسليم
    /// بيمرّر اللي رجع لـ`hand_over` عشان ما يبقاش فيه نسختين مختلفتين من نفس المستند.
    @discardableResult
    func push(_ docJSON: [String: Any], expectedVersion: Int, stamp: Bool = true) async -> [String: Any]? {
        guard let s = session else { return nil }
        // خمس دوسات على زرار الحفظ كانت خمس نداءات، كل واحد بيبني مستنده من نفس النسخة: الأربعة
        // الزيادة بيرفضهم حارس النسخة بـ`version_conflict`، والمستخدم بيقرأ «حد تاني عدّل» وهو اللي
        // داس. البوّابة هنا بتخلّي الزيادة ترجع من غير نداء أصلاً، وبجملة تقول إن الحفظ شغال.
        guard writing.take() else {
            error = WriteOnce.busyNote
            return nil
        }
        defer { writing.release() }
        let entered = docJSON
        guard let payload = await preparedForWrite(docJSON, stamp: stamp) else { return nil }
        // a demo battalion is a real document, and a write to it lands exactly as it would on the
        // server: in the document the screens read, with the version moving under it. Nothing is
        // sent anywhere, and nothing is dropped — a write that cannot be read back says so.
        if s.access == "demo" {
            applyDemo(payload)
            return payload
        }
        // the guard: a verification build must never write to his real document
        guard Config.mayWrite(battalionID: battalionID) else {
            error = Config.readOnlyNote
            return nil
        }
        // the gas rule, checked here rather than left to the database: a cylinder whose cost is not
        // what is left in it plus what the meals took stops the write, with a sentence that names
        // the figures and the way out — unless the document was already in that state when it was
        // loaded, in which case blocking the write would leave him with no way out at all.
        //
        // Nothing is parked and nothing is repaired here: the database counts a cylinder as open
        // only when `closed` is not true AND `waiting` is not true, so a second cylinder parked as
        // waiting, a bought one and a stranded one reopened are all states it accepts. The cylinders
        // are written exactly as the screens left them.
        if GasGuard.breaks(rawDoc).isEmpty, let broken = GasGuard.breaks(entered).first {
            error = broken.text
            return nil
        }
        // The write goes through save_data_v2, the way the web app writes it. battalion_data grants
        // the authenticated role SELECT only and RLS has a SELECT policy and nothing else, so a direct
        // PATCH is refused with «permission denied for table battalion_data» and every save from this
        // app failed. The function owns the version check and the gas validation, and answers with the
        // version the document now carries.
        do {
            let data = try await sendRaw(
                path: "/rest/v1/rpc/save_data_v2",
                method: "POST",
                body: ["p_base": expectedVersion, "p_data": payload],
                token: s.access,
                extraHeaders: [:]
            )
            guard let newVersion = Self.versionFromRPC(data) else {
                error = "السيرفر رد على الحفظ بشكل مش متوقع (مش رقم نسخة)، فمش متأكد إنه اتسجل. "
                    + "اسحب لتحديث الشاشة وشوف، ولو المستند مش هناك تاني كلّم مسؤول الميس."
                return nil
            }
            // **المحتوى والنسخة مع بعض** (BRK-CON-12): بين تحديث النسخة و`loadInventory()` كان
            // المستند لسه قديم، فأي كتابة في النافذة دي بتبعت المحتوى القديم على أساس جديد،
            // والسيرفر بيقبلها وتمسح اللي قبلها بلا تعارض. `payload` هو اللي اتبعت فعلًا، فهو
            // مستند النسخة الجديدة.
            SaveAdoption.adopt(payload, version: newVersion, into: &rawDoc, version: &version)
            stale.loaded()
            await loadInventory()
            return payload
        } catch {
            let api = error as? ApiError
            let reason = api?.reason ?? ""
            let code = api?.code
            let fallback = api?.message ?? error.localizedDescription
            // a gas refusal is answered with its own figures and the way out, never with the
            // database's own words
            if let refusal = GasGuard.refusal(reason.isEmpty ? fallback : reason, raw: entered) {
                self.error = refusal
                return nil
            }
            stale.refused(code: code, reason: reason)
            self.error = SaveRefusal.message(code: code, reason: reason, fallback: fallback)
            return nil
        }
    }

    /// The version save_data_v2 answered with. PostgREST returns a scalar function's result as JSON:
    /// a bare number, or a row keyed by the function's own name.
    static func versionFromRPC(_ data: Data) -> Int? {
        // `fragmentsAllowed` مش تفصيلة: من غيره JSONSerialization بيرفض أي رد على مستوى واحد
        // (رقم أو نص)، وsave_data_v2 بيرجّع رقم على طول. من غيرها كل حفظ ناجح كان بيتقرا كأنه
        // رد غريب، والحفظ بيتم على السيرفر والشاشة ما بتتحدثش.
        guard let value = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]) else {
            return nil
        }
        if let n = value as? Int { return n }
        if let n = value as? NSNumber { return n.intValue }
        if let row = value as? [String: Any] { return intValue(row) }
        if let list = value as? [Any] {
            for item in list {
                if let n = item as? Int { return n }
                if let n = item as? NSNumber { return n.intValue }
                if let row = item as? [String: Any], let n = intValue(row) { return n }
            }
        }
        return nil
    }

    private static func intValue(_ row: [String: Any]) -> Int? {
        for key in ["save_data_v2", "version", "v"] {
            if let n = row[key] as? Int { return n }
            if let n = row[key] as? NSNumber { return n.intValue }
        }
        return nil
    }

    /// The demo's own write: the document is replaced by what was just written and the version
    /// moves, the same two things a server round trip does for a real battalion. A document the app
    /// cannot read back is refused out loud rather than dropped on the floor.
    /// داخلي مش خاص لنفس السبب: `AppModelDoc` بيطبّقه في التسليم التجريبي.
    func applyDemo(_ docJSON: [String: Any]) {
        do {
            let data = try JSONSerialization.data(withJSONObject: docJSON)
            let next = try JSONDecoder().decode(BattalionData.self, from: data)
            doc = next
            rawDoc = docJSON
            stock = StockEngine.compute(next)
            version += 1
            error = nil
            lastLoaded = Date()
        } catch {
            self.error = "التعديل مش مقروء في النسخة التجريبية، فما اتسجلش. جرّب تاني."
        }
    }

    /// The day record already stored for today, if the day is closed.
    var todayRecord: DayRecord? {
        doc.days.first { $0.d == today }
    }

    var balance: BalanceSides {
        BalanceEngine.sides(doc, stockValue: stock.totalValue, counted: nil)
    }

    // MARK: plumbing

    func parseSession(_ data: Data, fallbackEmail: String) throws -> Session {
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let access = obj["access_token"] as? String,
              let refresh = obj["refresh_token"] as? String
        else {
            throw ApiError(message: "رد السيرفر مش مفهوم. جرّب تاني.")
        }
        let user = obj["user"] as? [String: Any]
        let uid = (user?["id"] as? String) ?? ""
        let email = (user?["email"] as? String) ?? fallbackEmail
        let expiresIn = (obj["expires_in"] as? Double) ?? 3600
        return Session(
            access: access,
            refresh: refresh,
            uid: uid,
            email: email,
            exp: Date().addingTimeInterval(expiresIn)
        )
    }

    private func send(
        path: String,
        method: String,
        body: [String: Any]?,
        token: String?
    ) async throws -> Data {
        try await sendRaw(path: path, method: method, body: body, token: token, extraHeaders: [:])
    }

    /// داخلي مش خاص: `AppModelDoc` بينده عليه للتسليم، و`private` في Swift على مستوى الملف مش النوع.
    func sendRaw(
        path: String,
        method: String,
        body: [String: Any]?,
        token: String?,
        extraHeaders: [String: String],
        judgeSession: Bool = true
    ) async throws -> Data {
        if !WriteGate.allows(path: path, method: method,
                             mayWrite: Config.mayWrite(battalionID: battalionID)) {
            throw ApiError(message: Config.readOnlyNote)
        }
        guard let url = URL(string: base + path) else {
            throw ApiError(message: "عنوان السيرفر غلط.")
        }
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.setValue(SupabaseTarget.current.anonKey, forHTTPHeaderField: "apikey")
        req.setValue("Bearer \(token ?? SupabaseTarget.current.anonKey)", forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.timeoutInterval = 25
        for (k, v) in extraHeaders { req.setValue(v, forHTTPHeaderField: k) }
        if let body {
            req.httpBody = try? JSONSerialization.data(withJSONObject: body)
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: req)
        } catch {
            throw ApiError(message: "مفيش اتصال بالإنترنت. جرّب تاني.")
        }

        // تاريخ السيرفر من رأس `Date`، على أي رد — ده المرجع الوحيد لساعة الجهاز.
        if let http = response as? HTTPURLResponse,
           let stamp = http.value(forHTTPHeaderField: "Date"),
           let date = Self.httpDate(stamp) {
            serverDate = date
        }
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        if code >= 400 {
            // The status goes onto the error now. It was computed here and dropped, so a dead
            // session and a dead server reached the screens as the same sentence.
            let failure = ApiFailure.make(status: code, body: data)
            // Every request in the app comes through here, so this is the one place a dead session
            // is caught: no screen can keep a session the server has ended.
            if judgeSession {
                applySessionVerdict(failure.status, failure.serverText, path: path)
            }
            throw failure
        }
        return data
    }
}

