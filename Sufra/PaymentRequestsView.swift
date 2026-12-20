import SwiftUI
import PhotosUI

/// طلبات السداد: the manager's side of a payment with a transfer receipt. He sees who asked for
/// what, looks at the receipt, and either confirms an amount or refuses with a reason. A decision
/// can only be made once, and only by him — the server refuses a second one, and the document's
/// payment row is keyed by the request so it cannot be written twice.
struct PaymentRequestsView: View {
    @EnvironmentObject var model: AppModel

    @State private var requests: [PaymentRequest] = []
    @State private var loading = false
    /// the request a decision is about. Held across the moment the alert closes: it used to be a
    /// plain optional the alert cleared on dismissal, so «رفض الطلب» ran against nil and nothing
    /// happened at all (٢٦١)، و«تأكيد» كان بيقرا نفس الحالة الفاضية.
    @State private var confirming = PendingDecision<PaymentRequest>()
    @State private var rejecting = PendingDecision<PaymentRequest>()
    @State private var amountText = ""
    @State private var rejectNote = ""
    @State private var proof: String?
    @State private var proofMissing = false
    @State private var busy = false
    /// جملة الرفض اللي بتظهر مرة واحدة بعد ما القرار يتحفظ: اسم الضابط والمبلغ
    @State private var rejectionDone: String?

    private var pending: [PaymentRequest] { requests.filter { $0.isPending } }
    private var decided: [PaymentRequest] { requests.filter { !$0.isPending }.prefix(8).map { $0 } }
    private var pendingTotal: Double { pending.reduce(0) { $0 + $1.amount } }

    var body: some View {
        ScreenList("payreq.root") {
            // ١٧٤: رسالة الرفض فوق، عند عين اللي بيدوس
            // الشاشة: PaymentRequestsView
            if let err = model.error {
            KitSection {
            Text(err).font(.system(size: 13)).foregroundColor(Theme.red)
            .listRowBackground(Color.clear)
            }
            
            }
            if !pending.isEmpty {
                KitSection("مستني قرارك: \(pending.count) طلب بإجمالي \(Theme.number(pendingTotal)) جنيه") {
                    ForEach(pending) { request in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(name(request)).font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(Theme.label)
                                Spacer()
                                Text(Theme.number(request.amount) + " جنيه")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(Theme.terra)
                                    .environment(\.layoutDirection, .leftToRight)
                            }
                            Text(day(request.createdAt) + (request.note.isEmpty ? "" : "، " + request.note))
                                .font(.system(size: 11)).foregroundColor(Theme.muted)
                            HStack(spacing: 10) {
                                Button("الإيصال") { Task { await showProof(request) } }
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(Theme.terra)
                                Button("تأكيد") {
                                    amountText = Theme.number(request.amount)
                                    confirming.ask(request)
                                }
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(Theme.green)
                                .accessibilityIdentifier("payreq.confirm")
                                Button("رفض") {
                                    rejectNote = ""
                                    rejecting.ask(request)
                                }
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(Theme.red)
                                .accessibilityIdentifier("payreq.reject")
                                Spacer()
                            }
                            .disabled(busy)
                        }
                        .listRowBackground(Theme.card)
                        .accessibilityIdentifier("preq.row.\(request.id)")
                    }
                }

            }

            if pending.isEmpty && !loading {
                KitSection("طلبات السداد") {
                    Text("مفيش طلبات سداد مستنية قرارك.")
                        .font(.system(size: 13)).foregroundColor(Theme.muted)
                        .listRowBackground(Theme.card)
                }

            }

