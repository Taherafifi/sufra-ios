import Foundation
#if canImport(UIKit)
import UIKit
#endif

/// Sample battalion used only for screenshots and for anyone opening the app in
/// demo mode. It never talks to the server: every write is ignored.
enum DemoData {

    /// يوم الديمو الأساسي اللي التواريخ المزروعة مكتوبة عليه.
    static let baseDay = "2026-12-15"

    /// يوم الدفتر في الديمو = يوم القاهرة النهاردة، زي الهيدر والتقفيل — عشان الهيدر والتقفيل
    /// والصفوف المزروعة يتفقوا أي يوم الديمو يشتغل فيه. الشكل والحقول زي ما هي؛ التواريخ بس بتتزح.
    static var today: String { BooksTime.today() }

    static let battalionID = "demo-battalion"

    static let ownerMember = """
    {"role":"owner","display_name":"طاهر","battalion_id":"demo-battalion","battalions":{"name":"الكتيبة ١"}}
    """

    static let officerMember = """
    {"role":"officer","display_name":"محمود","officer_ref":"o1","battalion_id":"demo-battalion","battalions":{"name":"الكتيبة ١"}}
    """

    static let deputyMember = """
    {"role":"deputy","display_name":"سامي","officer_ref":"o2","battalion_id":"demo-battalion","battalions":{"name":"الكتيبة ١"}}
    """

    /// Rich enough that every screen has something real to show: officers,
    /// meals, purchases with a receipt, a closed day with a shortfall, custodies,
    /// payments, stock, indirect costs, a supplier debt and a log.
    static let document = """
    {
      "per": 3, "perStart": "2026-12-01", "cash0": 12000, "ob": 12265, "fee": 100, "gas": 150,
      "open": {"o1": 25, "o2": -10},
      "odebt": [{"who":"مورد اللحوم","a":600}],
      "odue": [{"o":"o2","a":15}],
      "officers": [
        {"id":"o1","name":"محمود","dep":100,"req":100,"ph":"01001234567"},
        {"id":"o2","name":"سيد","req":100,"ph":"01007654321"},
        {"id":"o3","name":"كريم","req":100}
      ],
      "deps": [{"o":"o1","a":100,"cash":true,"folded":false,"d":"2026-12-02"}],
      "offGone": [{"dep":40,"how":"debt","a":75,"per":3}],
      "pays": [{"o":"o1","a":100,"d":"2026-12-10","r":"الخزنة"},{"o":"o2","a":40,"d":"2026-12-15","at":1797322800000}],
      "buys": [
        {"id":"b1","item":"أرز","unit":"كيلو","qty":25,"total":800,"paid":600,"who":"مورد الأرز","p":3,"d":"2026-12-05","by":"طاهر"},
        {"id":"b2","item":"لحمة","unit":"كيلو","qty":10,"total":4300,"paid":4300,"who":"مورد اللحوم","p":3,"d":"2026-12-06","by":"طاهر"},
        {"id":"b3","item":"صابون","unit":"قطعه","qty":5,"total":100,"paid":100,"k":"m","cu":"محمود","p":3,"d":"2026-12-02","by":"طاهر","ph":["phdemo1"]},
        {"id":"b4","item":"خضار","unit":"كيلو","qty":12,"total":340,"paid":340,"who":"تاجر الخضار","p":3,"d":"2026-12-14","by":"طاهر"},
      ],
      "sp": [{"id":"spdemo1","who":"مورد الأرز","a":200,"d":"2026-12-15","p":3,"at":1797331200000}],
      "cl": [{"k":"adv","who":"محمود","a":120,"d":"2026-12-15","p":3,"by":"طاهر","note":"عهدة مشتريات","at":1797314700000},
             {"k":"ret","who":"سيد","a":60,"d":"2026-12-15","p":3,"at":1797336600000},
             {"k":"tr","who":"محمود","to":"سيد","a":30,"d":"2026-12-14","p":3}],
      "short": [{"from":"عسكري الصالة","total":100,"pays":[{"a":30,"p":3}],"got":[]}],
      "ogas": [{"q":1,"uv":150}],
      "gasCylinders": [{"id":"c1","closed":false,"waiting":false,"remainingCents":9000,
                        "costCents":9000,"source":"b"}],
      "mst": {"b|صابون":{"src":"b","item":"صابون","unit":"قطعه","q":5,"v":100}},
      "mrem": {"b|صابون":2},
      "iss": [],
      "waste": [{"item":"أرز","qty":0.5,"src":"b","v":16,"mode":"d","p":3,"unit":"كيلو"},
                {"item":"لحمة","qty":1,"src":"b","v":430,"mode":"l","p":3,"unit":"كيلو"}],
      "meals": [
        {"id":"m1","date":"2026-12-15","t":"l","at":1797334200000,"name":"غدا الضباط","total":860,"eaters":["o1","o2","o3"],
         "g":{"n":2,"mode":"c","who":"ضيوف الميس"},
         "ings":[{"n":"لحمة","s":"b","use":2,"q":2,"p":430}]},
        {"id":"m2","date":"2026-12-14","t":"d","name":"عشا","total":160,"sub":true,"eaters":["o1","o2"],
         "ings":[{"n":"أرز","s":"b","use":5,"q":5,"p":32}]},
        {"id":"m3","date":"2026-12-13","t":"b","name":"فطار ضيوف","total":96,"eaters":["o1"],"g":{"n":3,"mode":"f"},
         "ings":[{"n":"أرز","s":"b","use":3,"q":3,"p":32}]},
        {"id":"m4","date":"2026-12-12","t":"l","name":"عزومة","total":430,"eaters":["o2"],"g":{"n":1,"mode":"o","host":"o2"},
         "ings":[{"n":"لحمة","s":"b","use":1,"q":1,"p":430}]}
      ],
      "tmpl": [
        {"id":"tdemo1","name":"وجبة ديمو محفوظة","t":"l","eaters":["o1","o2"],
         "ings":[{"n":"أرز","s":"b","use":2,"q":2,"p":32}]}
      ],
      "days": [
        {"d":"2026-12-15","at":1766000000000,"inn":2000,"out":1900,"net":100,"cash":7114,"gap":0,
         "n":6,"cnt":7114,"exp":7114,"dg":0,"by":"طاهر","sgs":[],"sys":0}
      ],
      "ost":[{"n":"أرز","u":"كيلو","q":10,"uv":32,"d":"2026-12-01"}],
      "used":{},
      "adj":{},
      "log": [
        {"t":1766000000000,"u":"طاهر","a":"تسجيل مشتريات لحمة 4300"},
        {"t":1765990000000,"u":"طاهر","a":"عجز عدّ الخزنة 40 جنيه — اتوزّع: محمود 40"},
        {"t":1765980000000,"u":"محمود","a":"تسجيل وجبة غدا الضباط 2026-12-15 (900 جنيه، 3 ضابط + 2 ضيف)"}
      ]
    }
    """

