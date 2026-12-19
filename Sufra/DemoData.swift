import Foundation
#if canImport(UIKit)
import UIKit
#endif

/// Sample battalion used only for screenshots and for anyone opening the app in
/// demo mode. It never talks to the server: every write is ignored.
enum DemoData {

    static let today = "2026-12-15"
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
        {"id":"b4","item":"خضار","unit":"كيلو","qty":12,"total":340,"paid":340,"who":"تاجر الخضار","p":3,"d":"2026-12-14","by":"طاهر"}
      ],
      "sp": [{"who":"مورد الأرز","a":200,"d":"2026-12-15","p":3,"at":1797331200000}],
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
         "ings":[{"n":"لحمة","s":"b","use":2,"q":2,"p":860}]},
        {"id":"m2","date":"2026-12-14","t":"d","name":"عشا","total":160,"sub":true,"eaters":["o1","o2"],
         "ings":[{"n":"أرز","s":"b","use":5,"q":5,"p":160}]},
        {"id":"m3","date":"2026-12-13","t":"b","name":"فطار ضيوف","total":96,"eaters":["o1"],"g":{"n":3,"mode":"f"},
         "ings":[{"n":"أرز","s":"b","use":3,"q":3,"p":96}]},
        {"id":"m4","date":"2026-12-12","t":"l","name":"عزومة","total":430,"eaters":["o2"],"g":{"n":1,"mode":"o","host":"o2"},
         "ings":[{"n":"لحمة","s":"b","use":1,"q":1,"p":430}]}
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

    /// The screens that read the server — the members list and the payment requests — have nothing
    /// to show in demo mode, so their screenshot is a picture of an empty state that passes for a
    /// tested screen: the walk taps «فصل» and «رفض» on nothing and calls it green. These rows are
    /// the demo's own, decoded from the same shapes the server sends. Nothing is sent, nothing is
    /// saved, and no battalion anywhere is touched — a demo session never leaves the device.
    ///
    /// Every name says «ديمو» on purpose. A row that looked like a real man would be read as one on
    /// a screenshot, and the officers list already carries the demo's own officers.
    static let members = """
    [{"user_id":"demo-owner","role":"owner","display_name":"مدير ديمو","officer_ref":""},
     {"user_id":"demo-deputy","role":"deputy","display_name":"نائب ديمو","officer_ref":""},
     {"user_id":"demo-officer","role":"officer","display_name":"ضابط ديمو","officer_ref":"o1"}]
    """

    /// One request waiting for a decision, so «رفض» and «تأكيد» have something to press, and one
    /// already decided, so the decided section is not a picture of nothing either.
    static let paymentRequests = """
    [{"id":9001,"user_id":"demo-officer","officer_ref":"o1","officer_name":"ضابط ديمو",
      "amount":100,"note":"طلب ديمو مستني قرارك","status":"pending",
      "created_at":"2026-12-14T09:00:00Z","decided_at":null,"decided_by":null,
      "confirmed_amount":null,"decision_note":""},
     {"id":9002,"user_id":"demo-officer","officer_ref":"o1","officer_name":"ضابط ديمو",
      "amount":60,"note":"طلب ديمو اتأكد","status":"confirmed",
      "created_at":"2026-12-10T09:00:00Z","decided_at":"2026-12-10T10:00:00Z",
      "decided_by":"مدير ديمو","confirmed_amount":60,"decision_note":""}]
    """

    static let invites = """
    [{"code":"DEMO-DEPUTY-1","kind":"deputy","officer_ref":"","display_name":"نائب ديمو"}]
    """

    static var memberRows: [BattalionMember] { decoded(members) }
    static var paymentRequestRows: [PaymentRequest] { decoded(paymentRequests) }
    static var inviteRows: [Invite] { decoded(invites) }

    private static func decoded<T: Decodable>(_ json: String) -> [T] {
        (try? JSONDecoder().decode([T].self, from: Data(json.utf8))) ?? []
    }

    static func doc() -> BattalionData {
        (try? JSONDecoder().decode(BattalionData.self, from: Data(document.utf8))) ?? BattalionData()
    }

    static func raw() -> [String: Any] {
        ((try? JSONSerialization.jsonObject(with: Data(document.utf8))) as? [String: Any]) ?? [:]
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
    [{"user_id":"demo-user","role":"owner","display_name":"طاهر","officer_ref":""},
     {"user_id":"demo-deputy","role":"deputy","display_name":"نائب مسؤول الميس","officer_ref":""}]
    """

    static var members: [BattalionMember] {
        (try? JSONDecoder().decode([BattalionMember].self, from: Data(membersJSON.utf8))) ?? []
    }

    /// One request waiting on the manager's decision, so «رفض الطلب» has a row to act on and the
    /// screen can show it leaving «مستني قرارك» (٢٦١).
    static let paymentRequestsJSON = """
    [{"id":9001,"user_id":"demo-officer","officer_ref":"o2","officer_name":"سيد","amount":250,
      "note":"تحويل من البنك","status":"pending","created_at":"2026-12-15T09:00:00Z"}]
    """

    static var paymentRequests: [PaymentRequest] {
        (try? JSONDecoder().decode([PaymentRequest].self,
                                   from: Data(paymentRequestsJSON.utf8))) ?? []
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
