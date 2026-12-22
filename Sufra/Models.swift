import Foundation

// MARK: - Auth / membership

struct Member: Decodable {
    let role: String?
    let displayName: String?
    let battalionID: String?
    let battalionName: String?
    /// links an officer's account to his row in the battalion document
    let officerRef: String?
    /// `active` or `discharged`. The server already refuses a discharged row everywhere it matters;
    /// this is here so the app stops offering screens the server will refuse.
    let status: String?

    private enum K: String, CodingKey {
        case role, display_name, battalion_id, battalions, officer_ref, status
    }
    private struct Battalion: Decodable { let name: String? }

    init(role: String?, displayName: String?, battalionID: String?, battalionName: String?,
         officerRef: String?, status: String?) {
        self.role = role
        self.displayName = displayName
        self.battalionID = battalionID
        self.battalionName = battalionName
        self.officerRef = officerRef
        self.status = status
    }

    /// The same row with a different role. The app only ever changes a role itself in one place — the
    /// demo handover, where there is no server to answer with the new row — and it changes it here so
    /// the row keeps every other field it came with.
    func withRole(_ role: String) -> Member {
        Member(role: role, displayName: displayName, battalionID: battalionID,
               battalionName: battalionName, officerRef: officerRef, status: status)
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        role = try? c.decodeIfPresent(String.self, forKey: .role)
        displayName = try? c.decodeIfPresent(String.self, forKey: .display_name)
        battalionID = try? c.decodeIfPresent(String.self, forKey: .battalion_id)
        officerRef = try? c.decodeIfPresent(String.self, forKey: .officer_ref)
        status = try? c.decodeIfPresent(String.self, forKey: .status)
        let b = try? c.decodeIfPresent(Battalion.self, forKey: .battalions)
        battalionName = b?.name
    }

    var roleArabic: String {
        switch role {
        case "owner": return "مالك"
        case "deputy": return "نائب"
        case "officer": return "ضابط"
        default: return role ?? ""
        }
    }
}

// MARK: - The battalion document (battalion_data.data)

/// One line in the change log: who did what, and when.
struct LogItem: Decodable {
    let t: Double
    let u: String
    let a: String

    private enum K: String, CodingKey { case t, u, a }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        t = Loose.double(c, .t)
        u = (try? c.decodeIfPresent(String.self, forKey: .u)) ?? ""
        a = (try? c.decodeIfPresent(String.self, forKey: .a)) ?? ""
    }
}

struct BattalionData: Decodable {
    var opening: [OpeningItem] = []
    /// كل المشتريات زي ما هي في المستند، والممسوح منها كمان. القارئ العادي بيستخدم `buys`.
    var allBuys: [Buy] = []
    /// المشتريات الحيّة بس. كل مجموع وكل شاشة بتقرأ من هنا، فالصف الممسوح ما بيدخلش في أي رقم،
    /// وبيعضل موجود في `allBuys` للتاريخ.
    var buys: [Buy] { allBuys.filter { $0.del == nil } }
    var used: [String: Double] = [:]
    /// The kitchen's own store: what was issued to it, less what it cooked and what spoiled.
    /// Those goods were paid for when they were bought, so they cost nothing to cook with —
    /// they are the free pool the chef plans from, and the second section of the stocktake.
    var payOver: [PaymentOver] = []
    var usedI: [String: Double] = [:]
    var adjI: [String: Double] = [:]
    var waste: [WasteItem] = []
    var adj: [String: Double] = [:]
    var meals: [Meal] = []

