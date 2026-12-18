import Foundation

// MARK: - Auth / membership

struct Member: Decodable {
    let role: String?
    let displayName: String?
    let battalionID: String?
    let battalionName: String?
    /// links an officer's account to his row in the battalion document
    let officerRef: String?

    private enum K: String, CodingKey {
        case role, display_name, battalion_id, battalions, officer_ref
    }
    private struct Battalion: Decodable { let name: String? }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        role = try? c.decodeIfPresent(String.self, forKey: .role)
        displayName = try? c.decodeIfPresent(String.self, forKey: .display_name)
        battalionID = try? c.decodeIfPresent(String.self, forKey: .battalion_id)
        officerRef = try? c.decodeIfPresent(String.self, forKey: .officer_ref)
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
        t = (try? c.decodeIfPresent(Double.self, forKey: .t)) ?? 0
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
        opening = (try? c.decodeIfPresent([OpeningItem].self, forKey: .ost)) ?? []
        allBuys = (try? c.decodeIfPresent([Buy].self, forKey: .buys)) ?? []
        used = (try? c.decodeIfPresent([String: Double].self, forKey: .used)) ?? [:]
        payOver = (try? c.decodeIfPresent([PaymentOver].self, forKey: .payOver)) ?? []
        usedI = (try? c.decodeIfPresent([String: Double].self, forKey: .usedI)) ?? [:]
        adjI = (try? c.decodeIfPresent([String: Double].self, forKey: .adjI)) ?? [:]
        waste = (try? c.decodeIfPresent([WasteItem].self, forKey: .waste)) ?? []
        adj = (try? c.decodeIfPresent([String: Double].self, forKey: .adj)) ?? [:]
        meals = (try? c.decodeIfPresent([Meal].self, forKey: .meals)) ?? []
        per = (try? c.decodeIfPresent(Double.self, forKey: .per)) ?? 0
        perStart = (try? c.decodeIfPresent(String.self, forKey: .perStart)) ?? ""
        cash0 = (try? c.decodeIfPresent(Double.self, forKey: .cash0)) ?? 0
        carried = (try? c.decodeIfPresent(Double.self, forKey: .ob)) ?? 0
        fee = (try? c.decodeIfPresent(Double.self, forKey: .fee)) ?? 0
        gas = (try? c.decodeIfPresent(Double.self, forKey: .gas)) ?? 0
        pays = (try? c.decodeIfPresent([Payment].self, forKey: .pays)) ?? []
        settles = (try? c.decodeIfPresent([SettleRecord].self, forKey: .settle)) ?? []
        spends = (try? c.decodeIfPresent([Spend].self, forKey: .sp)) ?? []
        custodies = (try? c.decodeIfPresent([Custody].self, forKey: .cl)) ?? []
        officers = (try? c.decodeIfPresent([Officer].self, forKey: .officers)) ?? []
        deposits = (try? c.decodeIfPresent([Deposit].self, forKey: .deps)) ?? []
        gone = (try? c.decodeIfPresent([GoneOfficer].self, forKey: .offGone)) ?? []
        shortages = (try? c.decodeIfPresent([Shortage].self, forKey: .short)) ?? []
        days = (try? c.decodeIfPresent([DayRecord].self, forKey: .days)) ?? []
        open = (try? c.decodeIfPresent([String: Double].self, forKey: .open)) ?? [:]
        supplierDebts = (try? c.decodeIfPresent([SupplierDebt].self, forKey: .odebt)) ?? []
        officerDues = (try? c.decodeIfPresent([OfficerDue].self, forKey: .odue)) ?? []
        oldGas = (try? c.decodeIfPresent([OldGas].self, forKey: .ogas)) ?? []
        gasCylinders = (try? c.decodeIfPresent([GasCylinder].self, forKey: .gasCylinders)) ?? []
        miscStock = (try? c.decodeIfPresent([String: MiscStock].self, forKey: .mst)) ?? [:]
        miscRemaining = (try? c.decodeIfPresent([String: Double].self, forKey: .mrem)) ?? [:]
        issues = (try? c.decodeIfPresent([Issue].self, forKey: .iss)) ?? []
        leaves = (try? c.decodeIfPresent([Leave].self, forKey: .leaves)) ?? []
        handovers = (try? c.decodeIfPresent([Handover].self, forKey: .hand)) ?? []
        log = (try? c.decodeIfPresent([LogItem].self, forKey: .log)) ?? []
        gasD = (try? c.decodeIfPresent(String.self, forKey: .gasD)) ?? ""
        attendance = (try? c.decodeIfPresent([String: Attendance].self, forKey: .att)) ?? [:]
        gasReminder = try? c.decodeIfPresent(GasReminder.self, forKey: .gasRem)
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
        at = (try? c.decodeIfPresent(Double.self, forKey: .at)) ?? 0
        life = (try? c.decodeIfPresent(Double.self, forKey: .life)) ?? 0
        snooze = (try? c.decodeIfPresent(Double.self, forKey: .snooze)) ?? 0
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
        eaters = (try? c.decodeIfPresent([String].self, forKey: .e)) ?? []
        guests = (try? c.decodeIfPresent(Double.self, forKey: .g)) ?? 0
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
        q = (try? c.decodeIfPresent(Double.self, forKey: .q)) ?? 0
        uv = (try? c.decodeIfPresent(Double.self, forKey: .uv)) ?? 0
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
        qty = (try? c.decodeIfPresent(Double.self, forKey: .qty)) ?? 0
        total = (try? c.decodeIfPresent(Double.self, forKey: .total)) ?? 0
        cnt = try? c.decodeIfPresent(Double.self, forKey: .cnt)
        d = (try? c.decodeIfPresent(String.self, forKey: .d)) ?? ""
        k = try? c.decodeIfPresent(String.self, forKey: .k)
        paid = (try? c.decodeIfPresent(Double.self, forKey: .paid)) ?? 0
        cu = (try? c.decodeIfPresent(String.self, forKey: .cu)) ?? ""
        per = (try? c.decodeIfPresent(Double.self, forKey: .p)) ?? 0
        at = try? c.decodeIfPresent(Double.self, forKey: .at)
        who = (try? c.decodeIfPresent(String.self, forKey: .who)) ?? ""
        by = (try? c.decodeIfPresent(String.self, forKey: .by)) ?? ""
        ph = (try? c.decodeIfPresent([String].self, forKey: .ph)) ?? []
        del = try? c.decodeIfPresent(Double.self, forKey: .del)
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
        qty = (try? c.decodeIfPresent(Double.self, forKey: .qty)) ?? 0
        src = (try? c.decodeIfPresent(String.self, forKey: .src)) ?? ""
        value = (try? c.decodeIfPresent(Double.self, forKey: .v)) ?? 0
        mode = (try? c.decodeIfPresent(String.self, forKey: .mode)) ?? ""
        per = (try? c.decodeIfPresent(Double.self, forKey: .p)) ?? 0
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
            n = (try? c.decodeIfPresent(Double.self, forKey: .n)) ?? 0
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
            cents = (try? c.decodeIfPresent(Double.self, forKey: .cents)) ?? 0
        }
    }

    private enum K: String, CodingKey {
        case id, ings, date, t, name, total, sub, eaters, g, at, gasShares, gasCents, gasCylinder, p
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        id = (try? c.decodeIfPresent(String.self, forKey: .id)) ?? ""
        t = (try? c.decodeIfPresent(String.self, forKey: .t)) ?? "l"
        gasCents = try? c.decodeIfPresent(Double.self, forKey: .gasCents)
        gasCylinder = (try? c.decodeIfPresent(String.self, forKey: .gasCylinder)) ?? ""
        ings = (try? c.decodeIfPresent([Ingredient].self, forKey: .ings)) ?? []
        date = (try? c.decodeIfPresent(String.self, forKey: .date)) ?? ""
        name = (try? c.decodeIfPresent(String.self, forKey: .name)) ?? ""
        total = (try? c.decodeIfPresent(Double.self, forKey: .total)) ?? 0
        sub = (try? c.decodeIfPresent(Bool.self, forKey: .sub)) ?? false
        eaters = (try? c.decodeIfPresent([String].self, forKey: .eaters)) ?? []
        guest = try? c.decodeIfPresent(Guest.self, forKey: .g)
        at = try? c.decodeIfPresent(Double.self, forKey: .at)
        gasShares = (try? c.decodeIfPresent([GasShare].self, forKey: .gasShares)) ?? []
        per = (try? c.decodeIfPresent(Double.self, forKey: .p)) ?? 0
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
        p = (try? c.decodeIfPresent(Double.self, forKey: .p)) ?? 0
        b = (try? c.decodeIfPresent(String.self, forKey: .b)) ?? ""
        use = try? c.decodeIfPresent(Double.self, forKey: .use)
        q = try? c.decodeIfPresent(Double.self, forKey: .q)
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
        amount = (try? c.decodeIfPresent(Double.self, forKey: .a)) ?? 0
        d = (try? c.decodeIfPresent(String.self, forKey: .d)) ?? ""
        receivedBy = (try? c.decodeIfPresent(String.self, forKey: .r)) ?? ""
        at = try? c.decodeIfPresent(Double.self, forKey: .at)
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
        amount = (try? c.decodeIfPresent(Double.self, forKey: .a)) ?? 0
        d = (try? c.decodeIfPresent(String.self, forKey: .d)) ?? ""
        per = (try? c.decodeIfPresent(Double.self, forKey: .p)) ?? 0
        at = try? c.decodeIfPresent(Double.self, forKey: .at)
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

    private enum K: String, CodingKey { case id, k, who, to, a, d, p, at, by, note, sg }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        id = (try? c.decodeIfPresent(String.self, forKey: .id)) ?? ""
        kind = (try? c.decodeIfPresent(String.self, forKey: .k)) ?? ""
        who = (try? c.decodeIfPresent(String.self, forKey: .who)) ?? ""
        to = (try? c.decodeIfPresent(String.self, forKey: .to)) ?? ""
        amount = (try? c.decodeIfPresent(Double.self, forKey: .a)) ?? 0
        d = (try? c.decodeIfPresent(String.self, forKey: .d)) ?? ""
        per = (try? c.decodeIfPresent(Double.self, forKey: .p)) ?? 0
        at = try? c.decodeIfPresent(Double.self, forKey: .at)
        by = (try? c.decodeIfPresent(String.self, forKey: .by)) ?? ""
        note = (try? c.decodeIfPresent(String.self, forKey: .note)) ?? ""
        sg = (try? c.decodeIfPresent(String.self, forKey: .sg)) ?? ""
    }

    init(id: String, kind: String, who: String, to: String, amount: Double,
         d: String, per: Double, at: Double?, by: String, note: String, sg: String) {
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
        dep = try? c.decodeIfPresent(Double.self, forKey: .dep)
        req = try? c.decodeIfPresent(Double.self, forKey: .req)
        ph = (try? c.decodeIfPresent(String.self, forKey: .ph)) ?? ""
        pat = (try? c.decodeIfPresent([String: Bool].self, forKey: .pat)) ?? [:]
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
        amount = (try? c.decodeIfPresent(Double.self, forKey: .a)) ?? 0
        cash = Deposit.flag(c, .cash)
        folded = Deposit.flag(c, .folded)
        d = (try? c.decodeIfPresent(String.self, forKey: .d)) ?? ""
        kind = (try? c.decodeIfPresent(String.self, forKey: .kind)) ?? ""
        at = try? c.decodeIfPresent(Double.self, forKey: .at)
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
        dep = (try? c.decodeIfPresent(Double.self, forKey: .dep)) ?? 0
        how = (try? c.decodeIfPresent(String.self, forKey: .how)) ?? ""
        amount = (try? c.decodeIfPresent(Double.self, forKey: .a)) ?? 0
        // the web app reads x.per, older rows carry p
        let direct = try? c.decodeIfPresent(Double.self, forKey: .per)
        per = (direct ?? (try? c.decodeIfPresent(Double.self, forKey: .p))) ?? 0
    }
}

