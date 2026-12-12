import Foundation

/// A person in a household.
struct Member: Identifiable, Codable, Hashable, Sendable {
    let id: String
    let householdId: String
    var displayName: String
    var role: MemberRole
    /// A small square JPEG (about 320 × 320) chosen by the person, or nil to show their initials.
    var photo: Data? = nil

    var isAdmin: Bool { role == .admin }
}
