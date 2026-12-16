import Foundation

/// The «مراجعة الأرقام» checks the web app runs (checks(), index.html:2742),
/// limited to the ones this app can compute from the document it already reads.
/// Each finding carries the same wording the web app shows.
enum AuditEngine {

    private static func rd(_ x: Double) -> Double { (x * 100).rounded() / 100 }

    static func findings(_ doc: BattalionData, today: String) -> [Finding] {
        var out: [Finding] = []
        let stock = StockEngine.compute(doc)
        let accounts = BalanceEngine.accounts(doc)
        let debts = BalanceEngine.debts(doc)

        // meals with nobody eating them
        for m in doc.meals where m.eaters.isEmpty && !m.sub {
            out.append(Finding(id: "audit:eaters:" + m.id,
                               severity: "bad",
                               title: "وجبة \(m.name) (\(m.date.isEmpty ? "بدون تاريخ" : m.date)) من غير آكلين",
                               why: "الوجبة مسجلة ومحدش محسوب عليها، فتكلفتها واقعة على الميس لوحده.",
                               fix: "افتح الوجبة وحدّد مين أكل.",
                               place: "الوجبات"))
        }

        // meals with no date
        for m in doc.meals where m.date.trimmingCharacters(in: .whitespaces).isEmpty {
            out.append(Finding(id: "audit:date:" + m.id,
                               severity: "bad",
                               title: "وجبة \(m.name) من غير تاريخ",
                               why: "من غير تاريخ مش بتدخل في يوم ولا في تقفيل الشهر.",
                               fix: "افتح الوجبة وحدّد تاريخها.",
                               place: "الوجبات"))
        }

        // the same meal written twice (day, type, name)
        var seen = Set<String>()
        for m in doc.meals {
            let key = m.date + "|" + m.t + "|" + m.name
            if seen.contains(key) {
                out.append(Finding(id: "audit:dup:" + m.id,
                                   severity: "warn",
                                   title: "وجبة مكررة: \(m.name) (\(m.date))",
                                   why: "نفس اليوم ونفس النوع ونفس الاسم — أغلب الظن اتسجلت مرتين.",
                                   fix: "راجع الوجبات.",
                                   place: "الوجبات"))
            }
            seen.insert(key)
        }

        // a stock item gone negative
        for line in stock.lines where line.qty < -1e-6 {
            out.append(Finding(id: "audit:neg:" + line.name,
                               severity: "bad",
                               title: "رصيد \(line.name) سالب (\(NumberText.plain(line.qty)) \(line.unit)): اتصرف أكتر من اللي اتسجل",
                               why: "اتصرف من الصنف أكتر من اللي اتسجل، فالرصيد بالسالب وقيمة المخزون غلط.",
                               fix: "راجع المشتريات والصرف للصنف.",
                               place: "المخزون"))
        }

        // the same item bought in units that cannot be converted
        var unitsByItem: [String: [String]] = [:]
        var itemOrder: [String] = []
        for b in doc.buys {
            if unitsByItem[b.item] == nil { itemOrder.append(b.item) }
            if !(unitsByItem[b.item] ?? []).contains(b.unit) {
                unitsByItem[b.item, default: []].append(b.unit)
            }
        }
        for item in itemOrder {
            let units = unitsByItem[item] ?? []
            guard let base = units.first else { continue }
            if units.contains(where: { !PurchasesEngine.canConvert($0, base) }) {
                out.append(Finding(id: "audit:units:" + item,
                                   severity: "warn",
                                   title: "الصنف \(item) اتسجل بوحدات مش قابلة للتحويل (\(units.joined(separator: "، "))): ده بيلخبط المخزون",
                                   why: "الوحدات مش قابلة للتحويل، فالمخزون بيتحسب غلط.",
                                   fix: "راجع وحدات المشتريات للصنف.",
                                   place: "المشتريات"))
            }
        }

        // a supplier paid more than he is owed
        for (who, amount) in debts where amount < -0.005 {
            out.append(Finding(id: "audit:over:" + who,
                               severity: "warn",
                               title: "سداد زيادة لـ \(who) بمقدار \(NumberText.plain(-amount))",
                               why: "دفعت أكتر من المستحق، والزيادة مش محسوبة في مكانها.",
                               fix: "راجع السداد.",
                               place: "الموردين"))
        }

        // custody: the mess owes the person
        // the same name set the card uses, so a man who paid for a purchase out of his own
        // pocket is named here too and the audit cannot disagree with the row it is auditing
        for who in BalanceEngine.custodyNames(doc).sorted() {
            let balance = BalanceEngine.custodyBalance(doc, who)
            if balance < -0.005 {
                out.append(Finding(id: "audit:custody:" + who,
                                   severity: "warn",
                                   title: "العهدة: الميس مديون لـ \(who) بمبلغ \(NumberText.plain(-balance))",
                                   why: "الميس مديون للمسؤول، والفرق ده لازم يتقفل.",
                                   fix: "راجع العهدة.",
                                   place: "الموردين"))
            }
        }

        // indirect costs with nothing to spread them over
        if accounts.indirectTotal > 0.005 && accounts.portions == 0 {
            out.append(Finding(id: "audit:indirect",
                               severity: "bad",
                               title: "فيه نثريات \(NumberText.plain(accounts.indirectTotal)) لسه ما اتوزعتش لأن مفيش وجبات مسجلة",
                               why: "فيه نثريات مش متوزعة لأن مفيش وجبات، فمش محسوبة على حد.",
                               fix: "سجّل وجبة عشان تتوزع.",
                               place: "الوجبات"))
        }

        // the counted drawer against what the books expect
        let recon = BalanceEngine.recon(doc, stockValue: stock.totalValue)
        if let counted = doc.days.first(where: { $0.d == today })?.cnt {
            let diff = rd(counted - recon.expectedCash)
            if abs(diff) >= 0.5 {
                out.append(Finding(id: "audit:count",
                                   severity: "bad",
                                   title: (diff < 0 ? "عجز " : "زيادة ") + NumberText.plain(abs(diff)) + " في تقفيل الميس",
                                   why: "العدّ الفعلي للخزنة مختلف عن المسجل.",
                                   fix: "راجع الجرد واكتب العدّ الصح.",
                                   place: "تقفيل اليوم"))
            }
        }

        return out
    }
}
