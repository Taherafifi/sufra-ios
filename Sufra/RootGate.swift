import Foundation

/// Where the member row stands for the session the app holds. The gate reads this, not `member`
/// alone: a session that has not been told who it belongs to is not a manager, and a question that
/// could not be answered is not an answer.
enum MemberState: Equatable {
    /// nothing asked yet, or the answer is on its way
    case loading
    /// the server named this account's member row
    case loaded
    /// the server answered, and the answer is that this account is in no battalion
    case absent
    /// the question could not be answered
    case failed
}

/// البوابة: who sees what after sign-in. It fails closed. The manager's screens carry the whole
/// battalion, so they wait for a certain answer: a session whose member row has not arrived, could
/// not be fetched, or carries a role this build does not know never reaches them. An officer on a
/// bad connection must not see the manager's screens, not even for a moment.
enum RootGate {

    enum Screen: Equatable {
        /// no session: the sign-in form
        case signIn
        /// a session, and the member row is still on its way: wait, show nothing
        case loading
        /// the member row could not be fetched: no screens, a retry
        case failed
        /// signed in, and the server says this account is in no battalion
        case join
        case officer
        case manager
        /// a session whose member row says the account was discharged from the battalion
        case discharged
    }

    /// The roles that may see the battalion-wide screens. Every other role, including one this
    /// build has never heard of, gets the officer's screen.
    static let managerRoles: Set<String> = Authority.managers

    static func screen(hasSession: Bool, memberState: MemberState, role: String?,
                       status: String? = nil) -> Screen {
        guard hasSession else { return .signIn }
        switch memberState {
        case .loading:
            return .loading
        case .failed:
            return .failed
        case .absent:
            return .join
        case .loaded:
            // A discharged row keeps its old role, and the server refuses everything it tries. The
            // gate stops before the role is even read: no manager screens, no officer screens.
            if Authority.isDischarged(status) { return .discharged }
            guard let role, managerRoles.contains(role) else { return .officer }
            return .manager
        }
    }
}