    /// The invite the members screen shows: an empty section is not a tested section. Decoded from
    /// the same shape the server sends; nothing is sent, and a demo session never leaves the device.
    ///
    /// Every name says «ديمو» on purpose: a row that looked like a real man would be read as one on
    /// a screenshot.
    static let invites = """
    [{"code":"DEMO-DEPUTY-1","kind":"deputy","officer_ref":"","display_name":"نائب ديمو"}]
    """

    static var memberRows: [BattalionMember] { members }
    static var paymentRequestRows: [PaymentRequest] { paymentRequests }
    static var inviteRows: [Invite] { hidesDeputies ? [] : decoded(invites) }

    /// كتيبة مفيهاش نائب: الحالة دي بند (١٤٥)، وبتتطلب من بره في بناء الاختبار بدل ما تتفلتر
    /// من غير ما حد يشوفها. في بناء حقيقي المتغيّر مش موجود، فالديمو زي ما هو.
    static var hidesDeputies: Bool {
        #if DEBUG
        return ProcessInfo.processInfo.environment["SUFRA_DEMO_NO_DEPUTIES"] == "1"
        #else
        return false
        #endif
    }

    private static func decoded<T: Decodable>(_ json: String) -> [T] {
        (try? JSONDecoder().decode([T].self, from: Data(json.utf8))) ?? []
    }

    /// الإزاحة بالأيام بين `baseDay` ويوم القاهرة النهاردة.
    static var dayShift: Int {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = BooksTime.zone
        guard let base = DayText.date(baseDay, zone: BooksTime.zone) else { return 0 }
        return cal.dateComponents([.day], from: cal.startOfDay(for: base),
                                  to: cal.startOfDay(for: Date())).day ?? 0
    }

