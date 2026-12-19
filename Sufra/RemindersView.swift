import SwiftUI
import UIKit
import UserNotifications

/// التنبيهات: the reminders this phone fires by itself: the month close, the stock review, and one
/// of his own. A reminder is written on the phone, so it rings with the app closed, and nothing from
/// the server reaches it: what he sets here is a note to himself at a time he picked.
struct RemindersView: View {
    @State private var list: [Reminder] = Reminders.defaults()
    @State private var loaded = false
    @State private var saving = false
    @State private var notice: String?
    /// حالة السطر اللي تحت الزرار: معلومة ولا خطأ. الخطأ ليه لونه.
    @State private var noteTone: NoteTone = .info
    @State private var status: UNAuthorizationStatus?

    var body: some View {
        ScreenList("reminders.root") {
            if let i = index(.monthClose) {
                KitSection("قفل الشهر") {
                    Toggle(isOn: binding(i, \.enabled)) {
                        Text("فكّرني بقفل الشهر").font(.system(size: 13))
                    }
                    .tint(Theme.terra)
                    .listRowBackground(Theme.card)
                    Picker("اليوم", selection: binding(i, \.day)) {
                        ForEach(1...28, id: \.self) { day in
                            Text("يوم \(day)").tag(day)
                        }
                    }
                    .listRowBackground(Theme.card)
                    DatePicker("الساعة", selection: timeBinding(i), displayedComponents: .hourAndMinute)
                        .environment(\.layoutDirection, .leftToRight)
                        .listRowBackground(Theme.card)
                    Text(Reminders.summary(list[i]))
                        .font(.system(size: 11)).foregroundColor(Theme.muted)
                        .listRowBackground(Theme.card)
                    Text("الشهر بيقفل بعد آخر يوم فيه، واليوم اللي بتختاره من 1 لـ 28 عشان موجود في كل الشهور.")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.muted)
                        .listRowBackground(Theme.card)
                }

            }

            if let i = index(.stockReview) {
                KitSection("جرد المخزن") {
                    Toggle(isOn: binding(i, \.enabled)) {
                        Text("فكّرني بجرد المخزن").font(.system(size: 13))
                    }
                    .tint(Theme.terra)
                    .listRowBackground(Theme.card)
                    Picker("اليوم", selection: binding(i, \.weekday)) {
                        ForEach(1...7, id: \.self) { weekday in
                            Text(Reminders.weekdayName(weekday)).tag(weekday)
                        }
                    }
                    .listRowBackground(Theme.card)
                    DatePicker("الساعة", selection: timeBinding(i), displayedComponents: .hourAndMinute)
                        .environment(\.layoutDirection, .leftToRight)
                        .listRowBackground(Theme.card)
                    Text(Reminders.summary(list[i]))
                        .font(.system(size: 11)).foregroundColor(Theme.muted)
                        .listRowBackground(Theme.card)
                }

            }

            if let i = index(.free) {
                KitSection("تنبيه خاص") {
                    Toggle(isOn: binding(i, \.enabled)) {
                        Text("تنبيه من عندي").font(.system(size: 13))
                    }
                    .tint(Theme.terra)
                    .listRowBackground(Theme.card)
                    TextField("نص التنبيه", text: binding(i, \.body), axis: .vertical)
                        .lineLimit(1...3)
                        .font(.system(size: 13))
                        .listRowBackground(Theme.card)
                    DatePicker("الساعة", selection: timeBinding(i), displayedComponents: .hourAndMinute)
                        .environment(\.layoutDirection, .leftToRight)
                        .listRowBackground(Theme.card)
                    Toggle(isOn: binding(i, \.once)) {
                        Text("مرة واحدة بس").font(.system(size: 13))
                    }
                    .tint(Theme.terra)
                    .listRowBackground(Theme.card)
                    Text(Reminders.summary(list[i]))
                        .font(.system(size: 11)).foregroundColor(Theme.muted)
                        .listRowBackground(Theme.card)
                    Text(list[i].once
                         ? "بيرن مرة واحدة في الوقت ده، وبعدها بيقف لوحده."
                         : "بيكرر كل يوم في الوقت ده.")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.muted)
                        .listRowBackground(Theme.card)
                }

            }

            KitSection {
                PrimaryButton(title: saving ? "بيسجّل..." : "حفظ", enabled: !saving) {
                    Task { await save() }
                }
                .listRowBackground(Theme.card)
                .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
            }


