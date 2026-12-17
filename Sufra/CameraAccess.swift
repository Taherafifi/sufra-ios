import Foundation

/// Whether the camera can be opened for a receipt photo, and what to say when it cannot. Kept
/// away from AVFoundation and UIKit so the decisions can be tested without a phone.
enum CameraAccess {

    /// What iOS says about this app's camera access.
    enum Permission: Equatable {
        case notDetermined
        case granted
        case denied
        case restricted
    }

    /// What the form should do.
    enum Status: Equatable {
        /// open the camera
        case ready
        /// ask for access first, then open it
        case askPermission
        /// he refused, or the phone will not allow it: the way out is the app's own settings
        case denied
        /// no camera on this device at all
        case unavailable
    }

    static func status(hasCamera: Bool, permission: Permission) -> Status {
        // no camera is the first answer: asking for permission to a camera that is not there
        // would only leave him staring at a prompt that leads nowhere
        if !hasCamera { return .unavailable }
        switch permission {
        case .granted: return .ready
        case .notDetermined: return .askPermission
        case .denied, .restricted: return .denied
        }
    }

    static let deniedNote = "مفيش إذن للكاميرا. افتح إعدادات الجهاز واسمح لسُفرة بالكاميرا، وبعدها صوّر الفاتورة."
    static let unavailableNote = "الجهاز ده مفيهوش كاميرا، فمش هقدر أصوّر الفاتورة. استخدم «اختار صور الفاتورة» بدالها."
    static let limitNote = "الحد ٣ صور للفاتورة. امسح صورة قبل ما تصوّر غيرها."
    static let failedNote = "الصورة ما اتصوّرت. جرّب تاني."

    /// The sentence to show, or nil when the camera can open.
    static func problem(for status: Status) -> String? {
        switch status {
        case .ready, .askPermission: return nil
        case .denied: return deniedNote
        case .unavailable: return unavailableNote
        }
    }
}
