import Foundation

/// Why «ابعت طلب السداد» is disabled, in the order the form reads.
///
/// The button was disabled on three conditions at once and said nothing, so an officer with a note
/// typed and no photo could not tell whether the amount, the photo, or the send was the problem
/// (٢٠٣). The rule lives here so it can be read and tested without a phone.
enum PaymentSendGate {

    static func blocked(sending: Bool, amount: Double, hasProof: Bool) -> String? {
        if sending { return "الطلب بيتبعت..." }
        if !(amount > 0) { return PaymentsEngine.needAmount }
        return hasProof ? nil : PaymentsEngine.needProof
    }
}
