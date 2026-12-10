import Foundation

/// A person in a household.
struct Member: Identifiable, Codable, Hashable, Sendable {
    let id: String
    let householdId: String
    var displayName: String
    var role: MemberRole

    var isAdmin: Bool { role == .admin }
}