    // cash side of the same document
    var per: Double = 0
    var perStart: String = ""
    var cash0: Double = 0
    /// رصيد مرحّل من الشهر اللي فات: the drawer figure carried into this period by the last
    /// month close. It is a source in the balance, and it is part of the obligations equation.
    var carried: Double = 0
    var fee: Double = 0
    var gas: Double = 0
    var pays: [Payment] = []
    /// التصفيات: the settles recorded for the officers who are leaving, paid or still «لسه»
    var settles: [SettleRecord] = []
    var spends: [Spend] = []
    var custodies: [Custody] = []
    var officers: [Officer] = []
    var deposits: [Deposit] = []
    var gone: [GoneOfficer] = []
    var shortages: [Shortage] = []
    var days: [DayRecord] = []
    var open: [String: Double] = [:]
    var supplierDebts: [SupplierDebt] = []
    var officerDues: [OfficerDue] = []
    var oldGas: [OldGas] = []
    var gasCylinders: [GasCylinder] = []
    var miscStock: [String: MiscStock] = [:]
    var miscRemaining: [String: Double] = [:]
    var issues: [Issue] = []
    var leaves: [Leave] = []
    /// «الحضور المتوقع» records, keyed «date|meal»: written only when the list was changed
    var attendance: [String: Attendance] = [:]
    /// تذكير الأنبوبة: nil until the counter has been started
    var gasReminder: GasReminder?
    var handovers: [Handover] = []
    var log: [LogItem] = []
    /// where the manual gas and incidental lines sit in the drawer's book
    var gasD = ""
    /// The entries in the document that could not be read, named (items 77ج، 113). Nothing is
    /// dropped quietly: the screens warn with these instead of showing a zero it cannot explain,
    /// and the warning can say which list and where in it.
    var rejected: [RejectedEntry] = []
    var rejectedRows: Int { rejected.count }

    private enum K: String, CodingKey {
        case ost, buys, used, waste, adj, meals, usedI, adjI, payOver
        case per, perStart, cash0, ob, fee, gas
        case pays, sp, cl, officers, deps, offGone, short, days, settle
        case open, odebt, odue, ogas, gasCylinders, mst, mrem, iss, leaves, hand, log
        case gasD, att, gasRem
    }

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        var dropped: [RejectedEntry] = []
        // The rows of one key, and the entries in it that are not rows at all (item 77ج).
        func rows<T: Decodable>(_ type: T.Type, _ key: K) -> [T] {
            let read = LossyArray<T>.read(c, key)
            for index in read.rejectedAt {
                dropped.append(RejectedEntry(key: key.rawValue, position: "السطر \(index + 1)"))
            }
            return read.items
        }
        opening = rows(OpeningItem.self, .ost)
        allBuys = rows(Buy.self, .buys)
        used = Loose.map(c, .used)
        payOver = rows(PaymentOver.self, .payOver)
        usedI = Loose.map(c, .usedI)
        adjI = Loose.map(c, .adjI)
        waste = rows(WasteItem.self, .waste)
        adj = Loose.map(c, .adj)
        meals = rows(Meal.self, .meals)
        per = Loose.double(c, .per)
        perStart = (try? c.decodeIfPresent(String.self, forKey: .perStart)) ?? ""
        cash0 = Loose.double(c, .cash0)
        carried = Loose.double(c, .ob)
        fee = Loose.double(c, .fee)
        gas = Loose.double(c, .gas)
        pays = rows(Payment.self, .pays)
        settles = rows(SettleRecord.self, .settle)
        spends = rows(Spend.self, .sp)
        custodies = rows(Custody.self, .cl)
        officers = rows(Officer.self, .officers)
        deposits = rows(Deposit.self, .deps)
        gone = rows(GoneOfficer.self, .offGone)
        shortages = rows(Shortage.self, .short)
        days = rows(DayRecord.self, .days)
        open = Loose.map(c, .open)
        supplierDebts = rows(SupplierDebt.self, .odebt)
        officerDues = rows(OfficerDue.self, .odue)
        oldGas = rows(OldGas.self, .ogas)
        gasCylinders = rows(GasCylinder.self, .gasCylinders)
        let miscStockRead = LossyRecords<MiscStock>.read(c, .mst)
        miscStock = miscStockRead.items
        for key in miscStockRead.rejectedAt {
            dropped.append(RejectedEntry(key: K.mst.rawValue, position: "المفتاح «\(key)»"))
        }
        miscRemaining = Loose.map(c, .mrem)
        issues = rows(Issue.self, .iss)
        leaves = rows(Leave.self, .leaves)
        handovers = rows(Handover.self, .hand)
        log = rows(LogItem.self, .log)
        gasD = (try? c.decodeIfPresent(String.self, forKey: .gasD)) ?? ""
        let attendanceRead = LossyRecords<Attendance>.read(c, .att)
        attendance = attendanceRead.items
        for key in attendanceRead.rejectedAt {
            dropped.append(RejectedEntry(key: K.att.rawValue, position: "المفتاح «\(key)»"))
        }
        gasReminder = try? c.decodeIfPresent(GasReminder.self, forKey: .gasRem)
        rejected = dropped
    }
}

