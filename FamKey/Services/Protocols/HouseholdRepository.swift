import Foundation

/// Creating, joining and leaving a family, and the list of its members.
protocol HouseholdRepository: Sendable {
    func createHousehold(name: String, adminName: String) async throws -> (Household, Member)
    func joinHousehold(inviteCode: String, displayName: String) async throws -> (Household, Member)
    /// The family itself, live: its name, invite code and key places.
    func household(id householdID: String) -> AsyncThrowingStream<Household, Error>
    /// Replaces the family's list of key places (admins only).
    func updateKeyPlaces(_ places: [String], in householdID: String) async throws
    func members(in householdID: String) -> AsyncThrowingStream<[Member], Error>
    func updateMember(_ member: Member) async throws
    func leaveHousehold(member: Member) async throws
}
