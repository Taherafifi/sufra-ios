import Foundation

/// Rules for receipt photos kept in Supabase Storage. All of this is pure logic
/// so it can be tested without a device: where a photo lives, when it may be
/// deleted, when to warn, and when the bucket is getting full.
enum ReceiptStorage {

    /// ٢٢٥ — سطر الصورة اللي مش موجودة على الجهاز. الصف مايختفيش، بيقول إن الصورة اتشالت.
    static var missingPhotoNote: String {
        "الصورة دي مش موجودة على الجهاز (صور الفواتير بتتمسح بعد \(retentionDays) يوم)"
    }

    static let bucket = "receipts"

    /// اللي بيتشال من المستند بعد التقليم: اللي السيرفر أكّد مسحه بس.
    static func confirmedDeleted(_ due: [String], results: [String: Bool]) -> [String] {
        due.filter { results[$0] == true }
    }
    /// The user set 30 days from upload.
    static let retentionDays = 30
    /// Warn one day before the photo goes.
    static let warnHours = 24
    /// If the phone's clock and the server's disagree by more than this, keep the
    /// photo: losing a receipt is worse than keeping one an extra day.
    static let clockSkewTolerance: TimeInterval = 5 * 60
    /// The bucket is 1 GB on the free plan; report well before that.
    static let capacityGuardBytes: Int64 = 700 * 1024 * 1024
    /// Compression target per photo. قرار طاهر: أصغر حاجة لسه مقروءة — الرقم اللي تحت هو
    /// السقف، والقايمة اللي جنبه هي الخطوات اللي بيفضل ينزل بيها لحد ما يوصل له.
    static let targetBytes = 90_000
    /// The long side the photo starts at, and the smallest it may shrink to and still be read.
    static let startMaxSide: Double = 1280
    static let floorMaxSide: Double = 1024
    /// The quality steps it tries in order. Below the last one the receipt stops being readable,
    /// and an unreadable receipt is worse than a heavy one.
    static let qualitySteps: [Double] = [0.65, 0.55, 0.45, 0.40]

    /// أقصى صورتين لكل أمر شراء (قرار طاهر).
    static let maxPhotos = 2

    /// كم صورة كمان تاخدها المشتريات دي، أو ليه مفيش مكان.
    static func photoProblem(existing: [String], adding: Int) -> String? {
        guard adding > 0 else { return nil }
        let count = existing.count
        guard count + adding > maxPhotos else { return nil }
        if count >= maxPhotos {
            return "المشتريات دي عليها " + String(count) + " صور — الأقصى " + String(maxPhotos)
                + ". امسح صورة قبل ما تضيف غيرها."
        }
        return "مفيش مكان غير لـ" + String(max(0, maxPhotos - count))
            + " صورة — الأقصى " + String(maxPhotos) + " لكل أمر شراء."
    }

    /// كم صورة تتحفظ من اللي اختارها: المكان الفاضي، ولو مفيش، صفر.
    static func photoRoom(existing: [String]) -> Int {
        max(0, maxPhotos - existing.count)
    }

    /// One folder per battalion, one file per photo id.
    static func objectPath(battalionID: String, photoID: String) -> String {
        let folder = battalionID.trimmingCharacters(in: .whitespaces)
        return folder + "/" + photoID + ".jpg"
    }

    static func photoID(fromPath path: String) -> String {
        let last = path.split(separator: "/").last.map(String.init) ?? path
        return last.hasSuffix(".jpg") ? String(last.dropLast(4)) : last
    }

    static func expiry(createdAt: Date) -> Date {
        createdAt.addingTimeInterval(Double(retentionDays) * 86_400)
    }

    /// Only a photo past its window by more than the skew tolerance may be deleted,
    /// and only when the comparison uses the server's own clock.
    static func mustDelete(createdAt: Date, serverNow: Date) -> Bool {
        serverNow.timeIntervalSince(expiry(createdAt: createdAt)) > clockSkewTolerance
    }

    /// Inside the last day of its life, but not deletable yet.
    static func shouldWarn(createdAt: Date, serverNow: Date) -> Bool {
        guard !mustDelete(createdAt: createdAt, serverNow: serverNow) else { return false }
        let left = expiry(createdAt: createdAt).timeIntervalSince(serverNow)
        return left <= Double(warnHours) * 3600 && left > 0
    }

    static func daysLeft(createdAt: Date, serverNow: Date) -> Int {
        let left = expiry(createdAt: createdAt).timeIntervalSince(serverNow)
        return max(0, Int(ceil(left / 86_400)))
    }

    static func overCapacity(_ totalBytes: Int64) -> Bool {
        totalBytes >= capacityGuardBytes
    }

    /// The server's clock, read from the Date header of any response. When it is
    /// missing or unreadable the caller keeps the photos rather than guessing.
    static func serverTime(fromDateHeader header: String?) -> Date? {
        guard let header, !header.isEmpty else { return nil }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "GMT")
        f.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
        return f.date(from: header)
    }
}