/// تذكير الأنبوبة: when the count started, how many meals a cylinder is learned to last, and how
/// far he has pushed the reminder away. The web app keeps the same three figures under `gasRem`.
struct GasReminder: Decodable {
    /// when the counter was last reset, in milliseconds; meals recorded after it are counted
    let at: Double
    /// the learned life of a cylinder, in meals: 0 until one has been changed three times or more
    let life: Double
    /// the count at which the reminder is quiet again
    let snooze: Double

    private enum K: String, CodingKey { case at, life, snooze }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        at = Loose.double(c, .at)
        life = Loose.double(c, .life)
        snooze = Loose.double(c, .snooze)
    }
}

/// «الحضور المتوقع» as the web keeps it: one record per date and meal, the men expected and
/// the guests. A record exists only when somebody changed the list by hand; otherwise the
/// expectation is worked out from the leave records and each officer's meal pattern.
struct Attendance: Decodable {
    let eaters: [String]
    let guests: Double

    private enum K: String, CodingKey { case e, g }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        eaters = LossyArray<String>.read(c, .e).items
        guests = Loose.double(c, .g)
    }
}

struct OpeningItem: Decodable {
    let n: String
    let u: String
    let q: Double
    let uv: Double
    let d: String

    private enum K: String, CodingKey { case n, u, q, uv, d }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        n = (try? c.decodeIfPresent(String.self, forKey: .n)) ?? ""
        u = (try? c.decodeIfPresent(String.self, forKey: .u)) ?? ""
        q = Loose.double(c, .q)
        uv = Loose.double(c, .uv)
        d = (try? c.decodeIfPresent(String.self, forKey: .d)) ?? ""
    }
}

struct Buy: Decodable {
    let id: String
    let item: String
    let unit: String
    let qty: Double
    let total: Double
    let cnt: Double?
    let d: String
    let k: String?
    let paid: Double
    let cu: String
    let per: Double
    let at: Double?
    let who: String
    let by: String
    /// ids of the receipt photos kept on this device
    let ph: [String]
    /// وقت المسح الناعم بالمللي ثانية. الصف بيفضل في المستند بتاريخه ومورده، وكل حساب بيتخطاه.
    let del: Double?

    private enum K: String, CodingKey {
        case id, item, unit, qty, total, cnt, d, k, paid, cu, p, at, who, by, ph, del
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        id = (try? c.decodeIfPresent(String.self, forKey: .id)) ?? ""
        item = (try? c.decodeIfPresent(String.self, forKey: .item)) ?? ""
        unit = (try? c.decodeIfPresent(String.self, forKey: .unit)) ?? ""
        qty = Loose.double(c, .qty)
        total = Loose.double(c, .total)
        cnt = Loose.optionalDouble(c, .cnt)
        d = (try? c.decodeIfPresent(String.self, forKey: .d)) ?? ""
        k = try? c.decodeIfPresent(String.self, forKey: .k)
        paid = Loose.double(c, .paid)
        cu = (try? c.decodeIfPresent(String.self, forKey: .cu)) ?? ""
        per = Loose.double(c, .p)
        at = Loose.optionalDouble(c, .at)
        who = (try? c.decodeIfPresent(String.self, forKey: .who)) ?? ""
        by = (try? c.decodeIfPresent(String.self, forKey: .by)) ?? ""
        ph = LossyArray<String>.read(c, .ph).items
        del = Loose.optionalDouble(c, .del)
    }

    init(id: String, item: String, unit: String, qty: Double, total: Double, cnt: Double?,
         d: String, k: String?, paid: Double, cu: String, per: Double, at: Double?,
         who: String, by: String, ph: [String], del: Double? = nil) {
        self.id = id
        self.item = item
        self.unit = unit
        self.qty = qty
        self.total = total
        self.cnt = cnt
        self.d = d
        self.k = k
        self.paid = paid
        self.cu = cu
        self.per = per
        self.at = at
        self.who = who
        self.by = by
        self.ph = ph
        self.del = del
    }
}

struct WasteItem: Decodable {
    let item: String
    let qty: Double
    let src: String
    let value: Double
    let mode: String
    let per: Double

