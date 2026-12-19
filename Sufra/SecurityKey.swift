import Foundation
import CryptoKit
import CommonCrypto
import Security

/// مفتاح سؤال الأمان: الاشتقاق والتشفير كله على الجهاز.
///
/// اللي بيتخزن على السيرفر: السؤال، وطول الجواب، وملح عشوائي، وnonce، والنص المشفّر. مفيش جواب
/// ومفيش هاش للجواب: الـAES-GCM بيتحقق بنفسه، فالجواب الغلط بيفشل في الفتح ومش محتاجين نخزّن
/// أي حاجة تتقارن. والنص المشفّر جواه الإيميل وكلمة السر، مفصولين بسطر جديد، فالسيرفر ما بيعرفش
/// لا الإيميل ولا كلمة السر.
enum SecurityKeyCrypto {
    /// ٦٠٠ ألف لفّة: رقم OWASP الحالي لـPBKDF2-HMAC-SHA256. جزء من الثانية على موبايل، وغالي جداً
    /// على اللي بيحاول يخمّن.
    static let iterations: Int32 = 600_000
    static let minAnswerLength = 8

    /// الجواب بيتطبّع قبل الاشتقاق: تقليم، ومسافات داخلية مسافة واحدة، وحروف إنجليزي صغيرة.
    /// عربي مالوش حالة، فالتصغير مش بيأثر عليه.
    static func normalise(_ answer: String) -> String {
        answer.trimmingCharacters(in: .whitespacesAndNewlines)
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")
            .lowercased()
    }

    static func makeSalt() -> Data {
        var bytes = [UInt8](repeating: 0, count: 16)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        return Data(bytes)
    }

    static func deriveKey(answer: String, salt: Data, iterations: Int32 = iterations) -> SymmetricKey? {
        let pass = Array(normalise(answer).utf8).map { Int8(bitPattern: $0) }
        var derived = [UInt8](repeating: 0, count: 32)
        let status = pass.withUnsafeBufferPointer { pb in
            salt.withUnsafeBytes { sb -> Int32 in
                CCKeyDerivationPBKDF(CCPBKDFAlgorithm(kCCPBKDF2),
                                     pb.baseAddress, pb.count,
                                     sb.bindMemory(to: UInt8.self).baseAddress, salt.count,
                                     CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256),
                                     UInt32(iterations), &derived, derived.count)
            }
        }
        guard status == kCCSuccess else { return nil }
        return SymmetricKey(data: Data(derived))
    }

    /// بيرجّع (nonce, ciphertext+tag) كـbase64، أو nil لو حصلت مشكلة.
    static func seal(_ plain: String, key: SymmetricKey) -> (nonce: String, cipher: String)? {
        guard let data = plain.data(using: .utf8),
              let box = try? AES.GCM.seal(data, using: key) else { return nil }
        var combined = box.ciphertext
        combined.append(box.tag)
        return (Data(box.nonce).base64EncodedString(), combined.base64EncodedString())
    }

    /// بيرجّع النص، أو nil لو الجواب غلط (الـtag مش بيتحقق) أو البيانات مش مقروءة.
    static func open(nonce: String, cipher: String, key: SymmetricKey) -> String? {
        guard let nData = Data(base64Encoded: nonce),
              let cData = Data(base64Encoded: cipher), cData.count > 16 else { return nil }
        let body = cData.prefix(cData.count - 16)
        let tag = cData.suffix(16)
        guard let gcmNonce = try? AES.GCM.Nonce(data: nData),
              let box = try? AES.GCM.SealedBox(nonce: gcmNonce, ciphertext: body, tag: tag),
              let plain = try? AES.GCM.open(box, using: key),
              let text = String(data: plain, encoding: .utf8) else { return nil }
        return text
    }

    /// اللي يمنع الحفظ قبل ما نلمس السيرفر: جواب أقصر من الحد بيتخمّن. النص تحت الخانة بيوعد
    /// بالطول، والزرار لازم يقفل على نفس الوعد بدل ما يخليه يدوس وياخد الرفض بعدها.
    static func answerProblem(_ answer: String) -> String? {
        normalise(answer).count >= minAnswerLength
            ? nil
            : "الجواب لازم " + String(minAnswerLength) + " حروف على الأقل."
    }

    /// اللي بيتشفّر: الإيميل زي ما اتخزن بالحرف، وسطر جديد، وكلمة السر.
    static func payload(email: String, password: String) -> String {
        email + "\n" + password
    }

    /// بيفصل اللي اتفك: الإيميل وكلمة السر.
    static func split(_ plain: String) -> (email: String, password: String)? {
        guard let i = plain.firstIndex(of: "\n") else { return nil }
        let email = String(plain[plain.startIndex..<i])
        let password = String(plain[plain.index(after: i)...])
        guard !email.isEmpty, !password.isEmpty else { return nil }
        return (email, password)
    }
}
