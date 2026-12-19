import Foundation

struct Session: Codable {
    var access: String
    var refresh: String
    var uid: String
    var email: String
    var exp: Date

    var needsRefresh: Bool { exp.timeIntervalSinceNow < 60 }
}