    private enum K: String, CodingKey { case item, qty, src, v, mode, p }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        item = (try? c.decodeIfPresent(String.self, forKey: .item)) ?? ""
        qty = Loose.double(c, .qty)
        src = (try? c.decodeIfPresent(String.self, forKey: .src)) ?? ""
        value = Loose.double(c, .v)
        mode = (try? c.decodeIfPresent(String.self, forKey: .mode)) ?? ""
        per = Loose.double(c, .p)
    }
}

struct Meal: Decodable {
    let id: String
    let ings: [Ingredient]
    let date: String
    /// b = فطار, l = غداء, d = عشاء
    let t: String
    let name: String
    let total: Double
    let sub: Bool
    let eaters: [String]
    let guest: Guest?
    let at: Double?
    let gasShares: [GasShare]
    /// gas already taken off a cylinder for this meal, in piastres
    let gasCents: Double?
    let gasCylinder: String
    /// The period the meal was booked in, as `MealWriter` writes it under `p`. 0 means the row was
    /// written before the period was recorded, which is «unknown»: nothing to re-book, so the edit
    /// is not refused.
    let per: Double

    struct Guest: Decodable {
        let n: Double
        let mode: String
        let who: String
        let host: String

        private enum K: String, CodingKey { case n, mode, who, host }
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: K.self)
            n = Loose.double(c, .n)
            mode = (try? c.decodeIfPresent(String.self, forKey: .mode)) ?? ""
            who = (try? c.decodeIfPresent(String.self, forKey: .who)) ?? ""
            host = (try? c.decodeIfPresent(String.self, forKey: .host)) ?? ""
        }
    }

    struct GasShare: Decodable {
        let id: String
        let cents: Double
        private enum K: String, CodingKey { case id, cents }
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: K.self)
            id = (try? c.decodeIfPresent(String.self, forKey: .id)) ?? ""
            cents = Loose.double(c, .cents)
        }
    }

    private enum K: String, CodingKey {
        case id, ings, date, t, name, total, sub, eaters, g, at, gasShares, gasCents, gasCylinder, p
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        id = (try? c.decodeIfPresent(String.self, forKey: .id)) ?? ""
        t = (try? c.decodeIfPresent(String.self, forKey: .t)) ?? "l"
        gasCents = Loose.optionalDouble(c, .gasCents)
        gasCylinder = (try? c.decodeIfPresent(String.self, forKey: .gasCylinder)) ?? ""
        ings = LossyArray<Ingredient>.read(c, .ings).items
        date = (try? c.decodeIfPresent(String.self, forKey: .date)) ?? ""
        name = (try? c.decodeIfPresent(String.self, forKey: .name)) ?? ""
        total = Loose.double(c, .total)
        sub = Loose.flag(c, .sub)
        eaters = LossyArray<String>.read(c, .eaters).items
        guest = try? c.decodeIfPresent(Guest.self, forKey: .g)
        at = Loose.optionalDouble(c, .at)
        gasShares = LossyArray<GasShare>.read(c, .gasShares).items
        per = Loose.double(c, .p)
    }
}

struct Ingredient: Decodable {
    let n: String
    /// b = from stock, i = from issued goods
    let s: String
    let use: Double?
    let q: Double?
    /// price per unit written on the meal
    let p: Double
    /// b == "c" means counted in pieces
    let b: String

    private enum K: String, CodingKey { case n, s, use, q, p, b }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        n = (try? c.decodeIfPresent(String.self, forKey: .n)) ?? ""
        s = (try? c.decodeIfPresent(String.self, forKey: .s)) ?? ""
        p = Loose.double(c, .p)
        b = (try? c.decodeIfPresent(String.self, forKey: .b)) ?? ""
        use = Loose.optionalDouble(c, .use)
        q = Loose.optionalDouble(c, .q)
    }
}

struct BattalionPayload: Decodable {
    let data: BattalionData?
    let version: Int?

    private enum K: String, CodingKey { case data, version }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        data = try? c.decodeIfPresent(BattalionData.self, forKey: .data)
        version = try? c.decodeIfPresent(Int.self, forKey: .version)
    }
}

// MARK: - Cash side of the document

struct Payment: Decodable {
    /// The row's own id. A settle writes its movement under «settle:<settle id>», so this is what
    /// tells a settlement apart from a receipt a man handed over — one is the settle's own record and
    /// cannot be un-recorded from a list.
    let id: String
    let officer: String
    /// The officer's name as it was written on the payment. A payment outlives the officer's row:
    /// once he is taken off الضباط the id no longer finds a name, and the line in آخر الدفعات was
    /// left reading «، 1100 جنيه» with nothing in front of the figure.
    let officerName: String
    let amount: Double
    let d: String
    let receivedBy: String
    let at: Double?
    /// why the money moved, when the row carries a reason: a departure settlement says so
    let why: String

