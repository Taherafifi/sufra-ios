import Foundation
import UIKit

/// A receipt photo as the bucket reports it.
struct StoredReceipt {
    let id: String
    let createdAt: Date
    let bytes: Int64
}

extension AppModel {

    private func storageURL(_ suffix: String) -> URL? {
        URL(string: SupabaseTarget.current.url.absoluteString + "/storage/v1/" + suffix)
    }

    private func storageRequest(_ url: URL, method: String, token: String,
                                contentType: String? = nil) -> URLRequest {
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.setValue(SupabaseTarget.current.anonKey, forHTTPHeaderField: "apikey")
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        if let contentType { req.setValue(contentType, forHTTPHeaderField: "Content-Type") }
        req.timeoutInterval = 30
        return req
    }

    /// Compresses, uploads one photo into this battalion's folder and returns its id.
    /// The photo id is what the purchase record keeps, exactly as before.
    func uploadReceipt(_ imageData: Data) async -> String? {
        guard let s = session, !battalionID.isEmpty else { return nil }
        if s.access == "demo" { return nil }
        guard let jpeg = PhotoStore.compress(imageData) else {
            error = "الصورة مش مقروءة."
            return nil
        }
        let id = "ph" + String(UUID().uuidString.prefix(8))
        let path = ReceiptStorage.objectPath(battalionID: battalionID, photoID: id)
        guard let url = storageURL("object/\(ReceiptStorage.bucket)/\(path)") else { return nil }
        var req = storageRequest(url, method: "POST", token: s.access, contentType: "image/jpeg")
        req.setValue("false", forHTTPHeaderField: "x-upsert")
        req.httpBody = jpeg
        do {
            let (data, response) = try await URLSession.shared.data(for: req)
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            guard (200..<300).contains(code) else {
                // The same verdict every other request gets. When it ends the session, the sentence
                // on the sign-in screen is that one, not a failed upload.
                if applySessionVerdict(code, String(data: data, encoding: .utf8), path: path) {
                    return nil
                }
                error = "مقدرتش أرفع الصورة (\(code))."
                return nil
            }
            PhotoStore.cache(jpeg, id: id)
            return id
        } catch {
            self.error = "مفيش اتصال بالإنترنت. الصورة ما اترفعتش."
            return nil
        }
    }

    /// The photos in this battalion's folder, with the server's own upload time.
    func listReceipts() async -> (photos: [StoredReceipt], serverNow: Date?)? {
        if session?.access == "demo" { return ([], Date()) }
        guard let s = session, !battalionID.isEmpty,
              let url = storageURL("object/list/\(ReceiptStorage.bucket)") else { return nil }
        var req = storageRequest(url, method: "POST", token: s.access, contentType: "application/json")
        req.httpBody = try? JSONSerialization.data(withJSONObject: [
            "prefix": battalionID,
            "limit": 1000,
            "sortBy": ["column": "created_at", "order": "asc"]
        ])
        do {
            let (data, response) = try await URLSession.shared.data(for: req)
            let http = response as? HTTPURLResponse
            guard let http, (200..<300).contains(http.statusCode) else { return nil }
            let serverNow = ReceiptStorage.serverTime(fromDateHeader: http.value(forHTTPHeaderField: "Date"))
            let rows = (try? JSONSerialization.jsonObject(with: data)) as? [[String: Any]] ?? []
            let photos: [StoredReceipt] = rows.compactMap { row in
                guard let name = row["name"] as? String else { return nil }
                let meta = row["metadata"] as? [String: Any] ?? [:]
                let size = (meta["size"] as? NSNumber)?.int64Value ?? 0
                let created = (meta["lastModified"] as? String).flatMap(Self.parseServerStamp)
                    ?? (row["created_at"] as? String).flatMap(Self.parseServerStamp)
                    ?? (row["updated_at"] as? String).flatMap(Self.parseServerStamp)
                return StoredReceipt(id: ReceiptStorage.photoID(fromPath: name),
                                     createdAt: created ?? Date(timeIntervalSince1970: 0),
                                     bytes: size)
            }
            return (photos, serverNow)
        } catch {
            return nil
        }
    }

    static func parseServerStamp(_ text: String) -> Date? {
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = iso.date(from: text) { return d }
        iso.formatOptions = [.withInternetDateTime]
        return iso.date(from: text)
    }