struct Shortage: Decodable {
    let from: String
    let pays: [ShortPay]
    let total: Double
    let got: [ShortGot]

    struct ShortGot: Decodable {
        let v: Double
        private enum K: String, CodingKey { case v }
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: K.self)
            v = (try? c.decodeIfPresent(Double.self, forKey: .v)) ?? 0
        }
    }

    struct ShortPay: Decodable {
        let amount: Double
        let per: Double
        private enum K: String, CodingKey { case a, p }
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: K.self)
            amount = (try? c.decodeIfPresent(Double.self, forKey: .a)) ?? 0
            per = (try? c.decodeIfPresent(Double.self, forKey: .p)) ?? 0
        }
    }

    private enum K: String, CodingKey { case from, pays, total, got }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        from = (try? c.decodeIfPresent(String.self, forKey: .from)) ?? ""
        pays = (try? c.decodeIfPresent([ShortPay].self, forKey: .pays)) ?? []
        total = (try? c.decodeIfPresent(Double.self, forKey: .total)) ?? 0
        got = (try? c.decodeIfPresent([ShortGot].self, forKey: .got)) ?? []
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
        at = try? c.decodeIfPresent(Double.self, forKey: .at)
        inn = (try? c.decodeIfPresent(Double.self, forKey: .inn)) ?? 0
        out = (try? c.decodeIfPresent(Double.self, forKey: .out)) ?? 0
        net = (try? c.decodeIfPresent(Double.self, forKey: .net)) ?? 0
        cash = (try? c.decodeIfPresent(Double.self, forKey: .cash)) ?? 0
        gap = (try? c.decodeIfPresent(Double.self, forKey: .gap)) ?? 0
        n = (try? c.decodeIfPresent(Double.self, forKey: .n)) ?? 0
        cnt = try? c.decodeIfPresent(Double.self, forKey: .cnt)
        exp = try? c.decodeIfPresent(Double.self, forKey: .exp)
        dg = try? c.decodeIfPresent(Double.self, forKey: .dg)
        by = (try? c.decodeIfPresent(String.self, forKey: .by)) ?? ""
    }
}