    private enum K: String, CodingKey { case id, o, n, a, d, r, at, why }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        id = (try? c.decodeIfPresent(String.self, forKey: .id)) ?? ""
        officer = (try? c.decodeIfPresent(String.self, forKey: .o)) ?? ""
        officerName = (try? c.decodeIfPresent(String.self, forKey: .n)) ?? ""
        amount = Loose.double(c, .a)
        d = (try? c.decodeIfPresent(String.self, forKey: .d)) ?? ""
        receivedBy = (try? c.decodeIfPresent(String.self, forKey: .r)) ?? ""
        at = Loose.optionalDouble(c, .at)
        why = (try? c.decodeIfPresent(String.self, forKey: .why)) ?? ""
    }
}

/// دفعة اترفضت لأنها أكبر من اللي عليه: kept so the refusal is named on a screen instead of the
/// money vanishing. Nothing is written to `pays` for one.
struct PaymentOver: Decodable {
    let id: String
    let requestID: Int
    let officer: String
    let amount: Double
    let owed: Double
    let why: String
    let at: Double

    private enum K: String, CodingKey { case id, req, o, a, owed, why, at }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        id = (try? c.decodeIfPresent(String.self, forKey: .id)) ?? ""
        requestID = (try? c.decodeIfPresent(Int.self, forKey: .req)) ?? 0
        officer = (try? c.decodeIfPresent(String.self, forKey: .o)) ?? ""
        amount = (try? c.decodeIfPresent(Double.self, forKey: .a)) ?? 0
        owed = (try? c.decodeIfPresent(Double.self, forKey: .owed)) ?? 0
        why = (try? c.decodeIfPresent(String.self, forKey: .why)) ?? ""
        at = (try? c.decodeIfPresent(Double.self, forKey: .at)) ?? 0
    }
}

struct Spend: Decodable {
    let id: String
    let who: String
    let amount: Double
    let d: String
    let per: Double
    let at: Double?
    /// settle marks a departure settlement: money out of the drawer for a man leaving, not a
    /// payment against a supplier's debt
    let k: String
    /// why the money moved, printed on the till's own line
    let why: String

    private enum K: String, CodingKey { case id, who, a, d, p, at, k, why }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        id = (try? c.decodeIfPresent(String.self, forKey: .id)) ?? ""
        who = (try? c.decodeIfPresent(String.self, forKey: .who)) ?? ""
        amount = Loose.double(c, .a)
        d = (try? c.decodeIfPresent(String.self, forKey: .d)) ?? ""
        per = Loose.double(c, .p)
        at = Loose.optionalDouble(c, .at)
        k = (try? c.decodeIfPresent(String.self, forKey: .k)) ?? ""
        why = (try? c.decodeIfPresent(String.self, forKey: .why)) ?? ""
    }
}

struct Custody: Decodable {
    let id: String
    let kind: String
    let who: String
    let to: String
    let amount: Double
    let d: String
    let per: Double
    let at: Double?
    let by: String
    let note: String
    /// set on the rows the app itself writes when a count does not match the ledger
    let sg: String
    /// the officer's id, when the row was written by a build that knows it. The name stays for the
    /// display and for the rows written before this field existed (item 13): a man who renames
    /// himself keeps the money that was handed to him.
    let officer: String

    private enum K: String, CodingKey { case id, k, who, to, a, d, p, at, by, note, sg, oid }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        id = (try? c.decodeIfPresent(String.self, forKey: .id)) ?? ""
        kind = (try? c.decodeIfPresent(String.self, forKey: .k)) ?? ""
        who = (try? c.decodeIfPresent(String.self, forKey: .who)) ?? ""
        to = (try? c.decodeIfPresent(String.self, forKey: .to)) ?? ""
        amount = Loose.double(c, .a)
        d = (try? c.decodeIfPresent(String.self, forKey: .d)) ?? ""
        per = Loose.double(c, .p)
        at = Loose.optionalDouble(c, .at)
        by = (try? c.decodeIfPresent(String.self, forKey: .by)) ?? ""
        note = (try? c.decodeIfPresent(String.self, forKey: .note)) ?? ""
        sg = (try? c.decodeIfPresent(String.self, forKey: .sg)) ?? ""
        officer = (try? c.decodeIfPresent(String.self, forKey: .oid)) ?? ""
    }

    init(id: String, kind: String, who: String, to: String, amount: Double,
         d: String, per: Double, at: Double?, by: String, note: String, sg: String,
         officer: String = "") {
        self.id = id
        self.kind = kind
        self.who = who
        self.to = to
        self.amount = amount
        self.d = d
        self.per = per
        self.at = at
        self.by = by
        self.note = note
        self.sg = sg
        self.officer = officer
    }
}