    /// نص ديمو بتواريخه متزحّة ليوم القاهرة: كل `yyyy-MM-dd` وكل `"at":<ملي ثانية>` بيتزح بنفس
    /// عدد الأيام، فالتباعد بين الصفوف ما بيتغيّرش والبيانات تفضل متسقة مع بعضها.
    static func shifted(_ text: String) -> String {
        let days = dayShift
        guard days != 0 else { return text }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = BooksTime.zone
        let out = NSMutableString(string: text)
        // الملي ثانية الأول: أرقام جوّه `"at"` بس، ومش بتتلخبط مع التواريخ
        if let re = try? NSRegularExpression(pattern: "\"at\":\\s*(\\d{12,16})") {
            let source = text as NSString
            let matches = re.matches(in: text, range: NSRange(location: 0, length: source.length))
            for m in matches.reversed() {
                guard let value = Double(source.substring(with: m.range(at: 1))) else { continue }
                out.replaceCharacters(in: m.range(at: 1),
                                      with: String(Int64(value) + Int64(days) * 86_400_000))
            }
        }
        // بعدها التواريخ المكتوبة، على النص بعد الزح الأول
        if let re = try? NSRegularExpression(pattern: "\\d{4}-\\d{2}-\\d{2}") {
            let current = out as String
            let source = current as NSString
            let matches = re.matches(in: current, range: NSRange(location: 0, length: source.length))
            for m in matches.reversed() {
                let day = source.substring(with: m.range)
                guard let date = DayText.date(day, zone: BooksTime.zone),
                      let moved = cal.date(byAdding: .day, value: days, to: date) else { continue }
                out.replaceCharacters(in: m.range, with: DayText.day(moved, zone: BooksTime.zone))
            }
        }
        return out as String
    }

    static func doc() -> BattalionData {
        (try? JSONDecoder().decode(BattalionData.self,
                                   from: Data(shifted(document).utf8))) ?? BattalionData()
    }

    static func raw() -> [String: Any] {
        ((try? JSONSerialization.jsonObject(with: Data(shifted(document).utf8))) as? [String: Any]) ?? [:]
    }

    /// نسخة الديمو اللي المراقبة فيها هادية: صفر تنبيهات. `MonitorEngine.findings` بيجمع
    /// تنبيهات المراقبة **وتنبيهات المراجعة** (`audit:*`)، والديمو العادي فيه منهم: الفترة مفتوحة،
    /// أساسي مش مسجل، رقم تليفون ناقص، وسطرين عهدة (الميس مديون لسيد ومحمود).
    ///
    /// النسخة دي بتقفلهم **بشغل حقيقي** زي اللي المستخدم بيعمله، مش بمسح الصفوف:
    /// - `perStart` بيتفضّى → الفترة مش مفتوحة.
    /// - كل ضابط من غير رقم بياخد رقم.
    /// - كل ضابط لسه من غير إيداع نقدي بياخد **إيداع نقدي حقيقي** في `deps`: `dep` بيكفي الحساب
    ///   بس (`FinanceEngine.feePaid` بيرجع له) والدرج مابيشوفهوش، فـ`audit:feeindrawer` بيقول
    ///   «مسجّل مدفوع ومفيش إيداع في الخزنة» — وده اللي وقع في #704. الإيداع بيمشي في الدرج
    ///   والدفتر مع بعض.
    /// - **تسوية العهدة:** اللي الميس مديون له بيتسلّم فلوسه سلفة (`adv`) بقيمة الدين بالظبط —
    ///   `custodyBalance = adv - ret - spent - trOut + trIn` (`BalanceEngine.swift:288-297`)،
    ///   فالسطر اللي بيرجّع الرصيد لصفر هو `adv` مش `ret`: `ret` بتتطرح، فبتزوّد الدين.
    ///   `cl` و`cu` و`pays` بتفضل كلها زي ما هي.
    ///
    /// متأكد منها `DemoDataTests.testTheQuietDemoHasNoMonitorFindings`.
    static func quiet(_ raw: [String: Any]) -> [String: Any] {
        var out = raw
        out["perStart"] = ""
        if var officers = out["officers"] as? [[String: Any]] {
            for i in officers.indices {
                let phone = (officers[i]["ph"] as? String ?? "")
                    .trimmingCharacters(in: .whitespaces)
                if phone.isEmpty { officers[i]["ph"] = "0100000000" + String(i) }
            }
            out["officers"] = officers
        }
        if var deposits = out["deps"] as? [[String: Any]] {
            var funded = Set<String>()
            for row in deposits {
                if let officer = row["o"] as? String, !officer.isEmpty { funded.insert(officer) }
            }
            for officer in out["officers"] as? [[String: Any]] ?? [] {
                guard let id = officer["id"] as? String, !funded.contains(id) else { continue }
                let required = (officer["req"] as? NSNumber)?.doubleValue ?? 0
                guard required > 0 else { continue }
                deposits.append(["o": id, "a": required, "cash": true, "folded": false, "d": today])
            }
            out["deps"] = deposits
        }
        guard let data = try? JSONSerialization.data(withJSONObject: out),
              let probe = try? JSONDecoder().decode(BattalionData.self, from: data) else { return out }
        var custodies = out["cl"] as? [[String: Any]] ?? []
        for name in BalanceEngine.custodyNames(probe).sorted() {
            let balance = BalanceEngine.custodyBalance(probe, name)
            guard balance < -0.005 else { continue }
            custodies.append(["k": "adv", "who": name, "a": -balance, "d": today,
                              "p": probe.per, "by": "طاهر", "note": "تسوية عهدة"])
        }
        out["cl"] = custodies
        return out
    }

