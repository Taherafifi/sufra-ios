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
    @State private var confirming: PaymentRequest?
    @State private var rejecting: PaymentRequest?
    @State private var amountText = ""
    @State private var rejectNote = ""
    @State private var proof: String?
    @State private var proofMissing = false
    @State private var busy = false

    private var pending: [PaymentRequest] { requests.filter { $0.isPending } }
    private var decided: [PaymentRequest] { requests.filter { !$0.isPending }.prefix(8).map { $0 } }
    private var pendingTotal: Double { pending.reduce(0) { $0 + $1.amount } }

    var body: some View {
        ScreenList("payreq.root") {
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
                                    confirming = request
                                }
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(Theme.green)
                                Button("رفض") {
                                    rejectNote = ""
                                    rejecting = request
                                }
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(Theme.red)
                                Spacer()
                            }
                            .disabled(busy)
                        }
                        .listRowBackground(Theme.card)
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

            if let err = model.error {
                KitSection {
                    Text(err).font(.system(size: 13)).foregroundColor(Theme.red)
                        .listRowBackground(Color.clear)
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
        .alert("المبلغ المؤكد (جنيه)", isPresented: Binding(
            get: { confirming != nil },
            set: { if !$0 { confirming = nil } }
        )) {
            TextField("المبلغ", text: $amountText).keyboardType(.decimalPad)
            // the request is carried by the button: the alert clears `confirming` as it closes, and a
            // method that read it afterwards found nothing and the confirmation never ran
            if let row = confirming {
                Button("تأكيد") { Task { await confirm(row) } }
            }
            Button("إلغاء", role: .cancel) { confirming = nil }
        } message: {
            Text(confirmLine)
        }
        .alert("سبب الرفض (اختياري)", isPresented: Binding(
            get: { rejecting != nil },
            set: { if !$0 { rejecting = nil } }
        )) {
            TextField("السبب", text: $rejectNote)
            // taken before the alert dismisses: the dismissal nils `rejecting`, and a handler
            // that read it afterwards rejected nothing
            Button("رفض الطلب", role: .destructive) {
                let request = rejecting
                rejecting = nil
                if let request { Task { await reject(request) } }
            }
            Button("إلغاء", role: .cancel) { rejecting = nil }
        } message: {
            Text("الرفض مش بيسجّل أي مبلغ، وبيوصل للضابط على حالته.")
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
        guard let request = confirming else { return "" }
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
            confirming = nil
            return
        }
        busy = true
        defer { busy = false }
        let ok = await model.decidePayment(request, approving: true, amount: amount, note: "")
        confirming = nil
        if ok { await load() }
    }

    private func reject(_ request: PaymentRequest) async {
        busy = true
        defer { busy = false }
        let ok = await model.decidePayment(request, approving: false, amount: 0, note: rejectNote)
        rejecting = nil
        if ok { await load() }
    }
}