struct Officer: Decodable {
    let id: String
    let name: String
    let dep: Double?
    let req: Double?
    /// his phone number, used for his statement and complaints
    let ph: String
    /// which meals he eats by default: a meal set to false is one he does not sit for
    let pat: [String: Bool]
    /// «داخل الميس من يوم»: the day he joined, ISO `yyyy-MM-dd`. Empty means he was there from the
    /// start of the period, which is what every document written before this field means — so a
    /// missing value reads as a full month and no document has to be rewritten to gain one.
    let from: String

    private enum K: String, CodingKey { case id, name, dep, req, ph, pat, from }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        id = (try? c.decodeIfPresent(String.self, forKey: .id)) ?? ""
        name = (try? c.decodeIfPresent(String.self, forKey: .name)) ?? ""
        dep = Loose.optionalDouble(c, .dep)
        req = Loose.optionalDouble(c, .req)
        ph = (try? c.decodeIfPresent(String.self, forKey: .ph)) ?? ""
        pat = Loose.flags(c, .pat)
        from = (try? c.decodeIfPresent(String.self, forKey: .from)) ?? ""
    }
}

/// An officer is named by his own id everywhere he is listed, so a list of them can be
/// drawn without carrying a second identity.
extension Officer: Identifiable {}

struct Deposit: Decodable {
    let officer: String
    let amount: Double
    let cash: Bool
    let folded: Bool
    let d: String
    let kind: String
    let at: Double?

    private enum K: String, CodingKey { case o, a, cash, folded, d, kind, at }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        officer = (try? c.decodeIfPresent(String.self, forKey: .o)) ?? ""
        amount = Loose.double(c, .a)
        cash = Deposit.flag(c, .cash)
        folded = Deposit.flag(c, .folded)
        d = (try? c.decodeIfPresent(String.self, forKey: .d)) ?? ""
        kind = (try? c.decodeIfPresent(String.self, forKey: .kind)) ?? ""
        at = Loose.optionalDouble(c, .at)
    }

    /// A flag a document may hold as a real boolean, as 1/0, or as "1"/"true". A number is not
    /// a Bool to the decoder, so reading these with `Bool.self` alone silently turned a stored 1
    /// into false, and the fee money counted a second time after a close.
    private static func flag(_ c: KeyedDecodingContainer<K>, _ key: K) -> Bool {
        if let b = try? c.decode(Bool.self, forKey: key) { return b }
        if let n = try? c.decode(Double.self, forKey: key) { return n != 0 }
        if let t = try? c.decode(String.self, forKey: key) { return t == "1" || t.lowercased() == "true" }
        return false
    }
}

struct GoneOfficer: Decodable {
    let dep: Double
    let how: String
    let amount: Double
    let per: Double
    private enum K: String, CodingKey { case dep, how, a, per, p }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        dep = Loose.double(c, .dep)
        how = (try? c.decodeIfPresent(String.self, forKey: .how)) ?? ""
        amount = Loose.double(c, .a)
        // the web app reads x.per, older rows carry p
        let direct = Loose.optionalDouble(c, .per)
        per = (direct ?? (Loose.optionalDouble(c, .p))) ?? 0
    }
}

struct Shortage: Decodable {
    let from: String
    let pays: [ShortPay]
    let total: Double
    let got: [ShortGot]
    /// the officer's id when the row carries one; the name is kept for the display and for the rows
    /// written before this field existed (item 13)
    let officer: String

