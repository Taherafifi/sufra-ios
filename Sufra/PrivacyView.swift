import SwiftUI

/// الخصوصية: what is stored, where, who sees it, what the app does not do, and the way out.
/// Deleting the account is a store requirement, so it is here and it is not hidden — but a
/// battalion owner with members cannot walk away and leave them behind.
struct PrivacyView: View {
    @EnvironmentObject var model: AppModel

    @State private var confirming = false

    private var isOwnerWithMembers: Bool {
        (model.member?.role == "owner") && (model.doc.officers.count > 1)
    }

    var body: some View {
        ScreenList("privacy.root") {
            Section {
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

            Section {
                if isOwnerWithMembers {
                    Text("مش هينفع تحذف حسابك وانت مسؤول كتيبة فيها أعضاء. لازم تنقل المسؤولية أو تفصلهم الأول.")
                        .font(.system(size: 12)).foregroundColor(Theme.red)
                        .listRowBackground(Theme.card)
                } else {
                    Button(role: .destructive) {
                        confirming = true
                    } label: {
                        Text("حذف حسابي").font(.system(size: 14, weight: .semibold))
                    }
                    .listRowBackground(Theme.card)
                    .confirmationDialog("حذف الحساب نهائي ومفيش رجوع",
                                        isPresented: $confirming, titleVisibility: .visible) {
                        Button("احذف حسابي", role: .destructive) { Task { await model.deleteAccount() } }
                        Button("إلغاء", role: .cancel) { }
                    }
                }
            } header: {
                Text("الحساب")
            }

            if let err = model.error {
                Section {
                    Text(err).font(.system(size: 13)).foregroundColor(Theme.red)
                        .listRowBackground(Color.clear)
                }
            }
        }
        .navigationTitle("الخصوصية")
        .navigationBarTitleDisplayMode(.inline)
    }
}
