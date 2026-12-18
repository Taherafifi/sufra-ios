import SwiftUI

/// الخصوصية: what is stored, where, who sees it, what the app does not do, and the way out.
/// Deleting the account is a store requirement, so it is here and it is not hidden — but a
/// battalion owner with members cannot walk away and leave them behind.
struct PrivacyView: View {
    @EnvironmentObject var model: AppModel

    @State private var confirming = false
    @State private var typedWord = ""
    /// How many managers are in the battalion — the owner and any deputy. nil until it is read, and
    /// nil if the read failed: the button is then shown and the server has the last word.
    @State private var managerCount: Int?

    /// The refusal sentence when he is the last manager, or nil when he may delete.
    private var lastManagerProblem: String? {
        AccountDeletion.blocked(role: model.member?.role, managersInBattalion: managerCount)
    }

    var body: some View {
        ScreenList("privacy.root") {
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


            KitSection("الحساب") {
                if let problem = lastManagerProblem {
                    Text(problem)
                        .font(.system(size: 12)).foregroundColor(Theme.red)
                        .listRowBackground(Theme.card)
                } else {
                    Button(role: .destructive) {
                        typedWord = ""
                        confirming = true
                    } label: {
                        Text("حذف حسابي").font(.system(size: 14, weight: .semibold))
                    }
                    .listRowBackground(Theme.card)
                    .alert("حذف الحساب نهائي ومفيش رجوع", isPresented: $confirming) {
                        TextField(AccountDeletion.word, text: $typedWord)
                        Button("احذف حسابي", role: .destructive) { Task { await deleteNow() } }
                        Button("إلغاء", role: .cancel) { }
                    } message: {
                        Text(AccountDeletion.ask)
                    }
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

            if let err = model.error {
                KitSection {
                    Text(err).font(.system(size: 13)).foregroundColor(Theme.red)
                        .listRowBackground(Color.clear)
                }

            }
        }
        .navigationTitle("الخصوصية")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            // manager rows, not the whole roster: a battalion can hold one manager and seven
            // officers, and the owner walking away only matters when nobody else is a manager
            managerCount = await model.battalionMembers()?
                .filter { Authority.isManager($0.role) }.count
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
