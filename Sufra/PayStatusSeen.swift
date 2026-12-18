import Foundation

/// ١٥٨ — إشعار حالة طلب السداد.
///
/// الشاشة كانت بتقارن حالة كل طلب بالحالة المحفوظة عندها، فإشعارين ضاعوا: واحد لو أول مرة تشوف
/// الطلب كانت بعد ما المسؤول قرر (مفيش «قبل» تقارن بيه)، وواحد لو الإشعار ظهر مرة واتقفل من غير
/// ما يترد عليه. الاتنين بقوا محفوظين لحد ما الضابط يدوس «تمام».
enum PayStatusSeen {

    static func seenKey(_ officerID: String) -> String { "sufra.paystatus." + officerID }
    static func noticeKey(_ officerID: String) -> String { "sufra.paynotice." + officerID }

    struct Update: Equatable {
        /// الحالات اللي تتخزن كـ«شوفتها»
        let seen: [String: String]
        /// الإشعارات اللي لسه ما اتقفلتش، الأقدم الأول
        let notices: [String]
    }

    static func update(requests: [PaymentRequest], stored: [String: String], carried: [String]) -> Update {
        var seen: [String: String] = [:]
        var notices = carried
        for request in requests {
            let id = String(request.id)
            seen[id] = request.status
            guard request.status != "pending" else { continue }
            // first sighting counts as news: the officer never saw this request waiting
            if stored[id] == request.status { continue }
            let line = request.status == "confirmed"
                ? PaymentsEngine.confirmedLine(request)
                : PaymentsEngine.rejectedLine(request)
            if !notices.contains(line) { notices.append(line) }
        }
        return Update(seen: seen, notices: notices)
    }
}