    private enum K: String, CodingKey { case from, pays, total, got, oid }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        from = (try? c.decodeIfPresent(String.self, forKey: .from)) ?? ""
        pays = LossyArray<ShortPay>.read(c, .pays).items
        total = Loose.double(c, .total)
        got = LossyArray<ShortGot>.read(c, .got).items
        officer = (try? c.decodeIfPresent(String.self, forKey: .oid)) ?? ""
    }

    struct ShortGot: Decodable {
        let v: Double
        private enum K: String, CodingKey { case v }
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: K.self)
            v = Loose.double(c, .v)
        }
    }

    struct ShortPay: Decodable {
        let amount: Double
        let per: Double
        private enum K: String, CodingKey { case a, p }
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: K.self)
            amount = Loose.double(c, .a)
            per = Loose.double(c, .p)
        }
    }

}

struct DayRecord: Decodable {
    let d: String
    let at: Double?
    let inn: Double
    let out: Double
    let net: Double
    let cash: Double
    let gap: Double
    let n: Double
    let cnt: Double?
    let exp: Double?
    let dg: Double?
    let by: String

    private enum K: String, CodingKey { case d, at, inn, out, net, cash, gap, n, cnt, exp, dg, by }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        d = (try? c.decodeIfPresent(String.self, forKey: .d)) ?? ""
        at = Loose.optionalDouble(c, .at)
        inn = Loose.double(c, .inn)
        out = Loose.double(c, .out)
        net = Loose.double(c, .net)
        cash = Loose.double(c, .cash)
        gap = Loose.double(c, .gap)
        n = Loose.double(c, .n)
        cnt = Loose.optionalDouble(c, .cnt)
        exp = Loose.optionalDouble(c, .exp)
        dg = Loose.optionalDouble(c, .dg)
        by = (try? c.decodeIfPresent(String.self, forKey: .by)) ?? ""
    }
}

// MARK: - Balance-sheet side of the document

struct SupplierDebt: Decodable {
    let who: String
    let amount: Double
    /// ١٥١ — تاريخ القيد. `OpeningBalanceView` بيكتبه من الأول (`"d"`) والموديل كان بيرميه،
    /// فالصف كان بيوري المبلغ بس. الصفوف القديمة اللي مالهاش تاريخ بتفضل فاضية، مش تاريخ مخترع.
    let d: String
    private enum K: String, CodingKey { case who, a, d }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        who = (try? c.decodeIfPresent(String.self, forKey: .who)) ?? ""
        amount = Loose.double(c, .a)
        d = (try? c.decodeIfPresent(String.self, forKey: .d)) ?? ""
    }
}

struct OfficerDue: Decodable {
    let officer: String
    let amount: Double
    /// سبب السطر لما يبقى «تصحيح شهر مقفول» — الصفوف القديمة مالها سبب، وبتتقرا زي ما هي.
    let why: String
    /// الشهر اللي بيتصحح. صفر على الصفوف القديمة: مفيش شهر مكتوب.
    let per: Double
    private enum K: String, CodingKey { case o, a, why, per }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        officer = (try? c.decodeIfPresent(String.self, forKey: .o)) ?? ""
        amount = Loose.double(c, .a)
        why = (try? c.decodeIfPresent(String.self, forKey: .why)) ?? ""
        per = Loose.double(c, .per)
    }
}

struct OldGas: Decodable {
    let qty: Double
    let unitValue: Double
    private enum K: String, CodingKey { case q, uv }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        qty = Loose.double(c, .q)
        unitValue = Loose.double(c, .uv)
    }
}

struct GasCylinder: Decodable {
    let id: String
    let closed: Bool
    /// a cylinder recorded while another one is still in use waits its turn
    let waiting: Bool
    let remainingCents: Double
    /// what the cylinder cost when it was recorded: 0 for «أنبوبة صرف»
    let costCents: Double
    /// "b" bought from المشتريات, "i" recorded from النثريات as a free cylinder
    let source: String
    /// the period the last distribution was made in, which is what makes it reversible
    let settledPeriod: Double?
    /// the state the last distribution found, so it can be put back
    let lastAllocation: Allocation?

    /// A cylinder that cost the mess nothing and holds nothing: «أنبوبة صرف». Its gas is free,
    /// so there is no money to spread over the meals — finishing it moves none.
    var isFree: Bool { costCents <= 0 && remainingCents <= 0 }

    /// What a distribution took: the period it happened in, what the cylinder held before it, and
    /// the meals it was spread over.
    struct Allocation: Decodable {
        let period: Double
        let remainingCents: Double
        let percent: Double
        let mealIds: [String]