    static func quietDoc() -> BattalionData {
        guard let data = try? JSONSerialization.data(withJSONObject: quiet(raw())) else { return doc() }
        return (try? JSONDecoder().decode(BattalionData.self, from: data)) ?? doc()
    }

    /// `discharged` بيحط `status` مختلف عشان شاشة المفصول تفتح في بناء الاختبار. الحالة بتتحدد من
    /// البيئة في `enterDemo`، ومش بتتغيّر في بناء حقيقي.
    static func member(role: String, discharged: Bool = false) -> Member? {
        let base: String
        switch role {
        case "officer": base = officerMember
        case "deputy": base = deputyMember
        default: base = ownerMember
        }
        guard var object = (try? JSONSerialization.jsonObject(with: Data(base.utf8))) as? [String: Any]
        else { return nil }
        object["status"] = discharged ? "discharged" : "active"
        guard let data = try? JSONSerialization.data(withJSONObject: object) else { return nil }
        return try? JSONDecoder().decode(Member.self, from: data)
    }

    /// The accounts الدعوات والأعضاء shows in the demo: the owner and one deputy. The deputy is the
    /// row «فصل» acts on, so the demo has something real to remove — a list that never changes makes
    /// a working button and a dead one look exactly alike (٢٦٠).
    static let membersJSON = """
    [{"user_id":"demo-owner","role":"owner","display_name":"مدير ديمو","officer_ref":""},
     {"user_id":"demo-deputy","role":"deputy","display_name":"نائب ديمو","officer_ref":""},
     {"user_id":"demo-officer","role":"officer","display_name":"ضابط ديمو","officer_ref":"o1"}]
    """

    static var members: [BattalionMember] {
        let all = (try? JSONDecoder().decode([BattalionMember].self,
                                              from: Data(membersJSON.utf8))) ?? []
        return hidesDeputies ? all.filter { $0.role != "deputy" } : all
    }

    /// One request waiting on the manager's decision, so «رفض الطلب» has a row to act on and the
    /// screen can show it leaving «مستني قرارك» (٢٦١).
    static let paymentRequestsJSON = """
    [{"id":9001,"user_id":"demo-officer","officer_ref":"o1","officer_name":"ضابط ديمو",
      "amount":100,"note":"طلب ديمو مستني قرارك","status":"pending",
      "created_at":"2026-12-14T09:00:00Z","decided_at":null,"decided_by":null,
      "confirmed_amount":null,"decision_note":""},
     {"id":9002,"user_id":"demo-officer","officer_ref":"o1","officer_name":"ضابط ديمو",
      "amount":60,"note":"طلب ديمو اتأكد","status":"confirmed",
      "created_at":"2026-12-10T09:00:00Z","decided_at":"2026-12-10T10:00:00Z",
      "decided_by":"مدير ديمو","confirmed_amount":60,"decision_note":""}]
    """

    static var paymentRequests: [PaymentRequest] {
        (try? JSONDecoder().decode([PaymentRequest].self,
                                   from: Data(shifted(paymentRequestsJSON).utf8))) ?? []
    }

    static func member(role: String) -> Member? {
        let json = role == "officer" ? officerMember : ownerMember
        return try? JSONDecoder().decode(Member.self, from: Data(json.utf8))
    }

    #if canImport(UIKit)
    /// A small receipt picture, drawn at runtime so the screenshots show a real
    /// photo instead of an empty box. Stored where the app keeps its receipts.
    static func seedReceipt(id: String) {
        let size = CGSize(width: 900, height: 1200)
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        let image = UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            UIColor(white: 0.98, alpha: 1).setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            let attrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.monospacedSystemFont(ofSize: 20, weight: .regular),
                .foregroundColor: UIColor(white: 0.12, alpha: 1)
            ]
            let lines = (1...26).map { "item \($0)   qty \(($0 % 4) + 1)   total \($0 * 37).00" }
                + ["", "TOTAL   1840.00", "شكراً — سُفرة"]
            for (i, line) in lines.enumerated() {
                line.draw(at: CGPoint(x: 60, y: 70 + CGFloat(i) * 40), withAttributes: attrs)
            }
        }
        if let jpeg = image.jpegData(compressionQuality: 0.7) {
            PhotoStore.cache(jpeg, id: id)
        }
    }
    #endif
}
