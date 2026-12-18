import SwiftUI

/// الخصوصية: what is stored, where, who sees it, what the app does not do, and the way out.
/// Deleting the account is a store requirement, so it is here and it is not hidden — but a
/// battalion owner with members cannot walk away and leave them behind.
struct PrivacyView: View {
    @EnvironmentObject var model: AppModel

    @State private var confirming = false
    @State private var typedWord = ""

    private var isOwnerWithMembers: Bool {
        (model.member?.role == "owner") && (model.doc.officers.count > 1)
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
                    Text("اللي مش بنعمله")
                        .font(.system(size: 14, weight: .semibold)).foregroundColor(Theme.terra)
                    Text("مفيش بيع بيانات، مفيش إعلانات، ومفيش مشاركة مع أي طرف تالت.")
                        .font(.system(size: 12)).foregroundColor(Theme.label)
                }
                .listRowBackground(Theme.card)
            }


            KitSection("الحساب") {
                if isOwnerWithMembers {
                    Text(AccountDeletion.ownerRefusal)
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


        }
        .navigationTitle("الخصوصية")
        .navigationBarTitleDisplayMode(.inline)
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
