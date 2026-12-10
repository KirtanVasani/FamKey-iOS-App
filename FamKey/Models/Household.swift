import Foundation

/// A family that shares cars. Everything else belongs to one household.
struct Household: Identifiable, Codable, Hashable, Sendable {
    let id: String
    var name: String
    var inviteCode: String
}