            if let notice {
                KitSection {
                    Text(notice)
                        .font(.system(size: 12))
                        .foregroundColor(noteTone.color(info: Theme.muted))
                        .listRowBackground(Theme.card)
                }

            }

            if status == .denied {
                KitSection {
                    Text("الإشعارات مقفولة للتطبيق من إعدادات الموبايل، فمفيش تنبيه هيرن.")
                        .font(.system(size: 12)).foregroundColor(Theme.red)
                        .listRowBackground(Theme.card)
                    Button {
                        openSettings()
                    } label: {
                        Text("افتح إعدادات الموبايل").font(.system(size: 14, weight: .semibold))
                            .foregroundColor(Theme.terra)
                    }
                    .listRowBackground(Theme.card)
                }

            }

            KitSection {
                Text("التنبيهات دي الموبايل بيطلعها بنفسه، فبترن حتى لو التطبيق مقفول. مفيش حاجة بتيجي من السيرفر: مفيش تنبيه بيوصلك عن حركة حد تاني، ومفيش تنبيه بيوصل لضابط تاني من اللي بتعمله هنا.")
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .listRowBackground(Color.clear)
                Text("التنبيهات متسجلة على الموبايل ده بس. لو غيّرت الموبايل، سجّلها تاني من هنا.")
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .listRowBackground(Color.clear)
            }

        }
        .navigationTitle("التنبيهات")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    // MARK: - bindings

    private func index(_ kind: Reminder.Kind) -> Int? {
        list.firstIndex { $0.kind == kind }
    }

    private func binding<T>(_ i: Int, _ path: WritableKeyPath<Reminder, T>) -> Binding<T> {
        Binding(get: { list[i][keyPath: path] },
                set: { newValue in list[i][keyPath: path] = newValue })
    }

    private func timeBinding(_ i: Int) -> Binding<Date> {
        Binding(get: { Reminders.date(hour: list[i].hour, minute: list[i].minute) },
                set: { newValue in
                    let time = Reminders.hourAndMinute(newValue)
                    list[i].hour = time.hour
                    list[i].minute = time.minute
                })
    }

    // MARK: - work

    private func load() async {
        if !loaded {
            loaded = true
            list = Reminders.load(UserDefaults.standard.data(forKey: Reminders.storeKey))
        }
        status = await NotificationScheduler.status()
        // a phone that already allows them gets what is on the list again, so a reminder he set
        // before reinstalling or changing phones does not sit there silently unscheduled
        if status == .authorized, list.contains(where: { $0.enabled }) {
            _ = await NotificationScheduler.sync(list)
        }
    }

    private func save() async {
        saving = true
        defer { saving = false }
        notice = nil
        noteTone = .info

        for reminder in list where reminder.enabled {
            if let problem = Reminders.problem(reminder) {
                notice = problem
                return
            }
        }

        // the phone is asked the first time a reminder is saved, not when the app opens
        var allowed = true
        var current = await NotificationScheduler.status()
        if list.contains(where: { $0.enabled }) {
            if current == .notDetermined {
                allowed = await NotificationScheduler.ask()
                current = await NotificationScheduler.status()
            } else if current == .denied {
                allowed = false
            }
        }
        status = current

        if let data = Reminders.data(list) {
            UserDefaults.standard.set(data, forKey: Reminders.storeKey)
        }

        if !allowed {
            noteTone = .error
            notice = "الحفظ تم، بس الموبايل رافض يطلع إشعارات للتطبيق، فمش هيرن أي تنبيه. من إعدادات الموبايل: الإشعارات ← سفرة ← اسمح بالإشعارات، وبعدين احفظ تاني."
            return
        }

        if let problem = await NotificationScheduler.sync(list) {
            // فشل المزامنة خطأ مش معلومة: كان بيتطبع رمادي زي «اتسجلت».
            noteTone = .error
            notice = problem
            return
        }
        // a «مرة واحدة» that was just handed to the phone is not handed over again on the next sync,
        // which is what made it ring a second time (٣٩ب)
        let marked = Reminders.markedHanded(list, at: Date().timeIntervalSince1970 * 1000)
        if let data = Reminders.data(marked) {
            UserDefaults.standard.set(data, forKey: Reminders.storeKey)
            list = marked
        }
        notice = list.contains(where: { $0.enabled })
            ? "التنبيهات اتسجلت على الموبايل."
            : "مفيش تنبيه شغال، وكل اللي كان متسجل اتشال من الموبايل."
    }

    private func openSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }
}
