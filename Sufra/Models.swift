import Foundation

// MARK: - Auth / membership

struct Member: Decodable {
    let role: String?
    let displayName: String?
    let battalionID: String?
    let battalionName: String?

    private enum K: String, CodingKey {
        case role, display_name, battalion_id, battalions
    }
    private struct Battalion: Decodable { let name: String? }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        role = try? c.decodeIfPresent(String.self, forKey: .role)
        displayName = try? c.decodeIfPresent(String.self, forKey: .display_name)
        battalionID = try? c.decodeIfPresent(String.self, forKey: .battalion_id)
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

struct BattalionData: Decodable {
    var opening: [OpeningItem] = []
    var buys: [Buy] = []
    var used: [String: Double] = [:]
    var waste: [WasteItem] = []
    var adj: [String: Double] = [:]
    var meals: [Meal] = []

    private enum K: String, CodingKey { case ost, buys, used, waste, adj, meals }

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        opening = (try? c.decodeIfPresent([OpeningItem].self, forKey: .ost)) ?? []
        buys = (try? c.decodeIfPresent([Buy].self, forKey: .buys)) ?? []
        used = (try? c.decodeIfPresent([String: Double].self, forKey: .used)) ?? [:]
        waste = (try? c.decodeIfPresent([WasteItem].self, forKey: .waste)) ?? []
        adj = (try? c.decodeIfPresent([String: Double].self, forKey: .adj)) ?? [:]
        meals = (try? c.decodeIfPresent([Meal].self, forKey: .meals)) ?? []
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
    let item: String
    let unit: String
    let qty: Double
    let total: Double
    let cnt: Double?
    let d: String
    let k: String?

    private enum K: String, CodingKey { case item, unit, qty, total, cnt, d, k }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        item = (try? c.decodeIfPresent(String.self, forKey: .item)) ?? ""
        unit = (try? c.decodeIfPresent(String.self, forKey: .unit)) ?? ""
        qty = (try? c.decodeIfPresent(Double.self, forKey: .qty)) ?? 0
        total = (try? c.decodeIfPresent(Double.self, forKey: .total)) ?? 0
        cnt = try? c.decodeIfPresent(Double.self, forKey: .cnt)
        d = (try? c.decodeIfPresent(String.self, forKey: .d)) ?? ""
        k = try? c.decodeIfPresent(String.self, forKey: .k)
    }
}

struct WasteItem: Decodable {
    let item: String
    let qty: Double
    let src: String

    private enum K: String, CodingKey { case item, qty, src }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        item = (try? c.decodeIfPresent(String.self, forKey: .item)) ?? ""
        qty = (try? c.decodeIfPresent(Double.self, forKey: .qty)) ?? 0
        src = (try? c.decodeIfPresent(String.self, forKey: .src)) ?? ""
    }
}

struct Meal: Decodable {
    let ings: [Ingredient]

    private enum K: String, CodingKey { case ings }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        ings = (try? c.decodeIfPresent([Ingredient].self, forKey: .ings)) ?? []
    }
}

struct Ingredient: Decodable {
    let n: String
    let s: String
    let use: Double?
    let q: Double?

    private enum K: String, CodingKey { case n, s, use, q }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        n = (try? c.decodeIfPresent(String.self, forKey: .n)) ?? ""
        s = (try? c.decodeIfPresent(String.self, forKey: .s)) ?? ""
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