            if !decided.isEmpty {
                KitSection("آخر القرارات") {
                    ForEach(decided) { request in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(name(request) + "، " + Theme.number(request.accepted) + " جنيه")
                                    .font(.system(size: 13)).foregroundColor(Theme.label)
                                    .environment(\.layoutDirection, .leftToRight)
                                Text(PaymentsEngine.label(request.status)
                                     + (request.decisionNote.isEmpty ? "" : "، " + request.decisionNote))
                                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                            }
                            Spacer()
                        }
                        .listRowBackground(Theme.card)
                    }
                }

            }


            KitSection {
                Text("القرار هنا هو اللي بيسجّل السداد في حسابات الميس. الطلب لوحده مش بيحرّك أي رقم، والطلب اللي اتقرر ما بيتقررش تاني.")
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .listRowBackground(Color.clear)
            }

        }
        .refreshable { await load() }
        .task { await load() }
        .navigationTitle("طلبات السداد")
        .navigationBarTitleDisplayMode(.inline)
        // تنبيهين منفصلين، كل واحد على حالته هو: النسخة المدموجة كانت بتختار المحتوى من
        // `confirming` والتنبيه بيتفتح من `rejecting`، فقرار الرفض كان بيطلع بأزرار التأكيد
        // ومفيش «رفض الطلب» على الشاشة خالص (٢٦١ — ران #227، `P6TapsUITests.swift:109`)
        .alert("المبلغ المؤكد (جنيه)", isPresented: Binding(
            get: { confirming.isAsking },
            set: { if !$0 { confirming.cancel() } }
        )) {
            TextField("المبلغ", text: $amountText).keyboardType(.decimalPad)
            Button("تأكيد") {
                if let request = confirming.take() { Task { await confirm(request) } }
            }
            Button("إلغاء", role: .cancel) { confirming.cancel() }
        } message: {
            Text(confirmLine)
        }
        .alert("رفض الطلب؟", isPresented: Binding(
            get: { rejecting.isAsking },
            set: { if !$0 { rejecting.cancel() } }
        )) {
            TextField("السبب", text: $rejectNote)
            // the request is taken before the alert closes, otherwise the decision ran against
            // nil and «رفض الطلب» did nothing (٢٦١)
            Button("رفض الطلب", role: .destructive) {
                if let request = rejecting.take() { Task { await reject(request) } }
            }
            Button("إلغاء", role: .cancel) { rejecting.cancel() }
        } message: {
            Text("الرفض مش بيسجّل أي مبلغ، وبيوصل للضابط على حالته.")
        }
        // تنبيه واحد بعد الرفض: اسم الضابط والمبلغ وإن الرفض اتحفظ
        .alert("الرفض اتحفظ", isPresented: Binding(
            get: { rejectionDone != nil },
            set: { if !$0 { rejectionDone = nil } }
        )) {
            Button("تمام", role: .cancel) { rejectionDone = nil }
        } message: {
            Text(rejectionDone ?? "")
        }
        .sheet(item: Binding(
            get: { proof.map { ProofBox(id: $0) } },
            set: { if $0 == nil { proof = nil } }
        )) { box in
            VStack(spacing: 12) {
                if let image = PaymentProof.image(box.id) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                Button("إغلاق") { proof = nil }
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(Theme.terra)
            }
            .padding()
            .background(Theme.bg.ignoresSafeArea())
        }
        .alert("الإيصال مش موجود", isPresented: $proofMissing) {
            Button("تمام", role: .cancel) { }
        } message: {
            Text("الصورة اتمسحت (بتتمسح بعد ٧ أيام من رفعها)")
        }
    }

    /// The sheet needs something Identifiable; the data URL is the identity it already has.
    private struct ProofBox: Identifiable {
        let id: String
    }

    /// The confirmation alert's line, worked out before the body so the body carries no lookups.
    private var confirmLine: String {
        guard let request = confirming.row else { return "" }
        return "الطلب من " + name(request) + " بـ " + Theme.number(request.amount)
            + " جنيه. اكتب المبلغ اللي اتأكد فعلًا."
    }

    private func name(_ request: PaymentRequest) -> String {
        if !request.officerName.isEmpty { return request.officerName }
        return model.doc.officers.first { $0.id == request.officerRef }?.name ?? "ضابط"
    }

    private func day(_ iso: String) -> String {
        guard let ms = PaymentsEngine.millis(iso) else { return "" }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return HomeEngine.dayLabel(formatter.string(from: Date(timeIntervalSince1970: ms / 1000)))
    }

    private func load() async {
        loading = true
        requests = await model.paymentRequests()
        loading = false
        await model.reconcilePayments(requests)
    }

    private func showProof(_ request: PaymentRequest) async {
        busy = true
        defer { busy = false }
        if let url = await model.paymentProof(request.id) {
            proof = url
        } else {
            proofMissing = true
        }
    }

    private func confirm(_ request: PaymentRequest) async {
        // the confirmed amount is money that leaves the drawer: it is read, never guessed (item 44)
        let taken = NumberField.read(amountText).take("المبلغ المؤكد", .figure)
        guard let amount = taken.figure else {
            model.error = taken.sentence
            confirming.cancel()
            return
        }
        busy = true
        defer { busy = false }
        let ok = await model.decidePayment(request, approving: true, amount: amount, note: "")
        if ok { await load() }
    }

    private func reject(_ request: PaymentRequest) async {
        busy = true
        defer { busy = false }
        let ok = await model.decidePayment(request, approving: false, amount: 0, note: rejectNote)
        if ok {
            // الإيصال اللي بيقول إن الرفض اتحفظ، بالاسم والمبلغ — مرة واحدة
            rejectionDone = "الرفض اتحفظ: طلب " + name(request) + " بمبلغ "
                + Theme.number(request.amount) + " جنيه بقى مرفوض، والضابط هيشوفه على حالته."
            await load()
        }
    }
}
