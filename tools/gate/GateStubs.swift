import Foundation

enum Theme {
    static func number(_ value: Double) -> String { String(format: "%.2f", value) }
}


// DayText وPaymentsEngine بقوا ملفات Foundation حقيقية في القايمة، فمفيش نسخة منهم هنا:
// النسخة المنسوخة كانت بتقدم أول ما الأصل يتحرك، وده اللي وقّع البوابة في امتحان 201.
