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
    /// ١٦٤ — فشل الإرسال بيتقال عند الزرار، مش في آخر الكارت تحت قايمة الطلبات
    @State private var failure = ""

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
                    Button("تمام") { dismissNotice() }
                        .font(.system(size: 12)).foregroundColor(Theme.terra)
                }
                .padding(8)
                .background(Theme.green.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }

            FieldRow(label: "المبلغ", text: $amount, keyboard: .decimalPad, latin: true,
                     hint: NumberField.read(amount).typedRefusal("المبلغ"), digitsOnly: true)
            FieldRow(label: "ملاحظة (اختياري)", text: $note)
            PhotosPicker(selection: $picked, matching: .images) {
                Label(proof.isEmpty ? "ارفع صورة إثبات التحويل" : "الصورة مختارة ✓",
                      systemImage: "paperclip")
            }
            .onChange(of: picked) { item in
                Task { await loadProof(item) }
            }
            PrimaryButton(title: sending ? "بيتبعت..." : "ابعت طلب السداد",
                          enabled: !sending && amountTaken.figure != nil && !proof.isEmpty) {
                Task { await send() }
            }
            if !failure.isEmpty {
                Text(failure)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(Theme.red)
                    .accessibilityIdentifier("officer.payfailure")
                    .listRowBackground(Theme.card)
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

    /// ١٥٨ — الحالة اللي اتغيّرت بتتحفظ كإشعار لحد ما يتقفل بـ«تمام»، ولو أول مرة يشوف الطلب كانت
    /// بعد قرار المسؤول الإشعار بيطلع برضه (مفيش «قبل» يقارن بيه، والقرار نفسه هو الخبر).
    private func trackChanges() {
        let before = UserDefaults.standard.dictionary(forKey: PayStatusSeen.seenKey(officerID))
            as? [String: String] ?? [:]
        let carried = UserDefaults.standard.stringArray(forKey: PayStatusSeen.noticeKey(officerID)) ?? []
        let update = PayStatusSeen.update(requests: mine, stored: before, carried: carried)
        UserDefaults.standard.set(update.seen, forKey: PayStatusSeen.seenKey(officerID))
        UserDefaults.standard.set(update.notices, forKey: PayStatusSeen.noticeKey(officerID))
        notice = update.notices.first ?? ""
    }

    private func dismissNotice() {
        var rest = UserDefaults.standard.stringArray(forKey: PayStatusSeen.noticeKey(officerID)) ?? []
        if !rest.isEmpty { rest.removeFirst() }
        UserDefaults.standard.set(rest, forKey: PayStatusSeen.noticeKey(officerID))
        notice = rest.first ?? ""
    }

    /// Why «ابعت طلب السداد» is disabled, in the order the form reads (٢٠٣).
    private var sendGate: String? {
        // المبلغ بالقارئ الواحد: خانة مش رقم مفهوم ليها جملتها بدل ما تتحسب صفر.
        let figure = NumberField.read(amount)
        if let why = figure.refusal("المبلغ") { return why }
        return PaymentSendGate.blocked(sending: sending, amount: figure.value ?? 0, hasProof: !proof.isEmpty)
    }

    /// ١٥٩: الفشل هنا كان بيرجع ساكت، فالمستخدم بيفضل شايف «ارفع صورة إثبات التحويل» والزرار
    /// مقفول من غير سبب. كل خطوة ليها جملتها، والمسار نفسه ما اتغيرش.
    private func loadProof(_ item: PhotosPickerItem?) async {
        guard let item else { return }
        guard let data = try? await item.loadTransferable(type: Data.self) else {
            failure = "الصورة ما اتقريتش من المكتبة. جرّب تختارها تاني."
            return
        }
        guard let image = UIImage(data: data) else {
            failure = "الملف ده مش صورة مقروءة. اختار صورة تانية."
            return
        }
        guard let url = PaymentProof.dataURL(image) else {
            failure = "الصورة ما اتحوّلتش. جرّب صورة تانية."
            return
        }
        failure = ""
        proof = url
        nonce = PaymentsEngine.nonce()
    }

    /// What the amount box gives the request (item 44): a figure bigger than zero, or the sentence
    /// that stops it. The request is money, so it is never sent on a figure the app invented.
    private var amountTaken: NumberField.Taken { NumberField.read(amount).takePositive("المبلغ") }

    private func send() async {
        guard let value = amountTaken.figure else { model.error = amountTaken.sentence; return }
        sending = true
        defer { sending = false }
        let ok = await model.submitPayment(amount: value, note: note, proof: proof, nonce: nonce)
        failure = ok ? "" : (model.error ?? "الطلب ما اتبعتش. جرّب تاني.")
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