// MARK: - Balance-sheet side of the document

struct SupplierDebt: Decodable {
    let who: String
    let amount: Double
    private enum K: String, CodingKey { case who, a }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        who = (try? c.decodeIfPresent(String.self, forKey: .who)) ?? ""
        amount = (try? c.decodeIfPresent(Double.self, forKey: .a)) ?? 0
    }
}

struct OfficerDue: Decodable {
    let officer: String
    let amount: Double
    private enum K: String, CodingKey { case o, a }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        officer = (try? c.decodeIfPresent(String.self, forKey: .o)) ?? ""
        amount = (try? c.decodeIfPresent(Double.self, forKey: .a)) ?? 0
    }
}

struct OldGas: Decodable {
    let qty: Double
    let unitValue: Double
    private enum K: String, CodingKey { case q, uv }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        qty = (try? c.decodeIfPresent(Double.self, forKey: .q)) ?? 0
        unitValue = (try? c.decodeIfPresent(Double.self, forKey: .uv)) ?? 0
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
            period = (try? c.decodeIfPresent(Double.self, forKey: .period)) ?? 0
            remainingCents = (try? c.decodeIfPresent(Double.self, forKey: .remainingCents)) ?? 0
            percent = (try? c.decodeIfPresent(Double.self, forKey: .percent)) ?? 0
            mealIds = (try? c.decodeIfPresent([String].self, forKey: .mealIds)) ?? []
        }
    }

    private enum K: String, CodingKey {
        case id, closed, waiting, remainingCents, costCents, source, settledPeriod, lastAllocation
    }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        id = (try? c.decodeIfPresent(String.self, forKey: .id)) ?? ""
        closed = (try? c.decodeIfPresent(Bool.self, forKey: .closed)) ?? false
        waiting = (try? c.decodeIfPresent(Bool.self, forKey: .waiting)) ?? false
        remainingCents = (try? c.decodeIfPresent(Double.self, forKey: .remainingCents)) ?? 0
        costCents = (try? c.decodeIfPresent(Double.self, forKey: .costCents)) ?? 0
        source = (try? c.decodeIfPresent(String.self, forKey: .source)) ?? ""
        settledPeriod = try? c.decodeIfPresent(Double.self, forKey: .settledPeriod)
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
        qty = (try? c.decodeIfPresent(Double.self, forKey: .q)) ?? 0
        value = (try? c.decodeIfPresent(Double.self, forKey: .v)) ?? 0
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
        qty = (try? c.decodeIfPresent(Double.self, forKey: .qty)) ?? 0
        cnt = try? c.decodeIfPresent(Double.self, forKey: .cnt)
        note = (try? c.decodeIfPresent(String.self, forKey: .note)) ?? ""
        d = (try? c.decodeIfPresent(String.self, forKey: .d)) ?? ""
        per = (try? c.decodeIfPresent(Double.self, forKey: .p)) ?? 0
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
        expected = (try? c.decodeIfPresent(Double.self, forKey: .expected)) ?? 0
        given = (try? c.decodeIfPresent(Double.self, forKey: .given)) ?? 0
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
