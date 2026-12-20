import SwiftUI

/// صفحة الضابط: the officer's own page. He sees his balance, what it is made of,
/// the meals he ate and what he paid — his own account only.
struct OfficerView: View {
    @State private var showChat = false
    @State private var unread = 0

    @EnvironmentObject var model: AppModel

    @State private var tab = 0

    private var page: OfficerPage? {
        guard let id = OfficerEngine.officerID(model.doc, member: model.member) else { return nil }
        return OfficerEngine.page(model.doc, officerID: id)
    }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            if let page {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 14) {
                        hero(page)
                        picker
                        if tab == 0 { accountTab(page) }
                        if tab == 1 { statementTab(page) }
                        if tab == 2 { paymentsTab(page) }
                        if let err = model.error {
                            Text(err)
                                .font(.system(size: 13))
                                .foregroundColor(Theme.red)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 16)
                        }
                        DangerButton(title: "خروج") {
                            Task { model.signOut() }
                        }
                        .padding(.horizontal, 12)
                        .accessibilityIdentifier("officer.signout")
                    }
                    .padding(.bottom, 24)
                }
                .refreshable { await model.loadInventory() }
                .tabBarClearance()
            } else {
                VStack(spacing: 10) {
                    Text("حسابك مش مربوط بضابط في الكتيبة.")
                        .font(.system(size: 14))
                        .foregroundColor(Theme.muted)
                    Button("تحديث") { Task { await model.loadInventory() } }
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(Theme.terra)
                    Button {
                        Task { model.signOut() }
                    } label: {
                        Text("خروج").font(.system(size: 13)).foregroundColor(Theme.red)
                    }
                    // نفس المعرّف اللي في الفرع المربوط: الفرعين مش بيظهروا مع بعض، والخروج
                    // لازم يتداس في الحالتين — حساب مش مربوط هو أكتر حالة محتاجة يخرج منها
                    .accessibilityIdentifier("officer.signout")
                }
            }
        }
        .toolbar {
            // The chat is the battalion's room. An account that resolves to no live officer is in
            // no battalion, so the entry is not drawn at all: a screen that says «مش مربوط» and
            // still opens the room is the contradiction he found. Owners and deputies never come
            // through here — they get the manager tabs — and an officer with a live link keeps it.
            if page != nil {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showChat = true } label: {
                    ZStack(alignment: .topTrailing) {
                        Image(systemName: "bubble.left.and.bubble.right")
                            .font(.system(size: 16))
                            .foregroundColor(Theme.terra)
                        if unread > 0 {
                            Text("\(min(unread, 99))")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 4).padding(.vertical, 1)
                                .background(Theme.red)
                                .clipShape(Capsule())
                                .offset(x: 8, y: -8)
                        }
                    }
                }
                .accessibilityIdentifier("officer.chat")
            }
            }
        }
        .sheet(isPresented: $showChat) { ChatView() }
        .onChange(of: showChat) { open in
            if !open { Task { if page != nil { unread = await model.chatUnreadCount() } } }
        }
        .task { if page != nil { unread = await model.chatUnreadCount() } }
        .navigationTitle("حسابي")
        .navigationBarTitleDisplayMode(.inline)
        // الصفحة حاوية: من غير `contain` الشاشة بتظهر عنصر واحد ومحدش يقدر يوصل لجواها،
        // والتستات بتدور على `officer.root` كحاوية لجواها شغلها
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("officer.root")
    }

    private func hero(_ page: OfficerPage) -> some View {
        HeroCard {
            HStack(spacing: 8) {
                if let bat = model.member?.battalionName, !bat.isEmpty {
                    Chip(bat, tint: Theme.gold)
                }
                Text("أهلاً \(page.name)")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(Theme.onPanel)
                Spacer()
            }

            Text(OfficerEngine.balanceLabel(page.balance))
                .font(.system(size: 12.5))
                .foregroundColor(Theme.onPanel.opacity(0.85))
                .accessibilityIdentifier("officer.label")

            HStack(alignment: .firstTextBaseline, spacing: 7) {
                Text(Theme.number(abs(page.balance)))
                    .font(.system(size: 44, weight: .heavy))
                    .foregroundColor(Theme.onPanel)
                    .environment(\.layoutDirection, .leftToRight)
                    .accessibilityIdentifier("officer.balance")
                Text("جنيه").font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.gold)
            }

        }
        .padding(.horizontal, 12)
        .padding(.top, 8)
    }

    private var picker: some View {
        PillTabs(tabs: ["الحساب", "كشفي", "سداد"], selected: $tab)
            .padding(.horizontal, 12)
            .accessibilityIdentifier("officer.tabs")
    }

    private func accountTab(_ page: OfficerPage) -> some View {
        WhiteCard {
            // اللوحة: الكارت بعنوانه، وسطر «بنود عليك» قصاده «بالجنيه»، والبنود زي ما هي.
            Text("تفصيلة الحساب")
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(Theme.label)
                .frame(maxWidth: .infinity, alignment: .leading)
            HStack {
                Text("بنود عليك")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(Theme.label)
                Spacer()
                Text("بالجنيه")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(Theme.muted)
            }
            Rectangle().fill(Theme.hairline).frame(height: 1)
            line("أكلك", page.own)
            line("نثرياتك", page.indirect)
            if abs(page.gas) > 0.004 { line("غازك", page.gas) }
            if abs(page.subsidy) > 0.004 { line("نصيبك من المدعوم", page.subsidy) }
            if abs(page.opening) > 0.004 { line("مرحّل عليك", page.opening) }
            line("اللي دفعته", -page.paid)
            if abs(page.feePaid) > 0.004 { line("أساسي الميس اللي دفعته", -page.feePaid) }
            if abs(page.takenBack) > 0.004 { line("اللي أخدته وقت التصفية", page.takenBack) }
            line(OfficerEngine.balanceLabel(page.balance), page.balance, bold: true)
        }
        .padding(.horizontal, 12)
    }

    private func line(_ label: String, _ value: Double, bold: Bool = false) -> some View {
        AmountRow(label: label, figure: Theme.number(value), total: bold,
                  tint: value < 0 ? Theme.green : Theme.label)
    }

    private func statementTab(_ page: OfficerPage) -> some View {
        WhiteCard {
            if page.meals.isEmpty {
                EmptyState(line: "مفيش وجبات مسجلة عليك.")
            } else {
                ForEach(Array(page.meals.enumerated().reversed()), id: \.offset) { _, m in
                    KitRow(name: m.name,
                           note: "\(HomeEngine.dayLabel(m.d)) · \(m.typeLabel)",
                           figure: m.amount == 0 ? "مدعومة" : Theme.number(m.amount),
                           figureTint: m.amount == 0 ? Theme.gold : Theme.label,
                           divider: false)
                    Rectangle().fill(Theme.hairline).frame(height: 1)
                }
            }
            if !page.custodies.isEmpty {
                SectionHead(title: "عجز/زيادة عدّ الخزنة")
                    .padding(.top, 10)
                ForEach(Array(page.custodies.enumerated()), id: \.offset) { _, c in
                    KitRow(name: c.isShort ? "عجز عليك" : "زيادة ليك",
                           note: HomeEngine.dayLabel(c.d) + (c.note.isEmpty ? "" : " · \(c.note)"),
                           figure: Theme.number(c.amount),
                           figureTint: c.isShort ? Theme.red : Theme.green,
                           divider: false)
                }
            }
        }
        .padding(.horizontal, 12)
        .accessibilityIdentifier("officer.statement")
    }

    private func paymentsTab(_ page: OfficerPage) -> some View {
        VStack(spacing: 12) {
            if let id = OfficerEngine.officerID(model.doc, member: model.member) {
                OfficerPayView(officerID: id, officerName: page.name)
            }
            paymentsCard(page)
        }
    }

    /// Where the money went, and the day it went: the row carries both, because the card is what he
    /// checks a payment against and an amount with no day cannot be checked.
    private func receivedLabel(_ p: OfficerPaymentRow) -> String {
        let who = p.receivedBy.isEmpty || p.receivedBy == "الخزنة" ? "الخزنة" : "استلمها " + p.receivedBy
        guard !p.d.isEmpty else { return who }
        return who + " · " + HomeEngine.dayLabel(p.d)
    }

    private func paymentsCard(_ page: OfficerPage) -> some View {
        WhiteCard {
            if page.payments.isEmpty {
                EmptyState(line: "مفيش دفعات مسجلة.")
            } else {
                ForEach(Array(page.payments.enumerated().reversed()), id: \.offset) { _, p in
                    AmountRow(label: receivedLabel(p), figure: Theme.number(p.amount), tint: Theme.green)
                }
            }
            if let last = page.lastPayment {
                Text("آخر دفعة \(Theme.number(last.amount)) جنيه بتاريخ \(HomeEngine.dayLabel(last.d))")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.muted)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 8)
            }
            Text("الدفع بيتسجل من مسؤول الميس. لو في حاجة غلط في كشفك كلّمه.")
                .font(.system(size: 11))
                .foregroundColor(Theme.muted)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 10)
        }
        .padding(.horizontal, 12)
        .accessibilityIdentifier("officer.payments")
    }
}