        private enum K: String, CodingKey { case period, remainingCents, percent, mealIds }
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: K.self)
            period = Loose.double(c, .period)
            remainingCents = Loose.double(c, .remainingCents)
            percent = Loose.double(c, .percent)
            mealIds = LossyArray<String>.read(c, .mealIds).items
        }
    }

    private enum K: String, CodingKey {
        case id, closed, waiting, remainingCents, costCents, source, settledPeriod, lastAllocation
    }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        id = (try? c.decodeIfPresent(String.self, forKey: .id)) ?? ""
        closed = Loose.flag(c, .closed)
        waiting = Loose.flag(c, .waiting)
        remainingCents = Loose.double(c, .remainingCents)
        costCents = Loose.double(c, .costCents)
        source = (try? c.decodeIfPresent(String.self, forKey: .source)) ?? ""
        settledPeriod = Loose.optionalDouble(c, .settledPeriod)
        lastAllocation = try? c.decodeIfPresent(Allocation.self, forKey: .lastAllocation)
    }
}

struct MiscStock: Decodable {
    let src: String
    let item: String
    let unit: String
    let qty: Double
    let value: Double
    private enum K: String, CodingKey { case src, item, unit, q, v }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        src = (try? c.decodeIfPresent(String.self, forKey: .src)) ?? ""
        item = (try? c.decodeIfPresent(String.self, forKey: .item)) ?? ""
        unit = (try? c.decodeIfPresent(String.self, forKey: .unit)) ?? ""
        qty = Loose.double(c, .q)
        value = Loose.double(c, .v)
    }
}

struct Issue: Decodable {
    let id: String
    let kind: String
    let item: String
    let unit: String
    let qty: Double
    let cnt: Double?
    let note: String
    let d: String
    let per: Double
    private enum K: String, CodingKey { case id, k, item, unit, qty, cnt, note, d, p }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        id = (try? c.decodeIfPresent(String.self, forKey: .id)) ?? ""
        kind = (try? c.decodeIfPresent(String.self, forKey: .k)) ?? ""
        item = (try? c.decodeIfPresent(String.self, forKey: .item)) ?? ""
        unit = (try? c.decodeIfPresent(String.self, forKey: .unit)) ?? ""
        qty = Loose.double(c, .qty)
        cnt = Loose.optionalDouble(c, .cnt)
        note = (try? c.decodeIfPresent(String.self, forKey: .note)) ?? ""
        d = (try? c.decodeIfPresent(String.self, forKey: .d)) ?? ""
        per = Loose.double(c, .p)
    }
}

/// Handing the Mays, or what is in your hand, from one person to another.
struct Handover: Decodable {
    let id: String
    let from: String
    let to: String
    let d: String
    let note: String
    let reason: String
    let kind: String
    let expected: Double
    let given: Double

    private enum K: String, CodingKey { case id, from, to, d, note, reason, kind, expected, given }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        id = (try? c.decodeIfPresent(String.self, forKey: .id)) ?? ""
        from = (try? c.decodeIfPresent(String.self, forKey: .from)) ?? ""
        to = (try? c.decodeIfPresent(String.self, forKey: .to)) ?? ""
        d = (try? c.decodeIfPresent(String.self, forKey: .d)) ?? ""
        note = (try? c.decodeIfPresent(String.self, forKey: .note)) ?? ""
        reason = (try? c.decodeIfPresent(String.self, forKey: .reason)) ?? ""
        kind = (try? c.decodeIfPresent(String.self, forKey: .kind)) ?? "officer"
        expected = Loose.double(c, .expected)
        given = Loose.double(c, .given)
    }
}

/// A stretch an officer was away. He stays on the roster, marked, and is kept out of
/// "who ate" by default for those days.
struct Leave: Decodable {
    let officer: String
    let from: String
    let to: String
    let note: String

    private enum K: String, CodingKey { case o, from, to, note }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        officer = (try? c.decodeIfPresent(String.self, forKey: .o)) ?? ""
        from = (try? c.decodeIfPresent(String.self, forKey: .from)) ?? ""
        to = (try? c.decodeIfPresent(String.self, forKey: .to)) ?? ""
        note = (try? c.decodeIfPresent(String.self, forKey: .note)) ?? ""
    }
}
