import XCTest

/// باب ٥ — مسح شاشة «الخصوصية» (PrivacyView.swift).
/// كل بند بيطبع سطره هو: DOOR5-ITEM PrivacyView.swift:<سطر> PASS|FAIL.
final class Door5SweepPrivacyViewUITests: XCTestCase {

    func testThePrivacyViewScreenRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "الخصوصية", id: "more.privacy") else {
            return XCTFail("«الخصوصية» مش في المزيد")
        }
        _ = app.navigationBars["الخصوصية"].waitForExistence(timeout: 40)
        door5Record(app, .text, "اللي بيتخزن", file: "PrivacyView.swift", line: 33)
        door5Record(app, .text, "بيانات الكتيبة: الضباط، الوجبات، المشتريات، الصرف، النثريات، الخزنة، العهد، والتسليمات. كلها في حساب الكتيبة على السيرفر، ومحدش بيشوفها غير أعضائها.", file: "PrivacyView.swift", line: 35)
        door5Record(app, .text, "صور الفواتير", file: "PrivacyView.swift", line: 37)
        door5Record(app, .text, "بتتحفظ مضغوطة على مساحة الكتيبة، وبتتمسح بعد 30 يوم مع تنبيه قبلها بيوم.", file: "PrivacyView.swift", line: 39)
        door5Record(app, .text, "الشات والرسايل", file: "PrivacyView.swift", line: 41)
        door5Record(app, .text, "رسايل الشات بين أعضاء الكتيبة بتتخزن على السيرفر مع اسم اللي كتبها ووقتها، وأعضاء الكتيبة بس اللي بيشوفوها.", file: "PrivacyView.swift", line: 43)
        door5Record(app, .text, "سؤال الأمان", file: "PrivacyView.swift", line: 45)
        door5Record(app, .text, "لو ظبّطت سؤال أمان، بيتخزن السؤال، وطول الجواب، وملح عشوائي، وإيميلك وكلمة سرك مشفّرين بمفتاح بيتعمل من الجواب. الجواب نفسه مش بيتخزن، والسيرفر مش بيقدر يقرا الإيميل ولا كلمة السر. النص المشفّر ده بيتقرا من غير تسجيل دخول، واللي بيحميه إن الجواب مش مكتوب في أي مكان.", file: "PrivacyView.swift", line: 47)
        door5Record(app, .text, "الجلسة على الموبايل", file: "PrivacyView.swift", line: 49)
        door5Record(app, .text, "جلسة الدخول بتتحفظ في كيتشين الجهاز بس، مش في السيرفر. لو خرجت من الحساب بتتمسح، ولو مسحت التطبيق بتتمسح معاه.", file: "PrivacyView.swift", line: 51)
        door5Record(app, .text, "اللي مش بنعمله", file: "PrivacyView.swift", line: 53)
        door5Record(app, .text, "مفيش بيع بيانات، مفيش إعلانات، ومفيش مشاركة مع أي طرف تالت.", file: "PrivacyView.swift", line: 55)
        door5Record(app, .text, "الحساب", file: "PrivacyView.swift", line: 63)
        // زرار الحذف Button مش Text، والتأكيد في الصفحة بيظهر بعد دوسه (مفيش alert)
        door5Skip(file: "PrivacyView.swift", line: 73, "المالك اللي في الكتيبة أعضاء تانيين مابيشوفش زرار «حذف حسابي» — بيشوف رسالة الرفض (AccountDeletion.ownerBlocked)")
        door5TapID(app, "privacy.delete")
        door5Skip(file: "PrivacyView.swift", line: 88, "نص تأكيد الحذف جوه الحالة اللي بتفتح بعد دوس الزرار — والزرار نفسه مش ظاهر للمالك اللي معاه أعضاء")
        door5Skip(file: "PrivacyView.swift", line: 103, "زرار تأكيد الحذف جوه نفس الحالة — مش ظاهر للمالك اللي معاه أعضاء")
        door5Skip(file: "PrivacyView.swift", line: 111, "زرار «إلغاء» جوه نفس الحالة — مش ظاهر للمالك اللي معاه أعضاء")
        door5Record(app, .text, "الخروج", file: "PrivacyView.swift", line: 122)
        door5Record(app, .button, "تسجيل الخروج", file: "PrivacyView.swift", line: 126)
        door5Record(app, .text, "الخروج بيمسح الجلسة من الجهاز. بيانات الكتيبة على السيرفر مش بتتأثر.", file: "PrivacyView.swift", line: 130)
        door5Record(app, .text, "الخصوصية", file: "PrivacyView.swift", line: 135)
        door5Shot(app, "الخصوصية")
        door5Finish("الخصوصية")
    }
}
