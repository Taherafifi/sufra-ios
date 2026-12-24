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
    /// حالة القرار الواحدة (٢٦١). التنبيه واحد، ومحتواه وأزراره بيتغيّروا مع الحالة: سؤال
    /// التأكيد، سؤال الرفض، وبعدها النتيجة في نفس التنبيه. التنبيهات المتسلسلة — تأكيد، وبعده
    /// رفض، وبعده «الرفض اتحفظ» — كانت سبب العيب من الأصل: تنبيه بيتقفل والتاني بيتفتح،
    /// والقرار بيروح على حالة فاضية.
    private enum DecisionStep {
        case none
        case confirm(PaymentRequest)
        case reject(PaymentRequest)
    }
    @State private var step: DecisionStep = .none
    /// نتيجة القرار بتتعرض في سطر على الشاشة، مش في تنبيه تاني بعده. بتفضل لحد ما يبدأ قرار
    /// جديد أو يتقفل التنبيه — عشان مايبقاش فيه تنبيه ورا تنبيه ولا نتيجة تايهة.
    @State private var result: String?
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
            // ١٧٤: رسالة الرفض فوق، عند عين اللي بيدوس
            // الشاشة: PaymentRequestsView
            if let err = model.error {
            KitSection {
            Text(err).font(.system(size: 13)).foregroundColor(Theme.red)
            .listRowBackground(Color.clear)
            }
            
            }
            if let result {
                KitSection("آخر قرار") {
                    Text(result)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(Theme.green)
                        .listRowBackground(Theme.card)
                        .accessibilityIdentifier("payreq.result")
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
                                Button("الإيصال") {
                                    // تنبيه الإيصال ما يتفتحش والقرار مفتوح: تنبيه واحد في الوقت
                                    guard !isAsking else { return }
                                    Task { await showProof(request) }
                                }
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(Theme.terra)
                                    // borderless: جوّه صف ليستة الزرار الافتراضي بيخلي الصف كله
                                    // هو اللي بيتلمس، والدوسة على «رفض» كانت بتوصل كمان لـ«الإيصال»
                                    // فتنبيه «الإيصال مش موجود» يفتح بعد القرار (ران #241)
                                    .buttonStyle(.borderless)
                                Button("تأكيد") {
                                    amountText = Theme.number(request.amount)
                                    result = nil
                                    proofMissing = false
                                    step = .confirm(request)
                                }
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(Theme.green)
                                .buttonStyle(.borderless)
                                .accessibilityIdentifier("payreq.confirm")
                                Button("رفض") {
                                    rejectNote = ""
                                    result = nil
                                    proofMissing = false
                                    step = .reject(request)
                                }
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(Theme.red)
                                .buttonStyle(.borderless)
                                .accessibilityIdentifier("payreq.reject")
                                Spacer()
                            }
                            .disabled(busy)
                        }
                        .listRowBackground(Theme.card)
                        // `contain` بيخلي الصف يتعرّف بمعرّفه والأزرار التلاتة جوّاه يفضلوا
                        // معرّفين لوحدهم — من غيره الصف بيبقى عنصر وصول واحد وبيبلع «الإيصال»
                        // و«تأكيد» و«رفض». نفس اللي في `PurchasesView` (buy.row.<id>).
                        .accessibilityElement(children: .contain)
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
        // تنبيه واحد لكل قرار: الحالة اللي بيتفتح عليها هي اللي بتحدد العنوان والأزرار
        .alert(stepTitle, isPresented: Binding(
            get: { isAsking },
            set: { if !$0 { step = .none } }
        )) {
            switch step {
            case .confirm(let request):
                TextField("المبلغ", text: $amountText).keyboardType(.decimalPad)
                Button("تأكيد") {
                    step = .none
                    Task { await confirm(request) }
                }
                Button("إلغاء", role: .cancel) { step = .none }
            case .reject(let request):
                TextField("السبب", text: $rejectNote)
                Button("رفض الطلب", role: .destructive) {
                    step = .none
                    Task { await reject(request) }
                }
                Button("إلغاء", role: .cancel) { step = .none }
            case .none:
                EmptyView()
            }
        } message: {
            Text(stepMessage)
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
            Text("الصورة اتمسحت (بتتمسح بعد 30 يوم من رفعها)")
        }
    }

    /// The sheet needs something Identifiable; the data URL is the identity it already has.
    private struct ProofBox: Identifiable {
        let id: String
    }

    /// التنبيه مفتوح على حالة قرار، ولا حاجة. النتيجة بتتعرض في سطر على الشاشة (`result`)،
    /// مش في تنبيه تاني بعد القرار.
    private var isAsking: Bool {
        if case .none = step { return false }
        return true
    }

    private var stepTitle: String {
        switch step {
        case .confirm: return "المبلغ المؤكد (جنيه)"
        case .reject: return "رفض الطلب؟"
        case .none: return ""
        }
    }

    private var stepMessage: String {
        switch step {
        case .confirm(let request):
            return "الطلب من " + name(request) + " بـ " + Theme.number(request.amount)
                + " جنيه. اكتب المبلغ اللي اتأكد فعلًا."
        case .reject:
            return "الرفض مش بيسجّل أي مبلغ، وبيوصل للضابط على حالته."
        case .none:
            return ""
        }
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
            return
        }
        busy = true
        defer { busy = false }
        let outcome = await model.decidePayment(request, approving: true, amount: amount, note: "")
        switch outcome {
        case .recorded:
            await load()
            // النتيجة في نفس التنبيه، مش تنبيه تاني بعده
            result = "اتسجّل سداد " + Theme.number(amount) + " جنيه لـ " + name(request) + "."
        case let .confirmedOnly(why):
            // السيرفر قال آه والمستند لأ: نفس التنبيه بيقول الحقيقة بدل «اتسجّل»
            await load()
            result = why
        case .refused:
            break   // `model.error` بيحمل الجملة، والشاشة بتعرضها
        }
    }

    private func reject(_ request: PaymentRequest) async {
        busy = true
        defer { busy = false }
        let outcome = await model.decidePayment(request, approving: false, amount: 0, note: rejectNote)
        if outcome == .recorded {
            await load()
            // الإيصال اللي بيقول إن الرفض اتحفظ، بالاسم والمبلغ — في نفس التنبيه
            result = "الرفض اتحفظ: طلب " + name(request) + " بمبلغ "
                + Theme.number(request.amount) + " جنيه بقى مرفوض، والضابط هيشوفه على حالته."
        }
    }
}
