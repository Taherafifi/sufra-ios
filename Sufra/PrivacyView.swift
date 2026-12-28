import SwiftUI

/// الخصوصية: what is stored, where, who sees it, what the app does not do, and the way out.
/// Deleting the account is a store requirement, so it is here and it is not hidden — but a
/// battalion owner with members cannot walk away and leave them behind.
struct PrivacyView: View {
    @EnvironmentObject var model: AppModel

    @State private var confirming = false
    @State private var typedWord = ""
    /// How many accounts are in the battalion. nil until it is read, and nil if the read failed: the
    /// button is then shown and the server has the last word, which it already refuses with
    /// `owner_has_members`.
    @State private var memberCount: Int?

    private var isOwnerWithMembers: Bool {
        AccountDeletion.ownerBlocked(role: model.member?.role ?? "", memberCount: memberCount ?? 0)
    }

    var body: some View {
        ScreenList("privacy.root") {
            // ١٧٤: رسالة الرفض فوق، عند عين اللي بيدوس
            // الشاشة: PrivacyView
            if let err = model.error {
            KitSection {
            Text(err).font(.system(size: 13)).foregroundColor(Theme.red)
            .listRowBackground(Color.clear)
            }
            
            }
            KitSection {
                VStack(alignment: .leading, spacing: 8) {
                    Text("اللي بيتخزن")
                        .font(.system(size: 14, weight: .semibold)).foregroundColor(Theme.terra)
                    Text("بيانات الكتيبة: الضباط، الوجبات، المشتريات، الصرف، النثريات، الخزنة، العهد، والتسليمات. كلها في حساب الكتيبة على السيرفر، ومحدش بيشوفها غير أعضائها.")
                        .font(.system(size: 12)).foregroundColor(Theme.label)
                    Text("صور الفواتير")
                        .font(.system(size: 14, weight: .semibold)).foregroundColor(Theme.terra)
                    Text("بتتحفظ مضغوطة على مساحة الكتيبة، وبتتمسح بعد 30 يوم مع تنبيه قبلها بيوم.")
                        .font(.system(size: 12)).foregroundColor(Theme.label)
                    Text("الشات والرسايل")
                        .font(.system(size: 14, weight: .semibold)).foregroundColor(Theme.terra)
                    Text("رسايل الشات بين أعضاء الكتيبة بتتخزن على السيرفر مع اسم اللي كتبها ووقتها، وأعضاء الكتيبة بس اللي بيشوفوها.")
                        .font(.system(size: 12)).foregroundColor(Theme.label)
                    Text("سؤال الأمان")
                        .font(.system(size: 14, weight: .semibold)).foregroundColor(Theme.terra)
                    Text("لو ظبّطت سؤال أمان، بيتخزن السؤال، وطول الجواب، وملح عشوائي، وإيميلك وكلمة سرك مشفّرين بمفتاح بيتعمل من الجواب. الجواب نفسه مش بيتخزن، والسيرفر مش بيقدر يقرا الإيميل ولا كلمة السر. النص المشفّر ده بيتقرا من غير تسجيل دخول، واللي بيحميه إن الجواب مش مكتوب في أي مكان.")
                        .font(.system(size: 12)).foregroundColor(Theme.label)
                    Text("الجلسة على الموبايل")
                        .font(.system(size: 14, weight: .semibold)).foregroundColor(Theme.terra)
                    Text("جلسة الدخول بتتحفظ في كيتشين الجهاز بس، مش في السيرفر. لو خرجت من الحساب بتتمسح، ولو مسحت التطبيق بتتمسح معاه.")
                        .font(.system(size: 12)).foregroundColor(Theme.label)
                    Text("اللي مش بنعمله")
                        .font(.system(size: 14, weight: .semibold)).foregroundColor(Theme.terra)
                    Text("مفيش بيع بيانات، مفيش إعلانات، ومفيش مشاركة مع أي طرف تالت.")
                        .font(.system(size: 12)).foregroundColor(Theme.label)
                }
                .listRowBackground(Theme.card)
            }


            if let e=model.error { Section { Text(e).foregroundStyle(.red).accessibilityIdentifier("privacy.error") } }
            KitSection("الحساب") {
                if isOwnerWithMembers {
                    Text(AccountDeletion.ownerRefusal)
                        .font(.system(size: 12)).foregroundColor(Theme.red)
                        .listRowBackground(Theme.card)
                } else if !confirming {
                    Button(role: .destructive) {
                        typedWord = ""
                        confirming = true
                    } label: {
                        Text("حذف حسابي").font(.system(size: 14, weight: .semibold))
                    }
                    // زرار في صف List: borderless عشان اللمسة توصل له، والاسم عشان تست يدوسه
                    .buttonStyle(.borderless)
                    .accessibilityIdentifier("privacy.delete")
                    .listRowBackground(Theme.card)
                } else {
                    // **التأكيد في الصفحة، مش في `alert`.** كان `alert` بخانة كتابة وزرار حذف
                    // تحتها، والكيبورد بيقعد فوق زرار التنبيه: الدوسة بتتقفل على التنبيه من غير
                    // ما `deleteNow()` تشتغل أصلًا — ران #531 (وبعده #508) داس «احذف حسابي» تلات
                    // مرات، والتنبيه اتقفل في التلاتة، و**ولا رسالة من الاتنين ظهرت على الشاشة**
                    // (صفر «سدّدها» وصفر «ما اتحذفش» في اللوج كله) — يعني neither `problem()`
                    // ولا `deleteAccount()` اشتغلوا. الصفحة مالهاش المشكلة دي: الخانة والزرار
                    // صفوف عادية، والدوسة بتوصل.
                    VStack(alignment: .leading, spacing: 10) {
                        Text("حذف الحساب نهائي ومفيش رجوع")
                            .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.red)
                        Text(AccountDeletion.ask)
                            .font(.system(size: 12)).foregroundColor(Theme.label)
                        // **نص الخانة مش «حذف» نفسه.** لما كان الـplaceholder هو الكلمة المطلوبة،
                        // الخانة الفاضية كانت بترجّع «حذف» في `value`، والمقارنة كانت بتعدّي على
                        // فراغ — يعني التست ماكانش بيثبت إن حد كتب. النص بقى جملة طلب، والقيمة
                        // لوحدها بقت دليل.
                        TextField(AccountDeletion.fieldHint, text: $typedWord)
                            .textFieldStyle(.roundedBorder)
                            .accessibilityIdentifier("privacy.deleteWord")
                        HStack(spacing: 12) {
                            Button(role: .destructive) {
                                Task { await deleteNow() }
                            } label: {
                                Text("احذف حسابي").font(.system(size: 14, weight: .semibold))
                            }
                            .buttonStyle(.borderless)
                            .accessibilityIdentifier("privacy.deleteConfirm")
                            Button {
                                confirming = false
                                typedWord = ""
                            } label: {
                                Text("إلغاء").font(.system(size: 14))
                            }
                            .buttonStyle(.borderless)
                            .accessibilityIdentifier("privacy.deleteCancel")
                        }
                    }
                    .listRowBackground(Theme.card)
                }
            }


            KitSection("الخروج") {
                Button(role: .destructive) {
                    model.signOut()
                } label: {
                    Text("تسجيل الخروج").font(.system(size: 14, weight: .semibold))
                }
                .listRowBackground(Theme.card)
                .accessibilityIdentifier("privacy.signOut")
                Text("الخروج بيمسح الجلسة من الجهاز. بيانات الكتيبة على السيرفر مش بتتأثر.")
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .listRowBackground(Theme.card)
            }
        }
        .navigationTitle("الخصوصية")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            // the members table, not the officers on the roll: those are two different counts
            memberCount = await model.battalionMembers()?.count
        }
    }

    /// The word first, then the server. A refusal it sends back — the owner of a battalion with
    /// members — is shown in its own words and nothing is signed out.
    private func deleteNow() async {
        if let problem = AccountDeletion.problem(typed: typedWord) {
            model.error = problem
            return
        }
        _ = await model.deleteAccount()
    }
}