    /// Deletes one photo from the bucket. True only when the server says it is gone: a 404 counts
    /// (nothing left to delete), anything else — a refusal, a dropped connection — does not, and
    /// the local copy stays.
    @discardableResult
    func deleteReceipt(_ id: String) async -> Bool {
        guard let s = session, !battalionID.isEmpty else { return false }
        let path = ReceiptStorage.objectPath(battalionID: battalionID, photoID: id)
        guard let url = storageURL("object/\(ReceiptStorage.bucket)/\(path)") else { return false }
        let req = storageRequest(url, method: "DELETE", token: s.access)
        guard let (_, response) = try? await URLSession.shared.data(for: req),
              let http = response as? HTTPURLResponse,
              (200..<300).contains(http.statusCode) || http.statusCode == 404
        else { return false }
        PhotoStore.delete(id)
        return true
    }

    /// Deletes only what the server's clock says is past its window, drops those
    /// ids from the purchases, and reports the bucket's usage.
    /// Returns the number of photos removed, or nil when it could not be checked.
    @discardableResult
    func pruneReceipts() async -> Int? {
        guard let listing = await listReceipts() else { return nil }
        // no server time: keep everything, the way the user asked
        guard let serverNow = listing.serverNow else { return nil }

        // الصورة بتتشال من المستند لما السيرفر يأكد مسحها. المسح كان بيبلع النتيجة ويشيل
        // المعرّف على أي حال، فصورة رفض السيرفر مسحها كانت تختفي من الحساب وتفضل في الباكت.
        // صورة مشتريات لسه في السلة مابتتمسحش: مسحها بيتأجل لما مهلة الـ٣٠ يوم تخلص (بند ٤).
        // الحجز بيتحسب بساعة السيرفر لما تكون معروفة، عشان ساعة الجهاز ما تقدّمش مسح صورة.
        let held = PurchaseTrash.heldPhotos(rawDoc, now: serverNow.timeIntervalSince1970 * 1000)
        let due = listing.photos
            .filter { ReceiptStorage.mustDelete(createdAt: $0.createdAt, serverNow: serverNow) }
            .map(\.id)
            .filter { !held.contains($0) }
        var results: [String: Bool] = [:]
        for id in due { results[id] = await deleteReceipt(id) }
        let removed = ReceiptStorage.confirmedDeleted(due, results: results)

        let total = listing.photos.reduce(Int64(0)) { $0 + $1.bytes }
        if ReceiptStorage.overCapacity(total) {
            error = "مساحة صور الفواتير وصلت \(total / (1024 * 1024)) ميجا من جيجا. لازم نمسح أو نظبط الحد."
        }

        guard !removed.isEmpty else { return 0 }

        var docJSON = rawDoc
        guard var buys = DocRows.writable(docJSON["buys"]) else { refuseRowsWrite(); return nil }
        for i in buys.indices {
            guard let ph = buys[i]["ph"] as? [String] else { continue }
            buys[i]["ph"] = ph.filter { !removed.contains($0) }
        }
        docJSON["buys"] = buys
        appendLog(&docJSON, "مسح \(removed.count) صورة فاتورة عدّت 30 يوم")
        await push(docJSON, expectedVersion: version)
        return removed.count
    }

    /// Downloads one photo's bytes (from the bucket, or the local copy when offline).
    func downloadReceipt(_ id: String) async -> Data? {
        if let cached = PhotoStore.image(id)?.jpegData(compressionQuality: 0.9) { return cached }
        if session?.access == "demo" { return nil }
        guard let s = session, !battalionID.isEmpty else { return nil }
        let path = ReceiptStorage.objectPath(battalionID: battalionID, photoID: id)
        guard let url = storageURL("object/authenticated/\(ReceiptStorage.bucket)/\(path)") else { return nil }
        let req = storageRequest(url, method: "GET", token: s.access)
        guard let (data, response) = try? await URLSession.shared.data(for: req),
              let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode)
        else { return nil }
        return data
    }

    func refreshExpiringReceipts() async {
        expiringReceipts = await receiptsExpiringSoon()
    }

    /// Photos about to be deleted in the next day, so the manager can download them.
    func receiptsExpiringSoon() async -> [StoredReceipt] {
        guard let listing = await listReceipts(), let serverNow = listing.serverNow else { return [] }
        return listing.photos.filter {
            ReceiptStorage.shouldWarn(createdAt: $0.createdAt, serverNow: serverNow)
        }
    }
}
