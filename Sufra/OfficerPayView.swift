import SwiftUI
import PhotosUI

/// سداد الضابط بإيصال تحويل: he sends the amount and a photo of the transfer, and the manager
/// decides. Nothing here touches his account: the request only becomes a payment when the manager
/// confirms it, which is what the line under the form says.
struct OfficerPayView: View {
    let officerID: String
    let officerName: String

    @EnvironmentObject var model: AppModel

    @State private var amount = ""
    @State private var note = ""
    @State private var picked: PhotosPickerItem?
    @State private var proof = ""
    @State private var nonce = PaymentsEngine.nonce()
    @State private var requests: [PaymentRequest] = []
    @State private var sending = false
    @State private var notice: String = ""
    @State private var noteSent = ""

    private var mine: [PaymentRequest] {
        requests.filter { $0.officerRef == officerID || $0.userID == (model.session?.uid ?? "") }
    }
    private var pendingTotal: Double {
        mine.filter { $0.isPending }.reduce(0) { $0 + $1.amount }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // ١٧٤: رسالة الرفض فوق، عند عين اللي بيدوس
            // الشاشة: OfficerPayView
            if let err = model.error {
            Text(err).font(.system(size: 12)).foregroundColor(Theme.red)
            }
            Text("سداد بإيصال تحويل").font(.system(size: 14, weight: .semibold))
                .foregroundColor(Theme.label)

            if !notice.isEmpty {
                HStack {
                    Text(notice).font(.system(size: 12, weight: .semibold))
                        .foregroundColor(Theme.label)
                    Spacer()
                    Button("تمام") { notice = "" }
                        .font(.system(size: 12)).foregroundColor(Theme.terra)
                }
                .padding(8)
                .background(Theme.green.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }

            FieldRow(label: "المبلغ", text: $amount, keyboard: .decimalPad, latin: true)
            FieldRow(label: "ملاحظة (اختياري)", text: $note)
            PhotosPicker(selection: $picked, matching: .images) {
                Label(proof.isEmpty ? "ارفع صورة إثبات التحويل" : "الصورة مختارة ✓",
                      systemImage: "paperclip")
            }
            .onChange(of: picked) { item in
                Task { await loadProof(item) }
            }
            PrimaryButton(title: sending ? "بيتبعت..." : "ابعت طلب السداد",
                          enabled: !sending && parseNumber(amount) > 0 && !proof.isEmpty) {
                Task { await send() }
            }
            // a disabled button with no line beside it leaves him guessing which of the three things
            // it is waiting for (٢٠٣)
            if let reason = sendGate {
                Text(reason)
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .accessibilityIdentifier("pay.sendGate")
            }
            Text("الطلب مش بيتحسب في حسابك غير لما المسؤول يأكده. تقدر تلغيه طول ما هو مستني.")
                .font(.system(size: 11)).foregroundColor(Theme.muted)
            if pendingTotal > 0 {
                Text("مستني تأكيد المسؤول: \(Theme.number(pendingTotal)) جنيه — مش محسوب في المدفوع ولا متشال من اللي عليك لحد ما يتأكد.")
                    .font(.system(size: 11)).foregroundColor(Theme.terra)
            }

            ForEach(mine.prefix(8)) { request in
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(Theme.number(request.amount) + " جنيه، " + PaymentsEngine.label(request.status))
                            .font(.system(size: 12)).foregroundColor(Theme.label)
                            .environment(\.layoutDirection, .leftToRight)
                        if !request.decisionNote.isEmpty {
                            Text(request.decisionNote).font(.system(size: 10)).foregroundColor(Theme.muted)
                        }
                    }
                    Spacer()
                    if request.isPending {
                        Button("إلغاء") { Task { await cancel(request) } }
                            .font(.system(size: 12, weight: .semibold)).foregroundColor(Theme.red)
                    }
                }
                .padding(.vertical, 4)
            }
            if !noteSent.isEmpty {
                Text(noteSent).font(.system(size: 12)).foregroundColor(Theme.green)
            }
        }
        .padding(14)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .padding(.horizontal, 12)
        .accessibilityIdentifier("officer.payrequest")
        .task { await load() }
    }

    private func load() async {
        requests = await model.paymentRequests()
        trackChanges()
    }

    /// The server keeps the request; the app only tells him when its state changed since he last
    /// looked, the way the web app's notice does.
    private func trackChanges() {
        let key = "sufra.paystatus." + officerID
        let before = UserDefaults.standard.dictionary(forKey: key) as? [String: String] ?? [:]
        var now: [String: String] = [:]
        var found: String = ""
        for request in mine {
            now[String(request.id)] = request.status
            if let was = before[String(request.id)], was != request.status {
                if request.status == "confirmed" { found = PaymentsEngine.confirmedLine(request) }
                if request.status == "rejected" { found = PaymentsEngine.rejectedLine(request) }
            }
        }
        UserDefaults.standard.set(now, forKey: key)
        if !found.isEmpty { notice = found }
    }

    /// Why «ابعت طلب السداد» is disabled, in the order the form reads (٢٠٣).
    private var sendGate: String? {
        PaymentSendGate.blocked(sending: sending, amount: parseNumber(amount), hasProof: !proof.isEmpty)
    }

    private func loadProof(_ item: PhotosPickerItem?) async {
        guard let item, let data = try? await item.loadTransferable(type: Data.self),
              let image = UIImage(data: data),
              let url = PaymentProof.dataURL(image)
        else { return }
        proof = url
        nonce = PaymentsEngine.nonce()
    }

    private func send() async {
        sending = true
        defer { sending = false }
        let value = parseNumber(amount)
        let ok = await model.submitPayment(amount: value, note: note, proof: proof, nonce: nonce)
        if ok {
            amount = ""
            note = ""
            proof = ""
            picked = nil
            nonce = PaymentsEngine.nonce()
            noteSent = PaymentsEngine.sent
            await load()
        }
    }

    private func cancel(_ request: PaymentRequest) async {
        if await model.cancelPayment(request.id) { await load() }
    }
}
